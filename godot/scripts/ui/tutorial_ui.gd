class_name TutorialUI
extends RefCounted

## ELEMENT WARS v5 - Beginner Onboarding & Field Manual UI Suite
## Builds: Welcome Launcher, Non-Blocking Coach Bar, 6-Lesson Picker,
## Lesson Complete Modal, and [H] 4-Tab Interactive Rules Codex.

signal start_lesson_requested(lesson_id: String)
signal start_expedition_requested()
signal open_puzzles_requested()
signal restart_lesson_requested()
signal next_lesson_requested()
signal exit_tutorial_requested()
signal freeplay_requested()
signal welcome_dismissed()

var coach_panel: PanelContainer
var lbl_coach_title: Label
var lbl_coach_dots: Label
var lbl_coach_instruction: Label
var lbl_coach_why: Label
var lbl_coach_stuck: Label
var btn_coach_next: Button

var welcome_backdrop: ColorRect
var welcome_overlay: PanelContainer

var picker_backdrop: ColorRect
var picker_grid: GridContainer
var picker_progress_lbl: Label

var complete_backdrop: ColorRect
var lbl_complete_title: Label
var lbl_complete_desc: Label
var btn_complete_primary: Button
var btn_complete_secondary: Button
var _complete_is_final: bool = false

var codex_backdrop: ColorRect
var codex_tab_btns: Array[Button] = []
var codex_body: RichTextLabel
var active_codex_tab: int = 0


func build_into(overlay_root: Control, coach_slot: Control) -> void:
	_build_coach_panel(coach_slot)
	_build_welcome_overlay(overlay_root)
	_build_lesson_picker(overlay_root)
	_build_complete_overlay(overlay_root)
	_build_codex_overlay(overlay_root)


# ==============================================================================
# 1. DOCKED NON-BLOCKING COACH PANEL (Above Board, Never Covers Any Tile)
# ==============================================================================

func _build_coach_panel(parent: Control) -> void:
	coach_panel = PanelContainer.new()
	coach_panel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.11, 0.17, 0.98)
	sb.border_color = Color(0.96, 0.80, 0.32)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(7)
	sb.set_content_margin_all(8)
	coach_panel.add_theme_stylebox_override("panel", sb)
	parent.add_child(coach_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	coach_panel.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	v.add_child(hdr)

	lbl_coach_title = Label.new()
	lbl_coach_title.add_theme_font_size_override("font_size", 14)
	lbl_coach_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	hdr.add_child(lbl_coach_title)

	lbl_coach_dots = Label.new()
	lbl_coach_dots.add_theme_font_size_override("font_size", 13)
	lbl_coach_dots.add_theme_color_override("font_color", Color(0.68, 0.88, 1.0))
	lbl_coach_dots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(lbl_coach_dots)

	var btn_list := Button.new()
	btn_list.text = "📖 目錄"
	btn_list.pressed.connect(func() -> void: show_lesson_picker(EWTutorial.load_completed_lessons()))
	hdr.add_child(btn_list)

	var btn_restart := Button.new()
	btn_restart.text = "↺ 重置本課"
	btn_restart.pressed.connect(func() -> void: restart_lesson_requested.emit())
	hdr.add_child(btn_restart)

	btn_coach_next = Button.new()
	btn_coach_next.text = "跳過本課 →"
	btn_coach_next.pressed.connect(func() -> void: next_lesson_requested.emit())
	hdr.add_child(btn_coach_next)

	var btn_exit := Button.new()
	btn_exit.text = "退出教學"
	btn_exit.pressed.connect(func() -> void: exit_tutorial_requested.emit())
	hdr.add_child(btn_exit)

	lbl_coach_instruction = Label.new()
	lbl_coach_instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_coach_instruction.add_theme_font_size_override("font_size", 15)
	lbl_coach_instruction.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72))
	v.add_child(lbl_coach_instruction)

	lbl_coach_why = Label.new()
	lbl_coach_why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_coach_why.add_theme_font_size_override("font_size", 12)
	lbl_coach_why.add_theme_color_override("font_color", Color(0.66, 0.82, 0.96))
	v.add_child(lbl_coach_why)

	lbl_coach_stuck = Label.new()
	lbl_coach_stuck.visible = false
	lbl_coach_stuck.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_coach_stuck.add_theme_font_size_override("font_size", 13)
	lbl_coach_stuck.add_theme_color_override("font_color", Color(1.0, 0.58, 0.36))
	v.add_child(lbl_coach_stuck)


