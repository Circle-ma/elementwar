class_name EWTestTier3Scenarios
extends RefCounted

## Tier 3 & 3.5: 6 Signature Emergent Puzzles & 6 Interactive Tutorial Lessons


static func get_test_names() -> Array[String]:
	return [
		"test_scenario_1_thunder_ice",
		"test_scenario_2_human_railgun",
		"test_scenario_3_east_wind_sniper",
		"test_scenario_4_miasma_rain",
		"test_scenario_5_ice_domino",
		"test_scenario_6_flashover",
		"test_tutorial_all_6_lessons_and_recovery",
	]


static func test_scenario_1_thunder_ice(t: EWTestCtx) -> void:
	var st := EWScenarios.build("puzzle_thunder_ice")
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 3)})["state"]
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 3)})["state"]
	st = EWSim.simulate(st, {"type": "MOVE", "body_id": "hero_sol", "target": Vector2i(3, 2)})["state"]
	var r4 := EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 3)})
	st = r4["state"]
	t.check(st.bodies["k1"].hp == 5 and st.bodies["k1"].stunned, "S1: Epicenter k1 stunned & took 2 piercing")
	t.check(not st.bodies.has("k2"), "S1: Non-epicenter k2 blasted East into (5,5) Pit Kill!")
	t.check(r4["chain_name"] == "封雷碎晶！", "S1: Chain callout = " + r4["chain_name"])


static func test_scenario_2_human_railgun(t: EWTestCtx) -> void:
	var st := EWScenarios.build("puzzle_railgun")
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "VITRIOL_VIAL", "target": Vector2i(6, 4)})["state"]
	var r2 := EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(2, 4)})
	st = r2["state"]
	t.check(st.bodies["boss_furnace"].hp == 12 and st.bodies["boss_furnace"].staggered, "S2: 人形磁軌砲 4 piercing (16->12: 2 Brittle + 2 Overload) + stagger")
	t.check(st.bodies["hero_kael"].pos == Vector2i(5, 4) and st.bodies["hero_kael"].hp == 7, "S2: Kael snapped safely")
	t.check(r2["chain_name"] == "磁軌轟鳴！", "S2: Chain callout = " + r2["chain_name"])


static func test_scenario_3_east_wind_sniper(t: EWTestCtx) -> void:
	var st := EWScenarios.build("puzzle_east_wind")
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(5, 2)})["state"]
	st = EWSim.simulate(st, {"type": "END_TURN"})["state"]
	t.check(st.game_status == "VICTORY" and st.bodies["hero_vela"].hp == 2, "S3: 借東風燒狙擊手 1-action Victory")


static func test_scenario_4_miasma_rain(t: EWTestCtx) -> void:
	var st := EWScenarios.build("puzzle_miasma_rain")
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "VITRIOL_VIAL", "target": Vector2i(3, 3)})["state"]
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 3)})["state"]
	st = EWSim.simulate(st, {"type": "END_TURN"})["state"]
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "GALE_SHIFT", "target": Vector2i(4, 3), "dir": EWTypes.Dir.E})["state"]
	var cloud_pos := Vector2i(-1, -1)
	for x in range(4, 8):
		if st.cell_at(Vector2i(x, 3)).air != null and st.cell_at(Vector2i(x, 3)).air.blight == 1:
			cloud_pos = Vector2i(x, 3)
	st = EWSim.simulate(st, {"type": "MOVE", "body_id": "hero_vela", "target": Vector2i(3, 3)})["state"]
	var r6 := EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": cloud_pos})
	t.check(r6["valid"] and r6["state"].cell_at(cloud_pos).surface.blight == 1, "S4: 天降瘴雨 behind moat wall")


static func test_scenario_5_ice_domino(t: EWTestCtx) -> void:
	var st := EWScenarios.build("puzzle_ice_domino")
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 3)})["state"]
	st = EWSim.simulate(st, {"type": "MOVE", "body_id": "hero_sol", "target": Vector2i(5, 5)})["state"]
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(4, 5), "empowered": true})["state"]
	var r4 := EWSim.simulate(st, {"type": "END_TURN"})
	t.check(not r4["state"].bodies.has("a_victim") and r4["chain_name"] == "冰滑借刀斬！", "S5: 滑冰骨牌借刀殺")


