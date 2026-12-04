extends SceneTree

## ELEMENT WARS v5 - 4-Tier Exhaustive Headless Verification Suite
## Tier 1: Strict FSM Transitions, Negative Rejection Contracts, Hash Equivalence & Serializer
## Tier 2: v3/v4 Regressions, v5 First-Principles Upgrades (Free Catalysts, Spawn Portals, Biomes,
##         Cardinal Sniper Ray, Persistent Overwatch, No-Self-Overload, 2-Phase Boss, Composable Shock)
## Tier 3: All 6 Signature Emergent Scenarios + 6 Interactive Tutorial Replays
## Tier 4: 2,000-Step Multi-Scenario Deterministic Fuzz + 17 Property-Based Invariants

var passed: int = 0
var failed: int = 0
var section_passed: int = 0
var section_failed: int = 0


func _init() -> void:
	print("==============================================================")
	print("  ELEMENT WARS v5 — 4-TIER VERIFICATION & 18-INVARIANT SUITE")
	print("==============================================================")

	_begin_section("TIER 1: FSM 狀態機契約、負向拒絕與序列化")
	_test_fsm_guards_and_rejections()
	_test_fsm_exhaustive_edge_rejections()
	_test_step_vs_end_turn_hash_equivalence()
	_test_resource_boundary_rejections()
	_test_serializer_roundtrip_validation_and_config()
	_end_section()

	_begin_section("TIER 2: v3歷史Bug回歸、對稱物質矩陣、立體高度、序列6/7、六封印物與遠征")
	_test_v3_bugfix_blight_weakens_beat4()
	_test_v3_bugfix_chill_reduces_next_beat1_move()
	_test_v3_bugfix_water_slap_conservation()
	_test_smoke_flashover_and_vapor_dampening()
	_test_oiled_coating_triad()
	_test_elevation_ledge_drop_and_range()
	_test_overload_directional_knockback_no_mass_stun()
	_test_sequence_7_overwatch_and_6_law_rewrite()
	_test_heavy_on_ice_vs_empty_ice_shatter()
	_test_frost_on_vapor_over_burning_unit()
	_test_charged_unit_pushed_into_charged_water_overload()
	_test_water_tank_freeze_slide_shatter_unseal()
	_test_3_enemy_domino_slide_chain()
	_test_wooden_bridge_burn_collapse_pit()
	_test_wind_shadow_and_midair_storm_collision()
	_test_sticky_wax_brakes_ice_slide()
	_test_all_6_relics_blessings_and_curses()
	_test_boss_dual_phase_stagger_and_anti_permastagger()
	_test_campaign_4_stage_progression()
	_test_flat_ground_liquid_invariance()
	_test_surface_displacement_and_water_blaze()
	_test_intuition_and_edge_hardening()
	_test_v5_first_principles_upgrades()
	_test_adversarial_exploit_regressions()
	_test_v5_1_deep_mechanics_and_loop_fixes()
	_end_section()

	_begin_section("TIER 3: 六大招牌湧現劇本")
	_test_scenario_1_thunder_ice()
	_test_scenario_2_human_railgun()
	_test_scenario_3_east_wind_sniper()
	_test_scenario_4_miasma_rain()
	_test_scenario_5_ice_domino()
	_test_scenario_6_flashover()
	_end_section()

	_begin_section("TIER 3.5: 新手實戰學院 6 堂互動課全流程重放與防卡關驗證")
	_test_tutorial_all_6_lessons_and_recovery()
	_end_section()

	_begin_section("TIER 3.6: AI 工具鏈、純 JSON 契約與 UI 檢視格式化驗證")
	_test_ai_toolchain_and_formatters()
	_end_section()

	_begin_section("TIER 4: 2,000 步全關卡確定性 Fuzz 與 18 條不變量壓測")
	_test_fuzz_18_invariants(2000)
	_end_section()

	print("\n==============================================================")
	print("  TOTAL: %d PASSED, %d FAILED" % [passed, failed])
	print("==============================================================")
	quit(0 if failed == 0 else 1)


func _begin_section(title: String) -> void:
	section_passed = 0
	section_failed = 0
	print("\n--- %s ---" % title)


func _end_section() -> void:
	print("  >> Section Result: %d passed, %d failed" % [section_passed, section_failed])


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		section_passed += 1
	else:
		failed += 1
		section_failed += 1
		printerr("  [FAIL] ", msg)


func _mk_st(w: int = 6, h: int = 5) -> EWState:
	var st := EWState.new()
	st.init_empty(w, h)
	return st


func _add_intent(st: EWState, eid: String, kind: int, dir: int, dmg: int = 0, force: int = 0, rng: int = 1) -> EWState.EnemyIntent:
	var it := EWState.EnemyIntent.new()
	it.order = st.intents.size() + 1; it.enemy_id = eid; it.kind = kind
	it.dir = dir; it.damage = dmg; it.force = force; it.range_tiles = rng
	st.intents.append(it)
	return it


func _put_vapor(st: EWState, p: Vector2i, life: int = 3, spk: int = 0) -> void:
	var v := EWState.AirLayer.new(); v.kind = EWTypes.AirKind.VAPOR; v.lifespan = life; v.spark = spk
	st.cell_at(p).air = v


func _check_invariants(st: EWState, label: String) -> void:
	var grid_body_ids: Dictionary = {}
	for y in range(st.height):
		for x in range(st.width):
			var c := st.cell_at(Vector2i(x, y))
			if c.surface != null:
				_assert(not (c.surface.substance == EWTypes.Substance.WATER and c.surface.phase == 1),
					"%s: Inv1 WATER(+1) illegal in surface at %s" % [label, Vector2i(x, y)])
				if EWState.is_sealed_surface(c.surface):
					_assert(not EWState.get_surface_traits(c.surface).has("CONDUCTIVE"),
						"%s: Inv3 Sealed ice reports CONDUCTIVE" % label)
			if c.air != null and c.air.kind == EWTypes.AirKind.SMOKE:
				_assert(c.air.spark == 0 and c.air.blight == 0,
					"%s: Inv2 SMOKE carries spark/blight at %s" % [label, Vector2i(x, y)])
			if c.terrain.kind == EWTypes.TerrainKind.WALL:
				_assert(c.air == null and c.surface == null and c.body_id == "",
					"%s: Inv18 WALL cell must be clean (air/surface/body_id) at %s" % [label, Vector2i(x, y)])
			elif c.terrain.kind == EWTypes.TerrainKind.PIT:
				_assert(c.surface == null and c.body_id == "",
					"%s: Inv18 PIT cell must not retain surface or body at %s" % [label, Vector2i(x, y)])
			if c.body_id != "":
				_assert(st.bodies.has(c.body_id), "%s: Inv4 orphan body_id %s" % [label, c.body_id])
				grid_body_ids[c.body_id] = Vector2i(x, y)

	_assert(st.flux >= 0 and st.flux <= st.config.max_flux, "%s: Inv6 flux OOB: %d" % [label, st.flux])
	_assert(st.beat in [EWTypes.Beat.TELEGRAPH, EWTypes.Beat.PLAYER, EWTypes.Beat.PULSE, EWTypes.Beat.ENEMY_EXEC],
		"%s: Inv11 invalid beat enum" % label)
	_assert(st.sequence_rank >= 5 and st.sequence_rank <= 9, "%s: Inv14 sequence_rank OOB: %d" % [label, st.sequence_rank])

	for tp: Vector2i in st.overwatch_traps.keys():
		_assert(st.in_bounds(tp), "%s: Inv13 trap OOB %s" % [label, tp])
		var tc := st.cell_at(tp)
		_assert(tc.terrain.kind != EWTypes.TerrainKind.WALL and tc.terrain.kind != EWTypes.TerrainKind.PIT,
			"%s: Inv13 trap inside WALL/PIT at %s" % [label, tp])
		var td: Dictionary = st.overwatch_traps[tp]
		_assert(int(td.get("ttl", 1)) >= 1, "%s: Inv16 trap TTL invalid at %s" % [label, tp])

	for sp in st.pending_spawns:
		_assert(st.in_bounds(sp.pos), "%s: Inv17 spawn portal OOB %s" % [label, sp.pos])
		_assert(sp.rounds_until >= 1 and EWTypes.ENEMIES.has(sp.archetype),
			"%s: Inv17 spawn portal invalid (%s, r=%d)" % [label, sp.archetype, sp.rounds_until])

	for bid in st.bodies.keys():
		var b: EWState.BodyEntity = st.bodies[bid]
		_assert(st.in_bounds(b.pos), "%s: Inv4 body %s OOB" % [label, bid])
		_assert(grid_body_ids.get(bid, Vector2i(-1, -1)) == b.pos, "%s: Inv4 grid/body mismatch %s" % [label, bid])
		_assert(st.cell_at(b.pos).terrain.kind != EWTypes.TerrainKind.WALL, "%s: Inv5 body %s inside WALL" % [label, bid])
		_assert(b.armor >= 0 and b.armor <= EWTypes.MAX_ARMOR, "%s: Inv6 armor OOB %s" % [label, bid])
		_assert(b.spark >= 0 and b.spark <= EWTypes.MAX_SPARK, "%s: Inv6 spark OOB %s" % [label, bid])
		_assert(b.blight >= 0 and b.blight <= EWTypes.MAX_BLIGHT, "%s: Inv6 blight OOB %s" % [label, bid])
		_assert(b.hp >= 0 and b.hp <= b.max_hp, "%s: Inv6 hp OOB %s" % [label, bid])
		_assert(b.catalysts_left >= 0, "%s: Inv6 negative catalysts on %s" % [label, bid])
		_assert(b.coating in [EWTypes.Coating.NONE, EWTypes.Coating.WET, EWTypes.Coating.OILED], "%s: Inv12 invalid coating on %s" % [label, bid])
		_assert(b.chilled_rounds >= 0, "%s: Inv12 negative chilled_rounds on %s" % [label, bid])


# ==============================================================================
# TIER 1: FSM & CONTRACT TESTS
# ==============================================================================

func _test_fsm_guards_and_rejections() -> void:
	var st := EWScenarios.build("aqueduct_trial")
	_assert(st.beat == EWTypes.Beat.PLAYER, "FSM: starts in PLAYER beat")
	_assert(not EWSim.simulate(st, {"type": "ENEMY_EXEC"})["valid"], "FSM: rejects ENEMY_EXEC in PLAYER")
	_assert(not EWSim.simulate(st, {"type": "ADVANCE_ROUND"})["valid"], "FSM: rejects ADVANCE_ROUND in PLAYER")
	_assert(not EWSim.simulate(st, {"type": "BOGUS_CMD"})["valid"], "FSM: rejects unknown command")

	var r_p := EWSim.simulate(st, {"type": "WORLD_PULSE"})
	_assert(r_p["valid"] and r_p["state"].beat == EWTypes.Beat.PULSE, "FSM: transitions PLAYER -> PULSE")
	var st_p: EWState = r_p["state"]
	_assert(not EWSim.simulate(st_p, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(2, 4)})["valid"],
		"FSM: rejects SKILL during PULSE")
	_assert(not EWSim.simulate(st_p, {"type": "WORLD_PULSE"})["valid"], "FSM: rejects double WORLD_PULSE")
	_assert(not EWSim.simulate(st_p, {"type": "ADVANCE_ROUND"})["valid"], "FSM: rejects ADVANCE_ROUND during PULSE")

	var r_e := EWSim.simulate(st_p, {"type": "ENEMY_EXEC"})
	_assert(r_e["valid"] and r_e["state"].beat == EWTypes.Beat.ENEMY_EXEC, "FSM: transitions PULSE -> ENEMY_EXEC")
	var st_e: EWState = r_e["state"]
	_assert(not EWSim.simulate(st_e, {"type": "ENEMY_EXEC"})["valid"], "FSM: rejects double ENEMY_EXEC")
	_assert(not EWSim.simulate(st_e, {"type": "MOVE", "body_id": "hero_kael", "target": Vector2i(2, 4)})["valid"],
		"FSM: rejects MOVE during ENEMY_EXEC")

	var r_a := EWSim.simulate(st_e, {"type": "ADVANCE_ROUND"})
	_assert(r_a["valid"] and r_a["state"].beat == EWTypes.Beat.PLAYER and r_a["state"].round == 2, "FSM: transitions ENEMY_EXEC -> Round 2 PLAYER")

	var st_win := EWScenarios.build("puzzle_east_wind")
	st_win = EWSim.simulate(st_win, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(5, 2)})["state"]
	st_win = EWSim.simulate(st_win, {"type": "END_TURN"})["state"]
	_assert(st_win.game_status == "VICTORY", "FSM: puzzle_east_wind ends in VICTORY")
	_assert(not EWSim.simulate(st_win, {"type": "END_TURN"})["valid"], "FSM: rejects END_TURN after VICTORY")


func _test_fsm_exhaustive_edge_rejections() -> void:
	var st := EWScenarios.build("aqueduct_trial")
	st.sequence_rank = 6
	st.flux = 3
	var h0 := st.compute_hash()
	# Invalid skill / unknown actor / illegal law / frozen wind flip / duplicate overwatch / ended battle
	_assert(not EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "UNKNOWN_SKILL", "target": Vector2i(2, 4)})["valid"],
		"FSM: rejects unknown skill_id")
	_assert(not EWSim.simulate(st, {"type": "SKILL", "body_id": "e_arson_1", "skill_id": "SHOVE", "target": Vector2i(2, 4)})["valid"],
		"FSM: rejects enemy actor command")
	_assert(not EWSim.simulate(st, {"type": "REWRITE_LAW", "law_kind": 99, "target": Vector2i(2, 4)})["valid"],
		"FSM: rejects out-of-range LawKind=99")
	_assert(not EWSim.simulate(st, {"type": "MOVE", "body_id": "hero_kael", "target": Vector2i(-1, 99)})["valid"],
		"FSM: rejects OOB move target")
	var ow_ok := EWSim.simulate(st, {"type": "OVERWATCH", "body_id": "hero_kael", "target": Vector2i(2, 4)})
	_assert(ow_ok["valid"], "FSM: places first Overwatch cleanly")
	var ow_dup := EWSim.simulate(ow_ok["state"], {"type": "OVERWATCH", "body_id": "hero_vela", "target": Vector2i(2, 4)})
	_assert(not ow_dup["valid"], "FSM: rejects duplicate Overwatch trap on occupied trap tile")

	var st_wind := st.clone()
	st_wind.bodies["hero_sol"].relic_ids.append("CONTRA_CHIME")
	st_wind.bodies["hero_sol"].stunned = true
	_assert(not EWSim.simulate(st_wind, {"type": "FLIP_WIND", "body_id": "hero_sol"})["valid"],
		"FSM: rejects Relic FLIP_WIND while stunned")
	st_wind.bodies["hero_sol"].stunned = false
	st_wind.bodies["hero_sol"].frozen = true
	_assert(not EWSim.simulate(st_wind, {"type": "FLIP_WIND", "body_id": "hero_sol"})["valid"],
		"FSM: rejects Relic FLIP_WIND while frozen")

	var st_end := st.clone()
	st_end.game_status = "VICTORY"
	for ctype in ["MOVE", "SKILL", "WORLD_PULSE", "ENEMY_EXEC", "ADVANCE_ROUND", "END_TURN"]:
		_assert(not EWSim.simulate(st_end, {"type": ctype})["valid"], "FSM: rejects %s after VICTORY" % ctype)
	_assert(st.compute_hash() == h0, "FSM: zero mutation across all rejected edge commands")


