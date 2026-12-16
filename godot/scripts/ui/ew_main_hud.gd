class_name EWMainHUD
extends RefCounted

## ELEMENT WARS v5 - Next-Gen Minimalist Floating Artisan HUD & Runtime Agent UI Introspector
## Renders sleek smoked-obsidian frosted-glass capsules with champagne-gold hairline trim:
## 3 split floating top capsules (letting the 3D world breathe to the top edge!), compact left
## objective/medallion/threat-chip cards, auto-collapsed top-right inspector pill, and a slim
## centered bottom command dock keeping ~88-91% of the 3D diorama viewport unobstructed!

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


static func add_bar_btn(
	parent: Node, label: String, tip: String, is_disabled: bool,
	is_active: bool, active_col: Color, glow: bool, on_press: Callable,
	node_name: String = ""
) -> Button:
	var btn := Button.new()
	if node_name != "":
		btn.name = node_name
	btn.text = label
	if tip != "":
		btn.tooltip_text = tip
	btn.disabled = is_disabled
	if is_active:
		btn.add_theme_color_override("font_color", active_col)
	if glow:
		apply_tut_btn_glow(btn, true)
	btn.pressed.connect(on_press)
	parent.add_child(btn)
	return btn


static func apply_tut_btn_glow(btn: Button, active: bool) -> void:
	if btn == null:
		return
	btn.theme_type_variation = &"ButtonTutorialGlow" if active else &""


static func clear_container(box: Node) -> void:
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()


static func build_ui(main: Control) -> VBoxContainer:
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
	main.backdrop_rect = bg

	# Full-bleed BoardView fills 100% of the window directly behind translucent floating HUD capsules
	main.board_view = BoardView.new()
	main.board_view.name = "BoardView"
	main.board_view.ui_font = main.ui_font
	main.board_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.board_view.tile_hovered.connect(Callable(main, "_on_tile_hovered"))
	main.board_view.tile_clicked.connect(Callable(main, "_on_tile_clicked"))
	main.board_view.tile_drag_aimed.connect(Callable(main, "_on_tile_drag_aimed"))
	main.board_view.tile_drag_released.connect(Callable(main, "_on_tile_drag_released"))
	main.board_view.aim_cycle_requested.connect(Callable(main, "_on_aim_cycle_requested"))
	main.board_view.tile_drag_painted.connect(func(coord: Vector2i, btn_idx: int) -> void:
		if main.sandbox_open and main.sandbox_editing:
			main.sandbox_panel.apply_brush(coord, btn_idx)
	)
	main.add_child(main.board_view)

	var root_margin := MarginContainer.new()
	root_margin.name = "RootMargin"
	root_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 10)
	root_margin.add_theme_constant_override("margin_right", 10)
	root_margin.add_theme_constant_override("margin_top", 8)
	root_margin.add_theme_constant_override("margin_bottom", 8)
	main.add_child(root_margin)
	main.root_margin = root_margin

	var root_vbox := VBoxContainer.new()
	root_vbox.name = "RootVBox"
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 6)
	root_margin.add_child(root_vbox)

	_build_top_capsules(main, root_vbox)

	var mid_layer := Control.new()
	mid_layer.name = "MidLayer"
	mid_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_layer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_layer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(mid_layer)

	var mid_h := HBoxContainer.new()
	mid_h.name = "MidHBox"
	mid_h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mid_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_h.add_theme_constant_override("separation", 8)
	mid_layer.add_child(mid_h)

	_build_left_cluster(main, mid_h)
	var coach_slot := _build_center_board(main, mid_h)
	_build_right_cluster(main, mid_h, mid_layer)
	_build_bottom_dock(main, root_vbox)

	# Full-window Warm Museum-Ivory Expedition Tarot Relic Draft modal
	main.campaign_draft_ui.build_into(main)
	main.campaign_overlay = main.campaign_draft_ui.overlay
	main.campaign_overlay.name = "CampaignDraftOverlay"
	main.lbl_camp_sub = main.campaign_draft_ui.lbl_sub
	main.campaign_draft_ui.draft_confirmed.connect(func(rid: String, _hid: String) -> void:
		main.selected_draft_relic = rid
		main.call("_on_confirm_campaign_draft")
	)
	main.campaign_draft_ui.rest_chosen.connect(Callable(main, "_on_campaign_rest"))
	return coach_slot


