extends SceneTree

## ELEMENT WARS v4 - Headless AI Agent & Developer CLI
## Clean machine-readable JSON & ASCII tooling for creating, validating, replaying,
## benchmarking, and parameter-sweeping levels without opening the GUI.
##
## Usage:
##   Godot --headless --path godot -s res://tests/agent_cli.gd -- --mode=<mode> [flags]
##
## Modes:
##   schema   : Dump full JSON authoring schema (presets, relics, skills, commands, EWConfig specs)
##   inspect  : --level=<id|path> [--ascii]
##   validate : --level=<path>
##   export   : --level=<id|path> --out=<res://levels/foo.json>
##   replay   : --level=<id|path> --commands='<json_array>' [--config='<json_obj>'] [--ascii]
##   bench    : --level=<id|path> [--config='<json_obj>'] [--max_rounds=10]
##   sweep    : --level=<id|path> --param=<ew_config_key> --values=1,2,3,4


func _init() -> void:
	var args := _parse_args(OS.get_cmdline_user_args())
	var mode: String = args.get("mode", "schema")
	var exit_code := 0

	match mode:
		"schema":
			_cmd_schema()
		"inspect":
			exit_code = _cmd_inspect(args)
		"validate":
			exit_code = _cmd_validate(args)
		"export":
			exit_code = _cmd_export(args)
		"replay":
			exit_code = _cmd_replay(args)
		"bench":
			exit_code = _cmd_bench(args)
		"sweep":
			exit_code = _cmd_sweep(args)
		_:
			_emit_json({"ok": false, "error": "Unknown mode: " + mode, "supported_modes": ["schema", "inspect", "validate", "export", "replay", "bench", "sweep"]})
			exit_code = 1

	quit(exit_code)


func _parse_args(raw: PackedStringArray) -> Dictionary:
	var out: Dictionary = {}
	for tok in raw:
		if tok.begins_with("--"):
			var body := tok.substr(2)
			var eq := body.find("=")
			if eq >= 0:
				out[body.substr(0, eq)] = body.substr(eq + 1)
			else:
				out[body] = "true"
	return out


func _emit_json(obj: Dictionary) -> void:
	print(JSON.stringify(obj, "  "))


func _load_level_arg(args: Dictionary) -> Dictionary:
	var lvl: String = args.get("level", "aqueduct_trial")
	var st: EWState = null
	if lvl.ends_with(".json") or lvl.begins_with("res://") or lvl.begins_with("/"):
		var res := EWSerializer.load_json(lvl, true)
		if not res["valid"]:
			return {"ok": false, "errors": res["errors"]}
		st = res["state"]
	else:
		st = EWScenarios.build(lvl)

	if args.has("config"):
		var cfg_d = JSON.parse_string(String(args["config"]))
		if cfg_d is Dictionary:
			st.config.apply_dict(cfg_d)
			st.flux = clampi(st.flux, 0, st.config.max_flux)
		else:
			return {"ok": false, "errors": ["Invalid --config JSON object"]}
	return {"ok": true, "state": st}


func _cmd_schema() -> void:
	var builtin_ids: Array[String] = []
	for sc in EWScenarios.get_scenario_list():
		builtin_ids.append(sc["id"])
	var custom_files: Array[String] = []
	for cl in EWSerializer.list_custom_levels():
		custom_files.append(cl["path"])
	_emit_json({
		"ok": true,
		"schema_version": EWSerializer.SCHEMA_VERSION,
		"builtin_scenarios": builtin_ids,
		"custom_levels": custom_files,
		"body_presets": [
			"hero_kael", "hero_vela", "hero_sol",
			"IRON_KNIGHT", "ARSONIST", "SNIPER", "STORM_HOUND", "GALE_PRIEST", "TIMBER_WARDEN", "BOSS_FURNACE",
			"CONDUIT", "IRON_PILLAR", "OIL_BARREL", "WATER_TANK", "ICE_BLOCK", "IRON_SPIKE", "METAL_HUSK"
		],
		"relics": EWTypes.RELICS.keys(),
		"skills": EWTypes.SKILLS.keys(),
		"directions": ["CALM", "N", "E", "S", "W"],
		"terrain_kinds": ["FLOOR", "BRIDGE", "WALL", "PIT"],
		"terrain_materials": ["STONE", "WOOD", "METAL"],
		"surfaces": ["WATER (phase -1=Ice, 0=Water)", "OIL (phase -1=Wax, 0=Oil, +1=Blaze)"],
		"air_kinds": ["VAPOR", "SMOKE"],
		"config_params": EWConfig.PARAM_SPECS,
		"command_examples": [
			{"type": "MOVE", "body_id": "hero_sol", "target": [3, 2]},
			{"type": "FLUX_SHIFT", "body_id": "hero_kael", "target": [2, 4]},
			{"type": "FLIP_WIND", "body_id": "hero_sol"},
			{"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": [3, 3], "dir": "E", "empowered": false},
			{"type": "OVERWATCH", "body_id": "hero_kael", "target": [3, 4]},
			{"type": "REWRITE_LAW", "law_kind": 0, "target": [3, 2]},
			{"type": "END_TURN"},
		],
	})


func _cmd_inspect(args: Dictionary) -> int:
	var loaded := _load_level_arg(args)
	if not loaded["ok"]:
		_emit_json(loaded)
		return 1
	var st: EWState = loaded["state"]
	if args.has("ascii"):
		print(EWSerializer.to_ascii(st))
		return 0
	_emit_json({
		"ok": true,
		"hash": st.compute_hash(),
		"ascii": EWSerializer.to_ascii(st),
		"state": EWSerializer.to_dict(st, true),
	})
	return 0


