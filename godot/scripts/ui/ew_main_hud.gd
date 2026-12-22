class_name EWMainHUD
extends RefCounted

## ELEMENT WARS v5 - Museum-Grade Floating Atelier HUD & Runtime Agent UI Introspector
## Pairs warm cotton-vellum & deep Prussian-lacquer antique-brass 9-slice plates with
## bespoke vector SVG icons, static SIL OFL 1.1 typography, hero plaques, and tactile
## circular papercraft skill medallion tiles.

static var _scaled_icon_cache: Dictionary = {}


static func get_scaled_icon(pack: EWVisualPack, visual_key: String, px_size: int) -> Texture2D:
	if pack == null or visual_key == "":
		return null
	var src: Texture2D = pack.get_texture(visual_key)
	if src == null:
		return null
	var cache_key := "%s@%d@%d" % [visual_key, px_size, src.get_instance_id()]
	if _scaled_icon_cache.has(cache_key):
		return _scaled_icon_cache[cache_key] as Texture2D
	var img: Image = src.get_image()
	if img == null or img.is_empty():
		return null
	var copy: Image = img.duplicate() as Image
	if copy.is_compressed():
		copy.decompress()
	copy.resize(px_size, px_size, Image.INTERPOLATE_LANCZOS)
	var out := ImageTexture.create_from_image(copy)
	_scaled_icon_cache[cache_key] = out
	return out


static func clear_container(box: Node) -> void:
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()


static func _mk_box(
	parent: Node, vertical: bool, sep: int, node_name: String = "",
	mouse_ignore: bool = false, flags_h: int = -1, flags_v: int = -1
) -> BoxContainer:
	var box: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	if node_name != "":
		box.name = node_name
	if sep >= 0:
		box.add_theme_constant_override("separation", sep)
	if mouse_ignore:
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if flags_h >= 0:
		box.size_flags_horizontal = flags_h
	if flags_v >= 0:
		box.size_flags_vertical = flags_v
	parent.add_child(box)
	return box


static func _mk_panel(
	parent: Node, node_name: String, variation: StringName,
	flags_h: int = -1, flags_v: int = -1, clip: bool = false
) -> PanelContainer:
	var p := PanelContainer.new()
	if node_name != "":
		p.name = node_name
	if variation != &"":
		p.theme_type_variation = variation
	if flags_h >= 0:
		p.size_flags_horizontal = flags_h
	if flags_v >= 0:
		p.size_flags_vertical = flags_v
	p.clip_contents = clip
	parent.add_child(p)
	return p


static func _mk_lbl(
	parent: Node, text: String, font_sz: int, color_token: String = "",
	node_name: String = "", tip: String = "", font_override: Font = null
) -> Label:
	var lb := EWTheme.make_label(text, font_sz, color_token, node_name)
	if font_override != null:
		lb.add_theme_font_override("font", font_override)
	if tip != "":
		lb.tooltip_text = tip
	parent.add_child(lb)
	return lb


static func _mk_btn(
	parent: Node, label: String, tip: String, on_press: Callable,
	node_name: String = "", font_sz: int = EWTheme.FONT_SMALL,
	variation: StringName = &"ButtonGhost", color_token: String = "",
	icon_name: String = "", icon_px: int = 14
) -> Button:
	var btn := EWTheme.make_button(label, on_press, tip, color_token, variation, font_sz, false, node_name)
	if icon_name != "":
		EWUICraft.apply_btn_icon(btn, icon_name, icon_px, color_token if color_token != "" else "text")
	parent.add_child(btn)
	return btn


static func _mk_icon_btn(
	parent: Node, icon_name: String, tip: String, on_press: Callable,
	node_name: String = "", tint_tok: String = "subtle", toggle: bool = false
) -> Button:
	var btn := Button.new()
	if node_name != "":
		btn.name = node_name
	btn.text = ""
	btn.tooltip_text = tip
	btn.toggle_mode = toggle
	btn.theme_type_variation = &"ButtonGhost"
	btn.custom_minimum_size = Vector2(28, 28)
	EWUICraft.apply_btn_icon(btn, icon_name, 15, tint_tok)
	if on_press.is_valid():
		if toggle:
			btn.toggled.connect(on_press)
		else:
			btn.pressed.connect(on_press)
	attach_tactile_motion(btn, 1.07, 0.93)
	parent.add_child(btn)
	return btn


static func _mk_toggle(
	parent: Node, label: String, tip: String, on_toggle: Callable,
	node_name: String = "", font_sz: int = EWTheme.FONT_CAPTION,
	color_token: String = "", icon_name: String = "", icon_px: int = 14
) -> Button:
	var btn := _mk_btn(parent, label, tip, Callable(), node_name, font_sz, &"ButtonGhost", color_token, icon_name, icon_px)
	btn.toggle_mode = true
	if on_toggle.is_valid():
		btn.toggled.connect(on_toggle)
	return btn


static func attach_tactile_motion(btn: BaseButton, hover_sc: float = 1.038, press_sc: float = 0.955) -> void:
	if btn == null or EWStorage.is_headless():
		return
	btn.resized.connect(func() -> void:
		btn.pivot_offset = btn.size * 0.5
	)
	var tween_to := func(sc: float, dur: float, trans: Tween.TransitionType) -> void:
		if not is_instance_valid(btn) or not btn.is_inside_tree():
			return
		btn.pivot_offset = btn.size * 0.5
		var old: Variant = btn.get_meta("_tactile_tw", null)
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
		var tw := btn.create_tween()
		tw.set_ease(Tween.EASE_OUT)
		tw.set_trans(trans)
		tw.tween_property(btn, "scale", Vector2(sc, sc), dur)
		btn.set_meta("_tactile_tw", tw)
	btn.mouse_entered.connect(func() -> void:
		if not btn.disabled:
			tween_to.call(hover_sc, 0.14, Tween.TRANS_BACK)
	)
	btn.mouse_exited.connect(func() -> void:
		tween_to.call(1.0, 0.13, Tween.TRANS_CUBIC)
	)
	btn.button_down.connect(func() -> void:
		if not btn.disabled:
			tween_to.call(press_sc, 0.06, Tween.TRANS_QUAD)
	)
	btn.button_up.connect(func() -> void:
		var tgt := hover_sc if btn.is_hovered() and not btn.disabled else 1.0
		tween_to.call(tgt, 0.16, Tween.TRANS_BACK)
	)


static func set_modal_visible_animated(backdrop: Control, panel: Control, vis: bool, prev_tw: Tween) -> Tween:
	if prev_tw != null and prev_tw.is_valid():
		prev_tw.kill()
	if backdrop != null:
		backdrop.visible = vis
	if panel != null:
		panel.visible = vis
	if vis and not EWStorage.is_headless() and panel != null and panel.is_inside_tree():
		panel.pivot_offset = panel.size * 0.5
		panel.scale = Vector2(0.93, 0.93)
		panel.modulate.a = 0.0
		if backdrop != null:
			backdrop.modulate.a = 0.0
		var tw := panel.create_tween()
		tw.set_parallel(true)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK)
		tw.tween_property(panel, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC)
		if backdrop != null:
			tw.tween_property(backdrop, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_CUBIC)
		return tw
	if panel != null:
		panel.scale = Vector2.ONE
		panel.modulate.a = 1.0
	if backdrop != null:
		backdrop.modulate.a = 1.0
	return null


static func set_drawer_visible_animated(panel: Control, vis: bool, prev_tw: Tween) -> Tween:
	if prev_tw != null and prev_tw.is_valid():
		prev_tw.kill()
	if panel == null:
		return null
	if not vis or EWStorage.is_headless() or not panel.is_inside_tree():
		panel.visible = vis
		panel.scale = Vector2.ONE
		panel.modulate.a = 1.0
		return null
	panel.visible = true
	panel.pivot_offset = Vector2(panel.size.x, 0.0)
	panel.scale = Vector2(0.96, 0.96)
	panel.modulate.a = 0.0
	var tw := panel.create_tween()
	tw.set_parallel(true)
	tw.set_ease(Tween.EASE_OUT)
	tw.set_trans(Tween.TRANS_QUINT)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.14)
	tw.tween_property(panel, "modulate:a", 1.0, 0.12)
	return tw


static func _add_action_btn(
	parent: Node, label: String, tip: String, on_press: Callable,
	node_name: String = "", opts: Dictionary = {}
) -> Button:
	var btn := _mk_btn(parent, label, tip, on_press, node_name, int(opts.get("font_sz", EWTheme.FONT_SMALL)), &"")
	btn.disabled = bool(opts.get("disabled", false))
	if bool(opts.get("active", false)):
		btn.add_theme_color_override("font_color", opts.get("active_col", Color(1.0, 0.94, 0.72)))
	if bool(opts.get("glow", false)):
		btn.theme_type_variation = &"ButtonTutorialGlow"
	else:
		var idle_var: StringName = opts.get("variation", &"")
		if idle_var != &"":
			btn.theme_type_variation = idle_var
	attach_tactile_motion(btn, 1.045, 0.945)
	return btn