func update_coach(
	lesson_id: String, step_idx: int, steps: Array[Dictionary],
	completed: bool, stuck: bool, stuck_hint: String
) -> void:
	var meta := EWTutorial.get_lesson_meta(lesson_id)
	lbl_coach_title.text = "📖 %s" % meta["title"]
	var total := steps.size()
	var dots := ""
	for i in range(total):
		dots += "● " if i < step_idx else ("◉ " if i == step_idx and not completed else "○ ")
	lbl_coach_dots.text = "%s (%d/%d)" % [dots.strip_edges(), mini(step_idx + (0 if completed else 1), total), total]
	btn_coach_next.visible = EWTutorial.get_next_lesson_id(lesson_id) != ""

	if completed:
		lbl_coach_instruction.text = "✓ 本課目標已達成！"
		lbl_coach_why.text = String(meta["summary"])
		lbl_coach_stuck.visible = false
	elif step_idx >= 0 and step_idx < total:
		var st: Dictionary = steps[step_idx]
		lbl_coach_instruction.text = "▶ 步驟 %d/%d：%s" % [step_idx + 1, total, String(st["instruction"])]
		lbl_coach_why.text = "機制原理：%s" % String(st["why"])
		lbl_coach_stuck.visible = stuck
		lbl_coach_stuck.text = stuck_hint


# ==============================================================================
# 2. FIRST-LAUNCH WELCOME LAUNCHER OVERLAY
# ==============================================================================

func _build_welcome_overlay(parent: Control) -> void:
	welcome_backdrop = ColorRect.new()
	welcome_backdrop.color = Color(0.02, 0.03, 0.06, 0.78)
	welcome_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	welcome_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(welcome_backdrop)

	welcome_overlay = PanelContainer.new()
	welcome_overlay.set_anchors_preset(Control.PRESET_CENTER)
	welcome_overlay.offset_left = -420
	welcome_overlay.offset_right = 420
	welcome_overlay.offset_top = -235
	welcome_overlay.offset_bottom = 235
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.065, 0.085, 0.135, 0.98)
	sb.border_color = Color(0.96, 0.80, 0.36)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(20)
	welcome_overlay.add_theme_stylebox_override("panel", sb)
	welcome_backdrop.add_child(welcome_overlay)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	welcome_overlay.add_child(v)

	var title := Label.new()
	title.text = "✦  ELEMENT WARS v5 · 萬物律動  ✦"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	v.add_child(title)

	var sub := Label.new()
	sub.text = "零隨機確定性戰棋 ｜ 水油對稱相變 ｜ 四拍裂隙伏擊 ｜ 雙刃封印物與序列晉升"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.72, 0.84, 0.96))
	v.add_child(sub)

	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 12)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cards)

	var btn_tut := _make_welcome_card(
		"📖 新手實戰學院\n[ 推薦 · 5 分鐘精通 ]",
		"6 堂 1 分鐘互動微戰役\n• 三段式金色聚光燈，絕不迷路\n• 手把手學會全部操作與元素連鎖\n• 隨時免費 [Z] 悔棋或跳課",
		Color(1.0, 0.88, 0.36), true
	)
	btn_tut.pressed.connect(func() -> void:
		hide_welcome()
		start_lesson_requested.emit("tut_01_basics")
	)
	cards.add_child(btn_tut)

	var btn_exp := _make_welcome_card(
		"⚔ 四關遠征戰役\n[ 完整戰役體驗 ]",
		"已熟悉基本規則？\n• 序列 9 → 6 逐關晉升權能\n• 戰後挑選雙刃封印物構築小隊\n• 迎戰最終首領深淵磁爐守望者",
		Color(0.55, 0.88, 1.0), false
	)
	btn_exp.pressed.connect(func() -> void:
		hide_welcome()
		start_expedition_requested.emit()
	)
	cards.add_child(btn_exp)

	var btn_puz := _make_welcome_card(
		"✦ 湧現試煉 / 自由挑戰\n[ 解謎與沙盒 ]",
		"直接進入戰術實驗室\n• 6 個招牌湧現連鎖解謎試煉\n• 隨時按 [F2] 開啟開發者沙盒\n• 自由編輯地形並一鍵測試",
		Color(0.65, 0.95, 0.72), false
	)
	btn_puz.pressed.connect(func() -> void:
		hide_welcome()
		open_puzzles_requested.emit()
	)
	cards.add_child(btn_puz)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 16)
	v.add_child(foot)

	var tip := Label.new()
	tip.text = "小提示：戰鬥中隨時按 [H] 開啟規則圖鑑 ｜ 按 [Z] 免費悔棋 ｜ 按 [Esc] 關閉此視窗"
	tip.add_theme_font_size_override("font_size", 12)
	tip.add_theme_color_override("font_color", Color(0.62, 0.72, 0.84))
	foot.add_child(tip)

	var btn_close := Button.new()
	btn_close.text = "直接進入第一關"
	btn_close.pressed.connect(func() -> void:
		hide_welcome()
		welcome_dismissed.emit()
	)
	foot.add_child(btn_close)


