class_name EWUICraft
extends RefCounted

## ELEMENT WARS v5 - Bespoke Vector Icon, Crest, Keycap & Medallion UI Builders
## 100% original copyright-free vector SVGs & procedural frames replacing raw OS emojis.

const ICON_BASE := "res://assets/ui/icons/"
static var _icon_cache: Dictionary = {}


static func icon(icon_name: String) -> Texture2D:
	if icon_name == "":
		return null
	if _icon_cache.has(icon_name):
		return _icon_cache[icon_name] as Texture2D
	var path := ICON_BASE + icon_name + ".svg"
	if not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	if tex != null:
		_icon_cache[icon_name] = tex
	return tex


static func hero_emblem_name(archetype: String) -> String:
	match archetype.to_upper():
		"STORM_FORGER":
			return "emblem_kael"
		"FROST_ALCHEMIST":
			return "emblem_vela"
		"PYRO_GALE":
			return "emblem_sol"
	return "star_crest"


static func hero_accent_color(archetype: String) -> Color:
	match archetype.to_upper():
		"STORM_FORGER":
			return Color(0.24, 0.56, 0.90)
		"FROST_ALCHEMIST":
			return Color(0.16, 0.68, 0.80)
		"PYRO_GALE":
			return Color(0.88, 0.36, 0.14)
	return Color(0.80, 0.64, 0.32)


static func make_icon_rect(icon_name: String, px: float = 14.0, tint: Color = Color.WHITE) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = icon(icon_name)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(px, px)
	tr.modulate = tint
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return tr


static func apply_btn_icon(btn: Button, icon_name: String, px: int = 15, tint_tok: String = "") -> void:
	if btn == null:
		return
	var tex := icon(icon_name)
	if tex == null:
		return
	btn.icon = tex
	btn.expand_icon = false
	btn.add_theme_constant_override("icon_max_width", px)
	if tint_tok != "":
		btn.set_meta("_ew_icon_token", tint_tok)
		var c := EWTheme.col(tint_tok)
		btn.add_theme_color_override("icon_normal_color", c)
		btn.add_theme_color_override("icon_hover_color", c.lightened(0.18) if EWTheme.active_mode == EWTheme.Mode.BLUEPRINT_DARK else c.darkened(0.12))
		btn.add_theme_color_override("icon_pressed_color", Color.WHITE)
		btn.add_theme_color_override(
			"icon_disabled_color",
			Color(0.56, 0.62, 0.72, 0.68) if EWTheme.active_mode == EWTheme.Mode.BLUEPRINT_DARK else Color(0.45, 0.43, 0.39, 0.70)
		)


static func sync_btn_icon_tint(btn: Button, tint: Color) -> void:
	if btn == null:
		return
	btn.add_theme_color_override("icon_normal_color", tint)
	btn.add_theme_color_override("icon_hover_color", tint.lightened(0.16))
	btn.add_theme_color_override("icon_pressed_color", Color.WHITE)


static func make_ornament_divider(max_h: float = 14.0, alpha: float = 0.90) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = EWTheme.load_ui_tex(EWTheme.UI_CREST_DIVIDER)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(0, max_h)
	tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr.modulate = Color(1.0, 1.0, 1.0, alpha)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func make_header_strip(icon_name: String, title_text: String, danger: bool = false) -> PanelContainer:
	## Deep royal lacquer / crimson enamel miniature nameplate header for HUD cards.
	var strip := PanelContainer.new()
	strip.theme_type_variation = &"PanelHeaderDanger" if danger else &"PanelHeaderStrip"
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(h)
	var ico_col := Color(1.0, 0.78, 0.76) if danger else Color(0.96, 0.82, 0.46)
	if icon_name != "":
		h.add_child(make_icon_rect(icon_name, 12.0, ico_col))
	var lb := Label.new()
	lb.text = title_text
	lb.add_theme_font_override("font", EWTheme.create_bold_font())
	lb.add_theme_font_size_override("font_size", EWTheme.FONT_MICRO)
	lb.add_theme_color_override("font_color", Color(1.0, 0.90, 0.88) if danger else Color(0.98, 0.88, 0.56))
	lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(lb)
	return strip


