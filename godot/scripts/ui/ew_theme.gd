class_name EWTheme
extends RefCounted

## ELEMENT WARS v5 - Museum-Grade Dual-Theme Design Token & Typography Engine
## Bundles SIL OFL 1.1 static-weight typefaces (zero accidental ExtraLight 200 defaults):
##   - Display / Crest : Cinzel Bold/SemiBold -> Noto Serif TC SemiBold
##   - Serif / Titles  : Noto Serif TC SemiBold (600)
##   - UI Body / HUD   : Noto Sans TC Medium (500)
##   - Bold / Numerals : Noto Sans TC Bold (700)
## Paired with supersampled cotton-vellum & Prussian-lacquer antique-brass 9-slice plates.

enum Mode {
	ATELIER_LIGHT = 0,
	BLUEPRINT_DARK = 1,
}

static var active_mode: int = Mode.ATELIER_LIGHT

const COLOR_BACKDROP := Color(0.05, 0.06, 0.10, 0.56)
const COLOR_BACKDROP_WELCOME := Color(0.06, 0.07, 0.10, 0.28)
const COLOR_BACKDROP_LIGHT := Color(0.05, 0.06, 0.10, 0.44)

const FONT_DISPLAY := 38
const FONT_HEADING := 24
const FONT_SUBHEADING := 18
const FONT_TITLE := 15
const FONT_BODY := 14
const FONT_SMALL := 13
const FONT_CAPTION := 12
const FONT_MICRO := 11
const MODAL_PAD := 20

const TOKENS_LIGHT: Dictionary = {
	"bg": Color(0.955, 0.932, 0.882),
	"text": Color(0.086, 0.125, 0.192),
	"subtle": Color(0.20, 0.26, 0.35),
	"muted": Color(0.36, 0.40, 0.46),
	"gold": Color(0.51, 0.32, 0.02),
	"gold_bright": Color(0.92, 0.76, 0.36),
	"gold_on_dark": Color(0.96, 0.84, 0.48),
	"amber": Color(0.68, 0.30, 0.02),
	"cyan": Color(0.04, 0.40, 0.58),
	"sky": Color(0.10, 0.35, 0.56),
	"success": Color(0.07, 0.44, 0.22),
	"danger": Color(0.68, 0.12, 0.20),
	"purple": Color(0.36, 0.18, 0.58),
	"fire": Color(0.76, 0.24, 0.04),
	"frost": Color(0.04, 0.44, 0.64),
	"spark": Color(0.56, 0.34, 0.01),
	"blight": Color(0.09, 0.46, 0.18),
	"rift": Color(0.70, 0.10, 0.26),
	"brittle": Color(0.68, 0.14, 0.36),
	"ink_on_dark": Color(0.96, 0.94, 0.88),
	"muted_on_dark": Color(0.72, 0.77, 0.85),
}

const TOKENS_IVORY: Dictionary = {
	"text": Color(0.086, 0.125, 0.192),
	"subtle": Color(0.22, 0.28, 0.38),
	"muted": Color(0.38, 0.42, 0.49),
	"gold": Color(0.52, 0.31, 0.02),
	"cyan": Color(0.04, 0.39, 0.58),
	"success": Color(0.06, 0.43, 0.21),
	"danger": Color(0.70, 0.11, 0.23),
}

const TOKENS_DARK: Dictionary = {
	"bg": Color(0.055, 0.068, 0.098),
	"text": Color(0.94, 0.96, 0.99),
	"subtle": Color(0.76, 0.83, 0.92),
	"muted": Color(0.59, 0.67, 0.78),
	"gold": Color(0.98, 0.86, 0.44),
	"gold_bright": Color(1.0, 0.90, 0.52),
	"gold_on_dark": Color(0.98, 0.86, 0.46),
	"amber": Color(1.0, 0.70, 0.38),
	"cyan": Color(0.48, 0.90, 1.0),
	"sky": Color(0.66, 0.84, 0.97),
	"success": Color(0.44, 0.92, 0.58),
	"danger": Color(1.0, 0.52, 0.56),
	"purple": Color(0.86, 0.68, 1.0),
	"fire": Color(1.0, 0.54, 0.26),
	"frost": Color(0.44, 0.92, 1.0),
	"spark": Color(1.0, 0.90, 0.34),
	"blight": Color(0.46, 0.94, 0.40),
	"rift": Color(1.0, 0.46, 0.68),
	"brittle": Color(1.0, 0.48, 0.74),
	"ink_on_dark": Color(0.96, 0.94, 0.88),
	"muted_on_dark": Color(0.70, 0.76, 0.86),
}

