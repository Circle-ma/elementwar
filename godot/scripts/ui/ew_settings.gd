class_name EWSettings
extends RefCounted

## ELEMENT WARS v5 - Persisted User Display, UI Scale, Audio & Gameplay Preferences
## Delegates all ConfigFile I/O to EWStorage and builds its live modal from declarative helpers.

signal settings_changed()
signal return_to_title_requested()
signal quit_requested()

const SETTINGS_PATH := "user://ew_settings.cfg"

const CONFIG_SCHEMA: Dictionary = {
	"fullscreen": ["display", "fullscreen", false],
	"stretch_aspect": ["display", "stretch_aspect", "expand"],
	"ui_scale": ["display", "ui_scale", 1.0],
	"board_skin": ["display", "board_skin", "diorama_3d"],
	"post_fx_dof": ["display", "post_fx_dof", true],
	"camera_parallax": ["display", "camera_parallax", true],
	"audio_muted": ["audio", "muted", false],
	"audio_volume": ["audio", "volume", 0.75],
	"anim_speed": ["gameplay", "anim_speed", 1.0],
	"screen_shake": ["gameplay", "screen_shake", true],
	"locale": ["gameplay", "locale", "zh_TW"],
}

const ASPECT_OPTIONS: Array[Dictionary] = [
	{"id": "expand", "label": "自適應全屏 (推薦 · 無黑邊)"},
	{"id": "keep", "label": "鎖定 16:9 比例 (等比黑邊)"},
]

const UI_SCALE_OPTIONS: Array[Dictionary] = [
	{"value": 0.9, "label": "90% (緊湊)"},
	{"value": 1.0, "label": "100% (標準)"},
	{"value": 1.1, "label": "110% (舒適)"},
	{"value": 1.2, "label": "120% (大字體)"},
]

const ANIM_SPEED_OPTIONS: Array[Dictionary] = [
	{"value": 1.0, "label": "1.0× (標準節奏)"},
	{"value": 1.6, "label": "1.6× (流暢加速)"},
	{"value": 3.5, "label": "3.5× (極速結算)"},
]

const SKIN_OPTIONS: Array[Dictionary] = [
	{"id": "diorama_3d", "label": "3D 日光立體紙雕劇場 [V]"},
	{"id": "schematic_2d", "label": "2D 戰術藍圖視圖 [V]"},
]

var fullscreen: bool = false
var stretch_aspect: String = "expand"
var ui_scale: float = 1.0
var audio_muted: bool = false
var audio_volume: float = 0.75
var anim_speed: float = 1.0
var screen_shake: bool = true
var locale: String = "zh_TW"
var board_skin: String = "diorama_3d"
var post_fx_dof: bool = true
var camera_parallax: bool = true

var backdrop: ColorRect
var panel: PanelContainer
var quit_backdrop: ColorRect
var quit_panel: PanelContainer
var btn_return_title: Button
var btn_quit_game: Button
var _lbl_quit_title: Label
var _lbl_quit_body: Label
var _btn_quit_cancel: Button
var _btn_quit_confirm: Button
var _chk_fullscreen: CheckButton
var _opt_aspect: OptionButton
var _opt_scale: OptionButton
var _opt_locale: OptionButton
var _opt_skin: OptionButton
var _chk_dof: CheckButton
var _chk_parallax: CheckButton
var _chk_mute: CheckButton
var _slider_vol: HSlider
var _lbl_vol_val: Label
var _opt_speed: OptionButton
var _chk_shake: CheckButton
var _syncing: bool = false


func load_from_disk(path: String = SETTINGS_PATH) -> void:
	var vals := EWStorage.load_config_dict(path, CONFIG_SCHEMA)
	fullscreen = bool(vals["fullscreen"])
	var asp := String(vals["stretch_aspect"])
	stretch_aspect = asp if asp in ["expand", "keep"] else "expand"
	ui_scale = clampf(float(vals["ui_scale"]), 0.85, 1.25)
	audio_muted = bool(vals["audio_muted"])
	audio_volume = clampf(float(vals["audio_volume"]), 0.0, 1.0)
	anim_speed = clampf(float(vals["anim_speed"]), 0.5, 5.0)
	screen_shake = bool(vals["screen_shake"])
	var loc := String(vals["locale"])
	locale = loc if loc in EWLocale.SUPPORTED_LOCALES else "zh_TW"
	var sk := String(vals["board_skin"])
	board_skin = sk if sk in ["diorama_3d", "schematic_2d"] else "diorama_3d"
	post_fx_dof = bool(vals["post_fx_dof"])
	camera_parallax = bool(vals["camera_parallax"])


