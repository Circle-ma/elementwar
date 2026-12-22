class_name CampaignDraftUI
extends RefCounted

## Expedition Inter-Stage Relic Draft & Rest/Reforge Modal Controller.
## Displays 3 tall 2:3 thin 3D papercraft bas-relief Tarot Bookmark Cards with interactive
## champagne-gold foil glint shader, selected wax-seal pill & next-stage intel.

signal draft_confirmed(relic_id: String, recipient_hero_id: String)
signal rest_chosen

const SHADER_FOIL := preload("res://shaders/foil_tarot_2d.gdshader")
const UNLOCK_HINTS: Dictionary = {
	8: "：全技能靈能增幅",
	7: "：[T] 延時符 (Overwatch)",
	6: "：[L] 物質轉律 (Rewrite Law)",
}

var backdrop: ColorRect
var overlay: PanelContainer
var lbl_title: Label
var lbl_sub: Label
var hero_opt: OptionButton
var relics_box: HBoxContainer
var selected_relic_id: String = ""
var visual_pack: EWVisualPack = null
var _card_mats: Dictionary = {} # relic_id -> ShaderMaterial
var _card_panels: Dictionary = {} # relic_id -> PanelContainer
var _card_seals: Dictionary = {} # relic_id -> Control
var _card_tweens: Dictionary = {} # relic_id -> Tween


func build_into(parent_ctrl: Control) -> void:
	var m := EWTheme.create_modal(parent_ctrl, Vector2(860, 560), &"PanelModal", EWTheme.COLOR_BACKDROP, false)
	backdrop = m["backdrop"]
	overlay = m["panel"]
	overlay.theme = EWTheme.build_ivory_modal_theme(EWTheme.create_ui_font())
	overlay.visible = false
	var v: VBoxContainer = m["body"]
	v.add_theme_constant_override("separation", 10)

	lbl_title = EWTheme.make_label("", EWTheme.FONT_HEADING, "", "", false, false)
	lbl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_title.add_theme_font_override("font", EWTheme.create_serif_font())
	lbl_title.add_theme_color_override("font_color", EWTheme.ivory_col("gold"))
	v.add_child(lbl_title)

	v.add_child(EWUICraft.make_ornament_divider(12.0, 0.90))

	lbl_sub = EWTheme.make_label("", EWTheme.FONT_CAPTION, "", "", true)
	lbl_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_sub.add_theme_color_override("font_color", EWTheme.ivory_col("subtle"))
	lbl_sub.add_theme_constant_override("line_spacing", 4)
	v.add_child(lbl_sub)

	# Dark Prussian-lacquer hero recipient selector bar
	var rec_c := CenterContainer.new()
	v.add_child(rec_c)
	var rec_bar := PanelContainer.new()
	rec_bar.theme_type_variation = &"PanelHeaderStrip"
	rec_bar.add_theme_stylebox_override("panel", EWTheme.make_box(
		Color(0.11, 0.16, 0.25, 0.96), Color(0.84, 0.67, 0.34, 0.88), 1, 8, 5, 14
	))
	rec_c.add_child(rec_bar)
	var rec_h := HBoxContainer.new()
	rec_h.alignment = BoxContainer.ALIGNMENT_CENTER
	rec_h.add_theme_constant_override("separation", 8)
	rec_bar.add_child(rec_h)
	rec_h.add_child(EWUICraft.make_icon_rect("crown", 14.0, Color(0.98, 0.84, 0.44)))
	var rec_lbl := EWTheme.make_label("配戴封印物英雄")
	rec_lbl.add_theme_font_override("font", EWTheme.create_bold_font())
	rec_lbl.add_theme_font_size_override("font_size", EWTheme.FONT_CAPTION)
	rec_lbl.add_theme_color_override("font_color", Color(0.98, 0.90, 0.64))
	rec_h.add_child(rec_lbl)
	hero_opt = OptionButton.new()
	EWTheme.configure_bounded_option(hero_opt, 270.0)
	_populate_hero_opt(null, null)
	rec_h.add_child(hero_opt)

	relics_box = HBoxContainer.new()
	relics_box.alignment = BoxContainer.ALIGNMENT_CENTER
	relics_box.add_theme_constant_override("separation", 18)
	relics_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(relics_box)

	var draft_btns := HBoxContainer.new()
	draft_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	draft_btns.add_theme_constant_override("separation", 12)
	v.add_child(draft_btns)

	var btn_take := EWTheme.make_button(
		"收容封印物並進軍 (+2 HP) →",
		func() -> void: draft_confirmed.emit(selected_relic_id, get_selected_hero_id()),
		"", "", &"ButtonEndTurn", EWTheme.FONT_SMALL, true
	)
	btn_take.add_theme_font_override("font", EWTheme.create_serif_font())
	draft_btns.add_child(btn_take)

	var btn_rest := EWTheme.make_button(
		"放棄封印物・休整淨化 (全隊+3HP / 下關+1靈能)",
		func() -> void: rest_chosen.emit(), "", "", &"", EWTheme.FONT_SMALL, true
	)
	EWUICraft.apply_btn_icon(btn_rest, "star_crest", 14, "cyan")
	btn_rest.add_theme_font_override("font", EWTheme.create_bold_font())
	btn_rest.add_theme_color_override("font_color", EWTheme.ivory_col("cyan"))
	draft_btns.add_child(btn_rest)