const FONT_CINZEL_SEMI := "res://assets/fonts/Cinzel_SemiBold.ttf"
const FONT_CINZEL_BOLD := "res://assets/fonts/Cinzel_Bold.ttf"
const FONT_SANS_MED := "res://assets/fonts/NotoSansTC_Medium.ttf"
const FONT_SANS_BOLD := "res://assets/fonts/NotoSansTC_Bold.ttf"
const FONT_SERIF_SEMI := "res://assets/fonts/NotoSerifTC_SemiBold.ttf"

const UI_PANEL_VELLUM := "res://assets/papercraft/ui/ui_panel_vellum_9slice.png"
const UI_PANEL_LACQUER := "res://assets/papercraft/ui/ui_panel_lacquer_9slice.png"
const UI_ENDTURN_SEAL := "res://assets/papercraft/ui/ui_endturn_seal_9slice.png"
const UI_CREST_DIVIDER := "res://assets/papercraft/ui/ui_crest_divider.png"
const UI_CORNER_ORNAMENT := "res://assets/papercraft/ui/ui_corner_ornament.png"

static var _cached_ui_font: Font = null
static var _cached_bold_font: Font = null
static var _cached_serif_font: Font = null
static var _cached_display_font: Font = null
static var _cached_display_semi_font: Font = null
static var _tex_cache: Dictionary = {}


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
	elif prop == "modulate":
		ctrl.modulate = col(token)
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
		elif prop == "modulate":
			(node as Control).modulate = col(tok)
		else:
			(node as Control).add_theme_color_override(prop, col(tok))
	if node is Button and node.has_meta("_ew_icon_token"):
		var itok := String(node.get_meta("_ew_icon_token"))
		var ic := col(itok)
		var bt := node as Button
		bt.add_theme_color_override("icon_normal_color", ic)
		bt.add_theme_color_override(
			"icon_hover_color",
			ic.lightened(0.18) if active_mode == Mode.BLUEPRINT_DARK else ic.darkened(0.12)
		)
		bt.add_theme_color_override("icon_pressed_color", Color.WHITE)
		bt.add_theme_color_override(
			"icon_disabled_color",
			Color(0.56, 0.62, 0.72, 0.68) if active_mode == Mode.BLUEPRINT_DARK else Color(0.45, 0.43, 0.39, 0.70)
		)
	for ch in node.get_children():
		apply_bound_colors(ch)


static func _load_font_file(path: String) -> FontFile:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as FontFile


static func _make_font_var(base: Font, fallbacks: Array[Font], glyph_spacing: int = 0) -> Font:
	var fv := FontVariation.new()
	fv.base_font = base
	if not fallbacks.is_empty():
		fv.fallbacks = fallbacks
	if glyph_spacing != 0:
		fv.spacing_glyph = glyph_spacing
	return fv


static func create_ui_font() -> Font:
	## Primary crisp sans-serif UI font (Noto Sans TC Medium 500 -> Serif fallback).
	if _cached_ui_font != null:
		return _cached_ui_font
	var sans := _load_font_file(FONT_SANS_MED)
	var serif := _load_font_file(FONT_SERIF_SEMI)
	if sans != null:
		var fbs: Array[Font] = []
		if serif != null:
			fbs.append(serif)
		_cached_ui_font = _make_font_var(sans, fbs, 0)
		return _cached_ui_font
	var sys_f := SystemFont.new()
	sys_f.font_names = PackedStringArray(["Noto Sans CJK TC", "PingFang TC", "Microsoft JhengHei", "Sans-Serif"])
	_cached_ui_font = sys_f
	return sys_f


static func create_bold_font() -> Font:
	## Crisp Bold 700 font for numerals, active buttons, badges, keycaps & emphasis.
	if _cached_bold_font != null:
		return _cached_bold_font
	var bold := _load_font_file(FONT_SANS_BOLD)
	if bold != null:
		var fbs: Array[Font] = [create_ui_font()]
		_cached_bold_font = _make_font_var(bold, fbs, 0)
		return _cached_bold_font
	return create_ui_font()


static func create_serif_font() -> Font:
	## Aristocratic SemiBold 600 serif for hero names, relic card titles, stage names & banners.
	if _cached_serif_font != null:
		return _cached_serif_font
	var serif := _load_font_file(FONT_SERIF_SEMI)
	if serif != null:
		var fbs: Array[Font] = [create_ui_font()]
		_cached_serif_font = _make_font_var(serif, fbs, 0)
		return _cached_serif_font
	return create_bold_font()


