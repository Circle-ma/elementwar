class_name EWAgentTools
extends RefCounted

## ELEMENT WARS v5 - Unified AI Agent Debugging, Authoring & Telemetry Service
## Shared single source of truth for both CLI (agent_cli.gd) and Editor MCP (ew_mcp_tools.gd).


static func get_schema() -> Dictionary:
	var builtin_ids: Array[String] = []
	for sc in EWScenarios.get_scenario_list():
		builtin_ids.append(String(sc["id"]))
	var custom_files: Array[String] = []
	for cl in EWSerializer.list_custom_levels():
		custom_files.append(String(cl["path"]))
	var presets: Array[String] = ["hero_kael", "hero_vela", "hero_sol"]
	for e_key in EWTypes.ENEMIES.keys():
		presets.append(String(e_key))
	for p_key in EWTypes.PROPS.keys():
		presets.append(String(p_key))
	return {
		"ok": true,
		"game_version": "v5",
		"schema_version": EWSerializer.SCHEMA_VERSION,
		"builtin_scenarios": builtin_ids,
		"campaign_stages": EWCampaign.STAGES,
		"custom_levels": custom_files,
		"heroes": EWTypes.HEROES,
		"enemies": EWTypes.ENEMIES.keys(),
		"props": EWTypes.PROPS.keys(),
		"body_presets": presets,
		"relics": EWTypes.RELICS.keys(),
		"skills": EWTypes.SKILLS.keys(),
		"directions": ["CALM", "N", "E", "S", "W"],
		"terrain_kinds": ["FLOOR", "BRIDGE", "WALL", "PIT"],
		"terrain_materials": ["STONE", "WOOD", "METAL"],
		"surfaces": ["WATER (phase -1=Ice, 0=Water)", "OIL (phase -1=Wax, 0=Oil, +1=Blaze)"],
		"air_kinds": ["VAPOR", "SMOKE"],
		"biomes": ["TEMPERATE", "FROST", "ARID"],
		"law_kinds": {"0": "CONDUCTIVE", "1": "BRITTLE", "2": "METALLIC"},
		"overwatch_verbs": {"0": "HEAT", "1": "FROST", "2": "SPARK", "3": "BLIGHT"},
		"config_params": EWConfig.PARAM_SPECS,
		"command_examples": [
			{"type": "MOVE", "body_id": "hero_sol", "target": [3, 2]},
			{"type": "FLUX_SHIFT", "body_id": "hero_kael", "target": [2, 4]},
			{"type": "FLIP_WIND", "body_id": "hero_sol"},
			{"type": "SKILL", "body_id": "hero_sol", "skill_id": "OIL_CASK", "target": [3, 3], "dir": "E"},
			{"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": [3, 3], "empowered": false},
			{"type": "OVERWATCH", "body_id": "hero_vela", "target": [3, 4]},
			{"type": "REWRITE_LAW", "body_id": "hero_kael", "law_kind": 0, "target": [3, 2]},
			{"type": "END_TURN"},
		],
	}


static func list_levels() -> Dictionary:
	var builtin: Array = []
	for sc in EWScenarios.get_scenario_list():
		builtin.append(sc)
	var custom: Array = []
	for cl in EWSerializer.list_custom_levels():
		custom.append(cl)
	return {
		"ok": true,
		"builtin": builtin,
		"custom": custom,
		"tutorials": EWTutorial.get_lesson_list(),
		"config_params": EWConfig.PARAM_SPECS,
	}


static func load_level(level: String = "aqueduct_trial", config_json: String = "{}") -> Dictionary:
	var st: EWState = null
	var candidate := level
	if not level.ends_with(".json") and not level.begins_with("res://") and not level.begins_with("/"):
		var custom_path := EWSerializer.LEVELS_DIR.path_join(level + ".json")
		if FileAccess.file_exists(custom_path):
			candidate = custom_path
	if candidate.ends_with(".json") or candidate.begins_with("res://") or candidate.begins_with("/"):
		var res := EWSerializer.load_json(candidate, true)
		if not res["valid"]:
			return {"ok": false, "errors": res["errors"]}
		st = res["state"]
	else:
		var is_tut := false
		for tm in EWTutorial.get_lesson_list():
			if String(tm["id"]) == level:
				is_tut = true
				break
		if is_tut:
			st = EWTutorial.build_lesson_state(level)
		elif EWScenarios.has_scenario(level):
			st = EWScenarios.build(level)
		else:
			var avail: Array[String] = []
			for sc in EWScenarios.get_scenario_list():
				avail.append(String(sc["id"]))
			for tm in EWTutorial.get_lesson_list():
				avail.append(String(tm["id"]))
			return {"ok": false, "errors": ["Unknown scenario or missing file: " + level], "available_scenarios": avail}

	if config_json != "" and config_json != "{}":
		var parsed: Variant = JSON.parse_string(config_json)
		if parsed is Dictionary:
			st.config.apply_dict(parsed)
			st.flux = clampi(st.flux, 0, st.config.max_flux)
		else:
			return {"ok": false, "errors": ["Invalid config JSON object"]}
	return {"ok": true, "state": st}


