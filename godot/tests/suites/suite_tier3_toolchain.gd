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
	t.check(bool(camp["ok"]) and bool(camp["all_won"]) and int(camp["wins"]) == 4,
		"CampaignSim: full 4-stage Expedition simulated cleanly (4/4 wins)")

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

	# Verify dry_run on create_level and delete_level does not mutate disk
	var dry_del := EWAgentTools.delete_level("bridge_ambush", true)
	t.check(bool(dry_del["ok"]) and bool(dry_del["dry_run"]) and FileAccess.file_exists("res://levels/bridge_ambush.json"),
		"Authoring: delete_level(dry_run=true) previews without deleting file")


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
