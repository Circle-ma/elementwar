extends Control

## ELEMENT WARS v5 - Main Tactical Game Controller
## Supports 4-Stage Expedition Campaign (Biomes + Waves + Sequence 9->6 + Double-Edged Relics),
## Free-Action Catalysts, Persistent Overwatch, Procedural Synth Audio, & Causal Playback.

const EWAudioScript = preload("res://scripts/ui/ew_audio.gd")

var state: EWState
var campaign: EWCampaign = EWCampaign.new()
var audio: Node = EWAudioScript.new()
var settings: EWSettings = EWSettings.new()
var visual_pack: EWVisualPack = EWVisualPack.create_schematic()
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
var _manual_dir_locked: bool = false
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
	var coach_slot := EWMainHUD.build_ui(self)
	if board_view != null:
		board_view.set_visual_pack(visual_pack)
	_wire_tutorial_ui(coach_slot)


func set_visual_pack(new_pack: EWVisualPack) -> void:
	visual_pack = new_pack if new_pack != null else EWVisualPack.create_schematic()
	if board_view != null:
		board_view.set_visual_pack(visual_pack)
	if state != null:
		_refresh_action_bar()


func set_board_skin(new_skin: EWBoardSkin) -> void:
	if board_view != null:
		board_view.set_skin(new_skin)


func get_agent_ui_snapshot() -> Dictionary:
	return EWMainHUD.build_agent_ui_snapshot(self)


func load_level_for_agent(level: String, config_json: String = "{}") -> bool:
	_exit_tutorial_mode()
	tutorial_ui.hide_welcome()
	campaign.active = false
	var loaded := EWAgentTools.load_level(level, config_json)
	if not bool(loaded.get("ok", false)):
		return false
	var new_st: EWState = loaded["state"] as EWState
	_apply_loaded_state(new_st)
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
	if active:
		btn.theme_type_variation = &"ButtonTutorialGlow"
	elif btn == btn_end_turn:
		btn.theme_type_variation = &"ButtonEndTurn"
	elif btn == btn_pulse_preview:
		btn.theme_type_variation = &"ButtonGhost"
	else:
		btn.theme_type_variation = &""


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
	board_view.active_enemy_id = ""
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
	_manual_dir_locked = false
	if mode != "SKILL":
		empower_on = false
	board_view.active_mode = active_mode
	board_view.active_skill_id = active_skill_id
	board_view.drag_aim_enabled = (mode == "SKILL" and EWQueries.skill_needs_dir(skill_id, empower_on))
	board_view.hovered_aim_dir = chosen_dir
	board_view.preview_result = {}
	board_view.preview_cmd = {}
	board_view.secondary_pulse_result = {}
	_recompute_highlights()
	_refresh_action_bar()
	_sync_tutorial_board_and_controls()
	_update_hover_preview()