func _test_step_vs_end_turn_hash_equivalence() -> void:
	for sc_id in ["aqueduct_trial", "oil_bridge_ambush", "gale_altar", "boss_furnace", "puzzle_thunder_ice"]:
		var st := EWScenarios.build(sc_id)
		var orig_hash := st.compute_hash()
		var r_all := EWSim.simulate(st, {"type": "END_TURN"})
		_assert(st.compute_hash() == orig_hash, "Purity(%s): original state unmutated after simulate()" % sc_id)
		var s1: EWState = EWSim.simulate(st, {"type": "WORLD_PULSE"})["state"]
		if s1.game_status == "PLAYING":
			s1 = EWSim.simulate(s1, {"type": "ENEMY_EXEC"})["state"]
		if s1.game_status == "PLAYING":
			s1 = EWSim.simulate(s1, {"type": "ADVANCE_ROUND"})["state"]
		_assert(r_all["state"].compute_hash() == s1.compute_hash(),
			"FSM Equivalence(%s): END_TURN hash matches stepped PULSE->EXEC->ADVANCE" % sc_id)


func _test_resource_boundary_rejections() -> void:
	var st := EWScenarios.build("puzzle_thunder_ice")
	st.flux = 0
	_assert(not EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 3), "empowered": true})["valid"],
		"Contract: rejects empowered skill at 0 Flux")
	_assert(not EWSim.simulate(st, {"type": "FLUX_SHIFT", "body_id": "hero_kael", "target": Vector2i(2, 3)})["valid"],
		"Contract: rejects FLUX_SHIFT at 0 Flux")
	st.sequence_rank = 9
	st.flux = 2
	_assert(not EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 3), "empowered": true})["valid"],
		"Contract: rejects empowered skill at Sequence 9")
	_assert(not EWSim.simulate(st, {"type": "OVERWATCH", "body_id": "hero_kael", "target": Vector2i(2, 3)})["valid"],
		"Contract: rejects OVERWATCH at Sequence 9")
	_assert(not EWSim.simulate(st, {"type": "REWRITE_LAW", "law_kind": EWTypes.LawKind.CONDUCTIVE, "target": Vector2i(2, 3)})["valid"],
		"Contract: rejects REWRITE_LAW at Sequence 9")


func _test_serializer_roundtrip_validation_and_config() -> void:
	_assert(EWSerializer.SCHEMA_VERSION == 5, "Serializer: SCHEMA_VERSION == 5")
	for sc_id in ["aqueduct_trial", "oil_bridge_ambush", "gale_altar", "boss_furnace", "puzzle_flashover"]:
		var st := EWScenarios.build(sc_id)
		st.overwatch_traps[Vector2i(2, 2)] = {"caster_id": "hero_kael", "verb": EWTypes.Verb.SPARK}
		var h1 := st.compute_hash()
		var js := EWSerializer.to_json_string(st, true)
		var back := EWSerializer.from_json_string(js, false)
		_assert(back["valid"], "Serializer(%s): round-trip parse valid" % sc_id)
		_assert(back["state"].compute_hash() == h1, "Serializer(%s): bit-exact v5 hash round-trip match!" % sc_id)

	var cl := EWSerializer.load_json("res://levels/bridge_ambush.json", true)
	_assert(cl["valid"], "Serializer: bridge_ambush.json valid: " + str(cl["errors"]))
	if cl["valid"]:
		_check_invariants(cl["state"], "bridge_ambush")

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
	_assert(not val["valid"] and val["errors"].size() >= 4, "Serializer: validator caught bad schema errors (%d)" % val["errors"].size())

	var st_cfg := EWScenarios.build("puzzle_thunder_ice")
	st_cfg.config.overload_damage = 5
	st_cfg = EWSim.simulate(st_cfg, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 3)})["state"]
	st_cfg = EWSim.simulate(st_cfg, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 3)})["state"]
	st_cfg = EWSim.simulate(st_cfg, {"type": "MOVE", "body_id": "hero_sol", "target": Vector2i(3, 2)})["state"]
	st_cfg = EWSim.simulate(st_cfg, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 3)})["state"]
	_assert(st_cfg.bodies["k1"].hp == 2, "EWConfig: overload_damage=5 dealt 5 piercing dmg (7->2, got %d)" % st_cfg.bodies["k1"].hp)
	_assert(EWConfig.new().overload_damage == 2, "EWConfig: default config unpolluted!")


# ==============================================================================
# TIER 2: V3 BUG REGRESSIONS, V4 SYMMETRIC MATRIX, ELEVATION, RELICS, CAMPAIGN
# ==============================================================================

func _test_v3_bugfix_blight_weakens_beat4() -> void:
	var st := EWState.new(); st.init_empty(6, 6)
	var k := EWScenarios._make_knight("k1", Vector2i(3, 3), 7)
	st.add_body(k)
	st.add_body(EWScenarios._make_vela(Vector2i(1, 3)))
	st.add_body(EWScenarios._make_kael(Vector2i(3, 4))) # 1 Armor!
	var it := EWState.EnemyIntent.new()
	it.order = 1; it.enemy_id = "k1"; it.kind = EWTypes.IntentKind.MELEE_LINE; it.dir = EWTypes.Dir.S; it.damage = 3; it.force = 0; it.range_tiles = 1
	st.intents.append(it)

	# Vela applies 1 stack of Blight -> HEAVY Knight resists push, stays at (3,3) with blight=1
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "VITRIOL_VIAL", "target": Vector2i(3, 3)})["state"]
	_assert(st.bodies["k1"].blight == 1, "Bugfix(Blight): k1 has blight=1 in Beat 2")
	st = EWSim.simulate(st, {"type": "WORLD_PULSE"})["state"]
	_assert(st.bodies["k1"].blight == 1, "Bugfix(Blight): blight=1 STILL preserved after Beat 3 World Pulse!")
	st = EWSim.simulate(st, {"type": "ENEMY_EXEC"})["state"]
	# Attack weakened 3->2, minus Kael's 1 armor = 1 dmg (7->6)!
	_assert(st.bodies["hero_kael"].hp == 6, "Bugfix(Blight): Beat 4 attack ACTUALLY weakened (-1 dmg, Kael 7->6, got %d)" % st.bodies["hero_kael"].hp)
	_assert(st.bodies["k1"].blight == 0, "Bugfix(Blight): blight decayed cleanly AFTER Beat 4 execution!")


func _test_v3_bugfix_chill_reduces_next_beat1_move() -> void:
	var st := EWState.new(); st.init_empty(8, 5)
	st.add_body(EWScenarios._make_vela(Vector2i(3, 2)))
	var e := EWScenarios._make_arsonist("a_ch", Vector2i(6, 2), 4) # move_points = 3, dist = 3
	st.add_body(e)
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(6, 2)})["state"]
	_assert(st.bodies["a_ch"].chilled_rounds == 1, "Bugfix(Chill): chilled_rounds=1 applied")
	st = EWSim.simulate(st, {"type": "WORLD_PULSE"})["state"]
	st = EWSim.simulate(st, {"type": "ENEMY_EXEC"})["state"]
	_assert(st.bodies["a_ch"].chilled_rounds == 1, "Bugfix(Chill): chilled_rounds=1 survived Beat 3 & Beat 4 into next Beat 1!")
	_assert(EWQueries.get_body_move_budget(st.bodies["a_ch"]) == 1, "Bugfix(Chill): Beat 1 move budget reduced 3 -> 1!")
	st = EWSim.simulate(st, {"type": "ADVANCE_ROUND"})["state"]
	var dist_moved := EWTypes.manhattan(Vector2i(6, 2), st.bodies["a_ch"].pos)
	_assert(dist_moved <= 1, "Bugfix(Chill): Enemy moved at most 1 tile in Beat 1 (moved %d)" % dist_moved)
	_assert(st.bodies["a_ch"].chilled_rounds == 0, "Bugfix(Chill): chilled_rounds cleared after Beat 1 movement!")


func _test_v3_bugfix_water_slap_conservation() -> void:
	var st := EWState.new(); st.init_empty(6, 6)
	EWScenarios._put_water(st, Vector2i(3, 3))
	st.add_body(EWScenarios._make_sol(Vector2i(2, 3)))
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 3)})["state"]
	_assert(st.cell_at(Vector2i(3, 3)).surface == null, "Inv15(Water Conservation): Origin (3,3) cleared after water slap")
	_assert(st.cell_at(Vector2i(4, 3)).surface != null and st.cell_at(Vector2i(4, 3)).surface.substance == EWTypes.Substance.WATER,
		"Inv15(Water Conservation): Water moved cleanly to (4,3) without cloning!")


func _test_smoke_flashover_and_vapor_dampening() -> void:
	var st := EWState.new(); st.init_empty(7, 5)
	EWScenarios._put_oil(st, Vector2i(3, 2))
	st.add_body(EWScenarios._make_sol(Vector2i(1, 2)))
	st.add_body(EWScenarios._make_arsonist("e_sm", Vector2i(4, 2), 4))
	# Ignite (3,2) oil -> creates Blaze + Smoke WITHOUT self-exploding!
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 2)})["state"]
	_assert(st.cell_at(Vector2i(3, 2)).air != null and st.cell_at(Vector2i(3, 2)).air.kind == EWTypes.AirKind.SMOKE,
		"Flashover: Oil ignition produced SMOKE without self-exploding")
	# Place second smoke at (4,2) under enemy, then detonate (3,2) SMOKE with active HEAT!
	EWScenarios._put_smoke(st, Vector2i(4, 2), 3)
	st.bodies["hero_sol"].acted_this_turn = false
	var r_fo := EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 2)})
	var st2: EWState = r_fo["state"]
	_assert(st2.cell_at(Vector2i(3, 2)).air == null and st2.cell_at(Vector2i(4, 2)).air == null, "Flashover: Connected smoke consumed")
	_assert(st2.bodies["e_sm"].hp == 2 and st2.bodies["e_sm"].pos == Vector2i(6, 2),
		"Flashover: Enemy took 2 piercing fire + concussive Force-2 blasted East to (6,2) (hp=%d pos=%s)" % [st2.bodies["e_sm"].hp, st2.bodies["e_sm"].pos])

	# Vapor dampens Smoke safely!
	var st3 := EWState.new(); st3.init_empty(5, 5)
	EWScenarios._put_smoke(st3, Vector2i(2, 2), 2)
	var ctx := EWSimCtx.new(); ctx.state = st3
	var vap := EWState.AirLayer.new(); vap.kind = EWTypes.AirKind.VAPOR; vap.lifespan = 3
	EWMatter.place_air(ctx, Vector2i(2, 2), vap)
	_assert(ctx.state.cell_at(Vector2i(2, 2)).air.kind == EWTypes.AirKind.VAPOR, "Flashover: Vapor dampened volatile Smoke into safe Vapor!")


func _test_oiled_coating_triad() -> void:
	# 1. OILED + HEAT = 2 piercing Oil Flare
	var st := EWState.new(); st.init_empty(6, 6)
	var k := EWScenarios._make_knight("k_oil", Vector2i(3, 3), 7)
	k.coating = EWTypes.Coating.OILED; k.coating_rounds = 2
	st.add_body(k)
	st.add_body(EWScenarios._make_sol(Vector2i(1, 3)))
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 3)})["state"]
	_assert(st.bodies["k_oil"].hp == 5 and st.bodies["k_oil"].burning_rounds > 0, "Oiled Triad: HEAT triggered 2 piercing Oil Flare!")

	# 2. OILED + FROST = Wax Root (cancels CHARGE!)
	var st2 := EWState.new(); st2.init_empty(6, 6)
	var k2 := EWScenarios._make_knight("k_wax", Vector2i(3, 3), 7)
	k2.coating = EWTypes.Coating.OILED; k2.coating_rounds = 2
	st2.add_body(k2)
	st2.add_body(EWScenarios._make_vela(Vector2i(1, 3)))
	var it := EWState.EnemyIntent.new()
	it.order = 1; it.enemy_id = "k_wax"; it.kind = EWTypes.IntentKind.CHARGE; it.dir = EWTypes.Dir.W; it.range_tiles = 2
	st2.intents.append(it)
	st2 = EWSim.simulate(st2, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 3)})["state"]
	_assert(st2.bodies["k_wax"].rooted and not EWQueries.compute_intent_preview(st2, st2.intents[0])["active"],
		"Oiled Triad: FROST triggered Wax Root & cancelled CHARGE intent!")

	# 3. OILED Heavy unit ignores weight & skids +1 tile on Force 1 Shove (without infinite dry-stone slide!)
	var st3 := EWState.new(); st3.init_empty(7, 5)
	var k3 := EWScenarios._make_knight("k_slp", Vector2i(3, 2), 7)
	k3.coating = EWTypes.Coating.OILED; k3.coating_rounds = 2
	st3.add_body(k3)
	st3.add_body(EWScenarios._make_sol(Vector2i(2, 2)))
	st3 = EWSim.simulate(st3, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 2)})["state"]
	_assert(st3.bodies["k_slp"].pos == Vector2i(5, 2) and st3.bodies["k_slp"].hp == 7,
		"Oiled Triad: OILED Heavy Knight ignored weight & skidded 1+1=2 tiles to (5,2) without infinite dry-stone slide!")


func _test_elevation_ledge_drop_and_range() -> void:
	var st := EWState.new(); st.init_empty(7, 5)
	EWScenarios._set_high(st, Vector2i(4, 2))
	st.add_body(EWScenarios._make_sol(Vector2i(2, 2)))
	st.add_body(EWScenarios._make_arsonist("a_ledge", Vector2i(3, 2), 4))
	# 1. Low(1) -> High(2) Ledge Collision
	var st1: EWState = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 2)})["state"]
	_assert(st1.bodies["a_ledge"].pos == Vector2i(3, 2) and st1.bodies["a_ledge"].hp == 3, "Elevation: Low->High ledge collision stopped & dealt 1 dmg!")

	# 2. High(2) Brittle enemy -> Low(1) Drop Slam + Brittle Burst (1 + 2 = 3 dmg!)
	var st2 := EWState.new(); st2.init_empty(7, 5)
	EWScenarios._set_high(st2, Vector2i(2, 2))
	EWScenarios._set_high(st2, Vector2i(3, 2))
	st2.add_body(EWScenarios._make_sol(Vector2i(2, 2)))
	var a_hi := EWScenarios._make_arsonist("a_hi", Vector2i(3, 2), 5)
	a_hi.brittle_rounds = 2
	st2.add_body(a_hi)
	# Also verify High Ground grants +1 range (CINDER_SURGE base 3 -> 4!)
	_assert(EWQueries.get_skill_valid_targets(st2, "hero_sol", "CINDER_SURGE").has(Vector2i(6, 2)), "Elevation: High ground grants +1 skill range (3->4)!")
	var st2b: EWState = EWSim.simulate(st2, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 2)})["state"]
	_assert(st2b.bodies["a_hi"].pos == Vector2i(4, 2) and st2b.bodies["a_hi"].hp == 2,
		"Elevation: High->Low Drop Slam + Brittle Burst dealt 3 dmg (5->2, got %d)" % st2b.bodies["a_hi"].hp)


func _test_overload_directional_knockback_no_mass_stun() -> void:
	var st := EWState.new(); st.init_empty(7, 5)
	EWScenarios._put_water(st, Vector2i(3, 2), 1)
	EWScenarios._put_water(st, Vector2i(4, 2), 1)
	st.add_body(EWScenarios._make_kael(Vector2i(1, 2)))
	st.add_body(EWScenarios._make_knight("k_epi", Vector2i(3, 2), 7))
	st.add_body(EWScenarios._make_knight("k_out", Vector2i(4, 2), 7))
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 2)})["state"]
	_assert(st.bodies["k_epi"].stunned and st.bodies["k_epi"].hp == 5, "Overload: Epicenter k_epi took 2 dmg & stunned")
	_assert(not st.bodies["k_out"].stunned and st.bodies["k_out"].pos == Vector2i(5, 2),
		"Overload: Non-epicenter k_out NOT stunned & blasted 1 tile outward to (5,2)!")


