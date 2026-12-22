class_name EWTestTier3Hygiene
extends RefCounted

## Tier 3.7: Characterization & Architecture Hygiene Tests
## Locks down BFS queries, 3D diorama batching/terrain builders, dual-theme variations,
## EWSettings clamping/persistence, and EWStorage edge paths before & after refactoring.


static func get_test_names() -> Array[String]:
	return [
		"test_queries_bfs_characterization",
		"test_state_remove_body_and_prepare_playtest",
		"test_bot_reaction_family_summary",
		"test_diorama_mesh_batcher_and_sigs",
		"test_diorama_terrain_builder_headless",
		"test_diorama_stage_rigs_fx_and_visual_pack",
		"test_theme_dual_mode_and_ivory_parity",
		"test_settings_clamping_and_timings",
		"test_storage_io_edge_paths",
		"test_board_fx_timeline_and_schematic_projection",
		"test_motion_springs_curves_and_causal_sync",
	]


static func test_queries_bfs_characterization(t: EWTestCtx) -> void:
	var st := t.mk_st(7, 5)
	for x in range(1, 6):
		EWScenarios.put_water(st, Vector2i(x, 2))
	EWScenarios.put_water(st, Vector2i(3, 1))
	EWScenarios.put_water(st, Vector2i(3, 3))

	var net_all := EWQueries.collect_conductive_network(st, Vector2i(1, 2), 4)
	t.check(net_all.size() == 7 and net_all[0] == Vector2i(1, 2) and net_all.has(Vector2i(5, 2)),
		"BFS: conductive network collects 7 connected water tiles within max_dist=4")
	var net_short := EWQueries.collect_conductive_network(st, Vector2i(1, 2), 2)
	t.check(net_short.size() == 3 and net_short.has(Vector2i(3, 2)) and not net_short.has(Vector2i(4, 2)),
		"BFS: conductive network honors max_dist=2 boundary")
	var edges := EWQueries.collect_conductive_edges(st, Vector2i(1, 2), 4)
	t.check(edges.size() == net_all.size() - 1,
		"BFS: conductive edges form spanning tree with N-1 edges")
	var all_ortho := true
	for e in edges:
		if EWTypes.manhattan(e[0] as Vector2i, e[1] as Vector2i) != 1:
			all_ortho = false
	t.check(all_ortho, "BFS: every conductive edge is strictly orthogonal (manhattan == 1)")
	t.check(EWQueries.collect_conductive_network(st, Vector2i(0, 0), 4).is_empty(),
		"BFS: dry origin yields empty conductive network")
	t.check(EWQueries.collect_conductive_network(st, Vector2i(-1, 0), 4).is_empty(),
		"BFS: out-of-bounds origin yields empty conductive network")

	for x in range(1, 5):
		EWScenarios.put_smoke(st, Vector2i(x, 4), 2)
	var smk := EWQueries.collect_smoke_network(st, Vector2i(1, 4), 2)
	t.check(smk.size() == 3 and smk.has(Vector2i(3, 4)) and not smk.has(Vector2i(4, 4)),
		"BFS: smoke network honors max_dist=2 boundary")
	t.check(EWQueries.collect_smoke_network(st, Vector2i(0, 0), 4).is_empty(),
		"BFS: clear air origin yields empty smoke network")


static func test_state_remove_body_and_prepare_playtest(t: EWTestCtx) -> void:
	var st := t.mk_st(6, 5)
	var k := EWScenarios.make_kael(Vector2i(1, 2))
	var e := EWScenarios.make_knight("e1", Vector2i(4, 2), 7)
	st.add_body(k)
	st.add_body(e)
	st.remove_body("e1")
	t.check(e.hp == 0 and not st.bodies.has("e1") and st.cell_at(Vector2i(4, 2)).body_id == "",
		"RemovalHygiene: EWState.remove_body() zeroes hp and clears grid cell atomically")
	st.remove_body("nonexistent_id")
	t.check(st.bodies.has(k.id), "RemovalHygiene: removing unknown body_id is a safe no-op")

	var custom := t.mk_st(6, 5)
	custom.round = 4
	custom.beat = EWTypes.Beat.PULSE
	custom.game_status = "DEFEAT"
	custom.add_body(EWScenarios.make_kael(Vector2i(1, 2)))
	custom.add_body(EWScenarios.make_knight("e_pt", Vector2i(3, 2), 7))
	var h_orig := custom.compute_hash()
	var pt := EWSim.prepare_playtest_state(custom, false)
	t.check(custom.compute_hash() == h_orig and custom.round == 4 and custom.intents.is_empty(),
		"PlaytestPrep: prepare_playtest_state() never mutates input EWState")
	t.check(pt.game_status == "PLAYING" and pt.round == 1 and pt.beat == EWTypes.Beat.PLAYER and not pt.intents.is_empty(),
		"PlaytestPrep: prepare_playtest_state() normalizes beat/round and generates deterministic telegraphs")
	var pt2 := EWSim.prepare_playtest_state(custom, true)
	t.check(pt.compute_hash() == pt2.compute_hash(),
		"PlaytestPrep: prepare_playtest_state() is 100% deterministic")


