@tool
class_name EWMCPTools
extends RefCounted

## Project-specific Godot Editor MCP Tools for ELEMENT WARS v4.
## Discovered automatically by godot-editor-mcp (project_tools) when the editor addon is active.


## List all built-in Element Wars scenarios and custom JSON levels in res://levels/.
## @mcp_tool safety=read_only
func ew_list_levels() -> Dictionary:
	var builtin: Array = []
	for sc in EWScenarios.get_scenario_list():
		builtin.append(sc)
	var custom: Array = []
	for cl in EWSerializer.list_custom_levels():
		custom.append(cl)
	return {
		"builtin": builtin,
		"custom": custom,
		"config_params": EWConfig.PARAM_SPECS,
	}


## Inspect any built-in scenario ID or res://levels/*.json file as an ASCII board plus full state JSON.
## @mcp_tool safety=read_only
func ew_inspect_level(level: String = "aqueduct_trial") -> Dictionary:
	var loaded := _load_level(level)
	if not loaded["ok"]:
		return loaded
	var st: EWState = loaded["state"]
	return {
		"ok": true,
		"hash": st.compute_hash(),
		"ascii": EWSerializer.to_ascii(st),
		"state": EWSerializer.to_dict(st, true),
	}


## Validate a JSON level file under res://levels/ without mutating state.
## @mcp_tool safety=read_only
func ew_validate_level(level_path: String) -> Dictionary:
	if level_path.is_empty() or not FileAccess.file_exists(level_path):
		return {"ok": false, "valid": false, "errors": ["File not found: " + level_path]}
	var res := EWSerializer.load_json(level_path, true)
	if not res["valid"]:
		return {"ok": false, "valid": false, "errors": res["errors"]}
	var st: EWState = res["state"]
	return {
		"ok": true,
		"valid": true,
		"heroes": st.get_heroes().size(),
		"enemies": st.get_enemies().size(),
		"hash": st.compute_hash(),
		"ascii": EWSerializer.to_ascii(st),
	}


## Run automated EWBot Naive vs Systemic comparison benchmark on a level with optional EWConfig overrides.
## @mcp_tool safety=read_only
func ew_bench_level(level: String = "aqueduct_trial", config_json: String = "{}", max_rounds: int = 8) -> Dictionary:
	var loaded := _load_level(level, config_json)
	if not loaded["ok"]:
		return loaded
	var st: EWState = loaded["state"]
	return {
		"ok": true,
		"level": st.scenario_title,
		"config": st.config.to_dict(true),
		"benchmark": EWBot.compare_policies(st, max_rounds),
	}


## Sweep an EWConfig integer parameter across comma-separated values and measure balance impact.
## @mcp_tool safety=read_only
func ew_sweep_param(level: String = "bridge_ambush", param: String = "overload_damage", values_csv: String = "1,2,3", max_rounds: int = 8) -> Dictionary:
	var loaded := _load_level(level)
	if not loaded["ok"]:
		return loaded
	var base_st: EWState = loaded["state"]
	var rows: Array = []
	for tok in values_csv.split(","):
		var v := int(tok.strip_edges())
		var st := base_st.clone()
		st.config.apply_dict({param: v})
		st.flux = clampi(st.flux, 0, st.config.max_flux)
		var cmp := EWBot.compare_policies(st, max_rounds)
		rows.append({
			"param": param,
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
	return {"ok": true, "level": base_st.scenario_title, "param": param, "sweep": rows}


## Deterministically replay a JSON array of commands on any level and return trace + ASCII board.
## @mcp_tool safety=read_only
func ew_replay_commands(level: String = "puzzle_thunder_ice", commands_json: String = "[]", config_json: String = "{}") -> Dictionary:
	var loaded := _load_level(level, config_json)
	if not loaded["ok"]:
		return loaded
	var st: EWState = loaded["state"]
	var cmds: Variant = JSON.parse_string(commands_json)
	if not (cmds is Array):
		return {"ok": false, "error": "commands_json must be a JSON array"}
	var trace: Array = []
	for i in range(cmds.size()):
		var raw_cmd: Dictionary = cmds[i]
		var cmd := raw_cmd.duplicate(true)
		if cmd.has("target") and cmd["target"] is Array:
			var a: Array = cmd["target"]
			cmd["target"] = Vector2i(int(a[0]), int(a[1]))
		if cmd.has("dir") and cmd["dir"] is String:
			cmd["dir"] = EWSerializer.STR_TO_DIR.get(String(cmd["dir"]).to_upper(), EWTypes.Dir.NONE)
		var res := EWSim.simulate(st, cmd)
		var texts: Array = []
		for ev in res["events"]:
			if ev.get("text", "") != "":
				texts.append(String(ev["text"]))
		trace.append({
			"step": i + 1,
			"valid": res["valid"],
			"error": res["error"],
			"chain_name": res["chain_name"],
			"flux_earned": res["flux_earned"],
			"events": texts,
		})
		if res["valid"]:
			st = res["state"]
		else:
			break
	return {
		"ok": true,
		"final_status": st.game_status,
		"final_round": st.round,
		"final_hash": st.compute_hash(),
		"ascii": EWSerializer.to_ascii(st),
		"trace": trace,
	}


## Validate and save a custom JSON level into res://levels/<level_id>.json for immediate playtesting.
## @mcp_tool safety=mutating
func ew_create_level(level_id: String, level_json: String) -> Dictionary:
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


## Run core scenario & serialization sanity checks inside the live Godot Editor process.
## @mcp_tool safety=read_only
func ew_run_smoke_check() -> Dictionary:
	var checks: Array = []
	var failures: Array = []
	for sc_id in ["puzzle_thunder_ice", "puzzle_railgun", "puzzle_east_wind"]:
		var st := EWScenarios.build(sc_id)
		var roundtrip := EWSerializer.from_json_string(EWSerializer.to_json_string(st, true), false)
		var ok: bool = bool(roundtrip["valid"]) and roundtrip["state"].compute_hash() == st.compute_hash()
		checks.append({"scenario": sc_id, "roundtrip_ok": ok, "hash": st.compute_hash()})
		if not ok:
			failures.append(sc_id)
	return {
		"ok": failures.is_empty(),
		"checked": checks.size(),
		"failures": failures,
		"results": checks,
	}


func _load_level(level: String, config_json: String = "{}") -> Dictionary:
	var st: EWState = null
	var candidate_path := level
	if not level.ends_with(".json") and not level.begins_with("res://"):
		var custom_path := EWSerializer.LEVELS_DIR.path_join(level + ".json")
		if FileAccess.file_exists(custom_path):
			candidate_path = custom_path
	if candidate_path.ends_with(".json") or candidate_path.begins_with("res://"):
		var res := EWSerializer.load_json(candidate_path, true)
		if not res["valid"]:
			return {"ok": false, "errors": res["errors"]}
		st = res["state"]
	else:
		st = EWScenarios.build(level)
	if config_json != "" and config_json != "{}":
		var parsed: Variant = JSON.parse_string(config_json)
		if parsed is Dictionary:
			st.config.apply_dict(parsed)
			st.flux = clampi(st.flux, 0, st.config.max_flux)
		else:
			return {"ok": false, "errors": ["Invalid config_json object"]}
	return {"ok": true, "state": st}
