class_name EWMainHUD
extends RefCounted

## ELEMENT WARS v5 - Main HUD Builder, Action Deck Renderer & Runtime Agent UI Introspector
## Extracted from MainController for modularity, semantic Control naming (MCP discovery),
## and deterministic UI layout/overlap telemetry.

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
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.clip_contents = true

	var bg := ColorRect.new()
	bg.name = "Backdrop"
	EWTheme.bind_color(bg, "bg", "color")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.add_child(bg)
	main.backdrop_rect = bg

	# Full-bleed BoardView sits directly behind translucent floating HUD chrome!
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

	_build_top_chrome(main, root_vbox)

	var mid_h := HBoxContainer.new()
	mid_h.name = "MidHBox"
	mid_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_h.add_theme_constant_override("separation", 8)
	root_vbox.add_child(mid_h)

	_build_left_sidebar(main, mid_h)
	var coach_slot := _build_center_board(main, mid_h)
	_build_right_sidebar(main, mid_h)
	_build_bottom_deck(main, root_vbox)
	return coach_slot


static func _build_top_chrome(main: Control, root_vbox: VBoxContainer) -> void:
	var top_panel := PanelContainer.new()
	top_panel.name = "TopChromePanel"
	top_panel.theme_type_variation = &"PanelStrip"
	root_vbox.add_child(top_panel)
	var top_h := HBoxContainer.new()
	top_h.name = "TopBar"
	top_h.add_theme_constant_override("separation", 6)
	top_panel.add_child(top_h)

	var lbl_logo := Label.new()
	lbl_logo.name = "LblLogo"
	lbl_logo.text = "ELEMENT WARS v5"
	lbl_logo.add_theme_font_size_override("font_size", EWTheme.FONT_TITLE)
	EWTheme.bind_color(lbl_logo, "gold")
	top_h.add_child(lbl_logo)

	main.btn_tutorial = add_bar_btn(
		top_h, "📖 學院", "6 堂互動微戰役", false, false, Color.WHITE, false,
		func() -> void: main.tutorial_ui.show_lesson_picker(main.tutorial_completed_map),
		"BtnTutorial"
	)
	EWTheme.bind_color(main.btn_tutorial, "success")
	main.btn_tutorial.theme_type_variation = &"ButtonGhost"
	main.btn_expedition = add_bar_btn(
		top_h, "⚔ 遠征", "開始四關連續遠征戰役 (序列 9→6)", false, false, Color.WHITE, false,
		Callable(main, "start_expedition"),
		"BtnExpedition"
	)
	EWTheme.bind_color(main.btn_expedition, "gold")
	main.btn_continue_run = add_bar_btn(
		top_h, "▶ 繼續遠征", "讀取上次自動儲存的遠征進度", false, false, Color.WHITE, false,
		func() -> void: main.resume_expedition(),
		"BtnContinueRun"
	)
	EWTheme.bind_color(main.btn_continue_run, "cyan")
	main.btn_continue_run.visible = EWStorage.has_active_run()

	main.scenario_opt = OptionButton.new()
	main.scenario_opt.name = "ScenarioSelector"
	EWTheme.configure_bounded_option(main.scenario_opt, 165.0)
	main.scenario_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.scenario_opt.size_flags_stretch_ratio = 0.55
	main.call("_rebuild_scenario_dropdown")
	main.scenario_opt.item_selected.connect(func(idx: int) -> void:
		main.call("_exit_tutorial_mode")
		main.campaign.active = false
		main.call("_load_scenario", idx)
	)
	top_h.add_child(main.scenario_opt)

	var btn_rst := add_bar_btn(
		top_h, "↺ 重開", "重新開始本關", false, false, Color.WHITE, false,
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

	var spacer1 := Control.new()
	spacer1.name = "TopSpacer"
	spacer1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer1.size_flags_stretch_ratio = 1.0
	top_h.add_child(spacer1)

	main.btn_pulse_preview = Button.new()
	main.btn_pulse_preview.name = "BtnPulsePreview"
	main.btn_pulse_preview.text = "[P] 脈搏預覽"
	main.btn_pulse_preview.tooltip_text = "開關 Beat 3 世界脈搏箭頭預覽 [P]"
	main.btn_pulse_preview.theme_type_variation = &"ButtonGhost"
	main.btn_pulse_preview.toggle_mode = true
	main.btn_pulse_preview.toggled.connect(func(on: bool) -> void:
		main.board_view.show_pulse_preview = on
		if on and main.tutorial_active:
			main.tutorial_ui_flags["pulse_previewed"] = true
			main.call("_sync_tutorial_guidance")
		main.call("_refresh_pulse_preview")
		main.board_view.queue_redraw()
	)
	top_h.add_child(main.btn_pulse_preview)

	main.btn_codex = add_bar_btn(
		top_h, "[H] 圖鑑", "開啟隨身物質與規則圖鑑 [H]", false, false, Color.WHITE, false,
		func() -> void: main.tutorial_ui.toggle_codex(),
		"BtnCodex"
	)
	EWTheme.bind_color(main.btn_codex, "cyan")
	main.btn_codex.theme_type_variation = &"ButtonGhost"

	main.btn_sandbox = Button.new()
	main.btn_sandbox.name = "BtnSandbox"
	main.btn_sandbox.text = "✎"
	main.btn_sandbox.tooltip_text = "開發者沙盒關卡編輯器 [F2]"
	main.btn_sandbox.theme_type_variation = &"ButtonGhost"
	main.btn_sandbox.toggle_mode = true
	EWTheme.bind_color(main.btn_sandbox, "muted")
	main.btn_sandbox.toggled.connect(Callable(main, "_on_sandbox_toggled"))
	top_h.add_child(main.btn_sandbox)

	main.btn_skin_toggle = add_bar_btn(
		top_h, "🎨", "切換 3D 日光立體紙雕劇場 / 2D 戰術藍圖視圖 [V]", false, false, Color.WHITE, false,
		Callable(main, "toggle_visual_skin"),
		"BtnSkinToggle"
	)
	main.btn_skin_toggle.theme_type_variation = &"ButtonGhost"

	main.btn_mute = Button.new()
	main.btn_mute.name = "BtnMute"
	main.btn_mute.text = "🔊"
	main.btn_mute.tooltip_text = "開關程序合成音效"
	main.btn_mute.theme_type_variation = &"ButtonGhost"
	main.btn_mute.toggle_mode = true
	main.btn_mute.toggled.connect(func(off: bool) -> void:
		if main.get("_syncing_chrome"):
			return
		main.settings.audio_muted = off
		main.settings.save_to_disk()
		main.call("_on_settings_changed")
	)
	top_h.add_child(main.btn_mute)

	main.btn_fullscreen = add_bar_btn(
		top_h, "⛶", "切換全螢幕 [F11]", false, false, Color.WHITE, false,
		Callable(main, "_toggle_fullscreen"),
		"BtnFullscreen"
	)
	main.btn_fullscreen.theme_type_variation = &"ButtonGhost"
	main.btn_settings = add_bar_btn(
		top_h, "⚙", "顯示比例、介面縮放、音效與節奏設定", false, false, Color.WHITE, false,
		func() -> void: main.settings.toggle_modal(),
		"BtnSettings"
	)
	main.btn_settings.theme_type_variation = &"ButtonGhost"

	# --- TOP ROW 2: TACTICAL TELEMETRY STRIP ---
	var status_panel := PanelContainer.new()
	status_panel.name = "StatusStripPanel"
	status_panel.theme_type_variation = &"PanelStrip"
	root_vbox.add_child(status_panel)
	var status_h := HBoxContainer.new()
	status_h.name = "StatusStrip"
	status_h.add_theme_constant_override("separation", 10)
	status_panel.add_child(status_h)

	main.lbl_sequence = Label.new()
	main.lbl_sequence.name = "LblSequence"
	EWTheme.bind_color(main.lbl_sequence, "purple")
	status_h.add_child(main.lbl_sequence)

	main.lbl_biome = Label.new()
	main.lbl_biome.name = "LblBiome"
	EWTheme.bind_color(main.lbl_biome, "sky")
	status_h.add_child(main.lbl_biome)

	main.lbl_round_beat = Label.new()
	main.lbl_round_beat.name = "LblRoundBeat"
	EWTheme.bind_color(main.lbl_round_beat, "text")
	EWTheme.configure_clipped_label(main.lbl_round_beat, true)
	status_h.add_child(main.lbl_round_beat)

	main.lbl_wind = Label.new()
	main.lbl_wind.name = "LblWind"
	EWTheme.bind_color(main.lbl_wind, "cyan")
	status_h.add_child(main.lbl_wind)

	main.btn_flip_wind = Button.new()
	main.btn_flip_wind.name = "BtnFlipWind"
	main.btn_flip_wind.text = "逆風鈴"
	main.btn_flip_wind.tooltip_text = "裝備《2-54 逆風風鈴》每輪免費反轉戰場風向"
	main.btn_flip_wind.visible = false
	main.btn_flip_wind.pressed.connect(Callable(main, "_on_flip_wind_pressed"))
	status_h.add_child(main.btn_flip_wind)

	main.lbl_flux = Label.new()
	main.lbl_flux.name = "LblFlux"
	main.lbl_flux.add_theme_font_size_override("font_size", EWTheme.FONT_TITLE)
	EWTheme.bind_color(main.lbl_flux, "gold")
	status_h.add_child(main.lbl_flux)


static func _build_left_sidebar(main: Control, mid_h: HBoxContainer) -> void:
	var left_panel := PanelContainer.new()
	left_panel.name = "LeftSidebar"
	left_panel.custom_minimum_size = Vector2(236, 0)
	left_panel.clip_contents = true
	mid_h.add_child(left_panel)
	var left_v := VBoxContainer.new()
	left_v.name = "LeftVBox"
	left_v.add_theme_constant_override("separation", 6)
	left_panel.add_child(left_v)

	main.lbl_objective = Label.new()
	main.lbl_objective.name = "LblObjective"
	EWTheme.configure_wrapped_label(main.lbl_objective)
	main.lbl_objective.custom_minimum_size = Vector2(1, 0)
	EWTheme.bind_color(main.lbl_objective, "gold")
	main.lbl_objective.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
	left_v.add_child(main.lbl_objective)

	main.lbl_hint = Label.new()
	main.lbl_hint.name = "LblHint"
	EWTheme.configure_wrapped_label(main.lbl_hint)
	main.lbl_hint.custom_minimum_size = Vector2(1, 0)
	EWTheme.bind_color(main.lbl_hint, "sky")
	main.lbl_hint.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
	left_v.add_child(main.lbl_hint)

	main.btn_hint_toggle = Button.new()
	main.btn_hint_toggle.name = "BtnHintToggle"
	main.btn_hint_toggle.text = "💡 顯示解謎提示"
	main.btn_hint_toggle.visible = false
	main.btn_hint_toggle.pressed.connect(func() -> void:
		main.puzzle_hint_revealed = not main.puzzle_hint_revealed
		main.call("_refresh_ui")
	)
	left_v.add_child(main.btn_hint_toggle)

	left_v.add_child(HSeparator.new())
	left_v.add_child(EWTheme.make_section_label("三人小隊 (快捷鍵 1 / 2 / 3)"))

	main.hero_cards_box = VBoxContainer.new()
	main.hero_cards_box.name = "HeroCardsBox"
	main.hero_cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.hero_cards_box.add_theme_constant_override("separation", 5)
	left_v.add_child(main.hero_cards_box)

	left_v.add_child(HSeparator.new())
	left_v.add_child(EWTheme.make_section_label("敵方預告隊列 (Beat 4 順序)", "danger"))

	var int_scroll := ScrollContainer.new()
	int_scroll.name = "IntentScroll"
	int_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	int_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_v.add_child(int_scroll)
	main.intent_list_box = VBoxContainer.new()
	main.intent_list_box.name = "IntentListBox"
	main.intent_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.intent_list_box.add_theme_constant_override("separation", 4)
	int_scroll.add_child(main.intent_list_box)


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

	# Keep full-bleed BoardView safe camera/layout region synced with BoardHolder!
	var sync_safe := func() -> void:
		var bv: BoardView = main.board_view as BoardView
		if bv != null and is_instance_valid(board_holder):
			var local_pos: Vector2 = board_holder.global_position - bv.global_position
			bv.set_safe_rect(Rect2(local_pos, board_holder.size))
	board_holder.resized.connect(sync_safe)
	board_holder.item_rect_changed.connect(sync_safe)
	main.call_deferred("_sync_board_safe_rect", board_holder)

	# Chain Callout Floating Banner
	var banner_margin := MarginContainer.new()
	banner_margin.name = "ChainBannerMargin"
	banner_margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	banner_margin.add_theme_constant_override("margin_top", 12)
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

	# Expedition Inter-Stage Relic Draft & Sequence Promotion Modal
	main.campaign_draft_ui.build_into(board_holder)
	main.campaign_overlay = main.campaign_draft_ui.overlay
	main.campaign_overlay.name = "CampaignDraftOverlay"
	main.lbl_camp_sub = main.campaign_draft_ui.lbl_sub
	main.campaign_draft_ui.draft_confirmed.connect(func(rid: String, _hid: String) -> void:
		main.selected_draft_relic = rid
		main.call("_on_confirm_campaign_draft")
	)
	main.campaign_draft_ui.rest_chosen.connect(Callable(main, "_on_campaign_rest"))
	return coach_slot


static func _build_right_sidebar(main: Control, mid_h: HBoxContainer) -> void:
	main.right_panel = PanelContainer.new()
	main.right_panel.name = "RightSidebar"
	main.right_panel.custom_minimum_size = Vector2(252, 0)
	main.right_panel.clip_contents = true
	mid_h.add_child(main.right_panel)
	var right_v := VBoxContainer.new()
	right_v.name = "RightVBox"
	right_v.add_theme_constant_override("separation", 5)
	main.right_panel.add_child(right_v)

	right_v.add_child(EWTheme.make_section_label("格點物質檢視"))
	main.lbl_tile_info = RichTextLabel.new()
	main.lbl_tile_info.name = "LblTileInfo"
	EWTheme.configure_scrollable_rich_text(main.lbl_tile_info, 120.0, 1.2)
	right_v.add_child(main.lbl_tile_info)

	right_v.add_child(HSeparator.new())
	right_v.add_child(EWTheme.make_section_label("未來預演 (含脈搏窺視)", "gold"))
	main.lbl_preview_info = RichTextLabel.new()
	main.lbl_preview_info.name = "LblPreviewInfo"
	EWTheme.configure_scrollable_rich_text(main.lbl_preview_info, 110.0, 1.15)
	right_v.add_child(main.lbl_preview_info)

	right_v.add_child(HSeparator.new())
	var log_hdr := HBoxContainer.new()
	log_hdr.add_theme_constant_override("separation", 4)
	right_v.add_child(log_hdr)
	var lbl_log_t := EWTheme.make_section_label("因果日誌")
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
	EWTheme.configure_scrollable_rich_text(main.log_box, 100.0, 1.0)
	main.log_box.scroll_following = true
	main.log_box.visible = false
	right_v.add_child(main.log_box)
	btn_log_toggle.toggled.connect(func(on: bool) -> void:
		main.log_box.visible = on
		btn_log_toggle.text = "收合 ▴" if on else "展開 ▾"
	)

	main.sandbox_panel = SandboxPanel.new()
	main.sandbox_panel.name = "SandboxPanel"
	main.sandbox_panel.visible = false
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


static func _build_bottom_deck(main: Control, root_vbox: VBoxContainer) -> void:
	var bot_panel := PanelContainer.new()
	bot_panel.name = "BottomDeckPanel"
	bot_panel.custom_minimum_size = Vector2(0, 84)
	root_vbox.add_child(bot_panel)
	var bot_h := HBoxContainer.new()
	bot_h.name = "BottomDeck"
	bot_h.add_theme_constant_override("separation", 10)
	bot_panel.add_child(bot_h)

	var deck_v := VBoxContainer.new()
	deck_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_v.add_theme_constant_override("separation", 5)
	bot_h.add_child(deck_v)

	main.action_bar = HFlowContainer.new()
	main.action_bar.name = "ActionBar"
	main.action_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.action_bar.add_theme_constant_override("h_separation", 6)
	main.action_bar.add_theme_constant_override("v_separation", 4)
	deck_v.add_child(main.action_bar)

	main.dir_bar = HBoxContainer.new()
	main.dir_bar.name = "DirBar"
	main.dir_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.dir_bar.add_theme_constant_override("separation", 6)
	deck_v.add_child(main.dir_bar)

	var ctrl_v := VBoxContainer.new()
	ctrl_v.name = "TurnControls"
	ctrl_v.add_theme_constant_override("separation", 5)
	bot_h.add_child(ctrl_v)

	var undo_h := HBoxContainer.new()
	undo_h.add_theme_constant_override("separation", 6)
	ctrl_v.add_child(undo_h)

	main.btn_undo = add_bar_btn(
		undo_h, "[Z] 悔棋", "", false, false, Color.WHITE, false,
		Callable(main, "_on_undo"),
		"BtnUndo"
	)
	main.btn_undo.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	main.btn_reset_turn = add_bar_btn(
		undo_h, "[R] 重置本輪", "", false, false, Color.WHITE, false,
		Callable(main, "_on_reset_turn"),
		"BtnResetTurn"
	)
	main.btn_reset_turn.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	main.btn_end_turn = Button.new()
	main.btn_end_turn.name = "BtnEndTurn"
	main.btn_end_turn.text = "[Space] 結束回合 → 脈搏"
	main.btn_end_turn.tooltip_text = "懸停可預演本回合 Beat 3 世界脈搏＋Beat 4 敵勢結算完整結果"
	main.btn_end_turn.theme_type_variation = &"ButtonEndTurn"
	main.btn_end_turn.custom_minimum_size = Vector2(204, 40)
	main.btn_end_turn.pressed.connect(Callable(main, "_on_end_turn"))
	main.btn_end_turn.mouse_entered.connect(func() -> void:
		main.end_turn_hovered = true
		main.call("_update_hover_preview")
	)
	main.btn_end_turn.mouse_exited.connect(func() -> void:
		main.end_turn_hovered = false
		main.call("_update_hover_preview")
	)
	ctrl_v.add_child(main.btn_end_turn)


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
		"提示：平時也可直接點選棋盤上的淡藍格移動！",
		locked or h.moved_this_turn, main.active_mode == "MOVE", EWTheme.col("cyan"),
		hero_ok and tut_act == "MOVE" and main.active_mode != "MOVE",
		func() -> void: main.call("_set_mode", "MOVE"),
		"BtnActionMove"
	)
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
		var label := (
			"[%s] %s ×%d ◆" % [hk, String(sk["name"]).replace(" [速投·1靈]", ""), h.catalysts_left]
			if is_cat else "[%s] %s" % [hk, String(sk["name"])]
		)
		var can_use := not locked and (
			h.catalysts_left > 0 and not h.catalyst_used_this_turn and st.flux >= 1
			if is_cat else not h.acted_this_turn
		)
		var is_sel: bool = main.active_mode == "SKILL" and main.active_skill_id == sid
		var glow: bool = hero_ok and want_sid == sid and not is_sel
		var sk_col: Color = EWTheme.col("gold") if EWTheme.active_mode == EWTheme.Mode.ATELIER_LIGHT else (
			vpack.get_skill_color(sid) if vpack != null else EWTheme.col("gold")
		)
		var sb := add_bar_btn(
			main.action_bar, label, "%s · %s\n%s" % [String(sk["verb"]), String(sk["desc"]), String(sk["empower_desc"])], not can_use,
			is_sel, sk_col, glow,
			func() -> void: main.call("_set_mode", "SKILL", sid),
			"BtnSkill_" + sid
		)
		var coin_ico := get_scaled_icon(vpack, String(sk.get("visual_key", "")), 20)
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
		if not lw_glow:
			btn_lw.theme_type_variation = &"ButtonActive" if main.active_mode == "REWRITE_LAW" else &"ButtonSequence"
	refresh_sub_bar(main, tut_act)