func _recompute_highlights() -> void:
	board_view.reachable_tiles = {}
	board_view.smart_reachable_tiles = {}
	board_view.smart_flux_tiles = []
	board_view.valid_targets = []
	if state == null:
		return
	if active_mode == "REWRITE_LAW" and state.flux >= 1:
		board_view.valid_targets = EWQueries.get_law_rewrite_valid_targets(state, chosen_law_kind, "")
		return
	if selected_hero_id == "" or not state.bodies.has(selected_hero_id):
		return
	var h: EWState.BodyEntity = state.bodies[selected_hero_id]
	if active_mode == "IDLE" and state.beat == EWTypes.Beat.PLAYER and state.game_status == "PLAYING" and not is_animating:
		if not h.moved_this_turn:
			board_view.smart_reachable_tiles = EWQueries.get_reachable_tiles(state, h.id)
		elif state.flux >= 1 and not h.frozen and not h.stunned and not h.rooted:
			for d in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
				var p := h.pos + EWTypes.dir_vec(d)
				if state.in_bounds(p):
					var c := state.cell_at(p)
					if c.terrain.kind != EWTypes.TerrainKind.WALL and c.terrain.kind != EWTypes.TerrainKind.PIT and c.body_id == "":
						board_view.smart_flux_tiles.append(p)
	elif active_mode == "MOVE" and not h.moved_this_turn:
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

	var beat_steps := ["①預告", "②我方介入", "③世界脈搏", "④敵勢結算"]
	var beat_idx := clampi(state.beat, 0, beat_steps.size() - 1)
	var b_parts: PackedStringArray = []
	for bi in range(beat_steps.size()):
		b_parts.append("【%s】" % beat_steps[bi] if bi == beat_idx else beat_steps[bi])
	var max_r_txt := "/%d" % state.max_rounds if state.max_rounds > 0 else ""
	lbl_round_beat.text = "R%d%s  %s" % [state.round, max_r_txt, " › ".join(b_parts)]
	lbl_wind.text = "風向：%s" % EWTypes.DIR_NAMES[state.wind]
	var orbs := "◆ ".repeat(clampi(state.flux, 0, state.config.max_flux))
	orbs += "◇ ".repeat(maxi(0, state.config.max_flux - state.flux))
	lbl_flux.text = "靈能 %s(%d/%d)" % [orbs, state.flux, state.config.max_flux]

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
	return EWMainHUD.add_bar_btn(parent, label, tip, is_disabled, is_active, active_col, glow, on_press)


func _refresh_action_bar() -> void:
	EWMainHUD.refresh_action_bar(self)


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
		KEY_TAB:
			_on_aim_cycle_requested(1)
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
	var picked := ""
	match kc:
		KEY_Q:
			if non_cat.size() >= 1 and not h.acted_this_turn: picked = non_cat[0]
		KEY_W:
			if non_cat.size() >= 2 and not h.acted_this_turn: picked = non_cat[1]
		KEY_E:
			if not h.acted_this_turn: picked = "SHOVE"
		KEY_C:
			if cat_id != "" and h.catalysts_left > 0 and not h.catalyst_used_this_turn and state.flux >= 1:
				picked = cat_id
	if picked == "":
		return
	# Double-tap same empowerable skill hotkey to toggle Empower cleanly!
	if active_mode == "SKILL" and active_skill_id == picked:
		var can_emp := bool(EWTypes.SKILLS[picked].get("can_empower", false))
		if can_emp and state.sequence_rank <= 8 and state.flux >= 1:
			empower_on = not empower_on
			board_view.drag_aim_enabled = EWQueries.skill_needs_dir(active_skill_id, empower_on)
			_refresh_action_bar()
			_update_hover_preview()
			return
	_set_mode("SKILL", picked)


func _on_aim_cycle_requested(step: int) -> void:
	if active_mode != "SKILL":
		return
	var dmode := EWQueries.skill_dir_mode(active_skill_id, empower_on)
	if dmode == "AXIS_SIGN":
		magnet_push_mode = not magnet_push_mode
		_manual_dir_locked = true
		_refresh_action_bar()
		_update_hover_preview()
	elif dmode == "CARDINAL":
		chosen_dir = posmod(chosen_dir + (1 if step >= 0 else -1), 4)
		_manual_dir_locked = true
		board_view.hovered_aim_dir = chosen_dir
		_refresh_action_bar()
		_update_hover_preview()


func _on_tile_hovered(coord: Vector2i) -> void:
	# Smart natural auto-aim direction away from hero until player manually drags/rotates!
	if (
		not _manual_dir_locked and active_mode == "SKILL" and
		EWQueries.skill_dir_mode(active_skill_id, empower_on) == "CARDINAL" and
		board_view.valid_targets.has(coord) and state.bodies.has(selected_hero_id)
	):
		var h: EWState.BodyEntity = state.bodies[selected_hero_id]
		var natural_d := EWTypes.vec_to_dir(coord - h.pos)
		if natural_d != EWTypes.Dir.NONE and natural_d != chosen_dir:
			chosen_dir = natural_d
			board_view.hovered_aim_dir = chosen_dir
			_refresh_action_bar()
	_update_tile_inspector(coord)
	_update_hover_preview()