static func make_keycap(key_txt: String, font_sz: int = 10) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.theme_type_variation = &"PanelKeycap"
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lb := Label.new()
	lb.text = key_txt
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.add_theme_font_override("font", EWTheme.create_bold_font())
	lb.add_theme_font_size_override("font_size", font_sz)
	lb.add_theme_color_override("font_color", Color(0.99, 0.90, 0.58))
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(lb)
	return pc


static func make_badge_pill(text: String, bg: Color, border: Color, txt_col: Color, font_sz: int = 11) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_theme_stylebox_override("panel", EWTheme.make_box(bg, border, 1, 5, 2, 7))
	var lb := Label.new()
	lb.text = text
	lb.add_theme_font_override("font", EWTheme.create_bold_font())
	lb.add_theme_font_size_override("font_size", font_sz)
	lb.add_theme_color_override("font_color", txt_col)
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(lb)
	return pc


static func populate_flux_pips(container: HBoxContainer, cur_flux: int, max_flux: int) -> void:
	if container == null:
		return
	for ch in container.get_children():
		container.remove_child(ch)
		ch.queue_free()
	var mx := maxi(1, max_flux)
	for i in range(mx):
		var filled := i < cur_flux
		var tint := Color(0.98, 0.78, 0.24) if filled else (
			Color(0.54, 0.62, 0.74, 0.52) if EWTheme.active_mode == EWTheme.Mode.BLUEPRINT_DARK else Color(0.62, 0.52, 0.34, 0.45)
		)
		var gem := make_icon_rect("flux" if filled else "flux_empty", 13.0, tint)
		container.add_child(gem)


static func add_corner_flourishes(target: Control, inset: float = 6.0, sz: float = 28.0, alpha: float = 0.78) -> void:
	var tex := EWTheme.load_ui_tex(EWTheme.UI_CORNER_ORNAMENT)
	if tex == null or target == null:
		return
	var specs: Array[Array] = [
		[Control.PRESET_TOP_LEFT, inset, inset, false, false],
		[Control.PRESET_TOP_RIGHT, -inset - sz, inset, true, false],
		[Control.PRESET_BOTTOM_LEFT, inset, -inset - sz, false, true],
		[Control.PRESET_BOTTOM_RIGHT, -inset - sz, -inset - sz, true, true],
	]
	for sp: Array in specs:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.flip_h = bool(sp[3])
		tr.flip_v = bool(sp[4])
		tr.modulate = Color(1.0, 1.0, 1.0, alpha)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.size = Vector2(sz, sz)
		tr.set_anchors_preset(int(sp[0]))
		tr.position = Vector2(float(sp[1]), float(sp[2]))
		target.add_child(tr)