static func test_bot_reaction_family_summary(t: EWTestCtx) -> void:
	var empty_s := EWBot.summarize_reaction_families({})
	t.check(int(empty_s["distinct_families"]) == 0 and String(empty_s["dominant_family"]) == "NONE" and is_equal_approx(float(empty_s["dominant_pct"]), 0.0),
		"BotSummary: empty reaction dict yields 0 axes, NONE, 0.0%")
	var s := EWBot.summarize_reaction_families({"OVERLOAD": 3, "FLASHOVER_FIRE": 7})
	t.check(int(s["distinct_families"]) == 2 and String(s["dominant_family"]) == "FLASHOVER_FIRE" and is_equal_approx(float(s["dominant_pct"]), 70.0),
		"BotSummary: calculates distinct axes, dominant family, and rounded dominance pct accurately")


static func test_diorama_mesh_batcher_and_sigs(t: EWTestCtx) -> void:
	var root := Node3D.new()
	var shared_mat := StandardMaterial3D.new()
	var solo_mat := StandardMaterial3D.new()
	var anim_mat := ShaderMaterial.new()
	anim_mat.shader = load("res://shaders/paper_cardstock_3d.gdshader") as Shader
	anim_mat.set_shader_parameter("banner_sway", 0.12)

	for i in range(3):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.5, 0.5, 0.5)
		mi.mesh = bm
		mi.material_override = shared_mat
		mi.position = Vector3(float(i), 0.0, 0.0)
		root.add_child(mi)

	var keep_nobatch := MeshInstance3D.new()
	keep_nobatch.mesh = BoxMesh.new()
	keep_nobatch.material_override = shared_mat
	keep_nobatch.set_meta("no_batch", true)
	root.add_child(keep_nobatch)

	var keep_solo := MeshInstance3D.new()
	keep_solo.mesh = BoxMesh.new()
	keep_solo.material_override = solo_mat
	root.add_child(keep_solo)

	var keep_anim := MeshInstance3D.new()
	keep_anim.mesh = QuadMesh.new()
	keep_anim.material_override = anim_mat
	root.add_child(keep_anim)

	EWDioramaMeshBatcher.batch_static_children(root)
	# 3 batched -> 1 merged + 1 no_batch + 1 solo + 1 anim = 4 children
	t.check(root.get_child_count() == 4,
		"Batcher: merges 3 identical-material static siblings into 1 batch while keeping special nodes (%d)" % root.get_child_count())
	var found_batch := false
	for ch in root.get_children():
		if ch.name.begins_with("Batch_") and ch is MeshInstance3D:
			var bmi := ch as MeshInstance3D
			found_batch = bmi.mesh != null and bmi.mesh.get_surface_count() == 1 and bmi.material_override == shared_mat
	t.check(found_batch, "Batcher: merged batch node retains shared Material and valid ArrayMesh")
	root.free()

	var st := EWScenarios.build("aqueduct_trial")
	var t_sig0 := EWDioramaMeshBatcher.compute_terrain_sig(st)
	var s_sig0 := EWDioramaMeshBatcher.compute_surface_air_sig(st)
	var st2 := st.clone()
	st2.cell_at(Vector2i(0, 0)).terrain.elevation = 2
	t.check(EWDioramaMeshBatcher.compute_terrain_sig(st2) != t_sig0,
		"Batcher: compute_terrain_sig changes when tile elevation changes")
	var st3 := st.clone()
	st3.wind = EWTypes.Dir.N if st3.wind != EWTypes.Dir.N else EWTypes.Dir.S
	t.check(EWDioramaMeshBatcher.compute_surface_air_sig(st3) != s_sig0,
		"Batcher: compute_surface_air_sig changes when wind changes")

	var fr := EWPresentationFrame.new()
	fr.state = st
	fr.active_mode = "IDLE"
	var tac0 := EWDioramaMeshBatcher.compute_tactical_sig(fr)
	fr.active_mode = "MOVE"
	t.check(EWDioramaMeshBatcher.compute_tactical_sig(fr) != tac0,
		"Batcher: compute_tactical_sig changes when active_mode changes")


