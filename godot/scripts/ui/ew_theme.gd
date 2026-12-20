class_name EWTheme
extends RefCounted

## ELEMENT WARS v5 - Dual-Theme Design Token Engine & Responsive Layout Helpers
## ATELIER_LIGHT: Smoked-Obsidian Translucent Frosted Glass Battle HUD with 1px Champagne-Gold
## hairline borders + Warm Museum Ivory & Gold sub-theme for Tarot Relic Draft.
## BLUEPRINT_DARK: High-Contrast Obsidian Tactical Blueprint when 2D schematic skin is active.

enum Mode {
	ATELIER_LIGHT = 0,
	BLUEPRINT_DARK = 1,
}

static var active_mode: int = Mode.ATELIER_LIGHT

const COLOR_BACKDROP := Color(0.04, 0.05, 0.09, 0.68)
const COLOR_BACKDROP_LIGHT := Color(0.04, 0.05, 0.09, 0.52)

const FONT_HEADING := 21
const FONT_SUBHEADING := 17
const FONT_TITLE := 15
const FONT_BODY := 13
const FONT_SMALL := 12
const FONT_CAPTION := 11
const FONT_MICRO := 10
const MODAL_PAD := 20

const TOKENS_LIGHT: Dictionary = {
	"bg": Color(0.965, 0.945, 0.902), "text": Color(0.106, 0.153, 0.220),
	"subtle": Color(0.24, 0.31, 0.40), "muted": Color(0.42, 0.47, 0.54),
	"gold": Color(0.56, 0.35, 0.04), "amber": Color(0.72, 0.34, 0.04),
	"cyan": Color(0.05, 0.44, 0.64), "sky": Color(0.12, 0.40, 0.62),
	"success": Color(0.09, 0.47, 0.25), "danger": Color(0.74, 0.14, 0.24),
	"purple": Color(0.40, 0.22, 0.62), "fire": Color(0.80, 0.28, 0.06),
	"frost": Color(0.04, 0.46, 0.68), "spark": Color(0.60, 0.38, 0.02),
	"blight": Color(0.12, 0.50, 0.20), "rift": Color(0.74, 0.12, 0.30),
	"brittle": Color(0.72, 0.16, 0.40),
}

const TOKENS_IVORY: Dictionary = {
	"text": Color(0.10, 0.15, 0.23), "subtle": Color(0.26, 0.33, 0.43),
	"muted": Color(0.42, 0.47, 0.54), "gold": Color(0.58, 0.35, 0.02),
	"cyan": Color(0.04, 0.42, 0.64), "success": Color(0.08, 0.47, 0.25),
	"danger": Color(0.76, 0.12, 0.27),
}

const TOKENS_DARK: Dictionary = {
	"bg": Color(0.055, 0.067, 0.094), "text": Color(0.92, 0.95, 1.0),
	"subtle": Color(0.74, 0.82, 0.92), "muted": Color(0.58, 0.66, 0.78),
	"gold": Color(1.0, 0.88, 0.42), "amber": Color(1.0, 0.68, 0.38),
	"cyan": Color(0.55, 0.92, 1.0), "sky": Color(0.66, 0.84, 0.96),
	"success": Color(0.45, 0.92, 0.58), "danger": Color(1.0, 0.54, 0.56),
	"purple": Color(0.86, 0.68, 1.0), "fire": Color(1.0, 0.52, 0.24),
	"frost": Color(0.42, 0.92, 1.0), "spark": Color(1.0, 0.90, 0.32),
	"blight": Color(0.46, 0.94, 0.38), "rift": Color(1.0, 0.45, 0.68),
	"brittle": Color(1.0, 0.48, 0.74),
}


static func col(token: String) -> Color:
	var table: Dictionary = TOKENS_DARK if active_mode == Mode.BLUEPRINT_DARK else TOKENS_LIGHT
	return table.get(token, table["text"]) as Color


static func ivory_col(token: String) -> Color:
	return TOKENS_IVORY.get(token, TOKENS_IVORY["text"]) as Color


