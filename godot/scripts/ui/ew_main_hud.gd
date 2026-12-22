class_name EWMainHUD
extends RefCounted

## ELEMENT WARS v5 - Next-Gen Minimalist Floating Artisan HUD & Runtime Agent UI Introspector
## Renders sleek smoked-obsidian frosted-glass capsules with champagne-gold hairline trim:
## 3 split floating top capsules, compact left objective/medallion/threat-chip cards,
## auto-collapsed top-right inspector pill, and a slim centered bottom command dock.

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
	node_name: String = "", tip: String = ""
) -> Label:
	var lb := EWTheme.make_label(text, font_sz, color_token, node_name)
	if tip != "":
		lb.tooltip_text = tip
	parent.add_child(lb)
	return lb


static func _mk_btn(
	parent: Node, label: String, tip: String, on_press: Callable,
	node_name: String = "", font_sz: int = EWTheme.FONT_SMALL,
	variation: StringName = &"ButtonGhost", color_token: String = ""
) -> Button:
	var btn := EWTheme.make_button(label, on_press, tip, color_token, variation, font_sz, false, node_name)
	parent.add_child(btn)
	return btn


static func _mk_toggle(
	parent: Node, label: String, tip: String, on_toggle: Callable,
	node_name: String = "", font_sz: int = EWTheme.FONT_SMALL, color_token: String = ""
) -> Button:
	var btn := _mk_btn(parent, label, tip, Callable(), node_name, font_sz, &"ButtonGhost", color_token)
	btn.toggle_mode = true
	if on_toggle.is_valid():
		btn.toggled.connect(on_toggle)
	return btn


