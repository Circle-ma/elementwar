class_name EWTestTier2Regressions
extends RefCounted

## Tier 2B: v5 First-Principles Upgrades, Adversarial Exploits & Deep Loop Regressions


static func get_test_names() -> Array[String]:
	return [
		"test_v5_first_principles_upgrades",
		"test_adversarial_exploit_regressions",
		"test_v5_1_deep_mechanics_and_loop_fixes",
		"test_dual_core_audit_upgrades",
	]


static func test_v5_first_principles_upgrades(t: EWTestCtx) -> void:
	# 1. Unified 1-Flux Quick-Prep Catalyst self-combo (0 Action, 1 Flux, max 1/turn per hero!)
	var st := EWState.new(); st.init_empty(6, 6); st.flux = 0
	st.add_body(EWScenarios._make_sol(Vector2i(1, 2)))
	st.add_body(EWScenarios._make_knight("k_cat", Vector2i(3, 2), 7))
	var r_cat_no_flux := EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "OIL_CASK", "target": Vector2i(3, 2), "dir": EWTypes.Dir.E})
	t.check(not r_cat_no_flux["valid"], "Unified Flux: Rejects Quick Catalyst at 0 Flux!")
	st.flux = 1
	var r_cat := EWSim.simulate(st, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "OIL_CASK", "target": Vector2i(3, 2), "dir": EWTypes.Dir.E})
	var sol_c: EWState.BodyEntity = r_cat["state"].bodies["hero_sol"]
	t.check(r_cat["valid"] and not sol_c.acted_this_turn and sol_c.catalyst_used_this_turn and r_cat["state"].flux == 0,
		"Unified Flux: OIL_CASK cost 0 Action and 1 Flux (1->0)!")
	var st_cat2: EWState = r_cat["state"].clone(); st_cat2.flux = 1
	var r_cat2 := EWSim.simulate(st_cat2, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "OIL_CASK", "target": Vector2i(3, 2), "dir": EWTypes.Dir.E})
	t.check(not r_cat2["valid"],
		"Unified Flux: Rejects second catalyst by same hero in same turn")
	var r_ign := EWSim.simulate(r_cat["state"], {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 2)})
	t.check(r_ign["valid"] and r_ign["state"].bodies["k_cat"].hp == 5 and r_ign["state"].flux == 1,
		"Unified Flux: Sol self-comboed OIL_CASK -> CINDER_SURGE Oil Flare in ONE turn and earned Flux back (0->1)!")

	# 2. Empowered ARC_LANCE No-Self-Overload + 6-tile extended reach
	var st2 := EWState.new(); st2.init_empty(8, 5); st2.sequence_rank = 8; st2.flux = 1
	for x in range(2, 7):
		EWScenarios._put_water(st2, Vector2i(x, 2))
	st2.add_body(EWScenarios._make_kael(Vector2i(1, 2)))
	st2.add_body(EWScenarios._make_knight("k_far", Vector2i(6, 2), 7))
	var r_arc := EWSim.simulate(st2, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(2, 2), "empowered": true})
	t.check(r_arc["valid"] and r_arc["state"].bodies["k_far"].hp == 7 and r_arc["state"].bodies["k_far"].spark == 1,
		"v5(No-Self-Overload): Empowered ARC_LANCE charged 6-tile water network WITHOUT cheap 1-click self-overload!")

	# 3. Composable Thermal Shock: Chilled + OILED + HEAT triggers BOTH Brittle AND Oil Flare!
	var st3 := EWState.new(); st3.init_empty(6, 6)
	var k_sh := EWScenarios._make_knight("k_sh", Vector2i(3, 2), 7)
	k_sh.chilled_rounds = 1; k_sh.temp = -1; k_sh.coating = EWTypes.Coating.OILED; k_sh.coating_rounds = 2
	st3.add_body(k_sh)
	st3.add_body(EWScenarios._make_sol(Vector2i(1, 2)))
	var r_sh := EWSim.simulate(st3, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 2)})
	t.check(r_sh["state"].bodies["k_sh"].brittle_rounds > 0 and r_sh["state"].bodies["k_sh"].hp == 5,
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
	t.check(st4_end.bodies["hero_kael"].hp == 7 and not st4_end.bodies.has("spike_1_3_2"),
		"v5(Sniper Ray): Free IRON_SPIKE intercepted Sniper laser beam, saving Kael!")

	# Push Sniper South from (5,2) -> (5,3) where an enemy Arsonist sits at (2,3) -> Friendly Fire!
	var st4b := st4.clone()
	st4b.add_body(EWScenarios._make_sol(Vector2i(5, 1)))
	st4b.add_body(EWScenarios._make_arsonist("ar_ff", Vector2i(2, 3), 4))
	st4b = EWSim.simulate(st4b, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(5, 2)})["state"]
	var r_ff := EWSim.simulate(st4b, {"type": "END_TURN"})
	t.check(r_ff["state"].bodies["ar_ff"].hp == 1 and r_ff["state"].bodies["hero_kael"].hp == 7,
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
	t.check(r_ow["valid"] and not r_ow["state"].bodies["hero_vela"].acted_this_turn,
		"v5(Free Overwatch): Placing Seq 7 Overwatch did NOT consume Vela's Main Action!")
	var st5_r2: EWState = EWSim.simulate(r_ow["state"], {"type": "END_TURN"})["state"]
	t.check(st5_r2.bodies["hero_kael"].hp == 6, "v5(Spawn Block): Piercing crush bypassed 2-Armor Kael (7->6 HP)!")
	t.check(not st5_r2.bodies.has("sp_blk") and st5_r2.find_pending_spawn_at(Vector2i(2, 2)) != null,
		"v5(Spawn Block): Blocked portal stayed delayed 1 round!")
	t.check(not st5_r2.bodies.has("sp_pit") and st5_r2.find_pending_spawn_at(Vector2i(4, 2)) == null,
		"v5(Spawn Pit): Burned bridge turned to PIT and killed emerging reinforcement!")
	t.check(st5_r2.bodies.has("sp_ow") and st5_r2.bodies["sp_ow"].frozen,
		"v5(Overwatch Portal Ambush): Persistent Frost Overwatch froze emerging wet enemy on arrival!")

	# 6. Active Ambient Biomes (FROST freezes water & eternal ice; ARID evaporates water, melts ice in 1 pulse & fuel+1)
	var st_fr := EWState.new(); st_fr.init_empty(5, 5); st_fr.ambient_temp = EWTypes.AmbientTemp.FROST
	EWScenarios._put_ice(st_fr, Vector2i(2, 2))
	EWScenarios._put_water(st_fr, Vector2i(1, 2))
	for _i in range(4):
		st_fr = EWSim.simulate(st_fr, {"type": "WORLD_PULSE"})["state"]
		st_fr.beat = EWTypes.Beat.PLAYER
	t.check(EWState.is_sealed_surface(st_fr.cell_at(Vector2i(2, 2)).surface), "Biome FROST: Ice never melts naturally!")
	t.check(EWState.is_sealed_surface(st_fr.cell_at(Vector2i(1, 2)).surface), "Biome FROST: Standing liquid water froze into Ice on Beat 3!")
	var st_ar := EWState.new(); st_ar.init_empty(5, 5); st_ar.ambient_temp = EWTypes.AmbientTemp.ARID
	EWScenarios._put_ice(st_ar, Vector2i(2, 2))
	EWScenarios._put_water(st_ar, Vector2i(1, 2))
	st_ar = EWSim.simulate(st_ar, {"type": "WORLD_PULSE"})["state"]
	t.check(st_ar.cell_at(Vector2i(2, 2)).surface.phase == 0, "Biome ARID: Ice melts to liquid water in 1 pulse!")
	var ar_c := st_ar.cell_at(Vector2i(1, 2))
	t.check(ar_c.surface == null and ar_c.air != null and ar_c.air.kind == EWTypes.AirKind.VAPOR,
		"Biome ARID: Standing non-spring liquid water evaporated into Vapor on Beat 3!")
	t.check(EWState.get_effective_blaze_fuel(st_ar) == st_ar.config.blaze_fuel + 1, "Biome ARID: Blaze fuel boosted +1!")

	# 7. 2-Phase Boss Furnace (Odd=Magnet Slam, Even=Vent Eruption) + Relic Move Deltas & Galvanic Shove + South-drag Rime
	var st_b := EWScenarios.build("boss_furnace")
	t.check(st_b.intents.any(func(it: EWState.EnemyIntent) -> bool: return it.kind == EWTypes.IntentKind.BOSS_MAGNET_SLAM),
		"v5(2-Phase Boss): Round 1 telegraphs BOSS_MAGNET_SLAM")
	var st_b2: EWState = EWSim.simulate(st_b, {"type": "END_TURN"})["state"]
	t.check(st_b2.intents.any(func(it: EWState.EnemyIntent) -> bool: return it.kind == EWTypes.IntentKind.BOSS_VENT_ERUPTION),
		"v5(2-Phase Boss): Round 2 switches to BOSS_VENT_ERUPTION!")
	var k_pl := EWScenarios._make_kael(Vector2i(1, 1), true)
	var v_gr := EWScenarios._make_vela(Vector2i(2, 2), false, true)
	t.check(EWQueries.get_body_move_budget(k_pl) == 2, "v5(Relic Curse): LIGHTNING_PLATE reduces Kael MP 3->2!")
	t.check(EWQueries.get_body_move_budget(v_gr) == 5, "v5(Relic Blessing): GLACIER_GREAVES boosts Vela MP 4->5!")

	var st_gs := EWState.new(); st_gs.init_empty(6, 6)
	var s_ch := EWScenarios._make_sol(Vector2i(2, 2))
	s_ch.relic_ids.append("GALVANIC_CHALICE")
	st_gs.add_body(s_ch)
	st_gs.add_body(EWScenarios._make_knight("k_gs", Vector2i(3, 2), 7))
	var st_gs2: EWState = EWSim.simulate(st_gs, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 2)})["state"]
	t.check(st_gs2.bodies["k_gs"].armor == 1 and st_gs2.bodies["k_gs"].spark == 1,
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
	t.check(EWState.is_sealed_surface(st_rs2.cell_at(Vector2i(3, 1)).surface) and EWState.is_sealed_surface(st_rs2.cell_at(Vector2i(3, 3)).surface),
		"v5(Rime Axis Fix): South-drag Empowered RIME_SNAP froze vertical N-S 3-tile line!")

	# 8. Overwatch Inv13 safety: collapsing bridge & Timber Warden wall clear traps cleanly!
	var st_owc := EWState.new(); st_owc.init_empty(6, 6); st_owc.sequence_rank = 7; st_owc.flux = 2
	EWScenarios._set_wood_bridge(st_owc, Vector2i(3, 2))
	st_owc.cell_at(Vector2i(3, 2)).terrain.durability = 1
	st_owc.cell_at(Vector2i(3, 2)).terrain.burning_fuel = 1
	st_owc.add_body(EWScenarios._make_kael(Vector2i(1, 2)))
	st_owc.add_body(EWScenarios._make_knight("k_dummy", Vector2i(5, 5), 7))
	st_owc = EWSim.simulate(st_owc, {"type": "OVERWATCH", "body_id": "hero_kael", "target": Vector2i(3, 2)})["state"]
	t.check(st_owc.overwatch_traps.has(Vector2i(3, 2)), "v5(Overwatch Safety): Trap placed on burning bridge")
	st_owc = EWSim.simulate(st_owc, {"type": "WORLD_PULSE"})["state"]
	t.check(st_owc.cell_at(Vector2i(3, 2)).terrain.kind == EWTypes.TerrainKind.PIT and not st_owc.overwatch_traps.has(Vector2i(3, 2)),
		"v5(Overwatch Safety): Bridge collapse to PIT automatically cleared Overwatch trap (Inv13)!")

	# 9. Unified AI Agent Tooling (EWAgentTools): schema, inspect, replay, bench, smoke
	var schema := EWAgentTools.get_schema()
	t.check(bool(schema.get("ok", false)) and int(schema.get("schema_version", 0)) == 5,
		"v5(AgentTools): schema version 5")
	t.check((schema.get("heroes", {}) as Dictionary).size() == 3 and (schema.get("biomes", []) as Array).size() == 3,
		"v5(AgentTools): heroes & biomes present")
	var insp := EWAgentTools.inspect_level("aqueduct_trial", "{}", true)
	var insp_legal: Dictionary = insp.get("legal_actions", {}) as Dictionary
	t.check(bool(insp.get("ok", false)) and str(insp.get("ascii", "")).find("蓄水迴廊") >= 0 and bool(insp_legal.get("playable", false)),
		"v5(AgentTools): inspect_level ascii & legal_actions ok")
	var rep := EWAgentTools.replay_commands("aqueduct_trial", [{"type": "END_TURN"}], "{}")
	t.check(bool(rep.get("ok", false)) and str(rep.get("final_hash", "")).length() > 8,
		"v5(AgentTools): replay_commands ok")
	var all_bench := EWAgentTools.bench_level("all", "{}", 10)
	t.check(bool(all_bench.get("ok", false)) and bool(all_bench.get("all_pass", false)),
		"v5(AgentTools): bench_level('all') 6-axis pass")
	var smoke := EWAgentTools.run_smoke_check()
	t.check(bool(smoke.get("ok", false)) and int(smoke.get("checked", 0)) >= 11,
		"v5(AgentTools): run_smoke_check ok")


static func test_adversarial_exploit_regressions(t: EWTestCtx) -> void:
	# 1. WAX ROOT truly enforces 0 MP in next round Beat 1, then clears cleanly!
	var s1 := EWState.new(); s1.init_empty(7, 5)
	s1.add_body(EWScenarios._make_vela(Vector2i(1, 2)))
	var e1 := EWScenarios._make_arsonist("e_root", Vector2i(4, 2), 4)
	e1.coating = EWTypes.Coating.OILED; e1.coating_rounds = 2
	s1.add_body(e1)
	s1 = EWSim.simulate(s1, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(4, 2)})["state"]
	t.check(s1.bodies["e_root"].rooted, "Adv1(Wax Root): Rooted applied in Beat 2")
	s1 = EWSim.simulate(s1, {"type": "END_TURN"})["state"]
	t.check(s1.bodies["e_root"].pos == Vector2i(4, 2) and not s1.bodies["e_root"].rooted,
		"Adv1(Wax Root): Rooted enemy moved 0 tiles in next Beat 1 & un-rooted cleanly!")

	# 2A. OVERWATCH rejects direct-drop onto occupied enemy tile!
	var s2 := EWState.new(); s2.init_empty(7, 5); s2.sequence_rank = 7; s2.flux = 2
	s2.add_body(EWScenarios._make_vela(Vector2i(1, 2)))
	s2.add_body(EWScenarios._make_knight("e_ow", Vector2i(3, 2), 7))
	var r_ow_bad := EWSim.simulate(s2, {"type": "OVERWATCH", "body_id": "hero_vela", "target": Vector2i(3, 2)})
	t.check(not r_ow_bad["valid"], "Adv2A(Overwatch): Rejects dropping trap directly under occupied enemy!")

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
	t.check(not s2b.overwatch_traps.has(Vector2i(3, 2)) and s2b.bodies["e_walk"].rooted and s2b.bodies["e_walk"].chilled_rounds == 1,
		"Adv2B(Overwatch Beat 1): Persistent Overwatch triggered on (3,2) & preserved fresh Root + Chill!")

	# 3. IRON_SPIKE spawn-block costs 1 Flux and prints 0 Flux (no free flux printer!)
	var s3 := EWState.new(); s3.init_empty(6, 5); s3.flux = 1
	s3.add_body(EWScenarios._make_kael(Vector2i(1, 2)))
	s3.add_body(EWScenarios._make_knight("e_keep", Vector2i(5, 4), 7))
	EWScenarios._add_spawn_portal(s3, Vector2i(3, 2), "ARSONIST", "sp_ch", 1, 4)
	s3 = EWSim.simulate(s3, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "IRON_SPIKE", "target": Vector2i(3, 2)})["state"]
	t.check(s3.flux == 0, "Adv3(Spike Block): IRON_SPIKE cost 1 Flux")
	s3 = EWSim.simulate(s3, {"type": "END_TURN"})["state"]
	t.check(s3.flux == 0 and s3.find_pending_spawn_at(Vector2i(3, 2)) != null,
		"Adv3(Spike Block): Prop block delayed spawn cleanly WITHOUT printing free Flux!")

	# 4. Zero-Enemy Friendly Flux Farming Blocked (Self-Overload, Friendly Drop Slam, Barrel Pit Kill)
	var s4 := EWState.new(); s4.init_empty(7, 5); s4.flux = 0
	s4.add_body(EWScenarios._make_kael(Vector2i(2, 2), true, 1))
	s4.add_body(EWScenarios._make_knight("e_far", Vector2i(6, 4), 7))
	var r4a := EWSim.simulate(s4, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(2, 2)})
	t.check(r4a["state"].flux == 0, "Adv4A(Anti-Cheese): Self-overload with 0 enemies grants 0 Flux!")

	var s4b := EWState.new(); s4b.init_empty(7, 5); s4b.flux = 0
	EWScenarios._set_high(s4b, Vector2i(2, 2))
	EWScenarios._put_oil(s4b, Vector2i(2, 2))
	s4b.add_body(EWScenarios._make_kael(Vector2i(2, 2), false))
	s4b.add_body(EWScenarios._make_sol(Vector2i(1, 2)))
	s4b.add_body(EWScenarios._make_knight("e_far", Vector2i(6, 4), 7))
	var r4b := EWSim.simulate(s4b, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(2, 2)})
	t.check(r4b["state"].flux == 0, "Adv4B(Anti-Cheese): Shoving ally off ledge grants 0 Flux!")

	var s4c := EWState.new(); s4c.init_empty(7, 5); s4c.flux = 0
	EWScenarios._set_pit(s4c, Vector2i(3, 2))
	s4c.add_body(EWScenarios._make_sol(Vector2i(1, 2)))
	s4c.add_body(EWScenarios.make_prop("OIL_BARREL", "b_pit", Vector2i(2, 2)))
	s4c.add_body(EWScenarios._make_knight("e_far", Vector2i(6, 4), 7))
	var r4c := EWSim.simulate(s4c, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(2, 2)})
	t.check(r4c["state"].flux == 0, "Adv4C(Anti-Cheese): Shoving prop barrel into pit grants 0 Flux!")

	# 5. Empowered GALE_SHIFT pushes 2 tiles!
	var s5 := t.mk_st(7, 5); s5.sequence_rank = 8; s5.flux = 2
	s5.add_body(EWScenarios._make_sol(Vector2i(1, 2))); s5.add_body(EWScenarios._make_arsonist("e_gale", Vector2i(2, 2), 4))
	var c5 := {"type": "SKILL", "body_id": "hero_sol", "skill_id": "GALE_SHIFT", "target": Vector2i(2, 2), "dir": EWTypes.Dir.E, "empowered": true}
	var r5 := EWSim.simulate(s5, c5)
	t.check(r5["state"].bodies["e_gale"].pos == Vector2i(4, 2),
		"Adv5(Gale Empower): Empowered GALE_SHIFT pushed light enemy 2 tiles (2,2 -> 4,2)!")

	# 6. CHARGE respects height-2 cliffs & sticky wax!
	var s6 := t.mk_st(6, 5); EWScenarios._set_high(s6, Vector2i(3, 2))
	s6.add_body(EWScenarios._make_kael(Vector2i(4, 2))); s6.add_body(EWScenarios._make_knight("k_cliff", Vector2i(2, 2), 7))
	t.add_intent(s6, "k_cliff", EWTypes.IntentKind.CHARGE, EWTypes.Dir.E, 3, 2, 2)
	var r6 := EWSim.simulate(EWSim.simulate(s6, {"type": "WORLD_PULSE"})["state"], {"type": "ENEMY_EXEC"})
	t.check(r6["state"].bodies["k_cliff"].pos == Vector2i(2, 2) and r6["state"].bodies["hero_kael"].hp == 7,
		"Adv6(Charge Cliff): Charging Knight blocked by height-2 cliff, cannot teleport up!")

	# 7. Pure Blight 2-stack scaling (2 DoT in Beat 3 + -2 Weaken in Beat 4 + Overdose Flux!)
	var s7 := t.mk_st(6, 5); s7.flux = 0
	s7.add_body(EWScenarios._make_vela(Vector2i(1, 2))); s7.add_body(EWScenarios._make_sol(Vector2i(3, 3)))
	var ar7 := EWScenarios._make_arsonist("a_bl2", Vector2i(3, 2), 4); ar7.blight = 1; s7.add_body(ar7)
	t.add_intent(s7, "a_bl2", EWTypes.IntentKind.MELEE_LINE, EWTypes.Dir.S, 2, 0, 1)
	var r7a := EWSim.simulate(s7, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "VITRIOL_VIAL", "target": Vector2i(3, 2)})
	t.check(r7a["state"].bodies["a_bl2"].pos == Vector2i(3, 2) and r7a["state"].bodies["a_bl2"].blight == 2 and r7a["state"].flux == 1,
		"Adv7(Pure Blight): Stack-2 Blight stayed pure (no push), reached blight=2 & earned +1 Flux!")
	var r7b := EWSim.simulate(r7a["state"], {"type": "WORLD_PULSE"})
	t.check(r7b["state"].bodies["a_bl2"].hp == 2, "Adv7(Pure Blight): Stack-2 Blight dealt 2 pierce DoT in Beat 3 (4->2)!")
	var r7c := EWSim.simulate(r7b["state"], {"type": "ENEMY_EXEC"})
	t.check(r7c["state"].bodies["hero_sol"].hp == 6, "Adv7(Pure Blight): Stack-2 Blight weakened 2-dmg attack to 0 dmg!")

	# 8. Expedition Rest & Reforge Macro Loop Branch
	var camp_r := EWCampaign.new(); var cs1 := camp_r.start_new(0); cs1.bodies["hero_kael"].hp = 3
	var cs2 := camp_r.advance_after_victory(cs1, "", "")
	t.check(cs2.bodies["hero_kael"].hp == 6 and cs2.flux == 2 and cs2.bodies["hero_kael"].relic_ids.is_empty(),
		"Adv8(Expedition Rest): Skipping relic healed +3 HP (3->6) & granted +1 Starting Flux (1->2)!")

	# 9. Stage 2 Knight never charges backwards away from heroes on R1!
	for it_o2 in EWScenarios.build("oil_bridge_ambush").intents:
		if it_o2.enemy_id == "k_bridge":
			t.check(it_o2.dir != EWTypes.Dir.N, "Adv9(Smart AI): Stage 2 k_bridge does NOT charge backwards North!")

	# 10. HEAT on Rooted+Chilled enemy melts Rooted cleanly during Thermal Shock!
	var s10 := t.mk_st(6, 5)
	s10.add_body(EWScenarios._make_vela(Vector2i(1, 2))); s10.add_body(EWScenarios._make_sol(Vector2i(1, 3)))
	var k10 := EWScenarios._make_knight("k10", Vector2i(3, 2), 7); k10.coating = EWTypes.Coating.OILED; k10.coating_rounds = 2; s10.add_body(k10)
	s10 = EWSim.simulate(s10, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 2)})["state"]
	s10 = EWSim.simulate(s10, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 2)})["state"]
	t.check(not s10.bodies["k10"].rooted and s10.bodies["k10"].brittle_rounds > 0,
		"Adv10(Heat Melts Root): HEAT during Thermal Shock cleared rooted=false while still applying Brittle!")

	# 11. preview_end_turn warns accurately about lethal Spawn-Block damage on 1-HP hero!
	var s11 := t.mk_st(6, 5); var k11 := EWScenarios._make_kael(Vector2i(3, 2)); k11.hp = 1
	s11.add_body(k11); s11.add_body(EWScenarios._make_knight("e11", Vector2i(5, 4), 7))
	EWScenarios._add_spawn_portal(s11, Vector2i(3, 2), "ARSONIST", "sp11", 1, 4)
	var pv11 := EWSim.preview_end_turn(s11)
	t.check(not pv11["state"].bodies.has("hero_kael") and pv11["state"].game_status == "DEFEAT",
		"Adv11(Preview Parity): preview_end_turn accurately predicts lethal Spawn-Block death!")

	# 12. Anti-AFK-Kite Check: Survival stages (aqueduct_trial & gale_altar) CANNOT be won by AFK end-turn spam!
	for surv_id in ["aqueduct_trial", "gale_altar"]:
		var st_afk := EWScenarios.build(surv_id)
		for _r in range(6):
			if st_afk.game_status != "PLAYING":
				break
			st_afk = EWSim.simulate(st_afk, {"type": "END_TURN"})["state"]
		t.check(st_afk.game_status == "DEFEAT",
			"Adv12(Anti-AFK): Survival stage %s defeats passive AFK play (%s)!" % [surv_id, st_afk.status_reason])

	# Adv13 (Round 3): BUILD_WALL clears SMOKE air layer; indestructible WALL on SpawnTelegraph spills instead of infinite loop
	var st_wall := t.mk_st(5, 5); st_wall.add_body(EWScenarios._make_kael(Vector2i(0, 0)))
	st_wall.add_body(EWMatter.create_enemy_from_def("TIMBER_WARDEN", "tw_adv13", Vector2i(2, 2)))
	EWScenarios._put_smoke(st_wall, Vector2i(1, 2), 3)
	var ibw := t.add_intent(st_wall, "tw_adv13", EWTypes.IntentKind.BUILD_WALL, EWTypes.Dir.W)
	ibw.target_pos = Vector2i(1, 2); st_wall.beat = EWTypes.Beat.PULSE
	var rw_cell: EWState.Cell = EWSim.simulate(st_wall, {"type": "ENEMY_EXEC"})["state"].cell_at(Vector2i(1, 2))
	t.check(rw_cell.terrain.kind == EWTypes.TerrainKind.WALL and rw_cell.air == null,
		"Adv13(BUILD_WALL): Building wood wall clears existing SMOKE cleanly")

	var st_sp := t.mk_st(6, 6); st_sp.add_body(EWScenarios._make_kael(Vector2i(0, 0)))
	EWScenarios._set_wall(st_sp, Vector2i(3, 3), EWTypes.TerrainMaterial.STONE, -1)
	EWScenarios._add_spawn_portal(st_sp, Vector2i(3, 3), "ARSONIST", "sp_adv13", 1, -1)
	var ctx_sp := EWSimCtx.new(); ctx_sp.state = st_sp; EWTurn.resolve_pending_spawns(ctx_sp)
	t.check(ctx_sp.state.bodies.has("sp_adv13") and ctx_sp.state.pending_spawns.is_empty(),
		"Adv13(SpawnSpill): Indestructible wall on spawn portal spills safely instead of infinite hold")

	# Adv14 (Round 3): All-PIT PIT_FALL rescue kills trapped hero cleanly rather than leaving body inside PIT
	var st_pit := t.mk_st(4, 4)
	for py in range(4):
		for px in range(4):
			EWScenarios._set_pit(st_pit, Vector2i(px, py))
	var kh_pit := EWScenarios._make_kael(Vector2i(1, 1)); st_pit.add_body(kh_pit)
	var ctx_pit := EWSimCtx.new(); ctx_pit.state = st_pit; EWKinetics.resolve_pit_fall(ctx_pit, kh_pit, Vector2i(1, 1))
	t.check(not ctx_pit.state.bodies.has("hero_kael") and ctx_pit.state.cell_at(Vector2i(1, 1)).body_id == "",
		"Adv14(PitRescue): Hero dies when zero safe non-PIT tiles exist across the board")

	# Adv15 (Round 3): RAIL_IMPULSE melee aborts after mid-cast caster death; Law Rewrite blocks stunned & enforces range 4
	var st_rail := t.mk_st(6, 6); var k_frag := EWScenarios._make_kael(Vector2i(2, 2), false, 1); k_frag.hp = 1
	st_rail.add_body(k_frag); st_rail.add_body(EWScenarios._make_arsonist("e_rail", Vector2i(3, 2), 4))
	EWScenarios._put_water(st_rail, Vector2i(2, 2), 1); EWScenarios._put_water(st_rail, Vector2i(3, 2), 1)
	var rr_after: EWState = EWSim.simulate(st_rail, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "RAIL_IMPULSE", "target": Vector2i(3, 2)})["state"]
	t.check(not rr_after.bodies.has("hero_kael") and rr_after.bodies["e_rail"].pos == Vector2i(3, 2),
		"Adv15(MidCastDeath): Dead Kael does not perform follow-up melee knockback")

	var st_lw := t.mk_st(7, 7); st_lw.sequence_rank = 6; st_lw.flux = 3
	var k_stun := EWScenarios._make_kael(Vector2i(0, 0)); k_stun.stunned = true; st_lw.add_body(k_stun)
	t.check(not EWSim.simulate(st_lw, {"type": "REWRITE_LAW", "body_id": "hero_kael", "law_kind": EWTypes.LawKind.CONDUCTIVE, "target": Vector2i(1, 0)})["valid"],
		"Adv15(LawStun): Stunned hero cannot cast REWRITE_LAW")
	k_stun.stunned = false
	var lw_unbounded := EWQueries.get_law_rewrite_valid_targets(st_lw, EWTypes.LawKind.CONDUCTIVE, "")
	t.check(lw_unbounded.size() == 15 and not lw_unbounded.has(Vector2i(6, 6)),
		"Adv15(LawRange): Empty caster_id still clamps REWRITE_LAW to living hero range 4")

	# Adv16 (Round 3): Catalysts disallow PIT; RESIN+WICK heated immunity drops; Serializer & Tutorial 0-Flux checks
	var st_cat := t.mk_st(5, 5); st_cat.add_body(EWScenarios._make_vela(Vector2i(1, 1))); EWScenarios._set_pit(st_cat, Vector2i(2, 1))
	t.check(not EWQueries.get_skill_valid_targets(st_cat, "hero_vela", "WATER_FLASK").has(Vector2i(2, 1)),
		"Adv16(PitFlask): WATER_FLASK/OIL_CASK exclude PIT tiles")

	var st_rw := t.mk_st(5, 5)
	var b_rw := EWMatter.create_hero_from_def("STORM_FORGER", Vector2i(2, 2), ["RESIN_MANTLE", "CINDER_WICK"])
	st_rw.add_body(b_rw)
	t.check(EWState.has_relic_immunity(b_rw, "SPARK"), "Adv16(RelicCombo): SPARK immune when cool")
	var ctx_rw := EWSimCtx.new(); ctx_rw.state = st_rw; EWMatter.apply_thermal(ctx_rw, Vector2i(2, 2), +1)
	t.check(b_rw.burning_rounds == 0 and b_rw.temp == 1 and not EWState.has_relic_immunity(b_rw, "SPARK"),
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
	t.check(not bool(val_bad["valid"]) and (val_bad["errors"] as Array).size() == 3,
		"Adv16(Serializer): Rejects air in WALL and surface/body in PIT")

	var st_tut4 := EWTutorial.build_lesson_state("tut_04_oil_wind")
	st_tut4 = EWSim.simulate(st_tut4, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 2)})["state"]
	st_tut4 = EWSim.simulate(st_tut4, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "GALE_SHIFT", "target": Vector2i(3, 2), "dir": EWTypes.Dir.E})["state"]
	st_tut4.flux = 0
	var p_tut4 := EWTutorial.evaluate_progress("tut_04_oil_wind", st_tut4, {}, 2)
	t.check(bool(p_tut4["stuck"]), "Adv16(TutFlux): Zero Flux on OIL_CASK step triggers stuck recovery hint")

	var camp_prev := EWCampaign.new()
	camp_prev.start_new(0)
	var nxt_p := camp_prev.get_next_stage_preview()
	t.check(String(nxt_p.get("stage_id", "")) == "oil_bridge_ambush" and int(nxt_p.get("next_rank", 0)) == 8,
		"Adv17(CampaignPreview): Exposes upcoming stage biome & objective before Relic draft")