static func test_diorama_terrain_builder_headless(t: EWTestCtx) -> void:
	var tb := EWDioramaTerrainBuilder.new()
	var pack := EWVisualPack.create_papercraft()

	for amb: int in [EWTypes.AmbientTemp.TEMPERATE, EWTypes.AmbientTemp.FROST, EWTypes.AmbientTemp.ARID]:
		var pal := EWDioramaTerrainBuilder.biome_palette(amb)
		t.check(pal.has("stone") and pal.has("wood") and pal.has("metal") and pal.has("gold") and pal.has("pit"),
			"TerrainBuilder: biome_palette(%d) provides full color keys" % amb)

	for sc_id: String in ["aqueduct_trial", "oil_bridge_ambush", "gale_altar", "boss_furnace"]:
		var st := EWScenarios.build(sc_id)
		var t_root := Node3D.new()
		var s_root := Node3D.new()
		var a_root := Node3D.new()
		var tac_root := Node3D.new()
		tb.rebuild_terrain(t_root, st, pack)
		tb.rebuild_surfaces_and_air(s_root, a_root, st, pack)
		var fr := EWPresentationFrame.new()
		fr.state = st
		for it in st.intents:
			fr.intent_now.append(EWQueries.compute_intent_preview(st, it))
		tb.rebuild_tactical_inlays(tac_root, fr)
		t.check(t_root.get_child_count() > 0,
			"TerrainBuilder: rebuild_terrain(%s) populates batched 3D terrain (%d nodes)" % [sc_id, t_root.get_child_count()])
		t.check(tac_root.get_child_count() > 0,
			"TerrainBuilder: rebuild_tactical_inlays(%s) populates intent telegraphs" % sc_id)
		var box := EWDioramaTerrainBuilder.tile_aabb(Vector2i(0, 0), st.cell_at(Vector2i(0, 0)))
		t.check(box.size.x > 0.5 and box.size.y > 0.1 and box.size.z > 0.5,
			"TerrainBuilder: tile_aabb(%s) returns non-degenerate picking box" % sc_id)
		t_root.free()
		s_root.free()
		a_root.free()
		tac_root.free()


