class_name EWTheme
extends RefCounted

## ELEMENT WARS v5 - Single Source of Truth UI Theme, Design Tokens & Responsive Layout Helpers
## Centralizes all colors, typography, StyleBoxFlat variations, bounded controls, and CenterContainer modals.

const COLOR_BG := Color(0.055, 0.067, 0.094)
const COLOR_BACKDROP := Color(0.02, 0.03, 0.06, 0.78)
const COLOR_BACKDROP_LIGHT := Color(0.02, 0.03, 0.06, 0.62)

const COLOR_TEXT := Color(0.92, 0.95, 1.0)
const COLOR_TEXT_SUBTLE := Color(0.74, 0.82, 0.92)
const COLOR_TEXT_MUTED := Color(0.58, 0.66, 0.78)

const COLOR_ACCENT_GOLD := Color(1.0, 0.88, 0.42)
const COLOR_ACCENT_AMBER := Color(1.0, 0.68, 0.38)
const COLOR_ACCENT_CYAN := Color(0.55, 0.92, 1.0)
const COLOR_ACCENT_SKY := Color(0.66, 0.84, 0.96)
const COLOR_ACCENT_SUCCESS := Color(0.55, 0.95, 0.66)
const COLOR_ACCENT_DANGER := Color(1.0, 0.56, 0.58)
const COLOR_ACCENT_PURPLE := Color(0.86, 0.68, 1.0)

const FONT_HEADING := 22
const FONT_SUBHEADING := 18
const FONT_TITLE := 15
const FONT_BODY := 14
const FONT_SMALL := 13
const FONT_CAPTION := 12
const FONT_MICRO := 11

const MODAL_PAD := 24


static func create_ui_font() -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray([
		"PingFang TC", "Heiti TC", "STHeiti", "Hiragino Sans GB",
		"Noto Sans CJK TC", "Microsoft JhengHei", "Sans-Serif"
	])
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	f.hinting = TextServer.HINTING_LIGHT
	return f