static func test_v5_1_deep_mechanics_and_loop_fixes(t: EWTestCtx) -> void:
	# 1. CHANNEL_ARC discharges cleanly WITHOUT self-overload, double damage, or free AFK Flux; respects RESIN & LIGHTNING_PLATE!
	var st_ch := t.mk_st(6, 5); st_ch.flux = 0
	for x in [2, 3, 4]:
		EWScenarios._put_water(st_ch, Vector2i(x, 2))
	var hd := EWScenarios._make_hound("hd_arc", Vector2i(2, 2), 5); hd.spark = 1
	var kael_pl := EWScenarios._make_kael(Vector2i(3, 2), true)
	var vela_rs := EWScenarios._make_vela(Vector2i(4, 2)); vela_rs.relic_ids = ["RESIN_MANTLE"]
	var kn_ally := EWScenarios._make_knight("kn_arc", Vector2i(2, 3), 7); EWScenarios._put_water(st_ch, Vector2i(2, 3))
	st_ch.add_body(hd); st_ch.add_body(kael_pl); st_ch.add_body(vela_rs); st_ch.add_body(kn_ally)
	t.add_intent(st_ch, "hd_arc", EWTypes.IntentKind.CHANNEL_ARC, EWTypes.Dir.NONE, 2)
	st_ch.beat = EWTypes.Beat.PULSE
	var st_ch2: EWState = EWSim.simulate(st_ch, {"type": "ENEMY_EXEC"})["state"]
	t.check(st_ch2.bodies["hd_arc"].hp == 5 and st_ch2.bodies["hd_arc"].spark == 0,
		"Fix1(CHANNEL_ARC): Storm Hound did NOT self-overload or self-damage (hp=%d)" % st_ch2.bodies["hd_arc"].hp)
	t.check(st_ch2.bodies["hero_kael"].hp == 7 and st_ch2.flux == 1,
		"Fix1(CHANNEL_ARC): LIGHTNING_PLATE absorbed discharge unharmed & gained +1 Flux")
	t.check(st_ch2.bodies["hero_vela"].hp == 5 and st_ch2.bodies["hero_vela"].spark == 0,
		"Fix1(CHANNEL_ARC): RESIN_MANTLE fully blocked CHANNEL_ARC damage")
	t.check(st_ch2.bodies["kn_arc"].hp == 5,
		"Fix1(CHANNEL_ARC): Enemy ally took exact 2 pierce (not double 4!) (hp=%d)" % st_ch2.bodies["kn_arc"].hp)

	# 2. Atomic END_TURN == Stepped WORLD_PULSE -> ENEMY_EXEC -> ADVANCE_ROUND even with multi-beat Flux!
	var st_eq := t.mk_st(7, 5); st_eq.flux = 0
	EWScenarios._set_wood_bridge(st_eq, Vector2i(4, 2))
	st_eq.cell_at(Vector2i(4, 2)).terrain.durability = 1; st_eq.cell_at(Vector2i(4, 2)).terrain.burning_fuel = 1
	st_eq.add_body(EWScenarios._make_arsonist("e_br", Vector2i(4, 2), 4))
	st_eq.add_body(EWScenarios._make_kael(Vector2i(2, 2))); st_eq.add_body(EWScenarios._make_knight("e_keep", Vector2i(6, 4), 7))
	EWScenarios._add_spawn_portal(st_eq, Vector2i(2, 2), "ARSONIST", "sp_eq", 1, 4)
	var r_end := EWSim.simulate(st_eq, {"type": "END_TURN"})
	var s_step: EWState = EWSim.simulate(st_eq, {"type": "WORLD_PULSE"})["state"]
	s_step = EWSim.simulate(s_step, {"type": "ENEMY_EXEC"})["state"]
	s_step = EWSim.simulate(s_step, {"type": "ADVANCE_ROUND"})["state"]
	t.check(r_end["state"].flux == 2 and s_step.flux == 2 and r_end["state"].compute_hash() == s_step.compute_hash(),
		"Fix2(FSM Equivalence): Multi-beat Flux END_TURN matches stepped hash & flux=2 bit-exact!")

	# 3. Prop Death Payloads: HEAT directly detonates OIL_BARREL into oil+blaze+smoke; OVERLOAD shatters WATER_TANK!
	var st_ob := t.mk_st(6, 5)
	st_ob.add_body(EWScenarios._make_sol(Vector2i(1, 2))); st_ob.add_body(EWScenarios.make_prop("OIL_BARREL", "ob1", Vector2i(3, 2)))
	st_ob.add_body(EWScenarios._make_knight("e_ob", Vector2i(5, 4), 7))
	var st_ob2: EWState = EWSim.simulate(st_ob, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(3, 2)})["state"]
	var ob_c := st_ob2.cell_at(Vector2i(3, 2))
	var ob_blazing := ob_c.surface != null and ob_c.surface.substance == EWTypes.Substance.OIL and ob_c.surface.phase == 1 and ob_c.air != null
	t.check(not st_ob2.bodies.has("ob1") and ob_blazing,
		"Fix3(Oil Barrel): HEAT immediately detonated OIL_BARREL into Blaze + cross Oil + Smoke!")
	t.check(st_ob2.cell_at(Vector2i(4, 2)).surface != null and st_ob2.cell_at(Vector2i(4, 2)).surface.substance == EWTypes.Substance.OIL,
		"Fix3(Oil Barrel): Adjacent tile splashed with Oil on fiery detonation!")

	var st_wt := t.mk_st(6, 5); st_wt.add_body(EWScenarios._make_kael(Vector2i(1, 2)))
	var wt := EWScenarios.make_prop("WATER_TANK", "wt1", Vector2i(3, 2)); wt.spark = 1
	st_wt.add_body(wt); st_wt.add_body(EWScenarios._make_knight("e_wt", Vector2i(5, 4), 7))
	var st_wt2: EWState = EWSim.simulate(st_wt, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(3, 2)})["state"]
	var wt_surf := st_wt2.cell_at(Vector2i(3, 2)).surface
	t.check(not st_wt2.bodies.has("wt1") and wt_surf != null and wt_surf.substance == EWTypes.Substance.WATER,
		"Fix3(Water Tank): OVERLOAD destruction released WATER_TANK water cross!")

	# 4. Hero chilled_rounds clears after round cleanup (no permanent -2 MP lock!)
	var st_hc := t.mk_st(6, 5)
	st_hc.add_body(EWScenarios._make_vela(Vector2i(1, 2))); st_hc.add_body(EWScenarios._make_sol(Vector2i(2, 2)))
	st_hc.add_body(EWScenarios._make_knight("e_hc", Vector2i(5, 4), 7))
	st_hc = EWSim.simulate(st_hc, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(2, 2)})["state"]
	t.check(st_hc.bodies["hero_sol"].chilled_rounds == 1, "Fix4(Hero Chill): Sol chilled during Beat 2")
	st_hc = EWSim.simulate(st_hc, {"type": "END_TURN"})["state"]
	t.check(st_hc.bodies["hero_sol"].chilled_rounds == 0 and EWQueries.get_body_move_budget(st_hc.bodies["hero_sol"]) == 4,
		"Fix4(Hero Chill): Sol chilled_rounds cleared after round cleanup (no permanent -2 MP)!")

	# 5. Composable Thermal Shock on WET (Heated + WET + FROST -> BOTH Brittle AND Frozen!) + Frost through SMOKE + Frost on ICE!
	var st_tw := t.mk_st(6, 5); st_tw.add_body(EWScenarios._make_vela(Vector2i(1, 2)))
	var kt := EWScenarios._make_knight("k_tw", Vector2i(3, 2), 7); kt.temp = 1; kt.coating = EWTypes.Coating.WET; kt.coating_rounds = 2
	st_tw.add_body(kt); EWScenarios._put_smoke(st_tw, Vector2i(3, 2), 3)
	var st_tw2: EWState = EWSim.simulate(st_tw, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 2)})["state"]
	t.check(st_tw2.bodies["k_tw"].brittle_rounds > 0 and st_tw2.bodies["k_tw"].frozen and st_tw2.cell_at(Vector2i(3, 2)).air == null,
		"Fix5(Thermal Shock WET & Smoke): Frost through Smoke condensed Wax AND triggered Thermal Shock + Living Ice Sculpture!")

	var st_fi := t.mk_st(6, 5); st_fi.add_body(EWScenarios._make_vela(Vector2i(1, 2))); EWScenarios._put_ice(st_fi, Vector2i(3, 2))
	st_fi.add_body(EWScenarios._make_knight("k_fi", Vector2i(3, 2), 7))
	var st_fi2: EWState = EWSim.simulate(st_fi, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 2)})["state"]
	t.check(st_fi2.bodies["k_fi"].frozen, "Fix5(Frost-on-Ice): Casting Frost on enemy standing on ICE freezes them directly!")

	# 6. Dual-ANCHORED metallic props don't swallow ARC_LANCE conductive network
	var st_an := t.mk_st(6, 5); st_an.add_body(EWScenarios._make_kael(Vector2i(1, 2)))
	var p1 := EWScenarios.make_prop("IRON_PILLAR", "p_an1", Vector2i(2, 2)); p1.spark = 1
	var p2 := EWScenarios.make_prop("IRON_PILLAR", "p_an2", Vector2i(4, 2))
	EWScenarios._put_water(st_an, Vector2i(3, 2)); st_an.add_body(p1); st_an.add_body(p2)
	st_an.add_body(EWScenarios._make_knight("e_an", Vector2i(5, 4), 7))
	var st_an2: EWState = EWSim.simulate(st_an, {"type": "SKILL", "body_id": "hero_kael", "skill_id": "ARC_LANCE", "target": Vector2i(4, 2)})["state"]
	t.check(st_an2.bodies["p_an1"].hp == 1 and st_an2.bodies["p_an2"].hp == 1,
		"Fix6(Dual Anchored): ARC_LANCE on anchored metal pillar triggered Overload instead of fizzling Magnet Snap!")

	# 7. Downhill water extinguishes burning & Wooden High Ground collapses with piercing Drop Slam + Barrel collision leaves zero orphan body_id!
	var st_dw := t.mk_st(6, 5); EWScenarios._set_high(st_dw, Vector2i(2, 2)); EWScenarios._put_water(st_dw, Vector2i(2, 2))
	EWScenarios._set_wall(st_dw, Vector2i(2, 1))
	var kb_dw := EWScenarios._make_knight("k_dw", Vector2i(3, 2), 7); kb_dw.burning_rounds = 2; st_dw.add_body(kb_dw)
	EWScenarios._set_high(st_dw, Vector2i(1, 3), EWTypes.TerrainMaterial.WOOD)
	st_dw.add_body(EWScenarios._make_knight("k_wh", Vector2i(1, 3), 7))
	st_dw.cell_at(Vector2i(1, 3)).terrain.durability = 1; st_dw.cell_at(Vector2i(1, 3)).terrain.burning_fuel = 1
	st_dw.add_body(EWScenarios._make_kael(Vector2i(0, 0)))
	var st_dw2: EWState = EWSim.simulate(st_dw, {"type": "WORLD_PULSE"})["state"]
	t.check(st_dw2.bodies["k_dw"].burning_rounds == 0 and EWState.get_effective_coating(st_dw2.bodies["k_dw"]) == EWTypes.Coating.WET,
		"Fix7(Downhill Water): Flowing water extinguished burning unit cleanly!")
	t.check(st_dw2.cell_at(Vector2i(1, 3)).terrain.elevation == 1 and st_dw2.bodies["k_wh"].hp == 5,
		"Fix7(Wood High Ground): Burning wooden high ground collapsed & dealt 1 burn + 1 piercing Drop Slam to 2-Armor Knight (7->5)!")
	var st_bc := t.mk_st(6, 5); st_bc.add_body(EWScenarios._make_sol(Vector2i(1, 2)))
	st_bc.add_body(EWScenarios._make_arsonist("a_bc", Vector2i(2, 2), 4)); st_bc.add_body(EWScenarios.make_prop("OIL_BARREL", "ob_bc", Vector2i(3, 2)))
	var st_bc2: EWState = EWSim.simulate(st_bc, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(2, 2)})["state"]
	t.check_invariants(st_bc2, "Fix7(BarrelCollision)")
	t.check(not st_bc2.bodies.has("ob_bc") and st_bc2.cell_at(Vector2i(4, 2)).body_id == "",
		"Fix7(BarrelCollision): Shattered blocker Oil Barrel leaves zero ghost body_id on grid!")

	# 8. Tutorial Firebomb rel_offset targets promised tile, NOT Arsonist's own tile!
	var tut2 := EWTutorial.build_lesson_state("tut_02_beats")
	var arson_prev := {}
	for it_t2 in tut2.intents:
		if it_t2.enemy_id == "e_arson":
			arson_prev = EWQueries.compute_intent_preview(tut2, it_t2)
	t.check(not arson_prev.is_empty() and arson_prev["tiles"].has(Vector2i(2, 2)),
		"Fix8(Tutorial Firebomb): Tutorial 2 e_arson targets (2,2) as described, not itself!")

	# 9. Campaign Relic Claim now heals +2 HP (revive 3) & Boss Magnet Pull preview is exposed honestly!
	var c_rel := EWCampaign.new(); var cs_a := c_rel.start_new(0); cs_a.bodies["hero_vela"].hp = 2
	var cs_b := c_rel.advance_after_victory(cs_a, "GLACIER_GREAVES", "hero_vela")
	t.check(cs_b.bodies["hero_vela"].hp == 4 and cs_b.bodies["hero_vela"].relic_ids.has("GLACIER_GREAVES"),
		"Fix9(Campaign Relic): Claiming Relic healed Vela +2 HP (2->4) & equipped Relic!")
	var st_boss := EWScenarios.build("boss_furnace"); st_boss.move_body_coord(st_boss.bodies["hero_kael"], Vector2i(1, 5))
	var boss_prev := {}
	for it_b in st_boss.intents:
		if it_b.kind == EWTypes.IntentKind.BOSS_MAGNET_SLAM:
			boss_prev = EWQueries.compute_intent_preview(st_boss, it_b)
	t.check((boss_prev.get("pull_targets", []) as Array).size() >= 1,
		"Fix9(Boss Preview): BOSS_MAGNET_SLAM exposes axial metallic pull_targets honestly!")