func _make_welcome_card(head: String, body: String, accent: Color, featured: bool) -> Button:
	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.text = "%s\n\n%s" % [head, body]
	btn.add_theme_color_override("font_color", accent)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.15, 0.22) if featured else Color(0.10, 0.12, 0.18)
	sb.border_color = accent if featured else Color(0.32, 0.38, 0.50)
	sb.set_border_width_all(2 if featured else 1)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(12)
	btn.add_theme_stylebox_override("normal", sb)
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = Color(0.18, 0.22, 0.32)
	hov.border_color = accent
	hov.set_border_width_all(2)
	btn.add_theme_stylebox_override("hover", hov)
	return btn


func show_welcome() -> void:
	welcome_backdrop.visible = true


func hide_welcome() -> void:
	welcome_backdrop.visible = false


func is_welcome_visible() -> bool:
	return welcome_backdrop != null and welcome_backdrop.visible


# ==============================================================================
# 3. 6-LESSON ACADEMY PICKER MODAL
# ==============================================================================

func _build_lesson_picker(parent: Control) -> void:
	picker_backdrop = ColorRect.new()
	picker_backdrop.visible = false
	picker_backdrop.color = Color(0.02, 0.03, 0.06, 0.78)
	picker_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picker_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(picker_backdrop)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -420
	panel.offset_right = 420
	panel.offset_top = -255
	panel.offset_bottom = 255
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.065, 0.085, 0.135, 0.98)
	sb.border_color = Color(0.95, 0.80, 0.35)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	picker_backdrop.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	var title := Label.new()
	title.text = "📖 新手實戰學院 · 課程目錄（點擊任一課立即演練）"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	picker_progress_lbl = Label.new()
	picker_progress_lbl.add_theme_font_size_override("font_size", 13)
	picker_progress_lbl.add_theme_color_override("font_color", Color(0.55, 0.95, 0.65))
	hdr.add_child(picker_progress_lbl)

	picker_grid = GridContainer.new()
	picker_grid.columns = 2
	picker_grid.add_theme_constant_override("h_separation", 10)
	picker_grid.add_theme_constant_override("v_separation", 10)
	picker_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(picker_grid)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(foot)
	var btn_close := Button.new()
	btn_close.text = "關閉 (Esc)"
	btn_close.pressed.connect(func() -> void: hide_lesson_picker())
	foot.add_child(btn_close)


