class_name EWAgentTools
extends RefCounted

## ELEMENT WARS v5 - Unified AI Agent Debugging, Authoring, Session & Telemetry Service
## Shared single source of truth for Headless CLI (agent_cli.gd), JSONL REPL, and Editor MCP (ew_mcp_tools.gd).

const SESSIONS_DIR: String = "user://ew_sessions"


static func get_schema() -> Dictionary:
	EWStorage.install_scenario_loader()
	var builtin_ids: Array[String] = []
	for sc in EWScenarios.get_scenario_list():
		builtin_ids.append(String(sc["id"]))
	var custom_files: Array[String] = []
	for cl in EWStorage.list_custom_levels():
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
		"run_save_schema_version": EWSerializer.RUN_SAVE_SCHEMA_VERSION,
		"replay_schema_version": EWSerializer.REPLAY_SCHEMA_VERSION,
		"hash_algorithm": "fnv1a_64",
		"locales": EWLocale.SUPPORTED_LOCALES,
		"builtin_scenarios": builtin_ids,
		"campaign_stages": EWCampaign.STAGES,
		"custom_levels": custom_files,
		"heroes": EWTypes.HEROES,
		"enemies": EWTypes.ENEMIES.keys(),
		"enemies_detail": EWTypes.ENEMIES,
		"props": EWTypes.PROPS.keys(),
		"props_detail": EWTypes.PROPS,
		"body_presets": presets,
		"relics": EWTypes.RELICS.keys(),
		"relics_detail": EWTypes.RELICS,
		"relic_hooks": EWRelics.HOOK_REGISTRY,
		"ai_roles": EWTypes.AI_ROLES,
		"enemy_intent_modes": EWTypes.ENEMY_INTENT_MODES,
		"events_catalog": EWEvents.CATALOG,
		"chain_ids": EWEvents.CHAIN_LABELS.keys(),
		"skills": EWTypes.SKILLS.keys(),
		"skills_detail": EWTypes.SKILLS,
		"directions": ["CALM", "N", "E", "S", "W"],
		"terrain_kinds": ["FLOOR", "BRIDGE", "WALL", "PIT"],
		"terrain_materials": ["STONE", "WOOD", "METAL"],
		"surfaces": ["WATER (phase -1=Ice, 0=Water)", "OIL (phase -1=Wax, 0=Oil, +1=Blaze)"],
		"air_kinds": ["VAPOR", "SMOKE"],
		"biomes": ["TEMPERATE", "FROST", "ARID"],
		"beats": ["TELEGRAPH", "PLAYER", "PULSE", "ENEMY_EXEC"],
		"law_kinds": {"0": "CONDUCTIVE", "1": "BRITTLE", "2": "METALLIC"},
		"overwatch_verbs": {"0": "HEAT", "1": "FROST", "2": "SPARK", "3": "BLIGHT"},
		"error_codes": EWSim.ERROR_CODES,
		"config_params": EWConfig.PARAM_SPECS,
		"config_specs": EWConfig.get_param_specs_with_defaults(),
		"command_schema": {
			"MOVE": {"required": {"body_id": "string", "target": "[x,y]"}, "beat": "PLAYER"},
			"FLUX_SHIFT": {"required": {"body_id": "string", "target": "[x,y]"}, "beat": "PLAYER", "cost_flux": 1},
			"FLIP_WIND": {"required": {"body_id": "string"}, "beat": "PLAYER", "requires_relic_hook": "FREE_FLIP_WIND"},
			"SKILL": {
				"required": {"body_id": "string", "skill_id": "string", "target": "[x,y]"},
				"optional": {"dir": "N|E|S|W|CALM", "empowered": "bool"},
				"beat": "PLAYER",
			},
			"OVERWATCH": {"required": {"body_id": "string", "target": "[x,y]"}, "beat": "PLAYER", "min_seq": 7, "cost_flux": 1},
			"REWRITE_LAW": {
				"required": {"law_kind": "CONDUCTIVE|BRITTLE|METALLIC|0|1|2", "target": "[x,y]"},
				"optional": {"body_id": "string"},
				"beat": "PLAYER",
				"min_seq": 6,
				"cost_flux": 1,
			},
			"WORLD_PULSE": {"required": {}, "beat": "PLAYER"},
			"ENEMY_EXEC": {"required": {}, "beat": "PULSE"},
			"ADVANCE_ROUND": {"required": {}, "beat": "ENEMY_EXEC"},
			"END_TURN": {"required": {}, "beat": "PLAYER", "notes": "Atomic WORLD_PULSE + ENEMY_EXEC + ADVANCE_ROUND"},
		},
		"command_examples": [
			{"type": "MOVE", "body_id": "hero_sol", "target": [3, 2]},
			{"type": "FLUX_SHIFT", "body_id": "hero_kael", "target": [2, 4]},
			{"type": "FLIP_WIND", "body_id": "hero_sol"},
			{"type": "SKILL", "body_id": "hero_sol", "skill_id": "OIL_CASK", "target": [3, 3], "dir": "E"},
			{"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": [3, 3], "empowered": false},
			{"type": "OVERWATCH", "body_id": "hero_vela", "target": [3, 4]},
			{"type": "REWRITE_LAW", "body_id": "hero_kael", "law_kind": "CONDUCTIVE", "target": [3, 2]},
			{"type": "END_TURN"},
		],
	}


static func list_levels() -> Dictionary:
	EWStorage.install_scenario_loader()
	var builtin: Array = []
	for sc in EWScenarios.get_scenario_list():
		builtin.append(sc)
	var custom: Array = []
	for cl in EWStorage.list_custom_levels():
		custom.append(cl)
	return {
		"ok": true,
		"builtin": builtin,
		"custom": custom,
		"tutorials": EWTutorial.get_lesson_list(),
		"config_params": EWConfig.PARAM_SPECS,
		"config_specs": EWConfig.get_param_specs_with_defaults(),
	}


