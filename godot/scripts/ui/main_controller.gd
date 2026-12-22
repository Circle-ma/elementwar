class_name MainController
extends Control

## ELEMENT WARS v5 - Main Tactical Game Controller
## Supports 4-Stage Expedition Campaign (Biomes + Waves + Sequence 9->6 + Double-Edged Relics),
## Free-Action Catalysts, Persistent Overwatch, Procedural Synth Audio, & Causal Playback.

const EWAudioScript = preload("res://scripts/ui/ew_audio.gd")

var state: EWState
var campaign: EWCampaign = EWCampaign.new()
var audio: Node = EWAudioScript.new()
var settings: EWSettings = EWSettings.new()
var visual_pack: EWVisualPack = EWVisualPack.create_papercraft()
var diorama_skin: EWDioramaSkin = EWDioramaSkin.new()
var schematic_skin: EWSchematicSkin = EWSchematicSkin.new()
var _active_skin_id: String = ""
var _board_holder_ref: Control = null
var input_fsm: EWBattleInput = EWBattleInput.new()
var app_flow: EWAppFlow = EWAppFlow.new()
var tutorial_ui: TutorialUI = TutorialUI.new()
var tutorial_active: bool = false
var tutorial_lesson_id: String = ""
var tutorial_step_idx: int = 0
var tutorial_completed_notified: bool = false
var tutorial_stuck_now: bool = false
var tutorial_ui_flags: Dictionary = {}
var tutorial_completed_map: Dictionary = {}
var editor_snapshot: EWState = null
var sandbox_open: bool = false
var sandbox_editing: bool = false
var scenario_entries: Array[Dictionary] = []

# Forwarding accessors into extracted EWBattleInput (preserves HUD/test API cleanly)
var selected_hero_id: String:
	get:
		return input_fsm.selected_hero_id
	set(v):
		input_fsm.selected_hero_id = v
var active_mode: String:
	get:
		return input_fsm.active_mode
	set(v):
		input_fsm.active_mode = v
var active_skill_id: String:
	get:
		return input_fsm.active_skill_id
	set(v):
		input_fsm.active_skill_id = v
var empower_on: bool:
	get:
		return input_fsm.empower_on
	set(v):
		input_fsm.empower_on = v
var chosen_dir: int:
	get:
		return input_fsm.chosen_dir
	set(v):
		input_fsm.chosen_dir = v
var chosen_law_kind: int:
	get:
		return input_fsm.chosen_law_kind
	set(v):
		input_fsm.chosen_law_kind = v
var magnet_push_mode: bool:
	get:
		return input_fsm.magnet_push_mode
	set(v):
		input_fsm.magnet_push_mode = v

var end_turn_hovered: bool = false
var is_animating: bool = false
var session_epoch: int = 0
var current_scenario_idx: int = 0

var ui_font: Font

# UI Node Refs
var root_margin: MarginContainer
var top_nav_capsule: PanelContainer
var top_status_capsule: PanelContainer
var top_tools_capsule: PanelContainer
var objective_card: PanelContainer
var squad_card: PanelContainer
var intent_card: PanelContainer
var intent_scroll: ScrollContainer
var inspector_pill: PanelContainer
var btn_inspector_toggle: Button
var inspector_pinned: bool = false
var bottom_deck_panel: PanelContainer
var board_view: BoardView
var scenario_opt: OptionButton
var btn_tutorial: Button
var btn_expedition: Button
var btn_continue_run: Button
var btn_codex: Button
var btn_skin_toggle: Button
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
var _banner_tween: Tween = null
var _inspector_tween: Tween = null
var _inspector_was_visible: bool = false
var _result_tween: Tween = null


func _ready() -> void:
	EWStorage.install_scenario_loader()
	tutorial_completed_map = EWStorage.load_tutorial_progress()
	settings.load_from_disk()
	add_child(audio)
	if not EWStorage.is_headless():
		DisplayServer.window_set_min_size(Vector2i(960, 540))
	_setup_theme()
	_build_ui()
	resized.connect(func() -> void: EWMainHUD.sync_bottom_dock_width(self))
	settings.build_modal(self)
	settings.settings_changed.connect(on_settings_changed)
	on_settings_changed()
	_disable_plain_button_focus(self)
	load_scenario(0)
	app_flow.set_screen(EWAppFlow.Screen.WELCOME)
	tutorial_ui.show_welcome()


func is_syncing_chrome() -> bool:
	return _syncing_chrome


func _setup_theme() -> void:
	ui_font = EWTheme.create_ui_font()
	var init_mode := EWTheme.Mode.BLUEPRINT_DARK if settings.board_skin == "schematic_2d" else EWTheme.Mode.ATELIER_LIGHT
	theme = EWTheme.build_theme(ui_font, init_mode)


func on_settings_changed() -> void:
	settings.apply_to_runtime(self, audio, board_view)
	if audio != null and audio.has_method("sync_volume_state"):
		audio.call("sync_volume_state")
	_apply_skin_setting(settings.board_skin)
	_syncing_chrome = true
	if btn_mute != null:
		btn_mute.button_pressed = settings.audio_muted
		btn_mute.text = "🔇" if settings.audio_muted else "🔊"
	_apply_locale_chrome()
	_syncing_chrome = false
	if state != null:
		refresh_ui()


func _apply_skin_setting(skin_id: String) -> void:
	if board_view == null:
		return
	var target := "schematic_2d" if skin_id == "schematic_2d" else "diorama_3d"
	var target_mode := EWTheme.Mode.BLUEPRINT_DARK if target == "schematic_2d" else EWTheme.Mode.ATELIER_LIGHT
	if EWTheme.active_mode != target_mode or theme == null:
		theme = EWTheme.build_theme(ui_font, target_mode)
		EWTheme.apply_bound_colors(self)
		if tutorial_ui != null:
			tutorial_ui.refresh_theme()
	if btn_skin_toggle != null:
		btn_skin_toggle.text = "🎨" if target == "diorama_3d" else "📐"
	if _active_skin_id == target and board_view.skin != null and board_view.skin.get_skin_id() == target:
		return
	_active_skin_id = target
	visual_pack = EWVisualPack.create_papercraft() if target == "diorama_3d" else EWVisualPack.create_schematic()
	board_view.set_visual_pack(visual_pack)
	board_view.set_skin(diorama_skin if target == "diorama_3d" else schematic_skin)
	if _board_holder_ref != null:
		sync_board_safe_rect(_board_holder_ref)