static func test_scenario_6_flashover(t: EWTestCtx) -> void:
	var st := EWScenarios.build("puzzle_flashover")
	var r := EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(5, 3)})
	t.check(r["valid"] and r["state"].game_status == "VICTORY", "S6: 炭煙閃爆墜淵 1-action Victory")
	t.check(r["chain_name"] == "閃爆墜淵！", "S6: Chain callout = " + r["chain_name"])


# ==============================================================================
# TIER 3.5: TUTORIAL ACADEMY 6-LESSON DETERMINISTIC REPLAY & STUCK DETECTION
# ==============================================================================

static func _replay_tutorial(t: EWTestCtx, lesson_id: String, actions: Array, ui_flags: Dictionary = {}) -> EWState:
	var st := EWTutorial.build_lesson_state(lesson_id)
	t.check_invariants(st, lesson_id + ":init")
	var step_idx := 0
	var prog := EWTutorial.evaluate_progress(lesson_id, st, ui_flags, step_idx)
	t.check(not bool(prog["completed"]), "%s: starts incomplete" % lesson_id)
	step_idx = int(prog["step_idx"])

	for i in range(actions.size()):
		var act: Dictionary = actions[i]
		if act.has("_flag"):
			ui_flags[String(act["_flag"])] = true
		else:
			var res := EWSim.simulate(st, act)
			t.check(bool(res["valid"]), "%s step#%d command valid (%s)" % [lesson_id, i, String(res.get("error", ""))])
			st = res["state"]
			t.check_invariants(st, "%s:step%d" % [lesson_id, i])
		prog = EWTutorial.evaluate_progress(lesson_id, st, ui_flags, step_idx)
		var nxt := int(prog["step_idx"])
		t.check(nxt > step_idx or bool(prog["completed"]), "%s step#%d advanced (%d -> %d)" % [lesson_id, i, step_idx, nxt])
		step_idx = nxt

	t.check(bool(prog["completed"]), "%s: completed cleanly!" % lesson_id)
	for h in st.get_heroes():
		t.check(h.hp > 0, "%s: hero %s survived" % [lesson_id, h.id])
	return st


