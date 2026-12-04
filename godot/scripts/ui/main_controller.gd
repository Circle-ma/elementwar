extends Control

## ELEMENT WARS v5 - Main Tactical Game Controller
## Supports 4-Stage Expedition Campaign (Biomes + Waves + Sequence 9->6 + Double-Edged Relics),
## Free-Action Catalysts, Persistent Overwatch, Procedural Synth Audio, & Causal Playback.

const EWAudioScript = preload("res://scripts/ui/ew_audio.gd")

var state: EWState
var campaign: EWCampaign = EWCampaign.new()
var audio: Node = EWAudioScript.new()
var settings: EWSettings = EWSettings.new()
var tutorial_ui: TutorialUI = TutorialUI.new()
var tutorial_active: bool = false
var tutorial_lesson_id: String = ""
var tutorial_step_idx: int = 0
var tutorial_completed_notified: bool = false
var tutorial_stuck_now: bool = false
var tutorial_ui_flags: Dictionary = {}
var tutorial_completed_map: Dictionary = {}
var undo_stack: Array[EWState] = []
var round_start_state: EWState
var editor_snapshot: EWState = null
var sandbox_open: bool = false
var sandbox_editing: bool = false
var scenario_entries: Array[Dictionary] = []

var selected_hero_id: String = ""
var active_mode: String = "IDLE" # IDLE, MOVE, FLUX_SHIFT, SKILL, OVERWATCH, REWRITE_LAW
var active_skill_id: String = ""
var empower_on: bool = false
var chosen_dir: int = EWTypes.Dir.E
var chosen_law_kind: int = EWTypes.LawKind.CONDUCTIVE
var magnet_push_mode: bool = false
var end_turn_hovered: bool = false
var is_animating: bool = false
var session_epoch: int = 0
var current_scenario_idx: int = 0

var ui_font: SystemFont

# UI Node Refs
var root_margin: MarginContainer
var board_view: BoardView
var scenario_opt: OptionButton
var btn_tutorial: Button
var btn_expedition: Button
var btn_codex: Button
var btn_fullscreen: Button
var btn_settings: Button
var lbl_sequence: Label
var lbl_biome: Label
var lbl_round_beat: Label
var lbl_wind: Label
var btn_flip_wind: Button
var lbl_flux: Label
var btn_pulse_preview: Button
var btn_mute: Button
var btn_sandbox: Button
var right_panel: PanelContainer
var sandbox_panel: SandboxPanel

var lbl_objective: Label
var lbl_hint: Label
var btn_hint_toggle: Button
var puzzle_hint_revealed: bool = false
var hero_cards_box: VBoxContainer
var intent_list_box: VBoxContainer

var lbl_tile_info: RichTextLabel
var lbl_preview_info: RichTextLabel
var log_box: RichTextLabel

var action_bar: HFlowContainer
var dir_bar: HBoxContainer
var btn_empower: Button
var btn_undo: Button
var btn_reset_turn: Button
var btn_end_turn: Button

var chain_banner: PanelContainer
var lbl_chain_banner: Label
var result_backdrop: ColorRect
var result_overlay: PanelContainer
var lbl_result_title: Label
var lbl_result_desc: Label
var btn_result_primary: Button
var btn_result_secondary: Button
var _end_modal_presented: bool = false
var _end_modal_pending: bool = false

# Expedition Inter-Stage Relic Draft Modal
var campaign_draft_ui: CampaignDraftUI = CampaignDraftUI.new()
var campaign_overlay: PanelContainer
var lbl_camp_sub: Label
var selected_draft_relic: String = ""
var _syncing_chrome: bool = false


func _ready() -> void:
	tutorial_completed_map = EWTutorial.load_completed_lessons()
	settings.load_from_disk()
	add_child(audio)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_min_size(Vector2i(960, 540))
	_setup_theme()
	_build_ui()
	settings.build_modal(self)
	settings.settings_changed.connect(_on_settings_changed)
	_on_settings_changed()
	_disable_plain_button_focus(self)
	_load_scenario(0)
	tutorial_ui.show_welcome()


func _setup_theme() -> void:
	ui_font = EWTheme.create_ui_font()
	theme = EWTheme.build_theme(ui_font)


func _on_settings_changed() -> void:
	settings.apply_to_runtime(self, audio, board_view)
	_syncing_chrome = true
	if btn_mute != null:
		btn_mute.button_pressed = settings.audio_muted
		btn_mute.text = "🔇" if settings.audio_muted else "🔊"
	_syncing_chrome = false


func _set_result_visible(vis: bool) -> void:
	if result_backdrop != null:
		result_backdrop.visible = vis
	if result_overlay != null:
		result_overlay.visible = vis


func _set_campaign_visible(vis: bool) -> void:
	campaign_draft_ui.set_visible(vis)


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true

	var bg := ColorRect.new()
	bg.color = EWTheme.COLOR_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	root_margin = MarginContainer.new()
	root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 10)
	root_margin.add_theme_constant_override("margin_right", 10)
	root_margin.add_theme_constant_override("margin_top", 8)
	root_margin.add_theme_constant_override("margin_bottom", 8)
	add_child(root_margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 6)
	root_margin.add_child(root_vbox)

	_build_top_chrome(root_vbox)

	var mid_h := HBoxContainer.new()
	mid_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_h.add_theme_constant_override("separation", 8)
	root_vbox.add_child(mid_h)

	_build_left_sidebar(mid_h)
	var coach_slot := _build_center_board(mid_h)
	_build_right_sidebar(mid_h)
	_build_bottom_deck(root_vbox)
	_wire_tutorial_ui(coach_slot)