func sync_board_safe_rect(holder: Control) -> void:
	_board_holder_ref = holder
	if board_view != null and holder != null and is_instance_valid(holder):
		var local_pos := holder.global_position - board_view.global_position
		var r := Rect2(local_pos, holder.size)
		if _active_skin_id == "diorama_3d" and not sandbox_open and board_view.size.x > 600.0:
			var pad_l := minf(16.0, board_view.size.x * 0.012)
			var right_guard := minf(98.0, board_view.size.x * 0.062)
			r = r.grow_individual(pad_l, 0.0, -right_guard, 0.0)
			r = r.intersection(Rect2(Vector2(8.0, 44.0), board_view.size - Vector2(16.0, 56.0)))
		board_view.set_safe_rect(r)


func toggle_visual_skin() -> void:
	settings.board_skin = "schematic_2d" if settings.board_skin == "diorama_3d" else "diorama_3d"
	settings.save_to_disk()
	on_settings_changed()


func _apply_locale_chrome() -> void:
	var btn_keys: Array[Array] = [
		[btn_tutorial, "btn_tutorial"], [btn_expedition, "btn_expedition"],
		[btn_continue_run, "btn_continue_run"], [btn_pulse_preview, "btn_pulse_preview"],
		[btn_codex, "btn_codex"], [btn_undo, "btn_undo"],
		[btn_reset_turn, "btn_reset_turn"], [btn_end_turn, "btn_end_turn"],
	]
	for pair in btn_keys:
		var b: Button = pair[0] as Button
		if b != null:
			b.text = EWLocale.t(String(pair[1]))
	_sync_continue_run_btn()


func _set_result_visible(vis: bool) -> void:
	if _result_tween != null and _result_tween.is_valid():
		_result_tween.kill()
		_result_tween = null
	if result_backdrop != null:
		result_backdrop.visible = vis
	if result_overlay != null:
		result_overlay.visible = vis
	if vis and not EWStorage.is_headless() and result_overlay != null and result_overlay.is_inside_tree():
		result_overlay.pivot_offset = result_overlay.size * 0.5
		result_overlay.scale = Vector2(0.92, 0.92)
		result_overlay.modulate.a = 0.0
		if result_backdrop != null:
			result_backdrop.modulate.a = 0.0
		_result_tween = result_overlay.create_tween()
		_result_tween.set_parallel(true)
		_result_tween.set_ease(Tween.EASE_OUT)
		_result_tween.tween_property(result_overlay, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK)
		_result_tween.tween_property(result_overlay, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC)
		if result_backdrop != null:
			_result_tween.tween_property(result_backdrop, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_CUBIC)
	elif result_overlay != null:
		result_overlay.scale = Vector2.ONE
		result_overlay.modulate.a = 1.0
		if result_backdrop != null:
			result_backdrop.modulate.a = 1.0


func _build_ui() -> void:
	var coach_slot := EWMainHUD.build_ui(self)
	if board_view != null:
		board_view.set_visual_pack(visual_pack)
		board_view.event_text_formatter = Callable(EWLocale, "format_event")
	_wire_tutorial_ui(coach_slot)


func set_visual_pack(new_pack: EWVisualPack) -> void:
	visual_pack = new_pack if new_pack != null else EWVisualPack.create_schematic()
	if board_view != null:
		board_view.set_visual_pack(visual_pack)
	if state != null:
		refresh_action_bar()


func set_board_skin(new_skin: EWBoardSkin) -> void:
	_active_skin_id = new_skin.get_skin_id() if new_skin != null else ""
	if board_view != null:
		board_view.set_skin(new_skin)


func get_agent_ui_snapshot() -> Dictionary:
	return EWMainHUD.build_agent_ui_snapshot(self)


func load_level_for_agent(level: String, config_json: String = "{}") -> bool:
	exit_tutorial_mode()
	tutorial_ui.hide_welcome()
	campaign.active = false
	var loaded := EWAgentTools.load_level(level, config_json)
	if not bool(loaded.get("ok", false)):
		return false
	var new_st: EWState = loaded["state"] as EWState
	apply_loaded_state(new_st)
	for i in range(scenario_entries.size()):
		var ent: Dictionary = scenario_entries[i]
		if String(ent.get("id", "")) == new_st.scenario_id or String(ent.get("path", "")).ends_with(new_st.scenario_id + ".json"):
			current_scenario_idx = i
			scenario_opt.select(i)
			break
	return true


func _wire_tutorial_ui(coach_slot: VBoxContainer) -> void:
	tutorial_ui.build_into(self, coach_slot)
	tutorial_ui.start_lesson_requested.connect(start_tutorial_lesson)
	tutorial_ui.start_expedition_requested.connect(start_expedition)
	tutorial_ui.open_puzzles_requested.connect(func() -> void:
		exit_tutorial_mode()
		campaign.active = false
		if scenario_entries.size() > 4:
			scenario_opt.select(4)
			load_scenario(4)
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
			exit_tutorial_mode()
			start_expedition()
	)
	tutorial_ui.exit_tutorial_requested.connect(func() -> void:
		exit_tutorial_mode()
		load_scenario(current_scenario_idx)
	)
	tutorial_ui.freeplay_requested.connect(func() -> void:
		exit_tutorial_mode()
		refresh_ui()
	)


func start_expedition() -> void:
	exit_tutorial_mode()
	tutorial_ui.hide_welcome()
	var st := campaign.start_new(EWStorage.next_campaign_run_counter())
	scenario_opt.select(0)
	apply_loaded_state(st)
	app_flow.auto_save_expedition(campaign, state)
	_sync_continue_run_btn()
	append_log(EWTheme.bb("gold", "⚔ 開啟四關遠征戰役！小隊生命恢復＋雙刃封印物構築啟動！"))


func _reset_stage_chrome(new_st: EWState) -> void:
	session_epoch += 1
	is_animating = false
	_end_modal_presented = false
	_end_modal_pending = false
	state = new_st
	puzzle_hint_revealed = false
	_set_result_visible(false)
	campaign_draft_ui.set_visible(false)
	chain_banner.visible = false
	board_view.active_enemy_id = ""
	board_view.visual_offsets.clear()
	log_box.clear()