static func refresh_sub_bar(main: Control, tut_act: String) -> void:
	var st: EWState = main.state
	if main.active_mode == "REWRITE_LAW":
		var lbl_lw := Label.new()
		lbl_lw.text = "選擇轉律法則："
		lbl_lw.add_theme_font_size_override("font_size", 12)
		main.dir_bar.add_child(lbl_lw)
		for lk in [EWTypes.LawKind.CONDUCTIVE, EWTypes.LawKind.BRITTLE, EWTypes.LawKind.METALLIC]:
			add_bar_btn(
				main.dir_bar, EWTypes.LAW_NAMES[lk], "", false,
				main.chosen_law_kind == lk, EWTheme.col("purple"), false,
				func() -> void:
					main.chosen_law_kind = lk
					main.call("_recompute_highlights")
					main.call("_refresh_action_bar")
					main.call("_update_hover_preview"),
				"BtnLaw_" + str(lk)
			)
	elif main.active_mode == "SKILL" and EWTypes.SKILLS.has(main.active_skill_id):
		var sk: Dictionary = EWTypes.SKILLS[main.active_skill_id]
		if sk["can_empower"]:
			main.btn_empower = Button.new()
			main.btn_empower.name = "BtnEmpower"
			main.btn_empower.toggle_mode = true
			main.btn_empower.button_pressed = main.empower_on
			main.btn_empower.disabled = st.flux < 1 or st.sequence_rank > 8
			main.btn_empower.text = "[Shift] 靈能增幅 (+1靈)" if st.sequence_rank <= 8 else "[序列8解鎖增幅]"
			main.btn_empower.tooltip_text = sk["empower_desc"]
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
			add_bar_btn(
				main.dir_bar, "磁引：" + ("推遠(斥)" if main.magnet_push_mode else "拉近(吸)") + " [拖曳/滾輪/Tab]",
				"同軸已磁化目標：隔空推／拉3格；近戰1格未磁化目標：充雷並擊退2格", false, false, Color.WHITE, false,
				func() -> void:
					main.magnet_push_mode = not main.magnet_push_mode
					main.call("_refresh_action_bar")
					main.call("_update_hover_preview"),
				"BtnMagnetMode"
			)
		elif dmode == "CARDINAL":
			main.board_view.hovered_aim_dir = main.chosen_dir
			var lbl_d := Label.new()
			lbl_d.text = "方向 [拖曳/滾輪/Tab]："
			lbl_d.add_theme_font_size_override("font_size", 12)
			main.dir_bar.add_child(lbl_d)
			for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
				add_bar_btn(
					main.dir_bar, EWTypes.DIR_ARROWS[d], "", false, main.chosen_dir == d, EWTheme.col("gold"), false,
					func() -> void:
						main.chosen_dir = d
						main.set("_manual_dir_locked", true)
						main.board_view.hovered_aim_dir = main.chosen_dir
						main.call("_refresh_action_bar")
						main.call("_update_hover_preview"),
					"BtnDir_" + String(EWSerializer.DIR_TO_STR.get(d, str(d)))
				)

		var lbl_sd := Label.new()
		lbl_sd.text = "  " + String(sk["desc"])
		EWTheme.configure_clipped_label(lbl_sd, true)
		lbl_sd.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
		lbl_sd.add_theme_color_override("font_color", EWTheme.col("subtle"))
		main.dir_bar.add_child(lbl_sd)
	else:
		var lbl_tip := Label.new()
		lbl_tip.text = "直接點擊淡藍格移動（移後點金框靈步 -1◆）；雙擊技能鍵或 [Shift] 增幅；右鍵永遠取消；[V] 切換紙雕/藍圖。"
		EWTheme.configure_clipped_label(lbl_tip, true)
		lbl_tip.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
		lbl_tip.add_theme_color_override("font_color", EWTheme.col("muted"))
		main.dir_bar.add_child(lbl_tip)


static func build_agent_ui_snapshot(main: Control) -> Dictionary:
	## Machine-readable runtime UI telemetry & layout defect audit for AI vision/input agents.
	var vp_size := main.size
	var controls: Dictionary = {}
	var defects: Array[String] = []
	var named_refs: Dictionary = {
		"RootMargin": main.root_margin,
		"BoardView": main.board_view,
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