static func create_display_font() -> Font:
	## Engraved Roman Display Serif (Cinzel Bold 700 + wide tracking -> Noto Serif TC SemiBold).
	if _cached_display_font != null:
		return _cached_display_font
	var cin := _load_font_file(FONT_CINZEL_BOLD)
	var serif := _load_font_file(FONT_SERIF_SEMI)
	if cin != null:
		var fbs: Array[Font] = []
		if serif != null:
			fbs.append(serif)
		fbs.append(create_bold_font())
		_cached_display_font = _make_font_var(cin, fbs, 2)
		return _cached_display_font
	return create_serif_font()


static func create_display_semi_font() -> Font:
	if _cached_display_semi_font != null:
		return _cached_display_semi_font
	var cin := _load_font_file(FONT_CINZEL_SEMI)
	var serif := _load_font_file(FONT_SERIF_SEMI)
	if cin != null:
		var fbs: Array[Font] = []
		if serif != null:
			fbs.append(serif)
		fbs.append(create_ui_font())
		_cached_display_semi_font = _make_font_var(cin, fbs, 1)
		return _cached_display_semi_font
	return create_serif_font()


static func create_num_font() -> Font:
	return create_bold_font()


static func load_ui_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var t := load(path) as Texture2D
	if t != null:
		_tex_cache[path] = t
	return t


static func _make_9slice(path: String, pad_v: int, pad_h: int, margin: float = 16.0, fallback: StyleBox = null) -> StyleBox:
	var tex := load_ui_tex(path)
	if tex == null:
		return fallback if fallback != null else make_box(Color(0.97, 0.95, 0.90, 0.96), Color(0.74, 0.56, 0.26, 0.92), 1, 10, pad_v, pad_h, 8)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = margin
	sb.texture_margin_right = margin
	sb.texture_margin_top = margin
	sb.texture_margin_bottom = margin
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return sb


static func _make_9slice_tinted(path: String, tint: Color, pad_v: int, pad_h: int, margin: float = 16.0) -> StyleBox:
	var sb := _make_9slice(path, pad_v, pad_h, margin)
	if sb is StyleBoxTexture:
		(sb as StyleBoxTexture).modulate_color = tint
	return sb


static func build_theme(font: Font, mode: int = Mode.ATELIER_LIGHT) -> Theme:
	active_mode = mode
	return _build_mode_theme(font, mode == Mode.BLUEPRINT_DARK)