static func _mk_spacer(parent: Node) -> void:
	var sp := Control.new()
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(sp)


static func build_ui(main: MainController) -> VBoxContainer:
	main.grow_horizontal = Control.GROW_DIRECTION_END
	main.grow_vertical = Control.GROW_DIRECTION_END
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.clip_contents = true

	var bg := ColorRect.new()
	bg.name = "Backdrop"
	EWTheme.bind_color(bg, "bg", "color")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.add_child(bg)

	main.board_view = BoardView.new()
	main.board_view.name = "BoardView"
	main.board_view.ui_font = EWTheme.create_num_font()
	main.board_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.board_view.tile_hovered.connect(main.on_tile_hovered)
	main.board_view.tile_clicked.connect(main.on_tile_clicked)
	main.board_view.tile_drag_aimed.connect(main.on_tile_drag_aimed)
	main.board_view.tile_drag_released.connect(main.on_tile_drag_released)
	main.board_view.aim_cycle_requested.connect(main.on_aim_cycle_requested)
	main.board_view.tile_drag_painted.connect(func(coord: Vector2i, btn_idx: int) -> void:
		if main.sandbox_open and main.sandbox_editing:
			main.sandbox_panel.apply_brush(coord, btn_idx)
	)
	main.add_child(main.board_view)

	var root_margin := MarginContainer.new()
	root_margin.name = "RootMargin"
	root_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: Array in [["margin_left", 10], ["margin_right", 10], ["margin_top", 8], ["margin_bottom", 8]]:
		root_margin.add_theme_constant_override(String(side[0]), int(side[1]))
	main.add_child(root_margin)
	main.root_margin = root_margin

	var root_vbox: VBoxContainer = _mk_box(
		root_margin, true, 8, "RootVBox", true, Control.SIZE_EXPAND_FILL, Control.SIZE_EXPAND_FILL
	) as VBoxContainer
	_build_top_capsules(main, root_vbox)

	var mid_layer := Control.new()
	mid_layer.name = "MidLayer"
	mid_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_layer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_layer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(mid_layer)

	var mid_h: HBoxContainer = _mk_box(mid_layer, false, 10, "MidHBox", true) as HBoxContainer
	mid_h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_left_cluster(main, mid_h)
	var coach_slot := _build_center_board(main, mid_h)
	_build_right_cluster(main, mid_h, mid_layer)
	_build_bottom_dock(main, root_vbox)

	main.campaign_draft_ui.build_into(main)
	main.campaign_overlay = main.campaign_draft_ui.overlay
	main.campaign_overlay.name = "CampaignDraftOverlay"
	main.lbl_camp_sub = main.campaign_draft_ui.lbl_sub
	main.campaign_draft_ui.draft_confirmed.connect(func(rid: String, _hid: String) -> void:
		main.selected_draft_relic = rid
		main.confirm_campaign_draft()
	)
	main.campaign_draft_ui.rest_chosen.connect(main.rest_campaign_stage)
	return coach_slot


static func _build_top_capsules(main: MainController, root_vbox: VBoxContainer) -> void:
	var top_row := _mk_box(root_vbox, false, 5, "TopFloatingRow", true, Control.SIZE_EXPAND_FILL)

	# Capsule 1 (Top-Left): Engraved EW5 Crest + Academy/Expedition + Stage Selector
	var nav_cap := _mk_panel(top_row, "TopNavCapsule", &"PanelRibbon", Control.SIZE_SHRINK_BEGIN)
	main.top_nav_capsule = nav_cap
	var nav_h := _mk_box(nav_cap, false, 3, "TopNavBar")

	var crest_h := _mk_box(nav_h, false, 4, "LogoCrest", true)
	crest_h.add_child(EWUICraft.make_icon_rect("star_crest", 14.0, Color(0.76, 0.54, 0.14)))
	var lbl_logo := _mk_lbl(crest_h, "EW5", EWTheme.FONT_BODY, "gold", "LblLogo", "ELEMENT WARS v5 · 萬物律動", EWTheme.create_display_font())
	lbl_logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nav_h.add_child(VSeparator.new())

	main.btn_tutorial = _mk_btn(
		nav_h, "學院", "6 堂互動微戰役",
		func() -> void: main.tutorial_ui.show_lesson_picker(main.tutorial_completed_map),
		"BtnTutorial", EWTheme.FONT_CAPTION, &"ButtonGhost", "success", "academy", 14
	)
	main.btn_expedition = _mk_btn(
		nav_h, "遠征", "開始四關連續遠征戰役 (序列 9→6)", main.start_expedition,
		"BtnExpedition", EWTheme.FONT_CAPTION, &"ButtonGhost", "gold", "blades", 14
	)
	main.btn_continue_run = _mk_btn(
		nav_h, "繼續", "讀取上次自動儲存的遠征進度", func() -> void: main.resume_expedition(),
		"BtnContinueRun", EWTheme.FONT_CAPTION, &"ButtonGhost", "cyan", "play", 12
	)
	main.btn_continue_run.visible = EWStorage.has_active_run()

	main.scenario_opt = OptionButton.new()
	main.scenario_opt.name = "ScenarioSelector"
	EWTheme.configure_bounded_option(main.scenario_opt, 162.0)
	main.scenario_opt.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
	main.scenario_opt.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	main.rebuild_scenario_dropdown()
	main.scenario_opt.item_selected.connect(func(idx: int) -> void:
		main.exit_tutorial_mode()
		main.campaign.active = false
		main.load_scenario(idx)
	)
	nav_h.add_child(main.scenario_opt)

	_mk_icon_btn(nav_h, "restart", "重新開始本關", func() -> void:
		if main.tutorial_active:
			main.start_tutorial_lesson(main.tutorial_lesson_id)
		elif main.campaign.active:
			main.apply_loaded_state(main.campaign.build_current_stage_state())
		else:
			main.load_scenario(main.current_scenario_idx),
		"BtnRestartStage", "subtle"
	)

	_mk_spacer(top_row)

	# Capsule 2 (Top-Center): Deep Prussian-Lacquer Astrolabe Status Bar (10:1 contrast on ALL 3 biomes!)
	var stat_cap := _mk_panel(top_row, "TopStatusCapsule", &"PanelLacquer", Control.SIZE_SHRINK_CENTER)
	main.top_status_capsule = stat_cap
	var stat_h := _mk_box(stat_cap, false, 6, "TopStatusBar")
	stat_h.alignment = BoxContainer.ALIGNMENT_CENTER

	main.lbl_sequence = _mk_lbl(stat_h, "", EWTheme.FONT_CAPTION, "", "LblSequence", "", EWTheme.create_bold_font())
	main.lbl_sequence.add_theme_color_override("font_color", Color(0.98, 0.86, 0.48))
	main.lbl_biome = _mk_lbl(stat_h, "", EWTheme.FONT_CAPTION, "", "LblBiome", "", EWTheme.create_bold_font())
	main.lbl_round_beat = _mk_lbl(stat_h, "", EWTheme.FONT_CAPTION, "", "LblRoundBeat", "", EWTheme.create_bold_font())
	main.lbl_round_beat.add_theme_color_override("font_color", Color(0.95, 0.94, 0.90))
	stat_h.add_child(VSeparator.new())

	var wind_h := _mk_box(stat_h, false, 4, "WindGroup")
	wind_h.add_child(EWUICraft.make_icon_rect("wind", 13.0, Color(0.56, 0.90, 1.0)))
	main.lbl_wind = _mk_lbl(wind_h, "", EWTheme.FONT_CAPTION, "", "LblWind", "", EWTheme.create_bold_font())
	main.lbl_wind.add_theme_color_override("font_color", Color(0.68, 0.93, 1.0))
	main.btn_flip_wind = _mk_btn(
		stat_h, "逆風", "裝備《2-54 逆風風鈴》每輪免費反轉戰場風向",
		main.on_flip_wind_pressed, "BtnFlipWind", EWTheme.FONT_MICRO, &"ButtonActive"
	)
	main.btn_flip_wind.visible = false
	stat_h.add_child(VSeparator.new())

	var flux_h := _mk_box(stat_h, false, 5, "FluxGroup")
	main.flux_pips_box = _mk_box(flux_h, false, 3, "FluxPipsBox", true) as HBoxContainer
	main.lbl_flux = _mk_lbl(flux_h, "", EWTheme.FONT_CAPTION, "", "LblFlux", "", EWTheme.create_bold_font())
	main.lbl_flux.add_theme_color_override("font_color", Color(1.0, 0.89, 0.46))

	_mk_spacer(top_row)

	# Capsule 3 (Top-Right): Tactile Utility Tool Pill (Zero Raw Emojis!)
	var tool_cap := _mk_panel(top_row, "TopToolsCapsule", &"PanelRibbon", Control.SIZE_SHRINK_END)
	main.top_tools_capsule = tool_cap
	var tool_h := _mk_box(tool_cap, false, 2, "TopToolsBar")

	main.btn_pulse_preview = _mk_toggle(
		tool_h, "脈搏", "開關 Beat 3 世界脈搏箭頭預覽 [P]",
		func(on: bool) -> void:
			main.board_view.show_pulse_preview = on
			if on and main.tutorial_active:
				main.tutorial_ui_flags["pulse_previewed"] = true
				main.sync_tutorial_guidance()
			main.refresh_pulse_preview()
			main.board_view.queue_redraw(),
		"BtnPulsePreview", EWTheme.FONT_CAPTION, "text", "pulse", 14
	)
	main.btn_codex = _mk_btn(
		tool_h, "圖鑑", "開啟隨身物質與規則圖鑑 [H]",
		func() -> void: main.tutorial_ui.toggle_codex(),
		"BtnCodex", EWTheme.FONT_CAPTION, &"ButtonGhost", "cyan", "codex", 14
	)
	tool_h.add_child(VSeparator.new())
	main.btn_sandbox = _mk_icon_btn(tool_h, "quill", "開發者沙盒關卡編輯器 [F2]", main.on_sandbox_toggled, "BtnSandbox", "subtle", true)
	main.btn_skin_toggle = _mk_icon_btn(
		tool_h, "cube_3d", "切換 3D 日光立體紙雕劇場 / 2D 戰術藍圖視圖 [V]",
		main.toggle_visual_skin, "BtnSkinToggle", "gold"
	)
	main.btn_mute = _mk_icon_btn(
		tool_h, "sound_on", "開關程序合成音效",
		func(off: bool) -> void:
			if main.is_syncing_chrome():
				return
			main.settings.audio_muted = off
			main.settings.save_to_disk()
			main.on_settings_changed(),
		"BtnMute", "subtle", true
	)
	_mk_icon_btn(tool_h, "fullscreen", "切換全螢幕 [F11]", main.toggle_fullscreen, "BtnFullscreen", "subtle")
	main.btn_settings = _mk_icon_btn(
		tool_h, "gear", "系統設定、主選單與退出 [Esc]",
		func() -> void: main.settings.toggle_modal(), "BtnSettings", "subtle"
	)
	main.btn_quit = _mk_icon_btn(
		tool_h, "close", EWLocale.t("tip_quit"),
		func() -> void: main.settings.show_quit_confirm(), "BtnQuit", "danger"
	)