func _test_sequence_7_overwatch_and_6_law_rewrite() -> void:
	# 1. Sequence 7 Overwatch Trap intercepts charging enemy in Beat 4!
	var st := EWState.new(); st.init_empty(7, 5)
	st.sequence_rank = 7
	st.flux = 2
	st.add_body(EWScenarios._make_vela(Vector2i(1, 2)))
	var k := EWScenarios._make_knight("k_ow", Vector2i(5, 2), 7)
	k.coating = EWTypes.Coating.OILED; k.coating_rounds = 2
	st.add_body(k)
	var it := EWState.EnemyIntent.new()
	it.order = 1; it.enemy_id = "k_ow"; it.kind = EWTypes.IntentKind.CHARGE; it.dir = EWTypes.Dir.W; it.range_tiles = 2; it.damage = 3
	st.intents.append(it)
	st = EWSim.simulate(st, {"type": "OVERWATCH", "body_id": "hero_vela", "target": Vector2i(4, 2)})["state"]
	_assert(st.overwatch_traps.has(Vector2i(4, 2)), "Seq 7 Overwatch: Frost trap placed at (4,2)")
	st = EWSim.simulate(st, {"type": "WORLD_PULSE"})["state"]
	st = EWSim.simulate(st, {"type": "ENEMY_EXEC"})["state"]
	# Charging knight stepped onto (4,2), triggered FROST on OILED -> Rooted mid-charge!
	_assert(st.bodies["k_ow"].pos == Vector2i(4, 2) and st.bodies["hero_vela"].hp == 5,
		"Seq 7 Overwatch: Trap intercepted charging oiled Knight at (4,2)!")

	# 2. Sequence 6 Law Rewrite: Conductive Stone Wall bridges electricity!
	var st2 := EWState.new(); st2.init_empty(7, 5)
	st2.sequence_rank = 6
	st2.flux = 2
	EWScenarios._set_wall(st2, Vector2i(3, 2))
	EWScenarios._put_water(st2, Vector2i(2, 2))
	EWScenarios._put_water(st2, Vector2i(4, 2))
	st2.add_body(EWScenarios._make_kael(Vector2i(1, 2)))
	st2.add_body(EWScenarios._make_knight("dummy_lw", Vector2i(6, 4), 7))
	st2 = EWSim.simulate(st2, {"type": "REWRITE_LAW", "law_kind": EWTypes.LawKind.CONDUCTIVE, "target": Vector2i(3, 2)})["state"]
	st2 = EWSim.simulate(st2, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(2, 2)})["state"]
	_assert(st2.cell_at(Vector2i(4, 2)).surface.spark == 1, "Seq 6 Law Rewrite: Conductive Stone Wall bridged lightning across wall to (4,2)!")


func _test_heavy_on_ice_vs_empty_ice_shatter() -> void:
	var st := _mk_st(8, 8)
	for x in [3, 4]:
		EWScenarios._put_ice(st, Vector2i(x, 3))
	st.add_body(EWScenarios._make_sol(Vector2i(2, 3))); st.add_body(EWScenarios._make_knight("k_ice", Vector2i(3, 3), 7))
	var st2: EWState = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 3)})["state"]
	_assert(st2.bodies["k_ice"].pos == Vector2i(5, 3), "Edge1: Heavy Knight ON Ice slides with Force 1 to (5,3)")

	var st_b := _mk_st(8, 8)
	EWScenarios._put_ice(st_b, Vector2i(3, 3))
	st_b.add_body(EWScenarios._make_sol(Vector2i(2, 3))); st_b.add_body(EWScenarios._make_arsonist("a_far", Vector2i(5, 3), 4))
	var rb := EWSim.simulate(st_b, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 3)})
	_assert(rb["state"].cell_at(Vector2i(3, 3)).surface == null and rb["state"].bodies["a_far"].hp == 3,
		"Edge1B: Empty Ice shattered -> 2-tile Shard Wave hit (5,3)")


func _test_frost_on_vapor_over_burning_unit() -> void:
	var st := _mk_st(6, 6)
	_put_vapor(st, Vector2i(3, 3), 3)
	var arson := EWScenarios._make_arsonist("a1", Vector2i(3, 3), 4)
	arson.burning_rounds = 2; arson.temp = 1
	st.add_body(arson); st.add_body(EWScenarios._make_vela(Vector2i(1, 3)))
	var st2: EWState = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 3)})["state"]
	var a2: EWState.BodyEntity = st2.bodies["a1"]
	var ok_e2 := st2.cell_at(Vector2i(3, 3)).air == null and a2.burning_rounds == 0 and a2.brittle_rounds == 2
	ok_e2 = ok_e2 and EWState.get_effective_coating(a2) == EWTypes.Coating.WET
	_assert(ok_e2, "Edge2: Cold rain extinguished burning enemy, triggered Thermal Shock, and coated WET!")


func _test_charged_unit_pushed_into_charged_water_overload() -> void:
	var st := _mk_st(6, 6)
	EWScenarios._put_water(st, Vector2i(4, 3), 1)
	var k := EWScenarios._make_knight("k1", Vector2i(3, 3), 7); k.spark = 1
	st.add_body(k); st.add_body(EWScenarios._make_kael(Vector2i(2, 3)))
	var cmd_e3 := {"type": "SKILL", "body_id": "hero_kael", "skill_id": "RAIL_IMPULSE", "target": Vector2i(3, 3), "dir": EWTypes.Dir.E}
	var st2: EWState = EWSim.simulate(st, cmd_e3)["state"]
	_assert(st2.bodies["k1"].pos == Vector2i(5, 3) and st2.bodies["k1"].hp == 5 and st2.bodies["k1"].stunned,
		"Edge3: Charged Knight entering Charged Water triggered OVERLOAD!")


func _test_water_tank_freeze_slide_shatter_unseal() -> void:
	var st := _mk_st(8, 8)
	st.add_body(EWScenarios.make_prop("WATER_TANK", "tank1", Vector2i(3, 3)))
	for x in [4, 5]:
		EWScenarios._put_ice(st, Vector2i(x, 3))
	st.add_body(EWScenarios._make_knight("k_tgt", Vector2i(6, 3), 7))
	st.add_body(EWScenarios._make_kael(Vector2i(3, 1))); st.add_body(EWScenarios._make_vela(Vector2i(3, 5)))
	st.add_body(EWScenarios._make_sol(Vector2i(2, 3)))
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 3)})["state"]
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 3)})["state"]
	_assert(st.bodies["tank1"].archetype == "ICE_BLOCK" and st.bodies["tank1"].spark == 1, "Edge4: Tank frozen to sealed ICE_BLOCK")
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 3)})["state"]
	_assert(not st.bodies.has("tank1") and st.bodies["k_tgt"].hp == 5 and st.bodies["k_tgt"].stunned,
		"Edge4: Sliding Thunder Ice Block shattered & stunned Knight at (6,3)!")


func _test_3_enemy_domino_slide_chain() -> void:
	var st := _mk_st(8, 8)
	EWScenarios._set_wall(st, Vector2i(6, 3))
	st.add_body(EWScenarios._make_sol(Vector2i(1, 3))); st.add_body(EWScenarios._make_arsonist("e1", Vector2i(2, 3), 4))
	st.add_body(EWScenarios._make_arsonist("e2", Vector2i(3, 3), 4)); st.add_body(EWScenarios._make_arsonist("e3", Vector2i(4, 3), 4))
	for x in [2, 3, 4, 5]:
		EWScenarios._put_ice(st, Vector2i(x, 3))
	var st2: EWState = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(2, 3)})["state"]
	_assert(st2.bodies["e1"].hp == 3 and st2.bodies["e2"].hp == 2 and st2.bodies["e3"].hp == 2 and st2.bodies["e3"].pos == Vector2i(5, 3),
		"Edge5: 3-enemy domino + wall slam verified")


func _test_wooden_bridge_burn_collapse_pit() -> void:
	var st := _mk_st(6, 6)
	EWScenarios._set_wood_bridge(st, Vector2i(3, 3))
	st.add_body(EWScenarios._make_sol(Vector2i(1, 3))); st.add_body(EWScenarios._make_knight("k_br", Vector2i(3, 3), 7))
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 3)})["state"]
	st = EWSim.simulate(st, {"type": "WORLD_PULSE"})["state"]
	_assert(st.cell_at(Vector2i(3, 3)).terrain.durability == 1, "Edge6: Bridge durability 2->1 after Pulse 1")
	st = EWSim.simulate(st, {"type": "ENEMY_EXEC"})["state"]
	st = EWSim.simulate(st, {"type": "ADVANCE_ROUND"})["state"]
	if st.bodies.has("k_br") and st.bodies["k_br"].pos != Vector2i(3, 3):
		st.move_body_coord(st.bodies["k_br"], Vector2i(3, 3))
	st = EWSim.simulate(st, {"type": "WORLD_PULSE"})["state"]
	_assert(st.cell_at(Vector2i(3, 3)).terrain.kind == EWTypes.TerrainKind.PIT and not st.bodies.has("k_br"),
		"Edge6: Bridge collapsed into PIT & killed Knight!")


func _test_wind_shadow_and_midair_storm_collision() -> void:
	var st := _mk_st(7, 5); st.wind = EWTypes.Dir.E
	EWScenarios._set_wall(st, Vector2i(4, 2))
	_put_vapor(st, Vector2i(3, 2), 3, 1); _put_vapor(st, Vector2i(2, 2), 3, 1)
	st.add_body(EWScenarios._make_knight("k_under", Vector2i(3, 2), 7)); st.add_body(EWScenarios._make_kael(Vector2i(0, 0)))
	var st2: EWState = EWSim.simulate(st, {"type": "WORLD_PULSE"})["state"]
	_assert(st2.cell_at(Vector2i(4, 2)).air == null and st2.bodies["k_under"].hp == 5 and st2.bodies["k_under"].stunned,
		"Edge7: Mid-air dual Storm Vapor collision in Wind Shadow triggered Overload!")


func _test_sticky_wax_brakes_ice_slide() -> void:
	var st := _mk_st(8, 5)
	EWScenarios._set_pit(st, Vector2i(6, 2))
	for x in [3, 4]:
		EWScenarios._put_ice(st, Vector2i(x, 2))
	var wax := EWState.SurfaceLayer.new(); wax.substance = EWTypes.Substance.OIL; wax.phase = -1
	st.cell_at(Vector2i(5, 2)).surface = wax
	st.add_body(EWScenarios._make_sol(Vector2i(1, 2))); st.add_body(EWScenarios._make_arsonist("a_s", Vector2i(2, 2), 4))
	var st2: EWState = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(2, 2)})["state"]
	_assert(st2.bodies.has("a_s") and st2.bodies["a_s"].pos == Vector2i(5, 2), "Edge8: Sticky Wax braked sliding enemy before Pit!")


func _test_intuition_and_edge_hardening() -> void:
	# 1. CHARGE Intent Preview stops at PIT & Knight dies in Beat 4 without hitting hero behind pit
	var st_pit := _mk_st(6, 5)
	EWScenarios._set_pit(st_pit, Vector2i(2, 2))
	st_pit.add_body(EWScenarios._make_kael(Vector2i(1, 2))); st_pit.add_body(EWScenarios._make_knight("k_pit", Vector2i(3, 2), 7))
	var it_p := _add_intent(st_pit, "k_pit", EWTypes.IntentKind.CHARGE, EWTypes.Dir.W, 3, 2, 2)
	var prev_p := EWQueries.compute_intent_preview(st_pit, it_p)
	_assert(prev_p["tiles"].size() == 1 and prev_p["tiles"][0] == Vector2i(2, 2),
		"WYSIWYG: CHARGE preview stops at PIT (2,2), not misleadingly crossing to hero!")
	var st_pit_after: EWState = EWSim.simulate(st_pit, {"type": "END_TURN"})["state"]
	_assert(not st_pit_after.bodies.has("k_pit") and st_pit_after.bodies["hero_kael"].hp == 7,
		"WYSIWYG: Charging Knight fell into PIT at (2,2) without hitting hero!")

	# 2. CHARGE onto Overwatch [SPARK] over already-charged water drains knockback and halts charge cleanly
	var st_ow := _mk_st(6, 5)
	EWScenarios._put_water(st_ow, Vector2i(2, 2), 1)
	st_ow.overwatch_traps[Vector2i(2, 2)] = {"caster_id": "hero_kael", "verb": EWTypes.Verb.SPARK}
	st_ow.add_body(EWScenarios._make_kael(Vector2i(0, 2))); st_ow.add_body(EWScenarios._make_vela(Vector2i(1, 2)))
	st_ow.add_body(EWScenarios._make_knight("k_ow", Vector2i(3, 2), 7))
	_add_intent(st_ow, "k_ow", EWTypes.IntentKind.CHARGE, EWTypes.Dir.W, 3, 2, 2)
	var st_ow_after: EWState = EWSim.simulate(st_ow, {"type": "END_TURN"})["state"]
	_assert(st_ow_after.bodies["hero_vela"].hp == 5 and st_ow_after.bodies["k_ow"].hp == 5,
		"Overwatch Sync: Overload trap halted charging Knight at (2,2), saving Vela cleanly!")

	# 3. Water Slosh (SHOVE empty WATER(spark=1)) extinguishes burning enemy AND triggers Overload on spark=1 body!
	var st_w := _mk_st(6, 5)
	EWScenarios._put_water(st_w, Vector2i(2, 2), 1); st_w.add_body(EWScenarios._make_sol(Vector2i(1, 2)))
	var e_burn := EWScenarios._make_knight("k_b", Vector2i(3, 2), 7); e_burn.burning_rounds = 2; e_burn.spark = 1
	st_w.add_body(e_burn)
	var st_w2: EWState = EWSim.simulate(st_w, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(2, 2)})["state"]
	_assert(st_w2.bodies["k_b"].burning_rounds == 0 and st_w2.bodies["k_b"].hp == 5 and st_w2.bodies["k_b"].stunned,
		"Water Slosh: Pushing charged water onto burning+charged Knight extinguished burn AND triggered Overload!")

	# 4. Mid-path Hero Move stops cleanly when tile 1 triggers Overload stun
	var st_mv := _mk_st(6, 5); EWScenarios._put_water(st_mv, Vector2i(2, 2), 1)
	var kael := EWScenarios._make_kael(Vector2i(1, 2)); kael.spark = 1
	st_mv.add_body(kael); st_mv.add_body(EWScenarios._make_knight("d_mv", Vector2i(5, 4), 7))
	var st_mv2: EWState = EWSim.simulate(st_mv, {"type": "MOVE", "body_id": "hero_kael", "target": Vector2i(3, 2)})["state"]
	_assert(st_mv2.bodies["hero_kael"].pos == Vector2i(2, 2) and st_mv2.bodies["hero_kael"].stunned,
		"Move Stop: Mid-path Overload stunned Kael at (2,2) and halted remaining walk steps!")

	# 5. Blight weakens intent preview cleanly & WATER_FLASK emits SURFACE events for preview
	var st_bl := _mk_st(6, 5)
	var kb := EWScenarios._make_knight("k_bl", Vector2i(3, 2), 7); kb.blight = 1
	st_bl.add_body(kb); st_bl.add_body(EWScenarios._make_vela(Vector2i(1, 2)))
	var it_bl := _add_intent(st_bl, "k_bl", EWTypes.IntentKind.CHARGE, EWTypes.Dir.W, 3, 2, 2)
	var p_bl := EWQueries.compute_intent_preview(st_bl, it_bl)
	_assert(bool(p_bl["weakened"]) and int(p_bl["eff_damage"]) == 2 and int(p_bl["eff_force"]) == 1,
		"UI/Preview: Blight reports weakened=true, eff_damage=2, eff_force=1")
	st_bl.flux = 1
	var r_wf := EWSim.simulate(st_bl, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "WATER_FLASK", "target": Vector2i(2, 3), "dir": EWTypes.Dir.E})
	var surf_ev := 0
	for ev: Dictionary in r_wf["events"]:
		if String(ev.get("type", "")) == "SURFACE":
			surf_ev += 1
	_assert(surf_ev >= 2, "Preview Parity: WATER_FLASK emits SURFACE events for both splashed tiles")


