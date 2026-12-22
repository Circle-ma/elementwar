class_name TutorialUI
extends RefCounted

## ELEMENT WARS v5 - Artisan Onboarding, Title Screen & Illuminated Rules Codex
## Zero raw OS emojis; pairs Cinzel + Noto Serif TC + Noto Sans TC with brass 9-slice craft.

signal start_lesson_requested(lesson_id: String)
signal start_expedition_requested()
signal open_puzzles_requested()
signal restart_lesson_requested()
signal next_lesson_requested()
signal exit_tutorial_requested()
signal freeplay_requested()
signal welcome_dismissed()
signal quit_requested()

var coach_panel: PanelContainer
var lbl_coach_title: Label
var lbl_coach_dots: Label
var lbl_coach_instruction: Label
var lbl_coach_why: Label
var lbl_coach_stuck: Label
var btn_coach_next: Button

var welcome_backdrop: ColorRect
var welcome_overlay: PanelContainer
var btn_welcome_quit: Button
var welcome_subtitle_lbl: Label
var welcome_feature_pills: Array[Dictionary] = []
var welcome_entry_cards: Array[Button] = []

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
var codex_body_frame: PanelContainer
var codex_body: RichTextLabel
var active_codex_tab: int = 0


func build_into(overlay_root: Control, coach_slot: Control) -> void:
	_build_coach_panel(coach_slot)
	_build_welcome_overlay(overlay_root)
	_build_lesson_picker(overlay_root)
	_build_complete_overlay(overlay_root)
	_build_codex_overlay(overlay_root)


static func _hbox(parent: Node, sep: int = -1, align: BoxContainer.AlignmentMode = BoxContainer.ALIGNMENT_BEGIN) -> HBoxContainer:
	var h := HBoxContainer.new()
	if sep >= 0:
		h.add_theme_constant_override("separation", sep)
	if align != BoxContainer.ALIGNMENT_BEGIN:
		h.alignment = align
	parent.add_child(h)
	return h


static func _add_lbl(
	parent: Node, text: String = "", font_sz: int = 0, color_token: String = "",
	wrap: bool = false, clip: bool = false, variation: StringName = &"",
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, font_override: Font = null
) -> Label:
	var lb := EWTheme.make_label(text, font_sz, color_token, "", wrap, clip)
	if variation != &"":
		lb.theme_type_variation = variation
	if font_override != null:
		lb.add_theme_font_override("font", font_override)
	if align != HORIZONTAL_ALIGNMENT_LEFT:
		lb.horizontal_alignment = align
	parent.add_child(lb)
	return lb


static func _add_btn(
	parent: Node, text: String, on_press: Callable, tip: String = "",
	color_token: String = "", expand_h: bool = false, icon_name: String = ""
) -> Button:
	var b := EWTheme.make_button(text, on_press, tip, color_token, &"", EWTheme.FONT_SMALL, expand_h)
	if icon_name != "":
		EWUICraft.apply_btn_icon(b, icon_name, 13, color_token if color_token != "" else "text")
	parent.add_child(b)
	return b


# ==============================================================================
# 1. DOCKED NON-BLOCKING COACH PANEL (Above Board, Never Covers Any Tile)
# ==============================================================================