func resume_expedition(path: String = EWStorage.ACTIVE_RUN_PATH, allow_headless: bool = false) -> bool:
	var loaded := app_flow.load_saved_expedition(path, allow_headless)
	if not bool(loaded.get("valid", false)):
		_sync_continue_run_btn()
		return false
	exit_tutorial_mode()
	tutorial_ui.hide_welcome()
	campaign = loaded["campaign"] as EWCampaign
	_reset_stage_chrome(loaded["state"] as EWState)
	scenario_opt.select(clampi(campaign.stage_index, 0, maxi(0, scenario_opt.item_count - 1)))
	append_log(EWTheme.bb("cyan", EWLocale.t("save_resumed")))
	input_fsm.reset_for_state(state)
	set_mode("IDLE")
	refresh_ui()
	return true


func export_current_replay(path: String) -> Dictionary:
	if state == null:
		return {"ok": false, "error": "No active state"}
	var env := app_flow.build_replay_envelope(state, {"campaign_active": campaign.active})
	var saved := EWStorage.save_replay(env, path)
	if bool(saved.get("ok", false)):
		append_log(EWTheme.bb("success", "%s%s" % [EWLocale.t("replay_saved"), path]))
	return saved


func _sync_continue_run_btn() -> void:
	if btn_continue_run != null:
		btn_continue_run.visible = EWStorage.has_active_run()


func _reset_aim_defaults() -> void:
	chosen_dir = EWTypes.Dir.E
	chosen_law_kind = EWTypes.LawKind.CONDUCTIVE
	magnet_push_mode = false


func _select_hero(h: EWState.BodyEntity, focus_cam: bool = true) -> void:
	selected_hero_id = h.id
	if focus_cam and board_view != null:
		board_view.set_focus_tile(h.pos)
	set_mode("MOVE" if not h.moved_this_turn else "IDLE")
	refresh_ui()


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
	_reset_aim_defaults()
	tutorial_ui.hide_welcome()
	tutorial_ui.hide_lesson_picker()
	tutorial_ui.hide_complete()
	tutorial_ui.coach_panel.visible = true
	apply_loaded_state(EWTutorial.build_lesson_state(lesson_id))


func _clear_tutorial_board_hints() -> void:
	if board_view != null:
		board_view.tutorial_focus_tiles = []
		board_view.tutorial_focus_label = ""
		board_view.tutorial_arrow_from = Vector2i(-1, -1)
		board_view.tutorial_arrow_to = Vector2i(-1, -1)


func exit_tutorial_mode() -> void:
	tutorial_active = false
	tutorial_completed_notified = false
	tutorial_stuck_now = false
	if state != null and state.game_status == "PLAYING":
		app_flow.set_screen(EWAppFlow.Screen.BATTLE)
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
	if active:
		btn.theme_type_variation = &"ButtonTutorialGlow"
	elif btn == btn_end_turn:
		btn.theme_type_variation = &"ButtonEndTurn"
	elif btn == btn_pulse_preview:
		btn.theme_type_variation = &"ButtonGhost"
	else:
		btn.theme_type_variation = &""


func get_active_tutorial_step() -> Dictionary:
	if not tutorial_active:
		return {}
	var steps := EWTutorial.get_lesson_steps(tutorial_lesson_id)
	return steps[tutorial_step_idx] if (tutorial_step_idx >= 0 and tutorial_step_idx < steps.size()) else {}


func sync_tutorial_guidance() -> void:
	if not tutorial_active or state == null:
		return
	var steps := EWTutorial.get_lesson_steps(tutorial_lesson_id)
	var prog := EWTutorial.evaluate_progress(tutorial_lesson_id, state, tutorial_ui_flags, tutorial_step_idx)
	var new_step := int(prog["step_idx"])
	var done := bool(prog["completed"])
	var stuck := bool(prog["stuck"])
	if new_step != tutorial_step_idx:
		tutorial_step_idx = new_step
		_reset_aim_defaults()
	tutorial_stuck_now = stuck
	tutorial_ui.update_coach(tutorial_lesson_id, tutorial_step_idx, steps, done, stuck, String(prog["stuck_hint"]))

	if done:
		_clear_tutorial_board_hints()
		for b: Button in [btn_pulse_preview, btn_undo, btn_end_turn]:
			_apply_tut_btn_glow(b, false)
		if not tutorial_completed_notified:
			tutorial_completed_notified = true
			tutorial_completed_map[tutorial_lesson_id] = true
			EWStorage.save_tutorial_progress(tutorial_completed_map)
			_set_result_visible(false)
			tutorial_ui.show_complete(tutorial_lesson_id)
		return
	_sync_tutorial_board_and_controls()


func _sync_tutorial_board_and_controls() -> void:
	if not tutorial_active:
		return
	var step := get_active_tutorial_step()
	if step.is_empty():
		return
	var act: String = String(step.get("hint_action", ""))
	_apply_tut_btn_glow(btn_undo, tutorial_stuck_now and app_flow.can_undo())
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
	app_flow.set_screen(EWAppFlow.Screen.DRAFT)
	campaign_draft_ui.open(campaign, state, visual_pack)
	selected_draft_relic = campaign_draft_ui.selected_relic_id


func _advance_campaign(rid: String, hid: String) -> void:
	var next_st := campaign.advance_after_victory(state, rid, hid)
	campaign_draft_ui.set_visible(false)
	scenario_opt.select(campaign.stage_index)
	apply_loaded_state(next_st)
	app_flow.auto_save_expedition(campaign, state)
	_sync_continue_run_btn()


func confirm_campaign_draft() -> void:
	var rid := selected_draft_relic if selected_draft_relic != "" else campaign_draft_ui.selected_relic_id
	_advance_campaign(rid, campaign_draft_ui.get_selected_hero_id())


func rest_campaign_stage() -> void:
	_advance_campaign("", "")


# ==============================================================================
# SCENARIO LIFECYCLE & STATE REFRESH
# ==============================================================================

