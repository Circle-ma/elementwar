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

# Expedition Inter-Stage Relic Draft Modal
var campaign_backdrop: ColorRect
var campaign_overlay: PanelContainer
var lbl_camp_title: Label
var lbl_camp_sub: Label
var camp_hero_opt: OptionButton
var camp_relics_box: HBoxContainer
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
	if campaign_backdrop != null:
		campaign_backdrop.visible = vis
	if campaign_overlay != null:
		campaign_overlay.visible = vis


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

	# --- TOP ROW 1: NAVIGATION & UTILITY CHROME ---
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

	btn_tutorial = Button.new()
	btn_tutorial.text = "📖 新手學院"
	btn_tutorial.add_theme_color_override("font_color", EWTheme.COLOR_ACCENT_SUCCESS)
	btn_tutorial.pressed.connect(func() -> void:
		tutorial_ui.show_lesson_picker(tutorial_completed_map)
	)
	top_h.add_child(btn_tutorial)

	btn_expedition = Button.new()
	btn_expedition.text = "⚔ 遠征(4關)"
	btn_expedition.add_theme_color_override("font_color", EWTheme.COLOR_ACCENT_GOLD)
	btn_expedition.pressed.connect(start_expedition)
	top_h.add_child(btn_expedition)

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

	var btn_restart := Button.new()
	btn_restart.text = "重開本關"
	btn_restart.pressed.connect(func() -> void:
		if tutorial_active:
			start_tutorial_lesson(tutorial_lesson_id)
		elif campaign.active:
			_apply_loaded_state(campaign.build_current_stage_state())
		else:
			_load_scenario(current_scenario_idx)
	)
	top_h.add_child(btn_restart)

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

	btn_codex = Button.new()
	btn_codex.text = "[H] 圖鑑"
	btn_codex.add_theme_color_override("font_color", EWTheme.COLOR_ACCENT_CYAN)
	btn_codex.pressed.connect(func() -> void: tutorial_ui.toggle_codex())
	top_h.add_child(btn_codex)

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
		if _syncing_chrome:
			return
		settings.audio_muted = off
		settings.save_to_disk()
		_on_settings_changed()
	)
	top_h.add_child(btn_mute)

	btn_fullscreen = Button.new()
	btn_fullscreen.text = "⛶"
	btn_fullscreen.tooltip_text = "切換全螢幕 [F11]"
	btn_fullscreen.pressed.connect(_toggle_fullscreen)
	top_h.add_child(btn_fullscreen)

	btn_settings = Button.new()
	btn_settings.text = "⚙"
	btn_settings.tooltip_text = "顯示比例、介面縮放、音效與節奏設定"
	btn_settings.pressed.connect(func() -> void: settings.toggle_modal())
	top_h.add_child(btn_settings)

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

	# --- MIDDLE 3-COLUMN AREA ---
	var mid_h := HBoxContainer.new()
	mid_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_h.add_theme_constant_override("separation", 8)
	root_vbox.add_child(mid_h)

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

	# CENTER COLUMN (Docked Coach Panel + Board Canvas)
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
	var btn_retry := Button.new()
	btn_retry.text = "再戰本關"
	btn_retry.pressed.connect(func() -> void:
		if campaign.active:
			_apply_loaded_state(campaign.build_current_stage_state())
		else:
			_load_scenario(current_scenario_idx)
	)
	ro_btns.add_child(btn_retry)
	var btn_next := Button.new()
	btn_next.text = "下一個關卡 →"
	btn_next.pressed.connect(func() -> void:
		campaign.active = false
		var nxt := (current_scenario_idx + 1) % maxi(1, scenario_entries.size())
		scenario_opt.select(nxt)
		_load_scenario(nxt)
	)
	ro_btns.add_child(btn_next)

	# Expedition Inter-Stage Relic Draft & Sequence Promotion Modal
	_build_campaign_overlay(board_holder)

	# RIGHT PANEL (Proportional scrollable sections, never overflows vertically)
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

	# --- BOTTOM ACTION DECK (HFlowContainer wraps cleanly, zero horizontal blowout) ---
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

	btn_undo = Button.new()
	btn_undo.text = "[Z] 悔棋"
	btn_undo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_undo.pressed.connect(_on_undo)
	undo_h.add_child(btn_undo)

	btn_reset_turn = Button.new()
	btn_reset_turn.text = "[R] 重置本輪"
	btn_reset_turn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_reset_turn.pressed.connect(_on_reset_turn)
	undo_h.add_child(btn_reset_turn)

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

	# Build Tutorial UI Suite (Welcome Launcher, Coach Bar, Picker, Complete & Codex)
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


