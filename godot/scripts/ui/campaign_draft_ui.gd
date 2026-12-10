class_name CampaignDraftUI
extends RefCounted

## Expedition Inter-Stage Relic Draft & Rest/Reforge Modal Controller.
## Displays 3 tall 2:3 thin 3D papercraft bas-relief Tarot Bookmark Cards with interactive
## champagne-gold foil glint shader + next-stage biome/objective intel.

signal draft_confirmed(relic_id: String, recipient_hero_id: String)
signal rest_chosen

const SHADER_FOIL := preload("res://shaders/foil_tarot_2d.gdshader")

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


func build_into(parent_ctrl: Control) -> void:
	var m := EWTheme.create_modal(parent_ctrl, Vector2(780, 480), &"PanelModal", EWTheme.COLOR_BACKDROP, false)
	backdrop = m["backdrop"]
	overlay = m["panel"]
	overlay.visible = false
	var v: VBoxContainer = m["body"]

	lbl_title = Label.new()
	lbl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_title.theme_type_variation = &"LabelSubheading"
	v.add_child(lbl_title)

	lbl_sub = Label.new()
	lbl_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	EWTheme.configure_wrapped_label(lbl_sub)
	lbl_sub.add_theme_font_size_override("font_size", EWTheme.FONT_SMALL)
	v.add_child(lbl_sub)

	var rec_h := HBoxContainer.new()
	rec_h.alignment = BoxContainer.ALIGNMENT_CENTER
	rec_h.add_theme_constant_override("separation", 8)
	v.add_child(rec_h)
	var lbl_rec := Label.new()
	lbl_rec.text = "配戴封印物英雄："
	rec_h.add_child(lbl_rec)
	hero_opt = OptionButton.new()
	EWTheme.configure_bounded_option(hero_opt, 260.0)
	var h_idx := 0
	for arch_key: String in EWTypes.HEROES.keys():
		var hdef: Dictionary = EWTypes.HEROES[arch_key]
		hero_opt.add_item(String(hdef["display_name"]))
		hero_opt.set_item_metadata(h_idx, String(hdef["id"]))
		h_idx += 1
	rec_h.add_child(hero_opt)

	relics_box = HBoxContainer.new()
	relics_box.alignment = BoxContainer.ALIGNMENT_CENTER
	relics_box.add_theme_constant_override("separation", 12)
	relics_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(relics_box)

	var draft_btns := HBoxContainer.new()
	draft_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	draft_btns.add_theme_constant_override("separation", 10)
	v.add_child(draft_btns)

	var btn_confirm := Button.new()
	btn_confirm.text = "收容封印物並進軍 (+2 HP) →"
	btn_confirm.theme_type_variation = &"ButtonEndTurn"
	btn_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_confirm.pressed.connect(func() -> void:
		draft_confirmed.emit(selected_relic_id, get_selected_hero_id())
	)
	draft_btns.add_child(btn_confirm)

	var btn_rest := Button.new()
	btn_rest.text = "✦ 放棄封印物・休整淨化 (全隊+3HP / 下關+1靈能)"
	btn_rest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EWTheme.bind_color(btn_rest, "cyan")
	btn_rest.pressed.connect(func() -> void:
		rest_chosen.emit()
	)
	draft_btns.add_child(btn_rest)


