class_name EWTestTier3Toolchain
extends RefCounted

## Tier 3.6: Agent-Native Toolchain, Machine Error Codes, Diffs, Sessions, REPL RPC & Formatters


static func get_test_names() -> Array[String]:
	return [
		"test_ai_toolchain_schema_and_inspect",
		"test_machine_error_codes_and_cmd_normalization",
		"test_step_preview_replay_diff_and_events",
		"test_recommend_campaign_sweep_and_validation",
		"test_stateful_sessions_and_rpc_dispatch",
		"test_ui_inspector_formatters",
		"test_foundation_contracts_and_64bit_hash",
		"test_campaign_run_save_and_replay_verifier",
		"test_timeline_projection_locale_and_input_fsm",
	]


static func test_ai_toolchain_schema_and_inspect(t: EWTestCtx) -> void:
	var sch := EWAgentTools.get_schema()
	t.check(bool(sch.get("ok", false)) and int(sch.get("schema_version", 0)) == 5,
		"Toolchain: EWAgentTools.get_schema() returns v5 schema")
	t.check(sch.has("enemies_detail") and sch.has("skills_detail") and sch.has("command_schema") and sch.has("error_codes"),
		"Toolchain: get_schema() exposes full entity details, command_schema & error_codes")
	t.check((sch.get("config_specs", []) as Array).size() >= 25,
		"Toolchain: get_schema() exposes full config_specs with defaults")

	var lst := EWAgentTools.list_levels()
	t.check(bool(lst.get("ok", false)) and (lst["tutorials"] as Array).size() == 6,
		"Toolchain: list_levels() exposes builtin scenarios, custom levels & 6 tutorials")
	var bad_load := EWAgentTools.load_level("nonexistent_scenario_xyz")
	t.check(not bool(bad_load.get("ok", true)),
		"Toolchain: load_level() rejects unknown scenario ID instead of silent fallback")
	var bad_cfg := EWAgentTools.load_level("aqueduct_trial", "{\"bogus_param\": 99}")
	t.check(not bool(bad_cfg.get("ok", true)) and (bad_cfg.get("unknown_keys", []) as Array).has("bogus_param"),
		"Toolchain: load_level() rejects unknown EWConfig keys loudly")

	var insp := EWAgentTools.inspect_level("boss_furnace")
	t.check(bool(insp.get("ok", false)), "Toolchain: inspect_level(boss_furnace) succeeds")
	var legal: Dictionary = insp["legal_actions"]
	t.check(legal.has("law_rewrite_targets") and not (legal["law_rewrite_targets"] as Dictionary).is_empty(),
		"Toolchain: list_legal_actions exposes Seq 6 law_rewrite_targets")
	t.check(legal.has("available_commands") and legal.has("skill_dir_modes"),
		"Toolchain: list_legal_actions exposes available_commands and skill_dir_modes")
	var kael_act: Dictionary = legal["heroes"]["hero_kael"]
	t.check(kael_act.has("flux_shift_targets") and kael_act.has("empowerable_skills"),
		"Toolchain: list_legal_actions exposes flux_shift_targets and empowerable_skills")

	var insp_tut := EWAgentTools.inspect_level("tut_02_beats")
	t.check(bool(insp_tut.get("ok", false)) and str(insp_tut.get("ascii", "")).find("第 2 課") >= 0,
		"Toolchain: inspect_level() supports tutorial lesson IDs directly")
	var st_stun_chk := EWScenarios.build("aqueduct_trial")
	st_stun_chk.bodies["hero_kael"].stunned = true
	var leg_stun := EWAgentTools.list_legal_actions(st_stun_chk)
	t.check((leg_stun["heroes"]["hero_kael"]["skills"] as Dictionary).is_empty(),
		"Toolchain: list_legal_actions() omits skills for stunned hero")

	var st_pulse: EWState = EWSim.simulate(EWScenarios.build("aqueduct_trial"), {"type": "WORLD_PULSE"})["state"]
	var leg_pulse := EWAgentTools.list_legal_actions(st_pulse)
	t.check(bool(leg_pulse["playable"]) and (leg_pulse["available_commands"] as Array).has("ENEMY_EXEC"),
		"Toolchain: list_legal_actions() exposes ENEMY_EXEC during PULSE beat")

	var smk := EWAgentTools.run_smoke_check()
	t.check(bool(smk.get("ok", false)) and int(smk.get("checked", 0)) >= 16,
		"Toolchain: run_smoke_check() verifies scenarios + tutorials + custom JSONs")