static func _build_left_cluster(main: MainController, mid_h: HBoxContainer) -> void:
	var left_col := _mk_box(mid_h, true, 6, "LeftCluster", true, -1, Control.SIZE_EXPAND_FILL)
	left_col.custom_minimum_size = Vector2(228, 0)

	# (a) Objective Card with deep lacquer nameplate strip
	main.objective_card = _mk_panel(left_col, "ObjectiveCard", &"PanelFloat", -1, Control.SIZE_SHRINK_BEGIN, true)
	var obj_v := _mk_box(main.objective_card, true, 5)
	var obj_hdr := EWUICraft.make_header_strip("target", "戰術目標", false)
	var obj_hdr_box: HBoxContainer = obj_hdr.get_child(0) as HBoxContainer
	main.btn_hint_toggle = Button.new()
	main.btn_hint_toggle.name = "BtnHintToggle"
	main.btn_hint_toggle.tooltip_text = "展開 / 收合戰術與解謎提示"
	main.btn_hint_toggle.custom_minimum_size = Vector2(22, 18)
	main.btn_hint_toggle.flat = true
	EWUICraft.apply_btn_icon(main.btn_hint_toggle, "hint", 13)
	EWUICraft.sync_btn_icon_tint(main.btn_hint_toggle, Color(1.0, 0.86, 0.42))
	main.btn_hint_toggle.pressed.connect(func() -> void:
		main.puzzle_hint_revealed = not main.puzzle_hint_revealed
		main.refresh_ui()
	)
	main.btn_hint_toggle.visible = false
	obj_hdr_box.add_child(main.btn_hint_toggle)
	obj_v.add_child(obj_hdr)

	main.lbl_objective = _mk_lbl(obj_v, "", EWTheme.FONT_CAPTION, "text", "LblObjective")
	EWTheme.configure_wrapped_label(main.lbl_objective)
	main.lbl_objective.add_theme_constant_override("line_spacing", 3)
	main.lbl_objective.custom_minimum_size = Vector2(1, 0)

	main.lbl_hint = _mk_lbl(obj_v, "", EWTheme.FONT_MICRO, "sky", "LblHint")
	EWTheme.configure_wrapped_label(main.lbl_hint)
	main.lbl_hint.add_theme_constant_override("line_spacing", 3)
	main.lbl_hint.custom_minimum_size = Vector2(1, 0)
	main.lbl_hint.visible = false

	# (b) Floating Hero Portrait Squad Plaques
	main.squad_card = _mk_panel(left_col, "SquadCard", &"PanelFloat", -1, Control.SIZE_SHRINK_BEGIN, true)
	var sq_v := _mk_box(main.squad_card, true, 5)
	sq_v.add_child(EWUICraft.make_header_strip("crown", "出戰小隊", false))
	main.hero_cards_box = _mk_box(sq_v, true, 5, "HeroCardsBox", false, Control.SIZE_EXPAND_FILL) as VBoxContainer

	# (c) Compact Enemy Threat Chip Card (Crimson Enamel Header!)
	main.intent_card = _mk_panel(left_col, "IntentCard", &"PanelFloat", -1, Control.SIZE_SHRINK_BEGIN, true)
	var int_v := _mk_box(main.intent_card, true, 4)
	int_v.add_child(EWUICraft.make_header_strip("blades", "敵方預告", true))

	var int_scroll := ScrollContainer.new()
	int_scroll.name = "IntentScroll"
	int_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	int_scroll.custom_minimum_size = Vector2(0, 44)
	int_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	int_v.add_child(int_scroll)
	main.intent_scroll = int_scroll
	main.intent_list_box = _mk_box(int_scroll, true, 3, "IntentListBox", false, Control.SIZE_EXPAND_FILL) as VBoxContainer