static func list_legal_actions(st: EWState) -> Dictionary:
	if st == null or st.game_status != "PLAYING" or st.beat != EWTypes.Beat.PLAYER:
		return {"playable": false, "game_status": st.game_status if st != null else "NULL"}
	var heroes_out: Dictionary = {}
	for h in st.get_heroes():
		var reach := EWQueries.get_reachable_tiles(st, h.id)
		var moves: Array = []
		if not h.moved_this_turn:
			for p: Vector2i in reach.keys():
				moves.append([p.x, p.y])
		var can_act_body := not h.stunned and not h.frozen
		var skill_map: Dictionary = {}
		if can_act_body:
			var pool: Array[String] = ["SHOVE"]
			for s in h.skills:
				pool.append(s)
			for sid in pool:
				var is_cat: bool = bool(EWTypes.SKILLS[sid]["is_catalyst"])
				if (is_cat and (h.catalysts_left <= 0 or h.catalyst_used_this_turn or st.flux < 1)) or (not is_cat and h.acted_this_turn):
					continue
				var pts: Array = []
				for tp in EWQueries.get_skill_valid_targets(st, h.id, sid):
					pts.append([tp.x, tp.y])
				skill_map[sid] = pts
		var emp_skills: Array[String] = []
		if can_act_body and st.sequence_rank <= 8 and st.flux >= 1:
			for sid: String in skill_map.keys():
				if bool(EWTypes.SKILLS[sid].get("can_empower", false)):
					emp_skills.append(sid)
		var shift_pts: Array = []
		if can_act_body and not h.rooted and st.flux >= 1:
			for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
				var sp := h.pos + EWTypes.dir_vec(d)
				if st.in_bounds(sp):
					var scell := st.cell_at(sp)
					if scell.terrain.kind != EWTypes.TerrainKind.WALL and scell.terrain.kind != EWTypes.TerrainKind.PIT and scell.body_id == "":
						shift_pts.append([sp.x, sp.y])
		var ow_pts: Array = []
		if can_act_body and st.sequence_rank <= 7 and st.flux >= 1 and not st.overwatch_used_this_turn:
			for tp in EWQueries.get_overwatch_valid_targets(st, h.id):
				ow_pts.append([tp.x, tp.y])
		heroes_out[h.id] = {
			"pos": [h.pos.x, h.pos.y],
			"moved_this_turn": h.moved_this_turn,
			"acted_this_turn": h.acted_this_turn,
			"catalyst_used_this_turn": h.catalyst_used_this_turn,
			"catalysts_left": h.catalysts_left,
			"moves": moves,
			"skills": skill_map,
			"empowerable_skills": emp_skills,
			"flux_shift_targets": shift_pts,
			"flip_wind_available": can_act_body and EWState.has_relic_hook(h, "FREE_FLIP_WIND") and not h.free_wind_used,
			"overwatch_targets": ow_pts,
		}
	var law_targets: Dictionary = {}
	if st.sequence_rank <= 6 and st.flux >= 1 and not st.law_rewrite_used:
		var law_names := {
			EWTypes.LawKind.CONDUCTIVE: "CONDUCTIVE",
			EWTypes.LawKind.BRITTLE: "BRITTLE",
			EWTypes.LawKind.METALLIC: "METALLIC",
		}
		for lk: int in law_names.keys():
			var lpts: Array = []
			for lp in EWQueries.get_law_rewrite_valid_targets(st, lk):
				lpts.append([lp.x, lp.y])
			law_targets[String(law_names[lk])] = lpts
	return {
		"playable": true,
		"flux": st.flux,
		"sequence_rank": st.sequence_rank,
		"overwatch_used_this_turn": st.overwatch_used_this_turn,
		"law_rewrite_used": st.law_rewrite_used,
		"law_rewrite_targets": law_targets,
		"heroes": heroes_out,
	}