static func ivory_bb(token: String, text: String) -> String:
	return "[color=#%s]%s[/color]" % [ivory_col(token).to_html(false), text]


static func hex(token: String) -> String:
	return "#" + col(token).to_html(false)


static func bb(token: String, text: String) -> String:
	return "[color=%s]%s[/color]" % [hex(token), text]


static func bind_color(ctrl: Control, token: String, prop: String = "font_color") -> Control:
	if ctrl == null:
		return ctrl
	ctrl.set_meta("_ew_color_token", token)
	ctrl.set_meta("_ew_color_prop", prop)
	if ctrl is ColorRect and prop == "color":
		(ctrl as ColorRect).color = col(token)
	else:
		ctrl.add_theme_color_override(prop, col(token))
	return ctrl


static func apply_bound_colors(node: Node) -> void:
	if node == null:
		return
	if node is Control and node.has_meta("_ew_color_token"):
		var tok := String(node.get_meta("_ew_color_token"))
		var prop := String(node.get_meta("_ew_color_prop", "font_color"))
		if node is ColorRect and prop == "color":
			(node as ColorRect).color = col(tok)
		else:
			(node as Control).add_theme_color_override(prop, col(tok))
	for ch in node.get_children():
		apply_bound_colors(ch)


const UI_FRAME_9SLICE := "res://assets/papercraft/ui/ui_frame_gold_9slice.png"
const FONT_NOTO_SERIF := "res://assets/fonts/NotoSerifTC_subset.ttf"
const FONT_CINZEL := "res://assets/fonts/Cinzel.ttf"

static var _cached_ui_font: Font = null
static var _cached_frame_tex: Texture2D = null


static func create_ui_font() -> Font:
	if _cached_ui_font != null:
		return _cached_ui_font
	var sys_f := SystemFont.new()
	sys_f.font_names = PackedStringArray([
		"Songti TC", "Hiragino Mincho ProN", "PingFang TC", "Noto Serif CJK TC", "Sans-Serif"
	])
	sys_f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	sys_f.hinting = TextServer.HINTING_LIGHT
	if ResourceLoader.exists(FONT_NOTO_SERIF):
		var noto := load(FONT_NOTO_SERIF) as FontFile
		if noto != null:
			var fbs: Array[Font] = []
			if ResourceLoader.exists(FONT_CINZEL):
				var cin := load(FONT_CINZEL) as FontFile
				if cin != null:
					fbs.append(cin)
			fbs.append(sys_f)
			noto.fallbacks = fbs
			_cached_ui_font = noto
			return noto
	_cached_ui_font = sys_f
	return sys_f


static func _make_ivory_9slice(pad_v: int, pad_h: int) -> StyleBox:
	if _cached_frame_tex == null and ResourceLoader.exists(UI_FRAME_9SLICE):
		_cached_frame_tex = load(UI_FRAME_9SLICE) as Texture2D
	if _cached_frame_tex == null:
		return make_box(Color(0.968, 0.946, 0.900, 0.94), Color(0.77, 0.62, 0.34, 0.88), 1, 10, pad_v, pad_h, 8)
	var sb := StyleBoxTexture.new()
	sb.texture = _cached_frame_tex
	sb.texture_margin_left = 18.0
	sb.texture_margin_right = 18.0
	sb.texture_margin_top = 18.0
	sb.texture_margin_bottom = 18.0
	sb.content_margin_left = float(pad_h + 4)
	sb.content_margin_right = float(pad_h + 4)
	sb.content_margin_top = float(pad_v + 2)
	sb.content_margin_bottom = float(pad_v + 2)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return sb


static func build_theme(font: Font, mode: int = Mode.ATELIER_LIGHT) -> Theme:
	active_mode = mode
	return _build_mode_theme(font, mode == Mode.BLUEPRINT_DARK)