func _populate_hero_opt(campaign: EWCampaign, state: EWState) -> void:
	hero_opt.clear()
	var h_idx := 0
	for arch_key: String in EWTypes.HEROES.keys():
		var hdef: Dictionary = EWTypes.HEROES[arch_key]
		var hid := String(hdef["id"])
		var label := String(hdef["display_name"])
		if campaign != null and state != null:
			var cur_hp := int(state.bodies[hid].hp) if state.bodies.has(hid) else 0
			var owned_names: PackedStringArray = []
			for orid in campaign.hero_relics.get(hid, []):
				if EWTypes.RELICS.has(String(orid)):
					owned_names.append(String(EWTypes.RELICS[String(orid)]["short"]))
			var rel_tag := (" · " + "/".join(owned_names)) if not owned_names.is_empty() else " · 無封印物"
			label = "%s (HP %d/%d%s)" % [label, cur_hp, int(hdef["hp"]), rel_tag]
		hero_opt.add_item(label)
		hero_opt.set_item_metadata(h_idx, hid)
		h_idx += 1
	hero_opt.select(0)


func set_visible(vis: bool) -> void:
	if not vis:
		for tw_raw in _card_tweens.values():
			var tw: Tween = tw_raw as Tween
			if tw != null and tw.is_valid():
				tw.kill()
		_card_tweens.clear()
	if backdrop != null:
		backdrop.visible = vis
	if overlay != null:
		overlay.visible = vis


func is_visible() -> bool:
	return overlay != null and overlay.visible


func get_selected_hero_id() -> String:
	return String(hero_opt.get_item_metadata(maxi(0, hero_opt.selected)))


func open(campaign: EWCampaign, state: EWState, pack: EWVisualPack = null) -> void:
	if pack != null:
		visual_pack = pack
	var cur_r := campaign.get_current_rank()
	var nxt_r := campaign.get_next_rank()
	lbl_title.text = "第 %d 戰域克復 · 序列晉升 %d → %d" % [campaign.stage_index + 1, cur_r, nxt_r]
	var unlock_hint := "解鎖《序列 %d》%s" % [nxt_r, String(UNLOCK_HINTS.get(nxt_r, ""))]
	var sub_lines: Array[String] = [
		"%s。抉擇：【收容雙刃封印物 (+2 HP)】或【放棄並休整淨化 (+3 HP & 下關起手 +1 靈能)】" % unlock_hint
	]
	var nxt_info := campaign.get_next_stage_preview()
	if not nxt_info.is_empty():
		sub_lines.append("下關情報：%s〔%s〕｜目標：%s" % [
			String(nxt_info.get("title", "")),
			String(nxt_info.get("biome_name", "")),
			String(nxt_info.get("objective", ""))
		])
	lbl_sub.text = "\n".join(sub_lines)

	_populate_hero_opt(campaign, state)
	_card_mats.clear()
	_card_panels.clear()
	_card_seals.clear()
	_card_tweens.clear()
	EWMainHUD.clear_container(relics_box)

	var offer := campaign.get_relic_offer()
	selected_relic_id = offer[0] if not offer.is_empty() else ""
	for rid in offer:
		relics_box.add_child(_build_tarot_card(rid))
	highlight_selection(false)
	set_visible(true)
	_animate_open_deal(offer)