func _build_campaign_overlay(parent_ctrl: Control) -> void:
	var m := EWTheme.create_modal(parent_ctrl, Vector2(680, 350), &"PanelModal", EWTheme.COLOR_BACKDROP, false)
	campaign_backdrop = m["backdrop"]
	campaign_overlay = m["panel"]
	campaign_overlay.visible = false
	var v: VBoxContainer = m["body"]

	lbl_camp_title = Label.new()
	lbl_camp_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_camp_title.theme_type_variation = &"LabelSubheading"
	v.add_child(lbl_camp_title)

	lbl_camp_sub = Label.new()
	lbl_camp_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	EWTheme.configure_wrapped_label(lbl_camp_sub)
	lbl_camp_sub.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
	v.add_child(lbl_camp_sub)

	var rec_h := HBoxContainer.new()
	rec_h.alignment = BoxContainer.ALIGNMENT_CENTER
	rec_h.add_theme_constant_override("separation", 8)
	v.add_child(rec_h)
	var lbl_rec := Label.new()
	lbl_rec.text = "配戴封印物英雄："
	rec_h.add_child(lbl_rec)
	camp_hero_opt = OptionButton.new()
	EWTheme.configure_bounded_option(camp_hero_opt, 240.0)
	var h_idx := 0
	for arch_key: String in EWTypes.HEROES.keys():
		var hdef: Dictionary = EWTypes.HEROES[arch_key]
		camp_hero_opt.add_item(String(hdef["display_name"]))
		camp_hero_opt.set_item_metadata(h_idx, String(hdef["id"]))
		h_idx += 1
	rec_h.add_child(camp_hero_opt)

	camp_relics_box = HBoxContainer.new()
	camp_relics_box.add_theme_constant_override("separation", 8)
	camp_relics_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(camp_relics_box)

	var draft_btns := HBoxContainer.new()
	draft_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	draft_btns.add_theme_constant_override("separation", 10)
	v.add_child(draft_btns)

	var btn_confirm := Button.new()
	btn_confirm.text = "收容封印物並進軍 (+1 HP) →"
	btn_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_confirm.add_theme_color_override("font_color", EWTheme.COLOR_ACCENT_SUCCESS)
	btn_confirm.pressed.connect(_on_confirm_campaign_draft)
	draft_btns.add_child(btn_confirm)

	var btn_rest := Button.new()
	btn_rest.text = "✦ 放棄封印物・休整淨化 (全隊+3HP / 下關+1靈能)"
	btn_rest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_rest.add_theme_color_override("font_color", EWTheme.COLOR_ACCENT_CYAN)
	btn_rest.pressed.connect(_on_campaign_rest)
	draft_btns.add_child(btn_rest)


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


func _exit_tutorial_mode() -> void:
	tutorial_active = false
	tutorial_completed_notified = false
	tutorial_stuck_now = false
	if tutorial_ui != null:
		if tutorial_ui.coach_panel != null:
			tutorial_ui.coach_panel.visible = false
		tutorial_ui.hide_complete()
	if board_view != null:
		board_view.tutorial_focus_tiles = []
		board_view.tutorial_focus_label = ""
		board_view.tutorial_arrow_from = Vector2i(-1, -1)
		board_view.tutorial_arrow_to = Vector2i(-1, -1)
	if btn_pulse_preview != null:
		_apply_tut_btn_glow(btn_pulse_preview, false)
	if btn_undo != null:
		_apply_tut_btn_glow(btn_undo, false)
	if btn_end_turn != null:
		_apply_tut_btn_glow(btn_end_turn, false)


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
		board_view.tutorial_focus_tiles = []
		board_view.tutorial_focus_label = ""
		board_view.tutorial_arrow_from = Vector2i(-1, -1)
		board_view.tutorial_arrow_to = Vector2i(-1, -1)
		_apply_tut_btn_glow(btn_pulse_preview, false)
		_apply_tut_btn_glow(btn_undo, false)
		_apply_tut_btn_glow(btn_end_turn, false)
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
		board_view.tutorial_focus_tiles = []
		board_view.tutorial_focus_label = ""
		board_view.tutorial_arrow_from = Vector2i(-1, -1)
		board_view.tutorial_arrow_to = Vector2i(-1, -1)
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
	var cur_r := campaign.get_current_rank()
	var nxt_r := campaign.get_next_rank()
	lbl_camp_title.text = "✦ 第 %d 戰域克復 · 序列晉升 %d → %d ✦" % [campaign.stage_index + 1, cur_r, nxt_r]
	var unlock_hint := "解鎖《序列 %d》" % nxt_r
	if nxt_r == 8: unlock_hint += "：全技能靈能增幅"
	elif nxt_r == 7: unlock_hint += "：[T] 延時符 (Overwatch)"
	elif nxt_r == 6: unlock_hint += "：[L] 物質轉律 (Rewrite Law)"
	var sub_lines: Array[String] = [
		"%s。抉擇：【收容雙刃封印物 (+1 HP)】或【放棄並休整淨化 (+3 HP & 下關起手 +1 靈能)】： " % unlock_hint
	]
	var nxt_info := campaign.get_next_stage_preview()
	if not nxt_info.is_empty():
		sub_lines.append("下關情報：%s〔%s〕｜目標：%s" % [
			String(nxt_info.get("title", "")),
			String(nxt_info.get("biome_name", "")),
			String(nxt_info.get("objective", ""))
		])
	lbl_camp_sub.text = "\n".join(sub_lines)

	camp_hero_opt.clear()
	var h_idx := 0
	for arch_key: String in EWTypes.HEROES.keys():
		var hdef: Dictionary = EWTypes.HEROES[arch_key]
		var hid: String = String(hdef["id"])
		var cur_hp := int(state.bodies[hid].hp) if state.bodies.has(hid) else 0
		var max_hp := int(hdef["hp"])
		var owned_cnt: int = (campaign.hero_relics.get(hid, []) as Array).size()
		camp_hero_opt.add_item("%s (HP %d/%d · 封印%d)" % [String(hdef["display_name"]), cur_hp, max_hp, owned_cnt])
		camp_hero_opt.set_item_metadata(h_idx, hid)
		h_idx += 1
	camp_hero_opt.select(0)

	_clear_container(camp_relics_box)
	var offer := campaign.get_relic_offer()
	selected_draft_relic = offer[0] if not offer.is_empty() else ""
	for rid in offer:
		var rdef: Dictionary = EWTypes.RELICS[rid]
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.text = "%s\n✦ 權能：%s\n⚠ 代價：%s" % [rdef["name"], rdef["blessing"], rdef["curse"]]
		if rid == selected_draft_relic:
			btn.add_theme_color_override("font_color", Color(1.0, 0.9, 0.35))
		btn.pressed.connect(func() -> void:
			selected_draft_relic = rid
			_highlight_draft_selection()
		)
		btn.set_meta("relic_id", rid)
		camp_relics_box.add_child(btn)
	_set_campaign_visible(true)