static func test_machine_error_codes_and_cmd_normalization(t: EWTestCtx) -> void:
	var st := EWScenarios.build("aqueduct_trial")
	var r_unk := EWSim.simulate(st, {"type": "NO_SUCH_CMD"})
	t.check(not r_unk["valid"] and String(r_unk.get("error_code", "")) == "UNKNOWN_COMMAND",
		"ErrorCode: UNKNOWN_COMMAND emitted for bogus command")
	var r_beat := EWSim.simulate(st, {"type": "ENEMY_EXEC"})
	t.check(not r_beat["valid"] and String(r_beat.get("error_code", "")) == "INVALID_BEAT",
		"ErrorCode: INVALID_BEAT emitted for out-of-order beat")
	st.flux = 0
	var r_flux := EWSim.simulate(st, {"type": "FLUX_SHIFT", "body_id": "hero_kael", "target": Vector2i(2, 4)})
	t.check(not r_flux["valid"] and String(r_flux.get("error_code", "")) == "INSUFFICIENT_FLUX",
		"ErrorCode: INSUFFICIENT_FLUX emitted at 0 Flux")

	# Verify normalize_cmd maps string law_kind ("BRITTLE"/"METALLIC") properly instead of corrupting to 0!
	var n_brittle := EWAgentTools.normalize_cmd({"type": "rewrite_law", "law_kind": "BRITTLE", "target": [3, 2]})
	t.check(String(n_brittle["type"]) == "REWRITE_LAW" and int(n_brittle["law_kind"]) == EWTypes.LawKind.BRITTLE,
		"NormalizeCmd: maps string law_kind='BRITTLE' -> LawKind.BRITTLE (1)")
	var n_metal := EWAgentTools.normalize_cmd({"type": "REWRITE_LAW", "law_kind": "METALLIC", "target": []})
	t.check(int(n_metal["law_kind"]) == EWTypes.LawKind.METALLIC and n_metal["target"] == Vector2i(-1, -1),
		"NormalizeCmd: maps 'METALLIC' -> 2 and safely handles empty target array")

	var st_boss := EWScenarios.build("boss_furnace")
	var boss_legal := EWAgentTools.list_legal_actions(st_boss)
	var brittle_pts: Array = boss_legal["law_rewrite_targets"]["BRITTLE"]
	var target_pt: Array = brittle_pts[0]
	for pt in brittle_pts:
		var tb := st_boss.body_at(Vector2i(int(pt[0]), int(pt[1])))
		if tb != null:
			target_pt = pt
			break
	var step_law := EWAgentTools.step_state(
		EWSerializer.to_json_string(st_boss, true),
		{"type": "REWRITE_LAW", "law_kind": "BRITTLE", "target": target_pt}
	)
	t.check(bool(step_law["ok"]) and (step_law["diff"]["body_status_changes"] as Array).size() >= 1,
		"StepState: string law_kind='BRITTLE' applies brittle_rounds cleanly via step_state()")


static func test_step_preview_replay_diff_and_events(t: EWTestCtx) -> void:
	var prev := EWAgentTools.preview_action("aqueduct_trial", {}, "{}", true)
	t.check(bool(prev["ok"]) and String(prev["mode"]) == "END_TURN_PREVIEW",
		"Preview: empty cmd previews Beat 3+4 END_TURN cleanly")
	t.check(prev.has("diff") and prev.has("events") and not (prev["events"] as Array).is_empty(),
		"Preview: emits structured events and compact state diff")

	var step1 := EWAgentTools.step_state(
		"puzzle_flashover",
		{"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": [5, 3]},
		"{}", true, true
	)
	t.check(bool(step1["ok"]) and String(step1["game_status"]) == "VICTORY",
		"StepState: puzzle_flashover 1-action VICTORY via step_state")
	t.check(String(step1["chain_name"]) == "閃爆墜淵！" and (step1["diff"]["bodies_killed"] as Array).size() == 1,
		"StepState: diff reports killed enemy and chain_name")
	var has_structured_ev := false
	for ev in (step1["events"] as Array):
		if ev is Dictionary and String(ev.get("type", "")) == "FLASHOVER":
			has_structured_ev = true
			break
	t.check(has_structured_ev, "StepState: preserves structured event dicts (not flattened prose)")

	# Replay failure must report ok=false and failed_step accurately!
	var rep_fail := EWAgentTools.replay_commands("aqueduct_trial", [
		{"type": "SKILL", "body_id": "hero_kael", "skill_id": "UNKNOWN_BOGUS", "target": [2, 4]}
	])
	t.check(not bool(rep_fail["ok"]) and not bool(rep_fail["all_valid"]) and int(rep_fail["failed_step"]) == 1,
		"Replay: failed step sets ok=false, all_valid=false, failed_step=1")
	t.check(String(rep_fail.get("error_code", "")) == "UNKNOWN_SKILL",
		"Replay: propagates machine-readable error_code on failure")