func set_visible(vis: bool) -> void:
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
	lbl_title.text = "✦ 第 %d 戰域克復 · 序列晉升 %d → %d ✦" % [campaign.stage_index + 1, cur_r, nxt_r]
	var unlock_hint := "解鎖《序列 %d》" % nxt_r
	if nxt_r == 8:
		unlock_hint += "：全技能靈能增幅"
	elif nxt_r == 7:
		unlock_hint += "：[T] 延時符 (Overwatch)"
	elif nxt_r == 6:
		unlock_hint += "：[L] 物質轉律 (Rewrite Law)"
	var sub_lines: Array[String] = [
		"%s。抉擇：【收容雙刃封印物 (+2 HP)】或【放棄並休整淨化 (+3 HP & 下關起手 +1 靈能)】：" % unlock_hint
	]
	var nxt_info := campaign.get_next_stage_preview()
	if not nxt_info.is_empty():
		sub_lines.append("下關情報：%s〔%s〕｜目標：%s" % [
			String(nxt_info.get("title", "")),
			String(nxt_info.get("biome_name", "")),
			String(nxt_info.get("objective", ""))
		])
	lbl_sub.text = "\n".join(sub_lines)

	hero_opt.clear()
	var h_idx := 0
	for arch_key: String in EWTypes.HEROES.keys():
		var hdef: Dictionary = EWTypes.HEROES[arch_key]
		var hid: String = String(hdef["id"])
		var cur_hp := int(state.bodies[hid].hp) if state.bodies.has(hid) else 0
		var max_hp := int(hdef["hp"])
		var owned_arr: Array = campaign.hero_relics.get(hid, [])
		var owned_names: PackedStringArray = []
		for orid in owned_arr:
			if EWTypes.RELICS.has(String(orid)):
				owned_names.append(String(EWTypes.RELICS[String(orid)]["short"]))
		var rel_tag := (" · " + "/".join(owned_names)) if not owned_names.is_empty() else " · 無封印物"
		hero_opt.add_item("%s (HP %d/%d%s)" % [String(hdef["display_name"]), cur_hp, max_hp, rel_tag])
		hero_opt.set_item_metadata(h_idx, hid)
		h_idx += 1
	hero_opt.select(0)

	_card_mats.clear()
	_card_panels.clear()
	for ch in relics_box.get_children():
		relics_box.remove_child(ch)
		ch.queue_free()

	var offer := campaign.get_relic_offer()
	selected_relic_id = offer[0] if not offer.is_empty() else ""
	for rid in offer:
		relics_box.add_child(_build_tarot_card(rid))
	highlight_selection()
	set_visible(true)


func _build_tarot_card(rid: String) -> Control:
	var rdef: Dictionary = EWTypes.RELICS[rid]
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(226, 310)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.set_meta("relic_id", rid)
	_card_panels[rid] = card

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vb)

	# 2:3 Thin 3D Papercraft Bas-Relief Tarot Card Illustration + Champagne-Gold Foil Shader
	var vk := "relic." + rid.to_lower()
	var tex: Texture2D = visual_pack.get_texture(vk) if visual_pack != null else null
	var etex: Texture2D = visual_pack.get_emission_texture(vk) if visual_pack != null else null
	if tex != null:
		var art_center := CenterContainer.new()
		art_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(art_center)
		var art := TextureRect.new()
		art.texture = tex
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.custom_minimum_size = Vector2(132, 196)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sm := ShaderMaterial.new()
		sm.shader = SHADER_FOIL
		if etex != null:
			sm.set_shader_parameter("use_foil_mask", true)
			sm.set_shader_parameter("foil_mask", etex)
		art.material = sm
		_card_mats[rid] = sm
		art_center.add_child(art)

	var lbl_name := Label.new()
	lbl_name.text = String(rdef["name"])
	lbl_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_name.add_theme_font_size_override("font_size", EWTheme.FONT_BODY)
	lbl_name.add_theme_color_override("font_color", EWTheme.col("gold"))
	lbl_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(lbl_name)

	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rtl.add_theme_font_size_override("normal_font_size", EWTheme.FONT_CAPTION)
	rtl.text = "%s\n%s" % [
		EWTheme.bb("success", "✦ 權能：") + String(rdef["blessing"]),
		EWTheme.bb("danger", "⚠ 代價：") + String(rdef["curse"]),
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
		if _card_mats.has(rid):
			(_card_mats[rid] as ShaderMaterial).set_shader_parameter("hover_amount", 1.0)
	)
	card.mouse_exited.connect(func() -> void:
		if _card_mats.has(rid):
			(_card_mats[rid] as ShaderMaterial).set_shader_parameter("hover_amount", 0.0)
	)
	return card


func highlight_selection() -> void:
	for rid_raw in _card_panels.keys():
		var rid := String(rid_raw)
		var pnl: PanelContainer = _card_panels[rid] as PanelContainer
		var is_sel := rid == selected_relic_id
		if is_instance_valid(pnl):
			pnl.theme_type_variation = &"PanelCoach" if is_sel else &"PanelContainer"
		if _card_mats.has(rid):
			(_card_mats[rid] as ShaderMaterial).set_shader_parameter("selected_amount", 1.0 if is_sel else 0.0)
