class_name EWTestTier2Mechanics
extends RefCounted

## Tier 2A: Core Mechanics, Symmetric Matrix, Elevation, Relics, Boss & Campaign


static func get_test_names() -> Array[String]:
	return [
		"test_v3_bugfix_blight_weakens_beat4",
		"test_v3_bugfix_chill_reduces_next_beat1_move",
		"test_v3_bugfix_water_slap_conservation",
		"test_smoke_flashover_and_vapor_dampening",
		"test_oiled_coating_triad",
		"test_elevation_ledge_drop_and_range",
		"test_overload_directional_knockback_no_mass_stun",
		"test_sequence_7_overwatch_and_6_law_rewrite",
		"test_heavy_on_ice_vs_empty_ice_shatter",
		"test_frost_on_vapor_over_burning_unit",
		"test_charged_unit_pushed_into_charged_water_overload",
		"test_water_tank_freeze_slide_shatter_unseal",
		"test_3_enemy_domino_slide_chain",
		"test_wooden_bridge_burn_collapse_pit",
		"test_wind_shadow_and_midair_storm_collision",
		"test_sticky_wax_brakes_ice_slide",
		"test_intuition_and_edge_hardening",
		"test_all_6_relics_blessings_and_curses",
		"test_boss_dual_phase_stagger_and_anti_permastagger",
		"test_campaign_4_stage_progression",
		"test_flat_ground_liquid_invariance",
		"test_surface_displacement_and_water_blaze",
	]


static func test_v3_bugfix_blight_weakens_beat4(t: EWTestCtx) -> void:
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
	t.check(st.bodies["k1"].blight == 1, "Bugfix(Blight): k1 has blight=1 in Beat 2")
	st = EWSim.simulate(st, {"type": "WORLD_PULSE"})["state"]
	t.check(st.bodies["k1"].blight == 1, "Bugfix(Blight): blight=1 STILL preserved after Beat 3 World Pulse!")
	st = EWSim.simulate(st, {"type": "ENEMY_EXEC"})["state"]
	# Attack weakened 3->2, minus Kael's 1 armor = 1 dmg (7->6)!
	t.check(st.bodies["hero_kael"].hp == 6, "Bugfix(Blight): Beat 4 attack ACTUALLY weakened (-1 dmg, Kael 7->6, got %d)" % st.bodies["hero_kael"].hp)
	t.check(st.bodies["k1"].blight == 0, "Bugfix(Blight): blight decayed cleanly AFTER Beat 4 execution!")


static func test_v3_bugfix_chill_reduces_next_beat1_move(t: EWTestCtx) -> void:
	var st := EWState.new(); st.init_empty(8, 5)
	st.add_body(EWScenarios._make_vela(Vector2i(3, 2)))
	var e := EWScenarios._make_arsonist("a_ch", Vector2i(6, 2), 4) # move_points = 3, dist = 3
	st.add_body(e)
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(6, 2)})["state"]
	t.check(st.bodies["a_ch"].chilled_rounds == 1, "Bugfix(Chill): chilled_rounds=1 applied")
	st = EWSim.simulate(st, {"type": "WORLD_PULSE"})["state"]
	st = EWSim.simulate(st, {"type": "ENEMY_EXEC"})["state"]
	t.check(st.bodies["a_ch"].chilled_rounds == 1, "Bugfix(Chill): chilled_rounds=1 survived Beat 3 & Beat 4 into next Beat 1!")
	t.check(EWQueries.get_body_move_budget(st.bodies["a_ch"]) == 1, "Bugfix(Chill): Beat 1 move budget reduced 3 -> 1!")
	st = EWSim.simulate(st, {"type": "ADVANCE_ROUND"})["state"]
	var dist_moved := EWTypes.manhattan(Vector2i(6, 2), st.bodies["a_ch"].pos)
	t.check(dist_moved <= 1, "Bugfix(Chill): Enemy moved at most 1 tile in Beat 1 (moved %d)" % dist_moved)
	t.check(st.bodies["a_ch"].chilled_rounds == 0, "Bugfix(Chill): chilled_rounds cleared after Beat 1 movement!")


static func test_v3_bugfix_water_slap_conservation(t: EWTestCtx) -> void:
	var st := EWState.new(); st.init_empty(6, 6)
	EWScenarios._put_water(st, Vector2i(3, 3))
	st.add_body(EWScenarios._make_sol(Vector2i(2, 3)))
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 3)})["state"]
	t.check(st.cell_at(Vector2i(3, 3)).surface == null, "Inv15(Water Conservation): Origin (3,3) cleared after water slap")
	t.check(st.cell_at(Vector2i(4, 3)).surface != null and st.cell_at(Vector2i(4, 3)).surface.substance == EWTypes.Substance.WATER,
		"Inv15(Water Conservation): Water moved cleanly to (4,3) without cloning!")