static func attach_tactile_motion(btn: BaseButton, hover_sc: float = 1.038, press_sc: float = 0.955) -> void:
	## Tactile Japanese-craft micro-spring hover lift & press bounce (zero layout flow impact).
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
		panel.scale = Vector2(0.92, 0.92)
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
		btn.add_theme_color_override("font_color", opts.get("active_col", EWTheme.col("gold")))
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
	main.board_view.ui_font = main.ui_font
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
		root_margin, true, 6, "RootVBox", true, Control.SIZE_EXPAND_FILL, Control.SIZE_EXPAND_FILL
	) as VBoxContainer
	_build_top_capsules(main, root_vbox)

	var mid_layer := Control.new()
	mid_layer.name = "MidLayer"
	mid_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_layer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_layer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(mid_layer)

	var mid_h: HBoxContainer = _mk_box(mid_layer, false, 8, "MidHBox", true) as HBoxContainer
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
	var top_row := _mk_box(root_vbox, false, 6, "TopFloatingRow", true, Control.SIZE_EXPAND_FILL)

	# Capsule 1 (Top-Left): Emblem + Campaign/Academy + Stage Picker + Restart
	var nav_cap := _mk_panel(top_row, "TopNavCapsule", &"PanelRibbon", Control.SIZE_SHRINK_BEGIN)
	main.top_nav_capsule = nav_cap
	var nav_h := _mk_box(nav_cap, false, 4, "TopNavBar")

	_mk_lbl(nav_h, "✦ EW5", EWTheme.FONT_BODY, "gold", "LblLogo", "ELEMENT WARS v5 · 萬物律動")
	main.btn_tutorial = _mk_btn(
		nav_h, "📖 學院", "6 堂互動微戰役",
		func() -> void: main.tutorial_ui.show_lesson_picker(main.tutorial_completed_map),
		"BtnTutorial", EWTheme.FONT_SMALL, &"ButtonGhost", "success"
	)
	main.btn_expedition = _mk_btn(
		nav_h, "⚔ 遠征", "開始四關連續遠征戰役 (序列 9→6)", main.start_expedition,
		"BtnExpedition", EWTheme.FONT_SMALL, &"ButtonGhost", "gold"
	)
	main.btn_continue_run = _mk_btn(
		nav_h, "▶ 繼續遠征", "讀取上次自動儲存的遠征進度", func() -> void: main.resume_expedition(),
		"BtnContinueRun", EWTheme.FONT_SMALL, &"ButtonGhost", "cyan"
	)
	main.btn_continue_run.visible = EWStorage.has_active_run()

	main.scenario_opt = OptionButton.new()
	main.scenario_opt.name = "ScenarioSelector"
	EWTheme.configure_bounded_option(main.scenario_opt, 176.0)
	main.scenario_opt.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
	main.scenario_opt.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	main.rebuild_scenario_dropdown()
	main.scenario_opt.item_selected.connect(func(idx: int) -> void:
		main.exit_tutorial_mode()
		main.campaign.active = false
		main.load_scenario(idx)
	)
	nav_h.add_child(main.scenario_opt)

	_mk_btn(nav_h, "↺", "重新開始本關", func() -> void:
		if main.tutorial_active:
			main.start_tutorial_lesson(main.tutorial_lesson_id)
		elif main.campaign.active:
			main.apply_loaded_state(main.campaign.build_current_stage_state())
		else:
			main.load_scenario(main.current_scenario_idx),
		"BtnRestartStage"
	)

	_mk_spacer(top_row)

	# Capsule 2 (Top-Center): Sequence · Biome · Round/Beat · Wind · Flux Gem
	var stat_cap := _mk_panel(top_row, "TopStatusCapsule", &"PanelRibbon", Control.SIZE_SHRINK_CENTER)
	main.top_status_capsule = stat_cap
	var stat_h := _mk_box(stat_cap, false, 6, "TopStatusBar")

	main.lbl_sequence = _mk_lbl(stat_h, "", EWTheme.FONT_SMALL, "purple", "LblSequence")
	main.lbl_biome = _mk_lbl(stat_h, "", EWTheme.FONT_SMALL, "sky", "LblBiome")
	main.lbl_round_beat = _mk_lbl(stat_h, "", EWTheme.FONT_SMALL, "text", "LblRoundBeat")
	stat_h.add_child(VSeparator.new())
	main.lbl_wind = _mk_lbl(stat_h, "", EWTheme.FONT_SMALL, "cyan", "LblWind")
	main.btn_flip_wind = _mk_btn(
		stat_h, "逆風", "裝備《2-54 逆風風鈴》每輪免費反轉戰場風向",
		main.on_flip_wind_pressed, "BtnFlipWind", EWTheme.FONT_CAPTION
	)
	main.btn_flip_wind.visible = false
	stat_h.add_child(VSeparator.new())
	main.lbl_flux = _mk_lbl(stat_h, "", EWTheme.FONT_BODY, "gold", "LblFlux")

	_mk_spacer(top_row)

	# Capsule 3 (Top-Right): Utility Tool Pill
	var tool_cap := _mk_panel(top_row, "TopToolsCapsule", &"PanelRibbon", Control.SIZE_SHRINK_END)
	main.top_tools_capsule = tool_cap
	var tool_h := _mk_box(tool_cap, false, 4, "TopToolsBar")

	main.btn_pulse_preview = _mk_toggle(
		tool_h, "[P] 脈搏預覽", "開關 Beat 3 世界脈搏箭頭預覽 [P]",
		func(on: bool) -> void:
			main.board_view.show_pulse_preview = on
			if on and main.tutorial_active:
				main.tutorial_ui_flags["pulse_previewed"] = true
				main.sync_tutorial_guidance()
			main.refresh_pulse_preview()
			main.board_view.queue_redraw(),
		"BtnPulsePreview"
	)
	main.btn_codex = _mk_btn(
		tool_h, "[H] 圖鑑", "開啟隨身物質與規則圖鑑 [H]",
		func() -> void: main.tutorial_ui.toggle_codex(),
		"BtnCodex", EWTheme.FONT_SMALL, &"ButtonGhost", "cyan"
	)
	main.btn_sandbox = _mk_toggle(
		tool_h, "✎", "開發者沙盒關卡編輯器 [F2]", main.on_sandbox_toggled,
		"BtnSandbox", EWTheme.FONT_SMALL, "subtle"
	)
	main.btn_skin_toggle = _mk_btn(
		tool_h, "🎨", "切換 3D 日光立體紙雕劇場 / 2D 戰術藍圖視圖 [V]",
		main.toggle_visual_skin, "BtnSkinToggle"
	)
	main.btn_mute = _mk_toggle(
		tool_h, "🔊", "開關程序合成音效",
		func(off: bool) -> void:
			if main.is_syncing_chrome():
				return
			main.settings.audio_muted = off
			main.settings.save_to_disk()
			main.on_settings_changed(),
		"BtnMute"
	)
	_mk_btn(tool_h, "⛶", "切換全螢幕 [F11]", main.toggle_fullscreen, "BtnFullscreen")
	main.btn_settings = _mk_btn(
		tool_h, "⚙", "系統設定、主選單與退出 [Esc]",
		func() -> void: main.settings.toggle_modal(), "BtnSettings"
	)
	attach_tactile_motion(main.btn_settings, 1.06, 0.94)
	main.btn_quit = _mk_btn(
		tool_h, "✕", EWLocale.t("tip_quit"),
		func() -> void: main.settings.show_quit_confirm(),
		"BtnQuit", EWTheme.FONT_SMALL, &"ButtonGhost", "danger"
	)
	attach_tactile_motion(main.btn_quit, 1.06, 0.94)