func _build_top_chrome(root_vbox: VBoxContainer) -> void:
	var top_panel := PanelContainer.new()
	top_panel.theme_type_variation = &"PanelStrip"
	root_vbox.add_child(top_panel)
	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 6)
	top_panel.add_child(top_h)

	var lbl_logo := Label.new()
	lbl_logo.text = "ELEMENT WARS v5"
	lbl_logo.add_theme_font_size_override("font_size", EWTheme.FONT_TITLE)
	lbl_logo.add_theme_color_override("font_color", EWTheme.COLOR_ACCENT_GOLD)
	top_h.add_child(lbl_logo)

	btn_tutorial = _add_bar_btn(
		top_h, "📖 新手學院", "", false, true, EWTheme.COLOR_ACCENT_SUCCESS, false,
		func() -> void: tutorial_ui.show_lesson_picker(tutorial_completed_map)
	)
	btn_expedition = _add_bar_btn(
		top_h, "⚔ 遠征(4關)", "", false, true, EWTheme.COLOR_ACCENT_GOLD, false, start_expedition
	)

	scenario_opt = OptionButton.new()
	EWTheme.configure_bounded_option(scenario_opt, 180.0)
	scenario_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scenario_opt.size_flags_stretch_ratio = 0.65
	_rebuild_scenario_dropdown()
	scenario_opt.item_selected.connect(func(idx: int) -> void:
		_exit_tutorial_mode()
		campaign.active = false
		_load_scenario(idx)
	)
	top_h.add_child(scenario_opt)

	_add_bar_btn(
		top_h, "重開本關", "", false, false, Color.WHITE, false,
		func() -> void:
			if tutorial_active: start_tutorial_lesson(tutorial_lesson_id)
			elif campaign.active: _apply_loaded_state(campaign.build_current_stage_state())
			else: _load_scenario(current_scenario_idx)
	)

	var spacer1 := Control.new()
	spacer1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer1.size_flags_stretch_ratio = 1.0
	top_h.add_child(spacer1)

	btn_pulse_preview = Button.new()
	btn_pulse_preview.text = "[P] 預覽脈搏"
	btn_pulse_preview.toggle_mode = true
	btn_pulse_preview.toggled.connect(func(on: bool) -> void:
		board_view.show_pulse_preview = on
		if on and tutorial_active:
			tutorial_ui_flags["pulse_previewed"] = true
			_sync_tutorial_guidance()
		_refresh_pulse_preview()
		board_view.queue_redraw()
	)
	top_h.add_child(btn_pulse_preview)

	btn_codex = _add_bar_btn(
		top_h, "[H] 圖鑑", "", false, true, EWTheme.COLOR_ACCENT_CYAN, false,
		func() -> void: tutorial_ui.toggle_codex()
	)

	btn_sandbox = Button.new()
	btn_sandbox.text = "[F2] 沙盒"
	btn_sandbox.toggle_mode = true
	btn_sandbox.add_theme_color_override("font_color", EWTheme.COLOR_ACCENT_CYAN)
	btn_sandbox.toggled.connect(_on_sandbox_toggled)
	top_h.add_child(btn_sandbox)

	btn_mute = Button.new()
	btn_mute.text = "🔊"
	btn_mute.tooltip_text = "開關程序合成音效"
	btn_mute.toggle_mode = true
	btn_mute.toggled.connect(func(off: bool) -> void:
		if _syncing_chrome: return
		settings.audio_muted = off
		settings.save_to_disk()
		_on_settings_changed()
	)
	top_h.add_child(btn_mute)

	btn_fullscreen = _add_bar_btn(top_h, "⛶", "切換全螢幕 [F11]", false, false, Color.WHITE, false, _toggle_fullscreen)
	btn_settings = _add_bar_btn(
		top_h, "⚙", "顯示比例、介面縮放、音效與節奏設定", false, false, Color.WHITE, false,
		func() -> void: settings.toggle_modal()
	)

	# --- TOP ROW 2: TACTICAL TELEMETRY STRIP ---
	var status_panel := PanelContainer.new()
	status_panel.theme_type_variation = &"PanelStrip"
	root_vbox.add_child(status_panel)
	var status_h := HBoxContainer.new()
	status_h.add_theme_constant_override("separation", 10)
	status_panel.add_child(status_h)

	lbl_sequence = Label.new()
	lbl_sequence.add_theme_color_override("font_color", EWTheme.COLOR_ACCENT_PURPLE)
	status_h.add_child(lbl_sequence)

	lbl_biome = Label.new()
	lbl_biome.add_theme_color_override("font_color", EWTheme.COLOR_ACCENT_SKY)
	status_h.add_child(lbl_biome)

	lbl_round_beat = Label.new()
	lbl_round_beat.add_theme_color_override("font_color", EWTheme.COLOR_TEXT)
	EWTheme.configure_clipped_label(lbl_round_beat, true)
	status_h.add_child(lbl_round_beat)

	lbl_wind = Label.new()
	lbl_wind.add_theme_color_override("font_color", EWTheme.COLOR_ACCENT_CYAN)
	status_h.add_child(lbl_wind)

	btn_flip_wind = Button.new()
	btn_flip_wind.text = "逆風鈴"
	btn_flip_wind.tooltip_text = "裝備《2-54 逆風風鈴》每輪免費反轉戰場風向"
	btn_flip_wind.visible = false
	btn_flip_wind.pressed.connect(_on_flip_wind_pressed)
	status_h.add_child(btn_flip_wind)

	lbl_flux = Label.new()
	lbl_flux.add_theme_font_size_override("font_size", EWTheme.FONT_TITLE)
	lbl_flux.add_theme_color_override("font_color", EWTheme.COLOR_ACCENT_GOLD)
	status_h.add_child(lbl_flux)


func _build_left_sidebar(mid_h: HBoxContainer) -> void:
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(276, 0)
	left_panel.clip_contents = true
	mid_h.add_child(left_panel)
	var left_v := VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 6)
	left_panel.add_child(left_v)

	lbl_objective = Label.new()
	EWTheme.configure_wrapped_label(lbl_objective)
	lbl_objective.custom_minimum_size = Vector2(1, 0)
	lbl_objective.add_theme_color_override("font_color", EWTheme.COLOR_ACCENT_GOLD)
	lbl_objective.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
	left_v.add_child(lbl_objective)

	lbl_hint = Label.new()
	EWTheme.configure_wrapped_label(lbl_hint)
	lbl_hint.custom_minimum_size = Vector2(1, 0)
	lbl_hint.add_theme_color_override("font_color", EWTheme.COLOR_ACCENT_SKY)
	lbl_hint.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
	left_v.add_child(lbl_hint)

	btn_hint_toggle = Button.new()
	btn_hint_toggle.text = "💡 顯示解謎提示"
	btn_hint_toggle.visible = false
	btn_hint_toggle.pressed.connect(func() -> void:
		puzzle_hint_revealed = not puzzle_hint_revealed
		_refresh_ui()
	)
	left_v.add_child(btn_hint_toggle)

	left_v.add_child(HSeparator.new())
	left_v.add_child(EWTheme.make_section_label("三人小隊 (快捷鍵 1 / 2 / 3)"))

	hero_cards_box = VBoxContainer.new()
	hero_cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_cards_box.add_theme_constant_override("separation", 5)
	left_v.add_child(hero_cards_box)

	left_v.add_child(HSeparator.new())
	left_v.add_child(EWTheme.make_section_label("敵方預告隊列 (Beat 4 順序)", EWTheme.COLOR_ACCENT_DANGER))

	var int_scroll := ScrollContainer.new()
	int_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	int_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_v.add_child(int_scroll)
	intent_list_box = VBoxContainer.new()
	intent_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intent_list_box.add_theme_constant_override("separation", 4)
	int_scroll.add_child(intent_list_box)


func _build_center_board(mid_h: HBoxContainer) -> VBoxContainer:
	var center_v := VBoxContainer.new()
	center_v.custom_minimum_size = Vector2(360, 0)
	center_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_v.add_theme_constant_override("separation", 6)
	mid_h.add_child(center_v)

	var coach_slot := VBoxContainer.new()
	coach_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_v.add_child(coach_slot)

	var board_holder := Control.new()
	board_holder.clip_contents = true
	board_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_v.add_child(board_holder)

	board_view = BoardView.new()
	board_view.ui_font = ui_font
	board_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board_view.tile_hovered.connect(_on_tile_hovered)
	board_view.tile_clicked.connect(_on_tile_clicked)
	board_view.tile_drag_aimed.connect(_on_tile_drag_aimed)
	board_view.tile_drag_released.connect(_on_tile_drag_released)
	board_view.tile_drag_painted.connect(func(coord: Vector2i, btn_idx: int) -> void:
		if sandbox_open and sandbox_editing:
			sandbox_panel.apply_brush(coord, btn_idx)
	)
	board_holder.add_child(board_view)

	# Chain Callout Floating Banner (Auto-centered, zero hardcoded offsets)
	var banner_margin := MarginContainer.new()
	banner_margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	banner_margin.add_theme_constant_override("margin_top", 12)
	banner_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_holder.add_child(banner_margin)
	var banner_center := CenterContainer.new()
	banner_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_margin.add_child(banner_center)

	chain_banner = PanelContainer.new()
	chain_banner.visible = false
	chain_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chain_banner.theme_type_variation = &"PanelBanner"
	lbl_chain_banner = Label.new()
	lbl_chain_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_chain_banner.theme_type_variation = &"LabelHeading"
	chain_banner.add_child(lbl_chain_banner)
	banner_center.add_child(chain_banner)

	# Standard Victory / Defeat Overlay (Auto-centered modal)
	var res_m := EWTheme.create_modal(board_holder, Vector2(390, 185), &"PanelModal", EWTheme.COLOR_BACKDROP_LIGHT, false)
	result_backdrop = res_m["backdrop"]
	result_overlay = res_m["panel"]
	result_overlay.visible = false
	var ro_v: VBoxContainer = res_m["body"]
	lbl_result_title = Label.new()
	lbl_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_result_title.theme_type_variation = &"LabelHeading"
	ro_v.add_child(lbl_result_title)
	lbl_result_desc = Label.new()
	lbl_result_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	EWTheme.configure_wrapped_label(lbl_result_desc)
	ro_v.add_child(lbl_result_desc)
	var ro_btns := HBoxContainer.new()
	ro_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	ro_btns.add_theme_constant_override("separation", 12)
	ro_v.add_child(ro_btns)
	btn_result_primary = _add_bar_btn(
		ro_btns, "再戰本關", "", false, false, Color.WHITE, false, _on_result_primary_pressed
	)
	btn_result_secondary = _add_bar_btn(
		ro_btns, "下一個關卡 →", "", false, false, Color.WHITE, false, _on_result_secondary_pressed
	)

	# Expedition Inter-Stage Relic Draft & Sequence Promotion Modal
	campaign_draft_ui.build_into(board_holder)
	campaign_overlay = campaign_draft_ui.overlay
	lbl_camp_sub = campaign_draft_ui.lbl_sub
	campaign_draft_ui.draft_confirmed.connect(func(rid: String, _hid: String) -> void:
		selected_draft_relic = rid
		_on_confirm_campaign_draft()
	)
	campaign_draft_ui.rest_chosen.connect(_on_campaign_rest)
	return coach_slot