static func _build_top_capsules(main: Control, root_vbox: VBoxContainer) -> void:
	## 3 sleek floating smoked-obsidian capsules separated by transparent open-sky spacers
	## so the sculpted 3D sanctuary colonnade & waterfalls breathe right up to the top edge!
	var top_row := HBoxContainer.new()
	top_row.name = "TopFloatingRow"
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_theme_constant_override("separation", 6)
	root_vbox.add_child(top_row)

	# Capsule 1 (Top-Left): Emblem + Campaign/Academy + Compact Stage Picker + Restart
	var nav_cap := PanelContainer.new()
	nav_cap.name = "TopNavCapsule"
	nav_cap.theme_type_variation = &"PanelRibbon"
	nav_cap.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	top_row.add_child(nav_cap)
	main.top_nav_capsule = nav_cap
	main.top_chrome_panel = nav_cap

	var nav_h := HBoxContainer.new()
	nav_h.name = "TopNavBar"
	nav_h.add_theme_constant_override("separation", 4)
	nav_cap.add_child(nav_h)

	var lbl_logo := Label.new()
	lbl_logo.name = "LblLogo"
	lbl_logo.text = "✦ EW5"
	lbl_logo.tooltip_text = "ELEMENT WARS v5 · 萬物律動"
	lbl_logo.add_theme_font_size_override("font_size", EWTheme.FONT_BODY)
	EWTheme.bind_color(lbl_logo, "gold")
	nav_h.add_child(lbl_logo)

	main.btn_tutorial = add_bar_btn(
		nav_h, "📖 學院", "6 堂互動微戰役", false, false, Color.WHITE, false,
		func() -> void: main.tutorial_ui.show_lesson_picker(main.tutorial_completed_map),
		"BtnTutorial"
	)
	EWTheme.bind_color(main.btn_tutorial, "success")
	main.btn_tutorial.theme_type_variation = &"ButtonGhost"
	main.btn_tutorial.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)

	main.btn_expedition = add_bar_btn(
		nav_h, "⚔ 遠征", "開始四關連續遠征戰役 (序列 9→6)", false, false, Color.WHITE, false,
		Callable(main, "start_expedition"),
		"BtnExpedition"
	)
	EWTheme.bind_color(main.btn_expedition, "gold")
	main.btn_expedition.theme_type_variation = &"ButtonGhost"
	main.btn_expedition.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)

	main.btn_continue_run = add_bar_btn(
		nav_h, "▶ 繼續遠征", "讀取上次自動儲存的遠征進度", false, false, Color.WHITE, false,
		func() -> void: main.resume_expedition(),
		"BtnContinueRun"
	)
	EWTheme.bind_color(main.btn_continue_run, "cyan")
	main.btn_continue_run.theme_type_variation = &"ButtonGhost"
	main.btn_continue_run.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
	main.btn_continue_run.visible = EWStorage.has_active_run()

	main.scenario_opt = OptionButton.new()
	main.scenario_opt.name = "ScenarioSelector"
	EWTheme.configure_bounded_option(main.scenario_opt, 148.0)
	main.scenario_opt.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
	main.scenario_opt.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	main.call("_rebuild_scenario_dropdown")
	main.scenario_opt.item_selected.connect(func(idx: int) -> void:
		main.call("_exit_tutorial_mode")
		main.campaign.active = false
		main.call("_load_scenario", idx)
	)
	nav_h.add_child(main.scenario_opt)

	var btn_rst := add_bar_btn(
		nav_h, "↺", "重新開始本關", false, false, Color.WHITE, false,
		func() -> void:
			if main.tutorial_active:
				main.start_tutorial_lesson(main.tutorial_lesson_id)
			elif main.campaign.active:
				main.call("_apply_loaded_state", main.campaign.build_current_stage_state())
			else:
				main.call("_load_scenario", main.current_scenario_idx),
		"BtnRestartStage"
	)
	btn_rst.theme_type_variation = &"ButtonGhost"
	btn_rst.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)

	var sp_l := Control.new()
	sp_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(sp_l)

	# Capsule 2 (Top-Center): Diegetic Sequence · Biome · Round/Beat · Wind · Flux Gem
	var stat_cap := PanelContainer.new()
	stat_cap.name = "TopStatusCapsule"
	stat_cap.theme_type_variation = &"PanelRibbon"
	stat_cap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	top_row.add_child(stat_cap)
	main.top_status_capsule = stat_cap

	var stat_h := HBoxContainer.new()
	stat_h.name = "TopStatusBar"
	stat_h.add_theme_constant_override("separation", 6)
	stat_cap.add_child(stat_h)

	main.lbl_sequence = Label.new()
	main.lbl_sequence.name = "LblSequence"
	main.lbl_sequence.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
	EWTheme.bind_color(main.lbl_sequence, "purple")
	stat_h.add_child(main.lbl_sequence)

	main.lbl_biome = Label.new()
	main.lbl_biome.name = "LblBiome"
	main.lbl_biome.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
	EWTheme.bind_color(main.lbl_biome, "sky")
	stat_h.add_child(main.lbl_biome)

	main.lbl_round_beat = Label.new()
	main.lbl_round_beat.name = "LblRoundBeat"
	main.lbl_round_beat.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
	EWTheme.bind_color(main.lbl_round_beat, "text")
	stat_h.add_child(main.lbl_round_beat)

	stat_h.add_child(VSeparator.new())

	main.lbl_wind = Label.new()
	main.lbl_wind.name = "LblWind"
	main.lbl_wind.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
	EWTheme.bind_color(main.lbl_wind, "cyan")
	stat_h.add_child(main.lbl_wind)

	main.btn_flip_wind = Button.new()
	main.btn_flip_wind.name = "BtnFlipWind"
	main.btn_flip_wind.text = "逆風"
	main.btn_flip_wind.tooltip_text = "裝備《2-54 逆風風鈴》每輪免費反轉戰場風向"
	main.btn_flip_wind.theme_type_variation = &"ButtonGhost"
	main.btn_flip_wind.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
	main.btn_flip_wind.visible = false
	main.btn_flip_wind.pressed.connect(Callable(main, "_on_flip_wind_pressed"))
	stat_h.add_child(main.btn_flip_wind)

	stat_h.add_child(VSeparator.new())

	main.lbl_flux = Label.new()
	main.lbl_flux.name = "LblFlux"
	main.lbl_flux.add_theme_font_size_override("font_size", EWTheme.FONT_BODY)
	EWTheme.bind_color(main.lbl_flux, "gold")
	stat_h.add_child(main.lbl_flux)

	var sp_r := Control.new()
	sp_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(sp_r)

	# Capsule 3 (Top-Right): Compact Utility Tool Pill
	var tool_cap := PanelContainer.new()
	tool_cap.name = "TopToolsCapsule"
	tool_cap.theme_type_variation = &"PanelRibbon"
	tool_cap.size_flags_horizontal = Control.SIZE_SHRINK_END
	top_row.add_child(tool_cap)
	main.top_tools_capsule = tool_cap

	var tool_h := HBoxContainer.new()
	tool_h.name = "TopToolsBar"
	tool_h.add_theme_constant_override("separation", 4)
	tool_cap.add_child(tool_h)

	main.btn_pulse_preview = Button.new()
	main.btn_pulse_preview.name = "BtnPulsePreview"
	main.btn_pulse_preview.text = "[P] 脈搏預覽"
	main.btn_pulse_preview.tooltip_text = "開關 Beat 3 世界脈搏箭頭預覽 [P]"
	main.btn_pulse_preview.theme_type_variation = &"ButtonGhost"
	main.btn_pulse_preview.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
	main.btn_pulse_preview.toggle_mode = true
	main.btn_pulse_preview.toggled.connect(func(on: bool) -> void:
		main.board_view.show_pulse_preview = on
		if on and main.tutorial_active:
			main.tutorial_ui_flags["pulse_previewed"] = true
			main.call("_sync_tutorial_guidance")
		main.call("_refresh_pulse_preview")
		main.board_view.queue_redraw()
	)
	tool_h.add_child(main.btn_pulse_preview)

	main.btn_codex = add_bar_btn(
		tool_h, "[H] 圖鑑", "開啟隨身物質與規則圖鑑 [H]", false, false, Color.WHITE, false,
		func() -> void: main.tutorial_ui.toggle_codex(),
		"BtnCodex"
	)
	EWTheme.bind_color(main.btn_codex, "cyan")
	main.btn_codex.theme_type_variation = &"ButtonGhost"
	main.btn_codex.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)

	main.btn_sandbox = Button.new()
	main.btn_sandbox.name = "BtnSandbox"
	main.btn_sandbox.text = "✎"
	main.btn_sandbox.tooltip_text = "開發者沙盒關卡編輯器 [F2]"
	main.btn_sandbox.theme_type_variation = &"ButtonGhost"
	main.btn_sandbox.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
	main.btn_sandbox.toggle_mode = true
	EWTheme.bind_color(main.btn_sandbox, "subtle")
	main.btn_sandbox.toggled.connect(Callable(main, "_on_sandbox_toggled"))
	tool_h.add_child(main.btn_sandbox)

	main.btn_skin_toggle = add_bar_btn(
		tool_h, "🎨", "切換 3D 日光立體紙雕劇場 / 2D 戰術藍圖視圖 [V]", false, false, Color.WHITE, false,
		Callable(main, "toggle_visual_skin"),
		"BtnSkinToggle"
	)
	main.btn_skin_toggle.theme_type_variation = &"ButtonGhost"
	main.btn_skin_toggle.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)

	main.btn_mute = Button.new()
	main.btn_mute.name = "BtnMute"
	main.btn_mute.text = "🔊"
	main.btn_mute.tooltip_text = "開關程序合成音效"
	main.btn_mute.theme_type_variation = &"ButtonGhost"
	main.btn_mute.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
	main.btn_mute.toggle_mode = true
	main.btn_mute.toggled.connect(func(off: bool) -> void:
		if main.get("_syncing_chrome"):
			return
		main.settings.audio_muted = off
		main.settings.save_to_disk()
		main.call("_on_settings_changed")
	)
	tool_h.add_child(main.btn_mute)

	main.btn_fullscreen = add_bar_btn(
		tool_h, "⛶", "切換全螢幕 [F11]", false, false, Color.WHITE, false,
		Callable(main, "_toggle_fullscreen"),
		"BtnFullscreen"
	)
	main.btn_fullscreen.theme_type_variation = &"ButtonGhost"
	main.btn_fullscreen.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)

	main.btn_settings = add_bar_btn(
		tool_h, "⚙", "顯示比例、介面縮放、音效與節奏設定", false, false, Color.WHITE, false,
		func() -> void: main.settings.toggle_modal(),
		"BtnSettings"
	)
	main.btn_settings.theme_type_variation = &"ButtonGhost"
	main.btn_settings.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)