func _test_all_6_relics_blessings_and_curses() -> void:
	# 1. RESIN_MANTLE
	var st := EWState.new(); st.init_empty(6, 6)
	var h := EWScenarios._make_vela(Vector2i(3, 3)); h.relic_ids = ["RESIN_MANTLE"]
	st.add_body(h); st.add_body(EWScenarios._make_sol(Vector2i(1, 3)))
	st.add_body(EWScenarios._make_kael(Vector2i(3, 1))); st.add_body(EWScenarios._make_knight("d1", Vector2i(5, 5)))
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 3)})["state"]
	_assert(st.bodies["hero_vela"].spark == 0, "Relic(Resin): Blessing immune to Spark")
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 3)})["state"]
	_assert(st.bodies["hero_vela"].burning_rounds == 2 and not EWState.is_immune_spark(st.bodies["hero_vela"]), "Relic(Resin): Curse burns & disables immunity!")

	# 2. GLACIER_GREAVES
	var st2 := EWState.new(); st2.init_empty(6, 6)
	EWScenarios._put_water(st2, Vector2i(2, 2)); EWScenarios._set_wall(st2, Vector2i(4, 2))
	st2.add_body(EWScenarios._make_vela(Vector2i(2, 2), false, true))
	st2.add_body(EWScenarios._make_sol(Vector2i(2, 3))); st2.add_body(EWScenarios._make_knight("d2", Vector2i(5, 5)))
	st2 = EWSim.simulate(st2, {"type": "MOVE", "body_id": "hero_vela", "target": Vector2i(3, 2)})["state"]
	_assert(EWState.is_sealed_surface(st2.cell_at(Vector2i(2, 2)).surface), "Relic(Greaves): Blessing froze vacated water!")
	st2.move_body_coord(st2.bodies["hero_sol"], Vector2i(2, 2))
	st2 = EWSim.simulate(st2, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 2)})["state"]
	_assert(st2.bodies["hero_vela"].hp == 2, "Relic(Greaves): Curse took 1+2=3 dmg (5->2)")

	# 3. GALVANIC_CHALICE
	var st3 := EWState.new(); st3.init_empty(6, 6)
	var vc := EWScenarios._make_vela(Vector2i(2, 2), true); vc.coating = EWTypes.Coating.WET; vc.coating_rounds = 2
	st3.add_body(vc); st3.add_body(EWScenarios._make_knight("e1", Vector2i(5, 5)))
	st3 = EWSim.simulate(st3, {"type": "WORLD_PULSE"})["state"]
	_assert(st3.bodies["hero_vela"].hp == 4, "Relic(Chalice): Curse dealt 1 self-corrosion while WET")

	# 4. CONTRA_CHIME
	var st4 := EWState.new(); st4.init_empty(7, 5); st4.wind = EWTypes.Dir.E
	st4.add_body(EWScenarios._make_sol(Vector2i(2, 2), true))
	st4.add_body(EWScenarios._make_kael(Vector2i(1, 2))); st4.add_body(EWScenarios._make_knight("d4", Vector2i(6, 4)))
	st4 = EWSim.simulate(st4, {"type": "FLIP_WIND", "body_id": "hero_sol"})["state"]
	_assert(st4.wind == EWTypes.Dir.W, "Relic(Chime): Free wind flip E->W")
	st4 = EWSim.simulate(st4, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "SHOVE", "target": Vector2i(2, 2)})["state"]
	_assert(st4.bodies["hero_sol"].pos == Vector2i(4, 2), "Relic(Chime): Curse pushed 1+1=2 tiles!")

	# 5. CINDER_WICK (6th Relic!)
	var st5 := EWState.new(); st5.init_empty(6, 6)
	var sw := EWScenarios._make_sol(Vector2i(2, 2), false, true)
	st5.add_body(sw); st5.add_body(EWScenarios._make_knight("d5", Vector2i(5, 5)))
	_assert(EWState.get_effective_coating(sw) == EWTypes.Coating.OILED, "Relic(Cinder Wick): Curse permanently forces OILED coating")
	EWScenarios._put_smoke(st5, Vector2i(2, 2), 3)
	st5 = EWSim.simulate(st5, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 2)})["state"]
	var has_adj_smoke := st5.cell_at(Vector2i(3, 1)).air != null or st5.cell_at(Vector2i(4, 2)).air != null or st5.cell_at(Vector2i(3, 3)).air != null
	_assert(has_adj_smoke, "Relic(Cinder Wick): Blessing emitted adjacent SMOKE on HEAT!")
	st5.bodies["hero_sol"].acted_this_turn = false
	st5 = EWSim.simulate(st5, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(2, 2)})["state"]
	_assert(st5.bodies["hero_sol"].hp == 6, "Relic(Cinder Wick): Blessing immune to Flashover damage!")


func _test_boss_dual_phase_stagger_and_anti_permastagger() -> void:
	var st := EWScenarios.build("puzzle_railgun")
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "VITRIOL_VIAL", "target": Vector2i(6, 4)})["state"]
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(2, 4)})["state"]
	_assert(st.bodies["boss_furnace"].staggered, "Boss: Staggered on Round 1")
	st.add_body(EWScenarios.make_prop("METAL_HUSK", "test_metal", Vector2i(2, 4)))
	st = EWSim.simulate(st, {"type": "END_TURN"})["state"]
	_assert(st.bodies["hero_kael"].hp == 7, "Boss: Stagger cancelled lethal 3x3 Slam")
	_assert(st.bodies["test_metal"].pos.x > 2, "Boss: Phase A Magnet Pull STILL executed while staggered!")
	_assert(st.bodies["boss_furnace"].stagger_immune_rounds == 1, "Boss: Gained 1-round Anti-Permastagger immunity!")

	var bpos: Vector2i = st.bodies["boss_furnace"].pos
	st.bodies["boss_furnace"].spark = 1
	var hp_before: int = st.bodies["boss_furnace"].hp
	st.move_body_coord(st.bodies["hero_kael"], bpos + Vector2i(-2, 0))
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": bpos})["state"]
	_assert(st.bodies["boss_furnace"].hp == hp_before - 2 and not st.bodies["boss_furnace"].staggered,
		"Boss: Anti-Permastagger blocked consecutive turn stagger!")


func _test_campaign_4_stage_progression() -> void:
	var camp := EWCampaign.new()
	var s1 := camp.start_new()
	_assert(s1.scenario_id == "aqueduct_trial" and s1.sequence_rank == 9, "Campaign: Stage 1 starts at Sequence 9")
	var offer1 := camp.get_relic_offer()
	_assert(offer1.size() == 3, "Campaign: Post-stage 1 offers 3 relics")
	var s2 := camp.advance_after_victory(s1, "CINDER_WICK", "hero_sol")
	_assert(s2.scenario_id == "oil_bridge_ambush" and s2.sequence_rank == 8, "Campaign: Stage 2 promotes to Sequence 8")
	_assert(s2.bodies["hero_sol"].relic_ids.has("CINDER_WICK"), "Campaign: Drafted relic CINDER_WICK carried into Stage 2")
	var s3 := camp.advance_after_victory(s2, "LIGHTNING_PLATE", "hero_kael")
	_assert(s3.scenario_id == "gale_altar" and s3.sequence_rank == 7 and s3.bodies["hero_kael"].armor == 2,
		"Campaign: Stage 3 promotes to Sequence 7 & applies LIGHTNING_PLATE +1 armor")
	var s4 := camp.advance_after_victory(s3, "GALVANIC_CHALICE", "hero_vela")
	_assert(s4.scenario_id == "boss_furnace" and s4.sequence_rank == 6, "Campaign: Stage 4 promotes to Sequence 6 Boss")


func _test_flat_ground_liquid_invariance() -> void:
	var st := EWState.new(); st.init_empty(6, 6)
	EWScenarios._put_water(st, Vector2i(3, 3))
	EWScenarios._put_oil(st, Vector2i(1, 4))
	var st2: EWState = EWSim.simulate(st, {"type": "WORLD_PULSE"})["state"]
	_assert(st2.cell_at(Vector2i(3, 3)).surface != null and st2.cell_at(Vector2i(3, 2)).surface == null, "Inv7: Flat water stays put")
	_assert(st2.cell_at(Vector2i(1, 4)).surface != null and st2.cell_at(Vector2i(1, 3)).surface == null, "Inv7: Flat oil stays put")


func _test_surface_displacement_and_water_blaze() -> void:
	var st := EWState.new(); st.init_empty(6, 6); st.flux = 1
	st.add_body(EWScenarios._make_vela(Vector2i(1, 2)))
	EWScenarios._put_oil(st, Vector2i(2, 2))
	var cmd := {"type": "SKILL", "body_id": "hero_vela", "skill_id": "WATER_FLASK", "target": Vector2i(2, 2), "dir": EWTypes.Dir.E}
	var st2: EWState = EWSim.simulate(st, cmd)["state"]
	_assert(st2.cell_at(Vector2i(2, 2)).surface.substance == EWTypes.Substance.WATER, "Displace: (2,2) now Water")
	_assert(st2.cell_at(Vector2i(4, 2)).surface != null or st2.cell_at(Vector2i(3, 2)).surface != null, "Displace: Oil pushed forward rather than deleted")