func _build_right_sidebar(mid_h: HBoxContainer) -> void:
	right_panel = PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(304, 0)
	right_panel.clip_contents = true
	mid_h.add_child(right_panel)
	var right_v := VBoxContainer.new()
	right_v.add_theme_constant_override("separation", 5)
	right_panel.add_child(right_v)

	right_v.add_child(EWTheme.make_section_label("四層物質檢視器 (懸停格)"))
	lbl_tile_info = RichTextLabel.new()
	EWTheme.configure_scrollable_rich_text(lbl_tile_info, 100.0, 1.25)
	right_v.add_child(lbl_tile_info)

	right_v.add_child(HSeparator.new())
	right_v.add_child(EWTheme.make_section_label("確定性未來預演", EWTheme.COLOR_ACCENT_GOLD))
	lbl_preview_info = RichTextLabel.new()
	EWTheme.configure_scrollable_rich_text(lbl_preview_info, 85.0, 1.0)
	right_v.add_child(lbl_preview_info)

	right_v.add_child(HSeparator.new())
	right_v.add_child(EWTheme.make_section_label("因果事件日誌"))
	log_box = RichTextLabel.new()
	EWTheme.configure_scrollable_rich_text(log_box, 100.0, 1.35)
	log_box.scroll_following = true
	right_v.add_child(log_box)

	sandbox_panel = SandboxPanel.new()
	sandbox_panel.visible = false
	sandbox_panel.state_modified.connect(func() -> void: _refresh_ui())
	sandbox_panel.toggle_playtest_requested.connect(_on_sandbox_playtest_toggle)
	sandbox_panel.level_loaded.connect(func(new_st: EWState) -> void: _apply_loaded_state(new_st))
	sandbox_panel.custom_levels_changed.connect(_rebuild_scenario_dropdown)
	sandbox_panel.brush_changed.connect(func(lbl: String) -> void:
		board_view.sandbox_brush_label = lbl
		board_view.queue_redraw()
	)
	sandbox_panel.request_log.connect(_append_log)
	mid_h.add_child(sandbox_panel)


func _build_bottom_deck(root_vbox: VBoxContainer) -> void:
	var bot_panel := PanelContainer.new()
	bot_panel.custom_minimum_size = Vector2(0, 84)
	root_vbox.add_child(bot_panel)
	var bot_h := HBoxContainer.new()
	bot_h.add_theme_constant_override("separation", 10)
	bot_panel.add_child(bot_h)

	var deck_v := VBoxContainer.new()
	deck_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_v.add_theme_constant_override("separation", 5)
	bot_h.add_child(deck_v)

	action_bar = HFlowContainer.new()
	action_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_bar.add_theme_constant_override("h_separation", 6)
	action_bar.add_theme_constant_override("v_separation", 4)
	deck_v.add_child(action_bar)

	dir_bar = HBoxContainer.new()
	dir_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dir_bar.add_theme_constant_override("separation", 6)
	deck_v.add_child(dir_bar)

	var ctrl_v := VBoxContainer.new()
	ctrl_v.add_theme_constant_override("separation", 5)
	bot_h.add_child(ctrl_v)

	var undo_h := HBoxContainer.new()
	undo_h.add_theme_constant_override("separation", 6)
	ctrl_v.add_child(undo_h)

	btn_undo = _add_bar_btn(undo_h, "[Z] 悔棋", "", false, false, Color.WHITE, false, _on_undo)
	btn_undo.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	btn_reset_turn = _add_bar_btn(undo_h, "[R] 重置本輪", "", false, false, Color.WHITE, false, _on_reset_turn)
	btn_reset_turn.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	btn_end_turn = Button.new()
	btn_end_turn.text = "[Space] 結束回合 → 世界脈搏"
	btn_end_turn.tooltip_text = "懸停可預演本回合 Beat 3 世界脈搏＋Beat 4 敵勢結算完整結果"
	btn_end_turn.custom_minimum_size = Vector2(210, 40)
	btn_end_turn.add_theme_color_override("font_color", EWTheme.COLOR_ACCENT_GOLD)
	btn_end_turn.pressed.connect(_on_end_turn)
	btn_end_turn.mouse_entered.connect(func() -> void:
		end_turn_hovered = true
		_update_hover_preview()
	)
	btn_end_turn.mouse_exited.connect(func() -> void:
		end_turn_hovered = false
		_update_hover_preview()
	)
	ctrl_v.add_child(btn_end_turn)


func _wire_tutorial_ui(coach_slot: VBoxContainer) -> void:
	tutorial_ui.build_into(self, coach_slot)
	tutorial_ui.start_lesson_requested.connect(start_tutorial_lesson)
	tutorial_ui.start_expedition_requested.connect(start_expedition)
	tutorial_ui.open_puzzles_requested.connect(func() -> void:
		_exit_tutorial_mode()
		campaign.active = false
		if scenario_entries.size() > 4:
			scenario_opt.select(4)
			_load_scenario(4)
	)
	tutorial_ui.restart_lesson_requested.connect(func() -> void:
		if tutorial_lesson_id != "":
			start_tutorial_lesson(tutorial_lesson_id)
	)
	tutorial_ui.next_lesson_requested.connect(func() -> void:
		var nxt := EWTutorial.get_next_lesson_id(tutorial_lesson_id)
		if nxt != "":
			start_tutorial_lesson(nxt)
		else:
			_exit_tutorial_mode()
			start_expedition()
	)
	tutorial_ui.exit_tutorial_requested.connect(func() -> void:
		_exit_tutorial_mode()
		_load_scenario(current_scenario_idx)
	)
	tutorial_ui.freeplay_requested.connect(func() -> void:
		_exit_tutorial_mode()
		_refresh_ui()
	)


func start_expedition() -> void:
	_exit_tutorial_mode()
	tutorial_ui.hide_welcome()
	var st := campaign.start_new()
	scenario_opt.select(0)
	_apply_loaded_state(st)
	_append_log("[color=#ffe45c]⚔ 開啟四關遠征戰役！小隊生命恢復＋雙刃封印物構築啟動！[/color]")


func start_tutorial_lesson(lesson_id: String) -> void:
	if sandbox_open:
		btn_sandbox.button_pressed = false
	campaign.active = false
	tutorial_active = true
	tutorial_lesson_id = lesson_id
	tutorial_step_idx = 0
	tutorial_completed_notified = false
	tutorial_stuck_now = false
	tutorial_ui_flags = {}
	chosen_dir = EWTypes.Dir.E
	chosen_law_kind = EWTypes.LawKind.CONDUCTIVE
	magnet_push_mode = false
	tutorial_ui.hide_welcome()
	tutorial_ui.hide_lesson_picker()
	tutorial_ui.hide_complete()
	tutorial_ui.coach_panel.visible = true
	var st := EWTutorial.build_lesson_state(lesson_id)
	_apply_loaded_state(st)


func _clear_tutorial_board_hints() -> void:
	if board_view != null:
		board_view.tutorial_focus_tiles = []
		board_view.tutorial_focus_label = ""
		board_view.tutorial_arrow_from = Vector2i(-1, -1)
		board_view.tutorial_arrow_to = Vector2i(-1, -1)


func _exit_tutorial_mode() -> void:
	tutorial_active = false
	tutorial_completed_notified = false
	tutorial_stuck_now = false
	if tutorial_ui != null:
		if tutorial_ui.coach_panel != null:
			tutorial_ui.coach_panel.visible = false
		tutorial_ui.hide_complete()
	_clear_tutorial_board_hints()
	for b: Button in [btn_pulse_preview, btn_undo, btn_end_turn]:
		_apply_tut_btn_glow(b, false)


