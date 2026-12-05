class_name EWTestTier1
extends RefCounted

## Tier 1: FSM State Machine Contracts, Negative Rejections, Hash Equivalence & Serializer


static func get_test_names() -> Array[String]:
	return [
		"test_fsm_guards_and_rejections",
		"test_fsm_exhaustive_edge_rejections",
		"test_step_vs_end_turn_hash_equivalence",
		"test_resource_boundary_rejections",
		"test_serializer_roundtrip_validation_and_config",
	]


static func test_fsm_guards_and_rejections(t: EWTestCtx) -> void:
	var st := EWScenarios.build("aqueduct_trial")
	t.check(st.beat == EWTypes.Beat.PLAYER, "FSM: starts in PLAYER beat")
	t.check(not EWSim.simulate(st, {"type": "ENEMY_EXEC"})["valid"], "FSM: rejects ENEMY_EXEC in PLAYER")
	t.check(not EWSim.simulate(st, {"type": "ADVANCE_ROUND"})["valid"], "FSM: rejects ADVANCE_ROUND in PLAYER")
	t.check(not EWSim.simulate(st, {"type": "BOGUS_CMD"})["valid"], "FSM: rejects unknown command")

	var r_p := EWSim.simulate(st, {"type": "WORLD_PULSE"})
	t.check(r_p["valid"] and r_p["state"].beat == EWTypes.Beat.PULSE, "FSM: transitions PLAYER -> PULSE")
	var st_p: EWState = r_p["state"]
	t.check(not EWSim.simulate(st_p, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(2, 4)})["valid"],
		"FSM: rejects SKILL during PULSE")
	t.check(not EWSim.simulate(st_p, {"type": "WORLD_PULSE"})["valid"], "FSM: rejects double WORLD_PULSE")
	t.check(not EWSim.simulate(st_p, {"type": "ADVANCE_ROUND"})["valid"], "FSM: rejects ADVANCE_ROUND during PULSE")

	var r_e := EWSim.simulate(st_p, {"type": "ENEMY_EXEC"})
	t.check(r_e["valid"] and r_e["state"].beat == EWTypes.Beat.ENEMY_EXEC, "FSM: transitions PULSE -> ENEMY_EXEC")
	var st_e: EWState = r_e["state"]
	t.check(not EWSim.simulate(st_e, {"type": "ENEMY_EXEC"})["valid"], "FSM: rejects double ENEMY_EXEC")
	t.check(not EWSim.simulate(st_e, {"type": "MOVE", "body_id": "hero_kael", "target": Vector2i(2, 4)})["valid"],
		"FSM: rejects MOVE during ENEMY_EXEC")

	var r_a := EWSim.simulate(st_e, {"type": "ADVANCE_ROUND"})
	t.check(r_a["valid"] and r_a["state"].beat == EWTypes.Beat.PLAYER and r_a["state"].round == 2, "FSM: transitions ENEMY_EXEC -> Round 2 PLAYER")

	var st_win := EWScenarios.build("puzzle_east_wind")
	st_win = EWSim.simulate(st_win, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(5, 2)})["state"]
	st_win = EWSim.simulate(st_win, {"type": "END_TURN"})["state"]
	t.check(st_win.game_status == "VICTORY", "FSM: puzzle_east_wind ends in VICTORY")
	t.check(not EWSim.simulate(st_win, {"type": "END_TURN"})["valid"], "FSM: rejects END_TURN after VICTORY")


static func test_fsm_exhaustive_edge_rejections(t: EWTestCtx) -> void:
	var st := EWScenarios.build("aqueduct_trial")
	st.sequence_rank = 6
	st.flux = 3
	var h0 := st.compute_hash()
	# Invalid skill / unknown actor / illegal law / frozen wind flip / duplicate overwatch / ended battle
	t.check(not EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "UNKNOWN_SKILL", "target": Vector2i(2, 4)})["valid"],
		"FSM: rejects unknown skill_id")
	t.check(not EWSim.simulate(st, {"type": "SKILL", "body_id": "e_arson_1", "skill_id": "SHOVE", "target": Vector2i(2, 4)})["valid"],
		"FSM: rejects enemy actor command")
	t.check(not EWSim.simulate(st, {"type": "REWRITE_LAW", "law_kind": 99, "target": Vector2i(2, 4)})["valid"],
		"FSM: rejects out-of-range LawKind=99")
	t.check(not EWSim.simulate(st, {"type": "MOVE", "body_id": "hero_kael", "target": Vector2i(-1, 99)})["valid"],
		"FSM: rejects OOB move target")
	var ow_ok := EWSim.simulate(st, {"type": "OVERWATCH", "body_id": "hero_kael", "target": Vector2i(2, 4)})
	t.check(ow_ok["valid"], "FSM: places first Overwatch cleanly")
	var ow_dup := EWSim.simulate(ow_ok["state"], {"type": "OVERWATCH", "body_id": "hero_vela", "target": Vector2i(2, 4)})
	t.check(not ow_dup["valid"], "FSM: rejects duplicate Overwatch trap on occupied trap tile")

	var st_wind := st.clone()
	st_wind.bodies["hero_sol"].relic_ids.append("CONTRA_CHIME")
	st_wind.bodies["hero_sol"].stunned = true
	t.check(not EWSim.simulate(st_wind, {"type": "FLIP_WIND", "body_id": "hero_sol"})["valid"],
		"FSM: rejects Relic FLIP_WIND while stunned")
	st_wind.bodies["hero_sol"].stunned = false
	st_wind.bodies["hero_sol"].frozen = true
	t.check(not EWSim.simulate(st_wind, {"type": "FLIP_WIND", "body_id": "hero_sol"})["valid"],
		"FSM: rejects Relic FLIP_WIND while frozen")

	var st_end := st.clone()
	st_end.game_status = "VICTORY"
	for ctype in ["MOVE", "SKILL", "WORLD_PULSE", "ENEMY_EXEC", "ADVANCE_ROUND", "END_TURN"]:
		t.check(not EWSim.simulate(st_end, {"type": ctype})["valid"], "FSM: rejects %s after VICTORY" % ctype)
	t.check(st.compute_hash() == h0, "FSM: zero mutation across all rejected edge commands")


