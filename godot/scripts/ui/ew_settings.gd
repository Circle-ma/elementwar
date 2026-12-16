class_name EWSettings
extends RefCounted

## ELEMENT WARS v5 - Persisted User Display, UI Scale, Audio & Gameplay Preferences
## Replaces scattered hardcoded window/timer/audio/shake values with a clean ConfigFile-backed service + modal.

signal settings_changed()

const SETTINGS_PATH := "user://ew_settings.cfg"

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
var post_fx_dof: bool = false
var camera_parallax: bool = true

# Settings Modal UI Refs
var backdrop: ColorRect
var panel: PanelContainer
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


func load_from_disk() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	fullscreen = bool(cfg.get_value("display", "fullscreen", false))
	var asp := String(cfg.get_value("display", "stretch_aspect", "expand"))
	stretch_aspect = asp if asp in ["expand", "keep"] else "expand"
	ui_scale = clampf(float(cfg.get_value("display", "ui_scale", 1.0)), 0.85, 1.25)
	audio_muted = bool(cfg.get_value("audio", "muted", false))
	audio_volume = clampf(float(cfg.get_value("audio", "volume", 0.75)), 0.0, 1.0)
	anim_speed = clampf(float(cfg.get_value("gameplay", "anim_speed", 1.0)), 0.5, 5.0)
	screen_shake = bool(cfg.get_value("gameplay", "screen_shake", true))
	var loc := String(cfg.get_value("gameplay", "locale", "zh_TW"))
	locale = loc if loc in EWLocale.SUPPORTED_LOCALES else "zh_TW"
	var sk := String(cfg.get_value("display", "board_skin", "diorama_3d"))
	board_skin = sk if sk in ["diorama_3d", "schematic_2d"] else "diorama_3d"
	post_fx_dof = bool(cfg.get_value("display", "post_fx_dof", false))
	camera_parallax = bool(cfg.get_value("display", "camera_parallax", true))


func save_to_disk() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cfg := ConfigFile.new()
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "stretch_aspect", stretch_aspect)
	cfg.set_value("display", "ui_scale", ui_scale)
	cfg.set_value("display", "board_skin", board_skin)
	cfg.set_value("display", "post_fx_dof", post_fx_dof)
	cfg.set_value("display", "camera_parallax", camera_parallax)
	cfg.set_value("audio", "muted", audio_muted)
	cfg.set_value("audio", "volume", audio_volume)
	cfg.set_value("gameplay", "anim_speed", anim_speed)
	cfg.set_value("gameplay", "screen_shake", screen_shake)
	cfg.set_value("gameplay", "locale", locale)
	cfg.save(SETTINGS_PATH)