func rebuild_scenario_dropdown() -> void:
	scenario_entries.clear()
	scenario_opt.clear()
	for sc in EWScenarios.get_scenario_list():
		var raw_t: String = String(sc["title"]).split("(")[0].strip_edges().replace("戰役 ", "")
		var tag_s: String = String(sc["tag"]).replace("遠征·", "")
		scenario_entries.append({"kind": "BUILTIN", "id": sc["id"], "title": sc["title"]})
		scenario_opt.add_item("[%s] %s" % [tag_s, raw_t])
	for cl in EWStorage.list_custom_levels():
		scenario_entries.append({"kind": "FILE", "path": cl["path"], "title": cl["title"]})
		scenario_opt.add_item("[自訂] %s" % cl["title"])


func load_scenario(idx: int) -> void:
	if idx < 0 or idx >= scenario_entries.size():
		return
	current_scenario_idx = idx
	var entry: Dictionary = scenario_entries[idx]
	var loaded_st: EWState = null
	if entry["kind"] == "BUILTIN":
		loaded_st = EWScenarios.build(entry["id"])
	else:
		var res := EWStorage.load_level(entry["path"], true)
		if res["valid"]:
			loaded_st = res["state"]
		else:
			append_log(EWTheme.bb("danger", "載入自訂關卡失敗：%s" % "; ".join(res["errors"])))
			return
	apply_loaded_state(loaded_st)


func apply_loaded_state(new_st: EWState) -> void:
	_reset_stage_chrome(new_st)
	if audio != null and audio.has_method("set_biome_bgm"):
		audio.call("set_biome_bgm", state.ambient_temp, state.scenario_id)
	app_flow.begin_stage(state, tutorial_active)
	editor_snapshot = state.clone() if sandbox_open else null
	append_log(EWTheme.bb("gold", "=== 載入：%s (序列 %d) ===" % [state.scenario_title, state.sequence_rank]))
	append_log(EWTheme.bb("sky", state.objective_text))
	input_fsm.reset_for_state(state)
	set_mode("IDLE")
	refresh_ui()


func on_sandbox_toggled(on: bool) -> void:
	sandbox_open = on
	sandbox_editing = on
	sandbox_panel.visible = on
	sync_right_inspector_visibility()
	board_view.sandbox_edit_mode = on and sandbox_editing
	if on:
		editor_snapshot = state.clone()
		sandbox_panel.refresh_saved_levels()
		board_view.sandbox_brush_label = sandbox_panel.active_brush["label"]
		set_mode("IDLE")
		append_log(EWTheme.bb("cyan", "✎ 進入開發者沙盒模式（左鍵繪製／右鍵擦除／即時調參）"))
	else:
		board_view.sandbox_edit_mode = false
		append_log(EWTheme.bb("cyan", "▶ 返回標準戰術視圖"))
	if _board_holder_ref != null:
		call_deferred("sync_board_safe_rect", _board_holder_ref)
	refresh_ui()


func on_sandbox_playtest_toggle(enter_playtest: bool) -> void:
	if enter_playtest:
		editor_snapshot = state.clone()
		sandbox_editing = false
		board_view.sandbox_edit_mode = false
		state = EWSim.prepare_playtest_state(state, false)
		app_flow.begin_stage(state, false)
		input_fsm.reset_for_state(state)
		set_mode("IDLE")
		append_log(EWTheme.bb("success", "▶ 進入自訂關卡實戰測試！"))
	else:
		session_epoch += 1
		is_animating = false
		if editor_snapshot != null:
			state = editor_snapshot.clone()
		sandbox_editing = true
		board_view.sandbox_edit_mode = true
		_set_result_visible(false)
		set_mode("IDLE")
		append_log(EWTheme.bb("cyan", "✎ 已還原至編輯快照"))
	refresh_ui()


func set_mode(mode: String, skill_id: String = "") -> void:
	input_fsm.set_mode(mode, skill_id)
	board_view.active_mode = input_fsm.active_mode
	board_view.active_skill_id = input_fsm.active_skill_id
	board_view.drag_aim_enabled = input_fsm.drag_aim_enabled()
	board_view.hovered_aim_dir = input_fsm.chosen_dir
	board_view.preview_result = {}
	board_view.preview_cmd = {}
	board_view.secondary_pulse_result = {}
	recompute_highlights()
	refresh_action_bar()
	_sync_tutorial_board_and_controls()
	update_hover_preview()


func recompute_highlights() -> void:
	var hl := input_fsm.compute_highlights(state, is_animating)
	board_view.reachable_tiles = hl["reachable_tiles"]
	board_view.smart_reachable_tiles = hl["smart_reachable_tiles"]
	board_view.smart_flux_tiles = hl["smart_flux_tiles"]
	board_view.valid_targets = hl["valid_targets"]