static func test_smoke_flashover_and_vapor_dampening(t: EWTestCtx) -> void:
	var st := EWState.new(); st.init_empty(7, 5)
	EWScenarios._put_oil(st, Vector2i(3, 2))
	st.add_body(EWScenarios._make_sol(Vector2i(1, 2)))
	st.add_body(EWScenarios._make_arsonist("e_sm", Vector2i(4, 2), 4))
	# Ignite (3,2) oil -> creates Blaze + Smoke WITHOUT self-exploding!
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 2)})["state"]
	t.check(st.cell_at(Vector2i(3, 2)).air != null and st.cell_at(Vector2i(3, 2)).air.kind == EWTypes.AirKind.SMOKE,
		"Flashover: Oil ignition produced SMOKE without self-exploding")
	# Place second smoke at (4,2) under enemy, then detonate (3,2) SMOKE with active HEAT!
	EWScenarios._put_smoke(st, Vector2i(4, 2), 3)
	st.bodies["hero_sol"].acted_this_turn = false
	var r_fo := EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 2)})
	var st2: EWState = r_fo["state"]
	t.check(st2.cell_at(Vector2i(3, 2)).air == null and st2.cell_at(Vector2i(4, 2)).air == null, "Flashover: Connected smoke consumed")
	t.check(st2.bodies["e_sm"].hp == 2 and st2.bodies["e_sm"].pos == Vector2i(6, 2),
		"Flashover: Enemy took 2 piercing fire + concussive Force-2 blasted East to (6,2) (hp=%d pos=%s)" % [st2.bodies["e_sm"].hp, st2.bodies["e_sm"].pos])

	# Vapor dampens Smoke safely!
	var st3 := EWState.new(); st3.init_empty(5, 5)
	EWScenarios._put_smoke(st3, Vector2i(2, 2), 2)
	var ctx := EWSimCtx.new(); ctx.state = st3
	var vap := EWState.AirLayer.new(); vap.kind = EWTypes.AirKind.VAPOR; vap.lifespan = 3
	EWMatter.place_air(ctx, Vector2i(2, 2), vap)
	t.check(ctx.state.cell_at(Vector2i(2, 2)).air.kind == EWTypes.AirKind.VAPOR, "Flashover: Vapor dampened volatile Smoke into safe Vapor!")


static func test_oiled_coating_triad(t: EWTestCtx) -> void:
	# 1. OILED + HEAT = 2 piercing Oil Flare
	var st := EWState.new(); st.init_empty(6, 6)
	var k := EWScenarios._make_knight("k_oil", Vector2i(3, 3), 7)
	k.coating = EWTypes.Coating.OILED; k.coating_rounds = 2
	st.add_body(k)
	st.add_body(EWScenarios._make_sol(Vector2i(1, 3)))
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 3)})["state"]
	t.check(st.bodies["k_oil"].hp == 5 and st.bodies["k_oil"].burning_rounds > 0, "Oiled Triad: HEAT triggered 2 piercing Oil Flare!")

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
	t.check(st2.bodies["k_wax"].rooted and not EWQueries.compute_intent_preview(st2, st2.intents[0])["active"],
		"Oiled Triad: FROST triggered Wax Root & cancelled CHARGE intent!")

	# 3. OILED Heavy unit ignores weight & skids +1 tile on Force 1 Shove (without infinite dry-stone slide!)
	var st3 := EWState.new(); st3.init_empty(7, 5)
	var k3 := EWScenarios._make_knight("k_slp", Vector2i(3, 2), 7)
	k3.coating = EWTypes.Coating.OILED; k3.coating_rounds = 2
	st3.add_body(k3)
	st3.add_body(EWScenarios._make_sol(Vector2i(2, 2)))
	st3 = EWSim.simulate(st3, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 2)})["state"]
	t.check(st3.bodies["k_slp"].pos == Vector2i(5, 2) and st3.bodies["k_slp"].hp == 7,
		"Oiled Triad: OILED Heavy Knight ignored weight & skidded 1+1=2 tiles to (5,2) without infinite dry-stone slide!")