func _apply_tut_btn_glow(btn: Button, active: bool) -> void:
	if btn == null:
		return
	btn.theme_type_variation = &"ButtonTutorialGlow" if active else &""


func _get_active_tutorial_step() -> Dictionary:
	if not tutorial_active:
		return {}
	var steps := EWTutorial.get_lesson_steps(tutorial_lesson_id)
	if tutorial_step_idx >= 0 and tutorial_step_idx < steps.size():
		return steps[tutorial_step_idx]
	return {}


func _sync_tutorial_guidance() -> void:
	if not tutorial_active or state == null:
		return
	var steps := EWTutorial.get_lesson_steps(tutorial_lesson_id)
	var prog := EWTutorial.evaluate_progress(tutorial_lesson_id, state, tutorial_ui_flags, tutorial_step_idx)
	var new_step := int(prog["step_idx"])
	var done := bool(prog["completed"])
	var stuck := bool(prog["stuck"])
	if new_step != tutorial_step_idx:
		tutorial_step_idx = new_step
		chosen_dir = EWTypes.Dir.E
		chosen_law_kind = EWTypes.LawKind.CONDUCTIVE
		magnet_push_mode = false
	tutorial_stuck_now = stuck
	tutorial_ui.update_coach(tutorial_lesson_id, tutorial_step_idx, steps, done, stuck, String(prog["stuck_hint"]))

	if done:
		_clear_tutorial_board_hints()
		for b: Button in [btn_pulse_preview, btn_undo, btn_end_turn]:
			_apply_tut_btn_glow(b, false)
		if not tutorial_completed_notified:
			tutorial_completed_notified = true
			tutorial_completed_map[tutorial_lesson_id] = true
			EWTutorial.save_completed_lessons(tutorial_completed_map)
			_set_result_visible(false)
			tutorial_ui.show_complete(tutorial_lesson_id)
		return

	_sync_tutorial_board_and_controls()


func _sync_tutorial_board_and_controls() -> void:
	if not tutorial_active:
		return
	var step := _get_active_tutorial_step()
	if step.is_empty():
		return
	var act: String = String(step.get("hint_action", ""))
	_apply_tut_btn_glow(btn_undo, tutorial_stuck_now and not undo_stack.is_empty())
	_apply_tut_btn_glow(btn_pulse_preview, not tutorial_stuck_now and act == "PULSE_PREVIEW")
	_apply_tut_btn_glow(btn_end_turn, not tutorial_stuck_now and act == "END_TURN")

	if tutorial_stuck_now:
		_clear_tutorial_board_hints()
	else:
		var ftiles: Array[Vector2i] = []
		for tp in step.get("focus_tiles", []):
			if tp is Vector2i:
				ftiles.append(tp)
		board_view.tutorial_focus_tiles = ftiles
		board_view.tutorial_focus_label = String(step.get("focus_label", ""))
		board_view.tutorial_arrow_from = step.get("arrow_from", Vector2i(-1, -1))
		board_view.tutorial_arrow_to = step.get("arrow_to", Vector2i(-1, -1))
	board_view.queue_redraw()


func _open_campaign_draft() -> void:
	campaign_draft_ui.open(campaign, state)
	selected_draft_relic = campaign_draft_ui.selected_relic_id


func _on_confirm_campaign_draft() -> void:
	var rid := selected_draft_relic if selected_draft_relic != "" else campaign_draft_ui.selected_relic_id
	var hid := campaign_draft_ui.get_selected_hero_id()
	var next_st := campaign.advance_after_victory(state, rid, hid)
	_set_campaign_visible(false)
	scenario_opt.select(campaign.stage_index)
	_apply_loaded_state(next_st)


func _on_campaign_rest() -> void:
	var next_st := campaign.advance_after_victory(state, "", "")
	_set_campaign_visible(false)
	scenario_opt.select(campaign.stage_index)
	_apply_loaded_state(next_st)


# ==============================================================================
# SCENARIO LIFECYCLE & STATE REFRESH
# ==============================================================================

func _rebuild_scenario_dropdown() -> void:
	scenario_entries.clear()
	scenario_opt.clear()
	for sc in EWScenarios.get_scenario_list():
		scenario_entries.append({"kind": "BUILTIN", "id": sc["id"], "title": sc["title"]})
		scenario_opt.add_item("[%s] %s" % [sc["tag"], sc["title"]])
	for cl in EWSerializer.list_custom_levels():
		scenario_entries.append({"kind": "FILE", "path": cl["path"], "title": cl["title"]})
		scenario_opt.add_item("[自訂] %s" % cl["title"])


func _load_scenario(idx: int) -> void:
	if idx < 0 or idx >= scenario_entries.size():
		return
	current_scenario_idx = idx
	var entry: Dictionary = scenario_entries[idx]
	var loaded_st: EWState = null
	if entry["kind"] == "BUILTIN":
		loaded_st = EWScenarios.build(entry["id"])
	else:
		var res := EWSerializer.load_json(entry["path"], true)
		if res["valid"]:
			loaded_st = res["state"]
		else:
			_append_log("[color=#ef6060]載入自訂關卡失敗：%s[/color]" % "; ".join(res["errors"]))
			return
	_apply_loaded_state(loaded_st)


func _apply_loaded_state(new_st: EWState) -> void:
	session_epoch += 1
	is_animating = false
	_end_modal_presented = false
	_end_modal_pending = false
	state = new_st
	puzzle_hint_revealed = false
	undo_stack.clear()
	round_start_state = state.clone()
	editor_snapshot = state.clone() if sandbox_open else null
	_set_result_visible(false)
	_set_campaign_visible(false)
	chain_banner.visible = false
	board_view.visual_offsets.clear()
	log_box.clear()
	_append_log("[color=#f2cf66]=== 載入：%s (序列 %d) ===[/color]" % [state.scenario_title, state.sequence_rank])
	_append_log("[color=#99c8e8]%s[/color]" % state.objective_text)

	var heroes := state.get_heroes()
	selected_hero_id = heroes[0].id if not heroes.is_empty() else ""
	_set_mode("IDLE")
	_refresh_ui()


func _on_sandbox_toggled(on: bool) -> void:
	sandbox_open = on
	sandbox_editing = on
	right_panel.visible = not on
	sandbox_panel.visible = on
	board_view.sandbox_edit_mode = on and sandbox_editing
	if on:
		editor_snapshot = state.clone()
		sandbox_panel.refresh_saved_levels()
		board_view.sandbox_brush_label = sandbox_panel.active_brush["label"]
		_set_mode("IDLE")
		_append_log("[color=#66d9ff]✎ 進入開發者沙盒模式（左鍵繪製／右鍵擦除／即時調參）[/color]")
	else:
		board_view.sandbox_edit_mode = false
		_append_log("[color=#66d9ff]▶ 返回標準戰術視圖[/color]")
	_refresh_ui()


func _on_sandbox_playtest_toggle(enter_playtest: bool) -> void:
	if enter_playtest:
		editor_snapshot = state.clone()
		sandbox_editing = false
		board_view.sandbox_edit_mode = false
		state.game_status = "PLAYING"
		state.round = 1
		state.beat = EWTypes.Beat.PLAYER
		if state.intents.is_empty() and not state.get_enemies().is_empty():
			EWAI.generate_telegraphs(state)
		undo_stack.clear()
		round_start_state = state.clone()
		var heroes := state.get_heroes()
		selected_hero_id = heroes[0].id if not heroes.is_empty() else ""
		_set_mode("IDLE")
		_append_log("[color=#5ce68a]▶ 進入自訂關卡實戰測試！[/color]")
	else:
		session_epoch += 1
		is_animating = false
		if editor_snapshot != null:
			state = editor_snapshot.clone()
		sandbox_editing = true
		board_view.sandbox_edit_mode = true
		_set_result_visible(false)
		_set_mode("IDLE")
		_append_log("[color=#66d9ff]✎ 已還原至編輯快照[/color]")
	_refresh_ui()


func _set_mode(mode: String, skill_id: String = "") -> void:
	active_mode = mode
	active_skill_id = skill_id
	if mode != "SKILL":
		empower_on = false
	board_view.active_mode = active_mode
	board_view.active_skill_id = active_skill_id
	board_view.drag_aim_enabled = (mode == "SKILL" and EWQueries.skill_needs_dir(skill_id, empower_on))
	board_view.hovered_aim_dir = chosen_dir
	board_view.preview_result = {}
	board_view.preview_cmd = {}
	_recompute_highlights()
	_refresh_action_bar()
	_sync_tutorial_board_and_controls()
	_update_hover_preview()