func _test_v5_first_principles_upgrades() -> void:
	# 1. Unified 1-Flux Quick-Prep Catalyst self-combo (0 Action, 1 Flux, max 1/turn per hero!)
	var st := EWState.new(); st.init_empty(6, 6); st.flux = 0
	st.add_body(EWScenarios._make_sol(Vector2i(1, 2)))
	st.add_body(EWScenarios._make_knight("k_cat", Vector2i(3, 2), 7))
	var r_cat_no_flux := EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "OIL_CASK", "target": Vector2i(3, 2), "dir": EWTypes.Dir.E})
	_assert(not r_cat_no_flux["valid"], "Unified Flux: Rejects Quick Catalyst at 0 Flux!")
	st.flux = 1
	var r_cat := EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "OIL_CASK", "target": Vector2i(3, 2), "dir": EWTypes.Dir.E})
	var sol_c: EWState.BodyEntity = r_cat["state"].bodies["hero_sol"]
	_assert(r_cat["valid"] and not sol_c.acted_this_turn and sol_c.catalyst_used_this_turn and r_cat["state"].flux == 0,
		"Unified Flux: OIL_CASK cost 0 Action and 1 Flux (1->0)!")
	var st_cat2: EWState = r_cat["state"].clone(); st_cat2.flux = 1
	var r_cat2 := EWSim.simulate(st_cat2, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "OIL_CASK", "target": Vector2i(3, 2), "dir": EWTypes.Dir.E})
	_assert(not r_cat2["valid"],
		"Unified Flux: Rejects second catalyst by same hero in same turn")
	var r_ign := EWSim.simulate(r_cat["state"], {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 2)})
	_assert(r_ign["valid"] and r_ign["state"].bodies["k_cat"].hp == 5 and r_ign["state"].flux == 1,
		"Unified Flux: Sol self-comboed OIL_CASK -> CINDER_SURGE Oil Flare in ONE turn and earned Flux back (0->1)!")

	# 2. Empowered ARC_LANCE No-Self-Overload + 6-tile extended reach
	var st2 := EWState.new(); st2.init_empty(8, 5); st2.sequence_rank = 8; st2.flux = 1
	for x in range(2, 7):
		EWScenarios._put_water(st2, Vector2i(x, 2))
	st2.add_body(EWScenarios._make_kael(Vector2i(1, 2)))
	st2.add_body(EWScenarios._make_knight("k_far", Vector2i(6, 2), 7))
	var r_arc := EWSim.simulate(st2, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(2, 2), "empowered": true})
	_assert(r_arc["valid"] and r_arc["state"].bodies["k_far"].hp == 7 and r_arc["state"].bodies["k_far"].spark == 1,
		"v5(No-Self-Overload): Empowered ARC_LANCE charged 6-tile water network WITHOUT cheap 1-click self-overload!")

	# 3. Composable Thermal Shock: Chilled + OILED + HEAT triggers BOTH Brittle AND Oil Flare!
	var st3 := EWState.new(); st3.init_empty(6, 6)
	var k_sh := EWScenarios._make_knight("k_sh", Vector2i(3, 2), 7)
	k_sh.chilled_rounds = 1; k_sh.temp = -1; k_sh.coating = EWTypes.Coating.OILED; k_sh.coating_rounds = 2
	st3.add_body(k_sh)
	st3.add_body(EWScenarios._make_sol(Vector2i(1, 2)))
	var r_sh := EWSim.simulate(st3, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 2)})
	_assert(r_sh["state"].bodies["k_sh"].brittle_rounds > 0 and r_sh["state"].bodies["k_sh"].hp == 5,
		"v5(Composable Shock): Chilled+OILED+HEAT triggered BOTH Brittle AND 2-pierce Oil Flare!")

	# 4. Cardinal Sniper Ray: Iron Spike shield + Push Sniper redirects friendly fire!
	var st4 := EWState.new(); st4.init_empty(7, 5); st4.flux = 1
	st4.add_body(EWScenarios._make_kael(Vector2i(1, 2)))
	st4.add_body(EWScenarios._make_sniper("sn_ray", Vector2i(5, 2), 4))
	var it_sn := EWState.EnemyIntent.new()
	it_sn.order = 1; it_sn.enemy_id = "sn_ray"; it_sn.kind = EWTypes.IntentKind.RANGED_SNIPE
	it_sn.dir = EWTypes.Dir.W; it_sn.range_tiles = 6; it_sn.damage = 3
	st4.intents.append(it_sn)
	# Drop free IRON_SPIKE at (3,2) in front of sniper -> absorbs shot!
	var st4_blk: EWState = EWSim.simulate(st4, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "IRON_SPIKE", "target": Vector2i(3, 2)})["state"]
	var st4_end: EWState = EWSim.simulate(st4_blk, {"type": "END_TURN"})["state"]
	_assert(st4_end.bodies["hero_kael"].hp == 7 and not st4_end.bodies.has("spike_1_3_2"),
		"v5(Sniper Ray): Free IRON_SPIKE intercepted Sniper laser beam, saving Kael!")

	# Push Sniper South from (5,2) -> (5,3) where an enemy Arsonist sits at (2,3) -> Friendly Fire!
	var st4b := st4.clone()
	st4b.add_body(EWScenarios._make_sol(Vector2i(5, 1)))
	st4b.add_body(EWScenarios._make_arsonist("ar_ff", Vector2i(2, 3), 4))
	st4b = EWSim.simulate(st4b, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(5, 2)})["state"]
	var r_ff := EWSim.simulate(st4b, {"type": "END_TURN"})
	_assert(r_ff["state"].bodies["ar_ff"].hp == 1 and r_ff["state"].bodies["hero_kael"].hp == 7,
		"v5(Sniper Ray): Shoving Sniper South redirected laser into enemy Arsonist (4->1 HP)!")

	# 5. Spawn Portals: Piercing Block + Burn Bridge Pit Kill + Persistent Overwatch Ambush!
	var st5 := EWState.new(); st5.init_empty(7, 5); st5.sequence_rank = 7; st5.flux = 2
	EWScenarios._set_wood_bridge(st5, Vector2i(4, 2))
	st5.cell_at(Vector2i(4, 2)).terrain.durability = 1
	st5.cell_at(Vector2i(4, 2)).terrain.burning_fuel = 1
	st5.add_body(EWScenarios._make_kael(Vector2i(2, 2), true)) # Armor 2!
	st5.add_body(EWScenarios._make_vela(Vector2i(1, 3)))
	EWScenarios._put_water(st5, Vector2i(3, 3))
	EWScenarios._add_spawn_portal(st5, Vector2i(2, 2), "ARSONIST", "sp_blk", 1, 4) # Blocked by 2-Armor Kael!
	EWScenarios._add_spawn_portal(st5, Vector2i(4, 2), "ARSONIST", "sp_pit", 1, 4) # On collapsing bridge!
	EWScenarios._add_spawn_portal(st5, Vector2i(3, 3), "ARSONIST", "sp_ow", 1, 4)  # Wet tile for Overwatch Frost!
	# Vela places FREE-ACTION Overwatch Frost on (3,3) (ttl=2!)
	var r_ow := EWSim.simulate(st5, {"type": "OVERWATCH", "body_id": "hero_vela", "target": Vector2i(3, 3)})
	_assert(r_ow["valid"] and not r_ow["state"].bodies["hero_vela"].acted_this_turn,
		"v5(Free Overwatch): Placing Seq 7 Overwatch did NOT consume Vela's Main Action!")
	var st5_r2: EWState = EWSim.simulate(r_ow["state"], {"type": "END_TURN"})["state"]
	_assert(st5_r2.bodies["hero_kael"].hp == 6, "v5(Spawn Block): Piercing crush bypassed 2-Armor Kael (7->6 HP)!")
	_assert(not st5_r2.bodies.has("sp_blk") and st5_r2.find_pending_spawn_at(Vector2i(2, 2)) != null,
		"v5(Spawn Block): Blocked portal stayed delayed 1 round!")
	_assert(not st5_r2.bodies.has("sp_pit") and st5_r2.find_pending_spawn_at(Vector2i(4, 2)) == null,
		"v5(Spawn Pit): Burned bridge turned to PIT and killed emerging reinforcement!")
	_assert(st5_r2.bodies.has("sp_ow") and st5_r2.bodies["sp_ow"].frozen,
		"v5(Overwatch Portal Ambush): Persistent Frost Overwatch froze emerging wet enemy on arrival!")

	# 6. Active Ambient Biomes (FROST freezes water & eternal ice; ARID evaporates water, melts ice in 1 pulse & fuel+1)
	var st_fr := EWState.new(); st_fr.init_empty(5, 5); st_fr.ambient_temp = EWTypes.AmbientTemp.FROST
	EWScenarios._put_ice(st_fr, Vector2i(2, 2))
	EWScenarios._put_water(st_fr, Vector2i(1, 2))
	for _i in range(4):
		st_fr = EWSim.simulate(st_fr, {"type": "WORLD_PULSE"})["state"]
		st_fr.beat = EWTypes.Beat.PLAYER
	_assert(EWState.is_sealed_surface(st_fr.cell_at(Vector2i(2, 2)).surface), "Biome FROST: Ice never melts naturally!")
	_assert(EWState.is_sealed_surface(st_fr.cell_at(Vector2i(1, 2)).surface), "Biome FROST: Standing liquid water froze into Ice on Beat 3!")
	var st_ar := EWState.new(); st_ar.init_empty(5, 5); st_ar.ambient_temp = EWTypes.AmbientTemp.ARID
	EWScenarios._put_ice(st_ar, Vector2i(2, 2))
	EWScenarios._put_water(st_ar, Vector2i(1, 2))
	st_ar = EWSim.simulate(st_ar, {"type": "WORLD_PULSE"})["state"]
	_assert(st_ar.cell_at(Vector2i(2, 2)).surface.phase == 0, "Biome ARID: Ice melts to liquid water in 1 pulse!")
	var ar_c := st_ar.cell_at(Vector2i(1, 2))
	_assert(ar_c.surface == null and ar_c.air != null and ar_c.air.kind == EWTypes.AirKind.VAPOR,
		"Biome ARID: Standing non-spring liquid water evaporated into Vapor on Beat 3!")
	_assert(EWState.get_effective_blaze_fuel(st_ar) == st_ar.config.blaze_fuel + 1, "Biome ARID: Blaze fuel boosted +1!")

	# 7. 2-Phase Boss Furnace (Odd=Magnet Slam, Even=Vent Eruption) + Relic Move Deltas & Galvanic Shove + South-drag Rime
	var st_b := EWScenarios.build("boss_furnace")
	_assert(st_b.intents.any(func(it: EWState.EnemyIntent) -> bool: return it.kind == EWTypes.IntentKind.BOSS_MAGNET_SLAM),
		"v5(2-Phase Boss): Round 1 telegraphs BOSS_MAGNET_SLAM")
	var st_b2: EWState = EWSim.simulate(st_b, {"type": "END_TURN"})["state"]
	_assert(st_b2.intents.any(func(it: EWState.EnemyIntent) -> bool: return it.kind == EWTypes.IntentKind.BOSS_VENT_ERUPTION),
		"v5(2-Phase Boss): Round 2 switches to BOSS_VENT_ERUPTION!")
	var k_pl := EWScenarios._make_kael(Vector2i(1, 1), true)
	var v_gr := EWScenarios._make_vela(Vector2i(2, 2), false, true)
	_assert(EWQueries.get_body_move_budget(k_pl) == 2, "v5(Relic Curse): LIGHTNING_PLATE reduces Kael MP 3->2!")
	_assert(EWQueries.get_body_move_budget(v_gr) == 5, "v5(Relic Blessing): GLACIER_GREAVES boosts Vela MP 4->5!")

	var st_gs := EWState.new(); st_gs.init_empty(6, 6)
	var s_ch := EWScenarios._make_sol(Vector2i(2, 2))
	s_ch.relic_ids.append("GALVANIC_CHALICE")
	st_gs.add_body(s_ch)
	st_gs.add_body(EWScenarios._make_knight("k_gs", Vector2i(3, 2), 7))
	var st_gs2: EWState = EWSim.simulate(st_gs, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 2)})["state"]
	_assert(st_gs2.bodies["k_gs"].armor == 1 and st_gs2.bodies["k_gs"].spark == 1,
		"v5(Galvanic Shove): Any hero with GALVANIC_CHALICE strips 1 armor & sparks Metal on SHOVE!")

	var st_rs := EWState.new(); st_rs.init_empty(6, 6); st_rs.sequence_rank = 8; st_rs.flux = 1
	st_rs.add_body(EWScenarios._make_vela(Vector2i(1, 2)))
	EWScenarios._put_water(st_rs, Vector2i(3, 1))
	EWScenarios._put_water(st_rs, Vector2i(3, 2))
	EWScenarios._put_water(st_rs, Vector2i(3, 3))
	var st_rs2: EWState = EWSim.simulate(st_rs, {
		"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP",
		"target": Vector2i(3, 2), "dir": EWTypes.Dir.S, "empowered": true
	})["state"]
	_assert(EWState.is_sealed_surface(st_rs2.cell_at(Vector2i(3, 1)).surface) and EWState.is_sealed_surface(st_rs2.cell_at(Vector2i(3, 3)).surface),
		"v5(Rime Axis Fix): South-drag Empowered RIME_SNAP froze vertical N-S 3-tile line!")

	# 8. Overwatch Inv13 safety: collapsing bridge & Timber Warden wall clear traps cleanly!
	var st_owc := EWState.new(); st_owc.init_empty(6, 6); st_owc.sequence_rank = 7; st_owc.flux = 2
	EWScenarios._set_wood_bridge(st_owc, Vector2i(3, 2))
	st_owc.cell_at(Vector2i(3, 2)).terrain.durability = 1
	st_owc.cell_at(Vector2i(3, 2)).terrain.burning_fuel = 1
	st_owc.add_body(EWScenarios._make_kael(Vector2i(1, 2)))
	st_owc.add_body(EWScenarios._make_knight("k_dummy", Vector2i(5, 5), 7))
	st_owc = EWSim.simulate(st_owc, {"type": "OVERWATCH", "body_id": "hero_kael", "target": Vector2i(3, 2)})["state"]
	_assert(st_owc.overwatch_traps.has(Vector2i(3, 2)), "v5(Overwatch Safety): Trap placed on burning bridge")
	st_owc = EWSim.simulate(st_owc, {"type": "WORLD_PULSE"})["state"]
	_assert(st_owc.cell_at(Vector2i(3, 2)).terrain.kind == EWTypes.TerrainKind.PIT and not st_owc.overwatch_traps.has(Vector2i(3, 2)),
		"v5(Overwatch Safety): Bridge collapse to PIT automatically cleared Overwatch trap (Inv13)!")

	# 9. Unified AI Agent Tooling (EWAgentTools): schema, inspect, replay, bench, smoke
	var schema := EWAgentTools.get_schema()
	_assert(bool(schema.get("ok", false)) and int(schema.get("schema_version", 0)) == 5,
		"v5(AgentTools): schema version 5")
	_assert((schema.get("heroes", {}) as Dictionary).size() == 3 and (schema.get("biomes", []) as Array).size() == 3,
		"v5(AgentTools): heroes & biomes present")
	var insp := EWAgentTools.inspect_level("aqueduct_trial", "{}", true)
	var insp_legal: Dictionary = insp.get("legal_actions", {}) as Dictionary
	_assert(bool(insp.get("ok", false)) and str(insp.get("ascii", "")).find("蓄水迴廊") >= 0 and bool(insp_legal.get("playable", false)),
		"v5(AgentTools): inspect_level ascii & legal_actions ok")
	var rep := EWAgentTools.replay_commands("aqueduct_trial", [{"type": "END_TURN"}], "{}")
	_assert(bool(rep.get("ok", false)) and str(rep.get("final_hash", "")).length() > 8,
		"v5(AgentTools): replay_commands ok")
	var all_bench := EWAgentTools.bench_level("all", "{}", 10)
	_assert(bool(all_bench.get("ok", false)) and bool(all_bench.get("all_pass", false)),
		"v5(AgentTools): bench_level('all') 6-axis pass")
	var smoke := EWAgentTools.run_smoke_check()
	_assert(bool(smoke.get("ok", false)) and int(smoke.get("checked", 0)) >= 11,
		"v5(AgentTools): run_smoke_check ok")


