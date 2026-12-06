class_name EWInspectorFormatter
extends RefCounted

## Pure BBCode formatting helpers for the 4-layer Tile Inspector & Deterministic Action/End-Turn Previews.


static func format_tile_inspector(state: EWState, coord: Vector2i) -> String:
	if state == null or not state.in_bounds(coord):
		return "[color=#7b889c]%s[/color]" % EWLocale.t("tile_hover_empty")
	var c := state.cell_at(coord)
	var lines: PackedStringArray = ["[b]座標 (%d, %d)[/b]" % [coord.x, coord.y]]

	var t_names := ["深淵(墜落致死)", "地板", "木橋(毀轉深淵)", "實心牆(擋風/視野)"]
	var m_names := ["石", "木(可燃)", "金屬(導電)"]
	var t_line := "[color=#9ab2cc]地形：[/color]%s · 高度%d · %s" % [
		t_names[c.terrain.kind], c.terrain.elevation, m_names[c.terrain.material]
	]
	if c.terrain.burning_fuel > 0:
		t_line += " [color=#ff7733]燃燒(%d)[/color]" % c.terrain.burning_fuel
	if c.terrain.temp_conductive_rounds > 0:
		t_line += " [color=#45e0ff]轉律導電[/color]"
	if c.terrain.temp_brittle_rounds > 0:
		t_line += " [color=#ff66b2]轉律易碎[/color]"
	if c.terrain.is_water_source:
		t_line += " [color=#45c8ff]水源閥[/color]"
	lines.append(t_line)

	lines.append(_format_surface_line(c.surface))
	lines.append(_format_air_line(c.air))

	if state.overwatch_traps.has(coord):
		var trap: Dictionary = state.overwatch_traps[coord]
		lines.append("[color=#ffe45c]延時符：[/color]預埋[%s] (剩餘 %d 輪)" % [
			EWTypes.VERB_NAMES[int(trap.get("verb", 0))], int(trap.get("ttl", 1))
		])

	var sp := state.find_pending_spawn_at(coord)
	if sp != null:
		var edef: Dictionary = EWTypes.ENEMIES.get(sp.archetype, {})
		lines.append("[color=#ff72aa]增援裂隙：[/color]%s 將於 %d 輪後現身（站人/推敵可堵門延遲並獲+1靈能；釘鐵楔可無傷延遲但無靈能；或燒橋墜淵！）" % [
			String(edef.get("display_name", sp.archetype)), sp.rounds_until
		])

	var b := state.body_at(coord)
	_append_body_lines(lines, state, b)

	var tips := build_tile_intuition_tips(c, b)
	if tips != "":
		lines.append("[color=#ffe484]💡 %s[/color]" % tips)

	return "\n".join(lines)


static func _format_surface_line(s: EWState.SurfaceLayer) -> String:
	if s == null:
		return "[color=#5c687a]表面：無[/color]"
	var s_name := ""
	if s.substance == EWTypes.Substance.WATER:
		s_name = "積水(導電/潮濕)" if s.phase == 0 else "冰面(滑面/易碎/封存)"
	else:
		s_name = "油面(可燃/滑面/覆油)" if s.phase == 0 else ("凝脂(黏滯/可燃)" if s.phase == -1 else "烈焰(燃料%d)" % s.fuel)
	var imp := ""
	if s.spark == 1:
		imp += " [color=#ffe44d]%s[/color]" % ("封存雷印" if EWState.is_sealed_surface(s) else "雷印1(帶電)")
	if s.blight == 1:
		imp += " [color=#72f05c]%s[/color]" % ("封存蝕印" if EWState.is_sealed_surface(s) else "蝕印1(劇毒)")
	return "[color=#66c2ff]表面：[/color]%s%s" % [s_name, imp]