func show_lesson_picker(completed_map: Dictionary) -> void:
	for ch in picker_grid.get_children():
		ch.queue_free()
	var list := EWTutorial.get_lesson_list()
	var done_count := 0
	for m in list:
		var lid: String = String(m["id"])
		var is_done := bool(completed_map.get(lid, false))
		if is_done:
			done_count += 1
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var status_str := "✓ 已通關" if is_done else ("約 " + String(m["est_time"]))
		var tags_arr: Array = m["tags"]
		var tag_str := " · ".join(PackedStringArray(tags_arr))
		btn.text = "%s  [%s]\n%s\n標籤：%s" % [String(m["title"]), status_str, String(m["subtitle"]), tag_str]
		btn.add_theme_color_override("font_color", Color(0.58, 0.96, 0.68) if is_done else Color(0.92, 0.95, 1.0))
		btn.pressed.connect(func() -> void:
			hide_lesson_picker()
			start_lesson_requested.emit(lid)
		)
		picker_grid.add_child(btn)
	picker_progress_lbl.text = "進度：%d / %d 課" % [done_count, list.size()]
	picker_backdrop.visible = true


func hide_lesson_picker() -> void:
	picker_backdrop.visible = false


func is_picker_visible() -> bool:
	return picker_backdrop != null and picker_backdrop.visible


# ==============================================================================
# 4. LESSON COMPLETE / GRADUATION MODAL
# ==============================================================================

func _build_complete_overlay(parent: Control) -> void:
	complete_backdrop = ColorRect.new()
	complete_backdrop.visible = false
	complete_backdrop.color = Color(0.02, 0.03, 0.06, 0.72)
	complete_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	complete_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(complete_backdrop)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -270
	panel.offset_right = 270
	panel.offset_top = -130
	panel.offset_bottom = 130
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.065, 0.09, 0.14, 0.98)
	sb.border_color = Color(0.45, 0.95, 0.62)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	complete_backdrop.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)

	lbl_complete_title = Label.new()
	lbl_complete_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_complete_title.add_theme_font_size_override("font_size", 22)
	lbl_complete_title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.40))
	v.add_child(lbl_complete_title)

	lbl_complete_desc = Label.new()
	lbl_complete_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_complete_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_complete_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(lbl_complete_desc)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 10)
	v.add_child(btns)

	btn_complete_primary = Button.new()
	btn_complete_primary.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42))
	btn_complete_primary.pressed.connect(func() -> void:
		hide_complete()
		if _complete_is_final:
			start_expedition_requested.emit()
		else:
			next_lesson_requested.emit()
	)
	btns.add_child(btn_complete_primary)

	btn_complete_secondary = Button.new()
	btn_complete_secondary.pressed.connect(func() -> void:
		hide_complete()
		if _complete_is_final:
			open_puzzles_requested.emit()
		else:
			freeplay_requested.emit()
	)
	btns.add_child(btn_complete_secondary)

	var btn_cat := Button.new()
	btn_cat.text = "課程目錄"
	btn_cat.pressed.connect(func() -> void:
		hide_complete()
		show_lesson_picker(EWTutorial.load_completed_lessons())
	)
	btns.add_child(btn_cat)


func show_complete(lesson_id: String) -> void:
	var meta := EWTutorial.get_lesson_meta(lesson_id)
	var next_id := EWTutorial.get_next_lesson_id(lesson_id)
	_complete_is_final = (next_id == "")
	if _complete_is_final:
		lbl_complete_title.text = "🎓 新手學院全課畢業！ 🎓"
		btn_complete_primary.text = "⚔ 立即開啟四關遠征！"
		btn_complete_secondary.text = "✦ 挑戰湧現試煉"
	else:
		lbl_complete_title.text = "✓ %s · 通關！" % String(meta["title"])
		var nxt_meta := EWTutorial.get_lesson_meta(next_id)
		btn_complete_primary.text = "進入 %s →" % String(nxt_meta["title"])
		btn_complete_secondary.text = "留在本關自由練習"
	lbl_complete_desc.text = String(meta["summary"])
	complete_backdrop.visible = true


func hide_complete() -> void:
	complete_backdrop.visible = false


func is_complete_visible() -> bool:
	return complete_backdrop != null and complete_backdrop.visible


# ==============================================================================
# 5. [H] INTERACTIVE 4-TAB RULES CODEX (Always Available)
# ==============================================================================