func _animate_open_deal(offer: Array[String]) -> void:
	if EWStorage.is_headless() or overlay == null or not overlay.is_inside_tree():
		return
	if backdrop != null:
		backdrop.modulate.a = 0.0
		var btw := backdrop.create_tween()
		btw.tween_property(backdrop, "modulate:a", 1.0, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	overlay.pivot_offset = overlay.size * 0.5
	overlay.scale = Vector2(0.95, 0.95)
	overlay.modulate.a = 0.0
	var otw := overlay.create_tween()
	otw.set_parallel(true)
	otw.set_ease(Tween.EASE_OUT)
	otw.tween_property(overlay, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK)
	otw.tween_property(overlay, "modulate:a", 1.0, 0.10).set_trans(Tween.TRANS_CUBIC)
	for i in range(offer.size()):
		var rid := offer[i]
		var pnl: PanelContainer = _card_panels.get(rid, null) as PanelContainer
		if not is_instance_valid(pnl):
			continue
		var tgt := 1.022 if rid == selected_relic_id else 1.0
		pnl.pivot_offset = pnl.size * 0.5
		pnl.scale = Vector2(0.90, 0.90)
		pnl.modulate.a = 0.0
		var tw := pnl.create_tween()
		tw.tween_interval(float(i) * 0.025)
		tw.set_parallel(true)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(pnl, "modulate:a", 1.0, 0.08).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(pnl, "scale", Vector2(tgt, tgt), 0.18).set_trans(Tween.TRANS_BACK)
		_card_tweens[rid] = tw


func _build_tarot_card(rid: String) -> Control:
	var rdef: Dictionary = EWTypes.RELICS[rid]
	var card := PanelContainer.new()
	card.name = "TarotCard_" + rid
	card.theme_type_variation = &"PanelTarotCard"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(256, 382)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.set_meta("relic_id", rid)
	card.resized.connect(func() -> void:
		card.pivot_offset = card.size * 0.5
	)
	_card_panels[rid] = card

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vb)

	# Selected wax-seal ribbon slot
	var seal_c := CenterContainer.new()
	seal_c.custom_minimum_size = Vector2(0, 18)
	seal_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var seal := EWUICraft.make_badge_pill(
		"已選定", Color(0.11, 0.18, 0.30, 0.98), Color(0.92, 0.74, 0.32), Color(1.0, 0.91, 0.56), 10
	)
	seal_c.add_child(seal)
	_card_seals[rid] = seal
	vb.add_child(seal_c)

	# 2:3 Tall Collector's Bas-Relief Tarot Card Illustration + Champagne-Gold Foil Glint
	var vk := "relic." + rid.to_lower()
	var tex: Texture2D = visual_pack.get_texture(vk) if visual_pack != null else null
	var etex: Texture2D = visual_pack.get_emission_texture(vk) if visual_pack != null else null
	if tex != null:
		var art_center := CenterContainer.new()
		art_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(art_center)

		var art_bezel := PanelContainer.new()
		art_bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bz_sb := EWTheme.make_box(Color(0.09, 0.13, 0.21, 0.96), Color(0.86, 0.69, 0.34, 0.95), 2, 8, 2, 2, 8)
		bz_sb.shadow_color = Color(0.08, 0.06, 0.04, 0.28)
		bz_sb.shadow_offset = Vector2(0, 4)
		art_bezel.add_theme_stylebox_override("panel", bz_sb)
		art_center.add_child(art_bezel)

		var art := TextureRect.new()
		art.texture = tex
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.custom_minimum_size = Vector2(150, 225)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sm := ShaderMaterial.new()
		sm.shader = SHADER_FOIL
		if etex != null:
			sm.set_shader_parameter("use_foil_mask", true)
			sm.set_shader_parameter("foil_mask", etex)
		art.material = sm
		_card_mats[rid] = sm
		art_bezel.add_child(art)

	var lbl_name := Label.new()
	lbl_name.text = String(rdef["name"])
	lbl_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_name.add_theme_font_override("font", EWTheme.create_serif_font())
	lbl_name.add_theme_font_size_override("font_size", EWTheme.FONT_TITLE)
	lbl_name.add_theme_color_override("font_color", EWTheme.ivory_col("gold"))
	lbl_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(lbl_name)

	vb.add_child(EWUICraft.make_ornament_divider(8.0, 0.65))

	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rtl.add_theme_font_size_override("normal_font_size", EWTheme.FONT_MICRO)
	rtl.add_theme_font_size_override("bold_font_size", EWTheme.FONT_MICRO)
	rtl.add_theme_font_override("bold_font", EWTheme.create_bold_font())
	rtl.add_theme_constant_override("line_separation", 4)
	rtl.text = "%s\n%s" % [
		EWTheme.ivory_bb("success", "[b]權能｜[/b]") + String(rdef["blessing"]),
		EWTheme.ivory_bb("danger", "[b]代價｜[/b]") + String(rdef["curse"]),
	]
	vb.add_child(rtl)

	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			selected_relic_id = rid
			highlight_selection()
		elif ev is InputEventMouseMotion and _card_mats.has(rid):
			var sz := card.size
			if sz.x > 1.0 and sz.y > 1.0:
				var uv := Vector2(clampf(ev.position.x / sz.x, 0.0, 1.0), clampf(ev.position.y / sz.y, 0.0, 1.0))
				(_card_mats[rid] as ShaderMaterial).set_shader_parameter("hover_uv", uv)
	)
	card.mouse_entered.connect(func() -> void:
		_animate_card_scale(rid, 1.042, 2, 1.0)
	)
	card.mouse_exited.connect(func() -> void:
		var base_sc := 1.022 if rid == selected_relic_id else 1.0
		_animate_card_scale(rid, base_sc, 1 if rid == selected_relic_id else 0, 0.0)
	)
	return card