func save_to_disk(path: String = SETTINGS_PATH, allow_headless: bool = false) -> void:
	EWStorage.save_config_dict(path, CONFIG_SCHEMA, {
		"fullscreen": fullscreen,
		"stretch_aspect": stretch_aspect,
		"ui_scale": ui_scale,
		"board_skin": board_skin,
		"post_fx_dof": post_fx_dof,
		"camera_parallax": camera_parallax,
		"audio_muted": audio_muted,
		"audio_volume": audio_volume,
		"anim_speed": anim_speed,
		"screen_shake": screen_shake,
		"locale": locale,
	}, allow_headless)


func reset_defaults() -> void:
	for k in CONFIG_SCHEMA.keys():
		set(String(k), (CONFIG_SCHEMA[k] as Array)[2])
	save_to_disk()
	_sync_modal_controls()
	settings_changed.emit()


func apply_to_runtime(host: Node, audio_node: Node, board: BoardView) -> void:
	EWLocale.set_locale(locale)
	if audio_node != null:
		audio_node.set("muted", audio_muted)
		audio_node.set("master_volume", audio_volume)
	if board != null:
		board.shake_enabled = screen_shake
		board.anim_speed = anim_speed
		board.set_visual_options(post_fx_dof, camera_parallax)

	var win: Window = host.get_window() if host != null and host.is_inside_tree() else null
	if win != null:
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = (
			Window.CONTENT_SCALE_ASPECT_KEEP if stretch_aspect == "keep"
			else Window.CONTENT_SCALE_ASPECT_EXPAND
		)
		win.content_scale_factor = clampf(ui_scale, 0.85, 1.25)

	if not EWStorage.is_headless():
		var cur_mode := DisplayServer.window_get_mode()
		var is_fs := (
			cur_mode == DisplayServer.WINDOW_MODE_FULLSCREEN or
			cur_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		)
		if fullscreen and not is_fs:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		elif not fullscreen and is_fs:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func get_beat_delay_sec() -> float:
	return clampf(0.55 / maxf(0.5, anim_speed), 0.12, 0.9)


func get_banner_duration_sec() -> float:
	return clampf(1.6 / maxf(0.5, anim_speed), 0.5, 2.2)


func build_modal(parent: Control) -> void:
	var m := EWTheme.create_modal(parent, Vector2(540, 0), &"PanelModalInfo", EWTheme.COLOR_BACKDROP, false)
	backdrop = m["backdrop"]
	panel = m["panel"]
	var v: VBoxContainer = m["body"]

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	v.add_child(hdr)
	hdr.add_child(EWTheme.bind_color(EWUICraft.make_icon_rect("gear", 18.0), "gold", "modulate"))
	var title := Label.new()
	title.text = "系統與顯示設定"
	title.theme_type_variation = &"LabelSubheading"
	EWTheme.bind_color(title, "gold")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var btn_close := Button.new()
	btn_close.text = "關閉 (Esc)"
	EWUICraft.apply_btn_icon(btn_close, "close", 12, "subtle")
	btn_close.pressed.connect(hide_modal)
	hdr.add_child(btn_close)

	var grid := _add_section_grid(v, "顯示與比例 (即時生效)")
	_opt_aspect = _add_option_row(grid, "螢幕比例模式", ASPECT_OPTIONS, "id", "stretch_aspect")
	_opt_scale = _add_option_row(grid, "介面縮放比例", UI_SCALE_OPTIONS, "value", "ui_scale")
	_chk_fullscreen = _add_toggle_row(grid, "全螢幕模式 [F11]", "開啟全螢幕", "fullscreen")
	_opt_locale = _add_option_row(grid, "介面語言 / Language", EWLocale.LOCALE_LABELS, "id", "locale")
	_opt_skin = _add_option_row(grid, "棋盤美術表現 [V]", SKIN_OPTIONS, "id", "board_skin")
	_chk_dof = _add_toggle_row(grid, "微縮景深柔焦", "啟用 Tilt-Shift 景深", "post_fx_dof")
	_chk_parallax = _add_toggle_row(grid, "微縮鏡頭視差", "滑鼠微視差運鏡", "camera_parallax")

	var grid2 := _add_section_grid(v, "音效與演出節奏")
	_chk_mute = _add_toggle_row(grid2, "程序合成音效", "靜音", "audio_muted")

	grid2.add_child(_row_label("主音量"))
	var vol_h := HBoxContainer.new()
	vol_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_h.add_theme_constant_override("separation", 8)
	_slider_vol = HSlider.new()
	_slider_vol.min_value = 0.0
	_slider_vol.max_value = 100.0
	_slider_vol.step = 5.0
	_slider_vol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider_vol.value_changed.connect(func(val: float) -> void:
		_lbl_vol_val.text = "%d%%" % int(round(val))
		if _syncing:
			return
		audio_volume = clampf(val / 100.0, 0.0, 1.0)
		_commit_change()
	)
	vol_h.add_child(_slider_vol)
	_lbl_vol_val = Label.new()
	_lbl_vol_val.custom_minimum_size = Vector2(44, 0)
	_lbl_vol_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vol_h.add_child(_lbl_vol_val)
	grid2.add_child(vol_h)

	_opt_speed = _add_option_row(grid2, "回合演出速度", ANIM_SPEED_OPTIONS, "value", "anim_speed")
	_chk_shake = _add_toggle_row(grid2, "碰撞與震爆畫面抖動", "啟用畫面震動", "screen_shake")

	v.add_child(HSeparator.new())
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	v.add_child(foot)
	var tip := Label.new()
	tip.text = "設定會自動儲存，所有介面佈局將隨視窗尺寸自動適配。"
	tip.theme_type_variation = &"LabelMuted"
	EWTheme.configure_clipped_label(tip, true)
	foot.add_child(tip)
	var btn_reset := Button.new()
	btn_reset.text = "恢復預設"
	btn_reset.pressed.connect(reset_defaults)
	foot.add_child(btn_reset)

	v.add_child(HSeparator.new())
	var sys_row := HBoxContainer.new()
	sys_row.add_theme_constant_override("separation", 10)
	v.add_child(sys_row)
	btn_return_title = EWTheme.make_button(
		EWLocale.t("btn_title_menu"),
		func() -> void:
			hide_modal()
			return_to_title_requested.emit(),
		"", "sky", &"", EWTheme.FONT_BODY, true, "BtnSettingsTitle"
	)
	sys_row.add_child(btn_return_title)
	btn_quit_game = EWTheme.make_button(
		EWLocale.t("btn_quit_game"),
		func() -> void:
			hide_modal()
			quit_requested.emit(),
		EWLocale.t("tip_quit"), "danger", &"", EWTheme.FONT_BODY, true, "BtnSettingsQuit"
	)
	sys_row.add_child(btn_quit_game)

	_build_quit_confirm_modal(parent)
	_sync_modal_controls()
	sync_localized_labels()