static func _build_left_cluster(main: Control, mid_h: HBoxContainer) -> void:
	## Transparent floating cluster holding 3 ultra-compact smoked-obsidian cards
	## leaving the entire lower-left expanse of the sunlit 3D sanctuary completely open!
	var left_col := VBoxContainer.new()
	left_col.name = "LeftCluster"
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.custom_minimum_size = Vector2(198, 0)
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 5)
	mid_h.add_child(left_col)

	# (a) Ultra-Compact 1-Line Objective Crest + Inline Hint Button
	var obj_card := PanelContainer.new()
	obj_card.name = "ObjectiveCard"
	obj_card.theme_type_variation = &"PanelFloat"
	obj_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	obj_card.clip_contents = true
	left_col.add_child(obj_card)
	main.objective_card = obj_card

	var obj_v := VBoxContainer.new()
	obj_v.add_theme_constant_override("separation", 3)
	obj_card.add_child(obj_v)

	var obj_row := HBoxContainer.new()
	obj_row.add_theme_constant_override("separation", 4)
	obj_v.add_child(obj_row)

	var obj_gem := Label.new()
	obj_gem.text = "✦"
	obj_gem.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
	EWTheme.bind_color(obj_gem, "gold")
	obj_row.add_child(obj_gem)

	main.lbl_objective = Label.new()
	main.lbl_objective.name = "LblObjective"
	EWTheme.configure_clipped_label(main.lbl_objective, true)
	EWTheme.bind_color(main.lbl_objective, "text")
	main.lbl_objective.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
	obj_row.add_child(main.lbl_objective)

	main.btn_hint_toggle = Button.new()
	main.btn_hint_toggle.name = "BtnHintToggle"
	main.btn_hint_toggle.text = "💡"
	main.btn_hint_toggle.tooltip_text = "展開 / 收合戰術與解謎提示"
	main.btn_hint_toggle.theme_type_variation = &"ButtonGhost"
	main.btn_hint_toggle.add_theme_font_size_override("font_size", EWTheme.FONT_MICRO)
	main.btn_hint_toggle.visible = false
	main.btn_hint_toggle.pressed.connect(func() -> void:
		main.puzzle_hint_revealed = not main.puzzle_hint_revealed
		main.call("_refresh_ui")
	)
	obj_row.add_child(main.btn_hint_toggle)

	main.lbl_hint = Label.new()
	main.lbl_hint.name = "LblHint"
	EWTheme.configure_wrapped_label(main.lbl_hint)
	main.lbl_hint.custom_minimum_size = Vector2(1, 0)
	EWTheme.bind_color(main.lbl_hint, "sky")
	main.lbl_hint.add_theme_font_size_override("font_size", EWTheme.FONT_MICRO)
	main.lbl_hint.visible = false
	obj_v.add_child(main.lbl_hint)

	# (b) Floating Hero Portrait Squad Medallions
	var squad_card := PanelContainer.new()
	squad_card.name = "SquadCard"
	squad_card.theme_type_variation = &"PanelFloat"
	squad_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	squad_card.clip_contents = true
	left_col.add_child(squad_card)
	main.squad_card = squad_card

	var sq_v := VBoxContainer.new()
	sq_v.add_theme_constant_override("separation", 3)
	squad_card.add_child(sq_v)

	main.hero_cards_box = VBoxContainer.new()
	main.hero_cards_box.name = "HeroCardsBox"
	main.hero_cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.hero_cards_box.add_theme_constant_override("separation", 4)
	sq_v.add_child(main.hero_cards_box)

	# (c) Compact Floating 1-Line Enemy Threat Chip Card
	var intent_card := PanelContainer.new()
	intent_card.name = "IntentCard"
	intent_card.theme_type_variation = &"PanelFloat"
	intent_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	intent_card.clip_contents = true
	left_col.add_child(intent_card)
	main.intent_card = intent_card

	var int_v := VBoxContainer.new()
	int_v.add_theme_constant_override("separation", 3)
	intent_card.add_child(int_v)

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

	main.intent_list_box = VBoxContainer.new()
	main.intent_list_box.name = "IntentListBox"
	main.intent_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.intent_list_box.add_theme_constant_override("separation", 2)
	int_scroll.add_child(main.intent_list_box)