func reset_defaults() -> void:
	fullscreen = false
	stretch_aspect = "expand"
	ui_scale = 1.0
	audio_muted = false
	audio_volume = 0.75
	anim_speed = 1.0
	screen_shake = true
	locale = "zh_TW"
	board_skin = "diorama_3d"
	post_fx_dof = false
	camera_parallax = true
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
		board.set_visual_options(post_fx_dof, camera_parallax)

	var win: Window = host.get_window() if host != null and host.is_inside_tree() else null
	if win != null:
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = (
			Window.CONTENT_SCALE_ASPECT_KEEP if stretch_aspect == "keep"
			else Window.CONTENT_SCALE_ASPECT_EXPAND
		)
		win.content_scale_factor = clampf(ui_scale, 0.85, 1.25)

	if DisplayServer.get_name() != "headless":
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
	v.add_child(hdr)
	var title := Label.new()
	title.text = "⚙ 系統與顯示設定"
	title.theme_type_variation = &"LabelSubheading"
	EWTheme.bind_color(title, "cyan")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	var btn_close := Button.new()
	btn_close.text = "關閉 (Esc)"
	btn_close.pressed.connect(hide_modal)
	hdr.add_child(btn_close)

	v.add_child(HSeparator.new())
	v.add_child(EWTheme.make_section_label("顯示與比例 (即時生效)", "gold"))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)

	grid.add_child(_row_label("螢幕比例模式"))
	_opt_aspect = OptionButton.new()
	EWTheme.configure_bounded_option(_opt_aspect, 240.0)
	_opt_aspect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for opt in ASPECT_OPTIONS:
		_opt_aspect.add_item(String(opt["label"]))
	_opt_aspect.item_selected.connect(func(idx: int) -> void:
		if _syncing or idx < 0 or idx >= ASPECT_OPTIONS.size():
			return
		stretch_aspect = String(ASPECT_OPTIONS[idx]["id"])
		_commit_change()
	)
	grid.add_child(_opt_aspect)

	grid.add_child(_row_label("介面縮放比例"))
	_opt_scale = OptionButton.new()
	EWTheme.configure_bounded_option(_opt_scale, 240.0)
	_opt_scale.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for sc in UI_SCALE_OPTIONS:
		_opt_scale.add_item(String(sc["label"]))
	_opt_scale.item_selected.connect(func(idx: int) -> void:
		if _syncing or idx < 0 or idx >= UI_SCALE_OPTIONS.size():
			return
		ui_scale = float(UI_SCALE_OPTIONS[idx]["value"])
		_commit_change()
	)
	grid.add_child(_opt_scale)

	grid.add_child(_row_label("全螢幕模式 [F11]"))
	_chk_fullscreen = CheckButton.new()
	_chk_fullscreen.text = "開啟全螢幕"
	_chk_fullscreen.toggled.connect(func(on: bool) -> void:
		if _syncing:
			return
		fullscreen = on
		_commit_change()
	)
	grid.add_child(_chk_fullscreen)

	grid.add_child(_row_label("介面語言 / Language"))
	_opt_locale = OptionButton.new()
	EWTheme.configure_bounded_option(_opt_locale, 240.0)
	_opt_locale.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for lopt in EWLocale.LOCALE_LABELS:
		_opt_locale.add_item(String(lopt["label"]))
	_opt_locale.item_selected.connect(func(idx: int) -> void:
		if _syncing or idx < 0 or idx >= EWLocale.LOCALE_LABELS.size():
			return
		locale = String(EWLocale.LOCALE_LABELS[idx]["id"])
		_commit_change()
	)
	grid.add_child(_opt_locale)

	grid.add_child(_row_label("棋盤美術表現 [V]"))
	_opt_skin = OptionButton.new()
	EWTheme.configure_bounded_option(_opt_skin, 240.0)
	_opt_skin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for sk_opt in SKIN_OPTIONS:
		_opt_skin.add_item(String(sk_opt["label"]))
	_opt_skin.item_selected.connect(func(idx: int) -> void:
		if _syncing or idx < 0 or idx >= SKIN_OPTIONS.size():
			return
		board_skin = String(SKIN_OPTIONS[idx]["id"])
		_commit_change()
	)
	grid.add_child(_opt_skin)

	grid.add_child(_row_label("微縮景深柔焦"))
	_chk_dof = CheckButton.new()
	_chk_dof.text = "啟用 Tilt-Shift 景深"
	_chk_dof.toggled.connect(func(on: bool) -> void:
		if _syncing:
			return
		post_fx_dof = on
		_commit_change()
	)
	grid.add_child(_chk_dof)

	grid.add_child(_row_label("微縮鏡頭視差"))
	_chk_parallax = CheckButton.new()
	_chk_parallax.text = "滑鼠微視差運鏡"
	_chk_parallax.toggled.connect(func(on: bool) -> void:
		if _syncing:
			return
		camera_parallax = on
		_commit_change()
	)
	grid.add_child(_chk_parallax)

	v.add_child(HSeparator.new())
	v.add_child(EWTheme.make_section_label("音效與演出節奏", "gold"))

	var grid2 := GridContainer.new()
	grid2.columns = 2
	grid2.add_theme_constant_override("h_separation", 14)
	grid2.add_theme_constant_override("v_separation", 8)
	v.add_child(grid2)

	grid2.add_child(_row_label("程序合成音效"))
	_chk_mute = CheckButton.new()
	_chk_mute.text = "靜音"
	_chk_mute.toggled.connect(func(off: bool) -> void:
		if _syncing:
			return
		audio_muted = off
		_commit_change()
	)
	grid2.add_child(_chk_mute)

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

	grid2.add_child(_row_label("回合演出速度"))
	_opt_speed = OptionButton.new()
	EWTheme.configure_bounded_option(_opt_speed, 240.0)
	_opt_speed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for sp in ANIM_SPEED_OPTIONS:
		_opt_speed.add_item(String(sp["label"]))
	_opt_speed.item_selected.connect(func(idx: int) -> void:
		if _syncing or idx < 0 or idx >= ANIM_SPEED_OPTIONS.size():
			return
		anim_speed = float(ANIM_SPEED_OPTIONS[idx]["value"])
		_commit_change()
	)
	grid2.add_child(_opt_speed)

	grid2.add_child(_row_label("碰撞與震爆畫面抖動"))
	_chk_shake = CheckButton.new()
	_chk_shake.text = "啟用畫面震動"
	_chk_shake.toggled.connect(func(on: bool) -> void:
		if _syncing:
			return
		screen_shake = on
		_commit_change()
	)
	grid2.add_child(_chk_shake)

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

	_sync_modal_controls()


