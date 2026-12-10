class_name EWTheme
extends RefCounted

## ELEMENT WARS v5 - Dual-Theme Design Token Engine & Responsive Layout Helpers
## Supports ATELIER_LIGHT (Sunlit Warm Ivory Cotton Paper × Prussian Ink × Champagne Gold, default)
## and BLUEPRINT_DARK (High-Contrast Obsidian Tactical Blueprint when schematic skin is active).

enum Mode {
	ATELIER_LIGHT = 0,
	BLUEPRINT_DARK = 1,
}

static var active_mode: int = Mode.ATELIER_LIGHT

# Legacy public constants preserved for backwards compatibility across modals/tests
const COLOR_BG := Color(0.92, 0.88, 0.80)
const COLOR_BACKDROP := Color(0.08, 0.10, 0.15, 0.68)
const COLOR_BACKDROP_LIGHT := Color(0.08, 0.10, 0.15, 0.52)

const COLOR_TEXT := Color(0.11, 0.16, 0.23)
const COLOR_TEXT_SUBTLE := Color(0.28, 0.35, 0.44)
const COLOR_TEXT_MUTED := Color(0.42, 0.47, 0.54)

const COLOR_ACCENT_GOLD := Color(0.64, 0.38, 0.02)
const COLOR_ACCENT_AMBER := Color(0.76, 0.34, 0.06)
const COLOR_ACCENT_CYAN := Color(0.05, 0.43, 0.64)
const COLOR_ACCENT_SKY := Color(0.14, 0.40, 0.62)
const COLOR_ACCENT_SUCCESS := Color(0.09, 0.48, 0.26)
const COLOR_ACCENT_DANGER := Color(0.77, 0.12, 0.28)
const COLOR_ACCENT_PURPLE := Color(0.44, 0.23, 0.64)

const FONT_HEADING := 21
const FONT_SUBHEADING := 17
const FONT_TITLE := 15
const FONT_BODY := 14
const FONT_SMALL := 13
const FONT_CAPTION := 12
const FONT_MICRO := 11

const MODAL_PAD := 20

const TOKENS_LIGHT: Dictionary = {
	"bg": Color(0.92, 0.88, 0.80),
	"text": Color(0.11, 0.16, 0.23),
	"subtle": Color(0.27, 0.34, 0.44),
	"muted": Color(0.42, 0.47, 0.54),
	"gold": Color(0.62, 0.37, 0.02),
	"amber": Color(0.76, 0.34, 0.06),
	"cyan": Color(0.05, 0.43, 0.64),
	"sky": Color(0.12, 0.40, 0.62),
	"success": Color(0.09, 0.48, 0.26),
	"danger": Color(0.77, 0.12, 0.28),
	"purple": Color(0.44, 0.23, 0.64),
	"fire": Color(0.78, 0.26, 0.06),
	"frost": Color(0.04, 0.45, 0.62),
	"spark": Color(0.60, 0.39, 0.00),
	"blight": Color(0.10, 0.48, 0.22),
	"rift": Color(0.76, 0.10, 0.36),
	"brittle": Color(0.68, 0.14, 0.44),
}

const TOKENS_DARK: Dictionary = {
	"bg": Color(0.055, 0.067, 0.094),
	"text": Color(0.92, 0.95, 1.0),
	"subtle": Color(0.74, 0.82, 0.92),
	"muted": Color(0.58, 0.66, 0.78),
	"gold": Color(1.0, 0.88, 0.42),
	"amber": Color(1.0, 0.68, 0.38),
	"cyan": Color(0.55, 0.92, 1.0),
	"sky": Color(0.66, 0.84, 0.96),
	"success": Color(0.45, 0.92, 0.58),
	"danger": Color(1.0, 0.54, 0.56),
	"purple": Color(0.86, 0.68, 1.0),
	"fire": Color(1.0, 0.52, 0.24),
	"frost": Color(0.42, 0.92, 1.0),
	"spark": Color(1.0, 0.90, 0.32),
	"blight": Color(0.46, 0.94, 0.38),
	"rift": Color(1.0, 0.45, 0.68),
	"brittle": Color(1.0, 0.48, 0.74),
}


static func col(token: String) -> Color:
	var table: Dictionary = TOKENS_DARK if active_mode == Mode.BLUEPRINT_DARK else TOKENS_LIGHT
	return table.get(token, table["text"]) as Color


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