static func test_elevation_ledge_drop_and_range(t: EWTestCtx) -> void:
	var st := EWState.new(); st.init_empty(7, 5)
	EWScenarios._set_high(st, Vector2i(4, 2))
	st.add_body(EWScenarios._make_sol(Vector2i(2, 2)))
	st.add_body(EWScenarios._make_arsonist("a_ledge", Vector2i(3, 2), 4))
	# 1. Low(1) -> High(2) Ledge Collision
	var st1: EWState = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 2)})["state"]
	t.check(st1.bodies["a_ledge"].pos == Vector2i(3, 2) and st1.bodies["a_ledge"].hp == 3, "Elevation: Low->High ledge collision stopped & dealt 1 dmg!")

	# 2. High(2) Brittle enemy -> Low(1) Drop Slam + Brittle Burst (1 + 2 = 3 dmg!)
	var st2 := EWState.new(); st2.init_empty(7, 5)
	EWScenarios._set_high(st2, Vector2i(2, 2))
	EWScenarios._set_high(st2, Vector2i(3, 2))
	st2.add_body(EWScenarios._make_sol(Vector2i(2, 2)))
	var a_hi := EWScenarios._make_arsonist("a_hi", Vector2i(3, 2), 5)
	a_hi.brittle_rounds = 2
	st2.add_body(a_hi)
	# Also verify High Ground grants +1 range (CINDER_SURGE base 3 -> 4!)
	t.check(EWQueries.get_skill_valid_targets(st2, "hero_sol", "CINDER_SURGE").has(Vector2i(6, 2)), "Elevation: High ground grants +1 skill range (3->4)!")
	var st2b: EWState = EWSim.simulate(st2, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 2)})["state"]
	t.check(st2b.bodies["a_hi"].pos == Vector2i(4, 2) and st2b.bodies["a_hi"].hp == 2,
		"Elevation: High->Low Drop Slam + Brittle Burst dealt 3 dmg (5->2, got %d)" % st2b.bodies["a_hi"].hp)


static func test_overload_directional_knockback_no_mass_stun(t: EWTestCtx) -> void:
	var st := EWState.new(); st.init_empty(7, 5)
	EWScenarios._put_water(st, Vector2i(3, 2), 1)
	EWScenarios._put_water(st, Vector2i(4, 2), 1)
	st.add_body(EWScenarios._make_kael(Vector2i(1, 2)))
	st.add_body(EWScenarios._make_knight("k_epi", Vector2i(3, 2), 7))
	st.add_body(EWScenarios._make_knight("k_out", Vector2i(4, 2), 7))
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 2)})["state"]
	t.check(st.bodies["k_epi"].stunned and st.bodies["k_epi"].hp == 5, "Overload: Epicenter k_epi took 2 dmg & stunned")
	t.check(not st.bodies["k_out"].stunned and st.bodies["k_out"].pos == Vector2i(5, 2),
		"Overload: Non-epicenter k_out NOT stunned & blasted 1 tile outward to (5,2)!")


static func test_sequence_7_overwatch_and_6_law_rewrite(t: EWTestCtx) -> void:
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
	t.check(st.overwatch_traps.has(Vector2i(4, 2)), "Seq 7 Overwatch: Frost trap placed at (4,2)")
	st = EWSim.simulate(st, {"type": "WORLD_PULSE"})["state"]
	st = EWSim.simulate(st, {"type": "ENEMY_EXEC"})["state"]
	# Charging knight stepped onto (4,2), triggered FROST on OILED -> Rooted mid-charge!
	t.check(st.bodies["k_ow"].pos == Vector2i(4, 2) and st.bodies["hero_vela"].hp == 5,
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
	t.check(st2.cell_at(Vector2i(4, 2)).surface.spark == 1, "Seq 6 Law Rewrite: Conductive Stone Wall bridged lightning across wall to (4,2)!")


static func test_heavy_on_ice_vs_empty_ice_shatter(t: EWTestCtx) -> void:
	var st := t.mk_st(8, 8)
	for x in [3, 4]:
		EWScenarios._put_ice(st, Vector2i(x, 3))
	st.add_body(EWScenarios._make_sol(Vector2i(2, 3))); st.add_body(EWScenarios._make_knight("k_ice", Vector2i(3, 3), 7))
	var st2: EWState = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 3)})["state"]
	t.check(st2.bodies["k_ice"].pos == Vector2i(5, 3), "Edge1: Heavy Knight ON Ice slides with Force 1 to (5,3)")

	var st_b := t.mk_st(8, 8)
	EWScenarios._put_ice(st_b, Vector2i(3, 3))
	st_b.add_body(EWScenarios._make_sol(Vector2i(2, 3))); st_b.add_body(EWScenarios._make_arsonist("a_far", Vector2i(5, 3), 4))
	var rb := EWSim.simulate(st_b, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 3)})
	t.check(rb["state"].cell_at(Vector2i(3, 3)).surface == null and rb["state"].bodies["a_far"].hp == 3,
		"Edge1B: Empty Ice shattered -> 2-tile Shard Wave hit (5,3)")