static func _build_mode_theme(font: Font, dark: bool) -> Theme:
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = FONT_BODY

	var txt := col("text")
	var sub := col("subtle")
	var muted := col("muted")
	var gold := col("gold")
	th.set_color("font_color", "Label", txt)
	th.set_color("default_color", "RichTextLabel", txt)
	th.set_color("font_color", "Button", txt)
	th.set_color("font_disabled_color", "Button", Color(0.56, 0.62, 0.72, 0.72) if dark else Color(0.62, 0.62, 0.66, 0.72))

	var r_btn := 6 if dark else 7
	var g_float := Color(0.068, 0.084, 0.122, 0.86) if dark else Color(0.968, 0.946, 0.900, 0.92)
	var g_cap := Color(0.056, 0.070, 0.106, 0.88) if dark else Color(0.974, 0.954, 0.912, 0.94)
	var g_dock := Color(0.062, 0.078, 0.118, 0.90) if dark else Color(0.974, 0.954, 0.912, 0.95)
	var g_modal := Color(0.060, 0.078, 0.126, 0.98) if dark else Color(0.984, 0.966, 0.926, 0.98)
	var b_hair := Color(0.28, 0.34, 0.46, 0.84) if dark else Color(0.76, 0.61, 0.32, 0.86)
	var b_rich := Color(0.95, 0.78, 0.35) if dark else Color(0.78, 0.56, 0.18, 0.95)

	if not dark:
		th.set_color("font_hover_color", "Button", Color(0.06, 0.10, 0.18))
		th.set_color("font_pressed_color", "Button", Color(0.04, 0.08, 0.16))
		th.set_color("font_disabled_color", "Button", Color(0.52, 0.50, 0.46, 0.68))
		for ctl: String in ["OptionButton", "CheckButton", "CheckBox", "LineEdit", "PopupMenu"]:
			th.set_color("font_color", ctl, txt)
		th.set_color("font_hover_color", "OptionButton", Color(0.06, 0.10, 0.18))
		th.set_color("font_hover_color", "PopupMenu", Color(0.06, 0.10, 0.18))
		th.set_stylebox("panel", "PopupMenu", make_box(g_modal, b_rich, 1, 9, 6, 8, 10))
		th.set_stylebox("hover", "PopupMenu", make_box(Color(0.94, 0.87, 0.70, 0.95), b_rich, 1, 5, 4, 6))
		_set_separator_sb(th, "HSeparator", Color(0.76, 0.62, 0.34, 0.36), true)
		_set_separator_sb(th, "VSeparator", Color(0.76, 0.62, 0.34, 0.42), false)

	var p_sh := 10 if dark else 8
	th.set_stylebox("panel", "PanelContainer", make_box(g_float, b_hair, 1, 10, 6, 8, p_sh) if dark else _make_ivory_9slice(6, 9))
	_register_panel_var(th, "PanelStrip", make_box(g_cap, b_hair, 1, 11, 3, 8, p_sh) if dark else _make_ivory_9slice(3, 9))
	_register_panel_var(th, "PanelRibbon", make_box(g_cap, b_hair, 1, 12, 3, 9, p_sh) if dark else _make_ivory_9slice(4, 10))
	_register_panel_var(th, "PanelFloat", make_box(g_float, b_hair, 1, 10, 5, 8, p_sh) if dark else _make_ivory_9slice(6, 9))
	_register_panel_var(th, "PanelDock", make_box(g_dock, Color(0.40, 0.48, 0.64, 0.88), 1, 13, 5, 10, 12, 2) if dark else _make_ivory_9slice(6, 12))
	_register_panel_var(th, "PanelModal", make_box(g_modal, b_rich, 2, 12, 16, 18, 18, -1) if dark else _make_ivory_9slice(16, 20))
	_register_panel_var(th, "PanelModalInfo", make_box(Color(0.055, 0.075, 0.120, 0.98) if dark else g_modal,
		Color(0.45, 0.82, 1.0) if dark else Color(0.18, 0.56, 0.74, 0.92), 2, 12, 16, 18, 12, 3))
	_register_panel_var(th, "PanelModalSuccess", make_box(Color(0.060, 0.088, 0.135, 0.98) if dark else g_modal,
		Color(0.45, 0.95, 0.62) if dark else Color(0.18, 0.58, 0.34, 0.92), 2, 12, 18, 18, 12, 3))
	_register_panel_var(th, "PanelCoach", make_box(Color(0.075, 0.105, 0.165, 0.96) if dark else g_modal,
		Color(0.96, 0.80, 0.32) if dark else b_rich, 2, 10, 7, 10, 10, 2))
	_register_panel_var(th, "PanelBanner", make_box(Color(0.14, 0.09, 0.03, 0.96) if dark else g_modal,
		Color(1.0, 0.86, 0.32) if dark else b_rich, 2, 11, 9, 20, 12, 2))
	_register_panel_var(th, "PanelTarotCard", make_box(Color(0.085, 0.104, 0.156, 0.96) if dark else Color(0.985, 0.966, 0.922, 0.97),
		Color(0.36, 0.42, 0.56, 0.88) if dark else Color(0.75, 0.61, 0.34, 0.88), 1, 12, 10, 10, 12, 3))
	_register_panel_var(th, "PanelTarotSelected", make_box(Color(0.12, 0.15, 0.23, 0.98) if dark else Color(0.996, 0.968, 0.885, 0.99),
		Color(1.0, 0.86, 0.36) if dark else Color(0.84, 0.60, 0.14), 2, 12, 10, 10, 16, 4))

	var btn_hov := make_box(Color(0.185, 0.232, 0.322) if dark else Color(0.975, 0.922, 0.785, 0.98),
		Color(0.92, 0.78, 0.44) if dark else Color(0.78, 0.56, 0.18), 1, r_btn, 4, 8, 0 if dark else 4, 2)
	var btn_dis := make_box(Color(0.082, 0.092, 0.122, 0.72) if dark else Color(0.92, 0.90, 0.85, 0.62),
		Color(0.17, 0.19, 0.24) if dark else Color(0.76, 0.72, 0.64, 0.45), 1, r_btn, 4, 8)
	_apply_btn_boxes(th, "Button", {
		"normal": make_box(Color(0.125, 0.152, 0.212, 0.94) if dark else Color(0.992, 0.980, 0.948, 0.95),
			Color(0.30, 0.36, 0.47) if dark else Color(0.77, 0.64, 0.38, 0.72), 1, r_btn, 4, 8, 0 if dark else 2, 2),
		"hover": btn_hov,
		"pressed": make_box(Color(0.26, 0.32, 0.44) if dark else Color(0.94, 0.86, 0.66, 1.0),
			Color(1.0, 0.88, 0.46) if dark else Color(0.70, 0.48, 0.12), 2, r_btn, 4, 8),
		"disabled": btn_dis,
		"focus": make_box(Color(0, 0, 0, 0),
			Color(0.85, 0.72, 0.42, 0.65) if dark else Color(0.78, 0.58, 0.22, 0.65), 1, r_btn, 4, 8),
	})

	_register_btn_var(th, "ButtonEndTurn", {
		"normal": make_box(Color(0.19, 0.15, 0.07, 0.96) if dark else Color(0.11, 0.18, 0.31, 0.97),
			Color(0.92, 0.76, 0.34) if dark else Color(0.86, 0.69, 0.32), 2, 9, 5, 13, 6, 3),
		"hover": make_box(Color(0.28, 0.22, 0.09) if dark else Color(0.16, 0.26, 0.43, 0.99),
			Color(1.0, 0.90, 0.46) if dark else Color(0.96, 0.82, 0.44), 2, 9, 5, 13, 8, 3),
		"pressed": make_box(Color(0.34, 0.26, 0.10) if dark else Color(0.20, 0.31, 0.50, 1.0),
			Color(1.0, 0.95, 0.62) if dark else Color(1.0, 0.90, 0.58), 2, 9, 5, 13, 4, 2),
		"disabled": make_box(Color(0.12, 0.13, 0.18, 0.78) if dark else Color(0.42, 0.44, 0.48, 0.62),
			Color(0.42, 0.40, 0.34, 0.65) if dark else Color(0.68, 0.62, 0.46, 0.66), 1, 9, 5, 13),
	}, {
		"font_color": gold if dark else Color(0.99, 0.92, 0.66),
		"font_hover_color": Color(1.0, 0.97, 0.80),
		"font_pressed_color": Color.WHITE,
		"font_disabled_color": Color(0.84, 0.80, 0.70, 0.80),
	})
	_register_btn_var(th, "ButtonSequence", {
		"normal": make_box(Color(0.16, 0.11, 0.24) if dark else Color(0.95, 0.91, 0.98, 0.94),
			Color(0.68, 0.46, 0.94) if dark else Color(0.56, 0.38, 0.76, 0.85), 1, r_btn, 4, 8, 0 if dark else 2, 2),
		"hover": make_box(Color(0.24, 0.16, 0.36) if dark else Color(0.92, 0.86, 0.98, 0.98),
			Color(0.88, 0.68, 1.0) if dark else Color(0.48, 0.28, 0.72), 2, r_btn, 4, 8, 0 if dark else 4, 2),
		"disabled": btn_dis,
	})
	_register_btn_var(th, "ButtonGhost", {
		"normal": make_box(Color(0.095, 0.115, 0.162, 0.72) if dark else Color(0.96, 0.93, 0.87, 0.42),
			Color(0.24, 0.28, 0.38, 0.72) if dark else Color(0.76, 0.64, 0.38, 0.35), 1, r_btn, 3, 6),
		"hover": make_box(Color(0.155, 0.190, 0.265) if dark else Color(0.97, 0.92, 0.79, 0.92),
			Color(0.60, 0.70, 0.86) if dark else Color(0.78, 0.58, 0.20, 0.90), 1, r_btn, 3, 6, 0 if dark else 2),
		"pressed": make_box(Color(0.18, 0.26, 0.36) if dark else Color(0.86, 0.93, 0.97, 0.96),
			Color(0.48, 0.88, 1.0) if dark else Color(0.16, 0.54, 0.74), 1, r_btn, 3, 6),
		"disabled": make_box(Color(0.10, 0.11, 0.15, 0.30) if dark else Color(0.90, 0.88, 0.84, 0.35),
			Color(0.42, 0.40, 0.38, 0.28) if dark else Color(0.72, 0.68, 0.60, 0.28), 1, r_btn, 3, 6),
	})
	_register_btn_var(th, "ButtonHeroCard", {
		"normal": make_box(Color(0.105, 0.128, 0.185, 0.84) if dark else Color(0.99, 0.975, 0.94, 0.92),
			Color(0.26, 0.32, 0.44, 0.80) if dark else Color(0.78, 0.65, 0.40, 0.62), 1, 8, 3, 5, 0 if dark else 2, 2),
		"hover": make_box(Color(0.155, 0.192, 0.275, 0.96) if dark else Color(0.98, 0.94, 0.84, 0.98),
			Color(0.82, 0.70, 0.40) if dark else Color(0.80, 0.58, 0.20), 1, 8, 3, 5, 0 if dark else 4, 2),
		"pressed": make_box(Color(0.20, 0.25, 0.36) if dark else Color(0.95, 0.88, 0.70, 1.0),
			Color(0.95, 0.82, 0.42) if dark else Color(0.76, 0.52, 0.14), 2, 8, 3, 5),
	})
	_register_btn_var(th, "ButtonHeroCardActive", {
		"normal": make_box(Color(0.165, 0.210, 0.310, 0.96) if dark else Color(0.995, 0.962, 0.870, 0.98),
			Color(0.96, 0.82, 0.40) if dark else Color(0.82, 0.58, 0.14), 2, 8, 3, 5, 5, 2),
		"hover": make_box(Color(0.20, 0.25, 0.36, 0.98) if dark else Color(1.0, 0.97, 0.89, 1.0),
			Color(1.0, 0.88, 0.48) if dark else Color(0.86, 0.64, 0.16), 2, 8, 3, 5, 6, 2),
	})
	var glow_hov := make_box(Color(0.32, 0.27, 0.10) if dark else Color(0.99, 0.92, 0.66, 1.0),
		Color(1.0, 0.94, 0.48) if dark else Color(0.86, 0.60, 0.12), 2, r_btn, 4, 8, 6, 2)
	_register_btn_var(th, "ButtonTutorialGlow", {
		"normal": make_box(Color(0.24, 0.20, 0.08) if dark else Color(0.99, 0.94, 0.76, 0.98),
			Color(1.0, 0.88, 0.28) if dark else Color(0.84, 0.58, 0.14), 2, r_btn, 4, 8, 5, 2),
		"hover": glow_hov, "pressed": glow_hov,
	}, {"font_color": Color(1.0, 0.94, 0.55) if dark else Color(0.36, 0.20, 0.02)})
	_register_btn_var(th, "ButtonActive", {
		"normal": make_box(Color(0.18, 0.23, 0.33) if dark else Color(0.98, 0.93, 0.78, 0.98),
			Color(0.95, 0.82, 0.42) if dark else Color(0.82, 0.56, 0.14), 2, r_btn, 4, 8, 4, 2),
		"hover": btn_hov,
	})
	_register_btn_var(th, "ButtonCard", {
		"normal": make_box(Color(0.10, 0.12, 0.18) if dark else Color(0.99, 0.975, 0.94, 0.96),
			Color(0.32, 0.38, 0.50) if dark else Color(0.76, 0.62, 0.34, 0.82), 1, 11, 12, 12, 0 if dark else 4, 2),
		"hover": make_box(Color(0.16, 0.20, 0.30) if dark else Color(0.985, 0.93, 0.80, 0.99),
			Color(0.72, 0.84, 1.0) if dark else Color(0.80, 0.56, 0.16), 2, 11, 12, 12, 0 if dark else 8, 3),
	})
	_register_btn_var(th, "ButtonCardFeatured", {
		"normal": make_box(Color(0.12, 0.15, 0.22) if dark else Color(0.995, 0.96, 0.86, 0.98),
			Color(1.0, 0.88, 0.36) if dark else Color(0.84, 0.58, 0.14), 2, 11, 12, 12, 0 if dark else 6, 3),
		"hover": make_box(Color(0.18, 0.22, 0.32) if dark else Color(1.0, 0.96, 0.82, 1.0),
			Color(1.0, 0.92, 0.48) if dark else Color(0.88, 0.62, 0.14), 2, 11, 12, 12, 0 if dark else 10, 3),
	})

	_register_label_var(th, "LabelSection", FONT_CAPTION, sub)
	_register_label_var(th, "LabelMuted", FONT_CAPTION, muted)
	_register_label_var(th, "LabelHeading", FONT_HEADING, gold)
	_register_label_var(th, "LabelSubheading", FONT_SUBHEADING, gold)
	th.set_stylebox("panel", "TabContainer", make_box(
		Color(0.07, 0.085, 0.12, 0.95) if dark else g_float,
		Color(0.22, 0.27, 0.38) if dark else b_hair, 1, r_btn, 6))
	return th