static func test_diorama_stage_rigs_fx_and_visual_pack(t: EWTestCtx) -> void:
	var pack := EWVisualPack.create_papercraft()
	t.check(pack.pack_id == "papercraft_diorama" and pack.get_loaded_count() > 0,
		"VisualPack: papercraft pack loads manifest textures (%d)" % pack.get_loaded_count())
	var wf := EWVisualPack.create_wireframe()
	t.check(wf.minimal_mode and wf.get_unit_texture("nonexistent.key") == null,
		"VisualPack: wireframe pack sets minimal_mode and returns null on missing key")

	# Procedural 3D prop fallbacks & boss/hero unit rigs (with null pack to force 3D procedural builds)
	var st_boss := EWScenarios.build("boss_furnace")
	var fr := EWPresentationFrame.new()
	fr.state = st_boss
	fr.selected_hero_id = "hero_kael"
	for prop_k: String in ["CONDUIT", "ICE_BLOCK", "IRON_SPIKE", "OIL_BARREL"]:
		var pb := EWMatter.create_prop_from_def(prop_k, "p_" + prop_k.to_lower(), Vector2i(1, 1))
		var rig := EWDioramaUnitRig.new()
		rig.setup(pb, null, false)
		rig.sync_from_state(pb, st_boss, fr, null, null, -0.5)
		rig.tick_motion(0.05, 0.2)
		t.check(rig.proc_model_root != null and rig.proc_model_root.get_child_count() > 0,
			"DioramaRig: procedural fallback %s builds 3D children" % prop_k)
		rig.free()

	var boss_b: EWState.BodyEntity = st_boss.bodies["boss_furnace"]
	var brig := EWDioramaUnitRig.new()
	brig.setup(boss_b, pack, false)
	brig.sync_from_state(boss_b, st_boss, fr, pack, null, -0.5)
	brig.tick_motion(0.05, 0.2)
	t.check(brig.boss_ring_node != null and brig.boss_ring_node.visible,
		"DioramaRig: Boss rig creates magnetic rings visible on odd round")
	st_boss.round = 2
	brig.sync_from_state(boss_b, st_boss, fr, pack, null, -0.5)
	t.check(not brig.boss_ring_node.visible, "DioramaRig: Boss magnetic rings hide on even Vent round")
	brig.free()

	# EWDioramaFX3D timeline playback, tick & clear
	var fx3 := EWDioramaFX3D.new()
	fx3._ready()
	fx3.set_board_bounds(8, 8)
	var tl := EWTimeline.compile([
		{"type": "OVERLOAD", "pos": Vector2i(3, 3), "edges": [[Vector2i(3, 3), Vector2i(4, 3)]], "element": EWEvents.ELEM_SPARK},
		{"type": "FLASHOVER", "pos": Vector2i(4, 3), "tiles": [Vector2i(4, 3)], "element": EWEvents.ELEM_FIRE},
		{"type": "DEATH", "pos": Vector2i(4, 3), "element": EWEvents.ELEM_KINETIC},
	])
	fx3.play_timeline(st_boss, tl)
	fx3.tick(0.05, st_boss.ambient_temp, st_boss.wind)
	t.check(fx3._bolts_root.get_child_count() >= 1 and fx3._rings_root.get_child_count() >= 2,
		"DioramaFX3D: play_timeline spawns 3D bolt & shockwave ring nodes")
	fx3.clear()
	fx3.free()

	# EWDioramaStage headless lifecycle across all 3 biomes + boss astrolabe
	var stage := EWDioramaStage.new()
	stage._ready()
	for sc_id: String in ["aqueduct_trial", "gale_altar", "boss_furnace"]:
		var st := EWScenarios.build(sc_id)
		var f := EWPresentationFrame.new()
		f.state = st
		f.hovered_tile = Vector2i(2, 2)
		stage.set_viewport_metrics(Vector2(1600, 900), Rect2(200, 60, 1200, 760))
		stage.set_camera_orbit(15.0, 0.9)
		stage.set_camera_pitch(6.0)
		stage.set_camera_pan(Vector2(0.5, -0.3))
		stage.set_focus_tile(Vector2i(3, 3))
		stage.sync_frame(0.016, f, pack, null)
		t.check(stage.terrain_root.get_child_count() > 0 and stage.desk_root.get_child_count() > 0,
			"DioramaStage: sync_frame(%s) builds terrain & sanctuary backdrop cleanly" % sc_id)
	t.check(stage._astrolabe_rings.size() == 3, "DioramaStage: boss_furnace spawns 3 rotating astrolabe rings")
	stage.free()


static func test_theme_dual_mode_and_ivory_parity(t: EWTestCtx) -> void:
	var font := EWTheme.create_ui_font()
	var req_panels: Array[String] = [
		"PanelStrip", "PanelRibbon", "PanelFloat", "PanelDock", "PanelModal",
		"PanelModalInfo", "PanelModalSuccess", "PanelCoach", "PanelBanner",
		"PanelTarotCard", "PanelTarotSelected",
	]
	var req_buttons: Array[String] = [
		"ButtonEndTurn", "ButtonSequence", "ButtonGhost", "ButtonHeroCard",
		"ButtonHeroCardActive", "ButtonTutorialGlow", "ButtonActive",
		"ButtonCard", "ButtonCardFeatured",
	]
	var req_labels: Array[String] = ["LabelSection", "LabelMuted", "LabelHeading", "LabelSubheading"]

	var prev_mode := EWTheme.active_mode
	for mode_i: int in [EWTheme.Mode.ATELIER_LIGHT, EWTheme.Mode.BLUEPRINT_DARK]:
		var th := EWTheme.build_theme(font, mode_i)
		var ok_p := true
		for pn in req_panels:
			if th.get_stylebox("panel", pn) == null:
				ok_p = false
		var ok_b := true
		for bn in req_buttons:
			if th.get_stylebox("normal", bn) == null:
				ok_b = false
		var ok_l := true
		for ln in req_labels:
			if th.get_font_size("font_size", ln) <= 0:
				ok_l = false
		t.check(ok_p and ok_b and ok_l,
			"Theme: mode %d registers all Panel/Button/Label variations cleanly" % mode_i)

	var iv_th := EWTheme.build_ivory_modal_theme(font)
	t.check(iv_th.get_stylebox("panel", "PanelTarotCard") != null and iv_th.get_stylebox("normal", "ButtonEndTurn") != null,
		"Theme: build_ivory_modal_theme provides Tarot & EndTurn styles")
	t.check(EWTheme.bb("gold", "X").begins_with("[color=#") and EWTheme.ivory_bb("gold", "X").begins_with("[color=#"),
		"Theme: bb() and ivory_bb() emit valid BBCode color tags")
	EWTheme.active_mode = prev_mode