func _animate_card_scale(rid: String, target_scale: float, target_z: int, hover_foil: float = -1.0) -> void:
	if not _card_panels.has(rid):
		return
	var pnl: PanelContainer = _card_panels[rid] as PanelContainer
	if not is_instance_valid(pnl) or not pnl.is_inside_tree():
		return
	pnl.pivot_offset = pnl.size * 0.5
	pnl.z_index = target_z
	if _card_tweens.has(rid):
		var old_tw: Tween = _card_tweens[rid] as Tween
		if old_tw != null and old_tw.is_valid():
			old_tw.kill()
	var tw := pnl.create_tween()
	tw.set_parallel(true)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(pnl, "scale", Vector2(target_scale, target_scale), 0.18).set_trans(Tween.TRANS_BACK)
	if hover_foil >= 0.0 and _card_mats.has(rid):
		var sm: ShaderMaterial = _card_mats[rid] as ShaderMaterial
		var cur_h := float(sm.get_shader_parameter("hover_amount"))
		tw.tween_method(func(v: float) -> void:
			if is_instance_valid(sm):
				sm.set_shader_parameter("hover_amount", v), cur_h, hover_foil, 0.14
		).set_trans(Tween.TRANS_CUBIC)
	_card_tweens[rid] = tw


func highlight_selection(animate: bool = true) -> void:
	for rid_raw in _card_panels.keys():
		var rid := String(rid_raw)
		var pnl: PanelContainer = _card_panels[rid] as PanelContainer
		var is_sel := rid == selected_relic_id
		if is_instance_valid(pnl):
			pnl.theme_type_variation = &"PanelTarotSelected" if is_sel else &"PanelTarotCard"
			var target_sc := 1.022 if is_sel else 1.0
			if animate and pnl.is_inside_tree():
				_animate_card_scale(rid, target_sc, 1 if is_sel else 0)
			else:
				pnl.pivot_offset = pnl.size * 0.5
				pnl.z_index = 1 if is_sel else 0
				pnl.scale = Vector2(target_sc, target_sc)
		if _card_seals.has(rid):
			var seal_ctrl: Control = _card_seals[rid] as Control
			if is_instance_valid(seal_ctrl):
				seal_ctrl.modulate.a = 1.0 if is_sel else 0.0
		if _card_mats.has(rid):
			(_card_mats[rid] as ShaderMaterial).set_shader_parameter("selected_amount", 1.0 if is_sel else 0.0)
