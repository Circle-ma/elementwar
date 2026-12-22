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
	var badge_pill := make_badge_pill(badge_text, Color.TRANSPARENT, Color.TRANSPARENT, Color.WHITE, 10)
	var badge_lbl := badge_pill.get_child(0) as Label
	top_c.add_child(badge_pill)

	# Medallion Emblem
	var ic_c := CenterContainer.new()
	ic_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(ic_c)
	var med := PanelContainer.new()
	med.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var med_ic := make_icon_rect(icon_name, 26.0, Color.WHITE)
	med.add_child(med_ic)
	ic_c.add_child(med)

	# Noble Serif Title (live theme-bound for non-featured cards!)
	var t_lbl := Label.new()
	t_lbl.text = title_text
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_lbl.add_theme_font_override("font", EWTheme.create_serif_font())
	t_lbl.add_theme_font_size_override("font_size", 18)
	if featured:
		t_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.80))
	else:
		EWTheme.bind_color(t_lbl, "text")
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(t_lbl)

	vb.add_child(make_ornament_divider(10.0, 0.75 if featured else 0.55))

	# Concise legible description lines (live theme-bound for non-featured cards!)
	var d_lbl := Label.new()
	d_lbl.text = "\n".join(PackedStringArray(desc_lines))
	d_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d_lbl.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
	d_lbl.add_theme_constant_override("line_spacing", 4)
	if featured:
		d_lbl.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))
	else:
		EWTheme.bind_color(d_lbl, "subtle")
	d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(d_lbl)

	# Bottom CTA strip
	var cta_bar := PanelContainer.new()
	cta_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cta_lbl := Label.new()
	cta_lbl.text = cta_text
	cta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cta_lbl.add_theme_font_override("font", EWTheme.create_bold_font())
	cta_lbl.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
	cta_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cta_bar.add_child(cta_lbl)
	vb.add_child(cta_bar)

	btn.set_meta("_ew_entry_meta", {
		"badge_pill": badge_pill, "badge_lbl": badge_lbl,
		"med": med, "icon": med_ic,
		"cta_bar": cta_bar, "cta_lbl": cta_lbl,
		"accent": accent_col, "featured": featured,
	})
	refresh_entry_card_theme(btn)
	return btn


static func refresh_entry_card_theme(btn: Button) -> void:
	## Re-syncs Welcome entryway plaque accents & contrast surfaces on live theme switches.
	if btn == null or not btn.has_meta("_ew_entry_meta"):
		return
	var meta: Dictionary = btn.get_meta("_ew_entry_meta") as Dictionary
	var featured := bool(meta.get("featured", false))
	var dark := EWTheme.active_mode == EWTheme.Mode.BLUEPRINT_DARK
	var accent_col: Color = meta.get("accent", Color(0.76, 0.52, 0.08)) as Color
	var adapt_fg := accent_col.lightened(0.46) if dark else accent_col

	var b_bg := Color(0.95, 0.78, 0.34, 0.24) if featured else Color(adapt_fg.r, adapt_fg.g, adapt_fg.b, 0.16 if dark else 0.12)
	var b_fg := Color(1.0, 0.91, 0.56) if featured else adapt_fg
	var badge_pill: PanelContainer = meta.get("badge_pill", null) as PanelContainer
	var badge_lbl: Label = meta.get("badge_lbl", null) as Label
	if badge_pill != null:
		badge_pill.add_theme_stylebox_override("panel", EWTheme.make_box(b_bg, Color(b_fg.r, b_fg.g, b_fg.b, 0.76), 1, 5, 2, 7))
	if badge_lbl != null:
		badge_lbl.add_theme_color_override("font_color", b_fg)

	var med: PanelContainer = meta.get("med", null) as PanelContainer
	var med_ic: TextureRect = meta.get("icon", null) as TextureRect
	if med != null:
		med.add_theme_stylebox_override("panel", EWTheme.make_box(
			Color(0.18, 0.25, 0.38, 0.90) if featured else Color(adapt_fg.r, adapt_fg.g, adapt_fg.b, 0.16 if dark else 0.12),
			Color(0.95, 0.78, 0.36, 0.95) if featured else Color(adapt_fg.r, adapt_fg.g, adapt_fg.b, 0.74),
			2 if featured else 1, 28, 12, 12
		))
	if med_ic != null:
		med_ic.modulate = Color(1.0, 0.90, 0.54) if featured else adapt_fg

	var cta_bar: PanelContainer = meta.get("cta_bar", null) as PanelContainer
	var cta_lbl: Label = meta.get("cta_lbl", null) as Label
	if cta_bar != null:
		cta_bar.add_theme_stylebox_override("panel", EWTheme.make_box(
			Color(0.92, 0.74, 0.30, 0.96) if featured else (Color(0.17, 0.24, 0.38, 0.96) if dark else Color(0.11, 0.17, 0.28, 0.92)),
			Color(1.0, 0.90, 0.56) if featured else Color(adapt_fg.r, adapt_fg.g, adapt_fg.b, 0.78),
			1, 7, 5, 10
		))
	if cta_lbl != null:
		cta_lbl.add_theme_color_override("font_color", Color(0.10, 0.14, 0.22) if featured else Color(0.98, 0.93, 0.80))