func _build_coach_panel(parent: Control) -> void:
	coach_panel = PanelContainer.new()
	coach_panel.visible = false
	coach_panel.clip_contents = true
	coach_panel.theme_type_variation = &"PanelCoach"
	parent.add_child(coach_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	coach_panel.add_child(v)

	var hdr := _hbox(v, 6)
	hdr.add_child(EWTheme.bind_color(EWUICraft.make_icon_rect("academy", 14.0), "gold", "modulate"))
	lbl_coach_title = _add_lbl(hdr, "", EWTheme.FONT_BODY, "gold", false, true, &"", HORIZONTAL_ALIGNMENT_LEFT, EWTheme.create_serif_font())
	lbl_coach_dots = _add_lbl(hdr, "", EWTheme.FONT_CAPTION, "sky", false, false, &"", HORIZONTAL_ALIGNMENT_LEFT, EWTheme.create_bold_font())
	_add_btn(hdr, "目錄", func() -> void: show_lesson_picker(EWStorage.load_tutorial_progress()), "", "", false, "codex")
	_add_btn(hdr, "重置", func() -> void: restart_lesson_requested.emit(), "重置本課進度", "", false, "restart")
	btn_coach_next = _add_btn(hdr, "跳過 →", func() -> void: next_lesson_requested.emit(), "跳過本課前往下一課")
	_add_btn(hdr, "退出", func() -> void: exit_tutorial_requested.emit(), "退出新手教學")

	lbl_coach_instruction = _add_lbl(v, "", EWTheme.FONT_BODY, "text", true, false, &"", HORIZONTAL_ALIGNMENT_LEFT, EWTheme.create_bold_font())
	lbl_coach_why = _add_lbl(v, "", EWTheme.FONT_CAPTION, "sky", true)
	lbl_coach_stuck = _add_lbl(v, "", EWTheme.FONT_SMALL, "amber", true)
	lbl_coach_stuck.visible = false


func update_coach(
	lesson_id: String, step_idx: int, steps: Array[Dictionary],
	completed: bool, stuck: bool, stuck_hint: String
) -> void:
	var meta := EWTutorial.get_lesson_meta(lesson_id)
	lbl_coach_title.text = String(meta["title"])
	var total := steps.size()
	var dots := ""
	for i in range(total):
		dots += "● " if i < step_idx else ("◉ " if i == step_idx and not completed else "○ ")
	lbl_coach_dots.text = "%s (%d/%d)" % [dots.strip_edges(), mini(step_idx + (0 if completed else 1), total), total]
	btn_coach_next.visible = EWTutorial.get_next_lesson_id(lesson_id) != ""

	if completed:
		lbl_coach_instruction.text = "本課目標已達成"
		lbl_coach_why.text = String(meta["summary"])
		lbl_coach_stuck.visible = false
	elif step_idx >= 0 and step_idx < total:
		var st: Dictionary = steps[step_idx]
		lbl_coach_instruction.text = "步驟 %d/%d：%s" % [step_idx + 1, total, String(st["instruction"])]
		lbl_coach_why.text = "機制原理：%s" % String(st["why"])
		lbl_coach_stuck.visible = stuck
		lbl_coach_stuck.text = stuck_hint


# ==============================================================================
# 2. FIRST-LAUNCH TITLE SCREEN (Sunlit Diorama Stage + Engraved Brass Crest)
# ==============================================================================

func _build_welcome_overlay(parent: Control) -> void:
	var m := EWTheme.create_modal(parent, Vector2(848, 490), &"PanelModal", EWTheme.COLOR_BACKDROP_WELCOME, true)
	welcome_backdrop = m["backdrop"]
	welcome_overlay = m["panel"]
	var v: VBoxContainer = m["body"]
	v.add_theme_constant_override("separation", 10)

	# Title Crest Block (Cinzel Bold Display + Noble Serif Subtitle + Brass Ornament)
	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 3)
	v.add_child(title_box)

	var top_tag_c := CenterContainer.new()
	title_box.add_child(top_tag_c)
	top_tag_c.add_child(EWUICraft.make_badge_pill(
		"ZERO-RNG TACTICAL DIORAMA · VERSION 5",
		Color(0.11, 0.16, 0.25, 0.94), Color(0.84, 0.67, 0.34, 0.90), Color(0.98, 0.87, 0.52), 10
	))

	var lbl_main := _add_lbl(
		title_box, "ELEMENT WARS", EWTheme.FONT_DISPLAY, "text", false, false,
		&"", HORIZONTAL_ALIGNMENT_CENTER, EWTheme.create_display_font()
	)
	lbl_main.add_theme_color_override("font_shadow_color", Color(0.76, 0.56, 0.18, 0.28))
	lbl_main.add_theme_constant_override("shadow_offset_y", 2)

	welcome_subtitle_lbl = _add_lbl(
		title_box, "萬 物 律 動", 20, "gold", false, false,
		&"", HORIZONTAL_ALIGNMENT_CENTER, EWTheme.create_serif_font()
	)
	welcome_subtitle_lbl.add_theme_constant_override("shadow_offset_y", 1)

	title_box.add_child(EWUICraft.make_ornament_divider(16.0, 0.95))

	# Compact feature pills row (live theme-bound tokens!)
	var pills := _hbox(v, 8, BoxContainer.ALIGNMENT_CENTER)
	welcome_feature_pills.clear()
	var tag_specs: Array[Array] = [
		["零隨機確定性", "cyan"],
		["水油 2×3 對稱相變", "fire"],
		["四拍裂隙伏擊", "danger"],
		["雙刃封印與序列晉升", "purple"],
	]
	for ts: Array in tag_specs:
		var tok := String(ts[1])
		var pill := EWUICraft.make_badge_pill(String(ts[0]), Color.TRANSPARENT, Color.TRANSPARENT, Color.WHITE, 10)
		pills.add_child(pill)
		welcome_feature_pills.append({"pill": pill, "label": pill.get_child(0) as Label, "token": tok})

	# 3 Artisan Entryway Plaques
	var cards := _hbox(v, 14)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	welcome_entry_cards.clear()

	var c1 := EWUICraft.build_entry_card(
		"academy", "推薦 · 5 分鐘精通", "新手實戰學院",
		["6 堂互動微戰役", "金色聚光燈全程引導", "隨時免費悔棋或跳課"],
		"進入學院 →", Color(0.76, 0.52, 0.08), true,
		func() -> void:
			hide_welcome()
			start_lesson_requested.emit("tut_01_basics")
	)
	EWMainHUD.attach_tactile_motion(c1, 1.022, 0.98)
	cards.add_child(c1)
	welcome_entry_cards.append(c1)

	var c2 := EWUICraft.build_entry_card(
		"blades", "完整戰役體驗", "四關遠征戰役",
		["序列 9 → 6 權能晉升", "雙刃封印物構築小隊", "挑戰首領深淵磁爐王"],
		"開啟遠征 →", Color(0.06, 0.42, 0.60), false,
		func() -> void:
			hide_welcome()
			start_expedition_requested.emit()
	)
	EWMainHUD.attach_tactile_motion(c2, 1.022, 0.98)
	cards.add_child(c2)
	welcome_entry_cards.append(c2)

	var c3 := EWUICraft.build_entry_card(
		"star_crest", "解謎與沙盒", "湧現試煉實驗室",
		["6 個招牌連鎖解謎關", "按 [F2] 開啟沙盒編輯", "自由設計地形與調參"],
		"前往試煉 →", Color(0.10, 0.48, 0.26), false,
		func() -> void:
			hide_welcome()
			open_puzzles_requested.emit()
	)
	EWMainHUD.attach_tactile_motion(c3, 1.022, 0.98)
	cards.add_child(c3)
	welcome_entry_cards.append(c3)
	_sync_welcome_theme()

	v.add_child(HSeparator.new())
	var foot := _hbox(v, 8)
	foot.add_child(EWUICraft.make_keycap("H", 9))
	_add_lbl(foot, "圖鑑", EWTheme.FONT_MICRO, "muted")
	foot.add_child(EWUICraft.make_keycap("Z", 9))
	_add_lbl(foot, "悔棋", EWTheme.FONT_MICRO, "muted")
	foot.add_child(EWUICraft.make_keycap("Esc", 9))
	var sp_lbl := _add_lbl(foot, "設定", EWTheme.FONT_MICRO, "muted", false, true)
	sp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_add_btn(foot, "自由演練第一關 (序9)", func() -> void:
		hide_welcome()
		welcome_dismissed.emit()
	)
	btn_welcome_quit = _add_btn(foot, EWLocale.t("btn_quit_game"), func() -> void:
		quit_requested.emit(), EWLocale.t("tip_quit"), "danger", false, "close"
	)
	btn_welcome_quit.name = "BtnWelcomeQuit"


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
	var m := EWTheme.create_modal(parent, Vector2(820, 490), &"PanelModal", EWTheme.COLOR_BACKDROP, false)
	picker_backdrop = m["backdrop"]
	var v: VBoxContainer = m["body"]

	var hdr := _hbox(v, 8)
	hdr.add_child(EWTheme.bind_color(EWUICraft.make_icon_rect("academy", 18.0), "gold", "modulate"))
	_add_lbl(hdr, "新手實戰學院 · 課程目錄", 0, "gold", false, true, &"LabelSubheading")
	picker_progress_lbl = _add_lbl(hdr, "", EWTheme.FONT_SMALL, "success", false, false, &"", HORIZONTAL_ALIGNMENT_LEFT, EWTheme.create_bold_font())
	v.add_child(EWUICraft.make_ornament_divider(10.0, 0.80))

	picker_grid = GridContainer.new()
	picker_grid.columns = 2
	picker_grid.add_theme_constant_override("h_separation", 10)
	picker_grid.add_theme_constant_override("v_separation", 10)
	picker_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(picker_grid)

	var foot := _hbox(v, -1, BoxContainer.ALIGNMENT_END)
	_add_btn(foot, "關閉 (Esc)", hide_lesson_picker, "", "", false, "close")