static func test_settings_clamping_and_timings(t: EWTestCtx) -> void:
	var s := EWSettings.new()
	s.anim_speed = 1.0
	var d1 := s.get_beat_delay_sec()
	s.anim_speed = 3.5
	var d2 := s.get_beat_delay_sec()
	t.check(d2 < d1 and d2 >= 0.12 and s.get_banner_duration_sec() >= 0.5,
		"Settings: anim_speed scales beat delay and banner duration within safe bounds")
	s.anim_speed = 0.0
	t.check(s.get_beat_delay_sec() <= 0.9 and s.get_banner_duration_sec() <= 2.2,
		"Settings: zero anim_speed safely clamps without division by zero")
	s.locale = "en"
	s.board_skin = "schematic_2d"
	s.audio_muted = true
	var tmp_cfg := "user://_unit_test_settings.cfg"
	s.save_to_disk(tmp_cfg, true)
	var s2 := EWSettings.new()
	s2.load_from_disk(tmp_cfg)
	t.check(s2.locale == "en" and s2.board_skin == "schematic_2d" and s2.audio_muted,
		"Settings: EWStorage ConfigFile roundtrip persists preferences cleanly")
	EWStorage.save_config_dict(tmp_cfg, EWSettings.CONFIG_SCHEMA, {
		"ui_scale": 9.9, "audio_volume": -5.0, "anim_speed": 99.0, "locale": "xx_BAD", "board_skin": "bad_skin", "stretch_aspect": "weird"
	}, true)
	s2.load_from_disk(tmp_cfg)
	t.check(
		is_equal_approx(s2.ui_scale, 1.25) and is_equal_approx(s2.audio_volume, 0.0) and is_equal_approx(s2.anim_speed, 5.0)
		and s2.locale == "zh_TW" and s2.board_skin == "diorama_3d" and s2.stretch_aspect == "expand",
		"Settings: load_from_disk clamps out-of-range floats and sanitizes invalid enums"
	)
	EWStorage.remove_file(tmp_cfg)
	s.reset_defaults()
	t.check(s.locale == "zh_TW" and s.board_skin == "diorama_3d" and not s.audio_muted and s.stretch_aspect == "expand",
		"Settings: reset_defaults restores canonical defaults")


static func test_storage_io_edge_paths(t: EWTestCtx) -> void:
	var missing := EWStorage.read_json_file("user://_nonexistent_hygiene_check_999.json")
	t.check(not bool(missing.get("ok", true)), "Storage: read_json_file rejects missing file cleanly")
	var tmp_p := "user://_unit_test_hygiene_io.json"
	var wr := EWStorage.write_json_file(tmp_p, {"alpha": 42, "tag": "ok"})
	t.check(bool(wr.get("ok", false)), "Storage: write_json_file writes object")
	var rd := EWStorage.read_json_file(tmp_p)
	t.check(bool(rd.get("ok", false)) and int((rd["data"] as Dictionary).get("alpha", 0)) == 42,
		"Storage: read_json_file roundtrips written object")
	t.check(EWStorage.remove_file(tmp_p) == OK and EWStorage.remove_file(tmp_p) == ERR_FILE_NOT_FOUND,
		"Storage: remove_file deletes once then returns ERR_FILE_NOT_FOUND")