func _highlight_draft_selection() -> void:
	for ch in camp_relics_box.get_children():
		if ch is Button:
			var rid := String(ch.get_meta("relic_id"))
			if rid == selected_draft_relic:
				ch.add_theme_color_override("font_color", Color(1.0, 0.9, 0.35))
			else:
				ch.remove_theme_color_override("font_color")


func _on_confirm_campaign_draft() -> void:
	var hid := String(camp_hero_opt.get_item_metadata(maxi(0, camp_hero_opt.selected)))
	var next_st := campaign.advance_after_victory(state, selected_draft_relic, hid)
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
		board_view.valid_targets = EWQueries.get_law_rewrite_valid_targets(state, chosen_law_kind, selected_hero_id)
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
	if state.ambient_temp == EWTypes.AmbientTemp.FROST:
		lbl_biome.add_theme_color_override("font_color", Color(0.58, 0.94, 1.0))
	elif state.ambient_temp == EWTypes.AmbientTemp.ARID:
		lbl_biome.add_theme_color_override("font_color", Color(1.0, 0.68, 0.38))
	else:
		lbl_biome.add_theme_color_override("font_color", Color(0.75, 0.88, 0.82))

	var beat_str := "Beat 2：我方介入"
	if state.beat == EWTypes.Beat.PULSE:
		beat_str = "Beat 3：世界脈搏"
	elif state.beat == EWTypes.Beat.ENEMY_EXEC:
		beat_str = "Beat 4：敵勢結算"
	var max_r_txt := "/%d" % state.max_rounds if state.max_rounds > 0 else ""
	lbl_round_beat.text = "第 %d%s 回合 ｜ %s" % [state.round, max_r_txt, beat_str]
	lbl_wind.text = "戰場風向：%s" % EWTypes.DIR_NAMES[state.wind]

	var orbs := ""
	for i in range(state.config.max_flux):
		orbs += "◆ " if i < state.flux else "◇ "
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
		lbl_hint.visible = puzzle_hint_revealed
		lbl_hint.text = state.hint_text
	else:
		lbl_hint.visible = state.hint_text != ""
		lbl_hint.text = state.hint_text

	_clear_container(hero_cards_box)
	var heroes := state.get_heroes()
	for i in range(heroes.size()):
		var h: EWState.BodyEntity = heroes[i]
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var act_str := "移%s 動%s" % ["●" if not h.moved_this_turn else "○", "●" if not h.acted_this_turn else "○"]
		var rel_tags: PackedStringArray = []
		var rel_tips: PackedStringArray = []
		for rid in h.relic_ids:
			if EWTypes.RELICS.has(rid):
				var rdef: Dictionary = EWTypes.RELICS[rid]
				rel_tags.append("[%s]" % String(rdef["short"]))
				rel_tips.append("%s：%s（代價：%s）" % [String(rdef["name"]), String(rdef["blessing"]), String(rdef["curse"])])
		var rel_line := (" · " + " ".join(rel_tags)) if not rel_tags.is_empty() else ""
		btn.text = "[%d] %s  HP %d/%d 甲%d\n%s%s" % [i + 1, h.display_name, h.hp, h.max_hp, h.armor, act_str, rel_line]
		btn.tooltip_text = "%s (HP %d/%d, 護甲 %d)%s" % [
			h.display_name, h.hp, h.max_hp, h.armor,
			("\n" + "\n".join(rel_tips)) if not rel_tips.is_empty() else ""
		]
		if h.id == selected_hero_id:
			btn.theme_type_variation = &"ButtonActive"
			btn.add_theme_color_override("font_color", EWTheme.COLOR_ACCENT_GOLD)
		if need_hero_switch and h.id == tut_hero:
			_apply_tut_btn_glow(btn, true)
		btn.pressed.connect(func() -> void:
			selected_hero_id = h.id
			_set_mode("MOVE" if not h.moved_this_turn else "IDLE")
			_refresh_ui()
		)
		hero_cards_box.add_child(btn)

	_clear_container(intent_list_box)
	for it in state.intents:
		var prev := EWQueries.compute_intent_preview(state, it)
		var lb := Label.new()
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.add_theme_font_size_override("font_size", 12)
		var ename: String = state.bodies[it.enemy_id].display_name if state.bodies.has(it.enemy_id) else "已擊破"
		if prev["active"]:
			var weak_tag := " [蝕-1]" if bool(prev.get("weakened", false)) else ""
			lb.text = "#%d %s：%s%s" % [it.order, ename, it.desc, weak_tag]
			lb.add_theme_color_override("font_color", Color(1.0, 0.68, 0.68))
		else:
			lb.text = "#%d %s：✓ %s" % [it.order, ename, prev["reason"]]
			lb.add_theme_color_override("font_color", Color(0.45, 0.92, 0.58))
		intent_list_box.add_child(lb)

	btn_undo.disabled = undo_stack.is_empty() or is_animating
	btn_reset_turn.disabled = is_animating
	btn_end_turn.disabled = is_animating or state.game_status != "PLAYING"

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
		elif state.game_status == "VICTORY" and campaign.active and not campaign.is_final_stage():
			_set_result_visible(false)
			if not campaign_overlay.visible:
				_open_campaign_draft()
		else:
			_set_campaign_visible(false)
			_set_result_visible(true)
			if state.game_status == "VICTORY":
				lbl_result_title.text = "✦ 遠征制霸 ✦" if campaign.active else "✦ 戰術完勝 ✦"
				lbl_result_title.add_theme_color_override("font_color", EWTheme.COLOR_ACCENT_GOLD)
			else:
				lbl_result_title.text = "✕ 戰線崩潰 ✕"
				lbl_result_title.add_theme_color_override("font_color", EWTheme.COLOR_ACCENT_DANGER)
			lbl_result_desc.text = state.status_reason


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

	var btn_mv := Button.new()
	btn_mv.text = "[M] 移動 (%d格)" % EWQueries.get_body_move_budget(h)
	btn_mv.disabled = h.moved_this_turn or is_animating or state.game_status != "PLAYING"
	if active_mode == "MOVE":
		btn_mv.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0))
	if hero_ok and tut_act == "MOVE" and active_mode != "MOVE":
		_apply_tut_btn_glow(btn_mv, true)
	btn_mv.pressed.connect(func() -> void: _set_mode("MOVE"))
	action_bar.add_child(btn_mv)

	var btn_sh := Button.new()
	btn_sh.text = "[F] 靈步 (1靈)"
	btn_sh.disabled = state.flux < 1 or is_animating or state.game_status != "PLAYING"
	if active_mode == "FLUX_SHIFT":
		btn_sh.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
	if hero_ok and tut_act == "FLUX_SHIFT" and active_mode != "FLUX_SHIFT":
		_apply_tut_btn_glow(btn_sh, true)
	btn_sh.pressed.connect(func() -> void: _set_mode("FLUX_SHIFT"))
	action_bar.add_child(btn_sh)

	var skill_order: Array[String] = []
	for s in h.skills:
		if not EWTypes.SKILLS[s]["is_catalyst"]:
			skill_order.append(s)
	skill_order.append("SHOVE")
	for s in h.skills:
		if EWTypes.SKILLS[s]["is_catalyst"]:
			skill_order.append(s)

	var hotkeys: Array[String] = ["Q", "W", "E", "C"]
	for i in range(skill_order.size()):
		var sid := skill_order[i]
		var sk: Dictionary = EWTypes.SKILLS[sid]
		var is_cat: bool = sk["is_catalyst"]
		var btn := Button.new()
		var hk: String = hotkeys[i] if i < hotkeys.size() else ""
		var label := "[%s] %s (%s)" % [hk, sk["name"], sk["verb"]]
		if is_cat:
			label = "[%s] %s ×%d (1靈·免動)" % [hk, sk["name"].replace(" [速投·1靈]", ""), h.catalysts_left]
		btn.text = label
		btn.tooltip_text = "%s\n%s" % [sk["desc"], sk["empower_desc"]]
		var can_use := not is_animating and state.game_status == "PLAYING"
		if is_cat:
			can_use = can_use and h.catalysts_left > 0 and (not h.catalyst_used_this_turn) and state.flux >= 1
		else:
			can_use = can_use and (not h.acted_this_turn)
		btn.disabled = not can_use
		if active_mode == "SKILL" and active_skill_id == sid:
			btn.add_theme_color_override("font_color", sk["color"])
		var want_sid := tut_act.substr(6) if tut_act.begins_with("SKILL:") else (tut_act.substr(10) if tut_act.begins_with("SKILL_EMP:") else "")
		if hero_ok and want_sid == sid and not (active_mode == "SKILL" and active_skill_id == sid):
			_apply_tut_btn_glow(btn, true)
		btn.pressed.connect(func() -> void:
			_set_mode("SKILL", sid)
		)
		action_bar.add_child(btn)

	if state.sequence_rank <= 7:
		var ow_verb: int = int(EWTypes.HERO_OVERWATCH_VERB.get(h.archetype, EWTypes.Verb.SPARK))
		var btn_ow := Button.new()
		btn_ow.text = "[T] 延時符·%s (1靈·免動)" % EWTypes.VERB_NAMES[ow_verb]
		btn_ow.tooltip_text = "序列7：消耗1靈能（不佔主行動、駐留2輪！），於指定格預埋[%s]符陣，敵方踏入、推入、增援現身或出手時即時攔截！" % EWTypes.VERB_NAMES[ow_verb]
		btn_ow.disabled = state.overwatch_used_this_turn or state.flux < 1 or is_animating or state.game_status != "PLAYING"
		if active_mode == "OVERWATCH":
			btn_ow.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
		if hero_ok and tut_act == "OVERWATCH" and active_mode != "OVERWATCH":
			_apply_tut_btn_glow(btn_ow, true)
		btn_ow.pressed.connect(func() -> void: _set_mode("OVERWATCH"))
		action_bar.add_child(btn_ow)

	if state.sequence_rank <= 6:
		var btn_lw := Button.new()
		btn_lw.text = "[L] 轉律 (1靈·4格)"
		btn_lw.tooltip_text = "序列6：每輪1次免主行動，耗1靈能於英雄4格內臨時改寫一格材質（導電牆／易碎破壁／鍍金屬）1輪！"
		btn_lw.disabled = state.law_rewrite_used or state.flux < 1 or is_animating or state.game_status != "PLAYING"
		if active_mode == "REWRITE_LAW":
			btn_lw.add_theme_color_override("font_color", Color(0.86, 0.56, 1.0))
		if tut_act == "REWRITE_LAW" and active_mode != "REWRITE_LAW":
			_apply_tut_btn_glow(btn_lw, true)
		btn_lw.pressed.connect(func() -> void: _set_mode("REWRITE_LAW"))
		action_bar.add_child(btn_lw)

	# Sub-bar
	if active_mode == "REWRITE_LAW":
		var lbl_lw := Label.new()
		lbl_lw.text = "選擇轉律法則："
		lbl_lw.add_theme_font_size_override("font_size", 12)
		dir_bar.add_child(lbl_lw)
		for lk in [EWTypes.LawKind.CONDUCTIVE, EWTypes.LawKind.BRITTLE, EWTypes.LawKind.METALLIC]:
			var lb := Button.new()
			lb.text = EWTypes.LAW_NAMES[lk]
			if chosen_law_kind == lk:
				lb.add_theme_color_override("font_color", Color(0.9, 0.65, 1.0))
			lb.pressed.connect(func() -> void:
				chosen_law_kind = lk
				_recompute_highlights()
				_refresh_action_bar()
				_update_hover_preview()
			)
			dir_bar.add_child(lb)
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
			var btn_mp := Button.new()
			btn_mp.text = "磁引：" + ("推遠(斥)" if magnet_push_mode else "拉近(吸)") + " [可拖曳/右鍵]"
			btn_mp.tooltip_text = "同軸已磁化目標：隔空推／拉3格；近戰1格未磁化目標：充雷並擊退2格"
			btn_mp.pressed.connect(func() -> void:
				magnet_push_mode = not magnet_push_mode
				_refresh_action_bar()
				_update_hover_preview()
			)
			dir_bar.add_child(btn_mp)
		elif EWQueries.skill_needs_dir(active_skill_id, empower_on):
			board_view.hovered_aim_dir = chosen_dir
			var lbl_d := Label.new()
			lbl_d.text = "方向 [按住拖曳/右鍵]："
			lbl_d.add_theme_font_size_override("font_size", 12)
			dir_bar.add_child(lbl_d)
			for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
				var db := Button.new()
				db.text = EWTypes.DIR_ARROWS[d]
				if chosen_dir == d:
					db.add_theme_color_override("font_color", Color(1.0, 0.9, 0.35))
				db.pressed.connect(func() -> void:
					chosen_dir = d
					board_view.hovered_aim_dir = chosen_dir
					_refresh_action_bar()
					_update_hover_preview()
				)
				dir_bar.add_child(db)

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
		KEY_1:
			if heroes.size() >= 1:
				selected_hero_id = heroes[0].id; _set_mode("MOVE" if not heroes[0].moved_this_turn else "IDLE"); _refresh_ui()
		KEY_2:
			if heroes.size() >= 2:
				selected_hero_id = heroes[1].id; _set_mode("MOVE" if not heroes[1].moved_this_turn else "IDLE"); _refresh_ui()
		KEY_3:
			if heroes.size() >= 3:
				selected_hero_id = heroes[2].id; _set_mode("MOVE" if not heroes[2].moved_this_turn else "IDLE"); _refresh_ui()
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
		cmd = {"type": "REWRITE_LAW", "law_kind": chosen_law_kind, "target": coord, "body_id": selected_hero_id}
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
				var et_lines: PackedStringArray = ["[color=#ffe45c][b]⏳ 結束回合預演 (Beat 3 脈搏 → Beat 4 敵勢)[/b][/color]"]
				if et_res["chain_name"] != "":
					et_lines.append("[color=#ffda55]✦ 連鎖：%s[/color]" % et_res["chain_name"])
				for ev in et_res["events"]:
					var txt: String = ev.get("text", "")
					if txt != "":
						et_lines.append("• " + txt)
				lbl_preview_info.text = "\n".join(et_lines)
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

	if not res["valid"]:
		lbl_preview_info.text = "[color=#ef6060]不可執行：%s[/color]" % res["error"]
		return

	var lines: PackedStringArray = []
	if res["chain_name"] != "":
		lines.append("[color=#ffe45c][b]✦ 觸發連鎖：%s[/b][/color]" % res["chain_name"])
	if res["flux_earned"] > 0:
		lines.append("[color=#ffda55]+%d 共鳴靈能回饋！[/color]" % res["flux_earned"])

	for ev in res["events"]:
		var txt: String = ev.get("text", "")
		if txt != "":
			lines.append("• " + txt)

	var next_st: EWState = res["state"]
	for it in state.intents:
		var before := EWQueries.compute_intent_preview(state, it)
		var after := EWQueries.compute_intent_preview(next_st, it)
		if before["active"] and not after["active"]:
			lines.append("[color=#5ce68a]✓ 化解敵方 #%d (%s)[/color]" % [it.order, after["reason"]])

	if lines.is_empty():
		lines.append("[color=#99b8d8]預演：無直接傷害，執行純位移/佈局。[/color]")
	lbl_preview_info.text = "\n".join(lines)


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
	state = res["state"]
	board_view.state = state
	board_view.spawn_event_fx(res["events"])
	audio.play_for_events(res["events"], String(res["chain_name"]))

	for ev in res["events"]:
		var txt: String = ev.get("text", "")
		if txt != "":
			_append_log("  • " + txt)

	if res["chain_name"] != "":
		_show_chain_banner(res["chain_name"])
		_append_log("[color=#ffe45c]✦ 湧現連鎖：%s[/color]" % res["chain_name"])

	_set_mode("IDLE")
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


