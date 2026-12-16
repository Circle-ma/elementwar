class_name EWTheme
extends RefCounted

## ELEMENT WARS v5 - Dual-Theme Design Token Engine & Responsive Layout Helpers
## ATELIER_LIGHT: Sleek Smoked-Obsidian / Espresso-Indigo Translucent Frosted Glass Battle HUD
## with 1px Champagne-Gold Hairline Borders & Crisp Ivory/Gold Typography (so the sunlit 3D
## diorama commands center stage!) + Warm Museum Ivory & Gold sub-theme for Tarot Relic Draft.
## BLUEPRINT_DARK: High-Contrast Obsidian Tactical Blueprint when 2D schematic skin is active.

enum Mode {
	ATELIER_LIGHT = 0,
	BLUEPRINT_DARK = 1,
}

static var active_mode: int = Mode.ATELIER_LIGHT

# Legacy public constants preserved for backwards compatibility across modals/tests
const COLOR_BG := Color(0.92, 0.88, 0.80)
const COLOR_BACKDROP := Color(0.04, 0.05, 0.09, 0.68)
const COLOR_BACKDROP_LIGHT := Color(0.04, 0.05, 0.09, 0.52)

const COLOR_TEXT := Color(0.95, 0.93, 0.88)
const COLOR_TEXT_SUBTLE := Color(0.79, 0.77, 0.72)
const COLOR_TEXT_MUTED := Color(0.62, 0.61, 0.58)

const COLOR_ACCENT_GOLD := Color(0.96, 0.80, 0.42)
const COLOR_ACCENT_AMBER := Color(1.0, 0.66, 0.34)
const COLOR_ACCENT_CYAN := Color(0.50, 0.88, 0.98)
const COLOR_ACCENT_SKY := Color(0.62, 0.84, 0.96)
const COLOR_ACCENT_SUCCESS := Color(0.42, 0.90, 0.58)
const COLOR_ACCENT_DANGER := Color(0.98, 0.50, 0.44)
const COLOR_ACCENT_PURPLE := Color(0.84, 0.68, 0.98)

const FONT_HEADING := 21
const FONT_SUBHEADING := 17
const FONT_TITLE := 15
const FONT_BODY := 13
const FONT_SMALL := 12
const FONT_CAPTION := 11
const FONT_MICRO := 10

const MODAL_PAD := 20

# Smoked-Obsidian Atelier tokens (warm champagne-ivory palette tuned for translucent dark glass)
const TOKENS_LIGHT: Dictionary = {
	"bg": Color(0.88, 0.84, 0.76),
	"text": Color(0.95, 0.93, 0.88),
	"subtle": Color(0.80, 0.78, 0.72),
	"muted": Color(0.63, 0.61, 0.56),
	"gold": Color(0.96, 0.80, 0.42),
	"amber": Color(1.0, 0.66, 0.34),
	"cyan": Color(0.48, 0.88, 0.98),
	"sky": Color(0.62, 0.84, 0.96),
	"success": Color(0.42, 0.90, 0.58),
	"danger": Color(0.98, 0.50, 0.44),
	"purple": Color(0.84, 0.68, 0.98),
	"fire": Color(1.0, 0.56, 0.28),
	"frost": Color(0.46, 0.90, 1.0),
	"spark": Color(1.0, 0.86, 0.36),
	"blight": Color(0.48, 0.92, 0.42),
	"rift": Color(1.0, 0.52, 0.66),
	"brittle": Color(0.98, 0.56, 0.76),
}

# Warm Museum Ivory tokens (used explicitly inside the gilded Tarot Relic Draft modal)
const TOKENS_IVORY: Dictionary = {
	"text": Color(0.10, 0.15, 0.23),
	"subtle": Color(0.26, 0.33, 0.43),
	"muted": Color(0.42, 0.47, 0.54),
	"gold": Color(0.58, 0.35, 0.02),
	"cyan": Color(0.04, 0.42, 0.64),
	"success": Color(0.08, 0.47, 0.25),
	"danger": Color(0.76, 0.12, 0.27),
}