static func test_frost_on_vapor_over_burning_unit(t: EWTestCtx) -> void:
	var st := t.mk_st(6, 6)
	t.put_vapor(st, Vector2i(3, 3), 3)
	var arson := EWScenarios._make_arsonist("a1", Vector2i(3, 3), 4)
	arson.burning_rounds = 2; arson.temp = 1
	st.add_body(arson); st.add_body(EWScenarios._make_vela(Vector2i(1, 3)))
	var st2: EWState = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 3)})["state"]
	var a2: EWState.BodyEntity = st2.bodies["a1"]
	var ok_e2 := st2.cell_at(Vector2i(3, 3)).air == null and a2.burning_rounds == 0 and a2.brittle_rounds == 2
	ok_e2 = ok_e2 and EWState.get_effective_coating(a2) == EWTypes.Coating.WET
	t.check(ok_e2, "Edge2: Cold rain extinguished burning enemy, triggered Thermal Shock, and coated WET!")


static func test_charged_unit_pushed_into_charged_water_overload(t: EWTestCtx) -> void:
	var st := t.mk_st(6, 6)
	EWScenarios._put_water(st, Vector2i(4, 3), 1)
	var k := EWScenarios._make_knight("k1", Vector2i(3, 3), 7); k.spark = 1
	st.add_body(k); st.add_body(EWScenarios._make_kael(Vector2i(2, 3)))
	var cmd_e3 := {"type": "SKILL", "body_id": "hero_kael", "skill_id": "RAIL_IMPULSE", "target": Vector2i(3, 3), "dir": EWTypes.Dir.E}
	var st2: EWState = EWSim.simulate(st, cmd_e3)["state"]
	t.check(st2.bodies["k1"].pos == Vector2i(5, 3) and st2.bodies["k1"].hp == 5 and st2.bodies["k1"].stunned,
		"Edge3: Charged Knight entering Charged Water triggered OVERLOAD!")


static func test_water_tank_freeze_slide_shatter_unseal(t: EWTestCtx) -> void:
	var st := t.mk_st(8, 8)
	st.add_body(EWScenarios.make_prop("WATER_TANK", "tank1", Vector2i(3, 3)))
	for x in [4, 5]:
		EWScenarios._put_ice(st, Vector2i(x, 3))
	st.add_body(EWScenarios._make_knight("k_tgt", Vector2i(6, 3), 7))
	st.add_body(EWScenarios._make_kael(Vector2i(3, 1))); st.add_body(EWScenarios._make_vela(Vector2i(3, 5)))
	st.add_body(EWScenarios._make_sol(Vector2i(2, 3)))
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 3)})["state"]
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 3)})["state"]
	t.check(st.bodies["tank1"].archetype == "ICE_BLOCK" and st.bodies["tank1"].spark == 1, "Edge4: Tank frozen to sealed ICE_BLOCK")
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 3)})["state"]
	t.check(not st.bodies.has("tank1") and st.bodies["k_tgt"].hp == 5 and st.bodies["k_tgt"].stunned,
		"Edge4: Sliding Thunder Ice Block shattered & stunned Knight at (6,3)!")


static func test_3_enemy_domino_slide_chain(t: EWTestCtx) -> void:
	var st := t.mk_st(8, 8)
	EWScenarios._set_wall(st, Vector2i(6, 3))
	st.add_body(EWScenarios._make_sol(Vector2i(1, 3))); st.add_body(EWScenarios._make_arsonist("e1", Vector2i(2, 3), 4))
	st.add_body(EWScenarios._make_arsonist("e2", Vector2i(3, 3), 4)); st.add_body(EWScenarios._make_arsonist("e3", Vector2i(4, 3), 4))
	for x in [2, 3, 4, 5]:
		EWScenarios._put_ice(st, Vector2i(x, 3))
	var st2: EWState = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(2, 3)})["state"]
	t.check(st2.bodies["e1"].hp == 3 and st2.bodies["e2"].hp == 2 and st2.bodies["e3"].hp == 2 and st2.bodies["e3"].pos == Vector2i(5, 3),
		"Edge5: 3-enemy domino + wall slam verified")