static func build_hero_medallion(
	slot_num: int, h: EWState.BodyEntity, tooltip_txt: String,
	is_selected: bool, tut_glow: bool, vpack: EWVisualPack, on_press: Callable
) -> Button:
	var btn := Button.new()
	btn.name = "BtnHero_" + h.id
	btn.tooltip_text = tooltip_txt
	btn.custom_minimum_size = Vector2(0, 58)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(on_press)
	btn.theme_type_variation = (
		&"ButtonTutorialGlow" if tut_glow else (&"ButtonHeroCardActive" if is_selected else &"ButtonHeroCard")
	)
	attach_tactile_motion(btn, 1.022, 0.975)

	var dark_card := is_selected or EWTheme.active_mode == EWTheme.Mode.BLUEPRINT_DARK
	var hero_accent := EWUICraft.hero_accent_color(h.archetype)
	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: Array in [["margin_left", 5], ["margin_right", 6], ["margin_top", 4], ["margin_bottom", 4]]:
		pad.add_theme_constant_override(String(side[0]), int(side[1]))
	btn.add_child(pad)

	var row := _mk_box(pad, false, 8, "", true)
	var pframe := PanelContainer.new()
	pframe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pframe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pframe.custom_minimum_size = Vector2(48, 48)
	pframe.add_theme_stylebox_override("panel", EWTheme.make_box(
		Color(0.08, 0.12, 0.19, 0.96) if dark_card else Color(0.95, 0.92, 0.86, 0.98),
		Color(0.98, 0.82, 0.36) if is_selected else hero_accent,
		2 if is_selected else 1, 7, 1, 1
	))
	# Wrap portrait + overlay slot badge in a plain Control so PanelContainer never stretches the badge!
	var pwrap := Control.new()
	pwrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pwrap.custom_minimum_size = Vector2(44, 44)
	pframe.add_child(pwrap)

	var port_ico := get_scaled_icon(vpack, "portrait." + h.archetype.to_lower(), 44)
	if port_ico != null:
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.texture = port_ico
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pwrap.add_child(tr)
	else:
		# Crisp geometric vector class emblem fallback (zero empty boxes in Blueprint 2D mode!)
		var ec := CenterContainer.new()
		ec.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ec.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ec.add_child(EWUICraft.make_icon_rect(EWUICraft.hero_emblem_name(h.archetype), 28.0, hero_accent.lightened(0.24)))
		pwrap.add_child(ec)

	# Miniature corner slot-index jewel badge (1 / 2 / 3)
	var slot_badge := PanelContainer.new()
	slot_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_badge.position = Vector2(0, 0)
	slot_badge.add_theme_stylebox_override("panel", EWTheme.make_box(
		Color(0.09, 0.14, 0.23, 0.96),
		Color(0.96, 0.80, 0.36) if is_selected else hero_accent, 1, 4, 0, 3
	))
	var sl := Label.new()
	sl.text = str(slot_num)
	sl.add_theme_font_override("font", EWTheme.create_bold_font())
	sl.add_theme_font_size_override("font_size", 9)
	sl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.58))
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_badge.add_child(sl)
	pwrap.add_child(slot_badge)
	row.add_child(pframe)

	var info_v := _mk_box(row, true, 4, "", true, Control.SIZE_EXPAND_FILL, Control.SIZE_SHRINK_CENTER)
	var top_r := _mk_box(info_v, false, 4, "", true)

	var lbl_n := _mk_lbl(
		top_r, h.display_name.split("·")[0].strip_edges(), EWTheme.FONT_BODY, "", "", "",
		EWTheme.create_serif_font()
	)
	lbl_n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_n.add_theme_color_override(
		"font_color",
		Color(1.0, 0.93, 0.68) if is_selected else EWTheme.col("text")
	)
	EWTheme.configure_clipped_label(lbl_n, true)

	# Dual tactile action jewel pips (high contrast on BOTH dark navy & warm ivory cards!)
	var mv_ready := not h.moved_this_turn
	var ac_ready := not h.acted_this_turn
	var mv_on_col := Color(0.42, 0.88, 1.0) if dark_card else Color(0.04, 0.44, 0.64)
	var ac_on_col := Color(1.0, 0.84, 0.30) if dark_card else Color(0.76, 0.46, 0.02)
	var pip_off_col := Color(0.55, 0.58, 0.66, 0.38) if dark_card else Color(0.48, 0.45, 0.40, 0.36)
	var pip_h := _mk_box(top_r, false, 3, "", true)
	pip_h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pip_h.add_child(EWUICraft.make_icon_rect("boot", 12.0, mv_on_col if mv_ready else pip_off_col))
	pip_h.add_child(EWUICraft.make_icon_rect("star_crest", 12.0, ac_on_col if ac_ready else pip_off_col))

	# Beveled HP bar + Bold tabular HP readout + Shield Armor badge
	var bot_r := _mk_box(info_v, false, 5, "", true)
	var bar_w := 62.0
	var bar_h := 7.0
	var bar_bg := PanelContainer.new()
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar_bg.custom_minimum_size = Vector2(bar_w + 2.0, bar_h + 2.0)
	bar_bg.add_theme_stylebox_override("panel", EWTheme.make_box(
		Color(0.08, 0.11, 0.16, 0.88),
		Color(0.76, 0.62, 0.34, 0.68), 1, 3, 1, 1
	))
	var fill_holder := Control.new()
	fill_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill_holder.custom_minimum_size = Vector2(bar_w, bar_h)
	bar_bg.add_child(fill_holder)
	var hp_ratio := clampf(float(h.hp) / float(maxi(1, h.max_hp)), 0.0, 1.0)
	var bar_fill := ColorRect.new()
	bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_fill.color = Color(0.22, 0.80, 0.48) if hp_ratio > 0.45 else Color(0.92, 0.28, 0.26)
	bar_fill.size = Vector2(bar_w * hp_ratio, bar_h)
	fill_holder.add_child(bar_fill)
	# Subtle segment ticks inside HP bar
	if h.max_hp > 1 and h.max_hp <= 12:
		for pi in range(1, h.max_hp):
			var tick := ColorRect.new()
			tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tick.color = Color(0.05, 0.08, 0.12, 0.42)
			tick.position = Vector2(bar_w * (float(pi) / float(h.max_hp)), 0.0)
			tick.size = Vector2(1.0, bar_h)
			fill_holder.add_child(tick)
	bot_r.add_child(bar_bg)

	var lbl_hp := _mk_lbl(
		bot_r, "%d/%d" % [h.hp, h.max_hp], EWTheme.FONT_MICRO, "", "", "",
		EWTheme.create_bold_font()
	)
	lbl_hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_hp.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96) if dark_card else EWTheme.col("text"))

	if h.armor > 0:
		var ar_h := _mk_box(bot_r, false, 1, "", true)
		ar_h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ar_h.add_child(EWUICraft.make_icon_rect("shield", 11.0, Color(0.46, 0.78, 1.0) if dark_card else Color(0.12, 0.42, 0.68)))
		var lbl_ar := _mk_lbl(ar_h, str(h.armor), EWTheme.FONT_MICRO, "", "", "", EWTheme.create_bold_font())
		lbl_ar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl_ar.add_theme_color_override("font_color", Color(0.68, 0.88, 1.0) if dark_card else Color(0.10, 0.36, 0.60))

	if not h.relic_ids.is_empty() and EWTypes.RELICS.has(String(h.relic_ids[0])):
		var rl_h := _mk_box(bot_r, false, 1, "", true)
		rl_h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var rl_col := Color(0.98, 0.82, 0.34) if dark_card else Color(0.74, 0.46, 0.04)
		rl_h.add_child(EWUICraft.make_icon_rect("flux", 9.0, rl_col))
		if h.relic_ids.size() > 1:
			var r_lbl := _mk_lbl(rl_h, "+%d" % (h.relic_ids.size() - 1), 9, "", "", "", EWTheme.create_bold_font())
			r_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r_lbl.add_theme_color_override("font_color", rl_col)
	return btn


static func build_intent_chip(row_data: Dictionary) -> Control:
	## Sculpted threat chip row for the left Enemy Forecast card (zero OS emojis!).
	var canceled := bool(row_data.get("canceled", false))
	var bg := Color(0.08, 0.24, 0.16, 0.14) if canceled else Color(0.68, 0.14, 0.20, 0.10)
	var br := Color(0.16, 0.56, 0.32, 0.62) if canceled else Color(0.76, 0.22, 0.28, 0.42)
	if EWTheme.active_mode == EWTheme.Mode.BLUEPRINT_DARK:
		bg = Color(0.08, 0.28, 0.18, 0.42) if canceled else Color(0.38, 0.10, 0.14, 0.48)
		br = Color(0.32, 0.88, 0.52, 0.68) if canceled else Color(0.96, 0.38, 0.44, 0.56)

	var pc := PanelContainer.new()
	pc.tooltip_text = String(row_data.get("tooltip", row_data.get("text", "")))
	pc.mouse_filter = Control.MOUSE_FILTER_PASS
	pc.add_theme_stylebox_override("panel", EWTheme.make_box(bg, br, 1, 5, 3, 6))

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(h)

	# Order badge (#1 / #2 / #3)
	var ord_bg := Color(0.12, 0.46, 0.26, 0.96) if canceled else Color(0.58, 0.11, 0.18, 0.96)
	var ord_b := PanelContainer.new()
	ord_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ord_b.add_theme_stylebox_override("panel", EWTheme.make_box(ord_bg, Color(0.94, 0.78, 0.42, 0.78), 1, 4, 0, 4))
	var ord_l := Label.new()
	ord_l.text = "#%d" % int(row_data.get("order", 1))
	ord_l.add_theme_font_override("font", EWTheme.create_bold_font())
	ord_l.add_theme_font_size_override("font_size", 10)
	ord_l.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88))
	ord_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ord_b.add_child(ord_l)
	h.add_child(ord_b)

	var name_l := Label.new()
	name_l.text = String(row_data.get("short_name", ""))
	name_l.add_theme_font_override("font", EWTheme.create_bold_font())
	name_l.add_theme_font_size_override("font_size", EWTheme.FONT_MICRO)
	name_l.add_theme_color_override("font_color", EWTheme.col("text"))
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	EWTheme.configure_clipped_label(name_l, true)
	h.add_child(name_l)

	var ic_name := String(row_data.get("icon_name", "sword"))
	var ic_col: Color = row_data.get("color", EWTheme.col("danger"))
	if ic_name != "":
		h.add_child(EWUICraft.make_icon_rect(ic_name, 12.0, ic_col))

	var val_l := Label.new()
	val_l.text = String(row_data.get("threat_short", ""))
	val_l.add_theme_font_override("font", EWTheme.create_bold_font())
	val_l.add_theme_font_size_override("font_size", EWTheme.FONT_MICRO)
	val_l.add_theme_color_override("font_color", ic_col)
	val_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(val_l)
	return pc