static func build_hero_medallion(
	slot_num: int, h: EWState.BodyEntity, tooltip_txt: String,
	is_selected: bool, tut_glow: bool, vpack: EWVisualPack, on_press: Callable
) -> Button:
	## Sleek smoked-obsidian & champagne-gold hero portrait medallion card.
	var btn := Button.new()
	btn.name = "BtnHero_" + h.id
	btn.tooltip_text = tooltip_txt
	btn.custom_minimum_size = Vector2(0, 44)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(on_press)
	if tut_glow:
		btn.theme_type_variation = &"ButtonTutorialGlow"
	elif is_selected:
		btn.theme_type_variation = &"ButtonHeroCardActive"
	else:
		btn.theme_type_variation = &"ButtonHeroCard"

	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 4)
	pad.add_theme_constant_override("margin_right", 5)
	pad.add_theme_constant_override("margin_top", 3)
	pad.add_theme_constant_override("margin_bottom", 3)
	btn.add_child(pad)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	pad.add_child(row)

	var frame_sb := StyleBoxFlat.new()
	frame_sb.bg_color = Color(0.08, 0.10, 0.15, 0.92)
	frame_sb.border_color = EWTheme.col("gold") if is_selected else Color(0.76, 0.64, 0.38, 0.68)
	frame_sb.set_border_width_all(2 if is_selected else 1)
	frame_sb.set_corner_radius_all(6)
	frame_sb.set_content_margin_all(1)
	var pframe := PanelContainer.new()
	pframe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pframe.custom_minimum_size = Vector2(36, 36)
	pframe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pframe.add_theme_stylebox_override("panel", frame_sb)
	row.add_child(pframe)

	var port_ico := get_scaled_icon(vpack, "portrait." + h.archetype.to_lower(), 34)
	if port_ico != null:
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.texture = port_ico
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(32, 32)
		pframe.add_child(tr)

	var info_v := VBoxContainer.new()
	info_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_v.add_theme_constant_override("separation", 2)
	row.add_child(info_v)

	var top_r := HBoxContainer.new()
	top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_r.add_theme_constant_override("separation", 3)
	info_v.add_child(top_r)

	var short_name := h.display_name.split("·")[0]
	var lbl_n := Label.new()
	lbl_n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_n.text = "[%d] %s" % [slot_num, short_name]
	lbl_n.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
	lbl_n.add_theme_color_override("font_color", EWTheme.col("gold") if is_selected else EWTheme.col("text"))
	EWTheme.configure_clipped_label(lbl_n, true)
	top_r.add_child(lbl_n)

	var act_lbl := Label.new()
	act_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	act_lbl.text = "%s%s" % ["●" if not h.moved_this_turn else "○", "✦" if not h.acted_this_turn else "·"]
	act_lbl.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
	act_lbl.add_theme_color_override("font_color", EWTheme.col("cyan") if (not h.moved_this_turn or not h.acted_this_turn) else EWTheme.col("muted"))
	top_r.add_child(act_lbl)

	var bot_r := HBoxContainer.new()
	bot_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_r.add_theme_constant_override("separation", 4)
	info_v.add_child(bot_r)

	var bar_bg := PanelContainer.new()
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.custom_minimum_size = Vector2(50, 7)
	bar_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var b_sb := StyleBoxFlat.new()
	b_sb.bg_color = Color(0.05, 0.07, 0.11, 0.90)
	b_sb.set_corner_radius_all(3)
	b_sb.set_content_margin_all(1)
	bar_bg.add_theme_stylebox_override("panel", b_sb)
	bot_r.add_child(bar_bg)

	var hp_ratio := clampf(float(h.hp) / float(maxi(1, h.max_hp)), 0.0, 1.0)
	var bar_fill_holder := Control.new()
	bar_fill_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_fill_holder.custom_minimum_size = Vector2(48, 5)
	bar_bg.add_child(bar_fill_holder)
	var bar_fill := ColorRect.new()
	bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_fill.color = Color(0.20, 0.78, 0.46) if hp_ratio > 0.45 else Color(0.92, 0.30, 0.28)
	bar_fill.position = Vector2.ZERO
	bar_fill.size = Vector2(48.0 * hp_ratio, 5.0)
	bar_fill_holder.add_child(bar_fill)

	var stat_txt := "%d/%d" % [h.hp, h.max_hp]
	if h.armor > 0:
		stat_txt += " 🛡%d" % h.armor
	var lbl_hp := Label.new()
	lbl_hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_hp.text = stat_txt
	lbl_hp.add_theme_font_size_override("font_size", EWTheme.FONT_MICRO)
	lbl_hp.add_theme_color_override("font_color", EWTheme.col("subtle"))
	bot_r.add_child(lbl_hp)

	if not h.relic_ids.is_empty():
		var first_rid: String = String(h.relic_ids[0])
		if EWTypes.RELICS.has(first_rid):
			var r_lbl := Label.new()
			r_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var extra := "+%d" % (h.relic_ids.size() - 1) if h.relic_ids.size() > 1 else ""
			r_lbl.text = "◈%s" % extra
			r_lbl.add_theme_font_size_override("font_size", EWTheme.FONT_MICRO)
			r_lbl.add_theme_color_override("font_color", EWTheme.col("gold"))
			bot_r.add_child(r_lbl)

	return btn


static func _build_center_board(main: Control, mid_h: HBoxContainer) -> VBoxContainer:
	var center_v := VBoxContainer.new()
	center_v.name = "CenterColumn"
	center_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_v.custom_minimum_size = Vector2(360, 0)
	center_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_v.add_theme_constant_override("separation", 6)
	mid_h.add_child(center_v)

	var coach_slot := VBoxContainer.new()
	coach_slot.name = "TutorialCoachSlot"
	coach_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coach_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_v.add_child(coach_slot)

	var board_holder := Control.new()
	board_holder.name = "BoardHolder"
	board_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_holder.clip_contents = false
	board_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_v.add_child(board_holder)

	var sync_safe := func() -> void:
		main.call("_sync_board_safe_rect", board_holder)
	board_holder.resized.connect(sync_safe)
	board_holder.item_rect_changed.connect(sync_safe)
	main.call_deferred("_sync_board_safe_rect", board_holder)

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

	main.chain_banner = PanelContainer.new()
	main.chain_banner.name = "ChainBanner"
	main.chain_banner.visible = false
	main.chain_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.chain_banner.theme_type_variation = &"PanelBanner"
	main.lbl_chain_banner = Label.new()
	main.lbl_chain_banner.name = "LblChainBanner"
	main.lbl_chain_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main.lbl_chain_banner.theme_type_variation = &"LabelHeading"
	main.chain_banner.add_child(main.lbl_chain_banner)
	banner_center.add_child(main.chain_banner)

	# Standard Victory / Defeat Overlay
	var res_m := EWTheme.create_modal(board_holder, Vector2(390, 185), &"PanelModal", EWTheme.COLOR_BACKDROP_LIGHT, false)
	main.result_backdrop = res_m["backdrop"]
	main.result_overlay = res_m["panel"]
	main.result_overlay.name = "ResultOverlay"
	main.result_overlay.visible = false
	var ro_v: VBoxContainer = res_m["body"]
	main.lbl_result_title = Label.new()
	main.lbl_result_title.name = "LblResultTitle"
	main.lbl_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main.lbl_result_title.theme_type_variation = &"LabelHeading"
	ro_v.add_child(main.lbl_result_title)
	main.lbl_result_desc = Label.new()
	main.lbl_result_desc.name = "LblResultDesc"
	main.lbl_result_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	EWTheme.configure_wrapped_label(main.lbl_result_desc)
	ro_v.add_child(main.lbl_result_desc)
	var ro_btns := HBoxContainer.new()
	ro_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	ro_btns.add_theme_constant_override("separation", 12)
	ro_v.add_child(ro_btns)
	main.btn_result_primary = add_bar_btn(
		ro_btns, "再戰本關", "", false, false, Color.WHITE, false,
		Callable(main, "_on_result_primary_pressed"),
		"BtnResultPrimary"
	)
	main.btn_result_secondary = add_bar_btn(
		ro_btns, "下一個關卡 →", "", false, false, Color.WHITE, false,
		Callable(main, "_on_result_secondary_pressed"),
		"BtnResultSecondary"
	)
	return coach_slot