static func test_dual_core_audit_upgrades(t: EWTestCtx) -> void:
	# 1. aqueduct_trial canonical sequence_rank matches [遠征·序9] label
	var aq := EWScenarios.build("aqueduct_trial")
	t.check(aq.sequence_rank == 9, "Audit1(Rank): aqueduct_trial starts at sequence_rank=9 matching UI tag")

	# 2. compute_hash() hashes full wave_schedule contents, not merely array length
	var ha := t.mk_st(5, 5); var hb := t.mk_st(5, 5)
	ha.wave_schedule = [{"round": 2, "spawns": [{"pos": Vector2i(1, 1), "archetype": "ARSONIST", "id": "a", "hp": 4}]}]
	hb.wave_schedule = [{"round": 2, "spawns": [{"pos": Vector2i(3, 3), "archetype": "SNIPER", "id": "b", "hp": 4}]}]
	t.check(ha.compute_hash() != hb.compute_hash(), "Audit2(Hash): compute_hash() distinguishes differing wave_schedule contents")

	# 3. Shattered blighted ice releases vapor with vapor_lifespan (not smoke_lifespan)
	var sv := t.mk_st(6, 5); sv.config.vapor_lifespan = 5; sv.config.smoke_lifespan = 1
	EWScenarios._put_ice(sv, Vector2i(2, 2))
	sv.cell_at(Vector2i(2, 2)).surface.blight = 1
	sv.add_body(EWScenarios._make_sol(Vector2i(1, 2)))
	sv.add_body(EWScenarios._make_knight("e_keep", Vector2i(5, 4), 7))
	var sv2: EWState = EWSim.simulate(sv, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(2, 2)})["state"]
	var v_air := sv2.cell_at(Vector2i(4, 2)).air
	t.check(v_air != null and v_air.kind == EWTypes.AirKind.VAPOR and v_air.lifespan == 5,
		"Audit3(VaporLifespan): Blighted shard wave vapor uses vapor_lifespan (5), not smoke_lifespan (1)")

	# 4. Dry FROST lays 1-pulse Thin Ice allowing immediate heavy-unit slide shove!
	var sf := t.mk_st(7, 5)
	sf.add_body(EWScenarios._make_vela(Vector2i(1, 2)))
	sf.add_body(EWScenarios._make_sol(Vector2i(2, 2)))
	sf.add_body(EWScenarios._make_knight("k_ice", Vector2i(3, 2), 7))
	var rf := EWSim.simulate(sf, {"type": "SKILL", "body_id": "hero_vela", "skill_id": "RIME_SNAP", "target": Vector2i(3, 2)})
	var sf_surf := (rf["state"] as EWState).cell_at(Vector2i(3, 2)).surface
	t.check(sf_surf != null and EWState.is_sealed_surface(sf_surf) and sf_surf.ice_decay_pulses == 1,
		"Audit4(ThinFrost): Dry RIME_SNAP creates 1-pulse thin ICE beneath target")
	var sf2: EWState = EWSim.simulate(rf["state"], {"type": "SKILL", "body_id": "hero_sol", "skill_id": "SHOVE", "target": Vector2i(3, 2)})["state"]
	t.check(sf2.bodies["k_ice"].pos.x > 3, "Audit4(ThinFrost): Heavy knight immediately slides when shoved off thin ICE!")

	# 5. Multi-axis Resonance Chain awards +2 Flux total on 2+ distinct enemy reaction axes in Beat 2
	var sr := EWScenarios.build("puzzle_flashover")
	sr.flux = 0
	var rr := EWSim.simulate(sr, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "CINDER_SURGE", "target": Vector2i(5, 3)})
	t.check(int(rr["flux_earned"]) == 2 and (rr["resonance_axes"] as Array).size() >= 2,
		"Audit5(Resonance): Flashover + Pit Kill chains 2 axes and grants +2 Resonance Flux (got %d)" % int(rr["flux_earned"]))
	t.check(String(rr["chain_summary"]).contains("共鳴"), "Audit5(Resonance): chain_summary highlights multi-axis resonance")

	# 6. Orthogonal conductive edges & read-only AI origin_override preview
	var se := t.mk_st(6, 5)
	EWScenarios._put_water(se, Vector2i(1, 2)); EWScenarios._put_water(se, Vector2i(2, 2))
	EWScenarios._put_water(se, Vector2i(2, 3)); EWScenarios._set_wall(se, Vector2i(1, 3))
	var edges := EWQueries.collect_conductive_edges(se, Vector2i(1, 2), 4)
	var all_ortho := edges.size() == 2
	for pair: Array in edges:
		if EWTypes.manhattan(pair[0] as Vector2i, pair[1] as Vector2i) != 1:
			all_ortho = false
	t.check(all_ortho, "Audit6(ArcEdges): collect_conductive_edges emits strictly orthogonal BFS edges")

	var h_before := aq.compute_hash()
	var it0: EWState.EnemyIntent = aq.intents[0]
	var orig_p: Vector2i = (aq.bodies[it0.enemy_id] as EWState.BodyEntity).pos
	var virt_prev := EWQueries.compute_intent_preview(aq, it0, Vector2i(0, 0))
	t.check(virt_prev.has("active") and aq.bodies[it0.enemy_id].pos == orig_p and aq.compute_hash() == h_before,
		"Audit7(ReadOnlyAI): compute_intent_preview(origin_override) leaves state hash untouched")

	# 7. Pure semantic domain event fields (zero sfx_key leak in core; EWTimeline resolves SFX)
	var sc := t.mk_st(6, 5); sc.flux = 2
	sc.add_body(EWScenarios._make_sol(Vector2i(1, 2)))
	sc.add_body(EWScenarios._make_knight("e_c", Vector2i(5, 4), 7))
	var rc := EWSim.simulate(sc, {"type": "SKILL", "body_id": "hero_sol", "skill_id": "OIL_CASK", "target": Vector2i(2, 2), "dir": EWTypes.Dir.E})
	var has_oil_sub := false
	for ev: Dictionary in rc["events"]:
		if String(ev.get("type", "")) == "SURFACE" and String(ev.get("substance", "")) == "OIL" and String(ev.get("element", "")) == EWEvents.ELEM_OIL:
			has_oil_sub = not ev.has("sfx_key") and String(EWTimeline.resolve_sfx_spec(ev)["id"]) == "water"
	t.check(has_oil_sub and EWEvents.validate_events(rc["events"]).is_empty(),
		"Audit8(SemanticEvents): OIL_CASK SURFACE emits element=OIL (zero sfx_key leak) and EWTimeline resolves SFX")

	# 8. Pure headless core contract: semantic visual_key / style_key / op_kind and ZERO Color objects in EWTypes
	var keys_ok := true
	for reg: Dictionary in [EWTypes.HEROES, EWTypes.ENEMIES, EWTypes.PROPS, EWTypes.SKILLS]:
		for rk in reg.keys():
			var entry: Dictionary = reg[rk]
			if String(entry.get("visual_key", "")) == "":
				keys_ok = false
	for sk_k in EWTypes.SKILLS.keys():
		var sk_d: Dictionary = EWTypes.SKILLS[sk_k]
		if sk_d.has("color") or String(sk_d.get("style_key", "")) == "" or String(sk_d.get("op_kind", "")) == "":
			keys_ok = false
	t.check(keys_ok, "Audit9(HeadlessTypes): all EWTypes defs expose visual_key and SKILLS have op_kind/style_key without Color")

	# 9. Beat 4 stepped enemy execution matches atomic ENEMY_EXEC bit-exactly (hash & event count)
	var pulse_res := EWSim.simulate(aq, {"type": "WORLD_PULSE"})
	var pulse_st: EWState = pulse_res["state"]
	var atomic_exec := EWSim.simulate(pulse_st, {"type": "ENEMY_EXEC"})
	var stepped_exec := EWSim.simulate_stepped_enemy_exec(pulse_st)
	var s_steps: Array = stepped_exec.get("steps", [])
	var order_mono := true
	var prev_ord := -1
	for st_item in s_steps:
		var ord_v: int = int((st_item as Dictionary).get("order", -1))
		if ord_v < prev_ord:
			order_mono = false
		prev_ord = ord_v
	t.check(
		bool(stepped_exec["valid"]) and
		(stepped_exec["state"] as EWState).compute_hash() == (atomic_exec["state"] as EWState).compute_hash() and
		(stepped_exec["events"] as Array).size() == (atomic_exec["events"] as Array).size() and
		not s_steps.is_empty() and order_mono,
		"Audit10(SteppedBeat4): simulate_stepped_enemy_exec matches ENEMY_EXEC hash/events bit-exactly with ordered steps"
	)