static func build_agent_ui_snapshot(main: MainController) -> Dictionary:
	var vp_size := main.size
	var controls: Dictionary = {}
	var defects: Array[String] = []
	var named_refs: Dictionary = {
		"RootMargin": main.root_margin, "BoardView": main.board_view,
		"TopNavCapsule": main.top_nav_capsule, "TopStatusCapsule": main.top_status_capsule,
		"TopToolsCapsule": main.top_tools_capsule, "ObjectiveCard": main.objective_card,
		"SquadCard": main.squad_card, "IntentCard": main.intent_card,
		"InspectorPill": main.inspector_pill, "BottomDeckPanel": main.bottom_deck_panel,
		"BtnTutorial": main.btn_tutorial, "BtnExpedition": main.btn_expedition,
		"BtnContinueRun": main.btn_continue_run, "ScenarioSelector": main.scenario_opt,
		"BtnPulsePreview": main.btn_pulse_preview, "BtnCodex": main.btn_codex,
		"BtnSandbox": main.btn_sandbox, "BtnSettings": main.btn_settings, "BtnQuit": main.btn_quit,
		"LblSequence": main.lbl_sequence, "LblBiome": main.lbl_biome,
		"LblRoundBeat": main.lbl_round_beat, "LblWind": main.lbl_wind, "LblFlux": main.lbl_flux,
		"RightSidebar": main.right_panel, "SandboxPanel": main.sandbox_panel,
		"ActionBar": main.action_bar, "DirBar": main.dir_bar,
		"BtnUndo": main.btn_undo, "BtnResetTurn": main.btn_reset_turn, "BtnEndTurn": main.btn_end_turn,
		"CoachPanel": main.tutorial_ui.coach_panel if main.tutorial_ui != null else null,
		"ResultOverlay": main.result_overlay, "CampaignDraftOverlay": main.campaign_overlay,
	}
	for cname in named_refs.keys():
		var ctrl: Control = named_refs[cname] as Control
		if ctrl == null:
			continue
		var vis := ctrl.is_visible_in_tree()
		var r := ctrl.get_global_rect()
		controls[cname] = {
			"visible": vis,
			"x": snappedf(r.position.x, 0.1), "y": snappedf(r.position.y, 0.1),
			"w": snappedf(r.size.x, 0.1), "h": snappedf(r.size.y, 0.1),
			"cx": snappedf(r.position.x + r.size.x * 0.5, 0.1),
			"cy": snappedf(r.position.y + r.size.y * 0.5, 0.1),
		}
		if vis:
			if r.size.x <= 0.5 or r.size.y <= 0.5:
				defects.append("Zero-size visible control: %s (%s)" % [cname, r.size])
			if r.position.x < -1.0 or r.position.y < -1.0 or r.end.x > vp_size.x + 1.5 or r.end.y > vp_size.y + 1.5:
				defects.append("Control %s overflows viewport %s: rect=%s" % [cname, vp_size, r])

	var hud_pairs: Array[Array] = [
		["CoachPanel", "InspectorPill"],
		["CoachPanel", "RightSidebar"],
		["TopNavCapsule", "TopStatusCapsule"],
		["TopStatusCapsule", "TopToolsCapsule"],
	]
	for pair: Array in hud_pairs:
		var a_ctrl: Control = named_refs.get(String(pair[0]), null) as Control
		var b_ctrl: Control = named_refs.get(String(pair[1]), null) as Control
		if a_ctrl != null and b_ctrl != null and a_ctrl.is_visible_in_tree() and b_ctrl.is_visible_in_tree():
			var inter := a_ctrl.get_global_rect().intersection(b_ctrl.get_global_rect())
			if inter.size.x > 1.0 and inter.size.y > 1.0:
				defects.append("HUD overlap: %s intersects %s (%s)" % [pair[0], pair[1], inter])

	var vp_area := maxf(1.0, vp_size.x * vp_size.y)
	var hud_area := 0.0
	for p: Control in [
		main.top_nav_capsule, main.top_status_capsule, main.top_tools_capsule,
		main.objective_card, main.squad_card, main.intent_card,
		main.inspector_pill, main.right_panel, main.sandbox_panel, main.bottom_deck_panel,
	]:
		if p != null and p.is_visible_in_tree():
			var pr := p.get_global_rect()
			hud_area += maxf(0.0, pr.size.x) * maxf(0.0, pr.size.y)

	var rm: Control = main.root_margin
	var min_sz: Vector2 = rm.get_combined_minimum_size() if rm != null else Vector2.ZERO
	var layout_fits: bool = (
		min_sz.x <= vp_size.x + 0.5 and min_sz.y <= vp_size.y + 0.5 and
		(rm == null or (rm.size.x <= vp_size.x + 0.5 and rm.size.y <= vp_size.y + 0.5))
	)
	if not layout_fits:
		defects.append("RootMargin min_size %s exceeds viewport %s" % [min_sz, vp_size])

	var truncated_labels: Array[String] = []
	_collect_truncated_controls(main, truncated_labels)
	if not truncated_labels.is_empty():
		defects.append("Truncated labels detected (%d): %s" % [truncated_labels.size(), ", ".join(truncated_labels)])
	var overlay_metrics: Dictionary = {"face_occlusion_count": 0, "face_occlusion_px": 0.0}
	var optical_metrics: Dictionary = {"subviewport_size": [0, 0], "dof_enabled": false, "sdfgi_enabled": false}
	if main.board_view != null and main.board_view.skin is EWDioramaSkin:
		var ds: EWDioramaSkin = main.board_view.skin as EWDioramaSkin
		overlay_metrics = ds.get_last_overlay_metrics()
		optical_metrics = ds.get_optical_telemetry()
	if int(overlay_metrics.get("face_occlusion_count", 0)) > 0:
		defects.append("Face occlusion detected: %d badge(s) (%.1f px)" % [
			int(overlay_metrics.get("face_occlusion_count", 0)),
			float(overlay_metrics.get("face_occlusion_px", 0.0)),
		])
	var ogg_cnt: int = int(main.audio.call("get_loaded_ogg_count")) if (main.audio != null and main.audio.has_method("get_loaded_ogg_count")) else 0

	var st := main.state
	var cam_info: Dictionary = main.board_view.get_camera_orbit() if main.board_view != null else {}
	return {
		"ok": defects.is_empty(),
		"viewport": {"w": snappedf(vp_size.x, 0.1), "h": snappedf(vp_size.y, 0.1)},
		"root_min_size": {"w": snappedf(min_sz.x, 0.1), "h": snappedf(min_sz.y, 0.1)},
		"layout_fits": layout_fits,
		"truncated_labels": truncated_labels,
		"truncated_count": truncated_labels.size(),
		"face_occlusion_count": int(overlay_metrics.get("face_occlusion_count", 0)),
		"face_occlusion_px": snappedf(float(overlay_metrics.get("face_occlusion_px", 0.0)), 0.1),
		"optical": optical_metrics,
		"audio_ogg_count": ogg_cnt,
		"hud_metrics": {
			"viewport_area": snappedf(vp_area, 1.0),
			"hud_panel_area": snappedf(hud_area, 1.0),
			"unobstructed_ratio": snappedf(clampf(1.0 - (hud_area / vp_area), 0.0, 1.0), 0.001),
		},
		"scenario_id": st.scenario_id if st != null else "",
		"round": st.round if st != null else 0,
		"beat": String(EWSerializer.BEAT_TO_STR.get(st.beat, "")) if st != null else "",
		"flux": st.flux if st != null else 0,
		"max_flux": st.config.max_flux if st != null else 0,
		"sequence_rank": st.sequence_rank if st != null else 0,
		"wind": String(EWSerializer.DIR_TO_STR.get(st.wind, "CALM")) if st != null else "",
		"ambient_temp": String(EWSerializer.AMB_TO_STR.get(st.ambient_temp, "TEMPERATE")) if st != null else "",
		"hero_count": st.get_heroes().size() if st != null else 0,
		"enemy_count": st.get_enemies().size() if st != null else 0,
		"intent_count": st.intents.size() if st != null else 0,
		"game_status": st.game_status if st != null else "",
		"state_hash": st.compute_hash() if st != null else 0,
		"state_hash_hex": st.compute_hash_hex() if st != null else "",
		"app_screen": main.app_flow.get_screen_name() if main.app_flow != null else "BATTLE",
		"skin_id": main.board_view.skin.get_skin_id() if (main.board_view != null and main.board_view.skin != null) else "",
		"locale": EWLocale.current_locale,
		"has_saved_run": EWStorage.has_active_run(),
		"campaign_active": main.campaign.active if main.campaign != null else false,
		"campaign_stage_index": main.campaign.stage_index if main.campaign != null else 0,
		"tutorial_active": main.tutorial_active,
		"sandbox_open": main.sandbox_open,
		"undo_depth": main.app_flow.undo_stack.size() if main.app_flow != null else 0,
		"command_log_len": main.app_flow.command_log.size() if main.app_flow != null else 0,
		"selected_hero_id": main.selected_hero_id,
		"active_mode": main.active_mode,
		"active_skill_id": main.active_skill_id,
		"empower_on": main.empower_on,
		"blocking_modal": main.has_blocking_modal(),
		"camera_orbit": {
			"yaw_offset_deg": snappedf(float(cam_info.get("yaw_offset_deg", 0.0)), 0.1),
			"pitch_offset_deg": snappedf(float(cam_info.get("pitch_offset_deg", 0.0)), 0.1),
			"zoom_factor": snappedf(float(cam_info.get("zoom_factor", 1.0)), 0.001),
		},
		"defects": defects,
		"controls": controls,
		"board_geometry": main.board_view.get_grid_geometry() if main.board_view != null else {},
	}