static func test_board_fx_timeline_and_schematic_projection(t: EWTestCtx) -> void:
	var st := EWScenarios.build("boss_furnace")
	var fx := EWBoardFX.new()
	var center_fn := func(c: Vector2i) -> Vector2: return Vector2(float(c.x) * 64.0 + 32.0, float(c.y) * 64.0 + 32.0)
	var events: Array = [
		{"type": "MOVE", "body_id": "hero_kael", "from": Vector2i(1, 1), "to": Vector2i(2, 1)},
		{"type": "MAGNET_SNAP", "body_id": "hero_kael", "from": Vector2i(2, 1), "to": Vector2i(3, 1), "element": EWEvents.ELEM_SPARK},
		{"type": "DAMAGE", "body_id": "boss_furnace", "pos": Vector2i(4, 3), "pierce": true, "text": "-3"},
		{"type": "OVERLOAD", "pos": Vector2i(4, 3), "edges": [[Vector2i(4, 3), Vector2i(5, 3)]], "element": EWEvents.ELEM_SPARK},
		{"type": "SPARK_CHARGE", "pos": Vector2i(2, 2), "tiles": [Vector2i(2, 2), Vector2i(3, 2)], "element": EWEvents.ELEM_SPARK},
		{"type": "FLASHOVER", "pos": Vector2i(3, 3), "tiles": [Vector2i(3, 3), Vector2i(3, 4)], "element": EWEvents.ELEM_FIRE},
		{"type": "SHARD_WAVE", "from": Vector2i(1, 2), "to": Vector2i(3, 2), "element": EWEvents.ELEM_FROST},
		{"type": "BRITTLE_BURST", "pos": Vector2i(4, 3), "element": EWEvents.ELEM_KINETIC},
		{"type": "DROP_SLAM", "pos": Vector2i(4, 4), "element": EWEvents.ELEM_KINETIC},
		{"type": "RESONANCE_CHAIN", "pos": Vector2i(4, 3), "element": EWEvents.ELEM_SPARK},
		{"type": "OVERWATCH_TRIGGER", "pos": Vector2i(2, 3), "element": EWEvents.ELEM_FIRE},
		{"type": "SPAWN_BLOCK", "pos": Vector2i(5, 2), "text": "堵門"},
		{"type": "PIT_KILL", "pos": Vector2i(0, 0), "short_code": "敵", "faction": EWTypes.Faction.ENEMY},
		{"type": "FLUX_GAIN", "pos": Vector2i(2, 1), "text": "+1◆"},
	]
	fx.spawn_event_fx(st, events, 64.0, center_fn)
	t.check(fx.has_active_fx() and fx.fx_bolts.size() >= 4 and fx.fx_rings.size() >= 7 and fx.floaters.size() >= 10,
		"BoardFX: play_timeline spawns bolts (%d), rings (%d) & stacked floaters (%d)" % [fx.fx_bolts.size(), fx.fx_rings.size(), fx.floaters.size()])
	t.check(fx.ghost_bodies.size() == 1 and fx.get_visual_offset("hero_kael").length() > 1.0,
		"BoardFX: tracks ghost corpse & non-zero displacement offset")
	fx.tick(0.05, Rect2(0, 0, 512, 512), EWTypes.AmbientTemp.FROST, EWTypes.Dir.E)
	# First tick consumes hitstop; tick again to spawn ambient frost particles and decay timers
	fx.tick(0.05, Rect2(0, 0, 512, 512), EWTypes.AmbientTemp.FROST, EWTypes.Dir.E)
	t.check(fx.ambient_particles.size() == 16, "BoardFX: spawns 16 ambient biome particles in FROST")
	for _i in range(80):
		fx.tick(0.05, Rect2(0, 0, 512, 512), EWTypes.AmbientTemp.TEMPERATE, EWTypes.Dir.NONE)
	t.check(not fx.has_active_fx() and fx.ambient_particles.is_empty(),
		"BoardFX: all timed FX & ambient particles decay cleanly to idle")
	fx.trigger_shake(8.0, 0.2, Vector2.RIGHT, 0.0)
	t.check(fx.compute_shake_offset(0.1).length() > 0.0, "BoardFX: active shake produces non-zero offset")
	fx.clear()
	t.check(not fx.has_active_fx() and fx.compute_shake_offset(0.1) == Vector2.ZERO,
		"BoardFX: clear() resets shake and all transient FX immediately")
	fx.spawn_event_fx(st, [{"type": "SPAWN_TELEGRAPH", "pos": Vector2i(2, 2)}], 64.0, center_fn)
	t.check(fx.fx_rings.size() == 1 and fx.floaters.is_empty(),
		"BoardFX: empty-text SPAWN_TELEGRAPH spawns ring without blank floater")

	var skin := EWSchematicSkin.new()
	skin.set_safe_rect(Rect2(220, 60, 840, 580))
	var lay := skin.compute_layout(Vector2(1280, 720), st.width, st.height)
	var ts := float(lay["tile_size"])
	var org: Vector2 = lay["origin"] as Vector2
	t.check(skin.get_skin_id() == "schematic_2d" and ts > 20.0 and (lay["board_rect"] as Rect2).size.x > 100.0,
		"SchematicSkin: compute_layout produces valid tile_size (%.1f) & board_rect" % ts)
	var c0 := skin.tile_to_center(Vector2i(2, 3), org, ts)
	t.check(skin.screen_to_tile(c0, org, ts, st.width, st.height) == Vector2i(2, 3),
		"SchematicSkin: screen_to_tile roundtrips tile_to_center exactly")
	t.check(skin.screen_delta_to_dir(Vector2i(2, 3), Vector2(40, 2)) == EWTypes.Dir.E
		and skin.screen_delta_to_dir(Vector2i(2, 3), Vector2(0, -30)) == EWTypes.Dir.N,
		"SchematicSkin: screen_delta_to_dir maps drag deltas cleanly")