static func _build_right_cluster(main: Control, mid_h: HBoxContainer, mid_layer: Control) -> void:
	## True floating top-right inspector overlay: blooms open on tile hover / preview / pin
	## WITHOUT resizing BoardHolder or shifting the 3D diorama camera!
	var right_col := VBoxContainer.new()
	right_col.name = "RightCluster"
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right_col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right_col.grow_vertical = Control.GROW_DIRECTION_END
	right_col.add_theme_constant_override("separation", 5)
	mid_layer.add_child(right_col)

	var pill_panel := PanelContainer.new()
	pill_panel.name = "InspectorPill"
	pill_panel.theme_type_variation = &"PanelStrip"
	pill_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	pill_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	right_col.add_child(pill_panel)
	main.inspector_pill = pill_panel

	var btn_insp := Button.new()
	btn_insp.name = "BtnInspectorToggle"
	btn_insp.text = "ⓘ 檢視 · 日誌 ▾"
	btn_insp.tooltip_text = "釘選或展開右側格點物質檢視與因果日誌（懸停棋盤亦會自動浮現）"
	btn_insp.theme_type_variation = &"ButtonGhost"
	btn_insp.toggle_mode = true
	btn_insp.button_pressed = false
	btn_insp.add_theme_font_size_override("font_size", EWTheme.FONT_MICRO)
	EWTheme.bind_color(btn_insp, "gold")
	btn_insp.toggled.connect(func(on: bool) -> void:
		main.inspector_pinned = on
		btn_insp.text = "ⓘ 收合檢視 ▴" if on else "ⓘ 檢視 · 日誌 ▾"
		main.call("_sync_right_inspector_visibility")
	)
	pill_panel.add_child(btn_insp)
	main.btn_inspector_toggle = btn_insp

	main.right_panel = PanelContainer.new()
	main.right_panel.name = "RightSidebar"
	main.right_panel.theme_type_variation = &"PanelFloat"
	main.right_panel.custom_minimum_size = Vector2(220, 0)
	main.right_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	main.right_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	main.right_panel.clip_contents = true
	main.right_panel.visible = false
	right_col.add_child(main.right_panel)

	var right_v := VBoxContainer.new()
	right_v.name = "RightVBox"
	right_v.add_theme_constant_override("separation", 4)
	main.right_panel.add_child(right_v)

	var lbl_tile_hdr := EWTheme.make_section_label("格點物質檢視")
	lbl_tile_hdr.add_theme_font_size_override("font_size", EWTheme.FONT_MICRO)
	right_v.add_child(lbl_tile_hdr)

	main.lbl_tile_info = RichTextLabel.new()
	main.lbl_tile_info.name = "LblTileInfo"
	EWTheme.configure_scrollable_rich_text(main.lbl_tile_info, 44.0, 1.0)
	main.lbl_tile_info.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	right_v.add_child(main.lbl_tile_info)

	right_v.add_child(HSeparator.new())
	var lbl_prev_hdr := EWTheme.make_section_label("未來預演 (含脈搏窺視)", "gold")
	lbl_prev_hdr.add_theme_font_size_override("font_size", EWTheme.FONT_MICRO)
	right_v.add_child(lbl_prev_hdr)

	main.lbl_preview_info = RichTextLabel.new()
	main.lbl_preview_info.name = "LblPreviewInfo"
	EWTheme.configure_scrollable_rich_text(main.lbl_preview_info, 46.0, 1.0)
	main.lbl_preview_info.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	right_v.add_child(main.lbl_preview_info)

	right_v.add_child(HSeparator.new())
	var log_hdr := HBoxContainer.new()
	log_hdr.add_theme_constant_override("separation", 4)
	right_v.add_child(log_hdr)
	var lbl_log_t := EWTheme.make_section_label("因果日誌")
	lbl_log_t.add_theme_font_size_override("font_size", EWTheme.FONT_MICRO)
	lbl_log_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_hdr.add_child(lbl_log_t)

	var btn_log_toggle := Button.new()
	btn_log_toggle.name = "BtnLogToggle"
	btn_log_toggle.text = "展開 ▾"
	btn_log_toggle.theme_type_variation = &"ButtonGhost"
	btn_log_toggle.toggle_mode = true
	btn_log_toggle.button_pressed = false
	btn_log_toggle.add_theme_font_size_override("font_size", EWTheme.FONT_MICRO)
	log_hdr.add_child(btn_log_toggle)

	main.log_box = RichTextLabel.new()
	main.log_box.name = "LogBox"
	EWTheme.configure_scrollable_rich_text(main.log_box, 108.0, 1.0)
	main.log_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	main.log_box.scroll_following = true
	main.log_box.visible = false
	right_v.add_child(main.log_box)
	btn_log_toggle.toggled.connect(func(on: bool) -> void:
		main.log_box.visible = on
		btn_log_toggle.text = "收合 ▴" if on else "展開 ▾"
		if on:
			main.inspector_pinned = true
			if main.btn_inspector_toggle != null:
				main.btn_inspector_toggle.button_pressed = true
		main.call("_sync_right_inspector_visibility")
	)

	main.sandbox_panel = SandboxPanel.new()
	main.sandbox_panel.name = "SandboxPanel"
	main.sandbox_panel.visible = false
	main.sandbox_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.sandbox_panel.state_modified.connect(func() -> void: main.call("_refresh_ui"))
	main.sandbox_panel.toggle_playtest_requested.connect(Callable(main, "_on_sandbox_playtest_toggle"))
	main.sandbox_panel.level_loaded.connect(func(new_st: EWState) -> void: main.call("_apply_loaded_state", new_st))
	main.sandbox_panel.custom_levels_changed.connect(Callable(main, "_rebuild_scenario_dropdown"))
	main.sandbox_panel.brush_changed.connect(func(lbl: String) -> void:
		main.board_view.sandbox_brush_label = lbl
		main.board_view.queue_redraw()
	)
	main.sandbox_panel.request_log.connect(Callable(main, "_append_log"))
	mid_h.add_child(main.sandbox_panel)