static func _format_air_line(a: EWState.AirLayer) -> String:
	if a == null:
		return "[color=#5c687a]空域：晴朗[/color]"
	var a_name := "炭煙(遮蔽/可燃閃爆!)" if a.kind == EWTypes.AirKind.SMOKE else "水霧(導電/遮蔽)"
	var aimp := ""
	if a.spark == 1:
		aimp += " [color=#ffe44d]帶雷[/color]"
	if a.blight == 1:
		aimp += " [color=#72f05c]帶蝕[/color]"
	return "[color=#b4d8f5]空域：[/color]%s 壽命%d%s" % [a_name, a.lifespan, aimp]


static func _append_body_lines(lines: PackedStringArray, state: EWState, b: EWState.BodyEntity) -> void:
	if b == null:
		lines.append("[color=#5c687a]佔位：空[/color]")
		return
	var w_names := ["輕型", "重型", "錨定"]
	var coat_names := ["無", "潮濕(導電/遇霜凍)", "覆油(可燃滑面/遇火閃燃/遇霜定身)"]
	var eff_coat := EWState.get_effective_coating(b)
	var tr_keys := EWState.get_body_traits(b).keys()
	lines.append("[color=#ffd27a]佔位：[/color][b]%s[/b] HP %d/%d 甲%d (%s)" % [
		b.display_name, b.hp, b.max_hp, b.armor, w_names[EWState.get_effective_weight(b)]
	])
	lines.append("  沾染：%s · 標籤：%s" % [coat_names[eff_coat], ", ".join(tr_keys)])
	for rid in b.relic_ids:
		if EWTypes.RELICS.has(rid):
			lines.append("  [color=#e5b869]%s[/color]" % EWTypes.RELICS[rid]["name"])
	for it in state.intents:
		if it.enemy_id == b.id:
			var p_int := EWQueries.compute_intent_preview(state, it)
			if p_int["active"]:
				var wp: int = int(p_int.get("weak_penalty", 0))
				var weak_note := " (蝕毒-%d後實傷%d)" % [wp, int(p_int.get("eff_damage", it.damage))] if wp > 0 else ""
				lines.append("  [color=#ff8a8a]預告 #%d：%s%s[/color]" % [it.order, it.desc, weak_note])
			else:
				lines.append("  [color=#5ce68a]預告 #%d：✓ %s[/color]" % [it.order, String(p_int["reason"])])


static func build_tile_intuition_tips(c: EWState.Cell, b: EWState.BodyEntity) -> String:
	var hints: PackedStringArray = []
	if c.air != null and c.air.kind == EWTypes.AirKind.SMOKE:
		hints.append("炭煙：阻視線；遇熱/雷引爆 4 格閃爆震飛！")
	elif c.air != null and c.air.kind == EWTypes.AirKind.VAPOR:
		hints.append("水霧：阻狙擊視線並導電；遇霜凝結降雨")
	if c.surface != null:
		if EWState.is_sealed_surface(c.surface):
			hints.append("冰面：滑行不計輕重；空推射 2 格碎晶；對冰面敵人施霜可直接凍成活體冰雕！")
		elif c.surface.substance == EWTypes.Substance.OIL and c.surface.phase == 0:
			hints.append("油面：滑面；遇熱生烈焰、遇霜結黏脂")
	if b != null:
		var ec := EWState.get_effective_coating(b)
		if b.frozen:
			hints.append("活體冰雕：本輪無法行動，任意撞傷＋2 穿甲碎爆！")
		elif ec == EWTypes.Coating.WET:
			hints.append("潮濕：可導電；遇霜凍成活體冰雕")
		elif ec == EWTypes.Coating.OILED:
			hints.append("覆油：遇火 2 穿甲爆燃；遇霜定身；被推必滑行")
	return " ｜ ".join(hints)


static func format_end_turn_preview(et_res: Dictionary) -> String:
	var et_lines: PackedStringArray = ["[color=#ffe45c][b]%s[/b][/color]" % EWLocale.t("end_turn_preview_hdr")]
	var chain_name := EWLocale.chain_name(String(et_res.get("chain_id", "")), String(et_res.get("chain_name", "")))
	if chain_name != "":
		et_lines.append("[color=#ffda55]%s%s[/color]" % [EWLocale.t("chain_prefix"), chain_name])
	for ev in et_res.get("events", []):
		var txt := EWLocale.format_event(ev as Dictionary)
		if txt != "":
			et_lines.append("• " + txt)
	return "\n".join(et_lines)