static func build_skill_tile(
	label_text: String,
	hotkey: String,
	coin_tex: Texture2D,
	vec_icon_name: String,
	accent_col: Color,
	tooltip_txt: String,
	opts: Dictionary,
	on_press: Callable,
	node_name: String
) -> Button:
	## Sculpted tactile JRPG action medallion button with floating keycap, emblem coin,
	## element-rim active glow, optional Flux diamond cost pip, and crisp bold title.
	var is_active := bool(opts.get("active", false))
	var is_disabled := bool(opts.get("disabled", false))
	var is_glow := bool(opts.get("glow", false))
	var is_seq := bool(opts.get("sequence", false))
	var flux_cost := int(opts.get("flux_cost", 0))
	var min_w := float(opts.get("min_w", 98.0))

	var btn := Button.new()
	btn.name = node_name
	btn.tooltip_text = tooltip_txt
	btn.disabled = is_disabled
	btn.custom_minimum_size = Vector2(min_w, 46.0)
	btn.pressed.connect(on_press)
	if is_glow:
		btn.theme_type_variation = &"ButtonTutorialGlow"
	elif is_active:
		btn.theme_type_variation = &"ButtonSkillTileActive"
	elif is_seq:
		btn.theme_type_variation = &"ButtonSequence"
	else:
		btn.theme_type_variation = &"ButtonSkillTile"

	if is_active:
		var act_sb := EWTheme.make_box(
			Color(0.11, 0.19, 0.32, 0.99), accent_col.lightened(0.12), 2, 9, 3, 6, 9, 3
		)
		act_sb.shadow_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.42)
		btn.add_theme_stylebox_override("normal", act_sb)

	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: Array in [["margin_left", 5], ["margin_right", 6], ["margin_top", 3], ["margin_bottom", 3]]:
		pad.add_theme_constant_override(String(side[0]), int(side[1]))
	btn.add_child(pad)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(row)

	# Medallion coin icon or tinted geometric vector emblem
	if coin_tex != null:
		var rim := PanelContainer.new()
		rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rim.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var rim_col := accent_col.lightened(0.20) if is_active else Color(accent_col.r, accent_col.g, accent_col.b, 0.72)
		rim.add_theme_stylebox_override("panel", EWTheme.make_box(Color(0.08, 0.11, 0.17, 0.92), rim_col, 1, 18, 0, 0))
		var coin_r := TextureRect.new()
		coin_r.texture = coin_tex
		coin_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		coin_r.custom_minimum_size = Vector2(32, 32)
		coin_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin_r.modulate = Color(0.75, 0.74, 0.72, 0.62) if is_disabled else Color.WHITE
		rim.add_child(coin_r)
		row.add_child(rim)
	elif vec_icon_name != "":
		var icon_bg := PanelContainer.new()
		icon_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var bg_tint := Color(accent_col.r, accent_col.g, accent_col.b, 0.22 if not is_disabled else 0.08)
		icon_bg.add_theme_stylebox_override("panel", EWTheme.make_box(bg_tint, Color(accent_col.r, accent_col.g, accent_col.b, 0.72), 1, 13, 4, 4))
		var ic_col := Color(0.98, 0.95, 0.86) if (is_active or is_seq) else accent_col
		if is_disabled:
			ic_col = Color(0.55, 0.54, 0.50, 0.70)
		icon_bg.add_child(make_icon_rect(vec_icon_name, 15.0, ic_col))
		row.add_child(icon_bg)

	# Text + tiny hotkey / Flux cost row
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 1)
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(tv)

	var meta_h := HBoxContainer.new()
	meta_h.add_theme_constant_override("separation", 3)
	meta_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(meta_h)
	if hotkey != "":
		var kc := make_keycap(hotkey, 9)
		if is_disabled:
			kc.modulate.a = 0.65
		meta_h.add_child(kc)
	if flux_cost > 0:
		var fc_col := Color(1.0, 0.84, 0.34) if not is_disabled else Color(0.62, 0.58, 0.48, 0.75)
		meta_h.add_child(make_icon_rect("flux", 10.0, fc_col))
		var fl := Label.new()
		fl.text = "%d" % flux_cost
		fl.add_theme_font_override("font", EWTheme.create_bold_font())
		fl.add_theme_font_size_override("font_size", 10)
		fl.add_theme_color_override("font_color", fc_col if (is_active or is_seq or EWTheme.active_mode == EWTheme.Mode.BLUEPRINT_DARK) else EWTheme.col("gold"))
		fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		meta_h.add_child(fl)

	var lbl := Label.new()
	lbl.text = label_text
	var lbl_font := EWTheme.create_bold_font()
	lbl.add_theme_font_override("font", lbl_font)
	lbl.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
	var txt_col := EWTheme.col("text")
	if is_glow:
		txt_col = Color(0.28, 0.16, 0.02) if EWTheme.active_mode == EWTheme.Mode.ATELIER_LIGHT else Color(1.0, 0.96, 0.66)
	elif is_active:
		txt_col = Color(1.0, 0.95, 0.76)
	elif is_seq:
		txt_col = Color(0.95, 0.89, 1.0)
	elif is_disabled:
		txt_col = Color(0.50, 0.49, 0.46, 0.82) if EWTheme.active_mode == EWTheme.Mode.ATELIER_LIGHT else Color(0.56, 0.62, 0.72, 0.78)
	lbl.add_theme_color_override("font_color", txt_col)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(lbl)

	# Compute exact minimum width from measured text + icon/coin + padding (zero clipping!)
	var txt_w := lbl_font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, EWTheme.FONT_CAPTION).x
	var meta_w := (20.0 if hotkey != "" else 0.0) + (24.0 if flux_cost > 0 else 0.0)
	var lead_w := 39.0 if coin_tex != null else (30.0 if vec_icon_name != "" else 0.0)
	var auto_w := ceilf(lead_w + maxf(txt_w, meta_w) + 18.0)
	btn.custom_minimum_size = Vector2(maxf(min_w, auto_w), 46.0)

	# Keep native button text empty so custom layout renders cleanly with zero double text
	btn.text = ""
	# Expose semantic label for accessibility/inspection without affecting draw
	btn.set_meta("_ew_label", label_text)
	return btn