static func test_recommend_campaign_sweep_and_validation(t: EWTestCtx) -> void:
	var rec := EWAgentTools.recommend_actions("puzzle_flashover", 3)
	t.check(bool(rec["ok"]) and (rec["recommendations"] as Array).size() >= 1,
		"Recommend: returns top-K ranked tactical commands")
	var top_cmd: Dictionary = (rec["recommendations"] as Array)[0]["cmd"]
	var verify_top := EWAgentTools.step_state("puzzle_flashover", top_cmd)
	t.check(bool(verify_top["ok"]) and String(verify_top["game_status"]) == "VICTORY",
		"Recommend: top ranked command on puzzle_flashover wins in 1 action!")

	var camp := EWAgentTools.simulate_campaign("{}", "[]", 10, 0)
	var stage_round_sum := 0
	for sr: Dictionary in (camp.get("stages", []) as Array):
		stage_round_sum += maxi(1, int(sr.get("rounds", 0)))
	t.check(bool(camp["ok"]) and bool(camp["all_won"]) and int(camp["wins"]) == 4,
		"CampaignSim: full 4-stage Expedition simulated cleanly (4/4 wins)")
	t.check(int(camp.get("total_rounds", 0)) == stage_round_sum and stage_round_sum >= 4,
		"CampaignSim: total_rounds equals sum across all simulated stages including final boss")

	var bad_sweep := EWAgentTools.sweep_param("bridge_ambush", "typo_nonexistent_key", "1,2")
	t.check(not bool(bad_sweep["ok"]) and bad_sweep.has("valid_keys"),
		"SweepParam: rejects unknown EWConfig parameter instead of silent no-op")

	var strict_val := EWSerializer.validate_dict({
		"board": {"width": 8, "height": 8, "wind": "N"},
		"config": {"bogus_key": 1},
		"surfaces": [{"pos": [1, 1], "substance": "LAVA", "phase": 9}],
		"air": [{"pos": [2, 2], "kind": "PLASMA"}],
		"bodies": [
			{"preset": "NONEXISTENT_UNIT", "id": "dup_1", "pos": [3, 3]},
			{"preset": "IRON_KNIGHT", "id": "dup_1", "pos": [4, 4]},
		],
	})
	t.check(not bool(strict_val["valid"]) and (strict_val["errors"] as Array).size() >= 5,
		"Serializer: strict validator catches bad config, substance, air, preset, and duplicate ID")