func _build_quit_confirm_modal(parent: Control) -> void:
	var qm := EWTheme.create_modal(parent, Vector2(440, 0), &"PanelModal", EWTheme.COLOR_BACKDROP, false)
	quit_backdrop = qm["backdrop"]
	quit_panel = qm["panel"]
	var qv: VBoxContainer = qm["body"]
	qv.add_theme_constant_override("separation", 12)

	_lbl_quit_title = EWTheme.make_label(EWLocale.t("quit_title"), 0, "gold", "LblQuitTitle")
	_lbl_quit_title.theme_type_variation = &"LabelSubheading"
	_lbl_quit_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	qv.add_child(_lbl_quit_title)

	_lbl_quit_body = EWTheme.make_label(EWLocale.t("quit_body"), EWTheme.FONT_BODY, "text", "LblQuitBody", true)
	_lbl_quit_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	qv.add_child(_lbl_quit_body)

	qv.add_child(HSeparator.new())
	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 10)
	qv.add_child(qrow)
	_btn_quit_cancel = EWTheme.make_button(
		EWLocale.t("btn_cancel_quit"), hide_quit_confirm, "", "", &"", EWTheme.FONT_BODY, true, "BtnQuitCancel"
	)
	qrow.add_child(_btn_quit_cancel)
	_btn_quit_confirm = EWTheme.make_button(
		EWLocale.t("btn_confirm_quit"),
		func() -> void:
			hide_quit_confirm()
			quit_requested.emit(),
		"", "danger", &"", EWTheme.FONT_BODY, true, "BtnQuitConfirm"
	)
	qrow.add_child(_btn_quit_confirm)


func sync_localized_labels() -> void:
	if btn_return_title != null:
		btn_return_title.text = EWLocale.t("btn_title_menu")
		EWUICraft.apply_btn_icon(btn_return_title, "home", 14, "sky")
	if btn_quit_game != null:
		btn_quit_game.text = EWLocale.t("btn_quit_game")
		btn_quit_game.tooltip_text = EWLocale.t("tip_quit")
		EWUICraft.apply_btn_icon(btn_quit_game, "close", 13, "danger")
	if _lbl_quit_title != null:
		_lbl_quit_title.text = EWLocale.t("quit_title")
	if _lbl_quit_body != null:
		_lbl_quit_body.text = EWLocale.t("quit_body")
	if _btn_quit_cancel != null:
		_btn_quit_cancel.text = EWLocale.t("btn_cancel_quit")
	if _btn_quit_confirm != null:
		_btn_quit_confirm.text = EWLocale.t("btn_confirm_quit")