static func build_theme(font: Font) -> Theme:
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = FONT_BODY

	# Base PanelContainer (Refined Dark Occult Obsidian Chrome)
	var panel_sb := _make_box(Color(0.072, 0.086, 0.122, 0.96), Color(0.24, 0.27, 0.36, 0.85), 1, 8, 8)
	th.set_stylebox("panel", "PanelContainer", panel_sb)

	# PanelContainer Type Variations
	_register_panel_var(th, "PanelStrip", _make_box(Color(0.058, 0.070, 0.104, 0.96), Color(0.25, 0.28, 0.38, 0.80), 1, 7, 5, 10))
	_register_panel_var(th, "PanelModal", _make_box(Color(0.060, 0.078, 0.126, 0.98), Color(0.95, 0.78, 0.35), 2, 10, 16))
	_register_panel_var(th, "PanelModalInfo", _make_box(Color(0.055, 0.075, 0.120, 0.98), Color(0.45, 0.82, 1.0), 2, 10, 16))
	_register_panel_var(th, "PanelModalSuccess", _make_box(Color(0.060, 0.088, 0.135, 0.98), Color(0.45, 0.95, 0.62), 2, 10, 18))
	_register_panel_var(th, "PanelCoach", _make_box(Color(0.075, 0.105, 0.165, 0.98), Color(0.96, 0.80, 0.32), 2, 8, 8))
	_register_panel_var(th, "PanelBanner", _make_box(Color(0.14, 0.09, 0.03, 0.96), Color(1.0, 0.86, 0.32), 2, 10, 10, 20))

	# Base Button states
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

	# Sleek Primary End-Turn Button
	th.set_type_variation("ButtonEndTurn", "Button")
	th.set_stylebox("normal", "ButtonEndTurn", _make_box(Color(0.19, 0.15, 0.07), Color(0.92, 0.76, 0.34), 2, 7, 6, 12))
	th.set_stylebox("hover", "ButtonEndTurn", _make_box(Color(0.28, 0.22, 0.09), Color(1.0, 0.90, 0.46), 2, 7, 6, 12))
	th.set_stylebox("pressed", "ButtonEndTurn", _make_box(Color(0.34, 0.26, 0.10), Color(1.0, 0.95, 0.62), 2, 7, 6, 12))
	th.set_color("font_color", "ButtonEndTurn", COLOR_ACCENT_GOLD)

	# Sequence Trump Button (Occult Violet)
	th.set_type_variation("ButtonSequence", "Button")
	th.set_stylebox("normal", "ButtonSequence", _make_box(Color(0.16, 0.11, 0.24), Color(0.68, 0.46, 0.94), 1, 6, 5, 9))
	th.set_stylebox("hover", "ButtonSequence", _make_box(Color(0.24, 0.16, 0.36), Color(0.88, 0.68, 1.0), 2, 6, 5, 9))
	th.set_stylebox("disabled", "ButtonSequence", btn_dis)

	# Muted Utility Button (Top Chrome)
	th.set_type_variation("ButtonGhost", "Button")
	th.set_stylebox("normal", "ButtonGhost", _make_box(Color(0.095, 0.115, 0.162), Color(0.22, 0.26, 0.35), 1, 5, 4, 7))
	th.set_stylebox("hover", "ButtonGhost", _make_box(Color(0.155, 0.190, 0.265), Color(0.60, 0.70, 0.86), 1, 5, 4, 7))
	th.set_stylebox("pressed", "ButtonGhost", _make_box(Color(0.18, 0.26, 0.36), Color(0.48, 0.88, 1.0), 1, 5, 4, 7))

	# Tutorial Highlight Button Variation (no text mutation / no width jitter)
	th.set_type_variation("ButtonTutorialGlow", "Button")
	var glow_norm := _make_box(Color(0.24, 0.20, 0.08), Color(1.0, 0.88, 0.28), 2, 5, 5, 8)
	var glow_hov := _make_box(Color(0.32, 0.27, 0.10), Color(1.0, 0.94, 0.48), 2, 5, 5, 8)
	th.set_stylebox("normal", "ButtonTutorialGlow", glow_norm)
	th.set_stylebox("hover", "ButtonTutorialGlow", glow_hov)
	th.set_stylebox("pressed", "ButtonTutorialGlow", glow_hov)
	th.set_color("font_color", "ButtonTutorialGlow", Color(1.0, 0.94, 0.55))

	# Selected Hero / Active Action Button Variation
	th.set_type_variation("ButtonActive", "Button")
	var act_norm := _make_box(Color(0.18, 0.23, 0.33), Color(0.95, 0.82, 0.42), 2, 5, 5, 8)
	th.set_stylebox("normal", "ButtonActive", act_norm)
	th.set_stylebox("hover", "ButtonActive", btn_hov)

	# Welcome / Draft Card Button Variations
	th.set_type_variation("ButtonCard", "Button")
	th.set_stylebox("normal", "ButtonCard", _make_box(Color(0.10, 0.12, 0.18), Color(0.32, 0.38, 0.50), 1, 8, 12))
	th.set_stylebox("hover", "ButtonCard", _make_box(Color(0.16, 0.20, 0.30), Color(0.72, 0.84, 1.0), 2, 8, 12))

	th.set_type_variation("ButtonCardFeatured", "Button")
	th.set_stylebox("normal", "ButtonCardFeatured", _make_box(Color(0.12, 0.15, 0.22), Color(1.0, 0.88, 0.36), 2, 8, 12))
	th.set_stylebox("hover", "ButtonCardFeatured", _make_box(Color(0.18, 0.22, 0.32), Color(1.0, 0.92, 0.48), 2, 8, 12))

	# Label Type Variations
	_register_label_var(th, "LabelSection", FONT_CAPTION, COLOR_TEXT_SUBTLE)
	_register_label_var(th, "LabelMuted", FONT_CAPTION, COLOR_TEXT_MUTED)
	_register_label_var(th, "LabelHeading", FONT_HEADING, COLOR_ACCENT_GOLD)
	_register_label_var(th, "LabelSubheading", FONT_SUBHEADING, COLOR_ACCENT_GOLD)

	# TabContainer subtle padding
	var tab_panel := _make_box(Color(0.07, 0.085, 0.12, 0.95), Color(0.22, 0.27, 0.38), 1, 5, 6)
	th.set_stylebox("panel", "TabContainer", tab_panel)

	return th


static func _make_box(
	bg: Color, border: Color, border_w: int, radius: int, pad_v: int, pad_h: int = -1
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
	return sb


static func _register_panel_var(th: Theme, var_name: String, sb: StyleBoxFlat) -> void:
	th.set_type_variation(var_name, "PanelContainer")
	th.set_stylebox("panel", var_name, sb)


static func _register_label_var(th: Theme, var_name: String, font_sz: int, col: Color) -> void:
	th.set_type_variation(var_name, "Label")
	th.set_font_size("font_size", var_name, font_sz)
	th.set_color("font_color", var_name, col)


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


static func make_section_label(text: String, accent: Color = COLOR_TEXT_SUBTLE) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.theme_type_variation = &"LabelSection"
	if accent != COLOR_TEXT_SUBTLE:
		lbl.add_theme_color_override("font_color", accent)
	return lbl


## Builds a responsive, auto-centered modal using ColorRect -> MarginContainer -> CenterContainer -> PanelContainer.
## Eliminates hardcoded offset_left/right/top/bottom positioning and adapts to any aspect ratio.
## Returns {"backdrop": ColorRect, "panel": PanelContainer, "body": VBoxContainer}.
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