func _on_tile_drag_aimed(coord: Vector2i, dir: int) -> void:
	if dir != EWTypes.Dir.NONE:
		chosen_dir = dir
		_manual_dir_locked = true
		if EWQueries.skill_dir_mode(active_skill_id, empower_on) == "AXIS_SIGN" and state.bodies.has(selected_hero_id):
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
		if active_mode == "IDLE":
			if board_view.smart_reachable_tiles.has(coord):
				cmd = {"type": "MOVE", "body_id": selected_hero_id, "target": coord}
			elif board_view.smart_flux_tiles.has(coord):
				cmd = {"type": "FLUX_SHIFT", "body_id": selected_hero_id, "target": coord}
		elif active_mode == "MOVE" and board_view.reachable_tiles.has(coord):
			cmd = {"type": "MOVE", "body_id": selected_hero_id, "target": coord}
		elif active_mode == "FLUX_SHIFT" and board_view.valid_targets.has(coord):
			cmd = {"type": "FLUX_SHIFT", "body_id": selected_hero_id, "target": coord}
		elif active_mode == "OVERWATCH" and board_view.valid_targets.has(coord):
			cmd = {"type": "OVERWATCH", "body_id": selected_hero_id, "target": coord}
		elif active_mode == "SKILL" and board_view.valid_targets.has(coord):
			var dir_arg := chosen_dir
			if EWQueries.skill_dir_mode(active_skill_id, empower_on) == "AXIS_SIGN":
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
				board_view.secondary_pulse_result = {}
				board_view.queue_redraw()
				lbl_preview_info.text = EWInspectorFormatter.format_end_turn_preview(et_res)
				return
		board_view.preview_result = {}
		board_view.preview_cmd = {}
		board_view.secondary_pulse_result = {}
		board_view.queue_redraw()
		lbl_preview_info.text = "[color=#7b889c]懸停棋盤可預演結果與 Beat 3 脈搏；懸停 [結束回合] 可預看全回合結算。[/color]"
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
		# Consistent frictionless UX: right-click ALWAYS cancels back to IDLE!
		if active_mode != "IDLE":
			audio.play("cancel", -2.0)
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
	var banner_txt := String(res.get("chain_summary", res.get("chain_name", "")))
	if banner_txt != "":
		_show_chain_banner(banner_txt)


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
	var exec_res := EWSim.simulate_stepped_enemy_exec(state)
	var steps: Array = exec_res.get("steps", [])
	var beat_sec := settings.get_beat_delay_sec()
	if steps.is_empty():
		_apply_beat_result(exec_res, "[敵勢]")
		_refresh_ui()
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
			board_view.spawn_event_fx(step_evs)
			audio.play_for_events(step_evs, "")
			for ev in step_evs:
				var txt: String = String(ev.get("text", ""))
				if txt != "":
					_append_log("  [敵勢] %s" % txt)
			_refresh_ui()
			await get_tree().create_timer(step_sec).timeout
			if epoch != session_epoch:
				board_view.active_enemy_id = ""
				return
		board_view.active_enemy_id = ""
		var all_evs: Array = exec_res.get("events", [])
		var tail_evs: Array = all_evs.slice(emitted_count) if emitted_count < all_evs.size() else []
		state = exec_res["state"] as EWState
		board_view.state = state
		if not tail_evs.is_empty():
			board_view.spawn_event_fx(tail_evs)
			audio.play_for_events(tail_evs, String(exec_res.get("chain_name", "")))
			for ev in tail_evs:
				var txt: String = String(ev.get("text", ""))
				if txt != "":
					_append_log("  [敵勢] %s" % txt)
		elif String(exec_res.get("chain_name", "")) != "":
			audio.play_for_events([], String(exec_res.get("chain_name", "")))
		var banner_txt := String(exec_res.get("chain_summary", exec_res.get("chain_name", "")))
		if banner_txt != "":
			_show_chain_banner(banner_txt)
		_refresh_ui()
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