static func test_wooden_bridge_burn_collapse_pit(t: EWTestCtx) -> void:
	var st := t.mk_st(6, 6)
	EWScenarios._set_wood_bridge(st, Vector2i(3, 3))
	st.add_body(EWScenarios._make_sol(Vector2i(1, 3))); st.add_body(EWScenarios._make_knight("k_br", Vector2i(3, 3), 7))
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 3)})["state"]
	st = EWSim.simulate(st, {"type": "WORLD_PULSE"})["state"]
	t.check(st.cell_at(Vector2i(3, 3)).terrain.durability == 1, "Edge6: Bridge durability 2->1 after Pulse 1")
	st = EWSim.simulate(st, {"type": "ENEMY_EXEC"})["state"]
	st = EWSim.simulate(st, {"type": "ADVANCE_ROUND"})["state"]
	if st.bodies.has("k_br") and st.bodies["k_br"].pos != Vector2i(3, 3):
		st.move_body_coord(st.bodies["k_br"], Vector2i(3, 3))
	st = EWSim.simulate(st, {"type": "WORLD_PULSE"})["state"]
	t.check(st.cell_at(Vector2i(3, 3)).terrain.kind == EWTypes.TerrainKind.PIT and not st.bodies.has("k_br"),
		"Edge6: Bridge collapsed into PIT & killed Knight!")


static func test_wind_shadow_and_midair_storm_collision(t: EWTestCtx) -> void:
	var st := t.mk_st(7, 5); st.wind = EWTypes.Dir.E
	EWScenarios._set_wall(st, Vector2i(4, 2))
	t.put_vapor(st, Vector2i(3, 2), 3, 1); t.put_vapor(st, Vector2i(2, 2), 3, 1)
	st.add_body(EWScenarios._make_knight("k_under", Vector2i(3, 2), 7)); st.add_body(EWScenarios._make_kael(Vector2i(0, 0)))
	var st2: EWState = EWSim.simulate(st, {"type": "WORLD_PULSE"})["state"]
	t.check(st2.cell_at(Vector2i(4, 2)).air == null and st2.bodies["k_under"].hp == 5 and st2.bodies["k_under"].stunned,
		"Edge7: Mid-air dual Storm Vapor collision in Wind Shadow triggered Overload!")


static func test_sticky_wax_brakes_ice_slide(t: EWTestCtx) -> void:
	var st := t.mk_st(8, 5)
	EWScenarios._set_pit(st, Vector2i(6, 2))
	for x in [3, 4]:
		EWScenarios._put_ice(st, Vector2i(x, 2))
	var wax := EWState.SurfaceLayer.new(); wax.substance = EWTypes.Substance.OIL; wax.phase = -1
	st.cell_at(Vector2i(5, 2)).surface = wax
	st.add_body(EWScenarios._make_sol(Vector2i(1, 2))); st.add_body(EWScenarios._make_arsonist("a_s", Vector2i(2, 2), 4))
	var st2: EWState = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(2, 2)})["state"]
	t.check(st2.bodies.has("a_s") and st2.bodies["a_s"].pos == Vector2i(5, 2), "Edge8: Sticky Wax braked sliding enemy before Pit!")