func refresh_ui() -> void:
	board_view.state = state
	board_view.selected_hero_id = selected_hero_id
	recompute_highlights()
	sync_tutorial_guidance()
	var tut_step: Dictionary = get_active_tutorial_step() if (tutorial_active and not tutorial_stuck_now) else {}
	var tut_hero: String = String(tut_step.get("hint_hero", ""))
	var tut_act: String = String(tut_step.get("hint_action", ""))
	var need_hero_switch := (
		tut_hero != "" and tut_hero != selected_hero_id and
		not (tut_act in ["PULSE_PREVIEW", "END_TURN", "REWRITE_LAW"])
	)

	var camp_tag := (("E%d/4·" if EWLocale.is_en() else "遠%d/4·") % [campaign.stage_index + 1]) if campaign.active else (
		("Acad·" if EWLocale.is_en() else "學院·") if tutorial_active else ""
	)
	lbl_sequence.text = "%s%s%d" % [camp_tag, "Seq " if EWLocale.is_en() else "序列 ", state.sequence_rank]
	lbl_biome.text = "· %s" % EWLocale.biome_name(state.ambient_temp)
	lbl_biome.tooltip_text = String(EWTypes.BIOME_HINTS.get(state.ambient_temp, ""))
	var biome_cols := {
		EWTypes.AmbientTemp.FROST: EWTheme.col("frost"),
		EWTypes.AmbientTemp.ARID: EWTheme.col("amber"),
	}
	lbl_biome.add_theme_color_override("font_color", biome_cols.get(state.ambient_temp, EWTheme.col("success")))

	var beat_steps := ["①Lock", "②Act", "③Pulse", "④Exec"] if EWLocale.is_en() else ["①預告", "②我方介入", "③世界脈搏", "④敵勢結算"]
	var beat_idx := clampi(state.beat, 0, beat_steps.size() - 1)
	var max_r_txt := "/%d" % state.max_rounds if state.max_rounds > 0 else ""
	lbl_round_beat.text = "R%d%s · %s" % [state.round, max_r_txt, beat_steps[beat_idx]]
	lbl_round_beat.tooltip_text = " › ".join(PackedStringArray(beat_steps))
	lbl_wind.text = EWLocale.dir_name(state.wind)
	lbl_wind.tooltip_text = "Wind Direction" if EWLocale.is_en() else "戰場風向"
	var orbs := "◆".repeat(clampi(state.flux, 0, state.config.max_flux))
	orbs += "◇".repeat(maxi(0, state.config.max_flux - state.flux))
	lbl_flux.text = "%s %d/%d" % [orbs, state.flux, state.config.max_flux]
	lbl_flux.tooltip_text = "Flux Energy" if EWLocale.is_en() else "小隊靈能 (用於靈步 / 觸媒 / 增幅 / 序列權能)"

	var chime_holder := EWRelics.find_free_flip_wind_hero(state)
	btn_flip_wind.visible = chime_holder != null
	if chime_holder != null:
		btn_flip_wind.disabled = chime_holder.free_wind_used or chime_holder.stunned or chime_holder.frozen or is_animating

	lbl_objective.text = state.objective_text
	lbl_objective.tooltip_text = "戰術目標：" + state.objective_text
	var has_hint := state.hint_text != "" and not tutorial_active
	btn_hint_toggle.visible = has_hint
	if has_hint:
		btn_hint_toggle.text = "🙈" if puzzle_hint_revealed else "💡"
		btn_hint_toggle.tooltip_text = "隱藏提示" if puzzle_hint_revealed else "顯示戰術 / 解謎提示"
	lbl_hint.visible = puzzle_hint_revealed and has_hint
	lbl_hint.text = state.hint_text

	EWMainHUD.clear_container(hero_cards_box)
	var heroes := state.get_heroes()
	for i in range(heroes.size()):
		var h: EWState.BodyEntity = heroes[i]
		var card := EWInspectorFormatter.format_hero_card(i + 1, h)
		var med := EWMainHUD.build_hero_medallion(
			i + 1, h, String(card["tooltip"]),
			h.id == selected_hero_id, need_hero_switch and h.id == tut_hero, visual_pack,
			func() -> void: _select_hero(h, true)
		)
		hero_cards_box.add_child(med)

	EWMainHUD.clear_container(intent_list_box)
	for it in state.intents:
		var row := EWInspectorFormatter.format_intent_row(state, it)
		var lb := Label.new()
		EWTheme.configure_clipped_label(lb, true)
		lb.mouse_filter = Control.MOUSE_FILTER_PASS
		lb.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
		lb.text = String(row["text"])
		lb.tooltip_text = String(row.get("tooltip", row["text"]))
		lb.add_theme_color_override("font_color", row["color"])
		intent_list_box.add_child(lb)
	if intent_card != null:
		intent_card.visible = not state.intents.is_empty()
	if intent_scroll != null:
		intent_scroll.custom_minimum_size.y = clampf(float(state.intents.size()) * 19.0, 22.0, 96.0)

	btn_undo.disabled = not app_flow.can_undo() or is_animating
	btn_reset_turn.disabled = is_animating
	btn_end_turn.disabled = is_animating or state.game_status != "PLAYING"
	if not tutorial_active:
		var all_heroes_acted := not heroes.is_empty() and state.game_status == "PLAYING" and state.beat == EWTypes.Beat.PLAYER
		for h in heroes:
			if not h.acted_this_turn and not h.stunned and not h.frozen:
				all_heroes_acted = false
				break
		_apply_tut_btn_glow(btn_end_turn, all_heroes_acted)

	refresh_action_bar()
	_disable_plain_button_focus(hero_cards_box)
	_disable_plain_button_focus(action_bar)
	_disable_plain_button_focus(dir_bar)
	refresh_pulse_preview()
	if sandbox_panel != null and sandbox_open:
		sandbox_panel.sync_from_state(state, sandbox_editing)
	_update_tile_inspector(board_view.hovered_tile)
	update_hover_preview()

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

	campaign_draft_ui.set_visible(false)
	_set_result_visible(true)
	app_flow.set_screen(EWAppFlow.Screen.RESULT)
	if campaign.active and state.game_status == "VICTORY" and campaign.is_final_stage():
		app_flow.auto_save_expedition(campaign, state)
		_sync_continue_run_btn()
	var fmt := EWInspectorFormatter.format_battle_result(state, campaign)
	lbl_result_title.text = String(fmt["title"])
	lbl_result_title.add_theme_color_override("font_color", fmt["color"])
	lbl_result_desc.text = String(fmt["desc"])
	btn_result_primary.text = String(fmt["primary"])
	btn_result_secondary.text = String(fmt["secondary"])


func on_result_primary_pressed() -> void:
	if campaign.active:
		if state.game_status == "VICTORY" and campaign.is_final_stage():
			start_expedition()
		else:
			apply_loaded_state(campaign.build_current_stage_state())
	else:
		load_scenario(current_scenario_idx)


func on_result_secondary_pressed() -> void:
	if campaign.active:
		if state.game_status == "DEFEAT":
			start_expedition()
		else:
			campaign.active = false
			scenario_opt.select(4 if scenario_entries.size() > 4 else 0)
			load_scenario(4 if scenario_entries.size() > 4 else 0)
	else:
		var nxt := (current_scenario_idx + 1) % maxi(1, scenario_entries.size())
		scenario_opt.select(nxt)
		load_scenario(nxt)


func _schedule_delayed_end_modal(epoch: int) -> void:
	await get_tree().create_timer(clampf(0.55 / maxf(0.5, settings.anim_speed), 0.15, 0.75)).timeout
	if epoch == session_epoch and state != null and state.game_status != "PLAYING":
		_present_end_of_battle_modal()


func refresh_action_bar() -> void:
	EWMainHUD.refresh_action_bar(self)