# Cool Obsidian Tactical Blueprint tokens (2D schematic mode, distinct hue from ATELIER_LIGHT)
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
	return _build_atelier_glass_theme(font)


static func _build_atelier_glass_theme(font: Font) -> Theme:
	## Luxury Smoked-Obsidian & Espresso-Indigo Translucent Frosted Glass Battle HUD
	## with gleaming 1px Champagne-Gold hairline borders & crisp Ivory/Gold typography!
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = FONT_BODY

	var ivory := col("text")
	var sub := col("subtle")
	var muted := col("muted")
	var gold := col("gold")

	var glass_float := Color(0.078, 0.084, 0.114, 0.76)
	var glass_capsule := Color(0.068, 0.075, 0.104, 0.80)
	var glass_dock := Color(0.064, 0.072, 0.102, 0.82)
	var glass_modal := Color(0.072, 0.080, 0.112, 0.95)
	var gold_hair := Color(0.84, 0.70, 0.38, 0.76)
	var gold_rich := Color(0.92, 0.76, 0.40, 0.92)

	th.set_color("font_color", "Label", ivory)
	th.set_color("default_color", "RichTextLabel", ivory)
	th.set_color("font_color", "Button", ivory)
	th.set_color("font_hover_color", "Button", Color(1.0, 0.97, 0.88))
	th.set_color("font_pressed_color", "Button", Color(1.0, 0.92, 0.64))
	th.set_color("font_disabled_color", "Button", Color(0.62, 0.62, 0.66, 0.72))
	th.set_color("font_color", "OptionButton", ivory)
	th.set_color("font_hover_color", "OptionButton", Color(1.0, 0.97, 0.88))
	th.set_color("font_color", "CheckButton", ivory)
	th.set_color("font_color", "CheckBox", ivory)
	th.set_color("font_color", "LineEdit", ivory)
	th.set_color("font_color", "PopupMenu", ivory)
	th.set_color("font_hover_color", "PopupMenu", Color(1.0, 0.94, 0.72))
	th.set_stylebox("panel", "PopupMenu", _make_box(glass_modal, gold_rich, 1, 9, 6, 8, 12))
	th.set_stylebox("hover", "PopupMenu", _make_box(Color(0.18, 0.17, 0.22, 0.95), gold_rich, 1, 5, 4, 6))

	# Floating Smoked-Obsidian Frosted Glass Capsules & Cards
	th.set_stylebox("panel", "PanelContainer", _make_box(glass_float, gold_hair, 1, 10, 6, 8, 12))
	_register_panel_var(th, "PanelStrip", _make_box(glass_capsule, gold_hair, 1, 12, 3, 8, 12))
	_register_panel_var(th, "PanelRibbon", _make_box(glass_capsule, gold_hair, 1, 13, 3, 9, 12))
	_register_panel_var(th, "PanelFloat", _make_box(glass_float, gold_hair, 1, 10, 5, 8, 12))
	_register_panel_var(th, "PanelDock", _make_box(glass_dock, gold_rich, 1, 14, 5, 10, 16, 2))
	_register_panel_var(th, "PanelModal", _make_box(glass_modal, gold_rich, 2, 14, 16, 20, 22, 3))
	_register_panel_var(th, "PanelModalInfo", _make_box(glass_modal, Color(0.42, 0.82, 0.98, 0.92), 2, 14, 16, 20, 22, 3))
	_register_panel_var(th, "PanelModalSuccess", _make_box(glass_modal, Color(0.40, 0.88, 0.56, 0.92), 2, 14, 18, 20, 22, 3))
	_register_panel_var(th, "PanelCoach", _make_box(Color(0.10, 0.11, 0.15, 0.90), gold_rich, 2, 10, 7, 10, 14, 2))
	_register_panel_var(th, "PanelBanner", _make_box(Color(0.10, 0.08, 0.06, 0.94), gold_rich, 2, 12, 9, 20, 18, 2))
	_register_panel_var(th, "PanelTarotCard", _make_box(Color(0.985, 0.966, 0.922, 0.97), Color(0.75, 0.61, 0.34, 0.88), 1, 12, 10, 10, 12, 3))
	_register_panel_var(th, "PanelTarotSelected", _make_box(Color(0.996, 0.968, 0.885, 0.99), Color(0.84, 0.60, 0.14), 2, 12, 10, 10, 18, 4))

	# Dark Smoked-Glass Tactile Buttons with Champagne-Gold Trim
	var btn_norm := _make_box(Color(0.13, 0.145, 0.195, 0.86), Color(0.76, 0.64, 0.38, 0.58), 1, 7, 4, 8, 2, 2)
	var btn_hov := _make_box(Color(0.20, 0.21, 0.27, 0.95), Color(0.94, 0.78, 0.42, 0.94), 1, 7, 4, 8, 5, 2)
	var btn_press := _make_box(Color(0.26, 0.24, 0.20, 0.98), Color(1.0, 0.86, 0.48), 2, 7, 4, 8)
	var btn_dis := _make_box(Color(0.10, 0.11, 0.14, 0.54), Color(0.36, 0.35, 0.34, 0.45), 1, 7, 4, 8)
	var btn_focus := _make_box(Color(0, 0, 0, 0), Color(0.92, 0.76, 0.38, 0.65), 1, 7, 4, 8)
	th.set_stylebox("normal", "Button", btn_norm)
	th.set_stylebox("hover", "Button", btn_hov)
	th.set_stylebox("pressed", "Button", btn_press)
	th.set_stylebox("disabled", "Button", btn_dis)
	th.set_stylebox("focus", "Button", btn_focus)

	# Heroic End-Turn Seal (Royal Espresso-Gold Lacquer with High-Contrast Disabled State!)
	th.set_type_variation("ButtonEndTurn", "Button")
	th.set_stylebox("normal", "ButtonEndTurn", _make_box(Color(0.22, 0.16, 0.08, 0.96), Color(0.94, 0.76, 0.36), 2, 9, 5, 11, 8, 3))
	th.set_stylebox("hover", "ButtonEndTurn", _make_box(Color(0.30, 0.22, 0.10, 0.99), Color(1.0, 0.86, 0.48), 2, 9, 5, 11, 10, 3))
	th.set_stylebox("pressed", "ButtonEndTurn", _make_box(Color(0.38, 0.28, 0.12, 1.0), Color(1.0, 0.94, 0.64), 2, 9, 5, 11, 4, 2))
	th.set_stylebox("disabled", "ButtonEndTurn", _make_box(Color(0.16, 0.15, 0.14, 0.78), Color(0.68, 0.58, 0.36, 0.66), 1, 9, 5, 11))
	th.set_color("font_color", "ButtonEndTurn", Color(1.0, 0.92, 0.64))
	th.set_color("font_hover_color", "ButtonEndTurn", Color(1.0, 0.97, 0.80))
	th.set_color("font_pressed_color", "ButtonEndTurn", Color.WHITE)
	th.set_color("font_disabled_color", "ButtonEndTurn", Color(0.84, 0.76, 0.56, 0.82))

	# Sequence Trump Button (Royal Amethyst Glass)
	th.set_type_variation("ButtonSequence", "Button")
	th.set_stylebox("normal", "ButtonSequence", _make_box(Color(0.18, 0.13, 0.26, 0.90), Color(0.72, 0.52, 0.94, 0.88), 1, 7, 4, 8, 2, 2))
	th.set_stylebox("hover", "ButtonSequence", _make_box(Color(0.26, 0.18, 0.38, 0.96), Color(0.88, 0.70, 1.0), 2, 7, 4, 8, 5, 2))
	th.set_stylebox("disabled", "ButtonSequence", btn_dis)

	# Whisper Ghost Utility Button (Floating Top Capsules & Compact Controls)
	th.set_type_variation("ButtonGhost", "Button")
	th.set_stylebox("normal", "ButtonGhost", _make_box(Color(0.14, 0.15, 0.20, 0.45), Color(0.76, 0.64, 0.38, 0.32), 1, 7, 3, 6))
	th.set_stylebox("hover", "ButtonGhost", _make_box(Color(0.22, 0.22, 0.28, 0.88), Color(0.92, 0.76, 0.40, 0.88), 1, 7, 3, 6, 3))
	th.set_stylebox("pressed", "ButtonGhost", _make_box(Color(0.16, 0.28, 0.36, 0.92), Color(0.46, 0.86, 0.98), 1, 7, 3, 6))
	th.set_stylebox("disabled", "ButtonGhost", _make_box(Color(0.10, 0.11, 0.15, 0.30), Color(0.42, 0.40, 0.38, 0.28), 1, 7, 3, 6))

	# Hero Portrait Medallion Cards (Left Floating Squad Cluster)
	th.set_type_variation("ButtonHeroCard", "Button")
	th.set_stylebox("normal", "ButtonHeroCard", _make_box(Color(0.11, 0.12, 0.165, 0.72), Color(0.76, 0.64, 0.38, 0.44), 1, 8, 3, 5, 2, 2))
	th.set_stylebox("hover", "ButtonHeroCard", _make_box(Color(0.17, 0.18, 0.24, 0.90), Color(0.92, 0.76, 0.40, 0.88), 1, 8, 3, 5, 5, 2))
	th.set_stylebox("pressed", "ButtonHeroCard", _make_box(Color(0.22, 0.20, 0.16, 0.94), Color(0.98, 0.82, 0.42), 2, 8, 3, 5))

	th.set_type_variation("ButtonHeroCardActive", "Button")
	th.set_stylebox("normal", "ButtonHeroCardActive", _make_box(Color(0.20, 0.175, 0.12, 0.90), Color(0.96, 0.80, 0.40, 0.96), 2, 8, 3, 5, 6, 2))
	th.set_stylebox("hover", "ButtonHeroCardActive", _make_box(Color(0.25, 0.22, 0.14, 0.95), Color(1.0, 0.86, 0.48), 2, 8, 3, 5, 7, 2))

	# Tutorial Highlight Button
	th.set_type_variation("ButtonTutorialGlow", "Button")
	var glow_norm := _make_box(Color(0.26, 0.20, 0.08, 0.96), Color(1.0, 0.84, 0.34), 2, 7, 4, 8, 6, 2)
	var glow_hov := _make_box(Color(0.34, 0.26, 0.10, 1.0), Color(1.0, 0.92, 0.50), 2, 7, 4, 8, 8, 2)
	th.set_stylebox("normal", "ButtonTutorialGlow", glow_norm)
	th.set_stylebox("hover", "ButtonTutorialGlow", glow_hov)
	th.set_stylebox("pressed", "ButtonTutorialGlow", glow_hov)
	th.set_color("font_color", "ButtonTutorialGlow", Color(1.0, 0.94, 0.62))

	# Selected Action Skill Button
	th.set_type_variation("ButtonActive", "Button")
	th.set_stylebox("normal", "ButtonActive", _make_box(Color(0.24, 0.20, 0.12, 0.94), Color(0.96, 0.80, 0.38), 2, 7, 4, 8, 5, 2))
	th.set_stylebox("hover", "ButtonActive", btn_hov)

	# Welcome / Launcher Cards
	th.set_type_variation("ButtonCard", "Button")
	th.set_stylebox("normal", "ButtonCard", _make_box(Color(0.11, 0.125, 0.175, 0.92), Color(0.76, 0.64, 0.38, 0.58), 1, 11, 12, 12, 6, 2))
	th.set_stylebox("hover", "ButtonCard", _make_box(Color(0.17, 0.19, 0.26, 0.98), Color(0.94, 0.78, 0.42), 2, 11, 12, 12, 10, 3))

	th.set_type_variation("ButtonCardFeatured", "Button")
	th.set_stylebox("normal", "ButtonCardFeatured", _make_box(Color(0.17, 0.15, 0.11, 0.96), Color(0.94, 0.78, 0.38), 2, 11, 12, 12, 8, 3))
	th.set_stylebox("hover", "ButtonCardFeatured", _make_box(Color(0.23, 0.20, 0.13, 1.0), Color(1.0, 0.88, 0.48), 2, 11, 12, 12, 12, 3))

	# Label Variations
	_register_label_var(th, "LabelSection", FONT_CAPTION, sub)
	_register_label_var(th, "LabelMuted", FONT_CAPTION, muted)
	_register_label_var(th, "LabelHeading", FONT_HEADING, gold)
	_register_label_var(th, "LabelSubheading", FONT_SUBHEADING, gold)

	# Delicate Champagne-Gold Hairline Separators & Tabs
	var sep_sb := StyleBoxFlat.new()
	sep_sb.bg_color = Color(0.84, 0.70, 0.38, 0.30)
	sep_sb.content_margin_top = 1
	sep_sb.content_margin_bottom = 1
	th.set_stylebox("separator", "HSeparator", sep_sb)
	var vsep_sb := StyleBoxFlat.new()
	vsep_sb.bg_color = Color(0.84, 0.70, 0.38, 0.34)
	vsep_sb.content_margin_left = 1
	vsep_sb.content_margin_right = 1
	th.set_stylebox("separator", "VSeparator", vsep_sb)
	th.set_stylebox("panel", "TabContainer", _make_box(glass_float, gold_hair, 1, 7, 6))
	return th