func show_lesson_picker(completed_map: Dictionary) -> void:
	EWMainHUD.clear_container(picker_grid)
	var list := EWTutorial.get_lesson_list()
	var done_count := 0
	for m in list:
		var lid: String = String(m["id"])
		var is_done := bool(completed_map.get(lid, false))
		if is_done:
			done_count += 1
		var status_str := "已通關" if is_done else ("約 " + String(m["est_time"]))
		var tag_str := " · ".join(PackedStringArray(m["tags"]))
		var btn := _add_btn(
			picker_grid, "%s  [%s]\n%s\n標籤：%s" % [String(m["title"]), status_str, String(m["subtitle"]), tag_str],
			func() -> void:
				hide_lesson_picker()
				start_lesson_requested.emit(lid),
			"", "success" if is_done else "text", true, "check" if is_done else "play"
		)
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	var m := EWTheme.create_modal(parent, Vector2(560, 265), &"PanelModalSuccess", EWTheme.COLOR_BACKDROP_LIGHT, false)
	complete_backdrop = m["backdrop"]
	var v: VBoxContainer = m["body"]
	v.add_theme_constant_override("separation", 12)

	var ic_c := CenterContainer.new()
	v.add_child(ic_c)
	ic_c.add_child(EWTheme.bind_color(EWUICraft.make_icon_rect("crown", 28.0), "gold", "modulate"))
	lbl_complete_title = _add_lbl(v, "", 0, "", false, false, &"LabelHeading", HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(EWUICraft.make_ornament_divider(10.0, 0.85))
	lbl_complete_desc = _add_lbl(v, "", EWTheme.FONT_BODY, "text", true, false, &"", HORIZONTAL_ALIGNMENT_CENTER)
	lbl_complete_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var btns := _hbox(v, 10, BoxContainer.ALIGNMENT_CENTER)
	btn_complete_primary = EWTheme.make_button("", func() -> void:
		hide_complete()
		if _complete_is_final:
			start_expedition_requested.emit()
		else:
			next_lesson_requested.emit(),
		"", "", &"ButtonEndTurn", EWTheme.FONT_SMALL
	)
	btns.add_child(btn_complete_primary)
	btn_complete_secondary = _add_btn(btns, "", func() -> void:
		hide_complete()
		if _complete_is_final:
			open_puzzles_requested.emit()
		else:
			freeplay_requested.emit()
	)
	_add_btn(btns, "課程目錄", func() -> void:
		hide_complete()
		show_lesson_picker(EWStorage.load_tutorial_progress()), "", "", false, "codex"
	)


func show_complete(lesson_id: String) -> void:
	var meta := EWTutorial.get_lesson_meta(lesson_id)
	var next_id := EWTutorial.get_next_lesson_id(lesson_id)
	_complete_is_final = (next_id == "")
	if _complete_is_final:
		lbl_complete_title.text = "新手學院全課畢業"
		btn_complete_primary.text = "立即開啟四關遠征 →"
		btn_complete_secondary.text = "挑戰湧現試煉"
	else:
		lbl_complete_title.text = "%s · 通關" % String(meta["title"])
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
# 5. [H] ILLUMINATED 4-TAB RULES CODEX (Always Available)
# ==============================================================================

func _build_codex_overlay(parent: Control) -> void:
	var m := EWTheme.create_modal(parent, Vector2(860, 576), &"PanelModalInfo", EWTheme.COLOR_BACKDROP, false)
	codex_backdrop = m["backdrop"]
	var v: VBoxContainer = m["body"]
	v.add_theme_constant_override("separation", 10)

	var hdr := _hbox(v, 8)
	hdr.add_child(EWTheme.bind_color(EWUICraft.make_icon_rect("codex", 20.0), "gold", "modulate"))
	_add_lbl(hdr, "隨身規則圖鑑", 0, "gold", false, true, &"LabelSubheading")
	var tag := EWUICraft.make_keycap("H", 10)
	hdr.add_child(tag)
	_add_btn(hdr, "關閉 (Esc)", hide_codex, "", "", false, "close")
	v.add_child(EWUICraft.make_ornament_divider(10.0, 0.85))

	var tabs := _hbox(v, 8)
	var tab_names: Array[String] = [
		"Ⅰ  操作與快捷鍵", "Ⅱ  水油 2×3 物質反應", "Ⅲ  四拍律動與動能", "Ⅳ  序列權能與封印物",
	]
	codex_tab_btns.clear()
	for i in range(tab_names.size()):
		var idx := i
		var tb := EWTheme.make_button(tab_names[i], func() -> void: select_codex_tab(idx), "", "", &"", EWTheme.FONT_CAPTION, true)
		tb.add_theme_font_override("font", EWTheme.create_bold_font())
		tabs.add_child(tb)
		codex_tab_btns.append(tb)

	codex_body_frame = PanelContainer.new()
	codex_body_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(codex_body_frame)

	codex_body = RichTextLabel.new()
	codex_body.bbcode_enabled = true
	codex_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	codex_body.add_theme_font_size_override("normal_font_size", EWTheme.FONT_SMALL)
	codex_body.add_theme_font_size_override("bold_font_size", EWTheme.FONT_SMALL)
	codex_body.add_theme_font_override("bold_font", EWTheme.create_bold_font())
	codex_body.add_theme_constant_override("line_separation", 6)
	codex_body_frame.add_child(codex_body)
	_sync_codex_theme()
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


func _sync_welcome_theme() -> void:
	var dark := EWTheme.active_mode == EWTheme.Mode.BLUEPRINT_DARK
	if welcome_subtitle_lbl != null:
		welcome_subtitle_lbl.add_theme_color_override(
			"font_shadow_color", Color(0.02, 0.04, 0.08, 0.55) if dark else Color(0.95, 0.80, 0.42, 0.45)
		)
	for entry: Dictionary in welcome_feature_pills:
		var tok := String(entry["token"])
		var c := EWTheme.col(tok)
		var pill: PanelContainer = entry["pill"] as PanelContainer
		var lbl: Label = entry["label"] as Label
		if pill != null:
			pill.add_theme_stylebox_override("panel", EWTheme.make_box(
				Color(c.r, c.g, c.b, 0.16 if dark else 0.10), Color(c.r, c.g, c.b, 0.62 if dark else 0.48), 1, 5, 2, 7
			))
		if lbl != null:
			lbl.add_theme_color_override("font_color", c)
	for card in welcome_entry_cards:
		EWUICraft.refresh_entry_card_theme(card)


func _sync_codex_theme() -> void:
	if codex_body_frame != null:
		var dark := EWTheme.active_mode == EWTheme.Mode.BLUEPRINT_DARK
		codex_body_frame.add_theme_stylebox_override("panel", EWTheme.make_box(
			Color(0.08, 0.10, 0.15, 0.68) if dark else Color(0.995, 0.985, 0.958, 0.88),
			Color(0.76, 0.60, 0.30, 0.48), 1, 8, 12, 16
		))


func refresh_theme() -> void:
	_sync_welcome_theme()
	_sync_codex_theme()
	if codex_body != null:
		select_codex_tab(active_codex_tab)


func select_codex_tab(tab_idx: int) -> void:
	active_codex_tab = clampi(tab_idx, 0, 3)
	for i in range(codex_tab_btns.size()):
		if i == active_codex_tab:
			codex_tab_btns[i].theme_type_variation = &"ButtonTabActive"
		else:
			codex_tab_btns[i].theme_type_variation = &""
	match active_codex_tab:
		0: codex_body.text = _codex_controls_text()
		1: codex_body.text = _codex_matter_text()
		2: codex_body.text = _codex_beats_text()
		3: codex_body.text = _codex_sequences_relics_text()


static func _codex_controls_text() -> String:
	var g := EWTheme.hex("gold")
	var ok := EWTheme.hex("success")
	return "\n".join([
		"[color=%s][b]◆ 滑鼠直覺操作[/b][/color]" % g,
		"• [b]懸停任意格[/b]：右側即時檢視四層物質，選定技能時更會顯示 [color=%s]100%% 確定性未來預演[/color]（零隨機）。" % ok,
		"• [b]按住左鍵拖曳選向 (Drag-to-Aim)[/b]：使用方向技（御風推／淨水瓶／火油瓶／磁軌牽引等）時，在目標格按住拖曳即可調整方向並放開施放。",
		"• [b]右鍵短按[/b]：隨時取消目前技能模式；拖曳或按 [b][Tab][/b]／滾輪旋轉方向。",
		"• [b]3D 運鏡控制[/b]：右鍵／中鍵／[b][Alt]+左鍵[/b] 拖曳平滑旋轉與俯仰，[b][Shift]+拖曳[/b] 平移鏡頭，滾輪／觸控板縮放（0.62×–1.32×），[b][Home][/b] 復位。",
		"",
		"[color=%s][b]◆ 完整快捷鍵一覽[/b][/color]" % g,
		"• [b][1] / [2] / [3][/b]：切換卡爾（雷鑄士）／維拉（霜蝕師）／索爾（焚風者）",
		"• [b][M][/b]：移動（每輪 1 次）　　[b][F][/b]：靈步（耗 1 靈能額外微調 1 格）",
		"• [b][Q] / [W][/b]：英雄專屬雙主技　　[b][E][/b]：通用近身推擊　　[b][C][/b]：速投觸媒（免主行動、耗 1 靈能、每英雄每輪限 1 次）",
		"• [b][Shift][/b]：序列 8 靈能增幅 (+1 靈)　　[b][T][/b]：序列 7 延時符 (1靈·免動·僅埋空地/裂隙)　　[b][L][/b]：序列 6 轉律 (1靈·4格免動)",
		"• [b][P][/b]：切換 Beat 3 世界脈搏預覽（查看風吹霧、火蔓延與液體下流軌跡）",
		"• [b][Z][/b]：免費悔棋一步　　[b][R][/b]：重置本回合　　[b][Space][/b]：結束回合 → 世界脈搏 → 敵勢結算",
		"• [b][V][/b]：切換 3D 立體紙雕 / 2D 戰術藍圖　　[b][H][/b]：規則圖鑑　　[b][F11][/b]：全螢幕　　[b][F2][/b]：開發者沙盒",
	])


static func _codex_matter_text() -> String:
	var cy := EWTheme.hex("cyan")
	var fi := EWTheme.hex("fire")
	var da := EWTheme.hex("danger")
	var g := EWTheme.hex("gold")
	return "\n".join([
		"[color=%s][b]◆ 水系循環 (WATER · 液/固/氣)[/b][/color]" % cy,
		"• [b]積水 (液)[/b]：導電、令踏入者沾染 [color=%s]WET 潮濕[/color]；遇 [b]熱[/b] → 瞬沸為 [b]水霧[/b]；遇 [b]霜[/b] → 凍為 [b]冰面[/b]（可封存雷/蝕印）。" % cy,
		"• [b]冰面 (固)[/b]：滑面、易碎；空地推擊射出 [b]2 格碎晶波[/b]（封存雷印於末端過載）；對站立在 [b]冰面[/b] 上的單位施 [b]霜[/b] 直接凍結為活體冰雕。",
		"• [b]水霧 (氣)[/b]：遮蔽遠程狙擊視線 (LOS)、導電、可攜帶雷/蝕印；遇 [b]霜[/b] → 凝結降下 [b]雷雨/毒雨[/b]；遇炭煙會將其 [color=%s]潤濕壓制[/color]。" % cy,
		"",
		"[color=%s][b]◆ 油系循環 (OIL · 液/固/氣)[/b][/color]" % fi,
		"• [b]油面 (液)[/b]：可燃、滑面、沾染 [color=%s]OILED 覆油[/color]；遇 [b]熱[/b] → 烈焰（每輪冒 [b]炭煙[/b]）；遇 [b]霜[/b] → 黏滯 [b]凝脂[/b]（煞停滑行）。" % fi,
		"• [b]炭煙 (氣)[/b]：遮蔽視線且 [color=%s][b]高度易爆！[/b][/color] 遭遇主動 [b]熱[/b] 或 [b]雷[/b] 立刻引爆 [b]4 格炭煙閃爆[/b]（全網 2 穿甲傷、爆心易碎、外圍【力2震飛】連重甲也移位）。" % da,
		"",
		"[color=%s][b]◆ 單槽沾染規則 (WET 與 OILED 互斥覆寫)[/b][/color]" % g,
		"• [b]WET 潮濕 / 站立冰面[/b]：潮濕導電；遇 [b]霜[/b] 凍成 [b]活體冰雕 (FROZEN)[/b]（受任意傷害或撞擊立刻碎冰爆 [b]+2 穿甲[/b]）；潮濕遇 [b]熱[/b] 蒸乾起水霧。",
		"• [b]易碎 (BRITTLE) 與道具引爆[/b]：易碎目標受任意 [b]動能撞擊[/b] 即引爆 [b]+2 穿甲碎甲爆發[/b]；火油桶受火直擊立刻爆燃潑油，蓄水缸／冰塊被炸毀完整釋放載體。",
		"• [b]OILED 覆油[/b]：被推 [b]無視重型且額外滑行 +1 格[/b]；遇 [b]熱[/b] → [b]油火爆燃 (2 穿甲＋冒煙)[/b]；遇 [b]霜[/b] → [b]凝脂定身 (ROOTED)[/b]。",
		"• [b]雷 (SPARK)[/b]：首雷 0 傷蓄能 4 格導電網並斷蓄力、磁化金屬；對已帶電網觸發 [b]定向過載[/b]（2 穿甲，爆心暈眩、周圍震飛 1 格）。",
		"• [b]蝕 (BLIGHT)[/b]：剝甲 -1、賦予易碎並疊加 1~2 層蝕毒（每層 Beat 3 穿甲 -1、Beat 4 攻推各 -1，疊滿 2 層回饋 +1 靈能）。",
	])


static func _codex_beats_text() -> String:
	var g := EWTheme.hex("gold")
	var da := EWTheme.hex("danger")
	var cy := EWTheme.hex("cyan")
	var rf := EWTheme.hex("rift")
	var sk := EWTheme.hex("sky")
	var am := EWTheme.hex("amber")
	return "\n".join([
		"[color=%s][b]◆ 嚴格四拍律動 (每回合固定順序)[/b][/color]" % g,
		"1. [color=%s][b]Beat 1 敵勢鎖定[/b][/color]：敵人先移動（霜寒單位移動 -2），接著鎖定攻擊座標並顯示 #1 #2 編號紅線。" % da,
		"2. [color=%s][b]Beat 2 我方介入[/b][/color]：英雄自由移動、施技、推敵改道、遮擋視線或埋設延時符（全程可按 [Z] 悔棋）。" % g,
		"3. [color=%s][b]Beat 3 世界脈搏（早於敵人出手）[/b][/color]：依序結算 ① 烈焰順風蔓延與燒毀木橋 → ② 雲霧順風漂移 → ③ 液體往低處傾瀉 → ④ 蝕毒與冰融。按 [P] 可提前預演！" % cy,
		"4. [color=%s][b]Beat 4 敵勢結算[/b][/color]：依 #1→#2 順序執行未失效意圖（狙擊手為直線射線，推位改道／插鐵楔擋槍／推敵借刀皆適用）。" % da,
		"5. [color=%s][b]增援裂隙 (Spawn Portals)[/b][/color]：紅色裂隙代表下輪現身敵軍！肉身站位／推敵可 [b]堵門鎮壓[/b]（延遲 1 輪＋壓傷 1＋回饋 +1 靈能）；燒斷木橋可讓增援直接墜淵秒殺！" % rf,
		"",
		"[color=%s][b]◆ 3D 高度、三大活態氣候與動能法則[/b][/color]" % sk,
		"• [b]三大氣候[/b]：溫帶（標準）／ [color=%s]凜冬[/color]（永冰、火短命、靜止積水結冰）／ [color=%s]燥熱[/color]（火燃料 +1、冰 1 脈衝融化、積水蒸發為水霧）。" % [cy, am],
		"• [b]上坡成本[/b]：由高度 1 爬上 ▲2 高台需額外消耗 +1 移動力；高台遠程/投擲技能獲得 [b]+1 射程[/b]。",
		"• [b]高度撞擊[/b]：低地敵人推向高台側面觸發「撞高台」；從高台推落觸發 [b]高台墜撞 (1 穿甲)[/b]（易碎再爆 +2 穿甲）。",
		"• [b]輕型 vs 重型[/b]：輕型受力 1 即移動；重型免疫力量 1 普通推擊，但 [b]冰面／覆油／磁軌牽引／增幅推擊(力2)[/b] 皆可推動重型。",
	])


static func _codex_sequences_relics_text() -> String:
	var g := EWTheme.hex("gold")
	var pu := EWTheme.hex("purple")
	var ok := EWTheme.hex("success")
	var da := EWTheme.hex("danger")
	var lines: PackedStringArray = [
		"[color=%s][b]◆ 序列晉升 (遠征每克復一關晉升 1 階，解鎖新法則)[/b][/color]" % g,
		"• [b]序列 9[/b]：基礎四動詞（熱／霜／雷／蝕）＋ 推擊 ＋ [color=%s][b]1 靈能速投觸媒 [C][/b][/color] ＋ 靈步 [F]。" % g,
		"• [b]序列 8[/b]：解鎖 [color=%s][b][Shift] 靈能增幅[/b][/color]（耗 1 靈強化全技能範圍、導電 6 格延伸、推力或濺射）。" % g,
		"• [b]序列 7[/b]：解鎖 [color=%s][b][T] 延時符 (Overwatch)[/b][/color]（耗 1 靈免動、駐留 2 輪，僅可埋於空地或增援裂隙）。" % g,
		"• [b]序列 6[/b]：解鎖 [color=%s][b][L] 物質轉律[/b][/color]（每輪 1 次免動耗 1 靈，4 格內改寫材質：導電牆／易碎破壁／血肉鍍金）。" % pu,
		"• [b]戰間抉擇[/b]：收容雙刃封印物恢復 [color=%s]+2 HP[/color]；放棄並休整淨化恢復 [color=%s]+3 HP & 下關起手 +1 靈能[/color]。" % [ok, ok],
		"",
		"[color=%s][b]◆ 六件雙刃封印物 (善用代價可化詛咒為武器)[/b][/color]" % g,
	]
	for rid: String in EWTypes.RELICS.keys():
		var rdef: Dictionary = EWTypes.RELICS[rid]
		lines.append(
			"• [color=%s][b]%s[/b][/color]\n   [color=%s]權能[/color]：%s　｜　[color=%s]代價[/color]：%s" % [
				g, String(rdef["name"]), ok, String(rdef["blessing"]), da, String(rdef["curse"])
			]
		)
	return "\n".join(lines)