# ==============================================================================
# INPUT, DRAG-TO-AIM, HOVER PREVIEW & COMMAND EXECUTION
# ==============================================================================

func has_blocking_modal() -> bool:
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
		toggle_fullscreen()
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
			set_mode("IDLE")
	else:
		handled = false
	return handled


func _unhandled_input(event: InputEvent) -> void:
	if is_animating or state == null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var kc: int = event.keycode
	if _handle_global_hotkey(kc) or has_blocking_modal():
		return
	if kc == KEY_F2:
		btn_sandbox.button_pressed = not btn_sandbox.button_pressed
		return
	if kc == KEY_V:
		toggle_visual_skin()
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or sandbox_editing:
		return
	var heroes := state.get_heroes()
	match kc:
		KEY_1, KEY_2, KEY_3:
			var slot := kc - KEY_1
			if slot < heroes.size():
				_select_hero(heroes[slot], true)
		KEY_HOME, KEY_0:
			if board_view != null:
				board_view.reset_camera()
		KEY_M:
			set_mode("MOVE")
		KEY_F:
			if state.flux >= 1: set_mode("FLUX_SHIFT")
		KEY_T:
			if state.sequence_rank <= 7 and state.flux >= 1 and not state.overwatch_used_this_turn: set_mode("OVERWATCH")
		KEY_L:
			if state.sequence_rank <= 6 and state.flux >= 1 and not state.law_rewrite_used: set_mode("REWRITE_LAW")
		KEY_Q, KEY_W, KEY_E, KEY_C:
			_select_skill_by_hotkey(kc)
		KEY_SHIFT:
			if input_fsm.toggle_empower(state):
				board_view.drag_aim_enabled = input_fsm.drag_aim_enabled()
				refresh_action_bar()
				update_hover_preview()
		KEY_TAB:
			on_aim_cycle_requested(1)
		KEY_P:
			btn_pulse_preview.button_pressed = not btn_pulse_preview.button_pressed
		KEY_Z:
			on_undo()
		KEY_R:
			on_reset_turn()
		KEY_SPACE:
			on_end_turn()


func _select_skill_by_hotkey(kc: int) -> void:
	var pick := input_fsm.resolve_skill_hotkey(state, kc)
	if not bool(pick.get("handled", false)):
		return
	if bool(pick.get("empower_toggled", false)):
		board_view.drag_aim_enabled = input_fsm.drag_aim_enabled()
		refresh_action_bar()
		update_hover_preview()
		return
	set_mode(String(pick["mode"]), String(pick["skill_id"]))


func on_aim_cycle_requested(step: int) -> void:
	if input_fsm.cycle_aim(step):
		board_view.hovered_aim_dir = input_fsm.chosen_dir
		refresh_action_bar()
		update_hover_preview()


func on_tile_hovered(coord: Vector2i) -> void:
	if input_fsm.apply_natural_auto_aim(state, coord, board_view.valid_targets):
		board_view.hovered_aim_dir = input_fsm.chosen_dir
		refresh_action_bar()
	_update_tile_inspector(coord)
	update_hover_preview()


func on_tile_drag_aimed(coord: Vector2i, dir: int) -> void:
	if input_fsm.apply_drag_aim(state, coord, dir):
		board_view.hovered_tile = coord
		refresh_action_bar()
		update_hover_preview()


func on_tile_drag_released(coord: Vector2i, dir: int) -> void:
	if dir != EWTypes.Dir.NONE:
		on_tile_drag_aimed(coord, dir)
	var cmd := _build_cmd_for_tile(coord)
	if not cmd.is_empty():
		commit_command(cmd)


func _build_cmd_for_tile(coord: Vector2i) -> Dictionary:
	return input_fsm.build_command_for_tile(
		state, coord,
		board_view.reachable_tiles, board_view.smart_reachable_tiles,
		board_view.smart_flux_tiles, board_view.valid_targets
	)


func update_hover_preview() -> void:
	if is_animating or state == null:
		return
	var cmd := _build_cmd_for_tile(board_view.hovered_tile)
	if cmd.is_empty():
		if end_turn_hovered and state.game_status == "PLAYING" and state.beat == EWTypes.Beat.PLAYER:
			var et_res := EWSim.preview_end_turn(state)
			if bool(et_res.get("valid", false)):
				board_view.preview_result = et_res
				board_view.preview_cmd = {"type": "END_TURN"}
				board_view.secondary_pulse_result = {}
				board_view.queue_redraw()
				lbl_preview_info.text = EWInspectorFormatter.format_end_turn_preview(et_res)
				lbl_preview_info.custom_minimum_size.y = 118.0
				sync_right_inspector_visibility()
				return
		board_view.preview_result = {}
		board_view.preview_cmd = {}
		board_view.secondary_pulse_result = {}
		board_view.queue_redraw()
		lbl_preview_info.text = EWTheme.bb("muted", EWLocale.t("hover_hint"))
		lbl_preview_info.custom_minimum_size.y = 44.0
		sync_right_inspector_visibility()
		return

	var res := EWSim.simulate(state, cmd)
	board_view.preview_result = res
	board_view.preview_cmd = cmd
	var pulse_peek := {}
	if bool(res.get("valid", false)):
		var nxt_st: EWState = res["state"]
		if nxt_st.game_status == "PLAYING" and nxt_st.beat == EWTypes.Beat.PLAYER:
			pulse_peek = EWSim.simulate(nxt_st, {"type": "WORLD_PULSE"})
	board_view.secondary_pulse_result = pulse_peek
	board_view.queue_redraw()
	var base_txt := EWInspectorFormatter.format_action_preview(state, res)
	if bool(res.get("valid", false)):
		base_txt = EWInspectorFormatter.append_pulse_peek_notes(base_txt, res["state"] as EWState, pulse_peek)
	lbl_preview_info.text = base_txt
	lbl_preview_info.custom_minimum_size.y = 114.0
	sync_right_inspector_visibility()