func _test_adversarial_exploit_regressions() -> void:
	# 1. WAX ROOT truly enforces 0 MP in next round Beat 1, then clears cleanly!
	var s1 := EWState.new(); s1.init_empty(7, 5)
	s1.add_body(EWScenarios._make_vela(Vector2i(1, 2)))
	var e1 := EWScenarios._make_arsonist("e_root", Vector2i(4, 2), 4)
	e1.coating = EWTypes.Coating.OILED; e1.coating_rounds = 2
	s1.add_body(e1)
	s1 = EWSim.simulate(s1, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(4, 2)})["state"]
	_assert(s1.bodies["e_root"].rooted, "Adv1(Wax Root): Rooted applied in Beat 2")
	s1 = EWSim.simulate(s1, {"type": "END_TURN"})["state"]
	_assert(s1.bodies["e_root"].pos == Vector2i(4, 2) and not s1.bodies["e_root"].rooted,
		"Adv1(Wax Root): Rooted enemy moved 0 tiles in next Beat 1 & un-rooted cleanly!")

	# 2A. OVERWATCH rejects direct-drop onto occupied enemy tile!
	var s2 := EWState.new(); s2.init_empty(7, 5); s2.sequence_rank = 7; s2.flux = 2
	s2.add_body(EWScenarios._make_vela(Vector2i(1, 2)))
	s2.add_body(EWScenarios._make_knight("e_ow", Vector2i(3, 2), 7))
	var r_ow_bad := EWSim.simulate(s2, {"type": "OVERWATCH", "body_id": "hero_vela", "target": Vector2i(3, 2)})
	_assert(not r_ow_bad["valid"], "Adv2A(Overwatch): Rejects dropping trap directly under occupied enemy!")

	# 2B. OVERWATCH intercepts Beat 1 enemy walk-through & preserves fresh Chill/Root!
	var s2b := EWState.new(); s2b.init_empty(7, 5); s2b.sequence_rank = 7; s2b.flux = 2
	s2b.add_body(EWScenarios._make_vela(Vector2i(1, 2)))
	var kw := EWScenarios._make_knight("e_walk", Vector2i(4, 2), 7)
	kw.coating = EWTypes.Coating.OILED; kw.coating_rounds = 2
	s2b.add_body(kw)
	for x in range(7):
		EWScenarios._set_wall(s2b, Vector2i(x, 1))
		EWScenarios._set_wall(s2b, Vector2i(x, 3))
	s2b = EWSim.simulate(s2b, {"type": "OVERWATCH", "body_id": "hero_vela", "target": Vector2i(3, 2)})["state"]
	s2b = EWSim.simulate(s2b, {"type": "END_TURN"})["state"]
	_assert(not s2b.overwatch_traps.has(Vector2i(3, 2)) and s2b.bodies["e_walk"].rooted and s2b.bodies["e_walk"].chilled_rounds == 1,
		"Adv2B(Overwatch Beat 1): Persistent Overwatch triggered on (3,2) & preserved fresh Root + Chill!")

	# 3. IRON_SPIKE spawn-block costs 1 Flux and prints 0 Flux (no free flux printer!)
	var s3 := EWState.new(); s3.init_empty(6, 5); s3.flux = 1
	s3.add_body(EWScenarios._make_kael(Vector2i(1, 2)))
	s3.add_body(EWScenarios._make_knight("e_keep", Vector2i(5, 4), 7))
	EWScenarios._add_spawn_portal(s3, Vector2i(3, 2), "ARSONIST", "sp_ch", 1, 4)
	s3 = EWSim.simulate(s3, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "IRON_SPIKE", "target": Vector2i(3, 2)})["state"]
	_assert(s3.flux == 0, "Adv3(Spike Block): IRON_SPIKE cost 1 Flux")
	s3 = EWSim.simulate(s3, {"type": "END_TURN"})["state"]
	_assert(s3.flux == 0 and s3.find_pending_spawn_at(Vector2i(3, 2)) != null,
		"Adv3(Spike Block): Prop block delayed spawn cleanly WITHOUT printing free Flux!")

	# 4. Zero-Enemy Friendly Flux Farming Blocked (Self-Overload, Friendly Drop Slam, Barrel Pit Kill)
	var s4 := EWState.new(); s4.init_empty(7, 5); s4.flux = 0
	s4.add_body(EWScenarios._make_kael(Vector2i(2, 2), true, 1))
	s4.add_body(EWScenarios._make_knight("e_far", Vector2i(6, 4), 7))
	var r4a := EWSim.simulate(s4, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(2, 2)})
	_assert(r4a["state"].flux == 0, "Adv4A(Anti-Cheese): Self-overload with 0 enemies grants 0 Flux!")

	var s4b := EWState.new(); s4b.init_empty(7, 5); s4b.flux = 0
	EWScenarios._set_high(s4b, Vector2i(2, 2))
	EWScenarios._put_oil(s4b, Vector2i(2, 2))
	s4b.add_body(EWScenarios._make_kael(Vector2i(2, 2), false))
	s4b.add_body(EWScenarios._make_sol(Vector2i(1, 2)))
	s4b.add_body(EWScenarios._make_knight("e_far", Vector2i(6, 4), 7))
	var r4b := EWSim.simulate(s4b, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(2, 2)})
	_assert(r4b["state"].flux == 0, "Adv4B(Anti-Cheese): Shoving ally off ledge grants 0 Flux!")

	var s4c := EWState.new(); s4c.init_empty(7, 5); s4c.flux = 0
	EWScenarios._set_pit(s4c, Vector2i(3, 2))
	s4c.add_body(EWScenarios._make_sol(Vector2i(1, 2)))
	s4c.add_body(EWScenarios.make_prop("OIL_BARREL", "b_pit", Vector2i(2, 2)))
	s4c.add_body(EWScenarios._make_knight("e_far", Vector2i(6, 4), 7))
	var r4c := EWSim.simulate(s4c, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(2, 2)})
	_assert(r4c["state"].flux == 0, "Adv4C(Anti-Cheese): Shoving prop barrel into pit grants 0 Flux!")

	# 5. Empowered GALE_SHIFT pushes 2 tiles!
	var s5 := _mk_st(7, 5); s5.sequence_rank = 8; s5.flux = 2
	s5.add_body(EWScenarios._make_sol(Vector2i(1, 2))); s5.add_body(EWScenarios._make_arsonist("e_gale", Vector2i(2, 2), 4))
	var c5 := {"type": "SKILL", "body_id": "hero_sol", "skill_id": "GALE_SHIFT", "target": Vector2i(2, 2), "dir": EWTypes.Dir.E, "empowered": true}
	var r5 := EWSim.simulate(s5, c5)
	_assert(r5["state"].bodies["e_gale"].pos == Vector2i(4, 2),
		"Adv5(Gale Empower): Empowered GALE_SHIFT pushed light enemy 2 tiles (2,2 -> 4,2)!")

	# 6. CHARGE respects height-2 cliffs & sticky wax!
	var s6 := _mk_st(6, 5); EWScenarios._set_high(s6, Vector2i(3, 2))
	s6.add_body(EWScenarios._make_kael(Vector2i(4, 2))); s6.add_body(EWScenarios._make_knight("k_cliff", Vector2i(2, 2), 7))
	_add_intent(s6, "k_cliff", EWTypes.IntentKind.CHARGE, EWTypes.Dir.E, 3, 2, 2)
	var r6 := EWSim.simulate(EWSim.simulate(s6, {"type": "WORLD_PULSE"})["state"], {"type": "ENEMY_EXEC"})
	_assert(r6["state"].bodies["k_cliff"].pos == Vector2i(2, 2) and r6["state"].bodies["hero_kael"].hp == 7,
		"Adv6(Charge Cliff): Charging Knight blocked by height-2 cliff, cannot teleport up!")

	# 7. Pure Blight 2-stack scaling (2 DoT in Beat 3 + -2 Weaken in Beat 4 + Overdose Flux!)
	var s7 := _mk_st(6, 5); s7.flux = 0
	s7.add_body(EWScenarios._make_vela(Vector2i(1, 2))); s7.add_body(EWScenarios._make_sol(Vector2i(3, 3)))
	var ar7 := EWScenarios._make_arsonist("a_bl2", Vector2i(3, 2), 4); ar7.blight = 1; s7.add_body(ar7)
	_add_intent(s7, "a_bl2", EWTypes.IntentKind.MELEE_LINE, EWTypes.Dir.S, 2, 0, 1)
	var r7a := EWSim.simulate(s7, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "VITRIOL_VIAL", "target": Vector2i(3, 2)})
	_assert(r7a["state"].bodies["a_bl2"].pos == Vector2i(3, 2) and r7a["state"].bodies["a_bl2"].blight == 2 and r7a["state"].flux == 1,
		"Adv7(Pure Blight): Stack-2 Blight stayed pure (no push), reached blight=2 & earned +1 Flux!")
	var r7b := EWSim.simulate(r7a["state"], {"type": "WORLD_PULSE"})
	_assert(r7b["state"].bodies["a_bl2"].hp == 2, "Adv7(Pure Blight): Stack-2 Blight dealt 2 pierce DoT in Beat 3 (4->2)!")
	var r7c := EWSim.simulate(r7b["state"], {"type": "ENEMY_EXEC"})
	_assert(r7c["state"].bodies["hero_sol"].hp == 6, "Adv7(Pure Blight): Stack-2 Blight weakened 2-dmg attack to 0 dmg!")

	# 8. Expedition Rest & Reforge Macro Loop Branch
	var camp_r := EWCampaign.new(); var cs1 := camp_r.start_new(0); cs1.bodies["hero_kael"].hp = 3
	var cs2 := camp_r.advance_after_victory(cs1, "", "")
	_assert(cs2.bodies["hero_kael"].hp == 6 and cs2.flux == 2 and cs2.bodies["hero_kael"].relic_ids.is_empty(),
		"Adv8(Expedition Rest): Skipping relic healed +3 HP (3->6) & granted +1 Starting Flux (1->2)!")

	# 9. Stage 2 Knight never charges backwards away from heroes on R1!
	for it_o2 in EWScenarios.build("oil_bridge_ambush").intents:
		if it_o2.enemy_id == "k_bridge":
			_assert(it_o2.dir != EWTypes.Dir.N, "Adv9(Smart AI): Stage 2 k_bridge does NOT charge backwards North!")

	# 10. HEAT on Rooted+Chilled enemy melts Rooted cleanly during Thermal Shock!
	var s10 := _mk_st(6, 5)
	s10.add_body(EWScenarios._make_vela(Vector2i(1, 2))); s10.add_body(EWScenarios._make_sol(Vector2i(1, 3)))
	var k10 := EWScenarios._make_knight("k10", Vector2i(3, 2), 7); k10.coating = EWTypes.Coating.OILED; k10.coating_rounds = 2; s10.add_body(k10)
	s10 = EWSim.simulate(s10, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 2)})["state"]
	s10 = EWSim.simulate(s10, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 2)})["state"]
	_assert(not s10.bodies["k10"].rooted and s10.bodies["k10"].brittle_rounds > 0,
		"Adv10(Heat Melts Root): HEAT during Thermal Shock cleared rooted=false while still applying Brittle!")

	# 11. preview_end_turn warns accurately about lethal Spawn-Block damage on 1-HP hero!
	var s11 := _mk_st(6, 5); var k11 := EWScenarios._make_kael(Vector2i(3, 2)); k11.hp = 1
	s11.add_body(k11); s11.add_body(EWScenarios._make_knight("e11", Vector2i(5, 4), 7))
	EWScenarios._add_spawn_portal(s11, Vector2i(3, 2), "ARSONIST", "sp11", 1, 4)
	var pv11 := EWSim.preview_end_turn(s11)
	_assert(not pv11["state"].bodies.has("hero_kael") and pv11["state"].game_status == "DEFEAT",
		"Adv11(Preview Parity): preview_end_turn accurately predicts lethal Spawn-Block death!")

	# 12. Anti-AFK-Kite Check: Survival stages (aqueduct_trial & gale_altar) CANNOT be won by AFK end-turn spam!
	for surv_id in ["aqueduct_trial", "gale_altar"]:
		var st_afk := EWScenarios.build(surv_id)
		for _r in range(6):
			if st_afk.game_status != "PLAYING":
				break
			st_afk = EWSim.simulate(st_afk, {"type": "END_TURN"})["state"]
		_assert(st_afk.game_status == "DEFEAT",
			"Adv12(Anti-AFK): Survival stage %s defeats passive AFK play (%s)!" % [surv_id, st_afk.status_reason])

	# Adv13 (Round 3): BUILD_WALL clears SMOKE air layer; indestructible WALL on SpawnTelegraph spills instead of infinite loop
	var st_wall := _mk_st(5, 5); st_wall.add_body(EWScenarios._make_kael(Vector2i(0, 0)))
	st_wall.add_body(EWMatter.create_enemy_from_def("TIMBER_WARDEN", "tw_adv13", Vector2i(2, 2)))
	EWScenarios._put_smoke(st_wall, Vector2i(1, 2), 3)
	var ibw := _add_intent(st_wall, "tw_adv13", EWTypes.IntentKind.BUILD_WALL, EWTypes.Dir.W)
	ibw.target_pos = Vector2i(1, 2); st_wall.beat = EWTypes.Beat.PULSE
	var rw_cell: EWState.Cell = EWSim.simulate(st_wall, {"type": "ENEMY_EXEC"})["state"].cell_at(Vector2i(1, 2))
	_assert(rw_cell.terrain.kind == EWTypes.TerrainKind.WALL and rw_cell.air == null,
		"Adv13(BUILD_WALL): Building wood wall clears existing SMOKE cleanly")

	var st_sp := _mk_st(6, 6); st_sp.add_body(EWScenarios._make_kael(Vector2i(0, 0)))
	EWScenarios._set_wall(st_sp, Vector2i(3, 3), EWTypes.TerrainMaterial.STONE, -1)
	EWScenarios._add_spawn_portal(st_sp, Vector2i(3, 3), "ARSONIST", "sp_adv13", 1, -1)
	var ctx_sp := EWSimCtx.new(); ctx_sp.state = st_sp; EWTurn.resolve_pending_spawns(ctx_sp)
	_assert(ctx_sp.state.bodies.has("sp_adv13") and ctx_sp.state.pending_spawns.is_empty(),
		"Adv13(SpawnSpill): Indestructible wall on spawn portal spills safely instead of infinite hold")

	# Adv14 (Round 3): All-PIT PIT_FALL rescue kills trapped hero cleanly rather than leaving body inside PIT
	var st_pit := _mk_st(4, 4)
	for py in range(4):
		for px in range(4):
			EWScenarios._set_pit(st_pit, Vector2i(px, py))
	var kh_pit := EWScenarios._make_kael(Vector2i(1, 1)); st_pit.add_body(kh_pit)
	var ctx_pit := EWSimCtx.new(); ctx_pit.state = st_pit; EWKinetics.resolve_pit_fall(ctx_pit, kh_pit, Vector2i(1, 1))
	_assert(not ctx_pit.state.bodies.has("hero_kael") and ctx_pit.state.cell_at(Vector2i(1, 1)).body_id == "",
		"Adv14(PitRescue): Hero dies when zero safe non-PIT tiles exist across the board")

	# Adv15 (Round 3): RAIL_IMPULSE melee aborts after mid-cast caster death; Law Rewrite blocks stunned & enforces range 4
	var st_rail := _mk_st(6, 6); var k_frag := EWScenarios._make_kael(Vector2i(2, 2), false, 1); k_frag.hp = 1
	st_rail.add_body(k_frag); st_rail.add_body(EWScenarios._make_arsonist("e_rail", Vector2i(3, 2), 4))
	EWScenarios._put_water(st_rail, Vector2i(2, 2), 1); EWScenarios._put_water(st_rail, Vector2i(3, 2), 1)
	var rr_after: EWState = EWSim.simulate(st_rail, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "RAIL_IMPULSE", "target": Vector2i(3, 2)})["state"]
	_assert(not rr_after.bodies.has("hero_kael") and rr_after.bodies["e_rail"].pos == Vector2i(3, 2),
		"Adv15(MidCastDeath): Dead Kael does not perform follow-up melee knockback")

	var st_lw := _mk_st(7, 7); st_lw.sequence_rank = 6; st_lw.flux = 3
	var k_stun := EWScenarios._make_kael(Vector2i(0, 0)); k_stun.stunned = true; st_lw.add_body(k_stun)
	_assert(not EWSim.simulate(st_lw, {"type": "REWRITE_LAW", "body_id": "hero_kael", "law_kind": EWTypes.LawKind.CONDUCTIVE, "target": Vector2i(1, 0)})["valid"],
		"Adv15(LawStun): Stunned hero cannot cast REWRITE_LAW")
	k_stun.stunned = false
	var lw_unbounded := EWQueries.get_law_rewrite_valid_targets(st_lw, EWTypes.LawKind.CONDUCTIVE, "")
	_assert(lw_unbounded.size() == 15 and not lw_unbounded.has(Vector2i(6, 6)),
		"Adv15(LawRange): Empty caster_id still clamps REWRITE_LAW to living hero range 4")

	# Adv16 (Round 3): Catalysts disallow PIT; RESIN+WICK heated immunity drops; Serializer & Tutorial 0-Flux checks
	var st_cat := _mk_st(5, 5); st_cat.add_body(EWScenarios._make_vela(Vector2i(1, 1))); EWScenarios._set_pit(st_cat, Vector2i(2, 1))
	_assert(not EWQueries.get_skill_valid_targets(st_cat, "hero_vela", "WATER_FLASK").has(Vector2i(2, 1)),
		"Adv16(PitFlask): WATER_FLASK/OIL_CASK exclude PIT tiles")

	var st_rw := _mk_st(5, 5)
	var b_rw := EWMatter.create_hero_from_def("STORM_FORGER", Vector2i(2, 2), ["RESIN_MANTLE", "CINDER_WICK"])
	st_rw.add_body(b_rw)
	_assert(EWState.has_relic_immunity(b_rw, "SPARK"), "Adv16(RelicCombo): SPARK immune when cool")
	var ctx_rw := EWSimCtx.new(); ctx_rw.state = st_rw; EWMatter.apply_thermal(ctx_rw, Vector2i(2, 2), +1)
	_assert(b_rw.burning_rounds == 0 and b_rw.temp == 1 and not EWState.has_relic_immunity(b_rw, "SPARK"),
		"Adv16(RelicCombo): Taking heat disables RESIN_MANTLE protection even with CINDER_WICK")

	var val_bad := EWSerializer.validate_dict({
		"version": 5, "board": {"width": 5, "height": 5},
		"terrain": [
			{"pos": [1, 1], "kind": "WALL", "elevation": 2, "material": "STONE", "durability": -1},
			{"pos": [2, 2], "kind": "PIT", "elevation": 0, "material": "STONE", "durability": -1},
		],
		"surfaces": [{"pos": [2, 2], "substance": "WATER"}],
		"air": [{"pos": [1, 1], "kind": "SMOKE", "lifespan": 3}],
		"bodies": [{"pos": [2, 2], "id": "b1"}],
	})
	_assert(not bool(val_bad["valid"]) and (val_bad["errors"] as Array).size() == 3,
		"Adv16(Serializer): Rejects air in WALL and surface/body in PIT")

	var st_tut4 := EWTutorial.build_lesson_state("tut_04_oil_wind")
	st_tut4 = EWSim.simulate(st_tut4, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 2)})["state"]
	st_tut4 = EWSim.simulate(st_tut4, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "GALE_SHIFT", "target": Vector2i(3, 2), "dir": EWTypes.Dir.E})["state"]
	st_tut4.flux = 0
	var p_tut4 := EWTutorial.evaluate_progress("tut_04_oil_wind", st_tut4, {}, 2)
	_assert(bool(p_tut4["stuck"]), "Adv16(TutFlux): Zero Flux on OIL_CASK step triggers stuck recovery hint")

	var camp_prev := EWCampaign.new()
	camp_prev.start_new(0)
	var nxt_p := camp_prev.get_next_stage_preview()
	_assert(String(nxt_p.get("stage_id", "")) == "oil_bridge_ambush" and int(nxt_p.get("next_rank", 0)) == 8,
		"Adv17(CampaignPreview): Exposes upcoming stage biome & objective before Relic draft")