static func _build_bottom_dock(main: Control, root_vbox: VBoxContainer) -> void:
	## Slim centered smoked-obsidian pill dock (~46px tall in IDLE, DirBar hidden until aiming!)
	## giving generous breathing room around the bottom diorama tiles and open flanks!
	var bot_row := HBoxContainer.new()
	bot_row.name = "BottomCenterRow"
	bot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(bot_row)

	var bot_panel := PanelContainer.new()
	bot_panel.name = "BottomDeckPanel"
	bot_panel.theme_type_variation = &"PanelDock"
	bot_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bot_row.add_child(bot_panel)
	main.bottom_deck_panel = bot_panel

	var bot_h := HBoxContainer.new()
	bot_h.name = "BottomDeck"
	bot_h.add_theme_constant_override("separation", 8)
	bot_panel.add_child(bot_h)

	var deck_v := VBoxContainer.new()
	deck_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	deck_v.add_theme_constant_override("separation", 4)
	bot_h.add_child(deck_v)

	main.action_bar = HFlowContainer.new()
	main.action_bar.name = "ActionBar"
	main.action_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.action_bar.add_theme_constant_override("h_separation", 5)
	main.action_bar.add_theme_constant_override("v_separation", 4)
	deck_v.add_child(main.action_bar)

	main.dir_bar = HBoxContainer.new()
	main.dir_bar.name = "DirBar"
	main.dir_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.dir_bar.add_theme_constant_override("separation", 5)
	main.dir_bar.visible = false
	deck_v.add_child(main.dir_bar)

	bot_h.add_child(VSeparator.new())

	var ctrl_h := HBoxContainer.new()
	ctrl_h.name = "TurnControls"
	ctrl_h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ctrl_h.add_theme_constant_override("separation", 5)
	bot_h.add_child(ctrl_h)

	main.btn_undo = add_bar_btn(
		ctrl_h, "[Z] 悔棋", "免費悔棋一步 [Z]", false, false, Color.WHITE, false,
		Callable(main, "_on_undo"),
		"BtnUndo"
	)
	main.btn_undo.theme_type_variation = &"ButtonGhost"
	main.btn_undo.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)

	main.btn_reset_turn = add_bar_btn(
		ctrl_h, "[R] 重置本輪", "重置本回合至回合初 [R]", false, false, Color.WHITE, false,
		Callable(main, "_on_reset_turn"),
		"BtnResetTurn"
	)
	main.btn_reset_turn.theme_type_variation = &"ButtonGhost"
	main.btn_reset_turn.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)

	main.btn_end_turn = Button.new()
	main.btn_end_turn.name = "BtnEndTurn"
	main.btn_end_turn.text = "[Space] 結束回合 → 脈搏"
	main.btn_end_turn.tooltip_text = "懸停可預演本回合 Beat 3 世界脈搏＋Beat 4 敵勢結算完整結果"
	main.btn_end_turn.theme_type_variation = &"ButtonEndTurn"
	main.btn_end_turn.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
	main.btn_end_turn.custom_minimum_size = Vector2(174, 32)
	main.btn_end_turn.pressed.connect(Callable(main, "_on_end_turn"))
	main.btn_end_turn.mouse_entered.connect(func() -> void:
		main.end_turn_hovered = true
		main.call("_update_hover_preview")
	)
	main.btn_end_turn.mouse_exited.connect(func() -> void:
		main.end_turn_hovered = false
		main.call("_update_hover_preview")
	)
	ctrl_h.add_child(main.btn_end_turn)


static func sync_bottom_dock_width(main: Control) -> void:
	## Keeps centered BottomDeckPanel tightly fitted around active skill coins while
	## clamping safely inside compact viewports (1280x720) with zero horizontal overflow!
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
	var max_deck_w := maxf(360.0, vp_w - 430.0)
	main.action_bar.custom_minimum_size.x = clampf(desired_w + 6.0, 380.0, max_deck_w)