static func test_step_vs_end_turn_hash_equivalence(t: EWTestCtx) -> void:
	for sc_id in ["aqueduct_trial", "oil_bridge_ambush", "gale_altar", "boss_furnace", "puzzle_thunder_ice"]:
		var st := EWScenarios.build(sc_id)
		var orig_hash := st.compute_hash()
		var r_all := EWSim.simulate(st, {"type": "END_TURN"})
		t.check(st.compute_hash() == orig_hash, "Purity(%s): original state unmutated after simulate()" % sc_id)
		var s1: EWState = EWSim.simulate(st, {"type": "WORLD_PULSE"})["state"]
		if s1.game_status == "PLAYING":
			s1 = EWSim.simulate(s1, {"type": "ENEMY_EXEC"})["state"]
		if s1.game_status == "PLAYING":
			s1 = EWSim.simulate(s1, {"type": "ADVANCE_ROUND"})["state"]
		t.check(r_all["state"].compute_hash() == s1.compute_hash(),
			"FSM Equivalence(%s): END_TURN hash matches stepped PULSE->EXEC->ADVANCE" % sc_id)


static func test_resource_boundary_rejections(t: EWTestCtx) -> void:
	var st := EWScenarios.build("puzzle_thunder_ice")
	st.flux = 0
	t.check(not EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 3), "empowered": true})["valid"],
		"Contract: rejects empowered skill at 0 Flux")
	t.check(not EWSim.simulate(st, {"type": "FLUX_SHIFT", "body_id": "hero_kael", "target": Vector2i(2, 3)})["valid"],
		"Contract: rejects FLUX_SHIFT at 0 Flux")
	st.sequence_rank = 9
	st.flux = 2
	t.check(not EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 3), "empowered": true})["valid"],
		"Contract: rejects empowered skill at Sequence 9")
	t.check(not EWSim.simulate(st, {"type": "OVERWATCH", "body_id": "hero_kael", "target": Vector2i(2, 3)})["valid"],
		"Contract: rejects OVERWATCH at Sequence 9")
	t.check(not EWSim.simulate(st, {"type": "REWRITE_LAW", "law_kind": EWTypes.LawKind.CONDUCTIVE, "target": Vector2i(2, 3)})["valid"],
		"Contract: rejects REWRITE_LAW at Sequence 9")


static func test_serializer_roundtrip_validation_and_config(t: EWTestCtx) -> void:
	t.check(EWSerializer.SCHEMA_VERSION == 5, "Serializer: SCHEMA_VERSION == 5")
	for sc_id in ["aqueduct_trial", "oil_bridge_ambush", "gale_altar", "boss_furnace", "puzzle_flashover"]:
		var st := EWScenarios.build(sc_id)
		st.overwatch_traps[Vector2i(2, 2)] = {"caster_id": "hero_kael", "verb": EWTypes.Verb.SPARK}
		var h1 := st.compute_hash()
		var js := EWSerializer.to_json_string(st, true)
		var back := EWSerializer.from_json_string(js, false)
		t.check(back["valid"], "Serializer(%s): round-trip parse valid" % sc_id)
		t.check(back["state"].compute_hash() == h1, "Serializer(%s): bit-exact v5 hash round-trip match!" % sc_id)

	var cl := EWSerializer.load_json("res://levels/bridge_ambush.json", true)
	t.check(cl["valid"], "Serializer: bridge_ambush.json valid: " + str(cl["errors"]))
	if cl["valid"]:
		t.check_invariants(cl["state"], "bridge_ambush")

	var bad_dict := {
		"board": {"width": 8, "height": 8, "wind": "NORTHWEST"},
		"terrain": [{"pos": [2, 2], "kind": "WALL"}],
		"bodies": [
			{"preset": "hero_kael", "pos": [2, 2], "relics": ["FAKE_RELIC"]},
			{"preset": "hero_vela", "pos": [2, 2]},
			{"preset": "IRON_KNIGHT", "pos": [99, 0]},
		]
	}
	var val := EWSerializer.validate_dict(bad_dict)
	t.check(not val["valid"] and val["errors"].size() >= 4, "Serializer: validator caught bad schema errors (%d)" % val["errors"].size())

	var st_cfg := EWScenarios.build("puzzle_thunder_ice")
	st_cfg.config.overload_damage = 5
	st_cfg = EWSim.simulate(st_cfg, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 3)})["state"]
	st_cfg = EWSim.simulate(st_cfg, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 3)})["state"]
	st_cfg = EWSim.simulate(st_cfg, {"type": "MOVE", "body_id": "hero_sol", "target": Vector2i(3, 2)})["state"]
	st_cfg = EWSim.simulate(st_cfg, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 3)})["state"]
	t.check(st_cfg.bodies["k1"].hp == 2, "EWConfig: overload_damage=5 dealt 5 piercing dmg (7->2, got %d)" % st_cfg.bodies["k1"].hp)
	t.check(EWConfig.new().overload_damage == 2, "EWConfig: default config unpolluted!")