static func _build_center_board(main: MainController, mid_h: HBoxContainer) -> VBoxContainer:
	var center_v := _mk_box(mid_h, true, 6, "CenterColumn", true, Control.SIZE_EXPAND_FILL, Control.SIZE_EXPAND_FILL)
	center_v.custom_minimum_size = Vector2(360, 0)

	var coach_margin := MarginContainer.new()
	coach_margin.name = "TutorialCoachMargin"
	coach_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coach_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coach_margin.add_theme_constant_override("margin_right", 242)
	center_v.add_child(coach_margin)

	var coach_slot: VBoxContainer = _mk_box(
		coach_margin, true, -1, "TutorialCoachSlot", true, Control.SIZE_EXPAND_FILL
	) as VBoxContainer

	var board_holder := Control.new()
	board_holder.name = "BoardHolder"
	board_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_v.add_child(board_holder)

	var sync_safe := func() -> void: main.sync_board_safe_rect(board_holder)
	board_holder.resized.connect(sync_safe)
	board_holder.item_rect_changed.connect(sync_safe)
	main.call_deferred("sync_board_safe_rect", board_holder)

	# Chain Callout Royal Banner (deep navy-gold lacquer seal!)
	var banner_margin := MarginContainer.new()
	banner_margin.name = "ChainBannerMargin"
	banner_margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	banner_margin.add_theme_constant_override("margin_top", 12)
	banner_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_holder.add_child(banner_margin)
	var banner_center := CenterContainer.new()
	banner_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_margin.add_child(banner_center)

	main.chain_banner = _mk_panel(banner_center, "ChainBanner", &"PanelBanner")
	main.chain_banner.visible = false
	main.chain_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ban_v := _mk_box(main.chain_banner, true, 2, "", true)
	main.lbl_chain_banner = _mk_lbl(ban_v, "", EWTheme.FONT_HEADING, "", "LblChainBanner", "", EWTheme.create_display_font())
	main.lbl_chain_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main.lbl_chain_banner.add_theme_color_override("font_color", Color(1.0, 0.90, 0.56))
	ban_v.add_child(EWUICraft.make_ornament_divider(8.0, 0.85))

	# Standard Victory / Defeat Modal
	var res_m := EWTheme.create_modal(board_holder, Vector2(420, 210), &"PanelModal", EWTheme.COLOR_BACKDROP_LIGHT, false)
	main.result_backdrop = res_m["backdrop"]
	main.result_overlay = res_m["panel"]
	main.result_overlay.name = "ResultOverlay"
	main.result_overlay.visible = false
	var ro_v: VBoxContainer = res_m["body"]
	main.lbl_result_title = _mk_lbl(ro_v, "", EWTheme.FONT_HEADING, "", "LblResultTitle", "", EWTheme.create_display_font())
	main.lbl_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ro_v.add_child(EWUICraft.make_ornament_divider(12.0, 0.90))
	main.lbl_result_desc = _mk_lbl(ro_v, "", EWTheme.FONT_BODY, "text", "LblResultDesc")
	main.lbl_result_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	EWTheme.configure_wrapped_label(main.lbl_result_desc)
	var ro_btns := _mk_box(ro_v, false, 12)
	ro_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	main.btn_result_primary = _mk_btn(ro_btns, "再戰本關", "", main.on_result_primary_pressed, "BtnResultPrimary", EWTheme.FONT_SMALL, &"ButtonEndTurn")
	main.btn_result_secondary = _mk_btn(ro_btns, "下一個關卡 →", "", main.on_result_secondary_pressed, "BtnResultSecondary", EWTheme.FONT_SMALL, &"")
	return coach_slot


static func _build_right_cluster(main: MainController, mid_h: HBoxContainer, mid_layer: Control) -> void:
	var right_col := _mk_box(mid_layer, true, 5, "RightCluster", true)
	right_col.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right_col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right_col.grow_vertical = Control.GROW_DIRECTION_END

	main.inspector_pill = _mk_panel(right_col, "InspectorPill", &"PanelLacquer", Control.SIZE_SHRINK_END, Control.SIZE_SHRINK_BEGIN)
	main.btn_inspector_toggle = _mk_toggle(
		main.inspector_pill, "檢視 · 日誌",
		"釘選或展開右側格點物質檢視與因果日誌（懸停棋盤亦會自動浮現）",
		func(on: bool) -> void:
			main.inspector_pinned = on
			main.btn_inspector_toggle.text = "收合檢視" if on else "檢視 · 日誌"
			EWUICraft.apply_btn_icon(main.btn_inspector_toggle, "chevron_up" if on else "info", 13)
			EWUICraft.sync_btn_icon_tint(main.btn_inspector_toggle, Color(0.98, 0.85, 0.46))
			main.sync_right_inspector_visibility(),
		"BtnInspectorToggle", EWTheme.FONT_MICRO, "", "info", 13
	)
	main.btn_inspector_toggle.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	main.btn_inspector_toggle.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.78))
	EWUICraft.sync_btn_icon_tint(main.btn_inspector_toggle, Color(0.98, 0.85, 0.46))

	main.right_panel = _mk_panel(
		right_col, "RightSidebar", &"PanelFloat", Control.SIZE_SHRINK_END, Control.SIZE_SHRINK_BEGIN, true
	)
	main.right_panel.custom_minimum_size = Vector2(236, 0)
	main.right_panel.visible = false
	var right_v := _mk_box(main.right_panel, true, 5, "RightVBox")

	right_v.add_child(EWUICraft.make_header_strip("info", "格點物質檢視", false))
	main.lbl_tile_info = _mk_rtl(right_v, "LblTileInfo", 48.0)

	right_v.add_child(EWUICraft.make_header_strip("pulse", "未來預演 (含脈搏)", false))
	main.lbl_preview_info = _mk_rtl(right_v, "LblPreviewInfo", 48.0)

	var log_hdr_strip := EWUICraft.make_header_strip("codex", "因果日誌", false)
	var log_hdr_h: HBoxContainer = log_hdr_strip.get_child(0) as HBoxContainer
	var btn_log_toggle := _mk_toggle(log_hdr_h, "展開", "", Callable(), "BtnLogToggle", 10)
	btn_log_toggle.flat = true
	btn_log_toggle.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	right_v.add_child(log_hdr_strip)

	main.log_box = _mk_rtl(right_v, "LogBox", 112.0)
	main.log_box.scroll_following = true
	main.log_box.visible = false
	btn_log_toggle.toggled.connect(func(on: bool) -> void:
		main.log_box.visible = on
		btn_log_toggle.text = "收合" if on else "展開"
		if on:
			main.inspector_pinned = true
			if main.btn_inspector_toggle != null:
				main.btn_inspector_toggle.button_pressed = true
		main.sync_right_inspector_visibility()
	)

	main.sandbox_panel = SandboxPanel.new()
	main.sandbox_panel.name = "SandboxPanel"
	main.sandbox_panel.visible = false
	main.sandbox_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.sandbox_panel.state_modified.connect(main.refresh_ui)
	main.sandbox_panel.toggle_playtest_requested.connect(main.on_sandbox_playtest_toggle)
	main.sandbox_panel.level_loaded.connect(main.apply_loaded_state)
	main.sandbox_panel.custom_levels_changed.connect(main.rebuild_scenario_dropdown)
	main.sandbox_panel.brush_changed.connect(func(lbl: String) -> void:
		main.board_view.sandbox_brush_label = lbl
		main.board_view.queue_redraw()
	)
	main.sandbox_panel.request_log.connect(main.append_log)
	mid_h.add_child(main.sandbox_panel)


static func _mk_rtl(parent: Node, node_name: String, min_h: float) -> RichTextLabel:
	var rtl := RichTextLabel.new()
	rtl.name = node_name
	EWTheme.configure_scrollable_rich_text(rtl, min_h, 1.0)
	rtl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	parent.add_child(rtl)
	return rtl