static func test_intuition_and_edge_hardening(t: EWTestCtx) -> void:
	# 1. CHARGE Intent Preview stops at PIT & Knight dies in Beat 4 without hitting hero behind pit
	var st_pit := t.mk_st(6, 5)
	EWScenarios._set_pit(st_pit, Vector2i(2, 2))
	st_pit.add_body(EWScenarios._make_kael(Vector2i(1, 2))); st_pit.add_body(EWScenarios._make_knight("k_pit", Vector2i(3, 2), 7))
	var it_p := t.add_intent(st_pit, "k_pit", EWTypes.IntentKind.CHARGE, EWTypes.Dir.W, 3, 2, 2)
	var prev_p := EWQueries.compute_intent_preview(st_pit, it_p)
	t.check(prev_p["tiles"].size() == 1 and prev_p["tiles"][0] == Vector2i(2, 2),
		"WYSIWYG: CHARGE preview stops at PIT (2,2), not misleadingly crossing to hero!")
	var st_pit_after: EWState = EWSim.simulate(st_pit, {"type": "END_TURN"})["state"]
	t.check(not st_pit_after.bodies.has("k_pit") and st_pit_after.bodies["hero_kael"].hp == 7,
		"WYSIWYG: Charging Knight fell into PIT at (2,2) without hitting hero!")

	# 2. CHARGE onto Overwatch [SPARK] over already-charged water drains knockback and halts charge cleanly
	var st_ow := t.mk_st(6, 5)
	EWScenarios._put_water(st_ow, Vector2i(2, 2), 1)
	st_ow.overwatch_traps[Vector2i(2, 2)] = {"caster_id": "hero_kael", "verb": EWTypes.Verb.SPARK}
	st_ow.add_body(EWScenarios._make_kael(Vector2i(0, 2))); st_ow.add_body(EWScenarios._make_vela(Vector2i(1, 2)))
	st_ow.add_body(EWScenarios._make_knight("k_ow", Vector2i(3, 2), 7))
	t.add_intent(st_ow, "k_ow", EWTypes.IntentKind.CHARGE, EWTypes.Dir.W, 3, 2, 2)
	var st_ow_after: EWState = EWSim.simulate(st_ow, {"type": "END_TURN"})["state"]
	t.check(st_ow_after.bodies["hero_vela"].hp == 5 and st_ow_after.bodies["k_ow"].hp == 5,
		"Overwatch Sync: Overload trap halted charging Knight at (2,2), saving Vela cleanly!")

	# 3. Water Slosh (SHOVE empty WATER(spark=1)) extinguishes burning enemy AND triggers Overload on spark=1 body!
	var st_w := t.mk_st(6, 5)
	EWScenarios._put_water(st_w, Vector2i(2, 2), 1); st_w.add_body(EWScenarios._make_sol(Vector2i(1, 2)))
	var e_burn := EWScenarios._make_knight("k_b", Vector2i(3, 2), 7); e_burn.burning_rounds = 2; e_burn.spark = 1
	st_w.add_body(e_burn)
	var st_w2: EWState = EWSim.simulate(st_w, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(2, 2)})["state"]
	t.check(st_w2.bodies["k_b"].burning_rounds == 0 and st_w2.bodies["k_b"].hp == 5 and st_w2.bodies["k_b"].stunned,
		"Water Slosh: Pushing charged water onto burning+charged Knight extinguished burn AND triggered Overload!")

	# 4. Mid-path Hero Move stops cleanly when tile 1 triggers Overload stun
	var st_mv := t.mk_st(6, 5); EWScenarios._put_water(st_mv, Vector2i(2, 2), 1)
	var kael := EWScenarios._make_kael(Vector2i(1, 2)); kael.spark = 1
	st_mv.add_body(kael); st_mv.add_body(EWScenarios._make_knight("d_mv", Vector2i(5, 4), 7))
	var st_mv2: EWState = EWSim.simulate(st_mv, {"type": "MOVE", "body_id": "hero_kael", "target": Vector2i(3, 2)})["state"]
	t.check(st_mv2.bodies["hero_kael"].pos == Vector2i(2, 2) and st_mv2.bodies["hero_kael"].stunned,
		"Move Stop: Mid-path Overload stunned Kael at (2,2) and halted remaining walk steps!")

	# 5. Blight weakens intent preview cleanly & WATER_FLASK emits SURFACE events for preview
	var st_bl := t.mk_st(6, 5)
	var kb := EWScenarios._make_knight("k_bl", Vector2i(3, 2), 7); kb.blight = 1
	st_bl.add_body(kb); st_bl.add_body(EWScenarios._make_vela(Vector2i(1, 2)))
	var it_bl := t.add_intent(st_bl, "k_bl", EWTypes.IntentKind.CHARGE, EWTypes.Dir.W, 3, 2, 2)
	var p_bl := EWQueries.compute_intent_preview(st_bl, it_bl)
	t.check(bool(p_bl["weakened"]) and int(p_bl["eff_damage"]) == 2 and int(p_bl["eff_force"]) == 1,
		"UI/Preview: Blight reports weakened=true, eff_damage=2, eff_force=1")
	st_bl.flux = 1
	var r_wf := EWSim.simulate(st_bl, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "WATER_FLASK", "target": Vector2i(2, 3), "dir": EWTypes.Dir.E})
	var surf_ev := 0
	for ev: Dictionary in r_wf["events"]:
		if String(ev.get("type", "")) == "SURFACE":
			surf_ev += 1
	t.check(surf_ev >= 2, "Preview Parity: WATER_FLASK emits SURFACE events for both splashed tiles")