static func refresh_action_bar(main: Control) -> void:
	clear_container(main.action_bar)
	clear_container(main.dir_bar)

	var st: EWState = main.state
	var sel_id: String = main.selected_hero_id
	if st == null or sel_id == "" or not st.bodies.has(sel_id):
		return
	var h: EWState.BodyEntity = st.bodies[sel_id]
	var tut_step: Dictionary = main.call("_get_active_tutorial_step") if (main.tutorial_active and not main.tutorial_stuck_now) else {}
	var tut_hero: String = String(tut_step.get("hint_hero", ""))
	var tut_act: String = String(tut_step.get("hint_action", ""))
	var hero_ok := (tut_hero == "" or tut_hero == sel_id)
	var locked: bool = main.is_animating or st.game_status != "PLAYING"

	var btn_mv := add_bar_btn(
		main.action_bar, "[M] 移 %d" % EWQueries.get_body_move_budget(h),
		"直接點選棋盤淡藍格即可移動；短按右鍵取消；右鍵/中鍵拖曳旋轉俯仰；Shift+拖曳平移；滾輪縮放；[Home] 復位",
		locked or h.moved_this_turn, main.active_mode == "MOVE", EWTheme.col("cyan"),
		hero_ok and tut_act == "MOVE" and main.active_mode != "MOVE",
		func() -> void: main.call("_set_mode", "MOVE"),
		"BtnActionMove"
	)
	btn_mv.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
	if not (hero_ok and tut_act == "MOVE" and main.active_mode != "MOVE") and main.active_mode != "MOVE":
		btn_mv.theme_type_variation = &"ButtonGhost"

	var btn_fs := add_bar_btn(
		main.action_bar, "[F] 靈步 ◆",
		"消耗 1 靈能額外微調 1 格（移動後也可直接點選相鄰金框格！）",
		locked or st.flux < 1, main.active_mode == "FLUX_SHIFT", EWTheme.col("gold"),
		hero_ok and tut_act == "FLUX_SHIFT" and main.active_mode != "FLUX_SHIFT",
		func() -> void: main.call("_set_mode", "FLUX_SHIFT"),
		"BtnActionFluxShift"
	)
	btn_fs.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
	if not (hero_ok and tut_act == "FLUX_SHIFT" and main.active_mode != "FLUX_SHIFT") and main.active_mode != "FLUX_SHIFT":
		btn_fs.theme_type_variation = &"ButtonGhost"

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
	var want_sid := tut_act.substr(6) if tut_act.begins_with("SKILL:") else (tut_act.substr(10) if tut_act.begins_with("SKILL_EMP:") else "")
	var vpack: EWVisualPack = main.visual_pack as EWVisualPack
	for i in range(skill_order.size()):
		var sid := skill_order[i]
		var sk: Dictionary = EWTypes.SKILLS[sid]
		var is_cat: bool = sk["is_catalyst"]
		var hk: String = hotkeys[i] if i < hotkeys.size() else ""
		var sname := EWLocale.skill_name(sid)
		var label := (
			"[%s] %s ×%d ◆" % [hk, sname.replace(" [速投·1靈]", "").replace(" [1◆]", ""), h.catalysts_left]
			if is_cat else "[%s] %s" % [hk, sname]
		)
		var can_use := not locked and (
			h.catalysts_left > 0 and not h.catalyst_used_this_turn and st.flux >= 1
			if is_cat else not h.acted_this_turn
		)
		var is_sel: bool = main.active_mode == "SKILL" and main.active_skill_id == sid
		var glow: bool = hero_ok and want_sid == sid and not is_sel
		var sk_col: Color = vpack.get_skill_color(sid) if vpack != null else EWTheme.col("gold")
		var sb := add_bar_btn(
			main.action_bar, label, "%s · %s\n%s" % [String(sk["verb"]), String(sk["desc"]), String(sk["empower_desc"])], not can_use,
			is_sel, sk_col, glow,
			func() -> void: main.call("_set_mode", "SKILL", sid),
			"BtnSkill_" + sid
		)
		sb.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
		var coin_ico := get_scaled_icon(vpack, String(sk.get("visual_key", "")), 22)
		if coin_ico != null:
			sb.icon = coin_ico
		if is_sel and not glow:
			sb.theme_type_variation = &"ButtonActive"

	if st.sequence_rank <= 7:
		main.action_bar.add_child(VSeparator.new())
		var ow_verb: int = int(EWTypes.HERO_OVERWATCH_VERB.get(h.archetype, EWTypes.Verb.SPARK))
		var ow_glow: bool = hero_ok and tut_act == "OVERWATCH" and main.active_mode != "OVERWATCH"
		var btn_ow := add_bar_btn(
			main.action_bar, "[T] 延時·%s ◆" % EWTypes.VERB_NAMES[ow_verb],
			"序列7：耗1靈免主行動（駐留2輪），敵方踏入、推入、增援現身或出手時即時攔截！",
			locked or st.overwatch_used_this_turn or st.flux < 1,
			main.active_mode == "OVERWATCH", EWTheme.col("gold"), ow_glow,
			func() -> void: main.call("_set_mode", "OVERWATCH"),
			"BtnActionOverwatch"
		)
		btn_ow.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
		if not ow_glow:
			btn_ow.theme_type_variation = &"ButtonActive" if main.active_mode == "OVERWATCH" else &"ButtonSequence"
	if st.sequence_rank <= 6:
		var lw_glow: bool = tut_act == "REWRITE_LAW" and main.active_mode != "REWRITE_LAW"
		var btn_lw := add_bar_btn(
			main.action_bar, "[L] 轉律 ◆",
			"序列6：每輪1次免主行動，耗1靈於英雄4格內臨時改寫一格材質（導電牆／易碎破壁／鍍金屬）1輪！",
			locked or st.law_rewrite_used or st.flux < 1,
			main.active_mode == "REWRITE_LAW", EWTheme.col("purple"), lw_glow,
			func() -> void: main.call("_set_mode", "REWRITE_LAW"),
			"BtnActionRewriteLaw"
		)
		btn_lw.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
		if not lw_glow:
			btn_lw.theme_type_variation = &"ButtonActive" if main.active_mode == "REWRITE_LAW" else &"ButtonSequence"
	refresh_sub_bar(main, tut_act)
	sync_bottom_dock_width(main)


static func refresh_sub_bar(main: Control, tut_act: String) -> void:
	## Show DirBar contextually ONLY when aiming a SKILL or REWRITE_LAW (hidden in IDLE!).
	var st: EWState = main.state
	if main.active_mode == "REWRITE_LAW":
		main.dir_bar.visible = true
		var lbl_lw := Label.new()
		lbl_lw.text = "轉律法則："
		lbl_lw.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
		main.dir_bar.add_child(lbl_lw)
		for lk in [EWTypes.LawKind.CONDUCTIVE, EWTypes.LawKind.BRITTLE, EWTypes.LawKind.METALLIC]:
			var lb := add_bar_btn(
				main.dir_bar, EWTypes.LAW_NAMES[lk], "", false,
				main.chosen_law_kind == lk, EWTheme.col("purple"), false,
				func() -> void:
					main.chosen_law_kind = lk
					main.call("_recompute_highlights")
					main.call("_refresh_action_bar")
					main.call("_update_hover_preview"),
				"BtnLaw_" + str(lk)
			)
			lb.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
	elif main.active_mode == "SKILL" and EWTypes.SKILLS.has(main.active_skill_id):
		main.dir_bar.visible = true
		var sk: Dictionary = EWTypes.SKILLS[main.active_skill_id]
		if sk["can_empower"]:
			main.btn_empower = Button.new()
			main.btn_empower.name = "BtnEmpower"
			main.btn_empower.toggle_mode = true
			main.btn_empower.button_pressed = main.empower_on
			main.btn_empower.disabled = st.flux < 1 or st.sequence_rank > 8
			main.btn_empower.text = "[Shift] 增幅 (+1靈)" if st.sequence_rank <= 8 else "[序8解鎖增幅]"
			main.btn_empower.tooltip_text = sk["empower_desc"]
			main.btn_empower.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
			if tut_act == "SKILL_EMP:" + main.active_skill_id and not main.empower_on:
				apply_tut_btn_glow(main.btn_empower, true)
			main.btn_empower.toggled.connect(func(on: bool) -> void:
				main.empower_on = on
				main.board_view.drag_aim_enabled = EWQueries.skill_needs_dir(main.active_skill_id, main.empower_on)
				main.call("_refresh_action_bar")
				main.call("_update_hover_preview")
			)
			main.dir_bar.add_child(main.btn_empower)

		var dmode := EWQueries.skill_dir_mode(main.active_skill_id, main.empower_on)
		if dmode == "AXIS_SIGN":
			var mb := add_bar_btn(
				main.dir_bar, "磁引：" + ("推遠(斥)" if main.magnet_push_mode else "拉近(吸)") + " [拖曳/滾輪/Tab]",
				"同軸已磁化目標：隔空推／拉3格；近戰1格未磁化目標：充雷並擊退2格", false, false, Color.WHITE, false,
				func() -> void:
					main.magnet_push_mode = not main.magnet_push_mode
					main.call("_refresh_action_bar")
					main.call("_update_hover_preview"),
				"BtnMagnetMode"
			)
			mb.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
		elif dmode == "CARDINAL":
			main.board_view.hovered_aim_dir = main.chosen_dir
			var lbl_d := Label.new()
			lbl_d.text = "方向 [拖曳/滾輪/Tab]："
			lbl_d.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
			main.dir_bar.add_child(lbl_d)
			for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
				var db := add_bar_btn(
					main.dir_bar, EWTypes.DIR_ARROWS[d], "", false, main.chosen_dir == d, EWTheme.col("gold"), false,
					func() -> void:
						main.chosen_dir = d
						main.set("_manual_dir_locked", true)
						main.board_view.hovered_aim_dir = main.chosen_dir
						main.call("_refresh_action_bar")
						main.call("_update_hover_preview"),
					"BtnDir_" + String(EWSerializer.DIR_TO_STR.get(d, str(d)))
				)
				db.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)

		var lbl_sd := Label.new()
		lbl_sd.text = " " + String(sk["desc"])
		EWTheme.configure_clipped_label(lbl_sd, true)
		lbl_sd.add_theme_font_size_override("font_size", EWTheme.FONT_MICRO)
		lbl_sd.add_theme_color_override("font_color", EWTheme.col("subtle"))
		main.dir_bar.add_child(lbl_sd)
	else:
		main.dir_bar.visible = false