func _on_undo() -> void:
	if undo_stack.is_empty() or is_animating:
		return
	state = undo_stack.pop_back()
	_set_result_visible(false)
	_set_campaign_visible(false)
	_clear_transient_fx()
	if tutorial_active:
		tutorial_step_idx = 0
		tutorial_completed_notified = false
		tutorial_ui.hide_complete()
	_set_mode("IDLE")
	_append_log("[color=#8aa2c0]↺ 已悔棋一步[/color]")
	_refresh_ui()


func _on_reset_turn() -> void:
	if is_animating or round_start_state == null:
		return
	state = round_start_state.clone()
	undo_stack.clear()
	_set_result_visible(false)
	_set_campaign_visible(false)
	_clear_transient_fx()
	if tutorial_active:
		tutorial_step_idx = 0
		tutorial_completed_notified = false
		tutorial_ui.hide_complete()
	_set_mode("IDLE")
	_append_log("[color=#8aa2c0]↺ 已重置本回合狀態[/color]")
	_refresh_ui()


func _refresh_pulse_preview() -> void:
	if board_view == null or state == null:
		return
	if board_view.show_pulse_preview and state.beat == EWTypes.Beat.PLAYER and state.game_status == "PLAYING":
		board_view.pulse_preview_result = EWSim.simulate(state, {"type": "WORLD_PULSE"})
	else:
		board_view.pulse_preview_result = {}