func _build_codex_overlay(parent: Control) -> void:
	codex_backdrop = ColorRect.new()
	codex_backdrop.visible = false
	codex_backdrop.color = Color(0.02, 0.03, 0.06, 0.78)
	codex_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	codex_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(codex_backdrop)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -440
	panel.offset_right = 440
	panel.offset_top = -275
	panel.offset_bottom = 275
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.125, 0.98)
	sb.border_color = Color(0.45, 0.82, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	codex_backdrop.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	var title := Label.new()
	title.text = "📘 ELEMENT WARS v5 · 隨身規則圖鑑（隨時按 [H] 查閱）"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.58, 0.88, 1.0))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	var btn_close := Button.new()
	btn_close.text = "關閉 (H / Esc)"
	btn_close.pressed.connect(func() -> void: hide_codex())
	hdr.add_child(btn_close)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	var tab_names: Array[String] = [
		"① 操作與快捷鍵",
		"② 水油 2×3 物質反應表",
		"③ 四拍律動與高度動能",
		"④ 序列權能與六封印物",
	]
	codex_tab_btns.clear()
	for i in range(tab_names.size()):
		var tb := Button.new()
		tb.text = tab_names[i]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx := i
		tb.pressed.connect(func() -> void: select_codex_tab(idx))
		tabs.add_child(tb)
		codex_tab_btns.append(tb)

	codex_body = RichTextLabel.new()
	codex_body.bbcode_enabled = true
	codex_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	codex_body.add_theme_font_size_override("normal_font_size", 13)
	v.add_child(codex_body)

	select_codex_tab(0)


func toggle_codex() -> void:
	if codex_backdrop.visible:
		hide_codex()
	else:
		show_codex(active_codex_tab)


func show_codex(tab_idx: int = 0) -> void:
	select_codex_tab(tab_idx)
	codex_backdrop.visible = true


func hide_codex() -> void:
	codex_backdrop.visible = false


func is_codex_visible() -> bool:
	return codex_backdrop != null and codex_backdrop.visible


func select_codex_tab(tab_idx: int) -> void:
	active_codex_tab = clampi(tab_idx, 0, 3)
	for i in range(codex_tab_btns.size()):
		if i == active_codex_tab:
			codex_tab_btns[i].add_theme_color_override("font_color", Color(1.0, 0.90, 0.38))
		else:
			codex_tab_btns[i].remove_theme_color_override("font_color")
	match active_codex_tab:
		0: codex_body.text = _codex_controls_text()
		1: codex_body.text = _codex_matter_text()
		2: codex_body.text = _codex_beats_text()
		3: codex_body.text = _codex_sequences_relics_text()


static func _codex_controls_text() -> String:
	return "\n".join([
		"[color=#ffe45c][b]■ 滑鼠直覺操作[/b][/color]",
		"• [b]懸停任意格[/b]：右側即時檢視四層物質，選定技能時更會顯示 [color=#5ce68a]100% 確定性未來預演[/color]（零隨機！）。",
		"• [b]按住左鍵拖曳選向 (Drag-to-Aim)[/b]：使用方向技（御風推／淨水瓶／火油瓶／磁軌牽引等）時，在目標格按住拖曳即可即時調整方向並放開施放。",
		"• [b]右鍵[/b]：施放方向技時快速旋轉方向／切換磁力推拉；其餘時候取消目前技能模式。",
		"",
		"[color=#ffe45c][b]■ 完整快捷鍵一覽[/b][/color]",
		"• [b][1] / [2] / [3][/b]：切換卡爾（雷鑄士）／維拉（霜蝕師）／索爾（焚風者）",
		"• [b][M][/b]：移動（每輪 1 次）　　[b][F][/b]：靈步（耗 1 靈能額外微調 1 格）",
		"• [b][Q] / [W][/b]：英雄專屬雙主技　　[b][E][/b]：通用近身推擊　　[b][C][/b]：免費準備觸媒（0 行動、0 靈能、每英雄每輪限 1 次！）",
		"• [b][Shift][/b]：序列 8 靈能增幅 (+1 靈)　　[b][T][/b]：序列 7 延時符 (1靈·免動·駐留2輪)　　[b][L][/b]：序列 6 轉律 (1靈·4格免動)",
		"• [b][P][/b]：切換 Beat 3 世界脈搏預覽（查看風吹霧、火蔓延與液體下流軌跡）",
		"• [b][Z][/b]：免費悔棋一步　　[b][R][/b]：重置本回合　　[b][Space][/b]：結束回合 → 世界脈搏 → 敵勢結算",
		"• [b][H][/b]：開關本規則圖鑑　　[b][F11][/b]：切換全螢幕 (16:9)　　[b][F2][/b]：開關開發者沙盒關卡編輯器",
	])