static func build_ivory_modal_theme(font: Font) -> Theme:
	## Bespoke Warm Museum-Ivory & Gilded-Gold sub-theme exclusively for the Tarot Relic Draft modal.
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = FONT_BODY

	var ink := ivory_col("text")
	var gold := ivory_col("gold")
	var gold_border := Color(0.78, 0.58, 0.22, 0.94)
	var vellum := Color(0.982, 0.965, 0.924, 0.98)
	for ctl: String in ["Label", "Button", "OptionButton", "PopupMenu"]:
		th.set_color("font_color", ctl, ink)
	th.set_color("default_color", "RichTextLabel", ink)
	th.set_color("font_hover_color", "Button", Color(0.06, 0.11, 0.20))
	th.set_color("font_pressed_color", "Button", Color(0.04, 0.08, 0.16))
	th.set_color("font_hover_color", "OptionButton", ink)
	th.set_color("font_hover_color", "PopupMenu", Color(0.06, 0.10, 0.18))
	th.set_stylebox("panel", "PopupMenu", make_box(vellum, gold_border, 1, 9, 6, 8, 10))
	th.set_stylebox("hover", "PopupMenu", make_box(Color(0.94, 0.87, 0.70, 0.95), gold_border, 1, 5, 4, 6))

	_register_panel_var(th, "PanelModal", make_box(vellum, gold_border, 2, 14, 16, 20, 22, 3))
	_register_panel_var(th, "PanelTarotCard", make_box(Color(0.985, 0.966, 0.922, 0.96), Color(0.75, 0.61, 0.34, 0.88), 1, 12, 10, 10, 12, 3))
	_register_panel_var(th, "PanelTarotSelected", make_box(Color(0.996, 0.968, 0.885, 0.99), Color(0.84, 0.60, 0.14), 2, 12, 10, 10, 18, 4))
	_apply_btn_boxes(th, "Button", {
		"normal": make_box(Color(0.995, 0.982, 0.950, 0.96), Color(0.76, 0.66, 0.48, 0.88), 1, 8, 5, 10, 2, 2),
		"hover": make_box(Color(0.985, 0.930, 0.790, 0.99), Color(0.78, 0.56, 0.18), 1, 8, 5, 10, 5, 2),
		"pressed": make_box(Color(0.94, 0.86, 0.67, 1.0), Color(0.68, 0.46, 0.12), 2, 8, 5, 10),
	})
	_register_btn_var(th, "ButtonEndTurn", {
		"normal": make_box(Color(0.11, 0.18, 0.31, 0.97), Color(0.86, 0.69, 0.32), 2, 9, 6, 12, 8, 3),
		"hover": make_box(Color(0.16, 0.26, 0.43, 0.99), Color(0.96, 0.82, 0.44), 2, 9, 6, 12, 10, 3),
		"pressed": make_box(Color(0.20, 0.31, 0.50, 1.0), Color(1.0, 0.90, 0.58), 2, 9, 6, 12, 4, 2),
	}, {"font_color": Color(0.99, 0.92, 0.66), "font_hover_color": Color(1.0, 0.96, 0.76), "font_pressed_color": Color.WHITE})
	_register_label_var(th, "LabelHeading", FONT_HEADING, gold)
	_register_label_var(th, "LabelSubheading", FONT_SUBHEADING, gold)
	return th