static func _build_bottom_dock(main: MainController, root_vbox: VBoxContainer) -> void:
	var bot_row := _mk_box(root_vbox, false, -1, "BottomCenterRow", true, Control.SIZE_EXPAND_FILL)
	bot_row.alignment = BoxContainer.ALIGNMENT_CENTER

	main.bottom_deck_panel = _mk_panel(bot_row, "BottomDeckPanel", &"PanelDock", Control.SIZE_SHRINK_CENTER)
	var bot_h := _mk_box(main.bottom_deck_panel, false, 10, "BottomDeck")
	var deck_v := _mk_box(bot_h, true, 5, "", false, Control.SIZE_EXPAND_FILL, Control.SIZE_SHRINK_CENTER)

	main.action_bar = HFlowContainer.new()
	main.action_bar.name = "ActionBar"
	main.action_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.action_bar.add_theme_constant_override("h_separation", 4)
	main.action_bar.add_theme_constant_override("v_separation", 4)
	deck_v.add_child(main.action_bar)

	main.dir_bar = _mk_box(deck_v, false, 6, "DirBar", false, Control.SIZE_EXPAND_FILL) as HBoxContainer
	main.dir_bar.visible = false

	bot_h.add_child(VSeparator.new())
	var ctrl_h := _mk_box(bot_h, false, 6, "TurnControls", false, -1, Control.SIZE_SHRINK_CENTER)

	# Undo / Reset compact stacked buttons
	var util_v := _mk_box(ctrl_h, true, 3, "UndoResetStack")
	main.btn_undo = _mk_btn(util_v, "悔棋", "免費悔棋一步 [Z]", main.on_undo, "BtnUndo", EWTheme.FONT_MICRO, &"", "text", "undo", 12)
	main.btn_undo.custom_minimum_size = Vector2(68, 22)
	attach_tactile_motion(main.btn_undo, 1.04, 0.94)
	main.btn_reset_turn = _mk_btn(util_v, "重置", "重置本回合至回合初 [R]", main.on_reset_turn, "BtnResetTurn", EWTheme.FONT_MICRO, &"", "text", "restart", 12)
	main.btn_reset_turn.custom_minimum_size = Vector2(68, 22)
	attach_tactile_motion(main.btn_reset_turn, 1.04, 0.94)

	# Signature Royal Navy & Embossed Champagne-Gold End Turn Seal
	main.btn_end_turn = _mk_btn(
		ctrl_h, "結束回合",
		"結束回合 [Space] → 脈搏與敵勢結算（懸停可預演完整結果）",
		main.on_end_turn, "BtnEndTurn", EWTheme.FONT_BODY, &"ButtonEndTurn"
	)
	main.btn_end_turn.add_theme_font_override("font", EWTheme.create_serif_font())
	main.btn_end_turn.custom_minimum_size = Vector2(118, 50)
	# Space keycap micro-label anchored cleanly near bottom center inside seal button
	var sp_lbl := Label.new()
	sp_lbl.text = "SPACE"
	sp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sp_lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	sp_lbl.offset_top = -14
	sp_lbl.offset_bottom = -3
	sp_lbl.add_theme_font_override("font", EWTheme.create_bold_font())
	sp_lbl.add_theme_font_size_override("font_size", 8)
	sp_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.48, 0.78))
	sp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.btn_end_turn.add_child(sp_lbl)

	attach_tactile_motion(main.btn_end_turn, 1.036, 0.95)
	main.btn_end_turn.mouse_entered.connect(func() -> void:
		main.end_turn_hovered = true
		main.update_hover_preview()
	)
	main.btn_end_turn.mouse_exited.connect(func() -> void:
		main.end_turn_hovered = false
		main.update_hover_preview()
	)


static func sync_bottom_dock_width(main: MainController) -> void:
	if main.action_bar == null:
		return
	var desired_w := 0.0
	var count := 0
	for ch in main.action_bar.get_children():
		if ch is Control and (ch as Control).visible:
			desired_w += (ch as Control).get_combined_minimum_size().x
			count += 1
	if count > 1:
		desired_w += float(count - 1) * 4.0
	var vp_w := main.size.x if main.size.x > 400.0 else 1600.0
	main.action_bar.custom_minimum_size.x = clampf(desired_w + 6.0, 420.0, maxf(380.0, vp_w - 300.0))


static func refresh_action_bar(main: MainController) -> void:
	clear_container(main.action_bar)
	clear_container(main.dir_bar)

	var st: EWState = main.state
	var sel_id: String = main.selected_hero_id
	if st == null or sel_id == "" or not st.bodies.has(sel_id):
		return
	var h: EWState.BodyEntity = st.bodies[sel_id]
	var tut_step: Dictionary = main.get_active_tutorial_step() if (main.tutorial_active and not main.tutorial_stuck_now) else {}
	var tut_hero: String = String(tut_step.get("hint_hero", ""))
	var tut_act: String = String(tut_step.get("hint_action", ""))
	var hero_ok := (tut_hero == "" or tut_hero == sel_id)
	var locked: bool = main.is_animating or st.game_status != "PLAYING"
	var vpack: EWVisualPack = main.visual_pack

	var mv_active := main.active_mode == "MOVE"
	var mv_btn := EWUICraft.build_skill_tile(
		"移動 %d" % EWQueries.get_body_move_budget(h), "M", null, "boot",
		Color(0.18, 0.66, 0.88),
		"[M] 直接點選棋盤淡藍格即可移動；短按右鍵取消；右鍵/中鍵拖曳旋轉俯仰；Shift+拖曳平移；滾輪縮放；[Home] 復位",
		{"disabled": locked or h.moved_this_turn, "active": mv_active, "glow": hero_ok and tut_act == "MOVE" and not mv_active, "min_w": 72.0},
		func() -> void: main.set_mode("MOVE"), "BtnActionMove"
	)
	attach_tactile_motion(mv_btn, 1.04, 0.94)
	main.action_bar.add_child(mv_btn)

	var fs_active := main.active_mode == "FLUX_SHIFT"
	var fs_btn := EWUICraft.build_skill_tile(
		"靈步", "F", null, "move_step",
		Color(0.90, 0.68, 0.14),
		"[F] 消耗 1 靈能額外微調 1 格（移動後也可直接點選相鄰金框格！）",
		{"disabled": locked or st.flux < 1, "active": fs_active, "glow": hero_ok and tut_act == "FLUX_SHIFT" and not fs_active, "flux_cost": 1, "min_w": 66.0},
		func() -> void: main.set_mode("FLUX_SHIFT"), "BtnActionFluxShift"
	)
	attach_tactile_motion(fs_btn, 1.04, 0.94)
	main.action_bar.add_child(fs_btn)

	main.action_bar.add_child(VSeparator.new())

	var skill_order: Array[String] = []
	for s in h.skills:
		if not EWTypes.SKILLS[s]["is_catalyst"]:
			skill_order.append(s)
	skill_order.append("SHOVE")
	for s in h.skills:
		if EWTypes.SKILLS[s]["is_catalyst"]:
			skill_order.append(s)

	var hotkeys: Array[String] = ["Q", "W", "E", "C"]
	var want_sid := tut_act.substr(6) if tut_act.begins_with("SKILL:") else (
		tut_act.substr(10) if tut_act.begins_with("SKILL_EMP:") else ""
	)
	for i in range(skill_order.size()):
		var sid := skill_order[i]
		var sk: Dictionary = EWTypes.SKILLS[sid]
		var is_cat: bool = sk["is_catalyst"]
		var hk: String = hotkeys[i] if i < hotkeys.size() else ""
		var sname := EWLocale.skill_name(sid)
		var label := (
			"%s×%d" % [sname.replace(" [速投·1靈]", "").replace(" [1◆]", ""), h.catalysts_left]
			if is_cat else sname
		)
		var can_use := not locked and (
			h.catalysts_left > 0 and not h.catalyst_used_this_turn and st.flux >= 1
			if is_cat else not h.acted_this_turn
		)
		var is_sel: bool = main.active_mode == "SKILL" and main.active_skill_id == sid
		var coin_ico := get_scaled_icon(vpack, String(sk.get("visual_key", "")), 44)
		var acc_col: Color = vpack.get_skill_color(sid) if vpack != null else EWTheme.col("gold")
		var sk_vec := _fallback_skill_icon(String(sk.get("style_key", "")))
		var sb := EWUICraft.build_skill_tile(
			label, hk, coin_ico, sk_vec, acc_col,
			"[%s] %s · %s\n%s" % [hk, String(sk["verb"]), String(sk["desc"]), String(sk["empower_desc"])],
			{
				"disabled": not can_use, "active": is_sel,
				"glow": hero_ok and want_sid == sid and not is_sel,
				"flux_cost": 1 if is_cat else 0, "min_w": 84.0,
			},
			func() -> void: main.set_mode("SKILL", sid), "BtnSkill_" + sid
		)
		attach_tactile_motion(sb, 1.045, 0.945)
		main.action_bar.add_child(sb)

	if st.sequence_rank <= 7:
		main.action_bar.add_child(VSeparator.new())
		var ow_verb: int = int(EWTypes.HERO_OVERWATCH_VERB.get(h.archetype, EWTypes.Verb.SPARK))
		var ow_active := main.active_mode == "OVERWATCH"
		var ow_btn := EWUICraft.build_skill_tile(
			"延時·%s" % EWTypes.VERB_NAMES[ow_verb], "T", null, "rune",
			Color(0.76, 0.56, 0.96),
			"[T] 序列7：耗1靈免主行動（駐留2輪），敵方踏入、推入、增援現身或出手時即時攔截！",
			{
				"disabled": locked or st.overwatch_used_this_turn or st.flux < 1, "active": ow_active,
				"sequence": true, "flux_cost": 1, "glow": hero_ok and tut_act == "OVERWATCH" and not ow_active,
				"min_w": 80.0,
			},
			func() -> void: main.set_mode("OVERWATCH"), "BtnActionOverwatch"
		)
		attach_tactile_motion(ow_btn, 1.04, 0.94)
		main.action_bar.add_child(ow_btn)

	if st.sequence_rank <= 6:
		var lw_active := main.active_mode == "REWRITE_LAW"
		var lw_btn := EWUICraft.build_skill_tile(
			"轉律", "L", null, "law_rewrite",
			Color(0.84, 0.58, 1.0),
			"[L] 序列6：每輪1次免主行動，耗1靈於英雄4格內臨時改寫一格材質（導電牆／易碎破壁／鍍金屬）1輪！",
			{
				"disabled": locked or st.law_rewrite_used or st.flux < 1, "active": lw_active,
				"sequence": true, "flux_cost": 1, "glow": tut_act == "REWRITE_LAW" and not lw_active,
				"min_w": 64.0,
			},
			func() -> void: main.set_mode("REWRITE_LAW"), "BtnActionRewriteLaw"
		)
		attach_tactile_motion(lw_btn, 1.04, 0.94)
		main.action_bar.add_child(lw_btn)

	_refresh_sub_bar(main, tut_act)
	sync_bottom_dock_width(main)