func on_tile_clicked(coord: Vector2i, btn_idx: int) -> void:
	if is_animating or state == null:
		return
	if sandbox_open and sandbox_editing:
		if state.in_bounds(coord):
			sandbox_panel.apply_brush(coord, btn_idx)
		return
	if state.game_status != "PLAYING":
		return

	if btn_idx == MOUSE_BUTTON_RIGHT:
		# Consistent frictionless UX: right-click ALWAYS cancels back to IDLE!
		if active_mode != "IDLE":
			audio.play("cancel", -2.0)
			set_mode("IDLE")
		return

	if not state.in_bounds(coord):
		return

	var cmd := _build_cmd_for_tile(coord)
	if not cmd.is_empty():
		commit_command(cmd)
		return

	var b := state.body_at(coord)
	if b != null and b.faction == EWTypes.Faction.HERO:
		_select_hero(b, false)


func commit_command(cmd: Dictionary) -> void:
	var res := EWSim.simulate(state, cmd)
	if not res["valid"]:
		var err_txt := EWLocale.error_text(String(res.get("error_code", "")), String(res.get("error", "")))
		append_log(EWTheme.bb("danger", "%s：%s" % [EWLocale.t("invalid_action"), err_txt]))
		return
	app_flow.record_player_command(state, cmd)
	_apply_beat_result(res, "•")
	var cname := EWLocale.chain_name(String(res.get("chain_id", "")), String(res.get("chain_name", "")))
	if cname != "":
		append_log(EWTheme.bb("gold", "%s%s" % [EWLocale.t("chain_prefix"), cname]))
	set_mode("IDLE")
	if campaign.active and not tutorial_active and state.game_status == "PLAYING":
		app_flow.auto_save_expedition(campaign, state)
		_sync_continue_run_btn()
	if state.game_status != "PLAYING" and not tutorial_active and not EWStorage.is_headless():
		_end_modal_pending = true
		refresh_ui()
		_schedule_delayed_end_modal(session_epoch)
	else:
		refresh_ui()


func on_flip_wind_pressed() -> void:
	var h := EWRelics.find_free_flip_wind_hero(state)
	if h != null:
		commit_command({"type": "FLIP_WIND", "body_id": h.id})


func _clear_transient_fx() -> void:
	if board_view != null:
		board_view.active_enemy_id = ""
		board_view.clear_fx()
	if audio != null:
		audio.clear_scheduled()


func _restore_player_snapshot(snap: EWState, log_msg: String) -> void:
	state = snap
	_end_modal_presented = false
	_end_modal_pending = false
	_set_result_visible(false)
	campaign_draft_ui.set_visible(false)
	_clear_transient_fx()
	if tutorial_active:
		tutorial_step_idx = 0
		tutorial_completed_notified = false
		tutorial_ui.hide_complete()
	set_mode("IDLE")
	append_log(log_msg)
	refresh_ui()


func on_undo() -> void:
	if not app_flow.can_undo() or is_animating:
		return
	_restore_player_snapshot(app_flow.pop_undo(), EWTheme.bb("muted", EWLocale.t("undo_log")))


func on_reset_turn() -> void:
	if is_animating or app_flow.round_start_state == null:
		return
	_restore_player_snapshot(app_flow.reset_turn(), EWTheme.bb("muted", EWLocale.t("reset_turn_log")))


func refresh_pulse_preview() -> void:
	if board_view == null or state == null:
		return
	if board_view.show_pulse_preview and state.beat == EWTypes.Beat.PLAYER and state.game_status == "PLAYING":
		board_view.pulse_preview_result = EWSim.simulate(state, {"type": "WORLD_PULSE"})
	else:
		board_view.pulse_preview_result = {}


func _play_events(events: Array, prefix: String, chain_callout: String = "", skip_beat_ev: bool = false) -> Dictionary:
	var spd := settings.anim_speed if settings != null else 1.0
	var tl := EWTimeline.compile(events, chain_callout, spd)
	board_view.play_timeline(tl)
	audio.play_timeline(tl)
	for ev in events:
		var txt := EWLocale.format_event(ev as Dictionary)
		if txt != "" and (not skip_beat_ev or String(ev.get("type", "")) != "BEAT"):
			append_log("  %s %s" % [prefix, txt])
	return tl


func _apply_beat_result(res: Dictionary, prefix: String, skip_beat_ev: bool = false) -> void:
	state = res["state"]
	board_view.state = state
	var cname := EWLocale.chain_name(String(res.get("chain_id", "")), String(res.get("chain_name", "")))
	_play_events(res["events"], prefix, cname, skip_beat_ev)
	var banner_txt := EWLocale.chain_summary(res)
	if banner_txt != "":
		_show_chain_banner(banner_txt)


func on_end_turn() -> void:
	if is_animating or state.game_status != "PLAYING" or state.beat != EWTypes.Beat.PLAYER:
		return
	var epoch := session_epoch
	is_animating = true
	set_mode("IDLE")
	refresh_ui()

	append_log(EWTheme.bb("cyan", "--- Beat 3：世界脈搏 ---"))
	_apply_beat_result(EWSim.simulate(state, {"type": "WORLD_PULSE"}), "[脈搏]")
	refresh_ui()

	await get_tree().create_timer(settings.get_beat_delay_sec()).timeout
	if epoch != session_epoch:
		return
	if state.game_status != "PLAYING":
		app_flow.record_end_turn_committed(state)
		is_animating = false
		refresh_ui()
		return

	append_log(EWTheme.bb("danger", "--- Beat 4：敵勢結算 ---"))
	var exec_res := EWSim.simulate_stepped_enemy_exec(state)
	var steps: Array = exec_res.get("steps", [])
	var beat_sec := settings.get_beat_delay_sec()
	if steps.is_empty():
		_apply_beat_result(exec_res, "[敵勢]")
		refresh_ui()
		await get_tree().create_timer(beat_sec).timeout
		if epoch != session_epoch:
			return
	else:
		var step_sec := maxf(0.04, beat_sec / float(steps.size()))
		var emitted_count := 1 # Index 0 is the Beat 4 BEAT header event
		for raw_step in steps:
			var step: Dictionary = raw_step
			var step_evs: Array = step.get("events", [])
			emitted_count += step_evs.size()
			board_view.active_enemy_id = String(step.get("enemy_id", ""))
			state = step["state"] as EWState
			board_view.state = state
			var step_tl := _play_events(step_evs, "[敵勢]")
			refresh_ui()
			var wait_s := maxf(step_sec, float(step_tl.get("total_duration", 0.0)) + 0.06 / maxf(0.5, settings.anim_speed))
			await get_tree().create_timer(minf(wait_s, beat_sec * 1.45)).timeout
			if epoch != session_epoch:
				board_view.active_enemy_id = ""
				return
		board_view.active_enemy_id = ""
		var all_evs: Array = exec_res.get("events", [])
		var tail_evs: Array = all_evs.slice(emitted_count) if emitted_count < all_evs.size() else []
		state = exec_res["state"] as EWState
		board_view.state = state
		var exec_chain := EWLocale.chain_name(String(exec_res.get("chain_id", "")), String(exec_res.get("chain_name", "")))
		if not tail_evs.is_empty():
			_play_events(tail_evs, "[敵勢]", exec_chain)
		elif exec_chain != "":
			audio.play_timeline(EWTimeline.compile([], exec_chain))
		var banner_txt := EWLocale.chain_summary(exec_res)
		if banner_txt != "":
			_show_chain_banner(banner_txt)
		refresh_ui()
	if state.game_status != "PLAYING":
		app_flow.record_end_turn_committed(state)
		is_animating = false
		refresh_ui()
		return

	_apply_beat_result(EWSim.simulate(state, {"type": "ADVANCE_ROUND"}), "[增援]", true)
	app_flow.record_end_turn_committed(state)
	if state.game_status == "PLAYING":
		append_log(EWTheme.bb("gold", "=== 第 %d 回合：敵勢鎖定 ===" % state.round))
		if campaign.active and not tutorial_active:
			app_flow.auto_save_expedition(campaign, state)
			_sync_continue_run_btn()

	is_animating = false
	input_fsm.ensure_valid_hero(state)
	refresh_ui()