static func _codex_matter_text() -> String:
	return "\n".join([
		"[color=#66d9ff][b]■ 水系循環 (WATER · 液/固/氣)[/b][/color]",
		"• [b]積水 (液)[/b]：導電、令踏入者沾染 [color=#66d9ff]WET 潮濕[/color]；遇 [b]熱[/b] → 瞬沸為 [b]水霧[/b]；遇 [b]霜[/b] → 凍為 [b]冰面[/b]（可封存雷/蝕印！）。",
		"• [b]冰面 (固)[/b]：滑面、易碎；空地推擊可擊碎並射出 [b]2 格碎晶波[/b]（若封存⚡雷印，末端直接引爆過載！）。",
		"• [b]水霧 (氣)[/b]：遮蔽遠程狙擊視線 (LOS)、導電、可攜帶雷/蝕印；遇 [b]霜[/b] → 凝結降下 [b]雷雨/毒雨[/b]；遇炭煙會將其 [color=#66d9ff]潤濕壓制[/color]。",
		"",
		"[color=#ff944d][b]■ 油系循環 (OIL · 液/固/氣)[/b][/color]",
		"• [b]油面 (液)[/b]：可燃、滑面、沾染 [color=#ff944d]OILED 覆油[/color]；遇 [b]熱[/b] → 烈焰（每輪冒 [b]炭煙[/b]）；遇 [b]霜[/b] → 黏滯 [b]凝脂[/b]（煞停滑行）。",
		"• [b]炭煙 (氣)[/b]：遮蔽視線且 [color=#ff6633][b]高度易爆！[/b][/color] 遭遇主動 [b]熱[/b] 或 [b]雷[/b] 立刻引爆 [b]4 格炭煙閃爆[/b]（全網 2 穿甲傷、爆心易碎、外圍【力2震飛】連重甲也移位！）。",
		"",
		"[color=#ffe45c][b]■ 單槽沾染規則 (WET 與 OILED 互斥覆寫)[/b][/color]",
		"• [b]WET 潮濕[/b]：導電；遇 [b]霜[/b] → 凍成 [b]活體冰雕 (FROZEN)[/b]（不打可跳過本輪；打破觸發 [b]+2 穿甲碎甲爆發[/b]）；遇 [b]熱[/b] → 蒸乾起水霧。",
		"• [b]OILED 覆油[/b]：被推 [b]無視重型必滑行[/b]；遇 [b]熱[/b] → [b]油火爆燃 (2 穿甲＋冒煙，可與熱震疊加！)[/b]；遇 [b]霜[/b] → [b]凝脂定身 (ROOTED)[/b] 直接斷衝鋒！",
		"• [b]雷 (SPARK) & 蝕 (BLIGHT)[/b]：首雷 0 傷蓄能 4 格導電網並斷蓄力、磁化金屬；對已帶電網（含蓄電獵犬！）觸發 [b]定向過載[/b]（2 穿甲，爆心暈眩、周圍震飛 1 格）。蝕剝甲 -1、賦予易碎，並讓敵人 Beat 4 攻推 -1！",
	])