static func load_level(level: String = "aqueduct_trial", config_json: String = "{}") -> Dictionary:
	EWStorage.install_scenario_loader()
	var st: EWState = null
	var trimmed := level.strip_edges()
	if trimmed.begins_with("{"):
		var parsed_state := EWSerializer.from_json_string(trimmed, false)
		if not parsed_state["valid"]:
			return {"ok": false, "errors": parsed_state["errors"]}
		st = parsed_state["state"]
	else:
		var candidate := trimmed
		if not candidate.ends_with(".json") and not candidate.begins_with("res://") and not candidate.begins_with("/") and not candidate.begins_with("user://"):
			var custom_path := EWSerializer.LEVELS_DIR.path_join(candidate + ".json")
			if FileAccess.file_exists(custom_path):
				candidate = custom_path
		if candidate.ends_with(".json") or candidate.begins_with("res://") or candidate.begins_with("/") or candidate.begins_with("user://"):
			var res := EWStorage.load_level(candidate, true)
			if not res["valid"]:
				return {"ok": false, "errors": res["errors"]}
			st = res["state"]
		else:
			var is_tut := false
			for tm in EWTutorial.get_lesson_list():
				if String(tm["id"]) == trimmed:
					is_tut = true
					break
			if is_tut:
				st = EWTutorial.build_lesson_state(trimmed)
			elif EWScenarios.has_scenario(trimmed):
				st = EWScenarios.build(trimmed)
			else:
				var avail: Array[String] = []
				for sc in EWScenarios.get_scenario_list():
					avail.append(String(sc["id"]))
				for tm in EWTutorial.get_lesson_list():
					avail.append(String(tm["id"]))
				return {"ok": false, "errors": ["Unknown scenario or missing file: " + level], "available_scenarios": avail}

	var clamped: Array = []
	if config_json != "" and config_json != "{}":
		var parsed: Variant = JSON.parse_string(config_json)
		if parsed is Dictionary:
			var chk := st.config.apply_dict_checked(parsed)
			if not bool(chk["ok"]):
				return {
					"ok": false,
					"errors": ["Unknown EWConfig keys: " + ", ".join(chk["unknown_keys"])],
					"unknown_keys": chk["unknown_keys"],
					"valid_keys": EWConfig.get_all_keys(),
				}
			clamped = chk["clamped"]
			st.flux = clampi(st.flux, 0, st.config.max_flux)
		else:
			return {"ok": false, "errors": ["Invalid config JSON object"]}
	return {"ok": true, "state": st, "config_clamped": clamped}


static func list_legal_actions(st: EWState) -> Dictionary:
	if st == null:
		return {"playable": false, "game_status": "NULL", "beat": "NONE", "available_commands": []}
	var beat_name: String = String(EWSerializer.BEAT_TO_STR.get(st.beat, str(st.beat)))
	if st.game_status != "PLAYING":
		return {"playable": false, "game_status": st.game_status, "beat": beat_name, "available_commands": []}
	if st.beat == EWTypes.Beat.PULSE:
		return {"playable": true, "game_status": st.game_status, "beat": beat_name, "available_commands": ["ENEMY_EXEC"]}
	if st.beat == EWTypes.Beat.ENEMY_EXEC:
		return {"playable": true, "game_status": st.game_status, "beat": beat_name, "available_commands": ["ADVANCE_ROUND"]}
	if st.beat != EWTypes.Beat.PLAYER:
		return {"playable": false, "game_status": st.game_status, "beat": beat_name, "available_commands": []}

	var available_cmds: Dictionary = {"WORLD_PULSE": true, "END_TURN": true}
	var skill_dir_modes: Dictionary = {}
	var heroes_out: Dictionary = {}
	for h in st.get_heroes():
		var reach := EWQueries.get_reachable_tiles(st, h.id)
		var moves: Array = []
		if not h.moved_this_turn:
			for p: Vector2i in reach.keys():
				moves.append([p.x, p.y])
			if not moves.is_empty():
				available_cmds["MOVE"] = true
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
				if not pts.is_empty():
					available_cmds["SKILL"] = true
				if not skill_dir_modes.has(sid):
					skill_dir_modes[sid] = {
						"is_catalyst": is_cat,
						"can_empower": bool(EWTypes.SKILLS[sid].get("can_empower", false)),
						"needs_dir": EWQueries.skill_needs_dir(sid, false),
						"needs_dir_empowered": EWQueries.skill_needs_dir(sid, true),
					}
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
			if not shift_pts.is_empty():
				available_cmds["FLUX_SHIFT"] = true
		var ow_pts: Array = []
		if can_act_body and st.sequence_rank <= 7 and st.flux >= 1 and not st.overwatch_used_this_turn:
			for tp in EWQueries.get_overwatch_valid_targets(st, h.id):
				ow_pts.append([tp.x, tp.y])
			if not ow_pts.is_empty():
				available_cmds["OVERWATCH"] = true
		var flip_ok := can_act_body and EWRelics.can_free_flip_wind(h)
		if flip_ok:
			available_cmds["FLIP_WIND"] = true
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
			"flip_wind_available": flip_ok,
			"overwatch_targets": ow_pts,
		}
	var law_targets: Dictionary = {}
	if st.sequence_rank <= 6 and st.flux >= 1 and not st.law_rewrite_used:
		for lk: int in EWSerializer.LAW_TO_STR.keys():
			var lpts: Array = []
			for lp in EWQueries.get_law_rewrite_valid_targets(st, lk):
				lpts.append([lp.x, lp.y])
			law_targets[String(EWSerializer.LAW_TO_STR[lk])] = lpts
			if not lpts.is_empty():
				available_cmds["REWRITE_LAW"] = true
	var cmd_list: Array[String] = []
	for ck in available_cmds.keys():
		cmd_list.append(String(ck))
	cmd_list.sort()
	return {
		"playable": true,
		"beat": beat_name,
		"available_commands": cmd_list,
		"valid_dirs": ["N", "E", "S", "W"],
		"flux": st.flux,
		"sequence_rank": st.sequence_rank,
		"overwatch_used_this_turn": st.overwatch_used_this_turn,
		"law_rewrite_used": st.law_rewrite_used,
		"law_rewrite_targets": law_targets,
		"skill_dir_modes": skill_dir_modes,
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
		"hash_hex": st.compute_hash_hex(),
		"ascii": EWSerializer.to_ascii(st),
		"state": EWSerializer.to_dict(st, true),
	}
	if not (loaded["config_clamped"] as Array).is_empty():
		out["config_clamped"] = loaded["config_clamped"]
	if include_legal:
		out["legal_actions"] = list_legal_actions(st)
	return out


static func _semantic_level_warnings(st: EWState) -> Array[String]:
	var warnings: Array[String] = []
	var heroes := st.get_heroes()
	var enemies := st.get_enemies()
	if heroes.is_empty():
		warnings.append("No HERO placed on board")
	if enemies.is_empty() and st.pending_spawns.is_empty() and st.wave_schedule.is_empty():
		warnings.append("No ENEMY, pending_spawn, or wave_schedule placed on board")
	if st.require_objective_alive:
		var has_obj := false
		for b in st.bodies.values():
			if b.is_objective:
				has_obj = true
				break
		if not has_obj:
			warnings.append("require_objective_alive=true but no body has is_objective=true")
	for h in heroes:
		var reach := EWQueries.get_reachable_tiles(st, h.id)
		if reach.is_empty() and not h.rooted and not h.frozen and not h.stunned:
			warnings.append("Hero %s at %s has 0 reachable movement tiles" % [h.id, h.pos])
	return warnings


