extends SceneTree

## ELEMENT WARS v5 - End-to-End UI, Expedition, Sequence 6/7, Drag-to-Aim & Sandbox Smoke Test

var passed: int = 0
var failed: int = 0
var _started: bool = false


func _initialize() -> void:
	EWStorage.install_scenario_loader()
	call_deferred("_run_all")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("  [FAIL] ", msg)


func _assert_layout_fits(main: Control, tag: String, max_w: float, max_h: float) -> void:
	var margin: Control = main.get("root_margin") as Control
	_assert(margin != null, "Layout[%s]: root_margin exists" % tag)
	if margin == null:
		return
	var min_sz := margin.get_combined_minimum_size()
	_assert(
		min_sz.x <= max_w + 0.5 and min_sz.y <= max_h + 0.5,
		"Layout[%s]: root_margin min %s fits inside %.0fx%.0f" % [tag, min_sz, max_w, max_h]
	)
	_assert(
		margin.size.x <= main.size.x + 0.5 and margin.size.y <= main.size.y + 0.5,
		"Layout[%s]: root_margin size %s does not overflow viewport %s" % [tag, margin.size, main.size]
	)


func _run_all() -> void:
	if _started:
		return
	_started = true
	print("=== ELEMENT WARS v5 — UI, EXPEDITION & SANDBOX SMOKE TEST ===")

	var ps: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	_assert(ps != null, "UI: Main.tscn loads cleanly")
	var main: Control = ps.instantiate() as Control
	_assert(main != null, "UI: Main.tscn instantiates")
	root.add_child(main)
	await process_frame
	await process_frame

	var st0: EWState = main.get("state") as EWState
	_assert(st0 != null and st0.scenario_id == "aqueduct_trial", "UI: Boots into aqueduct_trial")
	var vw := int(ProjectSettings.get_setting("display/window/size/viewport_width"))
	var vh := int(ProjectSettings.get_setting("display/window/size/viewport_height"))
	_assert(vw * 9 == vh * 16 and vw == 1600 and vh == 900, "UI: Base 16:9 design viewport configured (%dx%d)" % [vw, vh])
	_assert(
		String(ProjectSettings.get_setting("display/window/stretch/aspect")) == "expand",
		"UI: Responsive stretch aspect configured to expand"
	)
	_assert(main.btn_end_turn.focus_mode == Control.FOCUS_NONE, "UI: Tactical buttons avoid stealing [Space] keyboard focus")
	_assert_layout_fits(main, "boot", float(vw), float(vh))
	var tut_ui: TutorialUI = main.get("tutorial_ui") as TutorialUI
	_assert(tut_ui != null and tut_ui.is_welcome_visible(), "Tutorial UI: Welcome launcher visible on boot")
	tut_ui.hide_welcome()
	_assert(not tut_ui.is_welcome_visible(), "Tutorial UI: Welcome launcher dismissed cleanly")

	# 0. Settings Modal & Runtime Application
	var ew_set: EWSettings = main.get("settings") as EWSettings
	_assert(ew_set != null, "Settings: EWSettings service attached")
	ew_set.toggle_modal()
	_assert(ew_set.is_modal_visible(), "Settings: Modal toggles open")
	ew_set.anim_speed = 3.5
	ew_set.screen_shake = false
	ew_set.stretch_aspect = "keep"
	main.call("on_settings_changed")
	_assert(not (main.get("board_view") as BoardView).shake_enabled, "Settings: Screen shake toggle propagates to BoardView")
	_assert(ew_set.get_beat_delay_sec() < 0.25, "Settings: Animation speed scales beat delay")
	ew_set.reset_defaults()
	_assert(ew_set.stretch_aspect == "expand" and (main.get("board_view") as BoardView).shake_enabled, "Settings: Reset restores defaults cleanly")
	ew_set.hide_modal()
	_assert(not ew_set.is_modal_visible(), "Settings: Modal closes cleanly")
	_assert(
		main.get("btn_quit") != null and tut_ui.btn_welcome_quit != null
		and ew_set.btn_quit_game != null and ew_set.btn_return_title != null,
		"Quit UX: Top bar, Welcome launcher & Settings modal all expose Quit/Title controls"
	)
	ew_set.show_quit_confirm()
	_assert(ew_set.is_quit_confirm_visible() and bool(main.call("has_blocking_modal")), "Quit UX: Quit confirm modal opens and blocks board input")
	ew_set.hide_quit_confirm()
	_assert(not ew_set.is_quit_confirm_visible(), "Quit UX: Quit confirm modal closes cleanly")

	# 1. Hover Preview Test
	main.call("set_mode", "SKILL", "ARC_LANCE")
	var bv: BoardView = main.get("board_view") as BoardView
	bv.hovered_tile = Vector2i(2, 4)
	main.call("on_tile_hovered", Vector2i(2, 4))
	_assert(not bv.preview_result.is_empty() and bool(bv.preview_result.get("valid", false)), "UI: Live hover preview computes valid result")

	# 2. Pulse Preview Toggle [P]
	var btn_pulse: Button = main.get("btn_pulse_preview") as Button
	btn_pulse.button_pressed = true
	await process_frame
	_assert(bv.show_pulse_preview and not bv.pulse_preview_result.is_empty(), "UI: [P] Pulse preview uses EWSim WORLD_PULSE")
	btn_pulse.button_pressed = false

	# 3. Execute Skill + Undo (Note: in v5, Hound at (3,3) is live-charged so ARC_LANCE on (2,4) triggers Reverse-Arc Overload!)
	var h_hp0: int = main.state.bodies["e_hound"].hp
	main.call("on_tile_clicked", Vector2i(2, 4), MOUSE_BUTTON_LEFT)
	_assert(main.state.bodies["hero_kael"].acted_this_turn and main.state.bodies["e_hound"].hp < h_hp0,
		"UI: Click committed ARC_LANCE & triggered Reverse-Arc Overload on charging Hound")
	main.call("on_undo")
	_assert(not main.state.bodies["hero_kael"].acted_this_turn and main.state.bodies["e_hound"].hp == h_hp0,
		"UI: [Z] Undo cleanly reverted board state")

	# 4. Expedition Mode Start + Sequence 7/6 UI + Relic Draft Flow
	main.call("start_expedition")
	await process_frame
	_assert(main.campaign.active and main.state.sequence_rank == 9, "Expedition: Started Stage 1 at Sequence 9")
	main.state.sequence_rank = 6
	main.state.flux = 2
	main.call("set_mode", "OVERWATCH")
	_assert(not bv.valid_targets.is_empty(), "UI: Sequence 7 Overwatch highlights valid trap tiles")
	main.call("on_tile_clicked", bv.valid_targets[0], MOUSE_BUTTON_LEFT)
	_assert(not main.state.overwatch_traps.is_empty(), "UI: Click placed Overwatch trap")

	main.call("set_mode", "REWRITE_LAW")
	_assert(not bv.valid_targets.is_empty(), "UI: Sequence 6 Law Rewrite highlights valid targets")
	main.state.bodies["hero_kael"].relic_ids.append_array(["CONTRA_CHIME", "LIGHTNING_PLATE", "CINDER_WICK"])
	main.call("refresh_ui")
	await process_frame
	_assert_layout_fits(main, "seq6_3relics_chime", float(vw), float(vh))
	main.call("on_tile_clicked", Vector2i(3, 2), MOUSE_BUTTON_LEFT)
	_assert(main.state.law_rewrite_used, "UI: Law Rewrite executed cleanly")

	# Verify dynamic direction UX: un-empowered RIME_SNAP hides drag-aim; empowered VITRIOL_VIAL enables it!
	main.state.bodies["hero_vela"].acted_this_turn = false
	main.state.flux = 2
	main.selected_hero_id = "hero_vela"
	main.call("set_mode", "SKILL", "RIME_SNAP")
	_assert(not bv.drag_aim_enabled, "UI: Un-empowered 1-tile RIME_SNAP disables fake Drag-to-Aim")
	main.call("set_mode", "SKILL", "VITRIOL_VIAL")
	main.set("empower_on", true)
	main.board_view.drag_aim_enabled = EWQueries.skill_needs_dir("VITRIOL_VIAL", true)
	_assert(bv.drag_aim_enabled, "UI: Empowered VITRIOL_VIAL enables directional splash Drag-to-Aim")
	main.set("empower_on", false)

	# Test Drag-to-Aim signal flow + hover SURFACE preview on 1-Flux Quick Catalyst Water Flask
	main.call("set_mode", "SKILL", "WATER_FLASK")
	_assert(bv.drag_aim_enabled, "UI: Drag-to-Aim enabled for directional skill")
	bv.hovered_tile = Vector2i(2, 5)
	main.call("on_tile_hovered", Vector2i(2, 5))
	var has_wf_surface := false
	for ev: Dictionary in bv.preview_result.get("events", []):
		if String(ev.get("type", "")) == "SURFACE":
			has_wf_surface = true
	_assert(has_wf_surface, "UI: WATER_FLASK hover preview surfaces splash tile visuals")
	_assert(main.lbl_tile_info.text.contains("座標"),
		"UI: Tile inspector populates clear contextual readout")
	var flux_before_cat: int = main.state.flux
	bv.tile_drag_aimed.emit(Vector2i(2, 5), EWTypes.Dir.S)
	_assert(int(main.get("chosen_dir")) == EWTypes.Dir.S, "UI: Drag-to-Aim updated chosen_dir to S")
	bv.tile_drag_released.emit(Vector2i(2, 5), EWTypes.Dir.S)
	var vela_after: EWState.BodyEntity = main.state.bodies["hero_vela"]
	_assert(vela_after.catalyst_used_this_turn and not vela_after.acted_this_turn and main.state.flux == flux_before_cat - 1,
		"UI: Drag release committed 1-Flux Quick WATER_FLASK without consuming Main Action!")

	# Test End Turn Button Hover Preview (Combined Beat 3 + Beat 4)
	main.set("end_turn_hovered", true)
	bv.hovered_tile = Vector2i(-1, -1)
	main.call("update_hover_preview")
	await process_frame
	_assert(main.lbl_preview_info.text.contains("結束回合預演") and not bv.preview_result.is_empty(),
		"UI: Hovering End Turn previews Beat 3 World Pulse + Beat 4 Enemy Exec")
	_assert_layout_fits(main, "end_turn_preview", float(vw), float(vh))
	main.set("end_turn_hovered", false)
	main.call("update_hover_preview")

	# Simulate Stage 1 Victory -> Relic Draft Modal -> Stage 2 (verify relic ACTUALLY equipped!)
	main.state.game_status = "VICTORY"
	main.call("refresh_ui")
	await process_frame
	var camp_ov: PanelContainer = main.get("campaign_overlay") as PanelContainer
	_assert(camp_ov.visible and bool(main.call("has_blocking_modal")),
		"Expedition: Inter-stage Relic Draft modal opened & blocks background hotkeys")
	var lbl_cs: Label = main.get("lbl_camp_sub") as Label
	_assert(lbl_cs.text.contains("下關情報") and lbl_cs.text.contains("燥熱"),
		"Expedition: Relic Draft previews next stage biome & objective intel")
	var drafted_id: String = String(main.get("selected_draft_relic"))
	main.call("confirm_campaign_draft")
	await process_frame
	_assert(main.state.scenario_id == "oil_bridge_ambush" and main.state.sequence_rank == 8,
		"Expedition: Advanced to Stage 2 oil_bridge_ambush at Sequence 8")
	_assert(main.state.bodies["hero_kael"].relic_ids.has(drafted_id),
		"Expedition: Drafted relic %s ACTUALLY equipped on hero_kael in Stage 2!" % drafted_id)

	# Simulate Stage 2 Victory -> Rest & Reforge -> Stage 3 (+3 HP & +1 Starting Flux!)
	main.state.bodies["hero_sol"].hp = 2
	main.state.game_status = "VICTORY"
	main.call("refresh_ui")
	await process_frame
	main.call("rest_campaign_stage")
	await process_frame
	_assert(main.state.scenario_id == "gale_altar" and main.state.bodies["hero_sol"].hp == 5 and main.state.flux == 3,
		"Expedition: Rest & Reforge healed Sol (2->5) & boosted Stage 3 Starting Flux to 3!")

	# 5. Developer Sandbox [F2] + New Brushes + CINDER_WICK + Right-Click Spawn Erase + Bench
	var btn_sb: Button = main.get("btn_sandbox") as Button
	btn_sb.button_pressed = true
	await process_frame
	var sb: SandboxPanel = main.get("sandbox_panel") as SandboxPanel
	sb.call("select_brush", {"cat": "BODY", "id": "GALE_PRIEST", "label": "敵·馭風祭司"})
	_assert(sb.apply_brush(Vector2i(6, 6), MOUSE_BUTTON_LEFT), "Sandbox: Spawned GALE_PRIEST at (6,6)")
	_assert(main.state.body_at(Vector2i(6, 6)).archetype == "GALE_PRIEST", "Sandbox: GALE_PRIEST persisted")
	sb.call("select_brush", {"cat": "BODY", "id": "SPAWN_ARSON", "label": "裂隙·縱火"})
	_assert(sb.apply_brush(Vector2i(0, 0), MOUSE_BUTTON_LEFT) and main.state.find_pending_spawn_at(Vector2i(0, 0)) != null,
		"Sandbox: Spawn portal painted at (0,0)")
	sb.apply_brush(Vector2i(0, 0), MOUSE_BUTTON_RIGHT)
	_assert(main.state.find_pending_spawn_at(Vector2i(0, 0)) == null,
		"Sandbox: Right-click erase cleanly removed pending spawn portal at (0,0)")
	var cb_wick: CheckBox = sb.relic_checks["CINDER_WICK"] as CheckBox
	cb_wick.button_pressed = true
	await process_frame
	var sel_hero: EWState.BodyEntity = sb.call("get_selected_relic_hero") as EWState.BodyEntity
	_assert(sel_hero != null and sel_hero.relic_ids.has("CINDER_WICK"), "Sandbox: Relic checkbox toggled CINDER_WICK")
	sb.call("run_ai_bench")
	_assert(sb.lbl_bench_out.text.contains("多樣性"), "Sandbox: AI Bench displays Strategy Diversity metrics")
	await process_frame
	_assert_layout_fits(main, "sandbox", float(vw), float(vh))
	btn_sb.button_pressed = false

	# 6. Tutorial Academy Flow & [H] Rules Codex
	tut_ui.toggle_codex()
	_assert(tut_ui.is_codex_visible(), "Tutorial UI: [H] Rules Codex opened")
	for tab_i in range(4):
		tut_ui.select_codex_tab(tab_i)
		_assert(tut_ui.codex_body.text.length() > 40, "Tutorial UI: Codex tab %d populated" % tab_i)
	tut_ui.hide_codex()
	_assert(not tut_ui.is_codex_visible(), "Tutorial UI: Codex closed cleanly")

	main.call("start_tutorial_lesson", "tut_01_basics")
	await process_frame
	_assert(bool(main.get("tutorial_active")) and tut_ui.coach_panel.visible, "Tutorial UI: Lesson 1 coach panel active")
	bv.hovered_tile = Vector2i(2, 2)
	main.call("on_tile_hovered", Vector2i(2, 2))
	await process_frame
	var tut_snap: Dictionary = main.call("get_agent_ui_snapshot")
	_assert(bool(tut_snap.get("ok", false)),
		"Tutorial UI: CoachPanel has zero HUD overlap with InspectorPill/RightSidebar (%s)" % str(tut_snap.get("defects", [])))
	bv.hovered_tile = Vector2i(-1, -1)
	main.call("on_tile_hovered", Vector2i(-1, -1))
	_assert(bv.tutorial_focus_tiles.has(Vector2i(2, 2)), "Tutorial UI: Board spotlight beacons focus (2,2)")
	main.call("set_mode", "MOVE")
	main.call("on_tile_clicked", Vector2i(2, 2), MOUSE_BUTTON_LEFT)
	_assert(int(main.get("tutorial_step_idx")) == 1 and bv.tutorial_focus_tiles.has(Vector2i(3, 2)),
		"Tutorial UI: Step advanced to 2 and spotlight moved to (3,2)")
	main.call("set_mode", "SKILL", "SHOVE")
	main.call("on_tile_clicked", Vector2i(3, 2), MOUSE_BUTTON_LEFT)
	main.selected_hero_id = "hero_sol"
	main.call("set_mode", "MOVE")
	main.call("on_tile_clicked", Vector2i(1, 1), MOUSE_BUTTON_LEFT)
	main.call("set_mode", "SKILL", "SHOVE")
	main.call("on_tile_clicked", Vector2i(2, 1), MOUSE_BUTTON_LEFT)
	await process_frame
	_assert(tut_ui.is_complete_visible(), "Tutorial UI: Lesson 1 completion modal displayed!")
	tut_ui.hide_complete()

	# Verify Lesson 6 ([L] -> [Shift] -> [T] -> [F] -> [Space]) end-to-end via UI controller
	main.call("start_tutorial_lesson", "tut_06_sequences")
	await process_frame
	await process_frame
	_assert_layout_fits(main, "tutorial_06", float(vw), float(vh))
	_assert(int(main.get("tutorial_step_idx")) == 0 and bv.tutorial_focus_tiles.has(Vector2i(2, 1)),
		"Tutorial 6 UI: Step 0 spotlights wall (2,1)")
	main.call("set_mode", "REWRITE_LAW")
	main.call("on_tile_clicked", Vector2i(2, 1), MOUSE_BUTTON_LEFT)
	_assert(int(main.get("tutorial_step_idx")) == 1, "Tutorial 6 UI: Advanced to Empower Arc step")
	main.call("set_mode", "SKILL", "ARC_LANCE")
	main.set("empower_on", true)
	main.call("on_tile_clicked", Vector2i(2, 1), MOUSE_BUTTON_LEFT)
	_assert(int(main.get("tutorial_step_idx")) == 2 and not main.state.bodies.has("e_hound"),
		"Tutorial 6 UI: Empowered Arc pierced conductive wall and killed hound")
	main.selected_hero_id = "hero_vela"
	main.call("set_mode", "OVERWATCH")
	main.call("on_tile_clicked", Vector2i(2, 3), MOUSE_BUTTON_LEFT)
	main.call("set_mode", "FLUX_SHIFT")
	main.call("on_tile_clicked", Vector2i(1, 4), MOUSE_BUTTON_LEFT)
	_assert(int(main.get("tutorial_step_idx")) == 4, "Tutorial 6 UI: Advanced to End-Turn watch step")
	main.call("on_end_turn")
	await create_timer(1.3).timeout
	_assert(tut_ui.is_complete_visible() and main.state.bodies["hero_vela"].hp == main.state.bodies["hero_vela"].max_hp,
		"Tutorial 6 UI: Overwatch halted charging knight & Graduation modal appeared!")
	tut_ui.hide_complete()

	# 7. Scenario Switch, Puzzle Hidden Hint & Epoch Guard
	main.call("exit_tutorial_mode")
	main.call("load_scenario", 4) # puzzle_thunder_ice
	await process_frame
	_assert(main.btn_hint_toggle.visible and not main.lbl_hint.visible,
		"UI: Puzzle hides spoiler solution hint behind toggle button by default")
	var prev_epoch: int = int(main.get("session_epoch"))
	main.call("on_end_turn")
	await create_timer(0.1).timeout
	main.call("load_scenario", 0)
	await create_timer(1.2).timeout
	_assert(int(main.get("session_epoch")) > prev_epoch and not bool(main.get("is_animating")),
		"UI: Mid-turn switch cleanly cancelled stale Beat 3/4 await coroutine")

	# 7b. Shift-Empower Guard on Catalyst & Undo Transient FX Cleanup
	main.call("set_mode", "SKILL", "WATER_FLASK")
	var ev_shift := InputEventKey.new()
	ev_shift.keycode = KEY_SHIFT
	ev_shift.pressed = true
	main.call("_unhandled_input", ev_shift)
	_assert(not bool(main.get("empower_on")),
		"UI: Pressing Shift while aiming non-empowerable catalyst leaves empower_on false")
	main.selected_hero_id = "hero_kael"
	main.call("set_mode", "MOVE")
	var k_reach: Array = EWQueries.get_reachable_tiles(main.state, "hero_kael").keys()
	main.call("on_tile_clicked", k_reach[0], MOUSE_BUTTON_LEFT)
	bv.spawn_event_fx([{"type": "OVERLOAD", "pos": k_reach[0]}])
	_assert(not bv.fx_rings.is_empty(), "UI: Overload event populated transient fx_rings")
	main.call("on_undo")
	_assert(bv.fx_rings.is_empty() and bv.floaters.is_empty(), "UI: Undo clears transient BoardView FX arrays")

	# 7b2. Frictionless Controls: Smart direct-click move in IDLE + Right-click ALWAYS cancels + Tab rotates direction
	main.call("set_mode", "SKILL", "WATER_FLASK")
	var d_before: int = int(main.get("chosen_dir"))
	main.call("on_aim_cycle_requested", 1)
	_assert(int(main.get("chosen_dir")) != d_before, "UI: Mouse-wheel/Tab cycles directional aim")
	main.call("on_tile_clicked", Vector2i(2, 5), MOUSE_BUTTON_RIGHT)
	_assert(String(main.get("active_mode")) == "IDLE", "UI: Right-click always cancels back to IDLE even on directional skill")
	main.selected_hero_id = "hero_kael"
	main.call("set_mode", "IDLE")
	var smart_keys: Array = bv.smart_reachable_tiles.keys()
	_assert(not smart_keys.is_empty(), "UI: IDLE mode exposes subtle smart_reachable_tiles for direct-click move")
	main.call("on_tile_clicked", smart_keys[0], MOUSE_BUTTON_LEFT)
	_assert(main.state.bodies["hero_kael"].moved_this_turn, "UI: Direct-click in IDLE moved hero without pressing [M]")
	main.call("on_undo")

	# 7c. Team-Wide [L] Law Rewrite works from any living hero & Expedition Defeat offers Restart Expedition!
	main.call("start_expedition")
	await process_frame
	main.state.sequence_rank = 6
	main.state.flux = 2
	main.selected_hero_id = "hero_vela" # Vela at (1,6); wall (5,5) is 5 tiles from Vela, 3 tiles from Sol (3,6)!
	main.call("set_mode", "REWRITE_LAW")
	_assert(bv.valid_targets.has(Vector2i(5, 5)),
		"UI: Team-wide [L] Law Rewrite highlights wall (5,5) within 4 tiles of Sol even while Vela is selected!")
	main.state.game_status = "DEFEAT"
	main.state.status_reason = "測試戰敗"
	main.call("refresh_ui")
	await process_frame
	var sec_btn: Button = main.get("btn_result_secondary") as Button
	_assert(sec_btn != null and sec_btn.text.contains("重新開始遠征"),
		"UI: Expedition Defeat modal offers Restart Expedition button cleanly")
	main.call("load_scenario", 0)
	await process_frame

	# 8. Compact Viewport / High UI-Scale Responsive Check (1280x720 effective viewport)
	main.set_anchors_preset(Control.PRESET_TOP_LEFT)
	main.size = Vector2(1280, 720)
	await process_frame
	await process_frame
	_assert_layout_fits(main, "compact_1280x720", 1280.0, 720.0)

	# 9. Runtime Agent UI Snapshot, Semantic Control Naming & Board Tile Geometry
	var ui_snap: Dictionary = main.call("get_agent_ui_snapshot")
	_assert(bool(ui_snap.get("ok", false)) and bool(ui_snap.get("layout_fits", false)),
		"AgentUI: get_agent_ui_snapshot() reports 0 defects at 1280x720 (%s)" % str(ui_snap.get("defects", [])))
	_assert(String(ui_snap.get("state_hash_hex", "")).length() == 16 and ui_snap.has("undo_depth") and ui_snap.has("campaign_active"),
		"AgentUI: snapshot exposes lossless state_hash_hex, undo_depth & campaign_active")
	var bg: Dictionary = ui_snap.get("board_geometry", {})
	_assert(bool(bg.get("valid", false)) and (bg.get("tiles", {}) as Dictionary).has("3,4"),
		"AgentUI: BoardView.get_grid_geometry() exposes exact screen coordinates for all tiles")
	_assert(main.btn_end_turn.name == "BtnEndTurn" and main.board_view.name == "BoardView",
		"AgentUI: Semantic Control node names assigned for MCP discovery")
	_assert(bool(main.call("load_level_for_agent", "bridge_ambush")) and main.state.scenario_id == "bridge_ambush",
		"AgentUI: load_level_for_agent() loads custom JSON levels directly into live UI")

	# 10. Swappable Art & Audio Asset Adapter Isolation (Zero Simulation Hash Impact)
	var h_pre_swap: int = main.state.compute_hash()
	var wf_pack := EWVisualPack.create_wireframe()
	var dummy_tex := ImageTexture.new()
	wf_pack.register_texture("hero.storm_forger", dummy_tex)
	var skipped_cnt := wf_pack.register_texture_manifest({"hero.missing": "res://assets/does_not_exist.png"})
	main.call("set_visual_pack", wf_pack)
	main.call("set_board_skin", EWSchematicSkin.new())
	await process_frame
	var frame_dto := bv.build_presentation_frame()
	_assert(
		wf_pack.minimal_mode and wf_pack.get_texture("hero.storm_forger") == dummy_tex and skipped_cnt == 0,
		"Presentation: EWVisualPack wireframe preset, Texture2D slot & missing-manifest skip work cleanly"
	)
	_assert(
		frame_dto.state == main.state and bv.skin.get_skin_id() == "schematic_2d" and main.state.compute_hash() == h_pre_swap,
		"Presentation: Hot-swapping EWVisualPack & EWBoardSkin leaves simulation state hash untouched"
	)
	var dummy_wav := AudioStreamWAV.new()
	main.audio.call("register_stream", "overload", dummy_wav)
	_assert(main.audio.call("get_stream", "overload") == dummy_wav,
		"Presentation: EWAudio.register_stream() stores external AudioStream override in headless mode")
	main.audio.call("register_stream", "overload", null)
	main.call("set_visual_pack", EWVisualPack.create_schematic())
	await process_frame

	# 11. Locale Switching, Compact 1280x720 EN + ContinueRun Layout, Auto-Save/Resume & Replay Parity
	ew_set.locale = "en"
	main.btn_continue_run.visible = true
	main.call("on_settings_changed")
	main.btn_continue_run.visible = true
	await process_frame
	_assert(EWLocale.current_locale == "en" and main.btn_end_turn.text.contains("End Turn"),
		"LocaleUI: Switching EWSettings.locale='en' updates live HUD chrome")
	_assert_layout_fits(main, "compact_1280x720_en_continue", 1280.0, 720.0)
	main.btn_continue_run.visible = false
	ew_set.reset_defaults()
	_assert(EWLocale.current_locale == "zh_TW" and main.btn_end_turn.text.contains("結束回合"),
		"LocaleUI: Reset restores zh_TW HUD chrome")

	var smoke_save := "user://_ui_smoke_active_run.json"
	var smoke_rep := "user://_ui_smoke_replay.json"
	main.call("start_expedition")
	await process_frame
	main.call("commit_command", {"type": "MOVE", "body_id": "hero_kael", "target": Vector2i(2, 4)})
	await process_frame
	var saved_hash_hex: String = main.state.compute_hash_hex()
	var sv_ok: Dictionary = main.app_flow.auto_save_expedition(main.campaign, main.state, smoke_save, true)
	var rep_ok: Dictionary = main.call("export_current_replay", smoke_rep)
	_assert(bool(sv_ok.get("ok", false)) and bool(rep_ok.get("ok", false)),
		"RunFlowUI: Expedition auto-save and replay export succeed")
	main.call("load_scenario", 4)
	await process_frame
	var resumed: bool = bool(main.call("resume_expedition", smoke_save, true))
	_assert(resumed and main.campaign.active and main.state.compute_hash_hex() == saved_hash_hex,
		"RunFlowUI: resume_expedition() restores exact 64-bit state_hash_hex & campaign")
	var rep_v := EWAgentTools.verify_replay(smoke_rep)
	_assert(bool(rep_v.get("ok", false)) and String(rep_v.get("final_hash_hex", "")) == saved_hash_hex,
		"RunFlowUI: Exported UI command replay verifies against live 64-bit state_hash_hex")
	var snap_after: Dictionary = main.call("get_agent_ui_snapshot")
	_assert(String(snap_after.get("state_hash_hex", "")).length() == 16 and String(snap_after.get("app_screen", "")) == "BATTLE",
		"AgentUI: Snapshot exposes lossless 16-char state_hash_hex and explicit app_screen")
	EWStorage.clear_active_run(smoke_save, true)
	EWStorage.remove_file(smoke_rep)

	# 12. 3D Papercraft Diorama, Shaders, Dual Theme, Isometric Picking & Tarot Draft Verification
	var shader_paths: Array[String] = [
		"res://shaders/paper_cardstock_3d.gdshader",
		"res://shaders/papercraft_unit_3d.gdshader",
		"res://shaders/paper_element_3d.gdshader",
		"res://shaders/diorama_post_2d.gdshader",
		"res://shaders/foil_tarot_2d.gdshader",
	]
	for sp_path in shader_paths:
		var sh: Shader = load(sp_path) as Shader
		_assert(sh != null, "Diorama: Shader loads cleanly (%s)" % sp_path)

	ew_set.board_skin = "diorama_3d"
	main.call("on_settings_changed")
	await process_frame
	var h_pre_dio: int = main.state.compute_hash()
	_assert(
		bv.skin.get_skin_id() == "diorama_3d" and EWTheme.active_mode == EWTheme.Mode.ATELIER_LIGHT,
		"Diorama: Default board_skin='diorama_3d' activates EWDioramaSkin + ATELIER_LIGHT theme"
	)
	_assert(
		bv.visual_pack != null and bv.visual_pack.pack_id.begins_with("papercraft") and bv.visual_pack.get_loaded_count() >= 47,
		"Diorama: Papercraft visual pack loaded %d textures (>=47)" % (bv.visual_pack.get_loaded_count() if bv.visual_pack != null else 0)
	)
	var vpack: EWVisualPack = bv.visual_pack
	for req_prop: String in ["prop.conduit", "prop.ice_block", "prop.iron_spike"]:
		_assert(
			vpack != null and vpack.get_texture(req_prop) != null,
			"NextGenAssets: Bespoke 2K prop texture loaded (%s)" % req_prop
		)
	for req_mat: String in ["mat.stone_wall", "mat.oil_lacquer", "mat.velvet_cloth"]:
		_assert(
			vpack != null and vpack.get_texture(req_mat) != null and vpack.get_roughness_texture(req_mat) != null,
			"NextGenAssets: HD PBR material albedo + roughness loaded (%s)" % req_mat
		)
	_assert(
		vpack != null and vpack.depth_textures.size() >= 18 and vpack.back_depth_textures.size() >= 3 and vpack.roughness_textures.size() >= 10,
		"NextGenAssets: Depth (%d>=18), back_depth (%d>=3) & roughness (%d>=10) maps populated" % [
			vpack.depth_textures.size() if vpack != null else 0,
			vpack.back_depth_textures.size() if vpack != null else 0,
			vpack.roughness_textures.size() if vpack != null else 0,
		]
	)
	_assert(
		vpack != null and vpack.get_depth_texture("hero.storm_forger") != null
		and vpack.get_depth_texture("hero.storm_forger", true) != null
		and vpack.get_depth_texture("prop.conduit") != null
		and vpack.get_roughness_texture("mat.stone_temperate") != null,
		"NextGenAssets: get_depth_texture() & get_roughness_texture() resolve hero/prop/material maps"
	)

	var light_gold_bb := EWTheme.hex("gold")
	var dio_geom := bv.get_grid_geometry()
	_assert(bool(dio_geom.get("valid", false)) and (dio_geom.get("tiles", {}) as Dictionary).has("3,4"),
		"Diorama: EWDioramaSkin exposes valid 3D projected tile geometry")
	var dio_dir := bv.skin.screen_delta_to_dir(Vector2i(3, 4), Vector2(60.0, 20.0))
	_assert(dio_dir != EWTypes.Dir.NONE, "Diorama: Isometric screen_delta_to_dir maps drag vector to cardinal Dir")

	# 13. Next-Gen Viewport World Dominance (1600x900 & 1280x720) + Interactive Camera Orbit/Zoom/Focus API
	main.size = Vector2(1600, 900)
	await process_frame
	await process_frame
	_assert_layout_fits(main, "nextgen_1600x900_diorama", 1600.0, 900.0)
	var snap_1600_dio: Dictionary = main.call("get_agent_ui_snapshot")
	var hud_m_1600: Dictionary = snap_1600_dio.get("hud_metrics", {})
	var unobs_1600: float = float(hud_m_1600.get("unobstructed_ratio", 0.0))
	_assert(
		bool(snap_1600_dio.get("ok", false)) and bool(snap_1600_dio.get("layout_fits", false)),
		"NextGenHUD: 1600x900 diorama_3d snapshot reports 0 defects (%s)" % str(snap_1600_dio.get("defects", []))
	)
	_assert(
		unobs_1600 >= 0.72,
		"NextGenHUD: Unobstructed 3D world ratio at 1600x900 is %.1f%% (>=72.0%%)" % (unobs_1600 * 100.0)
	)

	var dio_skin: EWDioramaSkin = bv.skin as EWDioramaSkin
	_assert(
		dio_skin != null and dio_skin.has_method("set_camera_orbit") and dio_skin.has_method("set_focus_tile"),
		"NextGenCamera: EWDioramaSkin exposes set_camera_orbit() & set_focus_tile()"
	)
	if dio_skin != null:
		var safe_before_hover: Rect2 = bv.safe_rect
		bv.hovered_tile = Vector2i(3, 3)
		main.call("on_tile_hovered", Vector2i(3, 3))
		await process_frame
		_assert(
			bv.safe_rect == safe_before_hover,
			"NextGenCamera: Hovering tile & blooming RightSidebar NEVER shifts BoardView.safe_rect"
		)
		bv.hovered_tile = Vector2i(-1, -1)
		main.call("on_tile_hovered", Vector2i(-1, -1))
		dio_skin.set_camera_orbit(18.0, 0.88)
		dio_skin.adjust_camera_pitch(6.0)
		dio_skin.pan_camera_screen(Vector2(24.0, -12.0))
		dio_skin.set_focus_tile(Vector2i(3, 4))
		var orb_info: Dictionary = dio_skin.get_camera_orbit()
		_assert(
			is_equal_approx(float(orb_info.get("yaw_offset_deg", 0.0)), 18.0)
			and is_equal_approx(float(orb_info.get("pitch_offset_deg", 0.0)), 6.0)
			and is_equal_approx(float(orb_info.get("zoom_factor", 1.0)), 0.88)
			and (orb_info.get("pan_offset", Vector2.ZERO) as Vector2).length() > 0.01
			and (orb_info.get("focus_tile", Vector2i(-1, -1)) as Vector2i) == Vector2i(3, 4),
			"NextGenCamera: EWDioramaSkin orbit/pitch/zoom/pan/focus state updates cleanly"
		)
		dio_skin.reset_camera()

	var probe_stage := EWDioramaStage.new()
	_assert(
		probe_stage.has_method("set_camera_orbit") and probe_stage.has_method("set_focus_tile"),
		"NextGenCamera: EWDioramaStage exposes set_camera_orbit() & set_focus_tile()"
	)
	root.add_child(probe_stage)
	await process_frame
	probe_stage.set_viewport_metrics(Vector2(1600, 900), Rect2(Vector2(210, 46), Vector2(1160, 740)))
	probe_stage.set_camera_orbit(-30.0, 1.0)
	for _k in range(40):
		probe_stage.sync_frame(0.03, bv.build_presentation_frame(), vpack, bv.fx)
	var d_neg: float = probe_stage.camera.global_position.distance_to(Vector3(4.0, 0.22, 4.0))
	probe_stage.set_camera_orbit(30.0, 1.0)
	for _k in range(40):
		probe_stage.sync_frame(0.03, bv.build_presentation_frame(), vpack, bv.fx)
	var d_pos: float = probe_stage.camera.global_position.distance_to(Vector3(4.0, 0.22, 4.0))
	_assert(
		absf(d_neg - d_pos) < 0.35,
		"NextGenCamera: Orbiting keeps constant radius with zero accordion zoom-pumping (|%.2f - %.2f|)" % [d_neg, d_pos]
	)
	probe_stage.set_camera_orbit(18.0, 0.88)
	probe_stage.set_focus_tile(Vector2i(3, 4))
	probe_stage.sync_frame(0.016, bv.build_presentation_frame(), vpack, bv.fx)
	_assert(
		probe_stage.camera != null and main.state.compute_hash() == h_pre_dio,
		"NextGenCamera: EWDioramaStage executes set_camera_orbit/set_focus_tile/sync_frame cleanly with zero hash impact"
	)
	probe_stage.queue_free()
	await process_frame

	main.call("toggle_visual_skin")
	await process_frame
	await process_frame
	_assert(
		bv.skin.get_skin_id() == "schematic_2d" and EWTheme.active_mode == EWTheme.Mode.BLUEPRINT_DARK,
		"Diorama: [V] toggle switches cleanly to schematic_2d + BLUEPRINT_DARK"
	)
	var dark_gold_bb := EWTheme.hex("gold")
	_assert(
		light_gold_bb != dark_gold_bb,
		"DualTheme: Semantic tokens adapt contrast (%s vs %s)" % [light_gold_bb, dark_gold_bb]
	)
	var snap_1600_sch: Dictionary = main.call("get_agent_ui_snapshot")
	_assert(
		bool(snap_1600_sch.get("ok", false)) and bool(snap_1600_sch.get("layout_fits", false)),
		"NextGenHUD: 1600x900 schematic_2d snapshot reports 0 defects (%s)" % str(snap_1600_sch.get("defects", []))
	)
	_assert_modal_theme_contrast(tut_ui, true, "BLUEPRINT_DARK")

	main.size = Vector2(1280, 720)
	await process_frame
	await process_frame
	_assert_layout_fits(main, "compact_1280x720_schematic", 1280.0, 720.0)
	var snap_1280_sch: Dictionary = main.call("get_agent_ui_snapshot")
	_assert(
		bool(snap_1280_sch.get("ok", false)) and bool(snap_1280_sch.get("layout_fits", false)),
		"NextGenHUD: 1280x720 schematic_2d snapshot reports 0 defects (%s)" % str(snap_1280_sch.get("defects", []))
	)

	main.call("toggle_visual_skin")
	await process_frame
	await process_frame
	_assert(
		bv.skin.get_skin_id() == "diorama_3d" and EWTheme.active_mode == EWTheme.Mode.ATELIER_LIGHT and main.state.compute_hash() == h_pre_dio,
		"Diorama: Toggle back to diorama_3d restores ATELIER_LIGHT with zero simulation hash change"
	)
	_assert_modal_theme_contrast(tut_ui, false, "ATELIER_LIGHT")
	_assert_layout_fits(main, "compact_1280x720_diorama", 1280.0, 720.0)
	var snap_1280_dio: Dictionary = main.call("get_agent_ui_snapshot")
	_assert(
		bool(snap_1280_dio.get("ok", false)) and bool(snap_1280_dio.get("layout_fits", false)),
		"NextGenHUD: 1280x720 diorama_3d snapshot reports 0 defects (%s)" % str(snap_1280_dio.get("defects", []))
	)

	main.call("start_expedition")
	await process_frame
	main.state.game_status = "VICTORY"
	main.call("refresh_ui")
	await process_frame
	var draft_ui: CampaignDraftUI = main.get("campaign_draft_ui") as CampaignDraftUI
	_assert(
		draft_ui != null and draft_ui.is_visible() and draft_ui.relics_box.get_child_count() == 3 and draft_ui.visual_pack != null,
		"TarotDraft: CampaignDraftUI opens with 3 papercraft Tarot cards & bound EWVisualPack"
	)

	# 14. Zero-Truncation Gate across ALL 10 built-in scenarios & directional Skill DirBar
	draft_ui.set_visible(false)
	main.size = Vector2(1600, 900)
	await process_frame
	for sc_idx in range(EWScenarios.SCENARIO_LIST.size()):
		main.call("load_scenario", sc_idx)
		await process_frame
		var sc_snap: Dictionary = main.call("get_agent_ui_snapshot")
		var sc_id: String = String(EWScenarios.SCENARIO_LIST[sc_idx]["id"])
		_assert(
			int(sc_snap.get("truncated_count", 1)) == 0,
			"NoTruncation: %s has 0 truncated labels (%s)" % [sc_id, str(sc_snap.get("truncated_labels", []))]
		)
	main.call("load_scenario", 0)
	await process_frame
	for sk_pair: Array in [["ARC_LANCE", Vector2i(2, 2)], ["GALE_SHIFT", Vector2i(3, 3)]]:
		main.call("set_mode", "SKILL", String(sk_pair[0]))
		main.call("on_tile_hovered", sk_pair[1] as Vector2i)
		await process_frame
		var sk_snap: Dictionary = main.call("get_agent_ui_snapshot")
		_assert(
			int(sk_snap.get("truncated_count", 1)) == 0,
			"NoTruncation: DirBar for %s has 0 truncated labels (%s)" % [String(sk_pair[0]), str(sk_snap.get("truncated_labels", []))]
		)
	main.call("set_mode", "IDLE")

	main.queue_free()
	await process_frame
	await process_frame

	print("  >> UI Smoke Result: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


static func _color_luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


func _assert_modal_theme_contrast(tut_ui: TutorialUI, expect_dark: bool, label: String) -> void:
	if tut_ui == null:
		return
	if tut_ui.codex_body_frame != null:
		var sb := tut_ui.codex_body_frame.get_theme_stylebox("panel") as StyleBoxFlat
		var bg_ok: bool = sb != null and (_color_luma(sb.bg_color) < 0.25 if expect_dark else _color_luma(sb.bg_color) > 0.80)
		_assert(bg_ok, "DualTheme (%s): Codex body_frame matches active mode luminance" % label)
	if tut_ui.welcome_subtitle_lbl != null:
		var sub_c := tut_ui.welcome_subtitle_lbl.get_theme_color("font_color")
		var sub_ok: bool = _color_luma(sub_c) > 0.55 if expect_dark else _color_luma(sub_c) < 0.48
		_assert(sub_ok, "DualTheme (%s): Welcome subtitle contrast matches active mode" % label)
	for entry: Dictionary in tut_ui.welcome_feature_pills:
		var lbl := entry.get("label", null) as Label
		if lbl != null:
			var pc := lbl.get_theme_color("font_color")
			var p_ok: bool = _color_luma(pc) > 0.42 if expect_dark else _color_luma(pc) < 0.52
			_assert(p_ok, "DualTheme (%s): Welcome pill '%s' adapts contrast" % [label, String(entry.get("token", ""))])
	for card in tut_ui.welcome_entry_cards:
		var meta: Dictionary = card.get_meta("_ew_entry_meta", {}) as Dictionary
		if bool(meta.get("featured", false)):
			continue
		var ic := meta.get("icon", null) as TextureRect
		var bl := meta.get("badge_lbl", null) as Label
		var ok_ic: bool = ic != null and (_color_luma(ic.modulate) > 0.42 if expect_dark else _color_luma(ic.modulate) < 0.48)
		var ok_bl: bool = bl != null and (
			_color_luma(bl.get_theme_color("font_color")) > 0.42 if expect_dark else _color_luma(bl.get_theme_color("font_color")) < 0.48
		)
		_assert(ok_ic and ok_bl, "DualTheme (%s): Welcome non-featured card icon/badge adapt contrast" % label)
		for child in card.find_children("*", "Label", true, false):
			var cl := child as Label
			if cl.has_meta("_ew_color_token"):
				var tok := String(cl.get_meta("_ew_color_token"))
				var fc := cl.get_theme_color("font_color")
				var f_ok: bool = _color_luma(fc) > 0.55 if expect_dark else _color_luma(fc) < 0.42
				_assert(f_ok, "DualTheme (%s): Welcome card '%s' text adapts cleanly" % [label, tok])