static func create_ui_font() -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray([
		"PingFang TC", "Heiti TC", "STHeiti", "Hiragino Sans GB",
		"Noto Sans CJK TC", "Microsoft JhengHei", "Sans-Serif"
	])
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	f.hinting = TextServer.HINTING_LIGHT
	return f


static func build_theme(font: Font, mode: int = Mode.ATELIER_LIGHT) -> Theme:
	active_mode = mode
	if mode == Mode.BLUEPRINT_DARK:
		return _build_dark_theme(font)
	return _build_atelier_light_theme(font)


static func _build_atelier_light_theme(font: Font) -> Theme:
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = FONT_BODY

	var ink := col("text")
	var sub := col("subtle")
	var muted := col("muted")
	var gold_border := Color(0.76, 0.62, 0.34, 0.92)
	var paper := Color(0.968, 0.945, 0.892, 0.93)
	var paper_strip := Color(0.975, 0.953, 0.906, 0.94)
	var paper_modal := Color(0.978, 0.958, 0.912, 0.98)

	# Default text colors across all standard widgets
	th.set_color("font_color", "Label", ink)
	th.set_color("default_color", "RichTextLabel", ink)
	th.set_color("font_color", "Button", ink)
	th.set_color("font_hover_color", "Button", Color(0.08, 0.12, 0.20))
	th.set_color("font_pressed_color", "Button", Color(0.06, 0.10, 0.18))
	th.set_color("font_disabled_color", "Button", Color(0.56, 0.56, 0.56))
	th.set_color("font_color", "OptionButton", ink)
	th.set_color("font_hover_color", "OptionButton", ink)
	th.set_color("font_color", "CheckButton", ink)
	th.set_color("font_color", "CheckBox", ink)
	th.set_color("font_color", "LineEdit", ink)
	th.set_color("font_color", "PopupMenu", ink)
	th.set_color("font_hover_color", "PopupMenu", Color(0.08, 0.12, 0.20))
	th.set_stylebox("panel", "PopupMenu", _make_box(paper_modal, gold_border, 1, 8, 6, 8, true))
	th.set_stylebox("hover", "PopupMenu", _make_box(Color(0.92, 0.85, 0.68), gold_border, 1, 5, 4, 6))

	# Base PanelContainer (Translucent Warm Cotton Paper Ledger with Champagne-Gold Rim)
	th.set_stylebox("panel", "PanelContainer", _make_box(paper, gold_border, 1, 10, 8, 9, true))
	_register_panel_var(th, "PanelStrip", _make_box(paper_strip, gold_border, 1, 9, 5, 10, true))
	_register_panel_var(th, "PanelModal", _make_box(paper_modal, Color(0.76, 0.58, 0.22), 2, 12, 16, 18, true))
	_register_panel_var(th, "PanelModalInfo", _make_box(paper_modal, Color(0.18, 0.54, 0.72), 2, 12, 16, 18, true))
	_register_panel_var(th, "PanelModalSuccess", _make_box(paper_modal, Color(0.18, 0.60, 0.36), 2, 12, 18, 18, true))
	_register_panel_var(th, "PanelCoach", _make_box(Color(0.99, 0.96, 0.87, 0.96), Color(0.78, 0.56, 0.16), 2, 9, 8, 10, true))
	_register_panel_var(th, "PanelBanner", _make_box(Color(0.14, 0.20, 0.32, 0.96), Color(0.88, 0.72, 0.32), 2, 10, 10, 20, true))

	# Warm Cardstock Buttons
	var btn_norm := _make_box(Color(0.995, 0.980, 0.946), Color(0.76, 0.68, 0.52), 1, 7, 5, 9)
	var btn_hov := _make_box(Color(0.97, 0.91, 0.76), Color(0.74, 0.54, 0.18), 1, 7, 5, 9)
	var btn_press := _make_box(Color(0.93, 0.84, 0.64), Color(0.68, 0.46, 0.12), 2, 7, 5, 9)
	var btn_dis := _make_box(Color(0.91, 0.88, 0.83, 0.76), Color(0.78, 0.75, 0.68), 1, 7, 5, 9)
	var btn_focus := _make_box(Color(0, 0, 0, 0), Color(0.76, 0.58, 0.20, 0.6), 1, 7, 5, 9)
	th.set_stylebox("normal", "Button", btn_norm)
	th.set_stylebox("hover", "Button", btn_hov)
	th.set_stylebox("pressed", "Button", btn_press)
	th.set_stylebox("disabled", "Button", btn_dis)
	th.set_stylebox("focus", "Button", btn_focus)

	# Heroic Primary End-Turn Button (Deep Prussian Slate × Gleaming Champagne Gold!)
	th.set_type_variation("ButtonEndTurn", "Button")
	th.set_stylebox("normal", "ButtonEndTurn", _make_box(Color(0.13, 0.21, 0.35), Color(0.86, 0.69, 0.32), 2, 8, 6, 12))
	th.set_stylebox("hover", "ButtonEndTurn", _make_box(Color(0.18, 0.28, 0.46), Color(0.96, 0.82, 0.44), 2, 8, 6, 12))
	th.set_stylebox("pressed", "ButtonEndTurn", _make_box(Color(0.22, 0.33, 0.52), Color(1.0, 0.90, 0.58), 2, 8, 6, 12))
	th.set_color("font_color", "ButtonEndTurn", Color(0.99, 0.91, 0.62))
	th.set_color("font_hover_color", "ButtonEndTurn", Color(1.0, 0.95, 0.72))
	th.set_color("font_pressed_color", "ButtonEndTurn", Color.WHITE)

	# Sequence Trump Button (Royal Iris Violet)
	th.set_type_variation("ButtonSequence", "Button")
	th.set_stylebox("normal", "ButtonSequence", _make_box(Color(0.93, 0.89, 0.98), Color(0.54, 0.34, 0.76), 1, 7, 5, 9))
	th.set_stylebox("hover", "ButtonSequence", _make_box(Color(0.88, 0.81, 0.98), Color(0.46, 0.24, 0.70), 2, 7, 5, 9))
	th.set_stylebox("disabled", "ButtonSequence", btn_dis)

	# Soft Ghost Utility Button (Top Chrome)
	th.set_type_variation("ButtonGhost", "Button")
	th.set_stylebox("normal", "ButtonGhost", _make_box(Color(0.94, 0.91, 0.84, 0.72), Color(0.76, 0.68, 0.54, 0.72), 1, 6, 4, 7))
	th.set_stylebox("hover", "ButtonGhost", _make_box(Color(0.96, 0.90, 0.76), Color(0.74, 0.56, 0.22), 1, 6, 4, 7))
	th.set_stylebox("pressed", "ButtonGhost", _make_box(Color(0.84, 0.93, 0.97), Color(0.14, 0.54, 0.74), 1, 6, 4, 7))

	# Tutorial Highlight Button
	th.set_type_variation("ButtonTutorialGlow", "Button")
	var glow_norm := _make_box(Color(1.0, 0.93, 0.68), Color(0.84, 0.58, 0.10), 2, 6, 5, 8)
	var glow_hov := _make_box(Color(1.0, 0.96, 0.78), Color(0.90, 0.66, 0.12), 2, 6, 5, 8)
	th.set_stylebox("normal", "ButtonTutorialGlow", glow_norm)
	th.set_stylebox("hover", "ButtonTutorialGlow", glow_hov)
	th.set_stylebox("pressed", "ButtonTutorialGlow", glow_hov)
	th.set_color("font_color", "ButtonTutorialGlow", Color(0.36, 0.20, 0.02))

	# Selected Hero / Active Action Button
	th.set_type_variation("ButtonActive", "Button")
	th.set_stylebox("normal", "ButtonActive", _make_box(Color(0.99, 0.94, 0.78), Color(0.78, 0.56, 0.16), 2, 7, 5, 8))
	th.set_stylebox("hover", "ButtonActive", btn_hov)

	# Welcome / Draft Cards
	th.set_type_variation("ButtonCard", "Button")
	th.set_stylebox("normal", "ButtonCard", _make_box(Color(0.985, 0.968, 0.928), Color(0.75, 0.65, 0.46), 1, 10, 12))
	th.set_stylebox("hover", "ButtonCard", _make_box(Color(0.98, 0.93, 0.80), Color(0.76, 0.56, 0.18), 2, 10, 12))

	th.set_type_variation("ButtonCardFeatured", "Button")
	th.set_stylebox("normal", "ButtonCardFeatured", _make_box(Color(0.99, 0.95, 0.84), Color(0.80, 0.58, 0.16), 2, 10, 12))
	th.set_stylebox("hover", "ButtonCardFeatured", _make_box(Color(1.0, 0.97, 0.88), Color(0.86, 0.62, 0.14), 2, 10, 12))

	# Label Variations
	_register_label_var(th, "LabelSection", FONT_CAPTION, sub)
	_register_label_var(th, "LabelMuted", FONT_CAPTION, muted)
	_register_label_var(th, "LabelHeading", FONT_HEADING, Color(0.62, 0.37, 0.02))
	_register_label_var(th, "LabelSubheading", FONT_SUBHEADING, Color(0.56, 0.34, 0.04))

	# Separator & TabContainer
	var sep_sb := StyleBoxFlat.new()
	sep_sb.bg_color = Color(0.76, 0.66, 0.48, 0.45)
	sep_sb.content_margin_top = 1
	sep_sb.content_margin_bottom = 1
	th.set_stylebox("separator", "HSeparator", sep_sb)
	th.set_stylebox("panel", "TabContainer", _make_box(paper, gold_border, 1, 6, 6))
	return th