static func validate_level_file(path: String, run_bench: bool = false) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {"ok": false, "valid": false, "errors": ["Missing or nonexistent level file: " + path]}
	var txt := FileAccess.get_file_as_string(path)
	return validate_level_json(txt, run_bench)


static func validate_level_json(level_json: String, run_bench: bool = false) -> Dictionary:
	var res := EWSerializer.from_json_string(level_json, true)
	if not res["valid"]:
		return {"ok": false, "valid": false, "errors": res["errors"]}
	var st: EWState = res["state"]
	var out: Dictionary = {
		"ok": true,
		"valid": true,
		"errors": [],
		"warnings": _semantic_level_warnings(st),
		"heroes": st.get_heroes().size(),
		"enemies": st.get_enemies().size(),
		"pending_spawns": st.pending_spawns.size(),
		"wave_schedule": st.wave_schedule.size(),
		"hash": st.compute_hash(),
		"ascii": EWSerializer.to_ascii(st),
	}
	if run_bench:
		out["benchmark"] = EWBot.compare_policies(st, 8)
	return out


static func normalize_cmd(raw: Dictionary) -> Dictionary:
	return EWSerializer.deserialize_cmd(raw)


static func _extract_event_texts(events: Array) -> Array[String]:
	var texts: Array[String] = []
	for ev in events:
		if ev is Dictionary and String(ev.get("text", "")) != "":
			texts.append(String(ev["text"]))
	return texts