static func format_action_preview(state: EWState, res: Dictionary) -> String:
	if not bool(res.get("valid", false)):
		var err_txt := EWLocale.error_text(String(res.get("error_code", "")), String(res.get("error", "")))
		return "[color=#ef6060]%s：%s[/color]" % [EWLocale.t("cannot_execute"), err_txt]
	var lines: PackedStringArray = []
	var chain_name := EWLocale.chain_summary(res)
	if chain_name != "":
		lines.append("[color=#ffe45c][b]%s%s[/b][/color]" % [EWLocale.t("chain_prefix"), chain_name])
	var axes: Array = res.get("resonance_axes", [])
	var flux_earned: int = int(res.get("flux_earned", 0))
	if flux_earned > 0:
		if EWLocale.is_en():
			var bnote := " (%d-axis resonance!)" % axes.size() if axes.size() >= 2 else ""
			lines.append("[color=#ffda55]+%d Flux earned%s[/color]" % [flux_earned, bnote])
		else:
			var bonus_note := "（%d軸共鳴！）" % axes.size() if axes.size() >= 2 else ""
			lines.append("[color=#ffda55]+%d 共鳴靈能回饋%s[/color]" % [flux_earned, bonus_note])
	elif bool(res.get("flux_overcharged", false)):
		lines.append("[color=#ffe484]%s[/color]" % EWLocale.t("flux_overcharge"))
	for ev in res.get("events", []):
		var txt := EWLocale.format_event(ev as Dictionary)
		if txt != "":
			lines.append("• " + txt)
	var next_st: EWState = res["state"]
	var ally_warn: PackedStringArray = []
	for bid: String in state.bodies.keys():
		var ob: EWState.BodyEntity = state.bodies[bid]
		if ob.faction != EWTypes.Faction.HERO and not ob.is_objective:
			continue
		if not next_st.bodies.has(bid):
			ally_warn.append("%s陣亡" % ob.display_name)
		else:
			var nb: EWState.BodyEntity = next_st.bodies[bid]
			if nb.hp < ob.hp:
				ally_warn.append("%s -%dHP" % [ob.display_name, ob.hp - nb.hp])
	if not ally_warn.is_empty():
		lines.insert(0, "[color=#ff7a7a][b]⚠ 友軍警示：%s[/b][/color]" % "、".join(ally_warn))
	for it in state.intents:
		var before := EWQueries.compute_intent_preview(state, it)
		var after := EWQueries.compute_intent_preview(next_st, it)
		if before["active"] and not after["active"]:
			lines.append("[color=#5ce68a]✓ 化解敵方 #%d (%s)[/color]" % [it.order, String(after["reason"])])
	if lines.is_empty():
		lines.append("[color=#99b8d8]%s[/color]" % EWLocale.t("pure_move_note"))
	return "\n".join(lines)


static func append_pulse_peek_notes(base_bbcode: String, after_action_st: EWState, pulse_res: Dictionary) -> String:
	if pulse_res.is_empty() or not bool(pulse_res.get("valid", false)):
		return base_bbcode
	var post_p: EWState = pulse_res["state"]
	var notes: PackedStringArray = []
	for bid: String in after_action_st.bodies.keys():
		var b2: EWState.BodyEntity = after_action_st.bodies[bid]
		var is_ally := b2.faction == EWTypes.Faction.HERO or b2.is_objective
		if not post_p.bodies.has(bid):
			notes.append(("[color=#ff7a7a]⚠ 脈搏致死：%s[/color]" if is_ally else "[color=#ffb85c]🔥 脈搏收割：%s[/color]") % b2.display_name)
		elif is_ally and post_p.bodies[bid].hp < b2.hp:
			notes.append("[color=#ff8a8a]⚠ 脈搏灼/毒：%s -%dHP[/color]" % [b2.display_name, b2.hp - post_p.bodies[bid].hp])
	if notes.is_empty():
		return base_bbcode
	return base_bbcode + "\n" + "\n".join(notes)