static func test_tutorial_all_6_lessons_and_recovery(t: EWTestCtx) -> void:
	t.check(EWTutorial.get_lesson_list().size() == 6, "Tutorial: 6 progressive lessons registered")

	# Lesson 1: Basics (Move, Pit Shove, Hero Switch, Uphill Climb, Drop Slam)
	var s1 := _replay_tutorial(t, "tut_01_basics", [
		{"type": "MOVE", "body_id": "hero_kael", "target": Vector2i(2, 2)},
		{"type": "SKILL", "body_id": "hero_kael", "skill_id": "SHOVE", "target": Vector2i(3, 2)},
		{"type": "MOVE", "body_id": "hero_sol", "target": Vector2i(1, 1)},
		{"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(2, 1)},
	])
	t.check(s1.game_status == "VICTORY", "Tutorial 1: Full victory achieved")

	# Stuck recovery check on Lesson 1: moving Kael to wrong tile triggers stuck hint!
	var s1_bad := EWTutorial.build_lesson_state("tut_01_basics")
	s1_bad = EWSim.simulate(s1_bad, {"type": "MOVE", "body_id": "hero_kael", "target": Vector2i(0, 4)})["state"]
	var p_bad := EWTutorial.evaluate_progress("tut_01_basics", s1_bad, {}, 0)
	t.check(bool(p_bad["stuck"]) and String(p_bad["stuck_hint"]).contains("[Z]"),
		"Tutorial Recovery: Off-script exhausted move triggers friendly [Z] undo hint")

	# Lesson 2: 4-Beat Rhythm, Pulse Preview, Vapor LOS Block, Friendly Fire & Beat 3 Bridge Collapse
	var s2 := _replay_tutorial(t, "tut_02_beats", [
		{"_flag": "pulse_previewed"},
		{"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(2, 1)},
		{"type": "MOVE", "body_id": "hero_vela", "target": Vector2i(3, 1)},
		{"type": "SKILL", "body_id": "hero_vela", "skill_id": "SHOVE", "target": Vector2i(3, 2)},
		{"type": "END_TURN"},
	])
	t.check(s2.bodies["hero_sol"].hp == s2.bodies["hero_sol"].max_hp and s2.bodies["hero_vela"].hp == s2.bodies["hero_vela"].max_hp,
		"Tutorial 2: Both heroes took 0 damage across Beat 3 + Beat 4!")

	# Lesson 3: Living Ice Sculpture Shatter + 0-dmg Spark Priming + Directional Overload Pit Blast
	var s3 := _replay_tutorial(t, "tut_03_water_spark", [
		{"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(2, 4)},
		{"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(2, 4)},
		{"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(2, 1)},
		{"type": "END_TURN"},
		{"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 1)},
	])
	t.check(s3.game_status == "VICTORY", "Tutorial 3: Directional Overload blasted outer enemy into pit for full victory!")

	# Lesson 4: Oil Wax Root, Drag-to-Aim Gale Shift, Free Catalyst [C] Oil Cask & Smoke Flashover
	var s4 := _replay_tutorial(t, "tut_04_oil_wind", [
		{"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 1)},
		{"type": "SKILL", "body_id": "hero_sol", "skill_id": "GALE_SHIFT", "target": Vector2i(1, 3), "dir": EWTypes.Dir.E},
		{"type": "SKILL", "body_id": "hero_sol", "skill_id": "OIL_CASK", "target": Vector2i(3, 3), "dir": EWTypes.Dir.E},
		{"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 3)},
	])
	t.check(not s4.bodies.has("e_arson") and not s4.bodies.has("e_sniper"),
		"Tutorial 4: Smoke Flashover killed arsonist and blasted oiled sniper into pit!")

	# Lesson 5: Blight Armor Strip + Galvanic Chalice + Lightning Plate Rail Impulse Dual-Mag Kill
	var s5 := _replay_tutorial(t, "tut_05_blight_magnet", [
		{"type": "SKILL", "body_id": "hero_vela", "skill_id": "VITRIOL_VIAL", "target": Vector2i(4, 2)},
		{"type": "MOVE", "body_id": "hero_kael", "target": Vector2i(1, 2)},
		{"type": "SKILL", "body_id": "hero_kael", "skill_id": "RAIL_IMPULSE", "target": Vector2i(4, 2), "dir": EWTypes.Dir.W},
	])
	t.check(s5.game_status == "VICTORY" and s5.bodies["hero_kael"].hp == s5.bodies["hero_kael"].max_hp and s5.flux >= 1,
		"Tutorial 5: Kael absorbed dual-mag Overload unharmed & gained +1 Flux!")

	# Lesson 6: Sequence 6 Law Rewrite [L] + Sequence 8 Empower [Shift] + Sequence 7 Overwatch [T] + Flux Shift [F]
	var s6 := _replay_tutorial(t, "tut_06_sequences", [
		{"type": "REWRITE_LAW", "law_kind": EWTypes.LawKind.CONDUCTIVE, "target": Vector2i(2, 1)},
		{"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(2, 1), "empowered": true},
		{"type": "OVERWATCH", "body_id": "hero_vela", "target": Vector2i(2, 3)},
		{"type": "FLUX_SHIFT", "body_id": "hero_vela", "target": Vector2i(1, 4)},
		{"type": "END_TURN"},
	])
	t.check(not s6.bodies.has("e_hound") and s6.bodies["hero_vela"].hp == s6.bodies["hero_vela"].max_hp,
		"Tutorial 6: Empowered Arc pierced conductive wall & Overwatch Frost halted charging knight!")