func _cmd_validate(args: Dictionary) -> int:
	var path: String = args.get("level", "")
	if path == "" or not FileAccess.file_exists(path):
		_emit_json({"ok": false, "valid": false, "errors": ["Missing or nonexistent --level file: " + path]})
		return 1
	var txt := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		_emit_json({"ok": false, "valid": false, "errors": ["JSON parse failed"]})
		return 1
	var res := EWSerializer.from_dict(parsed, true)
	if not res["valid"]:
		_emit_json({"ok": false, "valid": false, "errors": res["errors"]})
		return 1
	var st: EWState = res["state"]
	var warnings: Array[String] = []
	if st.get_heroes().is_empty(): warnings.append("No HERO placed on board")
	if st.get_enemies().is_empty(): warnings.append("No ENEMY placed on board")
	_emit_json({
		"ok": true,
		"valid": true,
		"errors": [],
		"warnings": warnings,
		"heroes": st.get_heroes().size(),
		"enemies": st.get_enemies().size(),
		"hash": st.compute_hash(),
	})
	return 0


func _cmd_export(args: Dictionary) -> int:
	var loaded := _load_level_arg(args)
	if not loaded["ok"]:
		_emit_json(loaded)
		return 1
	var out_path: String = args.get("out", "")
	if out_path == "":
		_emit_json({"ok": false, "error": "Missing --out=<path>"})
		return 1
	var sv := EWSerializer.save_json(loaded["state"], out_path, false)
	_emit_json(sv)
	return 0 if sv.get("ok", false) else 1


func _cmd_replay(args: Dictionary) -> int:
	var loaded := _load_level_arg(args)
	if not loaded["ok"]:
		_emit_json(loaded)
		return 1
	var st: EWState = loaded["state"]
	var cmds_raw: String = args.get("commands", "[]")
	var cmds = JSON.parse_string(cmds_raw)
	if not (cmds is Array):
		_emit_json({"ok": false, "error": "--commands must be a JSON array"})
		return 1

	var trace: Array = []
	for i in range(cmds.size()):
		var raw_cmd: Dictionary = cmds[i]
		var cmd := _normalize_cmd(raw_cmd)
		var res := EWSim.simulate(st, cmd)
		var texts: Array[String] = []
		for ev in res["events"]:
			if ev.get("text", "") != "":
				texts.append(String(ev["text"]))
		trace.append({
			"step": i + 1,
			"cmd": raw_cmd,
			"valid": res["valid"],
			"error": res["error"],
			"chain_name": res["chain_name"],
			"flux_earned": res["flux_earned"],
			"event_texts": texts,
			"game_status": res["state"].game_status,
		})
		if res["valid"]:
			st = res["state"]
		else:
			break

	var out := {
		"ok": true,
		"final_status": st.game_status,
		"final_reason": st.status_reason,
		"final_round": st.round,
		"final_flux": st.flux,
		"final_hash": st.compute_hash(),
		"trace": trace,
	}
	if args.has("ascii"):
		out["ascii"] = EWSerializer.to_ascii(st)
	_emit_json(out)
	return 0


func _cmd_bench(args: Dictionary) -> int:
	var loaded := _load_level_arg(args)
	if not loaded["ok"]:
		_emit_json(loaded)
		return 1
	var st: EWState = loaded["state"]
	var max_r := int(args.get("max_rounds", 10))
	var cmp := EWBot.compare_policies(st, max_r)
	_emit_json({
		"ok": true,
		"level": st.scenario_title,
		"config": st.config.to_dict(true),
		"benchmark": cmp,
	})
	return 0


func _cmd_sweep(args: Dictionary) -> int:
	var loaded := _load_level_arg(args)
	if not loaded["ok"]:
		_emit_json(loaded)
		return 1
	var base_st: EWState = loaded["state"]
	var param_key: String = args.get("param", "overload_damage")
	var vals_str: String = args.get("values", "1,2,3")
	var max_r := int(args.get("max_rounds", 10))
	var rows: Array = []
	for tok in vals_str.split(","):
		var v := int(tok.strip_edges())
		var st := base_st.clone()
		st.config.apply_dict({param_key: v})
		st.flux = clampi(st.flux, 0, st.config.max_flux)
		var cmp := EWBot.compare_policies(st, max_r)
		rows.append({
			"param": param_key,
			"value": v,
			"naive_status": cmp["naive"]["status"],
			"naive_rounds": cmp["naive"]["rounds"],
			"systemic_status": cmp["systemic"]["status"],
			"systemic_rounds": cmp["systemic"]["rounds"],
			"systemic_hp_left": cmp["systemic"]["hero_hp_left"],
			"env_damage_pct": cmp["env_damage_pct"],
			"dominant_family": cmp["dominant_family"],
			"dominant_pct": cmp["dominant_pct"],
			"anti_rube_goldberg_pass": cmp["anti_rube_goldberg_pass"],
		})
	_emit_json({
		"ok": true,
		"level": base_st.scenario_title,
		"param": param_key,
		"sweep": rows,
	})
	return 0


func _normalize_cmd(raw: Dictionary) -> Dictionary:
	var c := raw.duplicate(true)
	if c.has("target") and c["target"] is Array:
		var a: Array = c["target"]
		c["target"] = Vector2i(int(a[0]), int(a[1]))
	if c.has("dir") and c["dir"] is String:
		c["dir"] = EWSerializer.STR_TO_DIR.get(String(c["dir"]).to_upper(), EWTypes.Dir.NONE)
	return c