func _row_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(150, 0)
	EWTheme.bind_color(l, "text")
	return l


func _commit_change() -> void:
	save_to_disk()
	settings_changed.emit()


func _sync_modal_controls() -> void:
	if backdrop == null:
		return
	_syncing = true
	_chk_fullscreen.button_pressed = fullscreen
	for i in range(ASPECT_OPTIONS.size()):
		if String(ASPECT_OPTIONS[i]["id"]) == stretch_aspect:
			_opt_aspect.select(i)
			break
	var best_sc := 1
	var best_sc_diff := 999.0
	for i in range(UI_SCALE_OPTIONS.size()):
		var diff := absf(float(UI_SCALE_OPTIONS[i]["value"]) - ui_scale)
		if diff < best_sc_diff:
			best_sc_diff = diff
			best_sc = i
	_opt_scale.select(best_sc)
	_chk_mute.button_pressed = audio_muted
	_slider_vol.value = round(audio_volume * 100.0)
	_lbl_vol_val.text = "%d%%" % int(round(audio_volume * 100.0))
	var best_sp := 0
	var best_sp_diff := 999.0
	for i in range(ANIM_SPEED_OPTIONS.size()):
		var diff := absf(float(ANIM_SPEED_OPTIONS[i]["value"]) - anim_speed)
		if diff < best_sp_diff:
			best_sp_diff = diff
			best_sp = i
	_opt_speed.select(best_sp)
	_chk_shake.button_pressed = screen_shake
	if _opt_locale != null:
		for i in range(EWLocale.LOCALE_LABELS.size()):
			if String(EWLocale.LOCALE_LABELS[i]["id"]) == locale:
				_opt_locale.select(i)
				break
	if _opt_skin != null:
		for i in range(SKIN_OPTIONS.size()):
			if String(SKIN_OPTIONS[i]["id"]) == board_skin:
				_opt_skin.select(i)
				break
	if _chk_dof != null:
		_chk_dof.button_pressed = post_fx_dof
	if _chk_parallax != null:
		_chk_parallax.button_pressed = camera_parallax
	_syncing = false


func show_modal() -> void:
	_sync_modal_controls()
	if backdrop != null:
		backdrop.visible = true


func hide_modal() -> void:
	if backdrop != null:
		backdrop.visible = false


func toggle_modal() -> void:
	if is_modal_visible():
		hide_modal()
	else:
		show_modal()


func is_modal_visible() -> bool:
	return backdrop != null and backdrop.visible