static func _build_left_cluster(main: MainController, mid_h: HBoxContainer) -> void:
	var left_col := _mk_box(mid_h, true, 5, "LeftCluster", true, -1, Control.SIZE_EXPAND_FILL)
	left_col.custom_minimum_size = Vector2(216, 0)

	# (a) Compact Objective Crest + Inline Hint
	main.objective_card = _mk_panel(left_col, "ObjectiveCard", &"PanelFloat", -1, Control.SIZE_SHRINK_BEGIN, true)
	var obj_v := _mk_box(main.objective_card, true, 3)
	var obj_row := _mk_box(obj_v, false, 4)
	_mk_lbl(obj_row, "✦", EWTheme.FONT_CAPTION, "gold")

	main.lbl_objective = _mk_lbl(obj_row, "", EWTheme.FONT_CAPTION, "text", "LblObjective")
	EWTheme.configure_wrapped_label(main.lbl_objective)
	main.lbl_objective.custom_minimum_size = Vector2(1, 0)

	main.btn_hint_toggle = _mk_btn(
		obj_row, "💡", "展開 / 收合戰術與解謎提示",
		func() -> void:
			main.puzzle_hint_revealed = not main.puzzle_hint_revealed
			main.refresh_ui(),
		"BtnHintToggle", EWTheme.FONT_MICRO
	)
	main.btn_hint_toggle.visible = false

	main.lbl_hint = _mk_lbl(obj_v, "", EWTheme.FONT_MICRO, "sky", "LblHint")
	EWTheme.configure_wrapped_label(main.lbl_hint)
	main.lbl_hint.custom_minimum_size = Vector2(1, 0)
	main.lbl_hint.visible = false

	# (b) Floating Hero Portrait Squad Medallions
	main.squad_card = _mk_panel(left_col, "SquadCard", &"PanelFloat", -1, Control.SIZE_SHRINK_BEGIN, true)
	var sq_v := _mk_box(main.squad_card, true, 3)
	main.hero_cards_box = _mk_box(sq_v, true, 4, "HeroCardsBox", false, Control.SIZE_EXPAND_FILL) as VBoxContainer

	# (c) Compact Enemy Threat Chip Card
	main.intent_card = _mk_panel(left_col, "IntentCard", &"PanelFloat", -1, Control.SIZE_SHRINK_BEGIN, true)
	var int_v := _mk_box(main.intent_card, true, 3)
	var int_hdr := EWTheme.make_section_label("⚔ 敵方預告", "danger")
	int_hdr.add_theme_font_size_override("font_size", EWTheme.FONT_MICRO)
	int_v.add_child(int_hdr)

	var int_scroll := ScrollContainer.new()
	int_scroll.name = "IntentScroll"
	int_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	int_scroll.custom_minimum_size = Vector2(0, 44)
	int_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	int_v.add_child(int_scroll)
	main.intent_scroll = int_scroll
	main.intent_list_box = _mk_box(int_scroll, true, 2, "IntentListBox", false, Control.SIZE_EXPAND_FILL) as VBoxContainer