static func make_box(
	bg: Color, border: Color, border_w: int, radius: int, pad_v: int, pad_h: int = -1,
	shadow_sz: int = 0, bottom_border_w: int = -1
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	if bottom_border_w > border_w:
		sb.border_width_bottom = bottom_border_w
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.0
	var ph := pad_v if pad_h < 0 else pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.content_margin_left = ph
	sb.content_margin_right = ph
	if shadow_sz > 0:
		sb.shadow_color = Color(0.02, 0.03, 0.05, 0.34)
		sb.shadow_size = shadow_sz
		sb.shadow_offset = Vector2(0, maxf(2.0, float(shadow_sz) * 0.28))
	return sb


static func _set_separator_sb(th: Theme, ctl_type: String, color: Color, horiz: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	if horiz:
		sb.content_margin_top = 1
		sb.content_margin_bottom = 1
	else:
		sb.content_margin_left = 1
		sb.content_margin_right = 1
	th.set_stylebox("separator", ctl_type, sb)


static func _apply_btn_boxes(th: Theme, ctl_type: String, boxes: Dictionary, colors: Dictionary = {}) -> void:
	for state_k: String in boxes.keys():
		th.set_stylebox(state_k, ctl_type, boxes[state_k] as StyleBox)
	for col_k: String in colors.keys():
		th.set_color(col_k, ctl_type, colors[col_k] as Color)


static func _register_btn_var(th: Theme, var_name: String, boxes: Dictionary, colors: Dictionary = {}) -> void:
	th.set_type_variation(var_name, "Button")
	_apply_btn_boxes(th, var_name, boxes, colors)


static func _register_panel_var(th: Theme, var_name: String, sb: StyleBox) -> void:
	th.set_type_variation(var_name, "PanelContainer")
	th.set_stylebox("panel", var_name, sb)


static func _register_label_var(th: Theme, var_name: String, font_sz: int, col_val: Color) -> void:
	th.set_type_variation(var_name, "Label")
	th.set_font_size("font_size", var_name, font_sz)
	th.set_color("font_color", var_name, col_val)


static func configure_bounded_option(opt: OptionButton, min_width: float = 140.0) -> void:
	opt.fit_to_longest_item = false
	opt.clip_text = true
	opt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	opt.custom_minimum_size = Vector2(min_width, 0)


static func configure_clipped_label(lbl: Label, expand: bool = true) -> void:
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if expand:
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL


static func configure_wrapped_label(lbl: Label) -> void:
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL


static func configure_scrollable_rich_text(rtl: RichTextLabel, min_h: float, stretch_ratio: float = 1.0) -> void:
	rtl.bbcode_enabled = true
	rtl.fit_content = false
	rtl.scroll_active = true
	rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rtl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rtl.size_flags_stretch_ratio = stretch_ratio
	rtl.custom_minimum_size = Vector2(0, min_h)
	rtl.add_theme_font_size_override("normal_font_size", FONT_CAPTION)


static func make_label(
	text: String = "", font_sz: int = 0, color_token: String = "",
	node_name: String = "", wrap: bool = false, clip: bool = false
) -> Label:
	var lbl := Label.new()
	if node_name != "":
		lbl.name = node_name
	lbl.text = text
	if font_sz > 0:
		lbl.add_theme_font_size_override("font_size", font_sz)
	if color_token != "":
		bind_color(lbl, color_token)
	if wrap:
		configure_wrapped_label(lbl)
	elif clip:
		configure_clipped_label(lbl, true)
	return lbl


static func make_button(
	text: String, on_press: Callable = Callable(), tip: String = "",
	color_token: String = "", variation: StringName = &"", font_sz: int = 0,
	expand_h: bool = false, node_name: String = ""
) -> Button:
	var btn := Button.new()
	if node_name != "":
		btn.name = node_name
	btn.text = text
	if tip != "":
		btn.tooltip_text = tip
	if variation != &"":
		btn.theme_type_variation = variation
	if font_sz > 0:
		btn.add_theme_font_size_override("font_size", font_sz)
	if color_token != "":
		bind_color(btn, color_token)
	if expand_h:
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if on_press.is_valid():
		btn.pressed.connect(on_press)
	return btn


static func make_section_label(text: String, accent_token: String = "") -> Label:
	var lbl := make_label(text, 0, accent_token)
	lbl.theme_type_variation = &"LabelSection"
	return lbl


static func create_modal(
	parent: Control,
	min_size: Vector2,
	panel_variation: StringName = &"PanelModal",
	backdrop_color: Color = COLOR_BACKDROP,
	visible_on_start: bool = false
) -> Dictionary:
	var backdrop := ColorRect.new()
	backdrop.visible = visible_on_start
	backdrop.color = backdrop_color
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(backdrop)

	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		pad.add_theme_constant_override(side, MODAL_PAD)
	backdrop.add_child(pad)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.add_child(center)

	var panel := PanelContainer.new()
	panel.theme_type_variation = panel_variation
	panel.custom_minimum_size = min_size
	center.add_child(panel)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	panel.add_child(body)
	return {"backdrop": backdrop, "panel": panel, "body": body}