static func _fallback_skill_icon(style_key: String) -> String:
	match style_key.to_upper():
		"SPARK": return "spark"
		"HEAT": return "flame"
		"FROST": return "frost"
		"BLIGHT": return "blight"
		"GUST": return "wind"
		"MAGNET": return "magnet"
		"WATER": return "blight"
		"OIL": return "flame"
		"METAL": return "shield"
		_: return "sword"


static func _refresh_sub_bar(main: MainController, tut_act: String) -> void:
	var st: EWState = main.state
	if main.active_mode == "REWRITE_LAW":
		main.dir_bar.visible = true
		_mk_lbl(main.dir_bar, "轉律法則", EWTheme.FONT_MICRO, "purple", "", "", EWTheme.create_bold_font())
		for lk in [EWTypes.LawKind.CONDUCTIVE, EWTypes.LawKind.BRITTLE, EWTypes.LawKind.METALLIC]:
			_add_action_btn(
				main.dir_bar, EWTypes.LAW_NAMES[lk], "",
				func() -> void:
					main.chosen_law_kind = lk
					main.recompute_highlights()
					main.refresh_action_bar()
					main.update_hover_preview(),
				"BtnLaw_" + str(lk),
				{
					"active": main.chosen_law_kind == lk,
					"active_col": Color(0.92, 0.78, 1.0),
					"variation": &"ButtonActive" if main.chosen_law_kind == lk else &"",
					"font_sz": EWTheme.FONT_MICRO,
				}
			)
	elif main.active_mode == "SKILL" and EWTypes.SKILLS.has(main.active_skill_id):
		main.dir_bar.visible = true
		var sk: Dictionary = EWTypes.SKILLS[main.active_skill_id]
		if sk["can_empower"]:
			main.btn_empower = _mk_toggle(
				main.dir_bar,
				"增幅 (+1靈)" if st.sequence_rank <= 8 else "序8解鎖增幅",
				String(sk["empower_desc"]),
				func(on: bool) -> void:
					main.empower_on = on
					main.board_view.drag_aim_enabled = EWQueries.skill_needs_dir(main.active_skill_id, main.empower_on)
					main.refresh_action_bar()
					main.update_hover_preview(),
				"BtnEmpower", EWTheme.FONT_MICRO, "", "spark", 12
			)
			main.btn_empower.theme_type_variation = (
				&"ButtonTutorialGlow" if (tut_act == "SKILL_EMP:" + main.active_skill_id and not main.empower_on)
				else (&"ButtonActive" if main.empower_on else &"Button")
			)
			main.btn_empower.button_pressed = main.empower_on
			main.btn_empower.disabled = st.flux < 1 or st.sequence_rank > 8
			main.dir_bar.add_child(EWUICraft.make_keycap("Shift", 9))

		var dmode := EWQueries.skill_dir_mode(main.active_skill_id, main.empower_on)
		if dmode == "AXIS_SIGN":
			_add_action_btn(
				main.dir_bar, "磁引：" + ("推遠(斥)" if main.magnet_push_mode else "拉近(吸)") + " [Tab/滾輪]",
				"同軸已磁化目標：隔空推／拉3格；近戰1格未磁化目標：充雷並擊退2格",
				func() -> void:
					main.magnet_push_mode = not main.magnet_push_mode
					main.refresh_action_bar()
					main.update_hover_preview(),
				"BtnMagnetMode", {"font_sz": EWTheme.FONT_MICRO}
			)
		elif dmode == "CARDINAL":
			main.board_view.hovered_aim_dir = main.chosen_dir
			_mk_lbl(main.dir_bar, "方向", EWTheme.FONT_MICRO, "subtle", "", "", EWTheme.create_bold_font())
			for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
				_add_action_btn(
					main.dir_bar, EWTypes.DIR_ARROWS[d], "",
					func() -> void:
						main.chosen_dir = d
						main.input_fsm.manual_dir_locked = true
						main.board_view.hovered_aim_dir = main.chosen_dir
						main.refresh_action_bar()
						main.update_hover_preview(),
					"BtnDir_" + String(EWSerializer.DIR_TO_STR.get(d, str(d))),
					{"active": main.chosen_dir == d, "variation": &"ButtonActive" if main.chosen_dir == d else &"", "font_sz": EWTheme.FONT_MICRO}
				)
			main.dir_bar.add_child(EWUICraft.make_keycap("Tab", 9))

		var lbl_sd := _mk_lbl(main.dir_bar, " " + String(sk["desc"]), EWTheme.FONT_MICRO)
		EWTheme.configure_clipped_label(lbl_sd, true)
		lbl_sd.add_theme_color_override("font_color", EWTheme.col("subtle"))
	else:
		main.dir_bar.visible = false