static func _build_dark_theme(font: Font) -> Theme:
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = FONT_BODY

	var txt := TOKENS_DARK["text"] as Color
	th.set_color("font_color", "Label", txt)
	th.set_color("default_color", "RichTextLabel", txt)
	th.set_color("font_color", "Button", txt)

	var panel_sb := _make_box(Color(0.072, 0.086, 0.122, 0.96), Color(0.24, 0.27, 0.36, 0.85), 1, 8, 8)
	th.set_stylebox("panel", "PanelContainer", panel_sb)
	_register_panel_var(th, "PanelStrip", _make_box(Color(0.058, 0.070, 0.104, 0.96), Color(0.25, 0.28, 0.38, 0.80), 1, 7, 5, 10))
	_register_panel_var(th, "PanelModal", _make_box(Color(0.060, 0.078, 0.126, 0.98), Color(0.95, 0.78, 0.35), 2, 10, 16))
	_register_panel_var(th, "PanelModalInfo", _make_box(Color(0.055, 0.075, 0.120, 0.98), Color(0.45, 0.82, 1.0), 2, 10, 16))
	_register_panel_var(th, "PanelModalSuccess", _make_box(Color(0.060, 0.088, 0.135, 0.98), Color(0.45, 0.95, 0.62), 2, 10, 18))
	_register_panel_var(th, "PanelCoach", _make_box(Color(0.075, 0.105, 0.165, 0.98), Color(0.96, 0.80, 0.32), 2, 8, 8))
	_register_panel_var(th, "PanelBanner", _make_box(Color(0.14, 0.09, 0.03, 0.96), Color(1.0, 0.86, 0.32), 2, 10, 10, 20))

	var btn_norm := _make_box(Color(0.125, 0.152, 0.212), Color(0.30, 0.36, 0.47), 1, 6, 5, 9)
	var btn_hov := _make_box(Color(0.185, 0.232, 0.322), Color(0.92, 0.78, 0.44), 1, 6, 5, 9)
	var btn_press := _make_box(Color(0.26, 0.32, 0.44), Color(1.0, 0.88, 0.46), 1, 6, 5, 9)
	var btn_dis := _make_box(Color(0.082, 0.092, 0.122), Color(0.17, 0.19, 0.24), 1, 6, 5, 9)
	var btn_focus := _make_box(Color(0.125, 0.152, 0.212, 0.0), Color(0.85, 0.72, 0.42, 0.65), 1, 6, 5, 9)
	th.set_stylebox("normal", "Button", btn_norm)
	th.set_stylebox("hover", "Button", btn_hov)
	th.set_stylebox("pressed", "Button", btn_press)
	th.set_stylebox("disabled", "Button", btn_dis)
	th.set_stylebox("focus", "Button", btn_focus)

	th.set_type_variation("ButtonEndTurn", "Button")
	th.set_stylebox("normal", "ButtonEndTurn", _make_box(Color(0.19, 0.15, 0.07), Color(0.92, 0.76, 0.34), 2, 7, 6, 12))
	th.set_stylebox("hover", "ButtonEndTurn", _make_box(Color(0.28, 0.22, 0.09), Color(1.0, 0.90, 0.46), 2, 7, 6, 12))
	th.set_stylebox("pressed", "ButtonEndTurn", _make_box(Color(0.34, 0.26, 0.10), Color(1.0, 0.95, 0.62), 2, 7, 6, 12))
	th.set_color("font_color", "ButtonEndTurn", TOKENS_DARK["gold"] as Color)

	th.set_type_variation("ButtonSequence", "Button")
	th.set_stylebox("normal", "ButtonSequence", _make_box(Color(0.16, 0.11, 0.24), Color(0.68, 0.46, 0.94), 1, 6, 5, 9))
	th.set_stylebox("hover", "ButtonSequence", _make_box(Color(0.24, 0.16, 0.36), Color(0.88, 0.68, 1.0), 2, 6, 5, 9))
	th.set_stylebox("disabled", "ButtonSequence", btn_dis)

	th.set_type_variation("ButtonGhost", "Button")
	th.set_stylebox("normal", "ButtonGhost", _make_box(Color(0.095, 0.115, 0.162), Color(0.22, 0.26, 0.35), 1, 5, 4, 7))
	th.set_stylebox("hover", "ButtonGhost", _make_box(Color(0.155, 0.190, 0.265), Color(0.60, 0.70, 0.86), 1, 5, 4, 7))
	th.set_stylebox("pressed", "ButtonGhost", _make_box(Color(0.18, 0.26, 0.36), Color(0.48, 0.88, 1.0), 1, 5, 4, 7))

	th.set_type_variation("ButtonTutorialGlow", "Button")
	var glow_norm := _make_box(Color(0.24, 0.20, 0.08), Color(1.0, 0.88, 0.28), 2, 5, 5, 8)
	var glow_hov := _make_box(Color(0.32, 0.27, 0.10), Color(1.0, 0.94, 0.48), 2, 5, 5, 8)
	th.set_stylebox("normal", "ButtonTutorialGlow", glow_norm)
	th.set_stylebox("hover", "ButtonTutorialGlow", glow_hov)
	th.set_stylebox("pressed", "ButtonTutorialGlow", glow_hov)
	th.set_color("font_color", "ButtonTutorialGlow", Color(1.0, 0.94, 0.55))

	th.set_type_variation("ButtonActive", "Button")
	th.set_stylebox("normal", "ButtonActive", _make_box(Color(0.18, 0.23, 0.33), Color(0.95, 0.82, 0.42), 2, 5, 5, 8))
	th.set_stylebox("hover", "ButtonActive", btn_hov)

	th.set_type_variation("ButtonCard", "Button")
	th.set_stylebox("normal", "ButtonCard", _make_box(Color(0.10, 0.12, 0.18), Color(0.32, 0.38, 0.50), 1, 8, 12))
	th.set_stylebox("hover", "ButtonCard", _make_box(Color(0.16, 0.20, 0.30), Color(0.72, 0.84, 1.0), 2, 8, 12))

	th.set_type_variation("ButtonCardFeatured", "Button")
	th.set_stylebox("normal", "ButtonCardFeatured", _make_box(Color(0.12, 0.15, 0.22), Color(1.0, 0.88, 0.36), 2, 8, 12))
	th.set_stylebox("hover", "ButtonCardFeatured", _make_box(Color(0.18, 0.22, 0.32), Color(1.0, 0.92, 0.48), 2, 8, 12))

	_register_label_var(th, "LabelSection", FONT_CAPTION, TOKENS_DARK["subtle"] as Color)
	_register_label_var(th, "LabelMuted", FONT_CAPTION, TOKENS_DARK["muted"] as Color)
	_register_label_var(th, "LabelHeading", FONT_HEADING, TOKENS_DARK["gold"] as Color)
	_register_label_var(th, "LabelSubheading", FONT_SUBHEADING, TOKENS_DARK["gold"] as Color)
	th.set_stylebox("panel", "TabContainer", _make_box(Color(0.07, 0.085, 0.12, 0.95), Color(0.22, 0.27, 0.38), 1, 5, 6))
	return th


static func _make_box(
	bg: Color, border: Color, border_w: int, radius: int, pad_v: int, pad_h: int = -1, soft_shadow: bool = false
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	var ph := pad_v if pad_h < 0 else pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.content_margin_left = ph
	sb.content_margin_right = ph
	if soft_shadow:
		sb.shadow_color = Color(0.14, 0.12, 0.08, 0.16)
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0, 2)
	return sb


static func _register_panel_var(th: Theme, var_name: String, sb: StyleBoxFlat) -> void:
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


static func make_section_label(text: String, accent_token: String = "") -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.theme_type_variation = &"LabelSection"
	if accent_token != "":
		bind_color(lbl, accent_token)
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
	pad.add_theme_constant_override("margin_left", MODAL_PAD)
	pad.add_theme_constant_override("margin_right", MODAL_PAD)
	pad.add_theme_constant_override("margin_top", MODAL_PAD)
	pad.add_theme_constant_override("margin_bottom", MODAL_PAD)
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