static func build_hero_medallion(
	slot_num: int, h: EWState.BodyEntity, tooltip_txt: String,
	is_selected: bool, tut_glow: bool, vpack: EWVisualPack, on_press: Callable
) -> Button:
	var btn := Button.new()
	btn.name = "BtnHero_" + h.id
	btn.tooltip_text = tooltip_txt
	btn.custom_minimum_size = Vector2(0, 54)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(on_press)
	btn.theme_type_variation = (
		&"ButtonTutorialGlow" if tut_glow else (&"ButtonHeroCardActive" if is_selected else &"ButtonHeroCard")
	)
	attach_tactile_motion(btn, 1.022, 0.975)

	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: Array in [["margin_left", 4], ["margin_right", 5], ["margin_top", 2], ["margin_bottom", 2]]:
		pad.add_theme_constant_override(String(side[0]), int(side[1]))
	btn.add_child(pad)

	var is_light := EWTheme.active_mode == EWTheme.Mode.ATELIER_LIGHT
	var row := _mk_box(pad, false, 7, "", true)
	var pframe := _mk_panel(row, "", &"", -1, Control.SIZE_SHRINK_CENTER)
	pframe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pframe.custom_minimum_size = Vector2(50, 50)
	pframe.add_theme_stylebox_override("panel", EWTheme.make_box(
		Color(0.95, 0.93, 0.88, 0.96) if is_light else Color(0.08, 0.10, 0.15, 0.92),
		EWTheme.col("gold") if is_selected else (Color(0.70, 0.56, 0.28, 0.72) if is_light else Color(0.76, 0.64, 0.38, 0.68)),
		2 if is_selected else 1, 6, 1, 1
	))

	var port_ico := get_scaled_icon(vpack, "portrait." + h.archetype.to_lower(), 46)
	if port_ico != null:
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.texture = port_ico
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(46, 46)
		pframe.add_child(tr)

	var info_v := _mk_box(row, true, 3, "", true, Control.SIZE_EXPAND_FILL, Control.SIZE_SHRINK_CENTER)
	var top_r := _mk_box(info_v, false, 3, "", true)

	var lbl_n := _mk_lbl(top_r, "%d %s" % [slot_num, h.display_name.split("·")[0].strip_edges()], EWTheme.FONT_SMALL)
	lbl_n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_n.add_theme_color_override("font_color", EWTheme.col("gold") if is_selected else EWTheme.col("text"))
	EWTheme.configure_clipped_label(lbl_n, true)

	var act_lbl := _mk_lbl(
		top_r, "%s%s" % ["●" if not h.moved_this_turn else "○", "✦" if not h.acted_this_turn else "·"], EWTheme.FONT_CAPTION
	)
	act_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	act_lbl.add_theme_color_override(
		"font_color", EWTheme.col("cyan") if (not h.moved_this_turn or not h.acted_this_turn) else EWTheme.col("muted")
	)

	var bot_r := _mk_box(info_v, false, 4, "", true)
	var bar_bg := _mk_panel(bot_r, "", &"", -1, Control.SIZE_SHRINK_CENTER)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.custom_minimum_size = Vector2(56, 7)
	bar_bg.add_theme_stylebox_override("panel", EWTheme.make_box(
		Color(0.20, 0.25, 0.32, 0.24) if is_light else Color(0.05, 0.07, 0.11, 0.90), Color.TRANSPARENT, 0, 3, 1, 1
	))

	var hp_ratio := clampf(float(h.hp) / float(maxi(1, h.max_hp)), 0.0, 1.0)
	var bar_fill_holder := Control.new()
	bar_fill_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_fill_holder.custom_minimum_size = Vector2(54, 5)
	bar_bg.add_child(bar_fill_holder)
	var bar_fill := ColorRect.new()
	bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_fill.color = Color(0.18, 0.64, 0.36) if (is_light and hp_ratio > 0.45) else (
		Color(0.20, 0.78, 0.46) if hp_ratio > 0.45 else Color(0.84, 0.24, 0.22)
	)
	bar_fill.size = Vector2(54.0 * hp_ratio, 5.0)
	bar_fill_holder.add_child(bar_fill)

	var stat_txt := "%d/%d%s" % [h.hp, h.max_hp, (" 🛡%d" % h.armor) if h.armor > 0 else ""]
	var lbl_hp := _mk_lbl(bot_r, stat_txt, EWTheme.FONT_MICRO)
	lbl_hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_hp.add_theme_color_override("font_color", EWTheme.col("subtle"))

	if not h.relic_ids.is_empty() and EWTypes.RELICS.has(String(h.relic_ids[0])):
		var extra := "+%d" % (h.relic_ids.size() - 1) if h.relic_ids.size() > 1 else ""
		var r_lbl := _mk_lbl(bot_r, "◈%s" % extra, EWTheme.FONT_MICRO)
		r_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r_lbl.add_theme_color_override("font_color", EWTheme.col("gold"))
	return btn