static func test_motion_springs_curves_and_causal_sync(t: EWTestCtx) -> void:
	# 1. Second-order spring convergence, bounded Japanese-craft overshoot & impulse decay
	var sp := EWMotion.SpringF.new(EWMotion.SPRING_SQUASH.x, EWMotion.SPRING_SQUASH.y, EWMotion.SPRING_SQUASH.z, 0.0)
	var peak := 0.0
	for _i in range(90):
		peak = maxf(peak, sp.step(1.0 / 60.0, 1.0))
	t.check(peak > 1.08 and peak < 1.28 and sp.is_settled(1.0, 0.002),
		"EWMotion: SPRING_SQUASH produces crisp bounded overshoot (peak=%.3f) and settles cleanly" % peak)
	sp.snap(0.0)
	sp.kick(-0.15)
	var min_dip := 0.0
	for _i in range(90):
		min_dip = minf(min_dip, sp.step(1.0 / 60.0, 0.0))
	t.check(min_dip < -0.135 and min_dip > -0.175 and sp.is_settled(0.0, 0.002),
		"EWMotion: SpringF.kick(-0.15) hits calibrated peak (%.3f) and settles cleanly to 0" % min_dip)
	var sp2 := EWMotion.Spring2.new(6.5, 0.82, 1.0, Vector2.ZERO)
	var sp3 := EWMotion.Spring3.new(EWMotion.SPRING_RETICLE.x, EWMotion.SPRING_RETICLE.y, EWMotion.SPRING_RETICLE.z, Vector3.ZERO)
	for _i in range(70):
		sp2.step(1.0 / 60.0, Vector2(2.5, -1.5))
		sp3.step(1.0 / 60.0, Vector3(4.0, 0.4, 3.0))
	t.check(sp2.is_settled(Vector2(2.5, -1.5), 0.003) and sp3.is_settled(Vector3(4.0, 0.4, 3.0), 0.003),
		"EWMotion: Spring2 & Spring3 converge accurately to targets")

	# 2. Frame-rate independence (30Hz vs 60Hz vs 120Hz) via internal micro-substepping
	var s30 := EWMotion.SpringF.new(EWMotion.SPRING_SQUASH.x, EWMotion.SPRING_SQUASH.y, EWMotion.SPRING_SQUASH.z, 0.0)
	var s60 := EWMotion.SpringF.new(EWMotion.SPRING_SQUASH.x, EWMotion.SPRING_SQUASH.y, EWMotion.SPRING_SQUASH.z, 0.0)
	var s120 := EWMotion.SpringF.new(EWMotion.SPRING_SQUASH.x, EWMotion.SPRING_SQUASH.y, EWMotion.SPRING_SQUASH.z, 0.0)
	for _i in range(9):
		s30.step(1.0 / 30.0, 1.0)
	for _i in range(18):
		s60.step(1.0 / 60.0, 1.0)
	for _i in range(36):
		s120.step(1.0 / 120.0, 1.0)
	t.check(absf(s30.y - s120.y) < 0.025 and absf(s60.y - s120.y) < 0.012,
		"EWMotion: 30Hz (%.4f) / 60Hz (%.4f) / 120Hz (%.4f) spring trajectories stay locked" % [s30.y, s60.y, s120.y])

	# 3. Semantic easing & combat trajectory curves
	t.check(
		is_equal_approx(EWMotion.ease_out_cubic(0.0), 0.0) and is_equal_approx(EWMotion.ease_out_cubic(1.0), 1.0)
		and EWMotion.ease_out_quart(0.5) > 0.90 and EWMotion.ease_out_expo(0.5) > 0.95
		and EWMotion.ease_out_back(0.72) > 1.05 and is_equal_approx(EWMotion.ease_out_back(1.0), 1.0),
		"EWMotion: semantic easings honor boundary & overshoot invariants"
	)
	var drop_lip := EWMotion.drop_trajectory(0.14, Vector3(1.0, 1.0, 1.0), Vector3(2.0, 0.0, 1.0))
	var drop_end := EWMotion.drop_trajectory(1.0, Vector3(1.0, 1.0, 1.0), Vector3(2.0, 0.0, 1.0))
	var fl_pop := EWMotion.floater_envelope(0.12)
	var rg_mid := EWMotion.ring_expansion(0.5)
	t.check(
		is_equal_approx(EWMotion.hop_arc(0.42, 0.42), 1.0) and EWMotion.magnet_curve(0.09) < -0.05
		and is_equal_approx(EWMotion.magnet_curve(1.0), 1.0) and drop_lip.y > 1.05
		and drop_end.distance_to(Vector3(2.0, 0.0, 1.0)) < 0.001
		and float(fl_pop["scale"]) > 1.0 and float(rg_mid["scale_frac"]) > 0.85,
		"EWMotion: hop_arc, magnet_curve, drop_trajectory, ring_expansion & floater_envelope verified"
	)

	# 4. EWTimeline speed_scale scaling + impact_cues emission
	var evs: Array = [
		{"type": "MOVE", "body_id": "hero_kael", "from": Vector2i(1, 2), "to": Vector2i(2, 3), "path": [Vector2i(1, 2), Vector2i(2, 2), Vector2i(2, 3)]},
		{"type": "OVERLOAD", "pos": Vector2i(4, 2), "edges": [[Vector2i(4, 2), Vector2i(5, 2)]], "element": EWEvents.ELEM_SPARK},
		{"type": "FLASHOVER", "pos": Vector2i(4, 3), "tiles": [Vector2i(4, 3)], "element": EWEvents.ELEM_FIRE},
		{"type": "PIT_KILL", "body_id": "e1", "pos": Vector2i(5, 2), "element": EWEvents.ELEM_KINETIC},
	]
	var tl1 := EWTimeline.compile(evs, "雷瀑連鎖", 1.0)
	var tl2 := EWTimeline.compile(evs, "雷瀑連鎖", 2.0)
	var ic1: Array = tl1.get("impact_cues", [])
	t.check(
		ic1.size() >= 3 and float(tl2["total_duration"]) < float(tl1["total_duration"]) * 0.58,
		"EWTimeline: emits %d impact_cues and scales duration by anim_speed (1x=%.2fs, 2x=%.2fs)"
		% [ic1.size(), float(tl1["total_duration"]), float(tl2["total_duration"])]
	)

	# 5. Live 3D Stage causal dispatch, multi-segment motion queue & hitstop synchronization
	var st := EWScenarios.build("aqueduct_trial")
	var pack := EWVisualPack.create_papercraft()
	var fx := EWBoardFX.new()
	fx.anim_speed = 1.6
	var stage := EWDioramaStage.new()
	stage._ready()
	var frame := EWPresentationFrame.new()
	frame.state = st
	frame.hovered_tile = Vector2i(2, 2)
	stage.set_viewport_metrics(Vector2(1280, 720), Rect2(180, 50, 920, 610))
	stage.sync_frame(0.016, frame, pack, fx)
	var kael := st.bodies.get("hero_kael", null) as EWState.BodyEntity
	var orig_pos := kael.pos if kael != null else Vector2i(1, 2)
	var mid_pos := Vector2i(mini(st.width - 1, orig_pos.x + 1), orig_pos.y)
	var end_pos := Vector2i(mid_pos.x, mini(st.height - 1, mid_pos.y + 1))
	var live_evs: Array = [
		{"type": "MOVE", "body_id": "hero_kael", "from": orig_pos, "to": end_pos, "path": [orig_pos, mid_pos, end_pos]},
		{"type": "OVERLOAD", "pos": end_pos, "edges": [[orig_pos, mid_pos]], "element": EWEvents.ELEM_SPARK},
	]
	var live_tl := EWTimeline.compile(live_evs, "", fx.anim_speed)
	fx.play_timeline(st, live_tl, 64.0, func(c: Vector2i) -> Vector2: return Vector2(c) * 64.0)
	stage.play_timeline(st, live_tl)
	var rig_k := stage.unit_rigs.get("hero_kael", null) as EWDioramaUnitRig
	t.check(rig_k != null and rig_k.has_active_motion() and fx.get_time_scale() < 0.25,
		"DioramaStage: play_timeline queues multi-segment rig motion & engages unified hitstop")
	for _i in range(45):
		frame.anim_time += 0.02
		fx.tick(0.02, Rect2(0, 0, 800, 600), st.ambient_temp, st.wind)
		stage.sync_frame(0.02, frame, pack, fx)
	t.check(fx.get_time_scale() > 0.99 and not fx.has_active_fx(),
		"DioramaStage: hitstop & FX settle cleanly under synchronized anim_speed")
	stage.clear_fx()
	t.check(rig_k != null and not rig_k.has_active_motion(),
		"DioramaStage: clear_fx() flushes rig motion queues cleanly")
	stage.free()