static func build_ivory_modal_theme(font: Font) -> Theme:
	## Bespoke Warm Museum-Ivory & Gilded-Gold sub-theme exclusively for the Tarot Relic Draft modal!
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = FONT_BODY

	var ink := ivory_col("text")
	var gold := ivory_col("gold")
	var gold_border := Color(0.78, 0.58, 0.22, 0.94)
	var vellum_modal := Color(0.982, 0.965, 0.924, 0.98)

	th.set_color("font_color", "Label", ink)
	th.set_color("default_color", "RichTextLabel", ink)
	th.set_color("font_color", "Button", ink)
	th.set_color("font_hover_color", "Button", Color(0.06, 0.11, 0.20))
	th.set_color("font_pressed_color", "Button", Color(0.04, 0.08, 0.16))
	th.set_color("font_color", "OptionButton", ink)
	th.set_color("font_hover_color", "OptionButton", ink)
	th.set_color("font_color", "PopupMenu", ink)
	th.set_color("font_hover_color", "PopupMenu", Color(0.06, 0.10, 0.18))
	th.set_stylebox("panel", "PopupMenu", _make_box(vellum_modal, gold_border, 1, 9, 6, 8, 10))
	th.set_stylebox("hover", "PopupMenu", _make_box(Color(0.94, 0.87, 0.70, 0.95), gold_border, 1, 5, 4, 6))

	_register_panel_var(th, "PanelModal", _make_box(vellum_modal, gold_border, 2, 14, 16, 20, 22, 3))
	_register_panel_var(th, "PanelTarotCard", _make_box(Color(0.985, 0.966, 0.922, 0.96), Color(0.75, 0.61, 0.34, 0.88), 1, 12, 10, 10, 12, 3))
	_register_panel_var(th, "PanelTarotSelected", _make_box(Color(0.996, 0.968, 0.885, 0.99), Color(0.84, 0.60, 0.14), 2, 12, 10, 10, 18, 4))

	th.set_stylebox("normal", "Button", _make_box(Color(0.995, 0.982, 0.950, 0.96), Color(0.76, 0.66, 0.48, 0.88), 1, 8, 5, 10, 2, 2))
	th.set_stylebox("hover", "Button", _make_box(Color(0.985, 0.930, 0.790, 0.99), Color(0.78, 0.56, 0.18), 1, 8, 5, 10, 5, 2))
	th.set_stylebox("pressed", "Button", _make_box(Color(0.94, 0.86, 0.67, 1.0), Color(0.68, 0.46, 0.12), 2, 8, 5, 10))

	th.set_type_variation("ButtonEndTurn", "Button")
	th.set_stylebox("normal", "ButtonEndTurn", _make_box(Color(0.11, 0.18, 0.31, 0.97), Color(0.86, 0.69, 0.32), 2, 9, 6, 12, 8, 3))
	th.set_stylebox("hover", "ButtonEndTurn", _make_box(Color(0.16, 0.26, 0.43, 0.99), Color(0.96, 0.82, 0.44), 2, 9, 6, 12, 10, 3))
	th.set_stylebox("pressed", "ButtonEndTurn", _make_box(Color(0.20, 0.31, 0.50, 1.0), Color(1.0, 0.90, 0.58), 2, 9, 6, 12, 4, 2))
	th.set_color("font_color", "ButtonEndTurn", Color(0.99, 0.92, 0.66))
	th.set_color("font_hover_color", "ButtonEndTurn", Color(1.0, 0.96, 0.76))
	th.set_color("font_pressed_color", "ButtonEndTurn", Color.WHITE)

	_register_label_var(th, "LabelHeading", FONT_HEADING, gold)
	_register_label_var(th, "LabelSubheading", FONT_SUBHEADING, gold)
	return th