static func test_all_6_relics_blessings_and_curses(t: EWTestCtx) -> void:
	# 1. RESIN_MANTLE
	var st := EWState.new(); st.init_empty(6, 6)
	var h := EWScenarios._make_vela(Vector2i(3, 3)); h.relic_ids = ["RESIN_MANTLE"]
	st.add_body(h); st.add_body(EWScenarios._make_sol(Vector2i(1, 3)))
	st.add_body(EWScenarios._make_kael(Vector2i(3, 1))); st.add_body(EWScenarios._make_knight("d1", Vector2i(5, 5)))
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 3)})["state"]
	t.check(st.bodies["hero_vela"].spark == 0, "Relic(Resin): Blessing immune to Spark")
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 3)})["state"]
	t.check(st.bodies["hero_vela"].burning_rounds == 2 and not EWState.is_immune_spark(st.bodies["hero_vela"]), "Relic(Resin): Curse burns & disables immunity!")

	# 2. GLACIER_GREAVES
	var st2 := EWState.new(); st2.init_empty(6, 6)
	EWScenarios._put_water(st2, Vector2i(2, 2)); EWScenarios._set_wall(st2, Vector2i(4, 2))
	st2.add_body(EWScenarios._make_vela(Vector2i(2, 2), false, true))
	st2.add_body(EWScenarios._make_sol(Vector2i(2, 3))); st2.add_body(EWScenarios._make_knight("d2", Vector2i(5, 5)))
	st2 = EWSim.simulate(st2, {"type": "MOVE", "body_id": "hero_vela", "target": Vector2i(3, 2)})["state"]
	t.check(EWState.is_sealed_surface(st2.cell_at(Vector2i(2, 2)).surface), "Relic(Greaves): Blessing froze vacated water!")
	st2.move_body_coord(st2.bodies["hero_sol"], Vector2i(2, 2))
	st2 = EWSim.simulate(st2, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 2)})["state"]
	t.check(st2.bodies["hero_vela"].hp == 2, "Relic(Greaves): Curse took 1+2=3 dmg (5->2)")

	# 3. GALVANIC_CHALICE
	var st3 := EWState.new(); st3.init_empty(6, 6)
	var vc := EWScenarios._make_vela(Vector2i(2, 2), true); vc.coating = EWTypes.Coating.WET; vc.coating_rounds = 2
	st3.add_body(vc); st3.add_body(EWScenarios._make_knight("e1", Vector2i(5, 5)))
	st3 = EWSim.simulate(st3, {"type": "WORLD_PULSE"})["state"]
	t.check(st3.bodies["hero_vela"].hp == 4, "Relic(Chalice): Curse dealt 1 self-corrosion while WET")

	# 4. CONTRA_CHIME
	var st4 := EWState.new(); st4.init_empty(7, 5); st4.wind = EWTypes.Dir.E
	st4.add_body(EWScenarios._make_sol(Vector2i(2, 2), true))
	st4.add_body(EWScenarios._make_kael(Vector2i(1, 2))); st4.add_body(EWScenarios._make_knight("d4", Vector2i(6, 4)))
	st4 = EWSim.simulate(st4, {"type": "FLIP_WIND", "body_id": "hero_sol"})["state"]
	t.check(st4.wind == EWTypes.Dir.W, "Relic(Chime): Free wind flip E->W")
	st4 = EWSim.simulate(st4, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "SHOVE", "target": Vector2i(2, 2)})["state"]
	t.check(st4.bodies["hero_sol"].pos == Vector2i(4, 2), "Relic(Chime): Curse pushed 1+1=2 tiles!")

	# 5. CINDER_WICK (6th Relic!)
	var st5 := EWState.new(); st5.init_empty(6, 6)
	var sw := EWScenarios._make_sol(Vector2i(2, 2), false, true)
	st5.add_body(sw); st5.add_body(EWScenarios._make_knight("d5", Vector2i(5, 5)))
	t.check(EWState.get_effective_coating(sw) == EWTypes.Coating.OILED, "Relic(Cinder Wick): Curse permanently forces OILED coating")
	EWScenarios._put_smoke(st5, Vector2i(2, 2), 3)
	st5 = EWSim.simulate(st5, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 2)})["state"]
	var has_adj_smoke := st5.cell_at(Vector2i(3, 1)).air != null or st5.cell_at(Vector2i(4, 2)).air != null or st5.cell_at(Vector2i(3, 3)).air != null
	t.check(has_adj_smoke, "Relic(Cinder Wick): Blessing emitted adjacent SMOKE on HEAT!")
	st5.bodies["hero_sol"].acted_this_turn = false
	st5 = EWSim.simulate(st5, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(2, 2)})["state"]
	t.check(st5.bodies["hero_sol"].hp == 6, "Relic(Cinder Wick): Blessing immune to Flashover damage!")