func _test_v5_1_deep_mechanics_and_loop_fixes() -> void:
	# 1. CHANNEL_ARC discharges cleanly WITHOUT self-overload, double damage, or free AFK Flux; respects RESIN & LIGHTNING_PLATE!
	var st_ch := _mk_st(6, 5); st_ch.flux = 0
	for x in [2, 3, 4]:
		EWScenarios._put_water(st_ch, Vector2i(x, 2))
	var hd := EWScenarios._make_hound("hd_arc", Vector2i(2, 2), 5); hd.spark = 1
	var kael_pl := EWScenarios._make_kael(Vector2i(3, 2), true)
	var vela_rs := EWScenarios._make_vela(Vector2i(4, 2)); vela_rs.relic_ids = ["RESIN_MANTLE"]
	var kn_ally := EWScenarios._make_knight("kn_arc", Vector2i(2, 3), 7); EWScenarios._put_water(st_ch, Vector2i(2, 3))
	st_ch.add_body(hd); st_ch.add_body(kael_pl); st_ch.add_body(vela_rs); st_ch.add_body(kn_ally)
	_add_intent(st_ch, "hd_arc", EWTypes.IntentKind.CHANNEL_ARC, EWTypes.Dir.NONE, 2)
	st_ch.beat = EWTypes.Beat.PULSE
	var st_ch2: EWState = EWSim.simulate(st_ch, {"type": "ENEMY_EXEC"})["state"]
	_assert(st_ch2.bodies["hd_arc"].hp == 5 and st_ch2.bodies["hd_arc"].spark == 0,
		"Fix1(CHANNEL_ARC): Storm Hound did NOT self-overload or self-damage (hp=%d)" % st_ch2.bodies["hd_arc"].hp)
	_assert(st_ch2.bodies["hero_kael"].hp == 7 and st_ch2.flux == 1,
		"Fix1(CHANNEL_ARC): LIGHTNING_PLATE absorbed discharge unharmed & gained +1 Flux")
	_assert(st_ch2.bodies["hero_vela"].hp == 5 and st_ch2.bodies["hero_vela"].spark == 0,
		"Fix1(CHANNEL_ARC): RESIN_MANTLE fully blocked CHANNEL_ARC damage")
	_assert(st_ch2.bodies["kn_arc"].hp == 5,
		"Fix1(CHANNEL_ARC): Enemy ally took exact 2 pierce (not double 4!) (hp=%d)" % st_ch2.bodies["kn_arc"].hp)

	# 2. Atomic END_TURN == Stepped WORLD_PULSE -> ENEMY_EXEC -> ADVANCE_ROUND even with multi-beat Flux!
	var st_eq := _mk_st(7, 5); st_eq.flux = 0
	EWScenarios._set_wood_bridge(st_eq, Vector2i(4, 2))
	st_eq.cell_at(Vector2i(4, 2)).terrain.durability = 1; st_eq.cell_at(Vector2i(4, 2)).terrain.burning_fuel = 1
	st_eq.add_body(EWScenarios._make_arsonist("e_br", Vector2i(4, 2), 4))
	st_eq.add_body(EWScenarios._make_kael(Vector2i(2, 2))); st_eq.add_body(EWScenarios._make_knight("e_keep", Vector2i(6, 4), 7))
	EWScenarios._add_spawn_portal(st_eq, Vector2i(2, 2), "ARSONIST", "sp_eq", 1, 4)
	var r_end := EWSim.simulate(st_eq, {"type": "END_TURN"})
	var s_step: EWState = EWSim.simulate(st_eq, {"type": "WORLD_PULSE"})["state"]
	s_step = EWSim.simulate(s_step, {"type": "ENEMY_EXEC"})["state"]
	s_step = EWSim.simulate(s_step, {"type": "ADVANCE_ROUND"})["state"]
	_assert(r_end["state"].flux == 2 and s_step.flux == 2 and r_end["state"].compute_hash() == s_step.compute_hash(),
		"Fix2(FSM Equivalence): Multi-beat Flux END_TURN matches stepped hash & flux=2 bit-exact!")

	# 3. Prop Death Payloads: HEAT directly detonates OIL_BARREL into oil+blaze+smoke; OVERLOAD shatters WATER_TANK!
	var st_ob := _mk_st(6, 5)
	st_ob.add_body(EWScenarios._make_sol(Vector2i(1, 2))); st_ob.add_body(EWScenarios.make_prop("OIL_BARREL", "ob1", Vector2i(3, 2)))
	st_ob.add_body(EWScenarios._make_knight("e_ob", Vector2i(5, 4), 7))
	var st_ob2: EWState = EWSim.simulate(st_ob, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 2)})["state"]
	var ob_c := st_ob2.cell_at(Vector2i(3, 2))
	var ob_blazing := ob_c.surface != null and ob_c.surface.substance == EWTypes.Substance.OIL and ob_c.surface.phase == 1 and ob_c.air != null
	_assert(not st_ob2.bodies.has("ob1") and ob_blazing,
		"Fix3(Oil Barrel): HEAT immediately detonated OIL_BARREL into Blaze + cross Oil + Smoke!")
	_assert(st_ob2.cell_at(Vector2i(4, 2)).surface != null and st_ob2.cell_at(Vector2i(4, 2)).surface.substance == EWTypes.Substance.OIL,
		"Fix3(Oil Barrel): Adjacent tile splashed with Oil on fiery detonation!")

	var st_wt := _mk_st(6, 5); st_wt.add_body(EWScenarios._make_kael(Vector2i(1, 2)))
	var wt := EWScenarios.make_prop("WATER_TANK", "wt1", Vector2i(3, 2)); wt.spark = 1
	st_wt.add_body(wt); st_wt.add_body(EWScenarios._make_knight("e_wt", Vector2i(5, 4), 7))
	var st_wt2: EWState = EWSim.simulate(st_wt, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 2)})["state"]
	var wt_surf := st_wt2.cell_at(Vector2i(3, 2)).surface
	_assert(not st_wt2.bodies.has("wt1") and wt_surf != null and wt_surf.substance == EWTypes.Substance.WATER,
		"Fix3(Water Tank): OVERLOAD destruction released WATER_TANK water cross!")

	# 4. Hero chilled_rounds clears after round cleanup (no permanent -2 MP lock!)
	var st_hc := _mk_st(6, 5)
	st_hc.add_body(EWScenarios._make_vela(Vector2i(1, 2))); st_hc.add_body(EWScenarios._make_sol(Vector2i(2, 2)))
	st_hc.add_body(EWScenarios._make_knight("e_hc", Vector2i(5, 4), 7))
	st_hc = EWSim.simulate(st_hc, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(2, 2)})["state"]
	_assert(st_hc.bodies["hero_sol"].chilled_rounds == 1, "Fix4(Hero Chill): Sol chilled during Beat 2")
	st_hc = EWSim.simulate(st_hc, {"type": "END_TURN"})["state"]
	_assert(st_hc.bodies["hero_sol"].chilled_rounds == 0 and EWQueries.get_body_move_budget(st_hc.bodies["hero_sol"]) == 4,
		"Fix4(Hero Chill): Sol chilled_rounds cleared after round cleanup (no permanent -2 MP)!")

	# 5. Composable Thermal Shock on WET (Heated + WET + FROST -> BOTH Brittle AND Frozen!) + Frost through SMOKE + Frost on ICE!
	var st_tw := _mk_st(6, 5); st_tw.add_body(EWScenarios._make_vela(Vector2i(1, 2)))
	var kt := EWScenarios._make_knight("k_tw", Vector2i(3, 2), 7); kt.temp = 1; kt.coating = EWTypes.Coating.WET; kt.coating_rounds = 2
	st_tw.add_body(kt); EWScenarios._put_smoke(st_tw, Vector2i(3, 2), 3)
	var st_tw2: EWState = EWSim.simulate(st_tw, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 2)})["state"]
	_assert(st_tw2.bodies["k_tw"].brittle_rounds > 0 and st_tw2.bodies["k_tw"].frozen and st_tw2.cell_at(Vector2i(3, 2)).air == null,
		"Fix5(Thermal Shock WET & Smoke): Frost through Smoke condensed Wax AND triggered Thermal Shock + Living Ice Sculpture!")

	var st_fi := _mk_st(6, 5); st_fi.add_body(EWScenarios._make_vela(Vector2i(1, 2))); EWScenarios._put_ice(st_fi, Vector2i(3, 2))
	st_fi.add_body(EWScenarios._make_knight("k_fi", Vector2i(3, 2), 7))
	var st_fi2: EWState = EWSim.simulate(st_fi, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 2)})["state"]
	_assert(st_fi2.bodies["k_fi"].frozen, "Fix5(Frost-on-Ice): Casting Frost on enemy standing on ICE freezes them directly!")

	# 6. Dual-ANCHORED metallic props don't swallow ARC_LANCE conductive network
	var st_an := _mk_st(6, 5); st_an.add_body(EWScenarios._make_kael(Vector2i(1, 2)))
	var p1 := EWScenarios.make_prop("IRON_PILLAR", "p_an1", Vector2i(2, 2)); p1.spark = 1
	var p2 := EWScenarios.make_prop("IRON_PILLAR", "p_an2", Vector2i(4, 2))
	EWScenarios._put_water(st_an, Vector2i(3, 2)); st_an.add_body(p1); st_an.add_body(p2)
	st_an.add_body(EWScenarios._make_knight("e_an", Vector2i(5, 4), 7))
	var st_an2: EWState = EWSim.simulate(st_an, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(4, 2)})["state"]
	_assert(st_an2.bodies["p_an1"].hp == 1 and st_an2.bodies["p_an2"].hp == 1,
		"Fix6(Dual Anchored): ARC_LANCE on anchored metal pillar triggered Overload instead of fizzling Magnet Snap!")

	# 7. Downhill water extinguishes burning & Wooden High Ground collapses with piercing Drop Slam + Barrel collision leaves zero orphan body_id!
	var st_dw := _mk_st(6, 5); EWScenarios._set_high(st_dw, Vector2i(2, 2)); EWScenarios._put_water(st_dw, Vector2i(2, 2))
	EWScenarios._set_wall(st_dw, Vector2i(2, 1))
	var kb_dw := EWScenarios._make_knight("k_dw", Vector2i(3, 2), 7); kb_dw.burning_rounds = 2; st_dw.add_body(kb_dw)
	EWScenarios._set_high(st_dw, Vector2i(1, 3), EWTypes.TerrainMaterial.WOOD)
	st_dw.add_body(EWScenarios._make_knight("k_wh", Vector2i(1, 3), 7))
	st_dw.cell_at(Vector2i(1, 3)).terrain.durability = 1; st_dw.cell_at(Vector2i(1, 3)).terrain.burning_fuel = 1
	st_dw.add_body(EWScenarios._make_kael(Vector2i(0, 0)))
	var st_dw2: EWState = EWSim.simulate(st_dw, {"type": "WORLD_PULSE"})["state"]
	_assert(st_dw2.bodies["k_dw"].burning_rounds == 0 and EWState.get_effective_coating(st_dw2.bodies["k_dw"]) == EWTypes.Coating.WET,
		"Fix7(Downhill Water): Flowing water extinguished burning unit cleanly!")
	_assert(st_dw2.cell_at(Vector2i(1, 3)).terrain.elevation == 1 and st_dw2.bodies["k_wh"].hp == 5,
		"Fix7(Wood High Ground): Burning wooden high ground collapsed & dealt 1 burn + 1 piercing Drop Slam to 2-Armor Knight (7->5)!")
	var st_bc := _mk_st(6, 5); st_bc.add_body(EWScenarios._make_sol(Vector2i(1, 2)))
	st_bc.add_body(EWScenarios._make_arsonist("a_bc", Vector2i(2, 2), 4)); st_bc.add_body(EWScenarios.make_prop("OIL_BARREL", "ob_bc", Vector2i(3, 2)))
	var st_bc2: EWState = EWSim.simulate(st_bc, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(2, 2)})["state"]
	_check_invariants(st_bc2, "Fix7(BarrelCollision)")
	_assert(not st_bc2.bodies.has("ob_bc") and st_bc2.cell_at(Vector2i(4, 2)).body_id == "",
		"Fix7(BarrelCollision): Shattered blocker Oil Barrel leaves zero ghost body_id on grid!")

	# 8. Tutorial Firebomb rel_offset targets promised tile, NOT Arsonist's own tile!
	var tut2 := EWTutorial.build_lesson_state("tut_02_beats")
	var arson_prev := {}
	for it_t2 in tut2.intents:
		if it_t2.enemy_id == "e_arson":
			arson_prev = EWQueries.compute_intent_preview(tut2, it_t2)
	_assert(not arson_prev.is_empty() and arson_prev["tiles"].has(Vector2i(2, 2)),
		"Fix8(Tutorial Firebomb): Tutorial 2 e_arson targets (2,2) as described, not itself!")

	# 9. Campaign Relic Claim now heals +2 HP (revive 3) & Boss Magnet Pull preview is exposed honestly!
	var c_rel := EWCampaign.new(); var cs_a := c_rel.start_new(0); cs_a.bodies["hero_vela"].hp = 2
	var cs_b := c_rel.advance_after_victory(cs_a, "GLACIER_GREAVES", "hero_vela")
	_assert(cs_b.bodies["hero_vela"].hp == 4 and cs_b.bodies["hero_vela"].relic_ids.has("GLACIER_GREAVES"),
		"Fix9(Campaign Relic): Claiming Relic healed Vela +2 HP (2->4) & equipped Relic!")
	var st_boss := EWScenarios.build("boss_furnace"); st_boss.move_body_coord(st_boss.bodies["hero_kael"], Vector2i(1, 5))
	var boss_prev := {}
	for it_b in st_boss.intents:
		if it_b.kind == EWTypes.IntentKind.BOSS_MAGNET_SLAM:
			boss_prev = EWQueries.compute_intent_preview(st_boss, it_b)
	_assert((boss_prev.get("pull_targets", []) as Array).size() >= 1,
		"Fix9(Boss Preview): BOSS_MAGNET_SLAM exposes axial metallic pull_targets honestly!")


# ==============================================================================
# TIER 3: 6 SIGNATURE EMERGENT SCENARIOS
# ==============================================================================

func _test_scenario_1_thunder_ice() -> void:
	var st := EWScenarios.build("puzzle_thunder_ice")
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 3)})["state"]
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 3)})["state"]
	st = EWSim.simulate(st, {"type": "MOVE", "body_id": "hero_sol", "target": Vector2i(3, 2)})["state"]
	var r4 := EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 3)})
	st = r4["state"]
	_assert(st.bodies["k1"].hp == 5 and st.bodies["k1"].stunned, "S1: Epicenter k1 stunned & took 2 piercing")
	_assert(not st.bodies.has("k2"), "S1: Non-epicenter k2 blasted East into (5,5) Pit Kill!")
	_assert(r4["chain_name"] == "封雷碎晶！", "S1: Chain callout = " + r4["chain_name"])


func _test_scenario_2_human_railgun() -> void:
	var st := EWScenarios.build("puzzle_railgun")
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "VITRIOL_VIAL", "target": Vector2i(6, 4)})["state"]
	var r2 := EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(2, 4)})
	st = r2["state"]
	_assert(st.bodies["boss_furnace"].hp == 12 and st.bodies["boss_furnace"].staggered, "S2: 人形磁軌砲 4 piercing (16->12: 2 Brittle + 2 Overload) + stagger")
	_assert(st.bodies["hero_kael"].pos == Vector2i(5, 4) and st.bodies["hero_kael"].hp == 7, "S2: Kael snapped safely")
	_assert(r2["chain_name"] == "磁軌轟鳴！", "S2: Chain callout = " + r2["chain_name"])


func _test_scenario_3_east_wind_sniper() -> void:
	var st := EWScenarios.build("puzzle_east_wind")
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(5, 2)})["state"]
	st = EWSim.simulate(st, {"type": "END_TURN"})["state"]
	_assert(st.game_status == "VICTORY" and st.bodies["hero_vela"].hp == 2, "S3: 借東風燒狙擊手 1-action Victory")


func _test_scenario_4_miasma_rain() -> void:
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
	_assert(r6["valid"] and r6["state"].cell_at(cloud_pos).surface.blight == 1, "S4: 天降瘴雨 behind moat wall")


func _test_scenario_5_ice_domino() -> void:
	var st := EWScenarios.build("puzzle_ice_domino")
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 3)})["state"]
	st = EWSim.simulate(st, {"type": "MOVE", "body_id": "hero_sol", "target": Vector2i(5, 5)})["state"]
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(4, 5), "empowered": true})["state"]
	var r4 := EWSim.simulate(st, {"type": "END_TURN"})
	_assert(not r4["state"].bodies.has("a_victim") and r4["chain_name"] == "冰滑借刀斬！", "S5: 滑冰骨牌借刀殺")