static func _codex_beats_text() -> String:
	return "\n".join([
		"[color=#ffe45c][b]■ 嚴格四拍律動 (每回合固定順序)[/b][/color]",
		"1. [color=#ff7a7a][b]Beat 1 敵勢鎖定[/b][/color]：敵人先移動（霜寒單位移動 -2），接著鎖定攻擊「座標」並顯示 #1 #2 編號紅線。",
		"2. [color=#ffe45c][b]Beat 2 我方介入[/b][/color]：英雄自由移動、施技、推敵改道、遮擋視線或埋設延時符（全程可按 [Z] 悔棋）。",
		"3. [color=#66d9ff][b]Beat 3 世界脈搏（早於敵人出手！）[/b][/color]：依序結算 ① 烈焰順風蔓延與燒毀木橋/木台 → ② 雲霧順風漂移 → ③ 液體往低處傾瀉 → ④ 蝕毒傷害與冰融。按 [P] 可提前預演！",
		"4. [color=#ff7a7a][b]Beat 4 敵勢結算[/b][/color]：依 #1→#2 順序執行未失效意圖（狙擊手為直線射線，推位改道／插鐵楔擋槍／推敵借刀皆適用！）。",
		"5. [color=#ff72aa][b]增援裂隙 (Spawn Portals)[/b][/color]：紅色裂隙代表下輪現身的敵軍！推敵／站人／釘鐵楔可 [b]堵門鎮壓[/b]（延遲 1 輪＋壓傷 1＋回饋 +1 靈能），燒斷裂隙木橋更可讓增援直接墜淵秒殺！",
		"",
		"[color=#99e6ff][b]■ 3D 高度、氣候與動能法則[/b][/color]",
		"• [b]三大氣候[/b]：溫帶（冰維持 3 脈衝）／ [color=#5ceeff]凜冬[/color]（冰面永不融化、火短命）／ [color=#ff9944]燥熱[/color]（烈焰燃料 +1、冰僅維持 1 脈衝）。",
		"• [b]上坡成本[/b]：由高度 1 爬上 ▲2 高台需額外消耗 +1 移動力；高台遠程/投擲技能獲得 [b]+1 射程[/b]。",
		"• [b]高度撞擊[/b]：將低地敵人推向 ▲2 高台側面觸發「撞高台」傷；從 ▲2 推落低地觸發 [b]高台墜撞[/b]（若目標易碎再引爆 +2 穿甲！）。",
		"• [b]輕型 vs 重型[/b]：輕型受力 1 即移動；重型免疫力量 1 普通推擊，但 [b]冰面／覆油／磁軌牽引／增幅推擊(力2)[/b] 皆可推動重型！",
	])


static func _codex_sequences_relics_text() -> String:
	var lines: PackedStringArray = [
		"[color=#ffe45c][b]■ 序列晉升 (遠征每克復一關晉升 1 階，解鎖新法則)[/b][/color]",
		"• [b]序列 9[/b]：基礎四動詞（熱／霜／雷／蝕）＋ 推擊 ＋ 免費準備觸媒 [C] ＋ 靈步 [F]。",
		"• [b]序列 8[/b]：解鎖 [color=#ffe45c][b][Shift] 靈能增幅[/b][/color]（耗 1 靈強化全技能範圍、導電 6 格延伸、推力或連擊）。",
		"• [b]序列 7[/b]：解鎖 [color=#ffe45c][b][T] 延時符 (Overwatch)[/b][/color]（耗 1 靈、不佔主行動、駐留 2 輪！攔截衝鋒、驅離 AI 走位、或埋在增援裂隙上伏擊）。",
		"• [b]序列 6[/b]：解鎖 [color=#d68aff][b][L] 物質轉律[/b][/color]（每輪 1 次免主行動耗 1 靈，於英雄 4 格內改寫材質：導電牆／易碎破壁／血肉鍍金磁吸！）。",
		"",
		"[color=#ffe45c][b]■ 六件雙刃封印物 (善用代價可化詛咒為武器)[/b][/color]",
	]
	for rid: String in EWTypes.RELICS.keys():
		var rdef: Dictionary = EWTypes.RELICS[rid]
		lines.append(
			"• [color=#ffd27a][b]%s[/b][/color]\n   [color=#66e699]✦ 權能[/color]：%s　｜　[color=#ff8066]⚠ 代價[/color]：%s" % [
				String(rdef["name"]), String(rdef["blessing"]), String(rdef["curse"])
			]
		)
	return "\n".join(lines)