func _add_section_grid(v: VBoxContainer, sec_title: String) -> GridContainer:
	v.add_child(HSeparator.new())
	v.add_child(EWTheme.make_section_label(sec_title, "gold"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	return grid


func _add_option_row(
	grid: GridContainer, label_txt: String, options: Array[Dictionary], val_key: String, prop_name: String
) -> OptionButton:
	grid.add_child(_row_label(label_txt))
	var opt := OptionButton.new()
	EWTheme.configure_bounded_option(opt, 240.0)
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for item in options:
		opt.add_item(String(item["label"]))
	opt.item_selected.connect(func(idx: int) -> void:
		if _syncing or idx < 0 or idx >= options.size():
			return
		set(prop_name, options[idx][val_key])
		_commit_change()
	)
	grid.add_child(opt)
	return opt


func _add_toggle_row(grid: GridContainer, label_txt: String, chk_txt: String, prop_name: String) -> CheckButton:
	grid.add_child(_row_label(label_txt))
	var chk := CheckButton.new()
	chk.text = chk_txt
	chk.toggled.connect(func(on: bool) -> void:
		if _syncing:
			return
		set(prop_name, on)
		_commit_change()
	)
	grid.add_child(chk)
	return chk


func _row_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(150, 0)
	EWTheme.bind_color(l, "text")
	return l


func _commit_change() -> void:
	save_to_disk()
	settings_changed.emit()


static func _select_by_id(opt: OptionButton, options: Array[Dictionary], target_id: String) -> void:
	if opt == null:
		return
	for i in range(options.size()):
		if String(options[i]["id"]) == target_id:
			opt.select(i)
			return


static func _select_nearest_val(opt: OptionButton, options: Array[Dictionary], target_val: float, default_idx: int = 0) -> void:
	if opt == null:
		return
	var best := default_idx
	var best_diff := 999.0
	for i in range(options.size()):
		var diff := absf(float(options[i]["value"]) - target_val)
		if diff < best_diff:
			best_diff = diff
			best = i
	opt.select(best)


func _sync_modal_controls() -> void:
	if backdrop == null:
		return
	_syncing = true
	_chk_fullscreen.button_pressed = fullscreen
	_select_by_id(_opt_aspect, ASPECT_OPTIONS, stretch_aspect)
	_select_nearest_val(_opt_scale, UI_SCALE_OPTIONS, ui_scale, 1)
	_chk_mute.button_pressed = audio_muted
	_slider_vol.value = round(audio_volume * 100.0)
	_lbl_vol_val.text = "%d%%" % int(round(audio_volume * 100.0))
	_select_nearest_val(_opt_speed, ANIM_SPEED_OPTIONS, anim_speed, 0)
	_chk_shake.button_pressed = screen_shake
	_select_by_id(_opt_locale, EWLocale.LOCALE_LABELS, locale)
	_select_by_id(_opt_skin, SKIN_OPTIONS, board_skin)
	_chk_dof.button_pressed = post_fx_dof
	_chk_parallax.button_pressed = camera_parallax
	_syncing = false


func _animate_modal_open(bg: ColorRect, card: PanelContainer) -> void:
	if bg == null:
		return
	bg.visible = true
	if EWStorage.is_headless() or card == null or not card.is_inside_tree():
		if card != null:
			card.scale = Vector2.ONE
			card.modulate.a = 1.0
		bg.modulate.a = 1.0
		return
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.94, 0.94)
	card.modulate.a = 0.0
	bg.modulate.a = 0.0
	var tw := card.create_tween()
	tw.set_parallel(true)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(bg, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(card, "scale", Vector2.ONE, 0.19).set_trans(Tween.TRANS_BACK)
	tw.tween_property(card, "modulate:a", 1.0, 0.13).set_trans(Tween.TRANS_CUBIC)


func show_modal() -> void:
	hide_quit_confirm()
	_sync_modal_controls()
	sync_localized_labels()
	_animate_modal_open(backdrop, panel)


func hide_modal() -> void:
	if backdrop != null:
		backdrop.visible = false


func show_quit_confirm() -> void:
	hide_modal()
	sync_localized_labels()
	_animate_modal_open(quit_backdrop, quit_panel)


func hide_quit_confirm() -> void:
	if quit_backdrop != null:
		quit_backdrop.visible = false


func is_quit_confirm_visible() -> bool:
	return quit_backdrop != null and quit_backdrop.visible


func toggle_modal() -> void:
	if is_modal_visible():
		hide_modal()
	else:
		show_modal()


func is_modal_visible() -> bool:
	return backdrop != null and backdrop.visible