func _on_end_turn() -> void:
	if is_animating or state.game_status != "PLAYING" or state.beat != EWTypes.Beat.PLAYER:
		return
	var epoch := session_epoch
	is_animating = true
	_set_mode("IDLE")
	_refresh_ui()

	_append_log("[color=#66d9ff]--- Beat 3：世界脈搏 ---[/color]")
	var r_pulse := EWSim.simulate(state, {"type": "WORLD_PULSE"})
	state = r_pulse["state"]
	board_view.state = state
	board_view.spawn_event_fx(r_pulse["events"])
	audio.play_for_events(r_pulse["events"], String(r_pulse["chain_name"]))
	for ev in r_pulse["events"]:
		if ev.get("text", "") != "":
			_append_log("  [脈搏] " + ev["text"])
	if r_pulse["chain_name"] != "":
		_show_chain_banner(r_pulse["chain_name"])
	_refresh_ui()

	await get_tree().create_timer(settings.get_beat_delay_sec()).timeout
	if epoch != session_epoch:
		return
	if state.game_status != "PLAYING":
		is_animating = false
		_refresh_ui()
		return

	_append_log("[color=#ff7a7a]--- Beat 4：敵勢結算 ---[/color]")
	var r_exec := EWSim.simulate(state, {"type": "ENEMY_EXEC"})
	state = r_exec["state"]
	board_view.state = state
	board_view.spawn_event_fx(r_exec["events"])
	audio.play_for_events(r_exec["events"], String(r_exec["chain_name"]))
	for ev in r_exec["events"]:
		if ev.get("text", "") != "":
			_append_log("  [敵勢] " + ev["text"])
	if r_exec["chain_name"] != "":
		_show_chain_banner(r_exec["chain_name"])
	_refresh_ui()

	await get_tree().create_timer(settings.get_beat_delay_sec()).timeout
	if epoch != session_epoch:
		return
	if state.game_status != "PLAYING":
		is_animating = false
		_refresh_ui()
		return

	var r_adv := EWSim.simulate(state, {"type": "ADVANCE_ROUND"})
	state = r_adv["state"]
	board_view.state = state
	board_view.spawn_event_fx(r_adv["events"])
	audio.play_for_events(r_adv["events"], String(r_adv["chain_name"]))
	for ev in r_adv["events"]:
		if ev.get("text", "") != "" and String(ev.get("type", "")) != "BEAT":
			_append_log("  [增援] " + String(ev["text"]))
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
	if state == null or not state.in_bounds(coord):
		lbl_tile_info.text = "[color=#7b889c]滑鼠移上棋盤格查看四層物質狀態。[/color]"
		return
	var c := state.cell_at(coord)
	var lines: PackedStringArray = ["[b]座標 (%d, %d)[/b]" % [coord.x, coord.y]]

	var t_names := ["深淵(墜落致死)", "地板", "木橋(毀轉深淵)", "實心牆(擋風/視野)"]
	var m_names := ["石", "木(可燃)", "金屬(導電)"]
	var t_line := "[color=#9ab2cc]地形：[/color]%s · 高度%d · %s" % [t_names[c.terrain.kind], c.terrain.elevation, m_names[c.terrain.material]]
	if c.terrain.burning_fuel > 0:
		t_line += " [color=#ff7733]燃燒(%d)[/color]" % c.terrain.burning_fuel
	if c.terrain.temp_conductive_rounds > 0:
		t_line += " [color=#45e0ff]轉律導電[/color]"
	if c.terrain.temp_brittle_rounds > 0:
		t_line += " [color=#ff66b2]轉律易碎[/color]"
	if c.terrain.is_water_source:
		t_line += " [color=#45c8ff]水源閥[/color]"
	lines.append(t_line)

	if c.surface != null:
		var s := c.surface
		var s_name := ""
		if s.substance == EWTypes.Substance.WATER:
			s_name = "積水(導電/潮濕)" if s.phase == 0 else "冰面(滑面/易碎/封存)"
		else:
			s_name = "油面(可燃/滑面/覆油)" if s.phase == 0 else ("凝脂(黏滯/可燃)" if s.phase == -1 else "烈焰(燃料%d)" % s.fuel)
		var imp := ""
		if s.spark == 1:
			imp += " [color=#ffe44d]%s[/color]" % ("封存雷印" if EWState.is_sealed_surface(s) else "雷印1(帶電)")
		if s.blight == 1:
			imp += " [color=#72f05c]%s[/color]" % ("封存蝕印" if EWState.is_sealed_surface(s) else "蝕印1(劇毒)")
		lines.append("[color=#66c2ff]表面：[/color]%s%s" % [s_name, imp])
	else:
		lines.append("[color=#5c687a]表面：無[/color]")

	if c.air != null:
		var a := c.air
		var a_name := "炭煙(遮蔽/可燃閃爆!)" if a.kind == EWTypes.AirKind.SMOKE else "水霧(導電/遮蔽)"
		var aimp := ""
		if a.spark == 1: aimp += " [color=#ffe44d]帶雷[/color]"
		if a.blight == 1: aimp += " [color=#72f05c]帶蝕[/color]"
		lines.append("[color=#b4d8f5]空域：[/color]%s 壽命%d%s" % [a_name, a.lifespan, aimp])
	else:
		lines.append("[color=#5c687a]空域：晴朗[/color]")

	if state.overwatch_traps.has(coord):
		var trap: Dictionary = state.overwatch_traps[coord]
		lines.append("[color=#ffe45c]延時符：[/color]預埋[%s] (剩餘 %d 輪)" % [
			EWTypes.VERB_NAMES[int(trap.get("verb", 0))], int(trap.get("ttl", 1))
		])

	var sp := state.find_pending_spawn_at(coord)
	if sp != null:
		var edef: Dictionary = EWTypes.ENEMIES.get(sp.archetype, {})
		lines.append("[color=#ff72aa]增援裂隙：[/color]%s 將於 %d 輪後現身（站人/推敵/釘鐵楔可堵門延遲+1靈能，或燒橋墜淵！）" % [
			String(edef.get("display_name", sp.archetype)), sp.rounds_until
		])

	var b := state.body_at(coord)
	if b != null:
		var w_names := ["輕型", "重型", "錨定"]
		var coat_names := ["無", "潮濕(導電/遇霜凍)", "覆油(可燃滑面/遇火閃燃/遇霜定身)"]
		var eff_coat := EWState.get_effective_coating(b)
		var tr_keys := EWState.get_body_traits(b).keys()
		lines.append("[color=#ffd27a]佔位：[/color][b]%s[/b] HP %d/%d 甲%d (%s)" % [b.display_name, b.hp, b.max_hp, b.armor, w_names[EWState.get_effective_weight(b)]])
		lines.append("  沾染：%s · 標籤：%s" % [coat_names[eff_coat], ", ".join(tr_keys)])
		for rid in b.relic_ids:
			if EWTypes.RELICS.has(rid):
				lines.append("  [color=#e5b869]%s[/color]" % EWTypes.RELICS[rid]["name"])
		for it in state.intents:
			if it.enemy_id == b.id:
				var p_int := EWQueries.compute_intent_preview(state, it)
				if p_int["active"]:
					var weak_note := " (蝕毒-1後實傷%d)" % int(p_int.get("eff_damage", it.damage)) if bool(p_int.get("weakened", false)) else ""
					lines.append("  [color=#ff8a8a]預告 #%d：%s%s[/color]" % [it.order, it.desc, weak_note])
				else:
					lines.append("  [color=#5ce68a]預告 #%d：✓ %s[/color]" % [it.order, String(p_int["reason"])])
	else:
		lines.append("[color=#5c687a]佔位：空[/color]")

	var tips := _build_tile_intuition_tips(c, b)
	if tips != "":
		lines.append("[color=#ffe484]💡 %s[/color]" % tips)

	lbl_tile_info.text = "\n".join(lines)