static func _build_mode_theme(font: Font, dark: bool) -> Theme:
	var th := Theme.new()
	var f_bold := create_bold_font()
	var f_serif := create_serif_font()
	var f_disp := create_display_font()
	th.default_font = font
	th.default_font_size = FONT_BODY

	var txt := col("text")
	var sub := col("subtle")
	var muted := col("muted")
	var gold := col("gold")
	th.set_color("font_color", "Label", txt)
	th.set_color("default_color", "RichTextLabel", txt)
	th.set_font("bold_font", "RichTextLabel", f_bold)
	th.set_constant("line_separation", "RichTextLabel", 4)
	th.set_constant("line_spacing", "Label", 2)
	th.set_color("font_color", "Button", txt)
	th.set_color("font_hover_color", "Button", Color(1.0, 0.96, 0.86) if dark else Color(0.04, 0.08, 0.14))
	th.set_color("font_pressed_color", "Button", Color.WHITE if dark else Color(0.03, 0.06, 0.12))
	th.set_color("font_disabled_color", "Button", Color(0.54, 0.60, 0.70, 0.78) if dark else Color(0.42, 0.40, 0.36, 0.76))
	th.set_constant("h_separation", "Button", 5)

	var r_btn := 7
	var b_gold := Color(0.86, 0.69, 0.34, 0.95) if dark else Color(0.72, 0.54, 0.22, 0.95)
	var b_soft := Color(0.32, 0.39, 0.52, 0.85) if dark else Color(0.72, 0.58, 0.34, 0.68)

	# Styled dropdowns, menus, inputs, checkboxes, sliders, tabs & tooltips
	for ctl: String in ["OptionButton", "CheckButton", "CheckBox", "LineEdit", "PopupMenu"]:
		th.set_color("font_color", ctl, txt)
	th.set_color("font_hover_color", "OptionButton", Color(1.0, 0.96, 0.86) if dark else Color(0.04, 0.08, 0.14))
	th.set_color("font_hover_color", "PopupMenu", Color(1.0, 0.96, 0.86) if dark else Color(0.04, 0.08, 0.14))
	th.set_stylebox("panel", "PopupMenu", _make_9slice(UI_PANEL_LACQUER if dark else UI_PANEL_VELLUM, 6, 8, 14.0))
	th.set_stylebox("hover", "PopupMenu", make_box(
		Color(0.20, 0.28, 0.42, 0.96) if dark else Color(0.95, 0.87, 0.68, 0.96), b_gold, 1, 5, 4, 8
	))
	th.set_stylebox("normal", "LineEdit", make_box(
		Color(0.09, 0.11, 0.16, 0.96) if dark else Color(0.995, 0.986, 0.962, 0.98), b_soft, 1, 6, 4, 8
	))
	th.set_stylebox("focus", "LineEdit", make_box(
		Color(0.11, 0.14, 0.21, 0.98) if dark else Color.WHITE, b_gold, 2, 6, 4, 8
	))
	th.set_stylebox("slider", "HSlider", make_box(
		Color(0.14, 0.18, 0.26) if dark else Color(0.84, 0.78, 0.66), b_soft, 1, 4, 3, 0
	))
	th.set_stylebox("grabber_area", "HSlider", make_box(
		Color(0.88, 0.70, 0.32) if dark else Color(0.74, 0.54, 0.18), Color.TRANSPARENT, 0, 4, 3, 0
	))
	_set_separator_sb(th, "HSeparator", Color(0.82, 0.66, 0.34, 0.32) if dark else Color(0.70, 0.54, 0.26, 0.38), true)
	_set_separator_sb(th, "VSeparator", Color(0.82, 0.66, 0.34, 0.34) if dark else Color(0.70, 0.54, 0.26, 0.44), false)

	# Bespoke Luxury Tooltip (Prussian Lacquer + Champagne Gold Rim + Crisp Sans)
	th.set_stylebox("panel", "TooltipPanel", _make_9slice(UI_PANEL_LACQUER, 8, 12, 14.0))
	th.set_color("font_color", "TooltipLabel", Color(0.97, 0.94, 0.87))
	th.set_font("font", "TooltipLabel", font)
	th.set_font_size("font_size", "TooltipLabel", FONT_CAPTION)

	# Slim golden ScrollBar
	var sb_track := make_box(Color(0.06, 0.08, 0.12, 0.25) if dark else Color(0.78, 0.72, 0.60, 0.22), Color.TRANSPARENT, 0, 3, 0, 0)
	var sb_grab := make_box(Color(0.70, 0.58, 0.34, 0.62) if dark else Color(0.68, 0.52, 0.26, 0.55), Color.TRANSPARENT, 0, 3, 0, 0)
	var sb_grab_hi := make_box(Color(0.90, 0.74, 0.38, 0.88) if dark else Color(0.72, 0.52, 0.18, 0.82), Color.TRANSPARENT, 0, 3, 0, 0)
	for st_name: String in ["VScrollBar", "HScrollBar"]:
		th.set_stylebox("scroll", st_name, sb_track)
		th.set_stylebox("grabber", st_name, sb_grab)
		th.set_stylebox("grabber_highlight", st_name, sb_grab_hi)
		th.set_stylebox("grabber_pressed", st_name, sb_grab_hi)

	# 9-slice Panel Variations (using crisp antique-brass plates with generous safe margins)
	var plate_main := UI_PANEL_LACQUER if dark else UI_PANEL_VELLUM
	th.set_stylebox("panel", "PanelContainer", _make_9slice(plate_main, 7, 10, 16.0))
	_register_panel_var(th, "PanelStrip", _make_9slice(plate_main, 4, 10, 14.0))
	_register_panel_var(th, "PanelRibbon", _make_9slice(plate_main, 5, 9, 14.0))
	_register_panel_var(th, "PanelFloat", _make_9slice(plate_main, 7, 10, 16.0))
	_register_panel_var(th, "PanelDock", _make_9slice(plate_main, 7, 13, 16.0))
	_register_panel_var(th, "PanelModal", _make_9slice(plate_main, 18, 22, 18.0))
	_register_panel_var(th, "PanelModalInfo", _make_9slice(plate_main, 18, 22, 18.0))
	_register_panel_var(th, "PanelModalSuccess", _make_9slice(plate_main, 18, 22, 18.0))
	_register_panel_var(th, "PanelCoach", _make_9slice(plate_main, 8, 12, 16.0))
	_register_panel_var(th, "PanelBanner", _make_9slice(UI_ENDTURN_SEAL, 9, 26, 16.0))
	_register_panel_var(th, "PanelLacquer", _make_9slice(UI_PANEL_LACQUER, 5, 9, 14.0))
	_register_panel_var(th, "PanelHeaderStrip", make_box(
		Color(0.11, 0.16, 0.25, 0.96), Color(0.82, 0.65, 0.32, 0.72), 1, 6, 3, 8
	))
	_register_panel_var(th, "PanelHeaderDanger", make_box(
		Color(0.36, 0.09, 0.14, 0.96), Color(0.88, 0.48, 0.42, 0.80), 1, 6, 3, 8
	))
	_register_panel_var(th, "PanelChip", make_box(
		Color(0.14, 0.19, 0.29, 0.92) if dark else Color(0.92, 0.88, 0.78, 0.90),
		Color(0.76, 0.60, 0.30, 0.62), 1, 5, 2, 6
	))
	_register_panel_var(th, "PanelKeycap", make_box(
		Color(0.09, 0.13, 0.21, 0.96), Color(0.86, 0.69, 0.35, 0.88), 1, 4, 1, 4, 0, 2
	))
	_register_panel_var(th, "PanelTarotCard", _make_9slice(UI_PANEL_VELLUM, 12, 12, 16.0))
	_register_panel_var(th, "PanelTarotSelected", _make_9slice_tinted(
		UI_PANEL_VELLUM, Color(1.02, 0.99, 0.90, 1.0), 12, 12, 16.0
	))
	if not dark:
		th.set_stylebox("panel", "PanelTarotSelected", make_box(
			Color(0.998, 0.976, 0.905, 0.99), Color(0.82, 0.56, 0.12, 1.0), 2, 12, 12, 12, 18, 4
		))

	# Buttons — sculpted tactile borders & legible disabled state
	var btn_norm := make_box(
		Color(0.13, 0.17, 0.25, 0.95) if dark else Color(0.992, 0.980, 0.950, 0.97),
		Color(0.36, 0.44, 0.58) if dark else Color(0.72, 0.56, 0.28, 0.78), 1, r_btn, 5, 10, 0 if dark else 2, 2
	)
	var btn_hov := make_box(
		Color(0.20, 0.27, 0.39) if dark else Color(0.985, 0.928, 0.782, 0.99),
		Color(0.92, 0.76, 0.38) if dark else Color(0.76, 0.53, 0.14), 1, r_btn, 5, 10, 0 if dark else 4, 2
	)
	var btn_prs := make_box(
		Color(0.28, 0.35, 0.49) if dark else Color(0.93, 0.84, 0.63, 1.0),
		Color(1.0, 0.88, 0.46) if dark else Color(0.66, 0.44, 0.10), 2, r_btn, 5, 10
	)
	var btn_dis := make_box(
		Color(0.09, 0.11, 0.15, 0.78) if dark else Color(0.90, 0.87, 0.80, 0.82),
		Color(0.22, 0.26, 0.34) if dark else Color(0.70, 0.65, 0.55, 0.62), 1, r_btn, 5, 10
	)
	_apply_btn_boxes(th, "Button", {
		"normal": btn_norm, "hover": btn_hov, "pressed": btn_prs, "disabled": btn_dis,
		"focus": make_box(Color(0, 0, 0, 0), b_gold, 1, r_btn, 5, 10),
	})

	_register_btn_var(th, "ButtonEndTurn", {
		"normal": _make_9slice(UI_ENDTURN_SEAL, 6, 16, 16.0),
		"hover": _make_9slice_tinted(UI_ENDTURN_SEAL, Color(1.16, 1.14, 1.06, 1.0), 6, 16, 16.0),
		"pressed": _make_9slice_tinted(UI_ENDTURN_SEAL, Color(0.92, 0.90, 0.86, 1.0), 6, 16, 16.0),
		"disabled": make_box(Color(0.24, 0.27, 0.34, 0.86), Color(0.58, 0.52, 0.40, 0.72), 1, 9, 6, 16),
	}, {
		"font_color": Color(1.0, 0.90, 0.58),
		"font_hover_color": Color(1.0, 0.97, 0.82),
		"font_pressed_color": Color.WHITE,
		"font_disabled_color": Color(0.84, 0.82, 0.76, 0.88),
	})
	_register_btn_var(th, "ButtonSequence", {
		"normal": make_box(Color(0.20, 0.13, 0.32, 0.96), Color(0.76, 0.56, 0.96, 0.92), 1, 8, 5, 10, 2, 2),
		"hover": make_box(Color(0.28, 0.18, 0.44, 0.99), Color(0.92, 0.76, 1.0, 1.0), 2, 8, 5, 10, 5, 2),
		"pressed": make_box(Color(0.16, 0.10, 0.26, 1.0), Color(0.95, 0.82, 1.0), 2, 8, 5, 10),
		"disabled": btn_dis,
	}, {
		"font_color": Color(0.96, 0.90, 1.0),
		"font_hover_color": Color.WHITE,
		"font_disabled_color": Color(0.52, 0.48, 0.56, 0.78),
	})
	_register_btn_var(th, "ButtonGhost", {
		"normal": make_box(
			Color(0.11, 0.14, 0.20, 0.76) if dark else Color(0.96, 0.93, 0.86, 0.38),
			Color(0.30, 0.36, 0.48, 0.72) if dark else Color(0.72, 0.58, 0.32, 0.36), 1, r_btn, 4, 8
		),
		"hover": make_box(
			Color(0.19, 0.25, 0.36) if dark else Color(0.97, 0.91, 0.76, 0.96),
			Color(0.84, 0.70, 0.38) if dark else Color(0.76, 0.53, 0.16, 0.95), 1, r_btn, 4, 8, 0 if dark else 2
		),
		"pressed": make_box(
			Color(0.16, 0.29, 0.42) if dark else Color(0.12, 0.21, 0.35, 0.96),
			Color(0.52, 0.90, 1.0) if dark else Color(0.88, 0.71, 0.34), 1, r_btn, 4, 8
		),
		"disabled": make_box(
			Color(0.10, 0.12, 0.16, 0.34) if dark else Color(0.89, 0.86, 0.79, 0.44),
			Color(0.42, 0.42, 0.44, 0.30) if dark else Color(0.68, 0.62, 0.50, 0.34), 1, r_btn, 4, 8
		),
	}, {
		"font_pressed_color": Color(1.0, 0.95, 0.76),
		"icon_pressed_color": Color(1.0, 0.92, 0.58),
	})
	_register_btn_var(th, "ButtonSkillTile", {
		"normal": make_box(
			Color(0.11, 0.14, 0.21, 0.92) if dark else Color(0.992, 0.978, 0.946, 0.96),
			Color(0.32, 0.39, 0.52, 0.86) if dark else Color(0.74, 0.59, 0.32, 0.76), 1, 9, 4, 8, 0 if dark else 2, 2
		),
		"hover": make_box(
			Color(0.18, 0.24, 0.35, 0.98) if dark else Color(0.996, 0.952, 0.835, 1.0),
			Color(0.94, 0.80, 0.40) if dark else Color(0.80, 0.56, 0.14), 2, 9, 4, 8, 6, 3
		),
		"pressed": make_box(
			Color(0.24, 0.31, 0.45) if dark else Color(0.94, 0.85, 0.64),
			Color(1.0, 0.88, 0.46) if dark else Color(0.68, 0.46, 0.10), 2, 9, 4, 8
		),
		"disabled": make_box(
			Color(0.08, 0.10, 0.14, 0.68) if dark else Color(0.90, 0.87, 0.80, 0.72),
			Color(0.20, 0.24, 0.32, 0.62) if dark else Color(0.70, 0.65, 0.55, 0.52), 1, 9, 4, 8
		),
	})
	_register_btn_var(th, "ButtonSkillTileActive", {
		"normal": make_box(
			Color(0.12, 0.20, 0.33, 0.98), Color(0.95, 0.79, 0.36), 2, 9, 4, 8, 8, 3
		),
		"hover": make_box(
			Color(0.16, 0.26, 0.42, 1.0), Color(1.0, 0.88, 0.48), 2, 9, 4, 8, 10, 3
		),
		"pressed": make_box(
			Color(0.10, 0.17, 0.28, 1.0), Color(1.0, 0.94, 0.62), 2, 9, 4, 8
		),
	}, {"font_color": Color(1.0, 0.94, 0.72), "font_hover_color": Color.WHITE})
	_register_btn_var(th, "ButtonHeroCard", {
		"normal": make_box(
			Color(0.11, 0.14, 0.21, 0.90) if dark else Color(0.992, 0.978, 0.946, 0.96),
			Color(0.30, 0.36, 0.48, 0.82) if dark else Color(0.75, 0.61, 0.34, 0.66), 1, 8, 3, 5, 0 if dark else 2, 2
		),
		"hover": make_box(
			Color(0.17, 0.22, 0.32, 0.98) if dark else Color(0.996, 0.948, 0.830, 0.99),
			Color(0.90, 0.75, 0.38) if dark else Color(0.80, 0.56, 0.14), 1, 8, 3, 5, 5, 2
		),
		"pressed": make_box(
			Color(0.22, 0.28, 0.40) if dark else Color(0.94, 0.86, 0.67),
			Color(0.96, 0.82, 0.40) if dark else Color(0.72, 0.48, 0.10), 2, 8, 3, 5
		),
	})
	_register_btn_var(th, "ButtonHeroCardActive", {
		"normal": make_box(
			Color(0.15, 0.22, 0.36, 0.98), Color(0.94, 0.78, 0.34), 2, 8, 3, 5, 7, 3
		),
		"hover": make_box(
			Color(0.19, 0.27, 0.43, 1.0), Color(1.0, 0.88, 0.46), 2, 8, 3, 5, 8, 3
		),
	}, {"font_color": Color(1.0, 0.94, 0.74)})
	var glow_hov := make_box(
		Color(0.36, 0.28, 0.08) if dark else Color(1.0, 0.91, 0.58, 1.0),
		Color(1.0, 0.92, 0.44) if dark else Color(0.86, 0.56, 0.08), 2, r_btn, 5, 10, 8, 3
	)
	_register_btn_var(th, "ButtonTutorialGlow", {
		"normal": make_box(
			Color(0.28, 0.21, 0.06) if dark else Color(1.0, 0.94, 0.70, 0.99),
			Color(1.0, 0.86, 0.26) if dark else Color(0.84, 0.54, 0.10), 2, r_btn, 5, 10, 7, 3
		),
		"hover": glow_hov, "pressed": glow_hov,
	}, {"font_color": Color(1.0, 0.95, 0.62) if dark else Color(0.28, 0.16, 0.02)})
	_register_btn_var(th, "ButtonActive", {
		"normal": make_box(
			Color(0.13, 0.21, 0.34, 0.98), Color(0.95, 0.80, 0.38), 2, r_btn, 5, 10, 6, 3
		),
		"hover": make_box(
			Color(0.17, 0.27, 0.43, 1.0), Color(1.0, 0.88, 0.48), 2, r_btn, 5, 10, 8, 3
		),
	}, {"font_color": Color(1.0, 0.94, 0.72), "font_hover_color": Color.WHITE})
	_register_btn_var(th, "ButtonCard", {
		"normal": make_box(
			Color(0.10, 0.13, 0.20, 0.96) if dark else Color(0.995, 0.982, 0.952, 0.98),
			Color(0.36, 0.43, 0.56, 0.88) if dark else Color(0.75, 0.60, 0.32, 0.85), 1, 11, 12, 14, 4, 3
		),
		"hover": make_box(
			Color(0.16, 0.22, 0.34) if dark else Color(0.996, 0.948, 0.828, 1.0),
			Color(0.84, 0.90, 1.0) if dark else Color(0.80, 0.55, 0.12), 2, 11, 12, 14, 10, 3
		),
	})
	_register_btn_var(th, "ButtonCardFeatured", {
		"normal": make_box(
			Color(0.12, 0.18, 0.30, 0.98), Color(0.92, 0.76, 0.36), 2, 11, 12, 14, 10, 4
		),
		"hover": make_box(
			Color(0.17, 0.25, 0.41, 1.0), Color(1.0, 0.88, 0.46), 2, 11, 12, 14, 14, 4
		),
	}, {"font_color": Color(1.0, 0.94, 0.76), "font_hover_color": Color.WHITE})
	_register_btn_var(th, "ButtonTabActive", {
		"normal": _make_9slice(UI_ENDTURN_SEAL, 5, 12, 14.0),
		"hover": _make_9slice_tinted(UI_ENDTURN_SEAL, Color(1.12, 1.10, 1.05), 5, 12, 14.0),
		"pressed": _make_9slice(UI_ENDTURN_SEAL, 5, 12, 14.0),
	}, {"font_color": Color(1.0, 0.90, 0.58), "font_hover_color": Color(1.0, 0.97, 0.84)})

	_register_label_var(th, "LabelSection", FONT_CAPTION, sub, f_bold)
	_register_label_var(th, "LabelMuted", FONT_CAPTION, muted, font)
	_register_label_var(th, "LabelHeading", FONT_HEADING, gold, f_disp)
	_register_label_var(th, "LabelSubheading", FONT_SUBHEADING, gold, f_serif)
	_register_label_var(th, "LabelDisplay", FONT_DISPLAY, gold, f_disp)
	_register_label_var(th, "LabelNum", FONT_BODY, txt, f_bold)
	_register_label_var(th, "LabelMicro", FONT_MICRO, sub, f_bold)

	th.set_stylebox("panel", "TabContainer", _make_9slice(plate_main, 6, 8, 14.0))
	th.set_stylebox("tab_selected", "TabContainer", make_box(
		Color(0.14, 0.22, 0.36, 0.98), b_gold, 1, 6, 5, 10
	))
	th.set_stylebox("tab_unselected", "TabContainer", make_box(
		Color(0.09, 0.12, 0.18, 0.80) if dark else Color(0.92, 0.88, 0.80, 0.86), b_soft, 1, 6, 5, 10
	))
	th.set_color("font_selected_color", "TabContainer", Color(1.0, 0.92, 0.62))
	th.set_color("font_unselected_color", "TabContainer", sub)
	return th