static func _build_dark_theme(font: Font) -> Theme:
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = FONT_BODY

	var txt := TOKENS_DARK["text"] as Color
	th.set_color("font_color", "Label", txt)
	th.set_color("default_color", "RichTextLabel", txt)
	th.set_color("font_color", "Button", txt)
	th.set_color("font_disabled_color", "Button", Color(0.56, 0.62, 0.72, 0.72))

	var dark_glass := Color(0.068, 0.084, 0.122, 0.86)
	var dark_ribbon := Color(0.056, 0.070, 0.106, 0.88)
	var dark_border := Color(0.28, 0.34, 0.46, 0.84)

	th.set_stylebox("panel", "PanelContainer", _make_box(dark_glass, dark_border, 1, 10, 6, 8, 10))
	_register_panel_var(th, "PanelStrip", _make_box(dark_ribbon, dark_border, 1, 11, 3, 8, 10))
	_register_panel_var(th, "PanelRibbon", _make_box(dark_ribbon, dark_border, 1, 12, 3, 9, 10))
	_register_panel_var(th, "PanelFloat", _make_box(dark_glass, dark_border, 1, 10, 5, 8, 10))
	_register_panel_var(th, "PanelDock", _make_box(Color(0.062, 0.078, 0.118, 0.90), Color(0.40, 0.48, 0.64, 0.88), 1, 13, 5, 10, 12, 2))
	_register_panel_var(th, "PanelModal", _make_box(Color(0.060, 0.078, 0.126, 0.98), Color(0.95, 0.78, 0.35), 2, 12, 16, 18, 18))
	_register_panel_var(th, "PanelModalInfo", _make_box(Color(0.055, 0.075, 0.120, 0.98), Color(0.45, 0.82, 1.0), 2, 12, 16, 18, 18))
	_register_panel_var(th, "PanelModalSuccess", _make_box(Color(0.060, 0.088, 0.135, 0.98), Color(0.45, 0.95, 0.62), 2, 12, 18, 18, 18))
	_register_panel_var(th, "PanelCoach", _make_box(Color(0.075, 0.105, 0.165, 0.96), Color(0.96, 0.80, 0.32), 2, 10, 7, 10, 12))
	_register_panel_var(th, "PanelBanner", _make_box(Color(0.14, 0.09, 0.03, 0.96), Color(1.0, 0.86, 0.32), 2, 11, 9, 20, 16))
	_register_panel_var(th, "PanelTarotCard", _make_box(Color(0.085, 0.104, 0.156, 0.96), Color(0.36, 0.42, 0.56, 0.88), 1, 12, 10, 10, 12, 2))
	_register_panel_var(th, "PanelTarotSelected", _make_box(Color(0.12, 0.15, 0.23, 0.98), Color(1.0, 0.86, 0.36), 2, 12, 10, 10, 16, 3))

	var btn_norm := _make_box(Color(0.125, 0.152, 0.212, 0.94), Color(0.30, 0.36, 0.47), 1, 6, 4, 8)
	var btn_hov := _make_box(Color(0.185, 0.232, 0.322), Color(0.92, 0.78, 0.44), 1, 6, 4, 8)
	var btn_press := _make_box(Color(0.26, 0.32, 0.44), Color(1.0, 0.88, 0.46), 1, 6, 4, 8)
	var btn_dis := _make_box(Color(0.082, 0.092, 0.122, 0.72), Color(0.17, 0.19, 0.24), 1, 6, 4, 8)
	var btn_focus := _make_box(Color(0.125, 0.152, 0.212, 0.0), Color(0.85, 0.72, 0.42, 0.65), 1, 6, 4, 8)
	th.set_stylebox("normal", "Button", btn_norm)
	th.set_stylebox("hover", "Button", btn_hov)
	th.set_stylebox("pressed", "Button", btn_press)
	th.set_stylebox("disabled", "Button", btn_dis)
	th.set_stylebox("focus", "Button", btn_focus)

	th.set_type_variation("ButtonEndTurn", "Button")
	th.set_stylebox("normal", "ButtonEndTurn", _make_box(Color(0.19, 0.15, 0.07, 0.96), Color(0.92, 0.76, 0.34), 2, 8, 5, 11, 6, 2))
	th.set_stylebox("hover", "ButtonEndTurn", _make_box(Color(0.28, 0.22, 0.09), Color(1.0, 0.90, 0.46), 2, 8, 5, 11, 8, 2))
	th.set_stylebox("pressed", "ButtonEndTurn", _make_box(Color(0.34, 0.26, 0.10), Color(1.0, 0.95, 0.62), 2, 8, 5, 11))
	th.set_stylebox("disabled", "ButtonEndTurn", _make_box(Color(0.12, 0.13, 0.18, 0.78), Color(0.42, 0.40, 0.34, 0.65), 1, 8, 5, 11))
	th.set_color("font_color", "ButtonEndTurn", TOKENS_DARK["gold"] as Color)
	th.set_color("font_disabled_color", "ButtonEndTurn", Color(0.76, 0.70, 0.50, 0.80))

	th.set_type_variation("ButtonSequence", "Button")
	th.set_stylebox("normal", "ButtonSequence", _make_box(Color(0.16, 0.11, 0.24), Color(0.68, 0.46, 0.94), 1, 6, 4, 8))
	th.set_stylebox("hover", "ButtonSequence", _make_box(Color(0.24, 0.16, 0.36), Color(0.88, 0.68, 1.0), 2, 6, 4, 8))
	th.set_stylebox("disabled", "ButtonSequence", btn_dis)

	th.set_type_variation("ButtonGhost", "Button")
	th.set_stylebox("normal", "ButtonGhost", _make_box(Color(0.095, 0.115, 0.162, 0.72), Color(0.24, 0.28, 0.38, 0.72), 1, 6, 3, 6))
	th.set_stylebox("hover", "ButtonGhost", _make_box(Color(0.155, 0.190, 0.265), Color(0.60, 0.70, 0.86), 1, 6, 3, 6))
	th.set_stylebox("pressed", "ButtonGhost", _make_box(Color(0.18, 0.26, 0.36), Color(0.48, 0.88, 1.0), 1, 6, 3, 6))

	th.set_type_variation("ButtonHeroCard", "Button")
	th.set_stylebox("normal", "ButtonHeroCard", _make_box(Color(0.105, 0.128, 0.185, 0.84), Color(0.26, 0.32, 0.44, 0.80), 1, 7, 3, 5))
	th.set_stylebox("hover", "ButtonHeroCard", _make_box(Color(0.155, 0.192, 0.275, 0.96), Color(0.82, 0.70, 0.40), 1, 7, 3, 5))
	th.set_stylebox("pressed", "ButtonHeroCard", _make_box(Color(0.20, 0.25, 0.36), Color(0.95, 0.82, 0.42), 2, 7, 3, 5))

	th.set_type_variation("ButtonHeroCardActive", "Button")
	th.set_stylebox("normal", "ButtonHeroCardActive", _make_box(Color(0.165, 0.210, 0.310, 0.96), Color(0.96, 0.82, 0.40), 2, 7, 3, 5, 6))
	th.set_stylebox("hover", "ButtonHeroCardActive", _make_box(Color(0.20, 0.25, 0.36, 0.98), Color(1.0, 0.88, 0.48), 2, 7, 3, 5, 6))

	th.set_type_variation("ButtonTutorialGlow", "Button")
	var glow_norm := _make_box(Color(0.24, 0.20, 0.08), Color(1.0, 0.88, 0.28), 2, 6, 4, 8)
	var glow_hov := _make_box(Color(0.32, 0.27, 0.10), Color(1.0, 0.94, 0.48), 2, 6, 4, 8)
	th.set_stylebox("normal", "ButtonTutorialGlow", glow_norm)
	th.set_stylebox("hover", "ButtonTutorialGlow", glow_hov)
	th.set_stylebox("pressed", "ButtonTutorialGlow", glow_hov)
	th.set_color("font_color", "ButtonTutorialGlow", Color(1.0, 0.94, 0.55))

	th.set_type_variation("ButtonActive", "Button")
	th.set_stylebox("normal", "ButtonActive", _make_box(Color(0.18, 0.23, 0.33), Color(0.95, 0.82, 0.42), 2, 6, 4, 8))
	th.set_stylebox("hover", "ButtonActive", btn_hov)

	th.set_type_variation("ButtonCard", "Button")
	th.set_stylebox("normal", "ButtonCard", _make_box(Color(0.10, 0.12, 0.18), Color(0.32, 0.38, 0.50), 1, 9, 12))
	th.set_stylebox("hover", "ButtonCard", _make_box(Color(0.16, 0.20, 0.30), Color(0.72, 0.84, 1.0), 2, 9, 12))

	th.set_type_variation("ButtonCardFeatured", "Button")
	th.set_stylebox("normal", "ButtonCardFeatured", _make_box(Color(0.12, 0.15, 0.22), Color(1.0, 0.88, 0.36), 2, 9, 12))
	th.set_stylebox("hover", "ButtonCardFeatured", _make_box(Color(0.18, 0.22, 0.32), Color(1.0, 0.92, 0.48), 2, 9, 12))

	_register_label_var(th, "LabelSection", FONT_CAPTION, TOKENS_DARK["subtle"] as Color)
	_register_label_var(th, "LabelMuted", FONT_CAPTION, TOKENS_DARK["muted"] as Color)
	_register_label_var(th, "LabelHeading", FONT_HEADING, TOKENS_DARK["gold"] as Color)
	_register_label_var(th, "LabelSubheading", FONT_SUBHEADING, TOKENS_DARK["gold"] as Color)
	th.set_stylebox("panel", "TabContainer", _make_box(Color(0.07, 0.085, 0.12, 0.95), Color(0.22, 0.27, 0.38), 1, 6, 6))
	return th


static func _make_box(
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