func _recompute_highlights() -> void:
	board_view.reachable_tiles = {}
	board_view.valid_targets = []
	if state == null:
		return
	if active_mode == "REWRITE_LAW" and state.flux >= 1:
		board_view.valid_targets = EWQueries.get_law_rewrite_valid_targets(state, chosen_law_kind, "")
		return
	if selected_hero_id == "" or not state.bodies.has(selected_hero_id):
		return
	var h: EWState.BodyEntity = state.bodies[selected_hero_id]
	if active_mode == "MOVE" and not h.moved_this_turn:
		board_view.reachable_tiles = EWQueries.get_reachable_tiles(state, h.id)
	elif active_mode == "FLUX_SHIFT" and state.flux >= 1:
		for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
			var p := h.pos + EWTypes.dir_vec(d)
			if state.in_bounds(p):
				var c := state.cell_at(p)
				if c.terrain.kind != EWTypes.TerrainKind.WALL and c.terrain.kind != EWTypes.TerrainKind.PIT and c.body_id == "":
					board_view.valid_targets.append(p)
	elif active_mode == "OVERWATCH" and state.sequence_rank <= 7 and state.flux >= 1 and not state.overwatch_used_this_turn:
		board_view.valid_targets = EWQueries.get_overwatch_valid_targets(state, h.id)
	elif active_mode == "SKILL" and active_skill_id != "":
		board_view.valid_targets = EWQueries.get_skill_valid_targets(state, h.id, active_skill_id)


func _refresh_ui() -> void:
	board_view.state = state
	board_view.selected_hero_id = selected_hero_id
	_recompute_highlights()
	_sync_tutorial_guidance()
	var tut_step := _get_active_tutorial_step() if (tutorial_active and not tutorial_stuck_now) else {}
	var tut_hero: String = String(tut_step.get("hint_hero", ""))
	var tut_act: String = String(tut_step.get("hint_action", ""))
	var need_hero_switch := (
		tut_hero != "" and tut_hero != selected_hero_id and
		not (tut_act in ["PULSE_PREVIEW", "END_TURN", "REWRITE_LAW"])
	)

	var camp_tag := ("遠征 %d/4 · " % [campaign.stage_index + 1]) if campaign.active else ("學院 · " if tutorial_active else "")
	lbl_sequence.text = "%s序列 %d" % [camp_tag, state.sequence_rank]
	lbl_biome.text = "｜ %s" % String(EWTypes.BIOME_NAMES.get(state.ambient_temp, "溫帶"))
	lbl_biome.tooltip_text = String(EWTypes.BIOME_HINTS.get(state.ambient_temp, ""))
	var biome_cols := {
		EWTypes.AmbientTemp.FROST: Color(0.58, 0.94, 1.0),
		EWTypes.AmbientTemp.ARID: Color(1.0, 0.68, 0.38),
	}
	lbl_biome.add_theme_color_override("font_color", biome_cols.get(state.ambient_temp, Color(0.75, 0.88, 0.82)))

	var beat_names := ["Beat 1：敵勢鎖定", "Beat 2：我方介入", "Beat 3：世界脈搏", "Beat 4：敵勢結算"]
	var beat_str: String = beat_names[clampi(state.beat, 0, beat_names.size() - 1)]
	var max_r_txt := "/%d" % state.max_rounds if state.max_rounds > 0 else ""
	lbl_round_beat.text = "第 %d%s 回合 ｜ %s" % [state.round, max_r_txt, beat_str]
	lbl_wind.text = "戰場風向：%s" % EWTypes.DIR_NAMES[state.wind]
	var orbs := "◆ ".repeat(clampi(state.flux, 0, state.config.max_flux))
	orbs += "◇ ".repeat(maxi(0, state.config.max_flux - state.flux))
	lbl_flux.text = "共鳴靈能：%s(%d/%d)" % [orbs, state.flux, state.config.max_flux]

	var chime_holder := _find_chime_hero()
	btn_flip_wind.visible = chime_holder != null
	if chime_holder != null:
		btn_flip_wind.disabled = chime_holder.free_wind_used or chime_holder.stunned or chime_holder.frozen or is_animating

	lbl_objective.text = "目標：" + state.objective_text
	var is_puzzle := state.scenario_id.begins_with("puzzle_") and not tutorial_active
	btn_hint_toggle.visible = is_puzzle
	if is_puzzle:
		btn_hint_toggle.text = "🙈 隱藏解謎提示" if puzzle_hint_revealed else "💡 顯示解謎提示"
	lbl_hint.visible = puzzle_hint_revealed if is_puzzle else state.hint_text != ""
	lbl_hint.text = state.hint_text

	_clear_container(hero_cards_box)
	var heroes := state.get_heroes()
	for i in range(heroes.size()):
		var h: EWState.BodyEntity = heroes[i]
		var card := EWInspectorFormatter.format_hero_card(i + 1, h)
		var btn := _add_bar_btn(
			hero_cards_box, String(card["text"]), String(card["tooltip"]), false,
			h.id == selected_hero_id, EWTheme.COLOR_ACCENT_GOLD,
			need_hero_switch and h.id == tut_hero,
			func() -> void:
				selected_hero_id = h.id
				_set_mode("MOVE" if not h.moved_this_turn else "IDLE")
				_refresh_ui()
		)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if h.id == selected_hero_id:
			btn.theme_type_variation = &"ButtonActive"

	_clear_container(intent_list_box)
	for it in state.intents:
		var row := EWInspectorFormatter.format_intent_row(state, it)
		var lb := Label.new()
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.add_theme_font_size_override("font_size", 12)
		lb.text = String(row["text"])
		lb.add_theme_color_override("font_color", row["color"])
		intent_list_box.add_child(lb)

	btn_undo.disabled = undo_stack.is_empty() or is_animating
	btn_reset_turn.disabled = is_animating
	btn_end_turn.disabled = is_animating or state.game_status != "PLAYING"
	if not tutorial_active:
		var all_heroes_acted := not heroes.is_empty() and state.game_status == "PLAYING" and state.beat == EWTypes.Beat.PLAYER
		for h in heroes:
			if not h.acted_this_turn and not h.stunned and not h.frozen:
				all_heroes_acted = false
				break
		_apply_tut_btn_glow(btn_end_turn, all_heroes_acted)

	_refresh_action_bar()
	_disable_plain_button_focus(hero_cards_box)
	_disable_plain_button_focus(action_bar)
	_disable_plain_button_focus(dir_bar)
	_refresh_pulse_preview()
	if sandbox_panel != null and sandbox_open:
		sandbox_panel.sync_from_state(state, sandbox_editing)
	_update_tile_inspector(board_view.hovered_tile)
	_update_hover_preview()

	if state.game_status != "PLAYING":
		if tutorial_active and state.game_status == "VICTORY":
			_set_result_visible(false)
		elif not _end_modal_pending:
			_present_end_of_battle_modal()


func _present_end_of_battle_modal() -> void:
	_end_modal_pending = false
	if state == null or state.game_status == "PLAYING":
		return
	if tutorial_active and state.game_status == "VICTORY":
		_set_result_visible(false)
		return
	if not _end_modal_presented:
		_end_modal_presented = true
		audio.play("victory" if state.game_status == "VICTORY" else "defeat", 1.5)
	if state.game_status == "VICTORY" and campaign.active and not campaign.is_final_stage():
		_set_result_visible(false)
		if not campaign_overlay.visible:
			_open_campaign_draft()
		return

	_set_campaign_visible(false)
	_set_result_visible(true)
	var fmt := EWInspectorFormatter.format_battle_result(state, campaign)
	lbl_result_title.text = String(fmt["title"])
	lbl_result_title.add_theme_color_override("font_color", fmt["color"])
	lbl_result_desc.text = String(fmt["desc"])
	btn_result_primary.text = String(fmt["primary"])
	btn_result_secondary.text = String(fmt["secondary"])