static func test_stateful_sessions_and_rpc_dispatch(t: EWTestCtx) -> void:
	var sid := "_unit_test_sess"
	var s_start := EWAgentTools.session_cmd("start", sid, {"level": "puzzle_thunder_ice"})
	t.check(bool(s_start["ok"]) and int(s_start["step_count"]) == 0, "Session: start initializes session cleanly")
	var h0: int = int(s_start["hash"])

	var s_step := EWAgentTools.session_cmd("step", sid, {
		"cmd": {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": [3, 3]}
	})
	t.check(bool(s_step["ok"]) and int(s_step["step_count"]) == 1 and int(s_step["hash"]) != h0,
		"Session: step mutates persisted session and increments step_count")

	var s_undo := EWAgentTools.session_cmd("undo", sid, {})
	t.check(bool(s_undo["ok"]) and int(s_undo["step_count"]) == 0 and int(s_undo["hash"]) == h0,
		"Session: undo restores exact initial hash")

	var s_del := EWAgentTools.session_cmd("delete", sid, {})
	t.check(bool(s_del["ok"]), "Session: delete cleans up session artifact")

	var rpc_ping := EWAgentTools.dispatch_rpc({"op": "ping"})
	t.check(bool(rpc_ping["ok"]) and bool(rpc_ping["pong"]), "RPC: ping op responds cleanly")
	var rpc_prev := EWAgentTools.dispatch_rpc({"op": "preview", "level": "aqueduct_trial"})
	t.check(bool(rpc_prev["ok"]) and String(rpc_prev["mode"]) == "END_TURN_PREVIEW",
		"RPC: preview op dispatches cleanly")

	# Verify dry_run on delete_level does not mutate disk + path traversal / builtin guards hold
	var dry_del := EWAgentTools.delete_level("bridge_ambush", true)
	t.check(bool(dry_del["ok"]) and bool(dry_del["dry_run"]) and FileAccess.file_exists("res://levels/bridge_ambush.json"),
		"Authoring: delete_level(dry_run=true) previews without deleting file")
	t.check(not bool(EWAgentTools.create_level("../evil", "{}", true)["ok"]),
		"Security: create_level rejects path-traversal level_id")
	t.check(not bool(EWAgentTools.create_level("aqueduct_trial", "{}", true)["ok"]),
		"Security: create_level refuses to shadow built-in scenario ID")
	t.check(not bool(EWAgentTools.delete_level("aqueduct_trial", true)["ok"]),
		"Security: delete_level refuses to delete built-in scenario ID")
	t.check(not bool(EWAgentTools.export_level("aqueduct_trial", "res://project.godot")["ok"]),
		"Security: export_level rejects non-json path")
	t.check(not bool(EWAgentTools.export_level("aqueduct_trial", "res://levels/builtin/aqueduct_trial.json")["ok"]),
		"Security: export_level refuses to overwrite built-in scenario")
	t.check(not bool(EWAgentTools.patch_level("res://levels/../project.godot", "{}")["ok"]),
		"Security: patch_level rejects path traversal")

	# Verify session dict-config & compact token-saving flags
	var s_cfg := EWAgentTools.session_cmd("start", "_unit_test_cfg", {
		"level": "aqueduct_trial", "config": {"max_flux": 4}, "ascii": false, "include_legal": false,
	})
	t.check(bool(s_cfg["ok"]) and not s_cfg.has("ascii") and not s_cfg.has("legal_actions"),
		"Session: start accepts dict config and honors ascii=false/include_legal=false")
	EWAgentTools.session_cmd("delete", "_unit_test_cfg", {})
	var parsed_args := EWAgentTools.parse_cli_args(PackedStringArray(["--mode=step", "--compact"]))
	t.check(String(parsed_args.get("mode", "")) == "step" and parsed_args.has("compact"),
		"CLI: shared parse_cli_args handles --key=val and boolean flags")


static func test_ui_inspector_formatters(t: EWTestCtx) -> void:
	var st_fmt := EWScenarios.build("boss_furnace")
	var tile_bb: String = EWInspectorFormatter.format_tile_inspector(st_fmt, Vector2i(3, 3))
	t.check(tile_bb.contains("地形") and tile_bb.contains("表面"),
		"UI Formatter: format_tile_inspector emits structured 4-layer BBCode")
	var sp_bb: String = EWInspectorFormatter.format_tile_inspector(st_fmt, Vector2i(6, 2))
	t.check(sp_bb.contains("無靈能"),
		"UI Formatter: Spawn Portal tooltip accurately states Iron Spike grants 0 Flux")
	var et_prev := EWSim.preview_end_turn(st_fmt)
	var et_bb: String = EWInspectorFormatter.format_end_turn_preview(et_prev)
	t.check(et_bb.contains("結束回合預演"),
		"UI Formatter: format_end_turn_preview emits end-turn BBCode summary")


static func test_foundation_contracts_and_64bit_hash(t: EWTestCtx) -> void:
	var audit := EWAgentTools.audit_contracts()
	t.check(bool(audit.get("ok", false)) and int(audit.get("error_count", -1)) == 0,
		"Contracts: audit_contracts() passes with 0 errors (%s)" % str(audit.get("errors", [])))
	var rpc_aud := EWAgentTools.dispatch_rpc({"op": "audit_contracts"})
	t.check(bool(rpc_aud.get("ok", false)), "RPC: audit_contracts op dispatches cleanly")

	var st := EWScenarios.build("boss_furnace")
	var hx1 := st.compute_hash_hex()
	t.check(hx1.length() == 16 and not hx1.begins_with("-"),
		"Hash64: compute_hash_hex() emits fixed 16-char unsigned lowercase hex (%s)" % hx1)
	var rt_json: Variant = JSON.parse_string(JSON.stringify({"h": hx1}))
	t.check(rt_json is Dictionary and String((rt_json as Dictionary)["h"]) == hx1,
		"Hash64: hex digest survives JSON round-trip losslessly")
	var st_mut := st.clone()
	st_mut.bodies["boss_furnace"].hp -= 1
	t.check(st_mut.compute_hash() != st.compute_hash() and st_mut.compute_hash_hex() != hx1,
		"Hash64: single-HP mutation changes 64-bit FNV-1a digest")

	# Pure diskless scenario registration works completely in memory
	var mem_dict := EWSerializer.to_dict(st, false)
	mem_dict["meta"]["id"] = "_mem_test_stage"
	EWScenarios.register_scenario_dict("_mem_test_stage", mem_dict)
	var mem_st := EWScenarios.build("_mem_test_stage")
	t.check(mem_st.scenario_id == "_mem_test_stage" and mem_st.get_enemies().size() == st.get_enemies().size(),
		"PureCore: EWScenarios.register_scenario_dict() builds stages disklessly in memory")
	EWScenarios.clear_cache()


static func test_campaign_run_save_and_replay_verifier(t: EWTestCtx) -> void:
	var camp := EWCampaign.new()
	var st0 := camp.start_new(42)
	var flow := EWAppFlow.new()
	flow.begin_stage(st0, false)

	# Simulate 2 actions, undo 1, confirm lockstep command_log matches exact 64-bit hash!
	var cmd1 := {"type": "MOVE", "body_id": "hero_kael", "target": Vector2i(2, 4)}
	var r1 := EWSim.simulate(st0, cmd1)
	t.check(bool(r1["valid"]), "RunSave: step 1 MOVE valid")
	flow.record_player_command(st0, cmd1)
	var st1: EWState = r1["state"]

	var cmd2 := {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 3)}
	var r2 := EWSim.simulate(st1, cmd2)
	t.check(bool(r2["valid"]), "RunSave: step 2 ARC_LANCE valid")
	flow.record_player_command(st1, cmd2)
	var undone := flow.pop_undo()
	t.check(undone != null and undone.compute_hash_hex() == st1.compute_hash_hex() and flow.command_log.size() == 1,
		"AppFlow: pop_undo() reverts state & command_log in exact lockstep")

	var re_r2 := EWSim.simulate(undone, cmd2)
	flow.record_player_command(undone, cmd2)
	var st2: EWState = re_r2["state"]
	var r_end := EWSim.simulate(st2, {"type": "END_TURN"})
	var st3: EWState = r_end["state"]
	flow.record_end_turn_committed(st3)

	# Verify EWCampaign to_dict / from_dict round-trip
	camp.hero_relics["hero_kael"].append("LIGHTNING_PLATE")
	camp.total_rounds = 3
	var camp_back := EWCampaign.from_dict(camp.to_dict())
	t.check(
		camp_back.active and camp_back.run_counter == 42 and camp_back.total_rounds == 3 and
		(camp_back.hero_relics["hero_kael"] as Array).has("LIGHTNING_PLATE"),
		"Campaign: pure to_dict()/from_dict() preserves full Expedition state"
	)

	# Verify Run Save persistence, tamper detection, inspect_save & verify_replay
	var tmp_save := "user://_unit_test_run_save.json"
	var sv_res := flow.auto_save_expedition(camp, st3, tmp_save, true)
	t.check(bool(sv_res.get("ok", false)), "RunSave: auto_save_expedition writes Schema v5 save")
	var insp := EWAgentTools.inspect_save(tmp_save, true)
	t.check(
		bool(insp.get("ok", false)) and bool(insp.get("hash_match", false)) and
		int(insp.get("command_log_len", 0)) == 3 and
		bool((insp.get("replay_verification", {}) as Dictionary).get("hash_match", false)),
		"RunSave: inspect_save(check_replay=true) verifies save & command_log 64-bit hash parity"
	)
	var rep_env := flow.build_replay_envelope(st3)
	var rep_chk := EWAgentTools.verify_replay(JSON.stringify(rep_env))
	t.check(bool(rep_chk.get("ok", false)) and String(rep_chk["final_hash_hex"]) == st3.compute_hash_hex(),
		"Replay: verify_replay() matches final 64-bit hash_hex bit-exactly")

	var tampered := flow.build_run_save(camp, st3)
	tampered["state_hash_hex"] = "0000000000000000"
	var bad_chk := EWSerializer.run_save_from_dict(tampered)
	t.check(not bool(bad_chk.get("valid", true)), "RunSave: corrupted state_hash_hex is rejected")
	EWStorage.clear_active_run(tmp_save, true)