static func build_ivory_modal_theme(font: Font) -> Theme:
	var th := Theme.new()
	var f_bold := create_bold_font()
	var f_serif := create_serif_font()
	var f_disp := create_display_font()
	th.default_font = font
	th.default_font_size = FONT_BODY

	var ink := ivory_col("text")
	var gold := ivory_col("gold")
	var gold_border := Color(0.76, 0.56, 0.20, 0.96)
	for ctl: String in ["Label", "Button", "OptionButton", "PopupMenu"]:
		th.set_color("font_color", ctl, ink)
	th.set_color("default_color", "RichTextLabel", ink)
	th.set_font("bold_font", "RichTextLabel", f_bold)
	th.set_constant("line_separation", "RichTextLabel", 4)
	th.set_color("font_hover_color", "Button", Color(0.05, 0.09, 0.16))
	th.set_color("font_pressed_color", "Button", Color(0.03, 0.06, 0.12))
	th.set_color("font_hover_color", "OptionButton", ink)
	th.set_color("font_hover_color", "PopupMenu", Color(0.05, 0.09, 0.16))
	th.set_stylebox("panel", "PopupMenu", _make_9slice(UI_PANEL_VELLUM, 6, 8, 14.0))
	th.set_stylebox("hover", "PopupMenu", make_box(Color(0.95, 0.87, 0.68, 0.96), gold_border, 1, 5, 4, 8))

	_register_panel_var(th, "PanelModal", _make_9slice(UI_PANEL_VELLUM, 18, 24, 18.0))
	_register_panel_var(th, "PanelTarotCard", _make_9slice(UI_PANEL_VELLUM, 12, 12, 16.0))
	_register_panel_var(th, "PanelTarotSelected", make_box(
		Color(0.998, 0.974, 0.896, 0.99), Color(0.84, 0.58, 0.12), 2, 12, 12, 12, 20, 4
	))
	_apply_btn_boxes(th, "Button", {
		"normal": make_box(Color(0.995, 0.982, 0.950, 0.98), Color(0.72, 0.58, 0.34, 0.88), 1, 8, 6, 12, 2, 2),
		"hover": make_box(Color(0.988, 0.930, 0.785, 1.0), Color(0.78, 0.54, 0.14), 1, 8, 6, 12, 5, 2),
		"pressed": make_box(Color(0.93, 0.84, 0.64, 1.0), Color(0.66, 0.44, 0.10), 2, 8, 6, 12),
	})
	_register_btn_var(th, "ButtonEndTurn", {
		"normal": _make_9slice(UI_ENDTURN_SEAL, 7, 16, 16.0),
		"hover": _make_9slice_tinted(UI_ENDTURN_SEAL, Color(1.16, 1.14, 1.06, 1.0), 7, 16, 16.0),
		"pressed": _make_9slice_tinted(UI_ENDTURN_SEAL, Color(0.92, 0.90, 0.86, 1.0), 7, 16, 16.0),
	}, {"font_color": Color(1.0, 0.91, 0.58), "font_hover_color": Color(1.0, 0.97, 0.82), "font_pressed_color": Color.WHITE})
	_register_label_var(th, "LabelHeading", FONT_HEADING, gold, f_disp)
	_register_label_var(th, "LabelSubheading", FONT_SUBHEADING, gold, f_serif)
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
		sb.shadow_color = Color(0.02, 0.04, 0.08, 0.30)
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


static func _register_label_var(th: Theme, var_name: String, font_sz: int, col_val: Color, f_override: Font = null) -> void:
	th.set_type_variation(var_name, "Label")
	th.set_font_size("font_size", var_name, font_sz)
	th.set_color("font_color", var_name, col_val)
	if f_override != null:
		th.set_font("font", var_name, f_override)


static func configure_bounded_option(opt: OptionButton, min_width: float = 148.0) -> void:
	opt.fit_to_longest_item = false
	opt.clip_text = true
	opt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	opt.custom_minimum_size = Vector2(min_width, 0)
	opt.add_theme_font_override("font", create_bold_font())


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
	rtl.add_theme_font_size_override("bold_font_size", FONT_CAPTION)
	rtl.add_theme_font_override("bold_font", create_bold_font())
	rtl.add_theme_constant_override("line_separation", 4)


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