func _on_result_primary_pressed() -> void:
	if campaign.active:
		if state.game_status == "VICTORY" and campaign.is_final_stage():
			start_expedition()
		else:
			_apply_loaded_state(campaign.build_current_stage_state())
	else:
		_load_scenario(current_scenario_idx)


func _on_result_secondary_pressed() -> void:
	if campaign.active:
		if state.game_status == "DEFEAT":
			start_expedition()
		else:
			campaign.active = false
			scenario_opt.select(4 if scenario_entries.size() > 4 else 0)
			_load_scenario(4 if scenario_entries.size() > 4 else 0)
	else:
		var nxt := (current_scenario_idx + 1) % maxi(1, scenario_entries.size())
		scenario_opt.select(nxt)
		_load_scenario(nxt)


func _schedule_delayed_end_modal(epoch: int) -> void:
	await get_tree().create_timer(clampf(0.55 / maxf(0.5, settings.anim_speed), 0.15, 0.75)).timeout
	if epoch == session_epoch and state != null and state.game_status != "PLAYING":
		_present_end_of_battle_modal()


func _add_bar_btn(
	parent: Node, label: String, tip: String, is_disabled: bool,
	is_active: bool, active_col: Color, glow: bool, on_press: Callable
) -> Button:
	var btn := Button.new()
	btn.text = label
	if tip != "":
		btn.tooltip_text = tip
	btn.disabled = is_disabled
	if is_active:
		btn.add_theme_color_override("font_color", active_col)
	if glow:
		_apply_tut_btn_glow(btn, true)
	btn.pressed.connect(on_press)
	parent.add_child(btn)
	return btn


func _refresh_action_bar() -> void:
	_clear_container(action_bar)
	_clear_container(dir_bar)

	if state == null or selected_hero_id == "" or not state.bodies.has(selected_hero_id):
		return
	var h: EWState.BodyEntity = state.bodies[selected_hero_id]
	var tut_step := _get_active_tutorial_step() if (tutorial_active and not tutorial_stuck_now) else {}
	var tut_hero: String = String(tut_step.get("hint_hero", ""))
	var tut_act: String = String(tut_step.get("hint_action", ""))
	var hero_ok := (tut_hero == "" or tut_hero == selected_hero_id)
	var locked := is_animating or state.game_status != "PLAYING"

	_add_bar_btn(
		action_bar, "[M] 移動 (%d格)" % EWQueries.get_body_move_budget(h), "",
		locked or h.moved_this_turn, active_mode == "MOVE", Color(0.45, 0.92, 1.0),
		hero_ok and tut_act == "MOVE" and active_mode != "MOVE", func() -> void: _set_mode("MOVE")
	)
	_add_bar_btn(
		action_bar, "[F] 靈步 (1靈)", "",
		locked or state.flux < 1, active_mode == "FLUX_SHIFT", Color(1.0, 0.88, 0.35),
		hero_ok and tut_act == "FLUX_SHIFT" and active_mode != "FLUX_SHIFT", func() -> void: _set_mode("FLUX_SHIFT")
	)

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
	for i in range(skill_order.size()):
		var sid := skill_order[i]
		var sk: Dictionary = EWTypes.SKILLS[sid]
		var is_cat: bool = sk["is_catalyst"]
		var hk: String = hotkeys[i] if i < hotkeys.size() else ""
		var label := (
			"[%s] %s ×%d (1靈·免動)" % [hk, sk["name"].replace(" [速投·1靈]", ""), h.catalysts_left]
			if is_cat else "[%s] %s (%s)" % [hk, sk["name"], sk["verb"]]
		)
		var can_use := not locked and (
			h.catalysts_left > 0 and not h.catalyst_used_this_turn and state.flux >= 1
			if is_cat else not h.acted_this_turn
		)
		var is_sel := active_mode == "SKILL" and active_skill_id == sid
		_add_bar_btn(
			action_bar, label, "%s\n%s" % [sk["desc"], sk["empower_desc"]], not can_use,
			is_sel, sk["color"], hero_ok and want_sid == sid and not is_sel,
			func() -> void: _set_mode("SKILL", sid)
		)

	if state.sequence_rank <= 7:
		var ow_verb: int = int(EWTypes.HERO_OVERWATCH_VERB.get(h.archetype, EWTypes.Verb.SPARK))
		_add_bar_btn(
			action_bar, "[T] 延時符·%s (1靈·免動)" % EWTypes.VERB_NAMES[ow_verb],
			"序列7：消耗1靈能（不佔主行動、駐留2輪！），於指定格預埋[%s]符陣，敵方踏入、推入、增援現身或出手時即時攔截！" % EWTypes.VERB_NAMES[ow_verb],
			locked or state.overwatch_used_this_turn or state.flux < 1,
			active_mode == "OVERWATCH", Color(1.0, 0.88, 0.35),
			hero_ok and tut_act == "OVERWATCH" and active_mode != "OVERWATCH",
			func() -> void: _set_mode("OVERWATCH")
		)
	if state.sequence_rank <= 6:
		_add_bar_btn(
			action_bar, "[L] 轉律 (1靈·4格)",
			"序列6：每輪1次免主行動，耗1靈能於英雄4格內臨時改寫一格材質（導電牆／易碎破壁／鍍金屬）1輪！",
			locked or state.law_rewrite_used or state.flux < 1,
			active_mode == "REWRITE_LAW", Color(0.86, 0.56, 1.0),
			tut_act == "REWRITE_LAW" and active_mode != "REWRITE_LAW",
			func() -> void: _set_mode("REWRITE_LAW")
		)
	_refresh_sub_bar(tut_act)


func _refresh_sub_bar(tut_act: String) -> void:
	if active_mode == "REWRITE_LAW":
		var lbl_lw := Label.new()
		lbl_lw.text = "選擇轉律法則："
		lbl_lw.add_theme_font_size_override("font_size", 12)
		dir_bar.add_child(lbl_lw)
		for lk in [EWTypes.LawKind.CONDUCTIVE, EWTypes.LawKind.BRITTLE, EWTypes.LawKind.METALLIC]:
			_add_bar_btn(
				dir_bar, EWTypes.LAW_NAMES[lk], "", false,
				chosen_law_kind == lk, Color(0.9, 0.65, 1.0), false,
				func() -> void:
					chosen_law_kind = lk; _recompute_highlights(); _refresh_action_bar(); _update_hover_preview()
			)
	elif active_mode == "SKILL" and EWTypes.SKILLS.has(active_skill_id):
		var sk: Dictionary = EWTypes.SKILLS[active_skill_id]
		if sk["can_empower"]:
			btn_empower = Button.new()
			btn_empower.toggle_mode = true
			btn_empower.button_pressed = empower_on
			btn_empower.disabled = state.flux < 1 or state.sequence_rank > 8
			btn_empower.text = "[Shift] 靈能增幅 (+1靈)" if state.sequence_rank <= 8 else "[序列8解鎖增幅]"
			btn_empower.tooltip_text = sk["empower_desc"]
			if tut_act == "SKILL_EMP:" + active_skill_id and not empower_on:
				_apply_tut_btn_glow(btn_empower, true)
			btn_empower.toggled.connect(func(on: bool) -> void:
				empower_on = on
				board_view.drag_aim_enabled = EWQueries.skill_needs_dir(active_skill_id, empower_on)
				_refresh_action_bar()
				_update_hover_preview()
			)
			dir_bar.add_child(btn_empower)

		if active_skill_id == "RAIL_IMPULSE":
			_add_bar_btn(
				dir_bar, "磁引：" + ("推遠(斥)" if magnet_push_mode else "拉近(吸)") + " [可拖曳/右鍵]",
				"同軸已磁化目標：隔空推／拉3格；近戰1格未磁化目標：充雷並擊退2格", false, false, Color.WHITE, false,
				func() -> void: magnet_push_mode = not magnet_push_mode; _refresh_action_bar(); _update_hover_preview()
			)
		elif EWQueries.skill_needs_dir(active_skill_id, empower_on):
			board_view.hovered_aim_dir = chosen_dir
			var lbl_d := Label.new(); lbl_d.text = "方向 [按住拖曳/右鍵]："
			lbl_d.add_theme_font_size_override("font_size", 12); dir_bar.add_child(lbl_d)
			for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
				_add_bar_btn(
					dir_bar, EWTypes.DIR_ARROWS[d], "", false, chosen_dir == d, Color(1.0, 0.9, 0.35), false,
					func() -> void:
						chosen_dir = d; board_view.hovered_aim_dir = chosen_dir
						_refresh_action_bar(); _update_hover_preview()
				)

		var lbl_sd := Label.new()
		lbl_sd.text = "  " + sk["desc"]
		EWTheme.configure_clipped_label(lbl_sd, true)
		lbl_sd.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
		lbl_sd.add_theme_color_override("font_color", EWTheme.COLOR_TEXT_SUBTLE)
		dir_bar.add_child(lbl_sd)
	else:
		var lbl_tip := Label.new()
		lbl_tip.text = "懸停預演確定性未來；方向技可於目標格「按住拖曳」指定方向，右鍵旋轉或取消。"
		EWTheme.configure_clipped_label(lbl_tip, true)
		lbl_tip.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
		lbl_tip.add_theme_color_override("font_color", EWTheme.COLOR_TEXT_MUTED)
		dir_bar.add_child(lbl_tip)