static func build_agent_ui_snapshot(main: Control) -> Dictionary:
	## Machine-readable runtime UI telemetry, layout defect audit & world viewport dominance metrics.
	var vp_size := main.size
	var controls: Dictionary = {}
	var defects: Array[String] = []
	var named_refs: Dictionary = {
		"RootMargin": main.root_margin,
		"BoardView": main.board_view,
		"TopNavCapsule": main.top_nav_capsule,
		"TopStatusCapsule": main.top_status_capsule,
		"TopToolsCapsule": main.top_tools_capsule,
		"ObjectiveCard": main.objective_card,
		"SquadCard": main.squad_card,
		"IntentCard": main.intent_card,
		"InspectorPill": main.inspector_pill,
		"BottomDeckPanel": main.bottom_deck_panel,
		"BtnTutorial": main.btn_tutorial,
		"BtnExpedition": main.btn_expedition,
		"BtnContinueRun": main.btn_continue_run,
		"ScenarioSelector": main.scenario_opt,
		"BtnPulsePreview": main.btn_pulse_preview,
		"BtnCodex": main.btn_codex,
		"BtnSandbox": main.btn_sandbox,
		"BtnSettings": main.btn_settings,
		"LblSequence": main.lbl_sequence,
		"LblBiome": main.lbl_biome,
		"LblRoundBeat": main.lbl_round_beat,
		"LblWind": main.lbl_wind,
		"LblFlux": main.lbl_flux,
		"RightSidebar": main.right_panel,
		"SandboxPanel": main.sandbox_panel,
		"ActionBar": main.action_bar,
		"DirBar": main.dir_bar,
		"BtnUndo": main.btn_undo,
		"BtnResetTurn": main.btn_reset_turn,
		"BtnEndTurn": main.btn_end_turn,
		"ResultOverlay": main.result_overlay,
		"CampaignDraftOverlay": main.campaign_overlay,
	}
	for cname in named_refs.keys():
		var ctrl: Control = named_refs[cname] as Control
		if ctrl == null:
			continue
		var vis := ctrl.is_visible_in_tree()
		var r := ctrl.get_global_rect()
		controls[cname] = {
			"visible": vis,
			"x": snappedf(r.position.x, 0.1),
			"y": snappedf(r.position.y, 0.1),
			"w": snappedf(r.size.x, 0.1),
			"h": snappedf(r.size.y, 0.1),
			"cx": snappedf(r.position.x + r.size.x * 0.5, 0.1),
			"cy": snappedf(r.position.y + r.size.y * 0.5, 0.1),
		}
		if vis:
			if r.size.x <= 0.5 or r.size.y <= 0.5:
				defects.append("Zero-size visible control: %s (%s)" % [cname, r.size])
			if r.position.x < -1.0 or r.position.y < -1.0 or r.end.x > vp_size.x + 1.5 or r.end.y > vp_size.y + 1.5:
				defects.append("Control %s overflows viewport %s: rect=%s" % [cname, vp_size, r])

	var vp_area := maxf(1.0, vp_size.x * vp_size.y)
	var hud_area := 0.0
	var chrome_panels: Array[Control] = [
		main.top_nav_capsule, main.top_status_capsule, main.top_tools_capsule,
		main.objective_card, main.squad_card, main.intent_card,
		main.inspector_pill, main.right_panel, main.sandbox_panel, main.bottom_deck_panel,
	]
	for p in chrome_panels:
		if p != null and p.is_visible_in_tree():
			var pr := p.get_global_rect()
			hud_area += maxf(0.0, pr.size.x) * maxf(0.0, pr.size.y)
	var unobstructed_ratio := clampf(1.0 - (hud_area / vp_area), 0.0, 1.0)

	var rm: Control = main.get("root_margin") as Control
	var min_sz: Vector2 = rm.get_combined_minimum_size() if rm != null else Vector2.ZERO
	var layout_fits: bool = (
		min_sz.x <= vp_size.x + 0.5 and min_sz.y <= vp_size.y + 0.5 and
		(rm == null or (rm.size.x <= vp_size.x + 0.5 and rm.size.y <= vp_size.y + 0.5))
	)
	if not layout_fits:
		defects.append("RootMargin min_size %s exceeds viewport %s" % [min_sz, vp_size])

	return {
		"ok": defects.is_empty(),
		"viewport": {"w": snappedf(vp_size.x, 0.1), "h": snappedf(vp_size.y, 0.1)},
		"root_min_size": {"w": snappedf(min_sz.x, 0.1), "h": snappedf(min_sz.y, 0.1)},
		"layout_fits": layout_fits,
		"hud_metrics": {
			"viewport_area": snappedf(vp_area, 1.0),
			"hud_panel_area": snappedf(hud_area, 1.0),
			"unobstructed_ratio": snappedf(unobstructed_ratio, 0.001),
		},
		"scenario_id": main.state.scenario_id if main.state != null else "",
		"round": main.state.round if main.state != null else 0,
		"game_status": main.state.game_status if main.state != null else "",
		"state_hash": main.state.compute_hash() if main.state != null else 0,
		"state_hash_hex": main.state.compute_hash_hex() if main.state != null else "",
		"app_screen": main.app_flow.get_screen_name() if main.app_flow != null else "BATTLE",
		"locale": EWLocale.current_locale,
		"has_saved_run": EWStorage.has_active_run(),
		"command_log_len": main.app_flow.command_log.size() if main.app_flow != null else 0,
		"selected_hero_id": main.selected_hero_id,
		"active_mode": main.active_mode,
		"blocking_modal": bool(main.call("_has_blocking_modal")),
		"defects": defects,
		"controls": controls,
		"board_geometry": main.board_view.get_grid_geometry() if main.board_view != null else {},
	}