static func inspect_level(level: String = "aqueduct_trial", config_json: String = "{}", include_legal: bool = true) -> Dictionary:
	var loaded := load_level(level, config_json)
	if not loaded["ok"]:
		return loaded
	var st: EWState = loaded["state"]
	var out: Dictionary = {
		"ok": true,
		"hash": st.compute_hash(),
		"ascii": EWSerializer.to_ascii(st),
		"state": EWSerializer.to_dict(st, true),
	}
	if include_legal:
		out["legal_actions"] = list_legal_actions(st)
	return out


static func validate_level_file(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {"ok": false, "valid": false, "errors": ["Missing or nonexistent level file: " + path]}
	var res := EWSerializer.load_json(path, true)
	if not res["valid"]:
		return {"ok": false, "valid": false, "errors": res["errors"]}
	var st: EWState = res["state"]
	var warnings: Array[String] = []
	if st.get_heroes().is_empty():
		warnings.append("No HERO placed on board")
	if st.get_enemies().is_empty() and st.pending_spawns.is_empty():
		warnings.append("No ENEMY or pending_spawn placed on board")
	return {
		"ok": true,
		"valid": true,
		"errors": [],
		"warnings": warnings,
		"heroes": st.get_heroes().size(),
		"enemies": st.get_enemies().size(),
		"pending_spawns": st.pending_spawns.size(),
		"hash": st.compute_hash(),
		"ascii": EWSerializer.to_ascii(st),
	}


static func normalize_cmd(raw: Dictionary) -> Dictionary:
	var c := raw.duplicate(true)
	if c.has("target") and c["target"] is Array:
		var a: Array = c["target"]
		c["target"] = Vector2i(int(a[0]), int(a[1]))
	if c.has("dir") and c["dir"] is String:
		c["dir"] = EWSerializer.STR_TO_DIR.get(String(c["dir"]).to_upper(), EWTypes.Dir.NONE)
	return c


static func replay_commands(level: String, cmds: Array, config_json: String = "{}") -> Dictionary:
	var loaded := load_level(level, config_json)
	if not loaded["ok"]:
		return loaded
	var st: EWState = loaded["state"]
	var trace: Array = []
	for i in range(cmds.size()):
		var raw_cmd: Dictionary = cmds[i]
		var cmd := normalize_cmd(raw_cmd)
		var res := EWSim.simulate(st, cmd)
		var texts: Array[String] = []
		for ev in res["events"]:
			if ev.get("text", "") != "":
				texts.append(String(ev["text"]))
		var next_st: EWState = res["state"]
		trace.append({
			"step": i + 1,
			"cmd": raw_cmd,
			"valid": res["valid"],
			"error": res["error"],
			"chain_name": res["chain_name"],
			"flux_earned": res["flux_earned"],
			"round": next_st.round,
			"beat": next_st.beat,
			"flux": next_st.flux,
			"game_status": next_st.game_status,
			"hash": next_st.compute_hash(),
			"events": texts,
		})
		if res["valid"]:
			st = next_st
		else:
			break
	return {
		"ok": true,
		"final_status": st.game_status,
		"final_reason": st.status_reason,
		"final_round": st.round,
		"final_flux": st.flux,
		"final_hash": st.compute_hash(),
		"ascii": EWSerializer.to_ascii(st),
		"trace": trace,
	}


static func bench_level(level: String = "aqueduct_trial", config_json: String = "{}", max_rounds: int = 10) -> Dictionary:
	if level == "all":
		var stages: Dictionary = {}
		var fam_totals: Dictionary = {}
		var all_pass := true
		for sc_id in EWCampaign.STAGES:
			var loaded_sc := load_level(sc_id, config_json)
			if not loaded_sc["ok"]:
				return loaded_sc
			var cmp := EWBot.compare_policies(loaded_sc["state"], max_rounds)
			stages[sc_id] = cmp
			if not bool(cmp["anti_rube_goldberg_pass"]) or float(cmp["env_damage_pct"]) < 65.0:
				all_pass = false
			var fams: Dictionary = cmp["systemic"]["reaction_families"]
			for fk in fams.keys():
				fam_totals[fk] = int(fam_totals.get(fk, 0)) + int(fams[fk])
		var tot := 0
		var max_c := 0
		var max_fam := "NONE"
		for fk in fam_totals.keys():
			var v := int(fam_totals[fk])
			tot += v
			if v > max_c:
				max_c = v
				max_fam = String(fk)
		var dom_pct := snappedf((100.0 * float(max_c) / float(tot)) if tot > 0 else 0.0, 0.1)
		if fam_totals.size() < 5 or dom_pct > 55.0:
			all_pass = false
		return {
			"ok": true,
			"all_pass": all_pass,
			"active_axes": fam_totals.size(),
			"reaction_families": fam_totals,
			"dominant_family": max_fam,
			"dominant_pct": dom_pct,
			"stages": stages,
		}

	var loaded := load_level(level, config_json)
	if not loaded["ok"]:
		return loaded
	var st: EWState = loaded["state"]
	return {
		"ok": true,
		"level": st.scenario_title,
		"config": st.config.to_dict(true),
		"benchmark": EWBot.compare_policies(st, max_rounds),
	}


static func sweep_param(level: String, param_key: String, values_csv: String, max_rounds: int = 10) -> Dictionary:
	var loaded := load_level(level)
	if not loaded["ok"]:
		return loaded
	var base_st: EWState = loaded["state"]
	var rows: Array = []
	for tok in values_csv.split(","):
		var v := int(tok.strip_edges())
		var st := base_st.clone()
		st.config.apply_dict({param_key: v})
		st.flux = clampi(st.flux, 0, st.config.max_flux)
		var cmp := EWBot.compare_policies(st, max_rounds)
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
	return {"ok": true, "level": base_st.scenario_title, "param": param_key, "sweep": rows}


static func create_level(level_id: String, level_json: String) -> Dictionary:
	var clean_id := level_id.strip_edges().replace("/", "_").replace("..", "_").replace(".json", "")
	if clean_id.is_empty():
		return {"ok": false, "error": "level_id must not be empty"}
	var parsed := EWSerializer.from_json_string(level_json, true)
	if not parsed["valid"]:
		return {"ok": false, "errors": parsed["errors"]}
	var st: EWState = parsed["state"]
	st.scenario_id = clean_id
	var out_path := EWSerializer.LEVELS_DIR.path_join(clean_id + ".json")
	var saved := EWSerializer.save_json(st, out_path, false)
	if not saved.get("ok", false):
		return saved
	return {
		"ok": true,
		"path": out_path,
		"hash": st.compute_hash(),
		"ascii": EWSerializer.to_ascii(st),
	}


static func run_smoke_check() -> Dictionary:
	var checks: Array = []
	var failures: Array = []
	for sc in EWScenarios.get_scenario_list():
		var sc_id := String(sc["id"])
		var st := EWScenarios.build(sc_id)
		var roundtrip := EWSerializer.from_json_string(EWSerializer.to_json_string(st, true), false)
		var ok: bool = bool(roundtrip["valid"]) and roundtrip["state"].compute_hash() == st.compute_hash()
		checks.append({"scenario": sc_id, "roundtrip_ok": ok, "hash": st.compute_hash()})
		if not ok:
			failures.append(sc_id)
	for cl in EWSerializer.list_custom_levels():
		var cl_path := String(cl["path"])
		var custom := validate_level_file(cl_path)
		var ok := bool(custom.get("valid", false))
		checks.append({"scenario": cl_path, "roundtrip_ok": ok})
		if not ok:
			failures.append(cl_path)
	for tut in EWTutorial.get_lesson_list():
		var lid := String(tut["id"])
		var lst := EWTutorial.build_lesson_state(lid)
		var rt := EWSerializer.from_json_string(EWSerializer.to_json_string(lst, true), false)
		var ok_t: bool = bool(rt["valid"]) and rt["state"].compute_hash() == lst.compute_hash()
		checks.append({"scenario": "tutorial:" + lid, "roundtrip_ok": ok_t, "hash": lst.compute_hash()})
		if not ok_t:
			failures.append("tutorial:" + lid)
	return {
		"ok": failures.is_empty(),
		"checked": checks.size(),
		"failures": failures,
		"results": checks,
	}