static func test_boss_dual_phase_stagger_and_anti_permastagger(t: EWTestCtx) -> void:
	var st := EWScenarios.build("puzzle_railgun")
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "VITRIOL_VIAL", "target": Vector2i(6, 4)})["state"]
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(2, 4)})["state"]
	t.check(st.bodies["boss_furnace"].staggered, "Boss: Staggered on Round 1")
	st.add_body(EWScenarios.make_prop("METAL_HUSK", "test_metal", Vector2i(2, 4)))
	st = EWSim.simulate(st, {"type": "END_TURN"})["state"]
	t.check(st.bodies["hero_kael"].hp == 7, "Boss: Stagger cancelled lethal 3x3 Slam")
	t.check(st.bodies["test_metal"].pos.x > 2, "Boss: Phase A Magnet Pull STILL executed while staggered!")
	t.check(st.bodies["boss_furnace"].stagger_immune_rounds == 1, "Boss: Gained 1-round Anti-Permastagger immunity!")

	var bpos: Vector2i = st.bodies["boss_furnace"].pos
	st.bodies["boss_furnace"].spark = 1
	var hp_before: int = st.bodies["boss_furnace"].hp
	st.move_body_coord(st.bodies["hero_kael"], bpos + Vector2i(-2, 0))
	st = EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": bpos})["state"]
	t.check(st.bodies["boss_furnace"].hp == hp_before - 2 and not st.bodies["boss_furnace"].staggered,
		"Boss: Anti-Permastagger blocked consecutive turn stagger!")


static func test_campaign_4_stage_progression(t: EWTestCtx) -> void:
	var camp := EWCampaign.new()
	var s1 := camp.start_new()
	t.check(s1.scenario_id == "aqueduct_trial" and s1.sequence_rank == 9, "Campaign: Stage 1 starts at Sequence 9")
	var offer1 := camp.get_relic_offer()
	t.check(offer1.size() == 3, "Campaign: Post-stage 1 offers 3 relics")
	var s2 := camp.advance_after_victory(s1, "CINDER_WICK", "hero_sol")
	t.check(s2.scenario_id == "oil_bridge_ambush" and s2.sequence_rank == 8, "Campaign: Stage 2 promotes to Sequence 8")
	t.check(s2.bodies["hero_sol"].relic_ids.has("CINDER_WICK"), "Campaign: Drafted relic CINDER_WICK carried into Stage 2")
	var s3 := camp.advance_after_victory(s2, "LIGHTNING_PLATE", "hero_kael")
	t.check(s3.scenario_id == "gale_altar" and s3.sequence_rank == 7 and s3.bodies["hero_kael"].armor == 2,
		"Campaign: Stage 3 promotes to Sequence 7 & applies LIGHTNING_PLATE +1 armor")
	var s4 := camp.advance_after_victory(s3, "GALVANIC_CHALICE", "hero_vela")
	t.check(s4.scenario_id == "boss_furnace" and s4.sequence_rank == 6, "Campaign: Stage 4 promotes to Sequence 6 Boss")


static func test_flat_ground_liquid_invariance(t: EWTestCtx) -> void:
	var st := EWState.new(); st.init_empty(6, 6)
	EWScenarios._put_water(st, Vector2i(3, 3))
	EWScenarios._put_oil(st, Vector2i(1, 4))
	var st2: EWState = EWSim.simulate(st, {"type": "WORLD_PULSE"})["state"]
	t.check(st2.cell_at(Vector2i(3, 3)).surface != null and st2.cell_at(Vector2i(3, 2)).surface == null, "Inv7: Flat water stays put")
	t.check(st2.cell_at(Vector2i(1, 4)).surface != null and st2.cell_at(Vector2i(1, 3)).surface == null, "Inv7: Flat oil stays put")


static func test_surface_displacement_and_water_blaze(t: EWTestCtx) -> void:
	var st := EWState.new(); st.init_empty(6, 6); st.flux = 1
	st.add_body(EWScenarios._make_vela(Vector2i(1, 2)))
	EWScenarios._put_oil(st, Vector2i(2, 2))
	var cmd := {"type": "SKILL", "body_id": "hero_vela", "skill_id": "WATER_FLASK", "target": Vector2i(2, 2), "dir": EWTypes.Dir.E}
	var st2: EWState = EWSim.simulate(st, cmd)["state"]
	t.check(st2.cell_at(Vector2i(2, 2)).surface.substance == EWTypes.Substance.WATER, "Displace: (2,2) now Water")
	t.check(st2.cell_at(Vector2i(4, 2)).surface != null or st2.cell_at(Vector2i(3, 2)).surface != null, "Displace: Oil pushed forward rather than deleted")