# ==============================================================================
# INPUT, DRAG-TO-AIM, HOVER PREVIEW & COMMAND EXECUTION
# ==============================================================================

func _has_blocking_modal() -> bool:
	return (
		settings.is_modal_visible() or
		tutorial_ui.is_welcome_visible() or tutorial_ui.is_picker_visible() or
		tutorial_ui.is_codex_visible() or tutorial_ui.is_complete_visible() or
		(campaign_overlay != null and campaign_overlay.visible) or
		(result_overlay != null and result_overlay.visible)
	)


func _handle_global_hotkey(kc: int) -> bool:
	var handled := true
	if kc == KEY_F11:
		_toggle_fullscreen()
	elif kc == KEY_H:
		tutorial_ui.toggle_codex()
	elif kc == KEY_ESCAPE:
		if settings.is_modal_visible():
			settings.hide_modal()
		elif tutorial_ui.is_codex_visible():
			tutorial_ui.hide_codex()
		elif tutorial_ui.is_picker_visible():
			tutorial_ui.hide_lesson_picker()
		elif tutorial_ui.is_welcome_visible():
			tutorial_ui.hide_welcome()
		elif tutorial_ui.is_complete_visible():
			tutorial_ui.hide_complete()
		else:
			_set_mode("IDLE")
	else:
		handled = false
	return handled


func _unhandled_input(event: InputEvent) -> void:
	if is_animating or state == null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var kc: int = event.keycode
	if _handle_global_hotkey(kc) or _has_blocking_modal():
		return
	if kc == KEY_F2:
		btn_sandbox.button_pressed = not btn_sandbox.button_pressed
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or sandbox_editing:
		return
	var heroes := state.get_heroes()
	match kc:
		KEY_1, KEY_2, KEY_3:
			var slot := kc - KEY_1
			if slot < heroes.size():
				selected_hero_id = heroes[slot].id
				_set_mode("MOVE" if not heroes[slot].moved_this_turn else "IDLE")
				_refresh_ui()
		KEY_M:
			_set_mode("MOVE")
		KEY_F:
			if state.flux >= 1: _set_mode("FLUX_SHIFT")
		KEY_T:
			if state.sequence_rank <= 7 and state.flux >= 1 and not state.overwatch_used_this_turn: _set_mode("OVERWATCH")
		KEY_L:
			if state.sequence_rank <= 6 and state.flux >= 1 and not state.law_rewrite_used: _set_mode("REWRITE_LAW")
		KEY_Q, KEY_W, KEY_E, KEY_C:
			_select_skill_by_hotkey(kc)
		KEY_SHIFT:
			var can_emp: bool = EWTypes.SKILLS.has(active_skill_id) and bool(EWTypes.SKILLS[active_skill_id].get("can_empower", false))
			if active_mode == "SKILL" and can_emp and state.sequence_rank <= 8 and state.flux >= 1:
				empower_on = not empower_on
				board_view.drag_aim_enabled = EWQueries.skill_needs_dir(active_skill_id, empower_on)
				_refresh_action_bar()
				_update_hover_preview()
		KEY_P:
			btn_pulse_preview.button_pressed = not btn_pulse_preview.button_pressed
		KEY_Z:
			_on_undo()
		KEY_R:
			_on_reset_turn()
		KEY_SPACE:
			_on_end_turn()


func _select_skill_by_hotkey(kc: int) -> void:
	if selected_hero_id == "" or not state.bodies.has(selected_hero_id):
		return
	var h: EWState.BodyEntity = state.bodies[selected_hero_id]
	var non_cat: Array[String] = []
	var cat_id := ""
	for s in h.skills:
		if EWTypes.SKILLS[s]["is_catalyst"]:
			cat_id = s
		else:
			non_cat.append(s)
	match kc:
		KEY_Q:
			if non_cat.size() >= 1 and not h.acted_this_turn: _set_mode("SKILL", non_cat[0])
		KEY_W:
			if non_cat.size() >= 2 and not h.acted_this_turn: _set_mode("SKILL", non_cat[1])
		KEY_E:
			if not h.acted_this_turn: _set_mode("SKILL", "SHOVE")
		KEY_C:
			if cat_id != "" and h.catalysts_left > 0 and not h.catalyst_used_this_turn and state.flux >= 1:
				_set_mode("SKILL", cat_id)


func _on_tile_hovered(coord: Vector2i) -> void:
	_update_tile_inspector(coord)
	_update_hover_preview()


func _on_tile_drag_aimed(coord: Vector2i, dir: int) -> void:
	if dir != EWTypes.Dir.NONE:
		chosen_dir = dir
		if active_skill_id == "RAIL_IMPULSE" and selected_hero_id != "" and state.bodies.has(selected_hero_id):
			var h: EWState.BodyEntity = state.bodies[selected_hero_id]
			var toward := EWTypes.vec_to_dir(h.pos - coord)
			magnet_push_mode = (dir != toward)
		board_view.hovered_tile = coord
		_refresh_action_bar()
		_update_hover_preview()


func _on_tile_drag_released(coord: Vector2i, dir: int) -> void:
	if dir != EWTypes.Dir.NONE:
		_on_tile_drag_aimed(coord, dir)
	var cmd := _build_cmd_for_tile(coord)
	if not cmd.is_empty():
		_commit_command(cmd)


func _build_cmd_for_tile(coord: Vector2i) -> Dictionary:
	var cmd := {}
	if state == null or not state.in_bounds(coord):
		return cmd
	if active_mode == "REWRITE_LAW" and board_view.valid_targets.has(coord):
		cmd = {"type": "REWRITE_LAW", "law_kind": chosen_law_kind, "target": coord, "body_id": ""}
	elif selected_hero_id != "" and state.bodies.has(selected_hero_id):
		var h: EWState.BodyEntity = state.bodies[selected_hero_id]
		if active_mode == "MOVE" and board_view.reachable_tiles.has(coord):
			cmd = {"type": "MOVE", "body_id": selected_hero_id, "target": coord}
		elif active_mode == "FLUX_SHIFT" and board_view.valid_targets.has(coord):
			cmd = {"type": "FLUX_SHIFT", "body_id": selected_hero_id, "target": coord}
		elif active_mode == "OVERWATCH" and board_view.valid_targets.has(coord):
			cmd = {"type": "OVERWATCH", "body_id": selected_hero_id, "target": coord}
		elif active_mode == "SKILL" and board_view.valid_targets.has(coord):
			var dir_arg := chosen_dir
			if active_skill_id == "RAIL_IMPULSE":
				var toward := EWTypes.vec_to_dir(h.pos - coord)
				dir_arg = EWTypes.opposite_dir(toward) if magnet_push_mode else toward
			cmd = {
				"type": "SKILL",
				"body_id": selected_hero_id,
				"skill_id": active_skill_id,
				"target": coord,
				"dir": dir_arg,
				"empowered": empower_on,
			}
	return cmd


func _compute_end_turn_preview() -> Dictionary:
	var res := EWSim.preview_end_turn(state)
	return res if bool(res.get("valid", false)) else {}