static func _extract_tag_list(tags: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for tk in tags.keys():
		out.append(String(tk))
	out.sort()
	return out


static func step_state(
	level_or_state: String,
	raw_cmd: Dictionary,
	config_json: String = "{}",
	include_ascii: bool = false,
	include_legal: bool = true
) -> Dictionary:
	var loaded := load_level(level_or_state, config_json)
	if not loaded["ok"]:
		return loaded
	var st: EWState = loaded["state"]
	var cmd := normalize_cmd(raw_cmd)
	var res := EWSim.simulate(st, cmd)
	var next_st: EWState = res["state"]
	var valid: bool = bool(res["valid"])
	var out: Dictionary = {
		"ok": valid,
		"valid": valid,
		"error": String(res["error"]),
		"error_code": String(res.get("error_code", "")),
		"cmd": EWSerializer.serialize_cmd(cmd),
		"chain_id": String(res.get("chain_id", "")),
		"chain_name": String(res["chain_name"]),
		"major_tags": _extract_tag_list(res["major_tags"]),
		"flux_earned": int(res["flux_earned"]),
		"round": next_st.round,
		"beat": String(EWSerializer.BEAT_TO_STR.get(next_st.beat, str(next_st.beat))),
		"flux": next_st.flux,
		"game_status": next_st.game_status,
		"status_reason": next_st.status_reason,
		"hash_before": st.compute_hash(),
		"hash_before_hex": st.compute_hash_hex(),
		"hash": next_st.compute_hash(),
		"hash_hex": next_st.compute_hash_hex(),
		"events": EWSerializer.serialize_events(res["events"]),
		"event_texts": _extract_event_texts(res["events"]),
		"diff": EWSerializer.compute_state_diff(st, next_st),
		"state": EWSerializer.to_dict(next_st, true),
	}
	if include_legal:
		out["legal_actions"] = list_legal_actions(next_st)
	if include_ascii:
		out["ascii"] = EWSerializer.to_ascii(next_st)
	return out


static func preview_action(
	level_or_state: String,
	raw_cmd: Dictionary = {},
	config_json: String = "{}",
	include_ascii: bool = false
) -> Dictionary:
	var loaded := load_level(level_or_state, config_json)
	if not loaded["ok"]:
		return loaded
	var st: EWState = loaded["state"]
	var is_end_turn := raw_cmd.is_empty() or String(raw_cmd.get("type", "")).strip_edges().to_upper() == "END_TURN"
	var res: Dictionary
	var mode_tag: String
	var norm_cmd: Dictionary = {"type": "END_TURN"}
	if is_end_turn:
		res = EWSim.preview_end_turn(st)
		mode_tag = "END_TURN_PREVIEW"
	else:
		norm_cmd = normalize_cmd(raw_cmd)
		res = EWSim.simulate(st, norm_cmd)
		mode_tag = "CMD_PREVIEW"
	var next_st: EWState = res["state"]
	var valid: bool = bool(res["valid"])
	var out: Dictionary = {
		"ok": valid,
		"valid": valid,
		"mode": mode_tag,
		"cmd": EWSerializer.serialize_cmd(norm_cmd),
		"error": String(res["error"]),
		"error_code": String(res.get("error_code", "")),
		"chain_id": String(res.get("chain_id", "")),
		"chain_name": String(res["chain_name"]),
		"major_tags": _extract_tag_list(res["major_tags"]),
		"flux_earned": int(res["flux_earned"]),
		"final_status": next_st.game_status,
		"final_reason": next_st.status_reason,
		"final_round": next_st.round,
		"final_flux": next_st.flux,
		"hash": next_st.compute_hash(),
		"hash_hex": next_st.compute_hash_hex(),
		"events": EWSerializer.serialize_events(res["events"]),
		"event_texts": _extract_event_texts(res["events"]),
		"diff": EWSerializer.compute_state_diff(st, next_st),
	}
	if include_ascii:
		out["ascii"] = EWSerializer.to_ascii(next_st)
	return out


static func replay_commands(
	level: String,
	cmds: Array,
	config_json: String = "{}",
	include_final_state: bool = false,
	include_legal: bool = false
) -> Dictionary:
	var loaded := load_level(level, config_json)
	if not loaded["ok"]:
		return loaded
	var initial_st: EWState = loaded["state"]
	var st: EWState = initial_st
	var trace: Array = []
	var all_valid := true
	var failed_step := -1
	var fail_error := ""
	var fail_code := ""

	for i in range(cmds.size()):
		if not (cmds[i] is Dictionary):
			all_valid = false
			failed_step = i + 1
			fail_error = "Command at step %d must be a JSON object" % (i + 1)
			fail_code = "INVALID_COMMAND_FORMAT"
			break
		var raw_cmd: Dictionary = cmds[i]
		var cmd := normalize_cmd(raw_cmd)
		var res := EWSim.simulate(st, cmd)
		var next_st: EWState = res["state"]
		var valid: bool = bool(res["valid"])
		trace.append({
			"step": i + 1,
			"cmd": EWSerializer.serialize_cmd(cmd),
			"valid": valid,
			"error": String(res["error"]),
			"error_code": String(res.get("error_code", "")),
			"chain_id": String(res.get("chain_id", "")),
			"chain_name": String(res["chain_name"]),
			"major_tags": _extract_tag_list(res["major_tags"]),
			"flux_earned": int(res["flux_earned"]),
			"round": next_st.round,
			"beat": String(EWSerializer.BEAT_TO_STR.get(next_st.beat, str(next_st.beat))),
			"flux": next_st.flux,
			"game_status": next_st.game_status,
			"hash": next_st.compute_hash(),
			"hash_hex": next_st.compute_hash_hex(),
			"events": EWSerializer.serialize_events(res["events"]),
			"event_texts": _extract_event_texts(res["events"]),
			"diff": EWSerializer.compute_state_diff(st, next_st),
		})
		if valid:
			st = next_st
		else:
			all_valid = false
			failed_step = i + 1
			fail_error = String(res["error"])
			fail_code = String(res.get("error_code", ""))
			break

	var out: Dictionary = {
		"ok": all_valid,
		"all_valid": all_valid,
		"failed_step": failed_step,
		"error": fail_error,
		"error_code": fail_code,
		"steps_executed": trace.size(),
		"final_status": st.game_status,
		"final_reason": st.status_reason,
		"final_round": st.round,
		"final_beat": String(EWSerializer.BEAT_TO_STR.get(st.beat, str(st.beat))),
		"final_flux": st.flux,
		"final_hash": st.compute_hash(),
		"final_hash_hex": st.compute_hash_hex(),
		"replay_envelope": EWSerializer.replay_to_dict(
			initial_st,
			cmds if all_valid else cmds.slice(0, maxi(0, failed_step - 1)),
			st,
			{"scenario_id": initial_st.scenario_id}
		),
		"total_diff": EWSerializer.compute_state_diff(initial_st, st),
		"ascii": EWSerializer.to_ascii(st),
		"trace": trace,
	}
	if include_final_state:
		out["state"] = EWSerializer.to_dict(st, true)
	if include_legal:
		out["legal_actions"] = list_legal_actions(st)
	return out


static func recommend_actions(level_or_state: String, top_k: int = 5, config_json: String = "{}") -> Dictionary:
	var loaded := load_level(level_or_state, config_json)
	if not loaded["ok"]:
		return loaded
	var st: EWState = loaded["state"]
	var recs := EWBot.recommend_actions(st, top_k)
	return {
		"ok": true,
		"level": st.scenario_id,
		"round": st.round,
		"beat": String(EWSerializer.BEAT_TO_STR.get(st.beat, str(st.beat))),
		"flux": st.flux,
		"hash": st.compute_hash(),
		"recommendations": recs,
	}


static func simulate_campaign(
	config_json: String = "{}",
	draft_plan_json: String = "[]",
	max_rounds: int = 10,
	seed_offset: int = 0
) -> Dictionary:
	EWStorage.install_scenario_loader()
	var cfg_dict: Dictionary = {}
	if config_json != "" and config_json != "{}":
		var parsed_cfg: Variant = JSON.parse_string(config_json)
		if not (parsed_cfg is Dictionary):
			return {"ok": false, "errors": ["Invalid config_json object"]}
		cfg_dict = parsed_cfg
		var test_cfg := EWConfig.new()
		var chk := test_cfg.apply_dict_checked(cfg_dict)
		if not bool(chk["ok"]):
			return {"ok": false, "errors": ["Unknown EWConfig keys: " + ", ".join(chk["unknown_keys"])], "valid_keys": EWConfig.get_all_keys()}

	var custom_drafts: Array = []
	if draft_plan_json != "" and draft_plan_json != "[]":
		var parsed_dp: Variant = JSON.parse_string(draft_plan_json)
		if not (parsed_dp is Array):
			return {"ok": false, "errors": ["draft_plan_json must be a JSON array"]}
		custom_drafts = parsed_dp

	var default_drafts := [
		{"relic": "LIGHTNING_PLATE", "hero": "hero_kael"},
		{"relic": "CINDER_WICK", "hero": "hero_sol"},
		{"relic": "GALVANIC_CHALICE", "hero": "hero_vela"},
	]
	var camp := EWCampaign.new()
	var exp_st := camp.start_new(seed_offset)
	var stages_out: Array = []
	var fam_totals: Dictionary = {}
	var wins := 0
	var relics_drafted := 0

	for s_idx in range(EWCampaign.STAGES.size()):
		if not cfg_dict.is_empty():
			exp_st.config.apply_dict(cfg_dict)
			exp_st.flux = clampi(exp_st.flux, 0, exp_st.config.max_flux)
		var det := EWBot.run_match_detailed(exp_st, "SYSTEMIC", max_rounds)
		var em: Dictionary = det["metrics"]
		var end_st: EWState = det["final_state"]
		var won := String(em["status"]) == "VICTORY"
		if won:
			wins += 1
		var fams: Dictionary = em["reaction_families"]
		for fk in fams.keys():
			fam_totals[fk] = int(fam_totals.get(fk, 0)) + int(fams[fk])

		var draft_taken := "NONE"
		if s_idx < EWCampaign.STAGES.size() - 1 and won:
			var rid := ""
			var hid := ""
			if s_idx < custom_drafts.size() and custom_drafts[s_idx] is Dictionary:
				var plan_step: Dictionary = custom_drafts[s_idx]
				if not bool(plan_step.get("rest", false)):
					rid = String(plan_step.get("relic", ""))
					hid = String(plan_step.get("hero", "hero_kael"))
			else:
				var rest_instead := int(em["hero_hp_left"]) <= 5
				if not rest_instead and s_idx < default_drafts.size():
					rid = String(default_drafts[s_idx]["relic"])
					hid = String(default_drafts[s_idx]["hero"])
			if rid != "":
				relics_drafted += 1
				draft_taken = "RELIC:%s->%s" % [rid, hid]
			else:
				draft_taken = "REST_AND_REFORGE"
			exp_st = camp.advance_after_victory(end_st, rid, hid)

		stages_out.append({
			"stage": s_idx + 1,
			"scenario_id": end_st.scenario_id,
			"sequence_rank": end_st.sequence_rank,
			"status": em["status"],
			"rounds": em["rounds"],
			"hero_hp_left": em["hero_hp_left"],
			"flux_earned": em["flux_earned"],
			"reaction_families": fams,
			"draft_taken": draft_taken,
		})
		if not won:
			break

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
	return {
		"ok": true,
		"all_won": wins == EWCampaign.STAGES.size(),
		"wins": wins,
		"total_stages": EWCampaign.STAGES.size(),
		"relics_drafted": relics_drafted,
		"total_rounds": camp.total_rounds,
		"active_axes": fam_totals.size(),
		"reaction_families": fam_totals,
		"dominant_family": max_fam,
		"dominant_pct": dom_pct,
		"stages": stages_out,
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
	if not EWConfig.has_key(param_key):
		return {
			"ok": false,
			"error": "Unknown EWConfig parameter: " + param_key,
			"valid_keys": EWConfig.get_all_keys(),
		}
	var vals: Array[int] = []
	for tok in values_csv.split(","):
		var s := tok.strip_edges()
		if not s.is_valid_int():
			return {"ok": false, "error": "Invalid integer value in values_csv: " + s}
		vals.append(s.to_int())
	if vals.is_empty():
		return {"ok": false, "error": "values_csv must contain at least one integer"}

	if level == "all":
		var rows_all: Array = []
		for v in vals:
			var cfg_str := JSON.stringify({param_key: v})
			var rep := bench_level("all", cfg_str, max_rounds)
			if not rep["ok"]:
				return rep
			var stage_statuses: Dictionary = {}
			var stages_d: Dictionary = rep["stages"]
			for sc_id in stages_d.keys():
				stage_statuses[sc_id] = String(stages_d[sc_id]["systemic"]["status"])
			rows_all.append({
				"param": param_key,
				"value": v,
				"all_pass": rep["all_pass"],
				"active_axes": rep["active_axes"],
				"dominant_family": rep["dominant_family"],
				"dominant_pct": rep["dominant_pct"],
				"stage_statuses": stage_statuses,
			})
		return {"ok": true, "level": "all", "param": param_key, "sweep": rows_all}

	var loaded := load_level(level)
	if not loaded["ok"]:
		return loaded
	var base_st: EWState = loaded["state"]
	var rows: Array = []
	for v in vals:
		var st := base_st.clone()
		var chk := st.config.apply_dict_checked({param_key: v})
		st.flux = clampi(st.flux, 0, st.config.max_flux)
		var cmp := EWBot.compare_policies(st, max_rounds)
		rows.append({
			"param": param_key,
			"value": v,
			"applied_value": int(st.config.get("coating_duration" if param_key == "wet_duration" else param_key)),
			"clamped": not (chk["clamped"] as Array).is_empty(),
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


static func create_level(level_id: String, level_json: String, dry_run: bool = false) -> Dictionary:
	var clean_id := level_id.strip_edges().replace("/", "_").replace("..", "_").replace(".json", "")
	if clean_id.is_empty():
		return {"ok": false, "error": "level_id must not be empty"}
	var parsed := EWSerializer.from_json_string(level_json, true)
	if not parsed["valid"]:
		return {"ok": false, "errors": parsed["errors"]}
	var st: EWState = parsed["state"]
	st.scenario_id = clean_id
	var out_path := EWSerializer.LEVELS_DIR.path_join(clean_id + ".json")
	if dry_run:
		return {
			"ok": true,
			"dry_run": true,
			"path": out_path,
			"warnings": _semantic_level_warnings(st),
			"hash": st.compute_hash(),
			"ascii": EWSerializer.to_ascii(st),
		}
	var saved := EWStorage.save_level(st, out_path, false)
	if not saved.get("ok", false):
		return saved
	return {
		"ok": true,
		"dry_run": false,
		"path": out_path,
		"warnings": _semantic_level_warnings(st),
		"hash": st.compute_hash(),
		"ascii": EWSerializer.to_ascii(st),
	}


static func export_level(level: String, out_path: String, include_runtime: bool = false) -> Dictionary:
	if out_path.is_empty():
		return {"ok": false, "error": "Missing out_path"}
	var loaded := load_level(level)
	if not loaded["ok"]:
		return loaded
	var st: EWState = loaded["state"]
	var saved := EWStorage.save_level(st, out_path, include_runtime)
	if not saved.get("ok", false):
		return saved
	return {"ok": true, "path": out_path, "hash": st.compute_hash()}


static func _merge_patch_dict(base: Dictionary, patch: Dictionary) -> Dictionary:
	var res := base.duplicate(true)
	for k in patch.keys():
		var v: Variant = patch[k]
		if v == null:
			res.erase(k)
		elif v is Dictionary and res.has(k) and res[k] is Dictionary:
			res[k] = _merge_patch_dict(res[k] as Dictionary, v as Dictionary)
		else:
			res[k] = v
	return res


static func patch_level(level_path: String, patch_json: String, dry_run: bool = false) -> Dictionary:
	if level_path.is_empty() or not FileAccess.file_exists(level_path):
		return {"ok": false, "error": "Missing level file: " + level_path}
	var base_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(level_path))
	if not (base_parsed is Dictionary):
		return {"ok": false, "error": "Existing level file is not a valid JSON object"}
	var patch_parsed: Variant = JSON.parse_string(patch_json)
	if not (patch_parsed is Dictionary):
		return {"ok": false, "error": "patch_json must be a JSON object"}
	var merged := _merge_patch_dict(base_parsed as Dictionary, patch_parsed as Dictionary)
	var validated := EWSerializer.from_dict(merged, true)
	if not validated["valid"]:
		return {"ok": false, "errors": validated["errors"]}
	var st: EWState = validated["state"]
	if not dry_run:
		var f := FileAccess.open(level_path, FileAccess.WRITE)
		if f == null:
			return {"ok": false, "error": "Cannot write file: " + level_path}
		f.store_string(JSON.stringify(merged, "  "))
		f.close()
	return {
		"ok": true,
		"dry_run": dry_run,
		"path": level_path,
		"warnings": _semantic_level_warnings(st),
		"hash": st.compute_hash(),
		"ascii": EWSerializer.to_ascii(st),
	}


static func delete_level(level_id: String, dry_run: bool = false) -> Dictionary:
	var clean_id := level_id.strip_edges().replace("/", "_").replace("..", "_").replace(".json", "")
	if clean_id.is_empty():
		return {"ok": false, "error": "level_id must not be empty"}
	var target_path := EWSerializer.LEVELS_DIR.path_join(clean_id + ".json")
	if not FileAccess.file_exists(target_path):
		return {"ok": false, "error": "Custom level not found: " + target_path}
	if dry_run:
		return {"ok": true, "dry_run": true, "would_delete": target_path}
	var err := DirAccess.remove_absolute(ProjectSettings.globalize_path(target_path))
	if err != OK:
		return {"ok": false, "error": "Failed to delete %s (code %d)" % [target_path, err]}
	return {"ok": true, "dry_run": false, "deleted": target_path}


static func _session_path(session_id: String) -> String:
	var clean := session_id.strip_edges().replace("/", "_").replace("..", "_").replace(".json", "")
	if clean.is_empty():
		clean = "default"
	return SESSIONS_DIR.path_join(clean + ".json")


static func _save_session_doc(path: String, doc: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SESSIONS_DIR))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(doc, "  "))
	f.close()
	return true


static func _load_session_doc(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


static func session_cmd(action: String, session_id: String = "default", payload: Dictionary = {}) -> Dictionary:
	var act := action.strip_edges().to_lower()
	var spath := _session_path(session_id)
	match act:
		"list":
			var out_ids: Array[String] = []
			var d := DirAccess.open(SESSIONS_DIR)
			if d != null:
				d.list_dir_begin()
				var fn := d.get_next()
				while fn != "":
					if not d.current_is_dir() and fn.ends_with(".json"):
						out_ids.append(fn.get_basename())
					fn = d.get_next()
				d.list_dir_end()
			out_ids.sort()
			return {"ok": true, "sessions": out_ids}

		"delete":
			if not FileAccess.file_exists(spath):
				return {"ok": false, "error": "Session not found: " + session_id}
			var err := DirAccess.remove_absolute(ProjectSettings.globalize_path(spath))
			return {"ok": err == OK, "deleted": session_id}

		"start":
			var lvl := String(payload.get("level", "aqueduct_trial"))
			var cfg := String(payload.get("config", "{}"))
			var loaded := load_level(lvl, cfg)
			if not loaded["ok"]:
				return loaded
			var st: EWState = loaded["state"]
			var st_dict := EWSerializer.to_dict(st, true)
			var doc := {
				"session_id": session_id,
				"level": lvl,
				"initial_state": st_dict,
				"state": st_dict,
				"history": [],
			}
			if not _save_session_doc(spath, doc):
				return {"ok": false, "error": "Failed to persist session: " + spath}
			return {
				"ok": true,
				"session_id": session_id,
				"step_count": 0,
				"hash": st.compute_hash(),
				"ascii": EWSerializer.to_ascii(st),
				"legal_actions": list_legal_actions(st),
			}

		"inspect":
			var doc := _load_session_doc(spath)
			if doc.is_empty():
				return {"ok": false, "error": "Session not found: " + session_id}
			var parsed := EWSerializer.from_dict(doc["state"], false)
			if not parsed["valid"]:
				return {"ok": false, "errors": parsed["errors"]}
			var st: EWState = parsed["state"]
			return {
				"ok": true,
				"session_id": session_id,
				"level": String(doc.get("level", "")),
				"step_count": (doc.get("history", []) as Array).size(),
				"hash": st.compute_hash(),
				"ascii": EWSerializer.to_ascii(st),
				"state": doc["state"],
				"legal_actions": list_legal_actions(st),
			}

		"step":
			var doc := _load_session_doc(spath)
			if doc.is_empty():
				return {"ok": false, "error": "Session not found: " + session_id}
			var raw_cmd: Variant = payload.get("cmd", {})
			if not (raw_cmd is Dictionary) or (raw_cmd as Dictionary).is_empty():
				return {"ok": false, "error": "session step requires payload.cmd object"}
			var parsed := EWSerializer.from_dict(doc["state"], false)
			if not parsed["valid"]:
				return {"ok": false, "errors": parsed["errors"]}
			var st: EWState = parsed["state"]
			var cmd := normalize_cmd(raw_cmd as Dictionary)
			var res := EWSim.simulate(st, cmd)
			var next_st: EWState = res["state"]
			var valid: bool = bool(res["valid"])
			if valid:
				var hist: Array = doc.get("history", [])
				hist.append({"cmd": EWSerializer.serialize_cmd(cmd), "prev_state": doc["state"]})
				doc["history"] = hist
				doc["state"] = EWSerializer.to_dict(next_st, true)
				_save_session_doc(spath, doc)
			return {
				"ok": valid,
				"valid": valid,
				"session_id": session_id,
				"step_count": (doc.get("history", []) as Array).size(),
				"error": String(res["error"]),
				"error_code": String(res.get("error_code", "")),
				"cmd": EWSerializer.serialize_cmd(cmd),
				"chain_name": String(res["chain_name"]),
				"major_tags": _extract_tag_list(res["major_tags"]),
				"flux_earned": int(res["flux_earned"]),
				"events": EWSerializer.serialize_events(res["events"]),
				"event_texts": _extract_event_texts(res["events"]),
				"diff": EWSerializer.compute_state_diff(st, next_st),
				"hash": next_st.compute_hash(),
				"ascii": EWSerializer.to_ascii(next_st),
				"legal_actions": list_legal_actions(next_st),
			}

		"preview":
			var doc := _load_session_doc(spath)
			if doc.is_empty():
				return {"ok": false, "error": "Session not found: " + session_id}
			var raw_cmd: Dictionary = payload.get("cmd", {}) if payload.get("cmd", {}) is Dictionary else {}
			return preview_action(JSON.stringify(doc["state"]), raw_cmd, "{}", bool(payload.get("ascii", true)))

		"recommend":
			var doc := _load_session_doc(spath)
			if doc.is_empty():
				return {"ok": false, "error": "Session not found: " + session_id}
			return recommend_actions(JSON.stringify(doc["state"]), int(payload.get("top_k", 5)))

		"undo":
			var doc := _load_session_doc(spath)
			if doc.is_empty():
				return {"ok": false, "error": "Session not found: " + session_id}
			var hist: Array = doc.get("history", [])
			if hist.is_empty():
				return {"ok": false, "error": "Nothing to undo in session: " + session_id}
			var last_entry: Dictionary = hist.pop_back()
			doc["state"] = last_entry["prev_state"]
			doc["history"] = hist
			_save_session_doc(spath, doc)
			var st: EWState = EWSerializer.from_dict(doc["state"], false)["state"]
			return {
				"ok": true,
				"session_id": session_id,
				"step_count": hist.size(),
				"reverted_cmd": last_entry["cmd"],
				"hash": st.compute_hash(),
				"ascii": EWSerializer.to_ascii(st),
				"legal_actions": list_legal_actions(st),
			}

		"reset":
			var doc := _load_session_doc(spath)
			if doc.is_empty():
				return {"ok": false, "error": "Session not found: " + session_id}
			doc["state"] = doc["initial_state"]
			doc["history"] = []
			_save_session_doc(spath, doc)
			var st: EWState = EWSerializer.from_dict(doc["state"], false)["state"]
			return {
				"ok": true,
				"session_id": session_id,
				"step_count": 0,
				"hash": st.compute_hash(),
				"ascii": EWSerializer.to_ascii(st),
				"legal_actions": list_legal_actions(st),
			}

		_:
			return {
				"ok": false,
				"error": "Unknown session action: " + action,
				"supported_actions": ["start", "inspect", "step", "preview", "recommend", "undo", "reset", "list", "delete"],
			}


static func dispatch_rpc(req: Dictionary) -> Dictionary:
	## Unified JSON-RPC / JSONL operation dispatcher shared by persistent REPL and automation harnesses.
	var op := String(req.get("op", "")).strip_edges().to_lower()
	match op:
		"ping":
			return {"ok": true, "pong": true, "schema_version": EWSerializer.SCHEMA_VERSION}
		"schema":
			return get_schema()
		"list":
			return list_levels()
		"inspect":
			return inspect_level(
				String(req.get("level", "aqueduct_trial")),
				JSON.stringify(req["config"]) if req.get("config", null) is Dictionary else String(req.get("config", "{}")),
				bool(req.get("include_legal", true))
			)
		"step":
			var lvl_or_st := JSON.stringify(req["state"]) if req.get("state", null) is Dictionary else String(req.get("level", "aqueduct_trial"))
			var cfg_s := JSON.stringify(req["config"]) if req.get("config", null) is Dictionary else String(req.get("config", "{}"))
			var cmd_d: Dictionary = req["cmd"] if req.get("cmd", null) is Dictionary else {}
			return step_state(lvl_or_st, cmd_d, cfg_s, bool(req.get("ascii", false)), bool(req.get("include_legal", true)))
		"preview":
			var lvl_or_st := JSON.stringify(req["state"]) if req.get("state", null) is Dictionary else String(req.get("level", "aqueduct_trial"))
			var cfg_s := JSON.stringify(req["config"]) if req.get("config", null) is Dictionary else String(req.get("config", "{}"))
			var cmd_d: Dictionary = req["cmd"] if req.get("cmd", null) is Dictionary else {}
			return preview_action(lvl_or_st, cmd_d, cfg_s, bool(req.get("ascii", false)))
		"recommend":
			var lvl_or_st := JSON.stringify(req["state"]) if req.get("state", null) is Dictionary else String(req.get("level", "aqueduct_trial"))
			var cfg_s := JSON.stringify(req["config"]) if req.get("config", null) is Dictionary else String(req.get("config", "{}"))
			return recommend_actions(lvl_or_st, int(req.get("top_k", 5)), cfg_s)
		"replay":
			var cmds_arr: Array = req["commands"] if req.get("commands", null) is Array else []
			var cfg_s := JSON.stringify(req["config"]) if req.get("config", null) is Dictionary else String(req.get("config", "{}"))
			return replay_commands(
				String(req.get("level", "puzzle_thunder_ice")),
				cmds_arr,
				cfg_s,
				bool(req.get("include_final_state", false)),
				bool(req.get("include_legal", false))
			)
		"validate":
			if req.has("json"):
				var j_str := JSON.stringify(req["json"]) if req["json"] is Dictionary else String(req["json"])
				return validate_level_json(j_str, bool(req.get("run_bench", false)))
			return validate_level_file(String(req.get("level", "")), bool(req.get("run_bench", false)))
		"create":
			var j_str := JSON.stringify(req["json"]) if req.get("json", null) is Dictionary else String(req.get("json", ""))
			return create_level(String(req.get("id", "")), j_str, bool(req.get("dry_run", false)))
		"patch":
			var p_str := JSON.stringify(req["patch"]) if req.get("patch", null) is Dictionary else String(req.get("patch", "{}"))
			return patch_level(String(req.get("level", "")), p_str, bool(req.get("dry_run", false)))
		"delete":
			return delete_level(String(req.get("id", "")), bool(req.get("dry_run", false)))
		"export":
			return export_level(String(req.get("level", "aqueduct_trial")), String(req.get("out", "")), bool(req.get("include_runtime", false)))
		"bench":
			var cfg_s := JSON.stringify(req["config"]) if req.get("config", null) is Dictionary else String(req.get("config", "{}"))
			return bench_level(String(req.get("level", "aqueduct_trial")), cfg_s, int(req.get("max_rounds", 10)))
		"campaign":
			var cfg_s := JSON.stringify(req["config"]) if req.get("config", null) is Dictionary else String(req.get("config", "{}"))
			var dp_s := JSON.stringify(req["draft_plan"]) if req.get("draft_plan", null) is Array else String(req.get("draft_plan", "[]"))
			return simulate_campaign(cfg_s, dp_s, int(req.get("max_rounds", 10)), int(req.get("seed_offset", 0)))
		"sweep":
			return sweep_param(
				String(req.get("level", "bridge_ambush")),
				String(req.get("param", "overload_damage")),
				String(req.get("values", "1,2,3")),
				int(req.get("max_rounds", 10))
			)
		"session":
			return session_cmd(String(req.get("action", "inspect")), String(req.get("session_id", "default")), req)
		"smoke":
			return run_smoke_check()
		"verify_replay", "verify-replay":
			var rep_in := JSON.stringify(req["replay"]) if req.get("replay", null) is Dictionary else String(req.get("replay", ""))
			return verify_replay(rep_in)
		"inspect_save", "inspect-save":
			var sv_in := JSON.stringify(req["save"]) if req.get("save", null) is Dictionary else String(req.get("save", EWStorage.ACTIVE_RUN_PATH))
			return inspect_save(sv_in, bool(req.get("verify_replay", false)))
		"audit_contracts", "audit-contracts":
			return audit_contracts()
		_:
			return {
				"ok": false,
				"error": "Unknown op: " + op,
				"supported_ops": [
					"ping", "schema", "list", "inspect", "step", "preview", "recommend",
					"replay", "verify_replay", "inspect_save", "audit_contracts",
					"validate", "create", "patch", "delete", "export",
					"bench", "campaign", "sweep", "session", "smoke", "quit"
				],
			}


static func _parse_json_or_file(path_or_json: String) -> Dictionary:
	var trimmed := path_or_json.strip_edges()
	if trimmed.is_empty():
		return {"ok": false, "error": "Empty path_or_json input"}
	if trimmed.begins_with("{"):
		var parsed: Variant = JSON.parse_string(trimmed)
		if not (parsed is Dictionary):
			return {"ok": false, "error": "Invalid inline JSON object"}
		return {"ok": true, "data": parsed as Dictionary, "source": "inline"}
	var loaded := EWStorage.read_json_file(trimmed)
	if not bool(loaded.get("ok", false)):
		return loaded
	return {"ok": true, "data": loaded["data"] as Dictionary, "source": trimmed}


static func verify_replay(replay_path_or_json: String) -> Dictionary:
	## Deterministically replays an ew_replay or ew_run_save JSON envelope and checks 64-bit hash parity.
	EWStorage.install_scenario_loader()
	var src := _parse_json_or_file(replay_path_or_json)
	if not bool(src.get("ok", false)):
		return {"ok": false, "valid": false, "errors": [String(src.get("error", "Read failed"))]}
	var res := EWSerializer.verify_replay_dict(src["data"] as Dictionary)
	res.erase("final_state")
	res["source"] = src["source"]
	return res


static func inspect_save(save_path_or_json: String = EWStorage.ACTIVE_RUN_PATH, check_replay: bool = false) -> Dictionary:
	## Validates and summarizes an ew_run_save Expedition save file or inline JSON payload.
	EWStorage.install_scenario_loader()
	var src := _parse_json_or_file(save_path_or_json)
	if not bool(src.get("ok", false)):
		return {"ok": false, "valid": false, "errors": [String(src.get("error", "Save not found"))]}
	var raw_dict: Dictionary = src["data"] as Dictionary
	var loaded := EWSerializer.run_save_from_dict(raw_dict)
	if not bool(loaded.get("valid", false)):
		return {"ok": false, "valid": false, "errors": loaded.get("errors", []), "source": src["source"]}
	var camp := EWCampaign.from_dict(loaded["campaign_dict"] as Dictionary)
	var st: EWState = loaded["state"] as EWState
	var cmds: Array = loaded.get("command_log", [])
	var out: Dictionary = {
		"ok": true,
		"valid": true,
		"source": src["source"],
		"hash_match": bool(loaded.get("hash_match", true)),
		"state_hash_hex": String(loaded.get("state_hash_hex", "")),
		"scenario_id": st.scenario_id,
		"round": st.round,
		"game_status": st.game_status,
		"sequence_rank": st.sequence_rank,
		"command_log_len": cmds.size(),
		"campaign": camp.to_dict(),
	}
	if check_replay:
		var rep := EWSerializer.verify_replay_dict(raw_dict)
		rep.erase("final_state")
		out["replay_verification"] = rep
		out["ok"] = bool(rep.get("ok", false))
	return out


static func audit_contracts() -> Dictionary:
	## Live in-engine architecture contract verifier covering registries, hooks, 64-bit hash,
	## EWEvents catalog purity, EWLocale coverage, and EWTimeline A/V determinism.
	EWStorage.install_scenario_loader()
	var errors: Array[String] = []
	errors.append_array(EWRelics.validate_registry())

	for ek_raw in EWTypes.ENEMIES.keys():
		var ek := String(ek_raw)
		var ed: Dictionary = EWTypes.ENEMIES[ek]
		var role := String(ed.get("ai_role", ""))
		var mode := String(ed.get("intent_mode", ""))
		if not (role in EWTypes.AI_ROLES):
			errors.append("Enemy '%s' has unknown ai_role '%s'" % [ek, role])
		if not (mode in EWTypes.ENEMY_INTENT_MODES):
			errors.append("Enemy '%s' has unknown intent_mode '%s'" % [ek, mode])
		if mode == "ALTERNATING_PHASES" and (ed.get("phases", []) as Array).is_empty():
			errors.append("Enemy '%s' uses ALTERNATING_PHASES with empty phases[]" % ek)

	# 64-bit config hash sensitivity across every registered config key
	var base_cfg := EWConfig.new()
	var base_ch := base_cfg.mix_hash64(12345)
	for spec in EWConfig.get_param_specs_with_defaults():
		var k := String(spec["key"])
		var c2 := base_cfg.clone()
		var cur := int(c2.get(k))
		var alt := cur + 1 if cur < int(spec["max"]) else cur - 1
		c2.set(k, alt)
		if c2.mix_hash64(12345) == base_ch:
			errors.append("EWConfig.mix_hash64() insensitive to key '%s'" % k)

	# EWLocale English coverage for every machine error_code & chain_id
	for ec in EWSim.ERROR_CODES:
		if not EWLocale.ERROR_EN.has(ec):
			errors.append("EWLocale.ERROR_EN missing error_code '%s'" % ec)
	for cid in EWEvents.CHAIN_LABELS.keys():
		if not EWLocale.CHAIN_EN.has(cid):
			errors.append("EWLocale.CHAIN_EN missing chain_id '%s'" % String(cid))

	# Event catalog purity & timeline compilation on live END_TURN across all built-in scenarios
	var events_audited := 0
	for sc in EWScenarios.get_scenario_list():
		var sid := String(sc["id"])
		var st := EWScenarios.build(sid)
		var er := EWSim.simulate(st, {"type": "END_TURN"})
		var evs: Array = er.get("events", [])
		events_audited += evs.size()
		for e_err in EWEvents.validate_events(evs):
			errors.append("%s: %s" % [sid, e_err])
		var tl := EWTimeline.compile(evs, String(er.get("chain_name", "")))
		if (tl["cues"] as Array).size() != evs.size():
			errors.append("%s: EWTimeline cue count mismatch" % sid)

	return {
		"ok": errors.is_empty(),
		"error_count": errors.size(),
		"errors": errors,
		"relic_hooks_count": EWRelics.HOOK_REGISTRY.size(),
		"enemy_archetypes_count": EWTypes.ENEMIES.size(),
		"event_types_count": EWEvents.CATALOG.size(),
		"config_keys_verified": EWConfig.get_param_specs_with_defaults().size(),
		"events_audited": events_audited,
		"locales": EWLocale.SUPPORTED_LOCALES,
	}


static func run_smoke_check() -> Dictionary:
	EWStorage.install_scenario_loader()
	var checks: Array = []
	var failures: Array = []
	for sc in EWScenarios.get_scenario_list():
		var sc_id := String(sc["id"])
		var st := EWScenarios.build(sc_id)
		var roundtrip := EWSerializer.from_json_string(EWSerializer.to_json_string(st, true), false)
		var ok: bool = bool(roundtrip["valid"]) and roundtrip["state"].compute_hash() == st.compute_hash()
		checks.append({"scenario": sc_id, "roundtrip_ok": ok, "hash": st.compute_hash(), "hash_hex": st.compute_hash_hex()})
		if not ok:
			failures.append(sc_id)
	for cl in EWStorage.list_custom_levels():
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