func _build_tile_intuition_tips(c: EWState.Cell, b: EWState.BodyEntity) -> String:
	var hints: PackedStringArray = []
	if c.air != null and c.air.kind == EWTypes.AirKind.SMOKE:
		hints.append("炭煙：阻視線；遇熱/雷引爆 4 格閃爆震飛！")
	elif c.air != null and c.air.kind == EWTypes.AirKind.VAPOR:
		hints.append("水霧：阻狙擊視線並導電；遇霜凝結降雨")
	if c.surface != null:
		if EWState.is_sealed_surface(c.surface):
			hints.append("冰面：滑行不計輕重；空推可射 2 格碎晶")
		elif c.surface.substance == EWTypes.Substance.OIL and c.surface.phase == 0:
			hints.append("油面：滑面；遇熱生烈焰、遇霜結黏脂")
	if b != null:
		var ec := EWState.get_effective_coating(b)
		if b.frozen:
			hints.append("活體冰雕：本輪無法行動，任意撞傷＋2 穿甲碎爆！")
		elif ec == EWTypes.Coating.WET:
			hints.append("潮濕：可導電；遇霜凍成活體冰雕")
		elif ec == EWTypes.Coating.OILED:
			hints.append("覆油：遇火 2 穿甲爆燃；遇霜定身；被推必滑行")
	return " ｜ ".join(hints)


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