static func _build_center_board(main: MainController, mid_h: HBoxContainer) -> VBoxContainer:
	var center_v := _mk_box(mid_h, true, 6, "CenterColumn", true, Control.SIZE_EXPAND_FILL, Control.SIZE_EXPAND_FILL)
	center_v.custom_minimum_size = Vector2(360, 0)

	var coach_margin := MarginContainer.new()
	coach_margin.name = "TutorialCoachMargin"
	coach_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coach_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coach_margin.add_theme_constant_override("margin_right", 228)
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

	# Chain Callout Floating Banner
	var banner_margin := MarginContainer.new()
	banner_margin.name = "ChainBannerMargin"
	banner_margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	banner_margin.add_theme_constant_override("margin_top", 10)
	banner_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_holder.add_child(banner_margin)
	var banner_center := CenterContainer.new()
	banner_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_margin.add_child(banner_center)

	main.chain_banner = _mk_panel(banner_center, "ChainBanner", &"PanelBanner")
	main.chain_banner.visible = false
	main.chain_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.lbl_chain_banner = _mk_lbl(main.chain_banner, "", 0, "", "LblChainBanner")
	main.lbl_chain_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main.lbl_chain_banner.theme_type_variation = &"LabelHeading"

	# Standard Victory / Defeat Overlay
	var res_m := EWTheme.create_modal(board_holder, Vector2(390, 185), &"PanelModal", EWTheme.COLOR_BACKDROP_LIGHT, false)
	main.result_backdrop = res_m["backdrop"]
	main.result_overlay = res_m["panel"]
	main.result_overlay.name = "ResultOverlay"
	main.result_overlay.visible = false
	var ro_v: VBoxContainer = res_m["body"]
	main.lbl_result_title = _mk_lbl(ro_v, "", 0, "", "LblResultTitle")
	main.lbl_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main.lbl_result_title.theme_type_variation = &"LabelHeading"
	main.lbl_result_desc = _mk_lbl(ro_v, "", 0, "", "LblResultDesc")
	main.lbl_result_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	EWTheme.configure_wrapped_label(main.lbl_result_desc)
	var ro_btns := _mk_box(ro_v, false, 12)
	ro_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	main.btn_result_primary = _mk_btn(ro_btns, "再戰本關", "", main.on_result_primary_pressed, "BtnResultPrimary", 0, &"")
	main.btn_result_secondary = _mk_btn(ro_btns, "下一個關卡 →", "", main.on_result_secondary_pressed, "BtnResultSecondary", 0, &"")
	return coach_slot