func _test_scenario_6_flashover() -> void:
	var st := EWScenarios.build("puzzle_flashover")
	var r := EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(5, 3)})
	_assert(r["valid"] and r["state"].game_status == "VICTORY", "S6: 炭煙閃爆墜淵 1-action Victory")
	_assert(r["chain_name"] == "閃爆墜淵！", "S6: Chain callout = " + r["chain_name"])


# ==============================================================================
# TIER 3.5: TUTORIAL ACADEMY 6-LESSON DETERMINISTIC REPLAY & STUCK DETECTION
# ==============================================================================

func _replay_tutorial(lesson_id: String, actions: Array, ui_flags: Dictionary = {}) -> EWState:
	var st := EWTutorial.build_lesson_state(lesson_id)
	_check_invariants(st, lesson_id + ":init")
	var step_idx := 0
	var prog := EWTutorial.evaluate_progress(lesson_id, st, ui_flags, step_idx)
	_assert(not bool(prog["completed"]), "%s: starts incomplete" % lesson_id)
	step_idx = int(prog["step_idx"])

	for i in range(actions.size()):
		var act: Dictionary = actions[i]
		if act.has("_flag"):
			ui_flags[String(act["_flag"])] = true
		else:
			var res := EWSim.simulate(st, act)
			_assert(bool(res["valid"]), "%s step#%d command valid (%s)" % [lesson_id, i, String(res.get("error", ""))])
			st = res["state"]
			_check_invariants(st, "%s:step%d" % [lesson_id, i])
		prog = EWTutorial.evaluate_progress(lesson_id, st, ui_flags, step_idx)
		var nxt := int(prog["step_idx"])
		_assert(nxt > step_idx or bool(prog["completed"]), "%s step#%d advanced (%d -> %d)" % [lesson_id, i, step_idx, nxt])
		step_idx = nxt

	_assert(bool(prog["completed"]), "%s: completed cleanly!" % lesson_id)
	for h in st.get_heroes():
		_assert(h.hp > 0, "%s: hero %s survived" % [lesson_id, h.id])
	return st


func _test_tutorial_all_6_lessons_and_recovery() -> void:
	_assert(EWTutorial.get_lesson_list().size() == 6, "Tutorial: 6 progressive lessons registered")

	# Lesson 1: Basics (Move, Pit Shove, Hero Switch, Uphill Climb, Drop Slam)
	var s1 := _replay_tutorial("tut_01_basics", [
		{"type": "MOVE", "body_id": "hero_kael", "target": Vector2i(2, 2)},
		{"type": "SKILL", "body_id": "hero_kael", "skill_id": "SHOVE", "target": Vector2i(3, 2)},
		{"type": "MOVE", "body_id": "hero_sol", "target": Vector2i(1, 1)},
		{"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(2, 1)},
	])
	_assert(s1.game_status == "VICTORY", "Tutorial 1: Full victory achieved")

	# Stuck recovery check on Lesson 1: moving Kael to wrong tile triggers stuck hint!
	var s1_bad := EWTutorial.build_lesson_state("tut_01_basics")
	s1_bad = EWSim.simulate(s1_bad, {"type": "MOVE", "body_id": "hero_kael", "target": Vector2i(0, 4)})["state"]
	var p_bad := EWTutorial.evaluate_progress("tut_01_basics", s1_bad, {}, 0)
	_assert(bool(p_bad["stuck"]) and String(p_bad["stuck_hint"]).contains("[Z]"),
		"Tutorial Recovery: Off-script exhausted move triggers friendly [Z] undo hint")

	# Lesson 2: 4-Beat Rhythm, Pulse Preview, Vapor LOS Block, Friendly Fire & Beat 3 Bridge Collapse
	var s2 := _replay_tutorial("tut_02_beats", [
		{"_flag": "pulse_previewed"},
		{"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(2, 1)},
		{"type": "MOVE", "body_id": "hero_vela", "target": Vector2i(3, 1)},
		{"type": "SKILL", "body_id": "hero_vela", "skill_id": "SHOVE", "target": Vector2i(3, 2)},
		{"type": "END_TURN"},
	])
	_assert(s2.bodies["hero_sol"].hp == s2.bodies["hero_sol"].max_hp and s2.bodies["hero_vela"].hp == s2.bodies["hero_vela"].max_hp,
		"Tutorial 2: Both heroes took 0 damage across Beat 3 + Beat 4!")

	# Lesson 3: Living Ice Sculpture Shatter + 0-dmg Spark Priming + Directional Overload Pit Blast
	var s3 := _replay_tutorial("tut_03_water_spark", [
		{"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(2, 4)},
		{"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(2, 4)},
		{"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(2, 1)},
		{"type": "END_TURN"},
		{"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 1)},
	])
	_assert(s3.game_status == "VICTORY", "Tutorial 3: Directional Overload blasted outer enemy into pit for full victory!")

	# Lesson 4: Oil Wax Root, Drag-to-Aim Gale Shift, Free Catalyst [C] Oil Cask & Smoke Flashover
	var s4 := _replay_tutorial("tut_04_oil_wind", [
		{"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 1)},
		{"type": "SKILL", "body_id": "hero_sol", "skill_id": "GALE_SHIFT", "target": Vector2i(1, 3), "dir": EWTypes.Dir.E},
		{"type": "SKILL", "body_id": "hero_sol", "skill_id": "OIL_CASK", "target": Vector2i(3, 3), "dir": EWTypes.Dir.E},
		{"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 3)},
	])
	_assert(not s4.bodies.has("e_arson") and not s4.bodies.has("e_sniper"),
		"Tutorial 4: Smoke Flashover killed arsonist and blasted oiled sniper into pit!")

	# Lesson 5: Blight Armor Strip + Galvanic Chalice + Lightning Plate Rail Impulse Dual-Mag Kill
	var s5 := _replay_tutorial("tut_05_blight_magnet", [
		{"type": "SKILL", "body_id": "hero_vela", "skill_id": "VITRIOL_VIAL", "target": Vector2i(4, 2)},
		{"type": "MOVE", "body_id": "hero_kael", "target": Vector2i(1, 2)},
		{"type": "SKILL", "body_id": "hero_kael", "skill_id": "RAIL_IMPULSE", "target": Vector2i(4, 2), "dir": EWTypes.Dir.W},
	])
	_assert(s5.game_status == "VICTORY" and s5.bodies["hero_kael"].hp == s5.bodies["hero_kael"].max_hp and s5.flux >= 1,
		"Tutorial 5: Kael absorbed dual-mag Overload unharmed & gained +1 Flux!")

	# Lesson 6: Sequence 6 Law Rewrite [L] + Sequence 8 Empower [Shift] + Sequence 7 Overwatch [T] + Flux Shift [F]
	var s6 := _replay_tutorial("tut_06_sequences", [
		{"type": "REWRITE_LAW", "law_kind": EWTypes.LawKind.CONDUCTIVE, "target": Vector2i(2, 1)},
		{"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(2, 1), "empowered": true},
		{"type": "OVERWATCH", "body_id": "hero_vela", "target": Vector2i(2, 3)},
		{"type": "FLUX_SHIFT", "body_id": "hero_vela", "target": Vector2i(1, 4)},
		{"type": "END_TURN"},
	])
	_assert(not s6.bodies.has("e_hound") and s6.bodies["hero_vela"].hp == s6.bodies["hero_vela"].max_hp,
		"Tutorial 6: Empowered Arc pierced conductive wall & Overwatch Frost halted charging knight!")


# ==============================================================================
# TIER 3.6: AI TOOLCHAIN & PURE UI FORMATTER VERIFICATION
# ==============================================================================

func _test_ai_toolchain_and_formatters() -> void:
	var sch := EWAgentTools.get_schema()
	_assert(bool(sch.get("ok", false)) and int(sch.get("schema_version", 0)) == 5,
		"Toolchain: EWAgentTools.get_schema() returns v5 schema")
	var lst := EWAgentTools.list_levels()
	_assert(bool(lst.get("ok", false)) and (lst["tutorials"] as Array).size() == 6,
		"Toolchain: list_levels() exposes builtin scenarios, custom levels & 6 tutorials")
	var bad_load := EWAgentTools.load_level("nonexistent_scenario_xyz")
	_assert(not bool(bad_load.get("ok", true)),
		"Toolchain: load_level() rejects unknown scenario ID instead of silent fallback")
	var insp := EWAgentTools.inspect_level("boss_furnace")
	_assert(bool(insp.get("ok", false)), "Toolchain: inspect_level(boss_furnace) succeeds")
	var legal: Dictionary = insp["legal_actions"]
	_assert(legal.has("law_rewrite_targets") and not (legal["law_rewrite_targets"] as Dictionary).is_empty(),
		"Toolchain: list_legal_actions exposes Seq 6 law_rewrite_targets")
	var kael_act: Dictionary = legal["heroes"]["hero_kael"]
	_assert(kael_act.has("flux_shift_targets") and kael_act.has("empowerable_skills"),
		"Toolchain: list_legal_actions exposes flux_shift_targets and empowerable_skills")
	var insp_tut := EWAgentTools.inspect_level("tut_02_beats")
	_assert(bool(insp_tut.get("ok", false)) and str(insp_tut.get("ascii", "")).find("第 2 課") >= 0,
		"Toolchain: inspect_level() supports tutorial lesson IDs directly")
	var st_stun_chk := EWScenarios.build("aqueduct_trial")
	st_stun_chk.bodies["hero_kael"].stunned = true
	var leg_stun := EWAgentTools.list_legal_actions(st_stun_chk)
	_assert((leg_stun["heroes"]["hero_kael"]["skills"] as Dictionary).is_empty(),
		"Toolchain: list_legal_actions() omits skills for stunned hero")
	var smk := EWAgentTools.run_smoke_check()
	_assert(bool(smk.get("ok", false)) and int(smk.get("checked", 0)) >= 16,
		"Toolchain: run_smoke_check() verifies scenarios + tutorials + custom JSONs")

	var st_fmt := EWScenarios.build("boss_furnace")
	var tile_bb: String = EWInspectorFormatter.format_tile_inspector(st_fmt, Vector2i(3, 3))
	_assert(tile_bb.contains("地形") and tile_bb.contains("表面"),
		"UI Formatter: format_tile_inspector emits structured 4-layer BBCode")
	var sp_bb: String = EWInspectorFormatter.format_tile_inspector(st_fmt, Vector2i(6, 2))
	_assert(sp_bb.contains("無靈能"),
		"UI Formatter: Spawn Portal tooltip accurately states Iron Spike grants 0 Flux")
	var et_prev := EWSim.preview_end_turn(st_fmt)
	var et_bb: String = EWInspectorFormatter.format_end_turn_preview(et_prev)
	_assert(et_bb.contains("結束回合預演"),
		"UI Formatter: format_end_turn_preview emits end-turn BBCode summary")


# ==============================================================================
# TIER 4: 2,000-STEP MULTI-SCENARIO FUZZ + 18 INVARIANTS
# ==============================================================================

func _test_fuzz_18_invariants(steps: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261204
	var scenarios: Array[String] = []
	for sc in EWScenarios.get_scenario_list():
		scenarios.append(sc["id"])
	var st := EWScenarios.build(scenarios[0])

	for i in range(steps):
		if st.game_status != "PLAYING" or i % 70 == 0:
			st = EWScenarios.build(scenarios[(i / 70) % scenarios.size()])

		var heroes := st.get_heroes()
		if heroes.is_empty():
			st = EWScenarios.build(scenarios[0])
			continue

		var cmd: Dictionary
		var roll := rng.randf()
		var h: EWState.BodyEntity = heroes[rng.randi() % heroes.size()]
		if roll < 0.20 and not h.moved_this_turn:
			var reach := EWQueries.get_reachable_tiles(st, h.id)
			var keys := reach.keys()
			cmd = {"type": "MOVE", "body_id": h.id, "target": keys[rng.randi() % keys.size()]} if not keys.is_empty() else {"type": "END_TURN"}
		elif roll < 0.28 and st.flux >= 1:
			var d := rng.randi() % 4
			cmd = {"type": "FLUX_SHIFT", "body_id": h.id, "target": h.pos + EWTypes.dir_vec(d)}
		elif roll < 0.34 and st.sequence_rank <= 7 and st.flux >= 1 and not h.acted_this_turn:
			var ows := EWQueries.get_overwatch_valid_targets(st, h.id)
			cmd = {"type": "OVERWATCH", "body_id": h.id, "target": ows[rng.randi() % ows.size()]} if not ows.is_empty() else {"type": "END_TURN"}
		elif roll < 0.39 and st.sequence_rank <= 6 and st.flux >= 1 and not st.law_rewrite_used:
			var lk := rng.randi() % 3
			var lws := EWQueries.get_law_rewrite_valid_targets(st, lk)
			cmd = {"type": "REWRITE_LAW", "law_kind": lk, "target": lws[rng.randi() % lws.size()]} if not lws.is_empty() else {"type": "END_TURN"}
		elif roll < 0.82 and not h.acted_this_turn:
			var sk_pool: Array[String] = h.skills.duplicate()
			sk_pool.append("SHOVE")
			var sk_id: String = sk_pool[rng.randi() % sk_pool.size()]
			var tgts := EWQueries.get_skill_valid_targets(st, h.id, sk_id)
			if not tgts.is_empty():
				cmd = {
					"type": "SKILL",
					"body_id": h.id,
					"skill_id": sk_id,
					"target": tgts[rng.randi() % tgts.size()],
					"dir": rng.randi() % 4,
					"empowered": (st.sequence_rank <= 8 and st.flux >= 1 and rng.randf() < 0.35),
				}
			else:
				cmd = {"type": "END_TURN"}
		else:
			cmd = {"type": "END_TURN"}

		var pre_hash := st.compute_hash()
		var res1 := EWSim.simulate(st, cmd)
		if i % 30 == 0:
			_assert(st.compute_hash() == pre_hash, "Fuzz#%d: Inv8 input state mutated!" % i)
			var res2 := EWSim.simulate(st, cmd)
			_assert(res1["state"].compute_hash() == res2["state"].compute_hash(), "Fuzz#%d: Inv8 Determinism mismatch!" % i)

		if res1["valid"]:
			if cmd["type"] == "END_TURN" and st.beat == EWTypes.Beat.PLAYER:
				var rp := EWSim.simulate(st, {"type": "WORLD_PULSE"})
				if rp["valid"] and rp["state"].game_status == "PLAYING":
					var re := EWSim.simulate(rp["state"], {"type": "ENEMY_EXEC"})
					if re["valid"]:
						for b: EWState.BodyEntity in re["state"].bodies.values():
							var root_leak := b.rooted and b.faction != EWTypes.Faction.ENEMY
							var chill_leak := b.chilled_rounds > 0 and b.faction != EWTypes.Faction.ENEMY
							_assert(not b.frozen and not b.stunned and not root_leak and not chill_leak,
								"Fuzz#%d: Inv9 Frozen/Stunned/Hero-Rooted/Hero-Chilled leaked past Beat 4 ENEMY_EXEC!" % i)
			st = res1["state"]
			if cmd["type"] == "END_TURN" and st.game_status == "PLAYING":
				for b2: EWState.BodyEntity in st.bodies.values():
					var leaked := b2.rooted and not (b2.faction == EWTypes.Faction.ENEMY and b2.chilled_rounds > 0)
					_assert(not leaked, "Fuzz#%d: Inv9 Stale Rooted leaked past Beat 1!" % i)
			_check_invariants(st, "Fuzz#%d" % i)