func _update_hover_preview() -> void:
	if is_animating or state == null:
		return
	var cmd := _build_cmd_for_tile(board_view.hovered_tile)
	if cmd.is_empty():
		if end_turn_hovered and state.game_status == "PLAYING" and state.beat == EWTypes.Beat.PLAYER:
			var et_res := _compute_end_turn_preview()
			if not et_res.is_empty():
				board_view.preview_result = et_res
				board_view.preview_cmd = {"type": "END_TURN"}
				board_view.queue_redraw()
				lbl_preview_info.text = EWInspectorFormatter.format_end_turn_preview(et_res)
				return
		board_view.preview_result = {}
		board_view.preview_cmd = {}
		board_view.queue_redraw()
		lbl_preview_info.text = "[color=#7b889c]將滑鼠移至高亮格以預演確定性結果；懸停 [結束回合] 可預看脈搏與敵勢結算！[/color]"
		return

	var res := EWSim.simulate(state, cmd)
	board_view.preview_result = res
	board_view.preview_cmd = cmd
	board_view.queue_redraw()
	lbl_preview_info.text = EWInspectorFormatter.format_action_preview(state, res)


func _on_tile_clicked(coord: Vector2i, btn_idx: int) -> void:
	if is_animating or state == null:
		return
	if sandbox_open and sandbox_editing:
		if state.in_bounds(coord):
			sandbox_panel.apply_brush(coord, btn_idx)
		return
	if state.game_status != "PLAYING":
		return

	if btn_idx == MOUSE_BUTTON_RIGHT:
		if active_mode == "SKILL" and active_skill_id == "RAIL_IMPULSE":
			magnet_push_mode = not magnet_push_mode
			_refresh_action_bar()
			_update_hover_preview()
		elif active_mode == "SKILL" and EWQueries.skill_needs_dir(active_skill_id, empower_on):
			chosen_dir = (chosen_dir + 1) % 4
			_refresh_action_bar()
			_update_hover_preview()
		else:
			_set_mode("IDLE")
		return

	if not state.in_bounds(coord):
		return

	var cmd := _build_cmd_for_tile(coord)
	if not cmd.is_empty():
		_commit_command(cmd)
		return

	var b := state.body_at(coord)
	if b != null and b.faction == EWTypes.Faction.HERO:
		selected_hero_id = b.id
		_set_mode("MOVE" if not b.moved_this_turn else "IDLE")
		_refresh_ui()


func _commit_command(cmd: Dictionary) -> void:
	var res := EWSim.simulate(state, cmd)
	if not res["valid"]:
		_append_log("[color=#ef6060]無效操作：%s[/color]" % res["error"])
		return
	undo_stack.append(state.clone())
	_apply_beat_result(res, "•")
	if res["chain_name"] != "":
		_append_log("[color=#ffe45c]✦ 湧現連鎖：%s[/color]" % res["chain_name"])
	_set_mode("IDLE")
	if state.game_status != "PLAYING" and not tutorial_active and DisplayServer.get_name() != "headless":
		_end_modal_pending = true
		_refresh_ui()
		_schedule_delayed_end_modal(session_epoch)
	else:
		_refresh_ui()


func _on_flip_wind_pressed() -> void:
	var h := _find_chime_hero()
	if h != null:
		_commit_command({"type": "FLIP_WIND", "body_id": h.id})


func _clear_container(box: Node) -> void:
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()


func _clear_transient_fx() -> void:
	if board_view == null:
		return
	board_view.visual_offsets.clear()
	board_view.floaters.clear()
	board_view.fx_bolts.clear()
	board_view.fx_rings.clear()


func _restore_player_snapshot(snap: EWState, log_msg: String) -> void:
	state = snap
	_end_modal_presented = false
	_end_modal_pending = false
	_set_result_visible(false)
	_set_campaign_visible(false)
	_clear_transient_fx()
	if tutorial_active:
		tutorial_step_idx = 0
		tutorial_completed_notified = false
		tutorial_ui.hide_complete()
	_set_mode("IDLE")
	_append_log(log_msg)
	_refresh_ui()


func _on_undo() -> void:
	if undo_stack.is_empty() or is_animating:
		return
	_restore_player_snapshot(undo_stack.pop_back(), "[color=#8aa2c0]↺ 已悔棋一步[/color]")


func _on_reset_turn() -> void:
	if is_animating or round_start_state == null:
		return
	undo_stack.clear()
	_restore_player_snapshot(round_start_state.clone(), "[color=#8aa2c0]↺ 已重置本回合狀態[/color]")


func _refresh_pulse_preview() -> void:
	if board_view == null or state == null:
		return
	if board_view.show_pulse_preview and state.beat == EWTypes.Beat.PLAYER and state.game_status == "PLAYING":
		board_view.pulse_preview_result = EWSim.simulate(state, {"type": "WORLD_PULSE"})
	else:
		board_view.pulse_preview_result = {}


func _apply_beat_result(res: Dictionary, prefix: String, skip_beat_ev: bool = false) -> void:
	state = res["state"]
	board_view.state = state
	board_view.spawn_event_fx(res["events"])
	audio.play_for_events(res["events"], String(res["chain_name"]))
	for ev in res["events"]:
		var txt: String = String(ev.get("text", ""))
		if txt != "" and (not skip_beat_ev or String(ev.get("type", "")) != "BEAT"):
			_append_log("  %s %s" % [prefix, txt])
	if res["chain_name"] != "":
		_show_chain_banner(res["chain_name"])


func _on_end_turn() -> void:
	if is_animating or state.game_status != "PLAYING" or state.beat != EWTypes.Beat.PLAYER:
		return
	var epoch := session_epoch
	is_animating = true
	_set_mode("IDLE")
	_refresh_ui()

	_append_log("[color=#66d9ff]--- Beat 3：世界脈搏 ---[/color]")
	_apply_beat_result(EWSim.simulate(state, {"type": "WORLD_PULSE"}), "[脈搏]")
	_refresh_ui()

	await get_tree().create_timer(settings.get_beat_delay_sec()).timeout
	if epoch != session_epoch:
		return
	if state.game_status != "PLAYING":
		is_animating = false
		_refresh_ui()
		return

	_append_log("[color=#ff7a7a]--- Beat 4：敵勢結算 ---[/color]")
	_apply_beat_result(EWSim.simulate(state, {"type": "ENEMY_EXEC"}), "[敵勢]")
	_refresh_ui()

	await get_tree().create_timer(settings.get_beat_delay_sec()).timeout
	if epoch != session_epoch:
		return
	if state.game_status != "PLAYING":
		is_animating = false
		_refresh_ui()
		return

	_apply_beat_result(EWSim.simulate(state, {"type": "ADVANCE_ROUND"}), "[增援]", true)
	if state.game_status == "PLAYING":
		_append_log("[color=#f2cf66]=== 第 %d 回合：敵勢鎖定 ===[/color]" % state.round)
		undo_stack.clear()
		round_start_state = state.clone()

	is_animating = false
	var heroes := state.get_heroes()
	if not heroes.is_empty() and not state.bodies.has(selected_hero_id):
		selected_hero_id = heroes[0].id
	_refresh_ui()


func _show_chain_banner(title: String) -> void:
	var epoch := session_epoch
	lbl_chain_banner.text = "✦ " + title + " ✦"
	chain_banner.visible = true
	await get_tree().create_timer(settings.get_banner_duration_sec()).timeout
	if epoch == session_epoch and lbl_chain_banner.text == "✦ " + title + " ✦":
		chain_banner.visible = false


func _update_tile_inspector(coord: Vector2i) -> void:
	lbl_tile_info.text = EWInspectorFormatter.format_tile_inspector(state, coord)


func _toggle_fullscreen() -> void:
	settings.fullscreen = not settings.fullscreen
	settings.save_to_disk()
	_on_settings_changed()


func _disable_plain_button_focus(node: Node) -> void:
	if node is Button and not (node is OptionButton):
		(node as Control).focus_mode = Control.FOCUS_NONE
	for ch in node.get_children():
		_disable_plain_button_focus(ch)


func _find_chime_hero() -> EWState.BodyEntity:
	for h in state.get_heroes():
		if EWState.has_relic_hook(h, "FREE_FLIP_WIND"):
			return h
	return null


func _append_log(bbcode_line: String) -> void:
	log_box.append_text(bbcode_line + "\n")