static func _build_right_cluster(main: MainController, mid_h: HBoxContainer, mid_layer: Control) -> void:
	var right_col := _mk_box(mid_layer, true, 5, "RightCluster", true)
	right_col.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right_col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right_col.grow_vertical = Control.GROW_DIRECTION_END

	main.inspector_pill = _mk_panel(right_col, "InspectorPill", &"PanelStrip", Control.SIZE_SHRINK_END, Control.SIZE_SHRINK_BEGIN)
	main.btn_inspector_toggle = _mk_toggle(
		main.inspector_pill, "ⓘ 檢視 · 日誌 ▾",
		"釘選或展開右側格點物質檢視與因果日誌（懸停棋盤亦會自動浮現）",
		func(on: bool) -> void:
			main.inspector_pinned = on
			main.btn_inspector_toggle.text = "ⓘ 收合檢視 ▴" if on else "ⓘ 檢視 · 日誌 ▾"
			main.sync_right_inspector_visibility(),
		"BtnInspectorToggle", EWTheme.FONT_MICRO, "gold"
	)

	main.right_panel = _mk_panel(
		right_col, "RightSidebar", &"PanelFloat", Control.SIZE_SHRINK_END, Control.SIZE_SHRINK_BEGIN, true
	)
	main.right_panel.custom_minimum_size = Vector2(220, 0)
	main.right_panel.visible = false
	var right_v := _mk_box(main.right_panel, true, 4, "RightVBox")

	var lbl_tile_hdr := EWTheme.make_section_label("格點物質檢視")
	lbl_tile_hdr.add_theme_font_size_override("font_size", EWTheme.FONT_MICRO)
	right_v.add_child(lbl_tile_hdr)
	main.lbl_tile_info = _mk_rtl(right_v, "LblTileInfo", 44.0)

	right_v.add_child(HSeparator.new())
	var lbl_prev_hdr := EWTheme.make_section_label("未來預演 (含脈搏窺視)", "gold")
	lbl_prev_hdr.add_theme_font_size_override("font_size", EWTheme.FONT_MICRO)
	right_v.add_child(lbl_prev_hdr)
	main.lbl_preview_info = _mk_rtl(right_v, "LblPreviewInfo", 46.0)

	right_v.add_child(HSeparator.new())
	var log_hdr := _mk_box(right_v, false, 4)
	var lbl_log_t := EWTheme.make_section_label("因果日誌")
	lbl_log_t.add_theme_font_size_override("font_size", EWTheme.FONT_MICRO)
	lbl_log_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_hdr.add_child(lbl_log_t)

	var btn_log_toggle := _mk_toggle(log_hdr, "展開 ▾", "", Callable(), "BtnLogToggle", EWTheme.FONT_MICRO)
	main.log_box = _mk_rtl(right_v, "LogBox", 108.0)
	main.log_box.scroll_following = true
	main.log_box.visible = false
	btn_log_toggle.toggled.connect(func(on: bool) -> void:
		main.log_box.visible = on
		btn_log_toggle.text = "收合 ▴" if on else "展開 ▾"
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
	var bot_h := _mk_box(main.bottom_deck_panel, false, 8, "BottomDeck")
	var deck_v := _mk_box(bot_h, true, 4, "", false, Control.SIZE_EXPAND_FILL, Control.SIZE_SHRINK_CENTER)

	main.action_bar = HFlowContainer.new()
	main.action_bar.name = "ActionBar"
	main.action_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.action_bar.add_theme_constant_override("h_separation", 5)
	main.action_bar.add_theme_constant_override("v_separation", 4)
	deck_v.add_child(main.action_bar)

	main.dir_bar = _mk_box(deck_v, false, 5, "DirBar", false, Control.SIZE_EXPAND_FILL) as HBoxContainer
	main.dir_bar.visible = false

	bot_h.add_child(VSeparator.new())
	var ctrl_h := _mk_box(bot_h, false, 5, "TurnControls", false, -1, Control.SIZE_SHRINK_CENTER)

	main.btn_undo = _mk_btn(ctrl_h, "悔棋", "免費悔棋一步 [Z]", main.on_undo, "BtnUndo", EWTheme.FONT_CAPTION)
	attach_tactile_motion(main.btn_undo, 1.04, 0.94)
	main.btn_reset_turn = _mk_btn(
		ctrl_h, "重置", "重置本回合至回合初 [R]", main.on_reset_turn, "BtnResetTurn", EWTheme.FONT_CAPTION
	)
	attach_tactile_motion(main.btn_reset_turn, 1.04, 0.94)
	main.btn_end_turn = _mk_btn(
		ctrl_h, "結束回合",
		"結束回合 [Space] → 脈搏與敵勢結算（懸停可預演完整結果）",
		main.on_end_turn, "BtnEndTurn", EWTheme.FONT_SMALL, &"ButtonEndTurn"
	)
	attach_tactile_motion(main.btn_end_turn, 1.036, 0.95)
	main.btn_end_turn.custom_minimum_size = Vector2(118, 42)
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
		desired_w += float(count - 1) * 5.0
	var vp_w := main.size.x if main.size.x > 400.0 else 1600.0
	main.action_bar.custom_minimum_size.x = clampf(desired_w + 6.0, 380.0, maxf(360.0, vp_w - 430.0))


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

	var mv_active := main.active_mode == "MOVE"
	_add_action_btn(
		main.action_bar, "移動 %d" % EWQueries.get_body_move_budget(h),
		"[M] 直接點選棋盤淡藍格即可移動；短按右鍵取消；右鍵/中鍵拖曳旋轉俯仰；Shift+拖曳平移；滾輪縮放；[Home] 復位",
		func() -> void: main.set_mode("MOVE"), "BtnActionMove",
		{
			"disabled": locked or h.moved_this_turn, "active": mv_active, "active_col": EWTheme.col("cyan"),
			"glow": hero_ok and tut_act == "MOVE" and not mv_active,
			"variation": &"" if mv_active else &"ButtonGhost",
		}
	)
	var fs_active := main.active_mode == "FLUX_SHIFT"
	_add_action_btn(
		main.action_bar, "靈步 ◆",
		"[F] 消耗 1 靈能額外微調 1 格（移動後也可直接點選相鄰金框格！）",
		func() -> void: main.set_mode("FLUX_SHIFT"), "BtnActionFluxShift",
		{
			"disabled": locked or st.flux < 1, "active": fs_active,
			"glow": hero_ok and tut_act == "FLUX_SHIFT" and not fs_active,
			"variation": &"" if fs_active else &"ButtonGhost",
		}
	)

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
	var vpack: EWVisualPack = main.visual_pack
	for i in range(skill_order.size()):
		var sid := skill_order[i]
		var sk: Dictionary = EWTypes.SKILLS[sid]
		var is_cat: bool = sk["is_catalyst"]
		var hk: String = hotkeys[i] if i < hotkeys.size() else ""
		var sname := EWLocale.skill_name(sid)
		var label := (
			"%s×%d ◆" % [sname.replace(" [速投·1靈]", "").replace(" [1◆]", ""), h.catalysts_left]
			if is_cat else sname
		)
		var can_use := not locked and (
			h.catalysts_left > 0 and not h.catalyst_used_this_turn and st.flux >= 1
			if is_cat else not h.acted_this_turn
		)
		var is_sel: bool = main.active_mode == "SKILL" and main.active_skill_id == sid
		var sb := _add_action_btn(
			main.action_bar, label,
			"[%s] %s · %s\n%s" % [hk, String(sk["verb"]), String(sk["desc"]), String(sk["empower_desc"])],
			func() -> void: main.set_mode("SKILL", sid), "BtnSkill_" + sid,
			{
				"disabled": not can_use, "active": is_sel,
				"active_col": vpack.get_skill_color(sid) if vpack != null else EWTheme.col("gold"),
				"glow": hero_ok and want_sid == sid and not is_sel,
				"variation": &"ButtonActive" if is_sel else &"",
			}
		)
		var coin_ico := get_scaled_icon(vpack, String(sk.get("visual_key", "")), 42)
		if coin_ico != null:
			sb.icon = coin_ico

	if st.sequence_rank <= 7:
		main.action_bar.add_child(VSeparator.new())
		var ow_verb: int = int(EWTypes.HERO_OVERWATCH_VERB.get(h.archetype, EWTypes.Verb.SPARK))
		var ow_active := main.active_mode == "OVERWATCH"
		_add_action_btn(
			main.action_bar, "延時·%s ◆" % EWTypes.VERB_NAMES[ow_verb],
			"[T] 序列7：耗1靈免主行動（駐留2輪），敵方踏入、推入、增援現身或出手時即時攔截！",
			func() -> void: main.set_mode("OVERWATCH"), "BtnActionOverwatch",
			{
				"disabled": locked or st.overwatch_used_this_turn or st.flux < 1, "active": ow_active,
				"glow": hero_ok and tut_act == "OVERWATCH" and not ow_active,
				"variation": &"ButtonActive" if ow_active else &"ButtonSequence",
			}
		)
	if st.sequence_rank <= 6:
		var lw_active := main.active_mode == "REWRITE_LAW"
		_add_action_btn(
			main.action_bar, "轉律 ◆",
			"[L] 序列6：每輪1次免主行動，耗1靈於英雄4格內臨時改寫一格材質（導電牆／易碎破壁／鍍金屬）1輪！",
			func() -> void: main.set_mode("REWRITE_LAW"), "BtnActionRewriteLaw",
			{
				"disabled": locked or st.law_rewrite_used or st.flux < 1, "active": lw_active,
				"active_col": EWTheme.col("purple"), "glow": tut_act == "REWRITE_LAW" and not lw_active,
				"variation": &"ButtonActive" if lw_active else &"ButtonSequence",
			}
		)
	_refresh_sub_bar(main, tut_act)
	sync_bottom_dock_width(main)


static func _refresh_sub_bar(main: MainController, tut_act: String) -> void:
	var st: EWState = main.state
	if main.active_mode == "REWRITE_LAW":
		main.dir_bar.visible = true
		_mk_lbl(main.dir_bar, "轉律法則：", EWTheme.FONT_CAPTION)
		for lk in [EWTypes.LawKind.CONDUCTIVE, EWTypes.LawKind.BRITTLE, EWTypes.LawKind.METALLIC]:
			_add_action_btn(
				main.dir_bar, EWTypes.LAW_NAMES[lk], "",
				func() -> void:
					main.chosen_law_kind = lk
					main.recompute_highlights()
					main.refresh_action_bar()
					main.update_hover_preview(),
				"BtnLaw_" + str(lk),
				{"active": main.chosen_law_kind == lk, "active_col": EWTheme.col("purple"), "font_sz": EWTheme.FONT_CAPTION}
			)
	elif main.active_mode == "SKILL" and EWTypes.SKILLS.has(main.active_skill_id):
		main.dir_bar.visible = true
		var sk: Dictionary = EWTypes.SKILLS[main.active_skill_id]
		if sk["can_empower"]:
			main.btn_empower = _mk_toggle(
				main.dir_bar,
				"[Shift] 增幅 (+1靈)" if st.sequence_rank <= 8 else "[序8解鎖增幅]",
				String(sk["empower_desc"]),
				func(on: bool) -> void:
					main.empower_on = on
					main.board_view.drag_aim_enabled = EWQueries.skill_needs_dir(main.active_skill_id, main.empower_on)
					main.refresh_action_bar()
					main.update_hover_preview(),
				"BtnEmpower", EWTheme.FONT_CAPTION
			)
			main.btn_empower.theme_type_variation = (
				&"ButtonTutorialGlow" if (tut_act == "SKILL_EMP:" + main.active_skill_id and not main.empower_on) else &""
			)
			main.btn_empower.button_pressed = main.empower_on
			main.btn_empower.disabled = st.flux < 1 or st.sequence_rank > 8

		var dmode := EWQueries.skill_dir_mode(main.active_skill_id, main.empower_on)
		if dmode == "AXIS_SIGN":
			_add_action_btn(
				main.dir_bar, "磁引：" + ("推遠(斥)" if main.magnet_push_mode else "拉近(吸)") + " [拖曳/滾輪/Tab]",
				"同軸已磁化目標：隔空推／拉3格；近戰1格未磁化目標：充雷並擊退2格",
				func() -> void:
					main.magnet_push_mode = not main.magnet_push_mode
					main.refresh_action_bar()
					main.update_hover_preview(),
				"BtnMagnetMode", {"font_sz": EWTheme.FONT_CAPTION}
			)
		elif dmode == "CARDINAL":
			main.board_view.hovered_aim_dir = main.chosen_dir
			_mk_lbl(main.dir_bar, "方向 [拖曳/滾輪/Tab]：", EWTheme.FONT_CAPTION)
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
					{"active": main.chosen_dir == d, "font_sz": EWTheme.FONT_CAPTION}
				)

		var lbl_sd := _mk_lbl(main.dir_bar, " " + String(sk["desc"]), EWTheme.FONT_MICRO)
		EWTheme.configure_clipped_label(lbl_sd, true)
		lbl_sd.add_theme_color_override("font_color", EWTheme.col("subtle"))
	else:
		main.dir_bar.visible = false


static func build_agent_ui_snapshot(main: MainController) -> Dictionary:
	## Machine-readable runtime UI telemetry, layout defect audit, viewport dominance & battle state dump.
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