func _show_chain_banner(title: String) -> void:
	var epoch := session_epoch
	var full_txt := "✦ " + title + " ✦"
	lbl_chain_banner.text = full_txt
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
		_banner_tween = null
	chain_banner.visible = true
	if not EWStorage.is_headless() and chain_banner.is_inside_tree():
		chain_banner.pivot_offset = chain_banner.size * 0.5
		chain_banner.scale = Vector2(0.86, 0.86)
		chain_banner.modulate.a = 0.0
		_banner_tween = chain_banner.create_tween()
		_banner_tween.set_parallel(true)
		_banner_tween.set_ease(Tween.EASE_OUT)
		_banner_tween.tween_property(chain_banner, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK)
		_banner_tween.tween_property(chain_banner, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_CUBIC)
	else:
		chain_banner.scale = Vector2.ONE
		chain_banner.modulate.a = 1.0
	await get_tree().create_timer(settings.get_banner_duration_sec()).timeout
	if epoch == session_epoch and lbl_chain_banner.text == full_txt:
		if not EWStorage.is_headless() and chain_banner.is_inside_tree():
			if _banner_tween != null and _banner_tween.is_valid():
				_banner_tween.kill()
			_banner_tween = chain_banner.create_tween()
			_banner_tween.set_parallel(true)
			_banner_tween.set_ease(Tween.EASE_IN)
			_banner_tween.tween_property(chain_banner, "scale", Vector2(0.94, 0.94), 0.16).set_trans(Tween.TRANS_CUBIC)
			_banner_tween.tween_property(chain_banner, "modulate:a", 0.0, 0.16).set_trans(Tween.TRANS_CUBIC)
			await _banner_tween.finished
			if epoch == session_epoch and lbl_chain_banner.text == full_txt:
				chain_banner.visible = false
				chain_banner.scale = Vector2.ONE
				chain_banner.modulate.a = 1.0
		else:
			chain_banner.visible = false


func _update_tile_inspector(coord: Vector2i) -> void:
	lbl_tile_info.text = EWInspectorFormatter.format_tile_inspector(state, coord)
	var valid_coord := state != null and state.in_bounds(coord)
	lbl_tile_info.custom_minimum_size.y = 118.0 if valid_coord else 34.0
	sync_right_inspector_visibility()


func sync_right_inspector_visibility() -> void:
	if inspector_pill != null:
		inspector_pill.visible = not sandbox_open
	if right_panel == null:
		return
	var want_vis := false
	if not sandbox_open:
		var hovering_tile := state != null and board_view != null and state.in_bounds(board_view.hovered_tile)
		var has_preview := board_view != null and not board_view.preview_result.is_empty()
		want_vis = inspector_pinned or hovering_tile or end_turn_hovered or has_preview
	if EWStorage.is_headless() or not right_panel.is_inside_tree():
		_inspector_was_visible = want_vis
		right_panel.visible = want_vis
		right_panel.scale = Vector2.ONE
		right_panel.modulate.a = 1.0
		return
	if want_vis == _inspector_was_visible and right_panel.visible == want_vis:
		return
	_inspector_was_visible = want_vis
	if _inspector_tween != null and _inspector_tween.is_valid():
		_inspector_tween.kill()
		_inspector_tween = null
	if want_vis:
		right_panel.visible = true
		right_panel.pivot_offset = Vector2(right_panel.size.x, 0.0)
		right_panel.scale = Vector2(0.96, 0.96)
		right_panel.modulate.a = 0.0
		_inspector_tween = right_panel.create_tween()
		_inspector_tween.set_parallel(true)
		_inspector_tween.set_ease(Tween.EASE_OUT)
		_inspector_tween.set_trans(Tween.TRANS_QUINT)
		_inspector_tween.tween_property(right_panel, "scale", Vector2.ONE, 0.14)
		_inspector_tween.tween_property(right_panel, "modulate:a", 1.0, 0.12)
	else:
		right_panel.visible = false
		right_panel.scale = Vector2.ONE
		right_panel.modulate.a = 1.0


func toggle_fullscreen() -> void:
	settings.fullscreen = not settings.fullscreen
	settings.save_to_disk()
	on_settings_changed()


func _disable_plain_button_focus(node: Node) -> void:
	if node is Button and not (node is OptionButton):
		(node as Control).focus_mode = Control.FOCUS_NONE
	for ch in node.get_children():
		_disable_plain_button_focus(ch)


func append_log(bbcode_line: String) -> void:
	log_box.append_text(bbcode_line + "\n")