static func build_agent_ui_snapshot(main: MainController) -> Dictionary:
	var vp_size := main.size
	var controls: Dictionary = {}
	var defects: Array[String] = []
	var named_refs: Dictionary = {
		"RootMargin": main.root_margin, "BoardView": main.board_view,
		"TopNavCapsule": main.top_nav_capsule, "TopStatusCapsule": main.top_status_capsule,
		"TopToolsCapsule": main.top_tools_capsule, "ObjectiveCard": main.objective_card,
		"SquadCard": main.squad_card, "IntentCard": main.intent_card,
		"InspectorPill": main.inspector_pill, "BottomDeckPanel": main.bottom_deck_panel,
		"BtnTutorial": main.btn_tutorial, "BtnExpedition": main.btn_expedition,
		"BtnContinueRun": main.btn_continue_run, "ScenarioSelector": main.scenario_opt,
		"BtnPulsePreview": main.btn_pulse_preview, "BtnCodex": main.btn_codex,
		"BtnSandbox": main.btn_sandbox, "BtnSettings": main.btn_settings, "BtnQuit": main.btn_quit,
		"LblSequence": main.lbl_sequence, "LblBiome": main.lbl_biome,
		"LblRoundBeat": main.lbl_round_beat, "LblWind": main.lbl_wind, "LblFlux": main.lbl_flux,
		"RightSidebar": main.right_panel, "SandboxPanel": main.sandbox_panel,
		"ActionBar": main.action_bar, "DirBar": main.dir_bar,
		"BtnUndo": main.btn_undo, "BtnResetTurn": main.btn_reset_turn, "BtnEndTurn": main.btn_end_turn,
		"CoachPanel": main.tutorial_ui.coach_panel if main.tutorial_ui != null else null,
		"ResultOverlay": main.result_overlay, "CampaignDraftOverlay": main.campaign_overlay,
	}
	for cname in named_refs.keys():
		var ctrl: Control = named_refs[cname] as Control
		if ctrl == null:
			continue
		var vis := ctrl.is_visible_in_tree()
		var r := ctrl.get_global_rect()
		controls[cname] = {
			"visible": vis,
			"x": snappedf(r.position.x, 0.1), "y": snappedf(r.position.y, 0.1),
			"w": snappedf(r.size.x, 0.1), "h": snappedf(r.size.y, 0.1),
			"cx": snappedf(r.position.x + r.size.x * 0.5, 0.1),
			"cy": snappedf(r.position.y + r.size.y * 0.5, 0.1),
		}
		if vis:
			if r.size.x <= 0.5 or r.size.y <= 0.5:
				defects.append("Zero-size visible control: %s (%s)" % [cname, r.size])
			if r.position.x < -1.0 or r.position.y < -1.0 or r.end.x > vp_size.x + 1.5 or r.end.y > vp_size.y + 1.5:
				defects.append("Control %s overflows viewport %s: rect=%s" % [cname, vp_size, r])

	var hud_pairs: Array[Array] = [
		["CoachPanel", "InspectorPill"],
		["CoachPanel", "RightSidebar"],
		["TopNavCapsule", "TopStatusCapsule"],
		["TopStatusCapsule", "TopToolsCapsule"],
	]
	for pair: Array in hud_pairs:
		var a_ctrl: Control = named_refs.get(String(pair[0]), null) as Control
		var b_ctrl: Control = named_refs.get(String(pair[1]), null) as Control
		if a_ctrl != null and b_ctrl != null and a_ctrl.is_visible_in_tree() and b_ctrl.is_visible_in_tree():
			var inter := a_ctrl.get_global_rect().intersection(b_ctrl.get_global_rect())
			if inter.size.x > 1.0 and inter.size.y > 1.0:
				defects.append("HUD overlap: %s intersects %s (%s)" % [pair[0], pair[1], inter])

	var vp_area := maxf(1.0, vp_size.x * vp_size.y)
	var hud_area := 0.0
	for p: Control in [
		main.top_nav_capsule, main.top_status_capsule, main.top_tools_capsule,
		main.objective_card, main.squad_card, main.intent_card,
		main.inspector_pill, main.right_panel, main.sandbox_panel, main.bottom_deck_panel,
	]:
		if p != null and p.is_visible_in_tree():
			var pr := p.get_global_rect()
			hud_area += maxf(0.0, pr.size.x) * maxf(0.0, pr.size.y)

	var rm: Control = main.root_margin
	var min_sz: Vector2 = rm.get_combined_minimum_size() if rm != null else Vector2.ZERO
	var layout_fits: bool = (
		min_sz.x <= vp_size.x + 0.5 and min_sz.y <= vp_size.y + 0.5 and
		(rm == null or (rm.size.x <= vp_size.x + 0.5 and rm.size.y <= vp_size.y + 0.5))
	)
	if not layout_fits:
		defects.append("RootMargin min_size %s exceeds viewport %s" % [min_sz, vp_size])

	var truncated_labels: Array[String] = []
	_collect_truncated_controls(main, truncated_labels)
	if not truncated_labels.is_empty():
		defects.append("Truncated labels detected (%d): %s" % [truncated_labels.size(), ", ".join(truncated_labels)])
	var overlay_metrics: Dictionary = {"face_occlusion_count": 0, "face_occlusion_px": 0.0}
	var optical_metrics: Dictionary = {"subviewport_size": [0, 0], "dof_enabled": false, "sdfgi_enabled": false}
	if main.board_view != null and main.board_view.skin is EWDioramaSkin:
		var ds: EWDioramaSkin = main.board_view.skin as EWDioramaSkin
		overlay_metrics = ds.get_last_overlay_metrics()
		optical_metrics = ds.get_optical_telemetry()
	if int(overlay_metrics.get("face_occlusion_count", 0)) > 0:
		defects.append("Face occlusion detected: %d badge(s) (%.1f px)" % [
			int(overlay_metrics.get("face_occlusion_count", 0)),
			float(overlay_metrics.get("face_occlusion_px", 0.0)),
		])
	var ogg_cnt: int = int(main.audio.call("get_loaded_ogg_count")) if (main.audio != null and main.audio.has_method("get_loaded_ogg_count")) else 0

	var st := main.state
	var cam_info: Dictionary = main.board_view.get_camera_orbit() if main.board_view != null else {}
	return {
		"ok": defects.is_empty(),
		"viewport": {"w": snappedf(vp_size.x, 0.1), "h": snappedf(vp_size.y, 0.1)},
		"root_min_size": {"w": snappedf(min_sz.x, 0.1), "h": snappedf(min_sz.y, 0.1)},
		"layout_fits": layout_fits,
		"truncated_labels": truncated_labels,
		"truncated_count": truncated_labels.size(),
		"face_occlusion_count": int(overlay_metrics.get("face_occlusion_count", 0)),
		"face_occlusion_px": snappedf(float(overlay_metrics.get("face_occlusion_px", 0.0)), 0.1),
		"optical": optical_metrics,
		"audio_ogg_count": ogg_cnt,
		"hud_metrics": {
			"viewport_area": snappedf(vp_area, 1.0),
			"hud_panel_area": snappedf(hud_area, 1.0),
			"unobstructed_ratio": snappedf(clampf(1.0 - (hud_area / vp_area), 0.0, 1.0), 0.001),
		},
		"scenario_id": st.scenario_id if st != null else "",
		"round": st.round if st != null else 0,
		"beat": String(EWSerializer.BEAT_TO_STR.get(st.beat, "")) if st != null else "",
		"flux": st.flux if st != null else 0,
		"max_flux": st.config.max_flux if st != null else 0,
		"sequence_rank": st.sequence_rank if st != null else 0,
		"wind": String(EWSerializer.DIR_TO_STR.get(st.wind, "CALM")) if st != null else "",
		"ambient_temp": String(EWSerializer.AMB_TO_STR.get(st.ambient_temp, "TEMPERATE")) if st != null else "",
		"hero_count": st.get_heroes().size() if st != null else 0,
		"enemy_count": st.get_enemies().size() if st != null else 0,
		"intent_count": st.intents.size() if st != null else 0,
		"game_status": st.game_status if st != null else "",
		"state_hash": st.compute_hash() if st != null else 0,
		"state_hash_hex": st.compute_hash_hex() if st != null else "",
		"app_screen": main.app_flow.get_screen_name() if main.app_flow != null else "BATTLE",
		"skin_id": main.board_view.skin.get_skin_id() if (main.board_view != null and main.board_view.skin != null) else "",
		"locale": EWLocale.current_locale,
		"has_saved_run": EWStorage.has_active_run(),
		"campaign_active": main.campaign.active if main.campaign != null else false,
		"campaign_stage_index": main.campaign.stage_index if main.campaign != null else 0,
		"tutorial_active": main.tutorial_active,
		"sandbox_open": main.sandbox_open,
		"undo_depth": main.app_flow.undo_stack.size() if main.app_flow != null else 0,
		"command_log_len": main.app_flow.command_log.size() if main.app_flow != null else 0,
		"selected_hero_id": main.selected_hero_id,
		"active_mode": main.active_mode,
		"active_skill_id": main.active_skill_id,
		"empower_on": main.empower_on,
		"blocking_modal": main.has_blocking_modal(),
		"camera_orbit": {
			"yaw_offset_deg": snappedf(float(cam_info.get("yaw_offset_deg", 0.0)), 0.1),
			"pitch_offset_deg": snappedf(float(cam_info.get("pitch_offset_deg", 0.0)), 0.1),
			"zoom_factor": snappedf(float(cam_info.get("zoom_factor", 1.0)), 0.001),
		},
		"defects": defects,
		"controls": controls,
		"board_geometry": main.board_view.get_grid_geometry() if main.board_view != null else {},
	}


static func _collect_truncated_controls(node: Node, out: Array[String]) -> void:
	if node is Control:
		var c: Control = node as Control
		if not c.is_visible_in_tree():
			return
		var f: Font = c.get_theme_font("font")
		var fs: int = c.get_theme_font_size("font_size")
		if c is Label:
			var lb: Label = c as Label
			if lb.text != "":
				if lb.text.contains("...") or lb.text.contains("…"):
					out.append("%s:%s" % [lb.name, lb.text])
				elif lb.autowrap_mode == TextServer.AUTOWRAP_OFF and lb.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
					if f != null and lb.size.x > 4.0 and f.get_string_size(lb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > lb.size.x + 3.0:
						out.append("%s:%s" % [lb.name, lb.text])
		elif c is Button:
			var bt: Button = c as Button
			if bt.text != "":
				if bt.text.contains("...") or bt.text.contains("…"):
					out.append("%s:%s" % [bt.name, bt.text])
				elif bt.clip_text and f != null and bt.size.x > 4.0:
					var pad_w := 34.0 if (bt is OptionButton) else (float(bt.icon.get_width()) + 20.0 if bt.icon != null else 16.0)
					if f.get_string_size(bt.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > maxf(4.0, bt.size.x - pad_w) + 3.0:
						out.append("%s:%s" % [bt.name, bt.text])
	for ch in node.get_children():
		_collect_truncated_controls(ch, out)