static func _collect_truncated_controls(node: Node, out: Array[String]) -> void:
	if node is Control:
		var c: Control = node as Control
		if not c.is_visible_in_tree():
			return
		var f: Font = c.get_theme_font("font")
		var fs: int = c.get_theme_font_size("font_size")
		if c is Label:
			var lb: Label = c as Label
			if lb.text != "":
				if lb.text.contains("...") or lb.text.contains("…"):
					out.append("%s:%s" % [lb.name, lb.text])
				elif lb.autowrap_mode == TextServer.AUTOWRAP_OFF and lb.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
					if f != null and lb.size.x > 4.0 and f.get_string_size(lb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > lb.size.x + 3.0:
						out.append("%s:%s" % [lb.name, lb.text])
		elif c is Button:
			var bt: Button = c as Button
			if bt.text != "":
				if bt.text.contains("...") or bt.text.contains("…"):
					out.append("%s:%s" % [bt.name, bt.text])
				elif bt.clip_text and f != null and bt.size.x > 4.0:
					var pad_w := 34.0 if (bt is OptionButton) else (float(bt.icon.get_width()) + 20.0 if bt.icon != null else 16.0)
					if f.get_string_size(bt.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > maxf(4.0, bt.size.x - pad_w) + 3.0:
						out.append("%s:%s" % [bt.name, bt.text])
	for ch in node.get_children():
		_collect_truncated_controls(ch, out)