static func build_entry_card(
	icon_name: String, badge_text: String, title_text: String, desc_lines: Array[String],
	cta_text: String, accent_col: Color, featured: bool, on_press: Callable
) -> Button:
	## Artisan Welcome Screen entryway plaque with engraved crest medallion, tier ribbon & clean CTA.
	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(236, 232)
	btn.theme_type_variation = &"ButtonCardFeatured" if featured else &"ButtonCard"
	btn.pressed.connect(on_press)

	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: Array in [["margin_left", 16], ["margin_right", 16], ["margin_top", 16], ["margin_bottom", 14]]:
		pad.add_theme_constant_override(String(side[0]), int(side[1]))
	btn.add_child(pad)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(vb)

	# Top tier ribbon pill
	var top_c := CenterContainer.new()
	top_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top_c)
	var b_bg := Color(0.95, 0.78, 0.34, 0.24) if featured else Color(accent_col.r, accent_col.g, accent_col.b, 0.14)
	var b_fg := Color(1.0, 0.91, 0.56) if featured else accent_col
	top_c.add_child(make_badge_pill(badge_text, b_bg, Color(b_fg.r, b_fg.g, b_fg.b, 0.76), b_fg, 10))

	# Medallion Emblem
	var ic_c := CenterContainer.new()
	ic_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(ic_c)
	var med := PanelContainer.new()
	med.mouse_filter = Control.MOUSE_FILTER_IGNORE
	med.add_theme_stylebox_override("panel", EWTheme.make_box(
		Color(0.18, 0.25, 0.38, 0.90) if featured else Color(accent_col.r, accent_col.g, accent_col.b, 0.12),
		Color(0.95, 0.78, 0.36, 0.95) if featured else Color(accent_col.r, accent_col.g, accent_col.b, 0.72),
		2 if featured else 1, 28, 12, 12
	))
	med.add_child(make_icon_rect(icon_name, 26.0, Color(1.0, 0.90, 0.54) if featured else accent_col))
	ic_c.add_child(med)

	# Noble Serif Title
	var t_lbl := Label.new()
	t_lbl.text = title_text
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_lbl.add_theme_font_override("font", EWTheme.create_serif_font())
	t_lbl.add_theme_font_size_override("font_size", 18)
	t_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.80) if featured else EWTheme.col("text"))
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(t_lbl)

	vb.add_child(make_ornament_divider(10.0, 0.75 if featured else 0.55))

	# Concise legible description lines
	var d_col := Color(0.86, 0.90, 0.96) if featured else EWTheme.col("subtle")
	var d_lbl := Label.new()
	d_lbl.text = "\n".join(PackedStringArray(desc_lines))
	d_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d_lbl.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
	d_lbl.add_theme_constant_override("line_spacing", 4)
	d_lbl.add_theme_color_override("font_color", d_col)
	d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(d_lbl)

	# Bottom CTA strip
	var cta_bar := PanelContainer.new()
	cta_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cta_bar.add_theme_stylebox_override("panel", EWTheme.make_box(
		Color(0.92, 0.74, 0.30, 0.96) if featured else Color(0.11, 0.17, 0.28, 0.92),
		Color(1.0, 0.90, 0.56) if featured else Color(accent_col.r, accent_col.g, accent_col.b, 0.72),
		1, 7, 5, 10
	))
	var cta_lbl := Label.new()
	cta_lbl.text = cta_text
	cta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cta_lbl.add_theme_font_override("font", EWTheme.create_bold_font())
	cta_lbl.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
	cta_lbl.add_theme_color_override("font_color", Color(0.10, 0.14, 0.22) if featured else Color(0.98, 0.93, 0.80))
	cta_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cta_bar.add_child(cta_lbl)
	vb.add_child(cta_bar)

	return btn