static func format_hero_card(slot_num: int, h: EWState.BodyEntity) -> Dictionary:
	var act_str := "移%s 動%s" % ["●" if not h.moved_this_turn else "○", "●" if not h.acted_this_turn else "○"]
	var rel_tags: PackedStringArray = []
	var rel_tips: PackedStringArray = []
	for rid in h.relic_ids:
		if EWTypes.RELICS.has(rid):
			var rdef: Dictionary = EWTypes.RELICS[rid]
			rel_tags.append("[%s]" % String(rdef["short"]))
			rel_tips.append("%s：%s（代價：%s）" % [String(rdef["name"]), String(rdef["blessing"]), String(rdef["curse"])])
	var rel_line := (" · " + " ".join(rel_tags)) if not rel_tags.is_empty() else ""
	var text := "[%d] %s  HP %d/%d 甲%d\n%s%s" % [slot_num, h.display_name, h.hp, h.max_hp, h.armor, act_str, rel_line]
	var tooltip := "%s (HP %d/%d, 護甲 %d)%s" % [
		h.display_name, h.hp, h.max_hp, h.armor,
		("\n" + "\n".join(rel_tips)) if not rel_tips.is_empty() else ""
	]
	return {"text": text, "tooltip": tooltip}


static func format_intent_row(state: EWState, it: EWState.EnemyIntent) -> Dictionary:
	var prev := EWQueries.compute_intent_preview(state, it)
	var ename: String = state.bodies[it.enemy_id].display_name if state.bodies.has(it.enemy_id) else "已擊破"
	if bool(prev["active"]):
		var wp: int = int(prev.get("weak_penalty", 0))
		var weak_tag := " [蝕-%d]" % wp if wp > 0 else ""
		return {
			"text": "#%d %s：%s%s" % [it.order, ename, it.desc, weak_tag],
			"color": Color(1.0, 0.68, 0.68),
		}
	return {
		"text": "#%d %s：✓ %s" % [it.order, ename, String(prev["reason"])],
		"color": Color(0.45, 0.92, 0.58),
	}


static func format_battle_result(state: EWState, campaign: EWCampaign) -> Dictionary:
	if state.game_status == "VICTORY":
		if campaign != null and campaign.active:
			var rel_summary: PackedStringArray = []
			for arr in campaign.hero_relics.values():
				for rid in arr:
					if EWTypes.RELICS.has(String(rid)):
						rel_summary.append(String(EWTypes.RELICS[String(rid)]["short"]))
			var rel_str := "、".join(rel_summary) if not rel_summary.is_empty() else "無封印物純淨通關"
			return {
				"title": EWLocale.t("victory_campaign"),
				"desc": "%s\n總回合數：%d ｜ 收容封印物：%s" % [
					state.status_reason, campaign.total_rounds + maxi(1, state.round), rel_str
				],
				"color": EWTheme.COLOR_ACCENT_GOLD,
				"primary": EWLocale.t("btn_new_expedition"),
				"secondary": EWLocale.t("btn_freeplay"),
			}
		return {
			"title": EWLocale.t("victory_stage"),
			"desc": state.status_reason,
			"color": EWTheme.COLOR_ACCENT_GOLD,
			"primary": EWLocale.t("btn_restart_stage"),
			"secondary": EWLocale.t("btn_next_stage"),
		}
	var camp_active := campaign != null and campaign.active
	return {
		"title": EWLocale.t("defeat_title"),
		"desc": state.status_reason,
		"color": EWTheme.COLOR_ACCENT_DANGER,
		"primary": EWLocale.t("btn_retry_stage") if camp_active else EWLocale.t("btn_restart_stage"),
		"secondary": EWLocale.t("btn_restart_expedition") if camp_active else EWLocale.t("btn_next_stage"),
	}