static func test_timeline_projection_locale_and_input_fsm(t: EWTestCtx) -> void:
	# 1. Unified EWTimeline audio-visual cue sync & pentatonic pitch escalation
	var mock_evs := [
		{"type": "OVERLOAD", "pos": Vector2i(2, 2), "tiles": [Vector2i(2, 2)], "element": EWEvents.ELEM_SPARK},
		{"type": "FLASHOVER", "pos": Vector2i(3, 2), "tiles": [Vector2i(3, 2)], "element": EWEvents.ELEM_FIRE},
		{"type": "FLUX_GAIN", "pos": Vector2i(3, 2), "amount": 1, "family": "FLASHOVER_FIRE", "element": EWEvents.ELEM_ARCANE},
	]
	var tl := EWTimeline.compile(mock_evs, "炭煙閃爆！")
	var vcues: Array = tl["cues"]
	var acues: Array = tl["audio_cues"]
	t.check(
		vcues.size() == 3 and acues.size() == 4 and
		is_equal_approx(float(vcues[1]["time"]), float(acues[1]["time"])) and
		float(acues[1]["pitch"]) > float(acues[0]["pitch"]),
		"Timeline: EWTimeline guarantees exact visual/audio cue time parity & pentatonic pitch escalation"
	)

	# 2. EWBoardSkin coordinate projection round-trip across all 64 tiles
	var skin := EWSchematicSkin.new()
	var lay := skin.compute_layout(Vector2(900, 700), 8, 8, Vector2.ZERO)
	var org: Vector2 = lay["origin"]
	var ts: float = float(lay["tile_size"])
	var proj_ok := true
	for y in range(8):
		for x in range(8):
			var c := Vector2i(x, y)
			var ctr := skin.tile_to_center(c, org, ts)
			if skin.screen_to_tile(ctr, org, ts, 8, 8) != c or skin.tile_to_polygon(c, org, ts).size() != 4:
				proj_ok = false
	t.check(proj_ok and skin.screen_to_tile(org - Vector2(5, 5), org, ts, 8, 8) == Vector2i(-1, -1),
		"Projection: EWBoardSkin tile_to_center <-> screen_to_tile round-trips cleanly across 8x8 grid")

	# 3. EWLocale zh_TW <-> en translation coverage
	EWLocale.set_locale("en")
	var en_err := EWLocale.error_text("INSUFFICIENT_FLUX")
	var en_chain := EWLocale.chain_name("REVERSE_ARC")
	var en_ev := EWLocale.format_event({"type": "DAMAGE", "amount": 2, "pierce": true, "source": "OVERLOAD"})
	t.check(en_err.contains("Flux") and en_chain.contains("Overload") and en_ev.contains("pierce"),
		"Locale: EWLocale translates errors, chain_ids, and semantic events to English")
	EWLocale.set_locale("zh_TW")
	t.check(EWLocale.chain_name("REVERSE_ARC") == "逆電反噬！",
		"Locale: EWLocale restores zh_TW seamlessly")

	# 4. EWBattleInput pure FSM transitions (double-tap empower + aim lock + command builder)
	var st_boss := EWScenarios.build("boss_furnace")
	var inp := EWBattleInput.new()
	inp.reset_for_state(st_boss)
	var q1 := inp.resolve_skill_hotkey(st_boss, KEY_Q)
	inp.set_mode(String(q1["mode"]), String(q1["skill_id"]))
	var q2 := inp.resolve_skill_hotkey(st_boss, KEY_Q)
	t.check(bool(q1["handled"]) and bool(q2.get("empower_toggled", false)) and inp.empower_on,
		"BattleInput: double-tap [Q] toggles Empower cleanly at Seq <= 8 with Flux >= 1")

	# 5. Single-source Intent Geometry equivalence (deterministic sorted axial metals & boss oil tiles)
	var boss: EWState.BodyEntity = st_boss.bodies["boss_furnace"]
	var metals := EWQueries.collect_axial_metallic_bodies(st_boss, boss.pos, boss.id)
	var boss_it: EWState.EnemyIntent = null
	for it in st_boss.intents:
		if it.enemy_id == "boss_furnace":
			boss_it = it
			break
	var bpv := EWQueries.compute_intent_preview(st_boss, boss_it) if boss_it != null else {}
	t.check(
		boss_it != null and (bpv.get("pull_targets", []) as Array).size() == metals.size() and
		not EWQueries.collect_boss_oil_tiles(st_boss, boss.pos).is_empty(),
		"IntentGeometry: Boss preview pull_targets shares exact single-source axial metallic resolver"
	)
