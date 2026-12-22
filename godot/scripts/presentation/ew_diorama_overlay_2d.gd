class_name EWDioramaOverlay2D
extends RefCounted

## ELEMENT WARS v5 - Next-Gen AAA Diegetic 2D Tactical Overlay for the 3D Papercraft Diorama
## Strictly read-only presentation helper. Anchors micro brass-rimmed segmented HP & Armor
## footplates cleanly at the plinth baseline (never occluding faces), renders compact obsidian-gold
## heraldic shoulder badges, and draws delicate translucent curved intent arcs that intensify on hover.


static func draw_overlay(
	canvas: CanvasItem,
	skin: EWDioramaSkin,
	frame: EWPresentationFrame,
	_pack: EWVisualPack,
	fx: EWBoardFX,
	font: Font
) -> Dictionary:
	var st := frame.state
	if st == null or skin == null:
		return {"face_occlusion_count": 0, "face_occlusion_px": 0.0}

	var prev_st: EWState = frame.preview_state if (frame.preview_valid and frame.preview_cmd_type != "END_TURN") else null
	var placed_rects: Array[Rect2] = []
	var head_rects: Array[Rect2] = []
	var badge_rects: Array[Rect2] = []
	var unit_body_rects: Dictionary = {}

	# Pre-compute full-silhouette exclusion zones for every alive figurine so NO badge/HP bar clips a body/face!
	for raw_id in st.bodies.keys():
		var ub: EWState.BodyEntity = st.bodies[raw_id]
		if ub == null or ub.hp <= 0 or not st.in_bounds(ub.pos):
			continue
		var sy := EWDioramaTerrainBuilder.unit_stand_y(st.cell_at(ub.pos))
		var hh := 1.72 if ub.archetype == "BOSS_FURNACE" else (0.78 if ub.faction == EWTypes.Faction.PROP else 1.12)
		var bot_px := skin.project_world_to_view(EWDioramaTerrainBuilder.coord_to_world(ub.pos, sy + 0.04))
		var top_px := skin.project_world_to_view(EWDioramaTerrainBuilder.coord_to_world(ub.pos, sy + hh * 1.06))
		var hw := 30.0 if ub.archetype == "BOSS_FURNACE" else (22.0 if ub.faction == EWTypes.Faction.PROP else 27.0)
		var yr_top := minf(top_px.y, bot_px.y)
		var yr_bot := maxf(top_px.y, bot_px.y)
		var hrect := Rect2(Vector2(top_px.x - hw, yr_top), Vector2(hw * 2.0, maxf(28.0, yr_bot - yr_top)))
		head_rects.append(hrect)
		unit_body_rects[String(raw_id)] = hrect

	var enemy_with_intent: Dictionary = {}
	for it in st.intents:
		if it != null and it.enemy_id != "":
			enemy_with_intent[it.enemy_id] = true

	# 1. Contextual 2D Enemy Intent Arcs
	_draw_intent_arcs(canvas, skin, frame, prev_st, font, placed_rects)

	# 2. Unit Footplates (Ultra-Compact Warm-Ivory HP/Armor) & Non-Duplicate Crown Tags
	var preview_next := frame.preview_state if frame.preview_valid else null
	_draw_unit_plates(canvas, skin, st, frame, preview_next, font, {
		"placed": placed_rects, "heads": head_rects, "badges": badge_rects,
		"unit_rects": unit_body_rects, "skip_tags": enemy_with_intent,
	})

	# 3. Compact Heraldic Shoulder Enemy Intent Diamonds (#1..#N) (strictly outside head_rects!)
	_draw_intent_badges(canvas, skin, frame, prev_st, font, placed_rects, head_rects, badge_rects)

	# 4. Ground-Corner Overwatch Runes & Spawn Portal Micro-Seals
	_draw_tile_markers(canvas, skin, st, font, placed_rects, head_rects, badge_rects)

	# 5. Beat 3 World Pulse Preview Curved Arcs ([P] Toggle)
	if frame.show_pulse_preview and frame.pulse_preview_valid:
		_draw_pulse_arrows(canvas, skin, frame, font, placed_rects)

	# 6. Live Hover Preview Displacement Arcs & Delta Seals
	if frame.preview_valid and frame.preview_state != null:
		_draw_live_preview_deltas(canvas, skin, frame, font, placed_rects)

	# 7. Drag-to-Aim Arrow & Sandbox Brush Tag
	_draw_cursor_tools(canvas, skin, frame, font, placed_rects)

	# 8. Tutorial Focus Beacons & Guidance Arc
	_draw_tutorial_guides(canvas, skin, frame, font, placed_rects)

	# 9. Coordinate-Anchored Combat Floaters
	_draw_projected_floaters(canvas, skin, st, fx, font)

	var occ_count := 0
	var occ_px := 0.0
	for br: Rect2 in badge_rects:
		for hr: Rect2 in head_rects:
			var inter := br.intersection(hr)
			if inter.size.x > 1.0 and inter.size.y > 1.0:
				occ_count += 1
				occ_px += inter.size.x * inter.size.y
	return {"face_occlusion_count": occ_count, "face_occlusion_px": snappedf(occ_px, 0.1)}


static func _proj_tile(skin: EWDioramaSkin, st: EWState, c: Vector2i, y_extra: float = 0.08) -> Vector2:
	var ty := EWDioramaTerrainBuilder.tile_top_y(st.cell_at(c))
	return skin.project_world_to_view(EWDioramaTerrainBuilder.coord_to_world(c, ty + y_extra))


static func _chamfer_poly(rect: Rect2, cut: float) -> PackedVector2Array:
	var c := minf(cut, minf(rect.size.x * 0.35, rect.size.y * 0.35))
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	return PackedVector2Array([
		Vector2(x0 + c, y0), Vector2(x1 - c, y0),
		Vector2(x1, y0 + c), Vector2(x1, y1 - c),
		Vector2(x1 - c, y1), Vector2(x0 + c, y1),
		Vector2(x0, y1 - c), Vector2(x0, y0 + c),
	])


static func _draw_outlined_text(
	canvas: CanvasItem, font: Font, pos: Vector2, text: String, fsz: int,
	col: Color, outline_col: Color = Color(0.06, 0.08, 0.12, 0.92), outline_w: int = 3
) -> void:
	canvas.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, outline_w, outline_col)
	canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, col)


static func _rect_hits_any(r: Rect2, rects: Array[Rect2], pad: float = 2.0) -> bool:
	for o: Rect2 in rects:
		if r.intersects(o.grow(pad)):
			return true
	return false


static func _resolve_non_overlapping_rect(
	desired: Rect2, placed_rects: Array[Rect2], avoid_rects: Array[Rect2] = [], pad: float = 2.0
) -> Rect2:
	var best := desired
	if not _rect_hits_any(best, placed_rects, pad) and not _rect_hits_any(best, avoid_rects, pad):
		placed_rects.append(best)
		return best
	# Spiral/ring search prioritizing clean upward crown placement, then shoulders, then wider arc
	var found := false
	for rad: float in [18.0, 32.0, 48.0, 66.0, 86.0, 110.0, 136.0, 168.0]:
		for step_i in range(12):
			var ang := -PI * 0.5 + (float(step_i) / 12.0) * TAU
			var cand := Rect2(desired.position + Vector2(cos(ang) * rad, sin(ang) * rad), desired.size)
			if not _rect_hits_any(cand, placed_rects, pad) and not _rect_hits_any(cand, avoid_rects, pad):
				best = cand
				found = true
				break
		if found:
			break
	if not found:
		best = Rect2(desired.position + Vector2(0.0, -96.0), desired.size)
		for _attempt in range(8):
			if not _rect_hits_any(best, placed_rects, pad) and not _rect_hits_any(best, avoid_rects, pad):
				break
			best.position.y -= best.size.y + 4.0
	placed_rects.append(best)
	return best


static func _draw_chamfer_badge(
	canvas: CanvasItem, center: Vector2, text: String, bg: Color, border: Color,
	txt_col: Color, font: Font, fsz: int = 11, pad: Vector2 = Vector2(7.0, 3.0),
	layout: Dictionary = {}
) -> void:
	var t_sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
	var w := t_sz.x + pad.x * 2.0
	var ascent := font.get_ascent(fsz)
	var descent := font.get_descent(fsz)
	var h := maxf(float(fsz), ascent + descent) + pad.y * 2.0
	var r := Rect2(center - Vector2(w * 0.5, h * 0.5), Vector2(w, h))
	if layout.has("placed"):
		var pr: Array[Rect2] = layout["placed"]
		var ar: Array[Rect2] = layout["avoid"] if layout.has("avoid") else ([] as Array[Rect2])
		r = _resolve_non_overlapping_rect(r, pr, ar)
	if layout.has("track"):
		var tr: Array[Rect2] = layout["track"]
		tr.append(r)
	var cut := minf(4.2, h * 0.28)

	# Grounded drop shadow for crisp depth over snow, limestone & sandstone
	var sh_poly := _chamfer_poly(Rect2(r.position + Vector2(0.0, 2.0), r.size), cut)
	canvas.draw_colored_polygon(sh_poly, Color(0.04, 0.06, 0.12, bg.a * 0.42))

	# Chamfered enamel body + crisp champagne-gold filigree border
	var poly := _chamfer_poly(r, cut)
	canvas.draw_colored_polygon(poly, bg)
	var closed := PackedVector2Array(poly)
	closed.append(poly[0])
	canvas.draw_polyline(closed, border, 1.4, true)

	# True typographic vertical centering using font ascent/descent
	var baseline_y := r.position.y + (r.size.y + ascent - descent) * 0.5
	var is_light_bg := (bg.r * 0.3 + bg.g * 0.59 + bg.b * 0.11) > 0.55
	if is_light_bg:
		canvas.draw_string(font, Vector2(r.position.x + pad.x, baseline_y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, txt_col)
	else:
		_draw_outlined_text(canvas, font, Vector2(r.position.x + pad.x, baseline_y), text, fsz, txt_col, Color(0.03, 0.04, 0.08, 0.75), 2)


static func _draw_curved_arc(
	canvas: CanvasItem, p0: Vector2, p1: Vector2, col: Color,
	width: float = 1.6, arc_lift: float = 26.0, draw_reticle: bool = false
) -> void:
	var diff := p1 - p0
	var dist := diff.length()
	if dist < 10.0:
		return
	var lift := clampf(arc_lift + dist * 0.12, 16.0, 56.0)
	var ctrl := p0.lerp(p1, 0.5) - Vector2(0.0, lift)
	var steps := 14
	var pts := PackedVector2Array()
	pts.resize(steps + 1)
	for s in range(steps + 1):
		var t := float(s) / float(steps)
		var omt := 1.0 - t
		pts[s] = omt * omt * p0 + 2.0 * omt * t * ctrl + t * t * p1

	# Whisper shadow underlay + translucent silk curve
	canvas.draw_polyline(pts, Color(0.08, 0.09, 0.14, col.a * 0.40), width + 1.8, true)
	canvas.draw_polyline(pts, col, width, true)

	# Tapered chevron arrowhead aligned with final tangent
	var tip := pts[steps]
	var prev := pts[steps - 1]
	var dir := (tip - prev).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var head := clampf(width * 3.8, 6.5, 11.5)
	var tri := PackedVector2Array([
		tip,
		tip - dir * head + perp * (head * 0.48),
		tip - dir * (head * 0.72),
		tip - dir * head - perp * (head * 0.48),
	])
	canvas.draw_colored_polygon(tri, col)

	if draw_reticle:
		var dr := 5.0
		var dia := PackedVector2Array([
			p1 + Vector2(0, -dr), p1 + Vector2(dr, 0),
			p1 + Vector2(0, dr), p1 + Vector2(-dr, 0), p1 + Vector2(0, -dr),
		])
		canvas.draw_polyline(dia, Color(col.r, col.g, col.b, minf(1.0, col.a + 0.12)), 1.5, true)


static func _draw_tile_markers(
	canvas: CanvasItem, skin: EWDioramaSkin, st: EWState, font: Font,
	placed_rects: Array[Rect2], head_rects: Array[Rect2], badge_rects: Array[Rect2]
) -> void:
	for raw_p in st.overwatch_traps.keys():
		if not (raw_p is Vector2i):
			continue
		var p: Vector2i = raw_p
		if not st.in_bounds(p):
			continue
		var trap: Dictionary = st.overwatch_traps[p]
		var verb_s := String(EWTypes.VERB_NAMES.get(int(trap.get("verb", 0)), "符"))
		var sc := _proj_tile(skin, st, p, 0.08) + Vector2(0.0, 12.0)
		_draw_chamfer_badge(
			canvas, sc, "符·%s%d" % [verb_s, int(trap.get("ttl", 1))],
			Color(0.15, 0.12, 0.28, 0.94), Color(0.92, 0.76, 0.36, 0.96), Color(1.0, 0.93, 0.68),
			font, 11, Vector2(6.0, 2.5), {"placed": placed_rects, "avoid": head_rects, "track": badge_rects}
		)

	for sp: EWState.SpawnTelegraph in st.pending_spawns:
		if not st.in_bounds(sp.pos):
			continue
		var ty := EWDioramaTerrainBuilder.tile_top_y(st.cell_at(sp.pos))
		var sc := skin.project_world_to_view(Vector3(float(sp.pos.x) + 0.18, ty + 0.04, float(sp.pos.y) + 0.88))
		var edef: Dictionary = EWTypes.ENEMIES.get(sp.archetype, {})
		var code := String(edef.get("short_code", "援"))
		_draw_chamfer_badge(
			canvas, sc, "援·%s %d" % [code, sp.rounds_until],
			Color(0.38, 0.08, 0.18, 0.94), Color(0.96, 0.50, 0.58, 0.96), Color(1.0, 0.92, 0.90),
			font, 10, Vector2(6.0, 2.2), {"placed": placed_rects, "avoid": head_rects, "track": badge_rects}
		)


static func _is_intent_focused(frame: EWPresentationFrame, eb: EWState.BodyEntity, now_d: Dictionary, canceled: bool) -> bool:
	if canceled or frame.active_enemy_id == eb.id:
		return true
	var ht := frame.hovered_tile
	if ht == eb.pos:
		return true
	for t_raw in now_d.get("tiles", []):
		if t_raw is Vector2i and t_raw == ht:
			return true
	return false


static func _draw_intent_arcs(
	canvas: CanvasItem, skin: EWDioramaSkin, frame: EWPresentationFrame, _prev_st: EWState, font: Font, placed_rects: Array[Rect2]
) -> void:
	var st := frame.state
	var count := mini(st.intents.size(), frame.intent_now.size())
	for i in range(count):
		var it := st.intents[i]
		var now_d: Dictionary = frame.intent_now[i]
		if not bool(now_d.get("active", false)):
			continue
		if not st.bodies.has(it.enemy_id):
			continue
		var eb: EWState.BodyEntity = st.bodies[it.enemy_id]
		var aft_d: Dictionary = frame.intent_after[i] if i < frame.intent_after.size() else {}
		var canceled := not aft_d.is_empty() and not bool(aft_d.get("active", true))
		var focused := _is_intent_focused(frame, eb, now_d, canceled)
		# In live 3D diorama mode, 3D world-space splines handle idle enemy telegraphs cleanly;
		# only draw 2D highlight arcs when focused (hover / counter-preview / Beat 4) or headless!
		if skin.stage != null and not focused:
			continue

		# Crisp warm vermilion-gold or emerald-cancel arc on focus
		var arc_col := Color(0.16, 0.74, 0.42, 0.90) if canceled else Color(0.90, 0.30, 0.18, 0.86)
		var arc_w := 2.2 if focused else 1.35
		var tiles: Array = now_d.get("tiles", [])
		if not tiles.is_empty():
			var last_t: Vector2i = tiles[tiles.size() - 1]
			if st.in_bounds(last_t) and last_t != eb.pos:
				_draw_curved_arc(
					canvas, _proj_tile(skin, st, eb.pos, 0.36), _proj_tile(skin, st, last_t, 0.14),
					arc_col, arc_w, 26.0 if focused else 22.0, focused
				)

		for pull_raw in now_d.get("pull_targets", []):
			if pull_raw is Dictionary and pull_raw.has("from") and pull_raw.has("to"):
				var pf: Vector2i = pull_raw["from"]
				var pt: Vector2i = pull_raw["to"]
				if st.in_bounds(pf) and st.in_bounds(pt):
					var p0 := _proj_tile(skin, st, pf, 0.36)
					var p1 := _proj_tile(skin, st, pt, 0.36)
					_draw_curved_arc(canvas, p0, p1, Color(0.18, 0.72, 0.92, 0.78 if focused else 0.48), 2.0 if focused else 1.35, 22.0, focused)
					if focused:
						_draw_chamfer_badge(
							canvas, p0.lerp(p1, 0.5) + Vector2(0, -18), "磁吸",
							Color(0.08, 0.24, 0.36, 0.90), Color(0.56, 0.90, 0.98), Color(0.92, 0.98, 1.0),
							font, 9, Vector2(5.0, 2.0), {"placed": placed_rects}
						)


static func _draw_unit_plates(
	canvas: CanvasItem, skin: EWDioramaSkin, st: EWState, frame: EWPresentationFrame,
	preview_next: EWState, font: Font, layout: Dictionary
) -> void:
	var placed_rects: Array[Rect2] = layout["placed"]
	var head_rects: Array[Rect2] = layout["heads"]
	var badge_rects: Array[Rect2] = layout["badges"]
	var unit_rects: Dictionary = layout["unit_rects"]
	var skip_tags: Dictionary = layout.get("skip_tags", {})
	for raw_id in st.bodies.keys():
		var uid := String(raw_id)
		var b: EWState.BodyEntity = st.bodies[raw_id]
		if b == null or b.hp <= 0 or not st.in_bounds(b.pos):
			continue
		var stand_y := EWDioramaTerrainBuilder.unit_stand_y(st.cell_at(b.pos))
		var base_px := skin.project_world_to_view(EWDioramaTerrainBuilder.coord_to_world(b.pos, stand_y + 0.02))
		var head_h := 1.92 if b.archetype == "BOSS_FURNACE" else (0.82 if b.faction == EWTypes.Faction.PROP else 1.24)
		var head_px := skin.project_world_to_view(EWDioramaTerrainBuilder.coord_to_world(b.pos, stand_y + head_h))

		# Crisp beveled Prussian-slate HP bar with antique champagne-gold trim
		var is_boss := b.archetype == "BOSS_FURNACE"
		var is_sel := b.id == frame.selected_hero_id
		var bar_w := 54.0 if is_boss else clampf(float(b.max_hp) * 3.8 + 8.0, 28.0, 42.0)
		var bar_h := 5.5 if is_boss else 4.5
		var plate_y := base_px.y + 4.0
		var housing := Rect2(Vector2(base_px.x - (bar_w + 4.0) * 0.5 - (5.0 if b.armor > 0 else 1.0), plate_y - 2.0), Vector2(bar_w + 4.0, bar_h + 4.0))

		# If footplate overlaps ANY other unit's full-body silhouette, relocate cleanly above OWN crown!
		var overlaps_other := false
		for other_id_raw in unit_rects.keys():
			if String(other_id_raw) == uid:
				continue
			if housing.intersects((unit_rects[other_id_raw] as Rect2).grow(2.0)):
				overlaps_other = true
				break
		if overlaps_other:
			housing = _resolve_non_overlapping_rect(Rect2(head_px - Vector2(housing.size.x * 0.5, 22.0), housing.size), placed_rects, head_rects, 5.0)
			badge_rects.append(housing)
		else:
			placed_rects.append(housing)
		var bar_pos := housing.position + Vector2(2.0, 2.0)

		canvas.draw_rect(Rect2(housing.position + Vector2(0.0, 1.5), housing.size), Color(0.04, 0.06, 0.12, 0.42), true)
		canvas.draw_rect(housing, Color(0.08, 0.11, 0.17, 0.92), true)
		var rim_col := Color(0.98, 0.82, 0.34, 0.98) if is_sel else (
			Color(0.32, 0.78, 0.96, 0.94) if b.is_objective else Color(0.86, 0.69, 0.36, 0.90)
		)
		canvas.draw_rect(housing, rim_col, false, 1.5 if is_sel else 1.15)

		var hp_col := Color(0.18, 0.66, 0.40) if b.faction == EWTypes.Faction.HERO else (
			Color(0.14, 0.62, 0.84) if b.is_objective else (
				Color(0.80, 0.24, 0.22) if b.faction == EWTypes.Faction.ENEMY else Color(0.66, 0.54, 0.36)
			)
		)
		var max_hp := maxi(1, b.max_hp)
		var next_hp := b.hp
		if preview_next != null:
			var pb: EWState.BodyEntity = preview_next.bodies.get(b.id, null) as EWState.BodyEntity
			next_hp = pb.hp if pb != null else 0
		var blink := 0.50 + 0.50 * sin(frame.anim_time * 10.0)

		if max_hp <= 12:
			var gap := 1.0
			var pip_w := maxf(2.0, (bar_w - gap * float(max_hp - 1)) / float(max_hp))
			for pi in range(max_hp):
				var px_i := bar_pos.x + float(pi) * (pip_w + gap)
				if pi < b.hp:
					var pcol := hp_col
					if next_hp < b.hp and pi >= next_hp:
						pcol = Color(0.95, 0.72, 0.14, blink)
					canvas.draw_rect(Rect2(Vector2(px_i, bar_pos.y), Vector2(pip_w, bar_h)), pcol, true)
				else:
					canvas.draw_rect(Rect2(Vector2(px_i, bar_pos.y), Vector2(pip_w, bar_h)), Color(0.76, 0.74, 0.68, 0.48), true)
		else:
			var ratio := clampf(float(b.hp) / float(max_hp), 0.0, 1.0)
			canvas.draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), hp_col, true)
			if next_hp < b.hp:
				var r_next := clampf(float(next_hp) / float(max_hp), 0.0, 1.0)
				canvas.draw_rect(
					Rect2(bar_pos + Vector2(bar_w * r_next, 0.0), Vector2(bar_w * (ratio - r_next), bar_h)),
					Color(0.95, 0.72, 0.14, blink), true
				)
			var step_n := 5
			while step_n < max_hp:
				var tx := bar_pos.x + bar_w * (float(step_n) / float(max_hp))
				canvas.draw_line(Vector2(tx, bar_pos.y), Vector2(tx, bar_pos.y + bar_h), Color(0.97, 0.95, 0.90, 0.72), 1.0)
				step_n += 5

		# Left inline ready-to-act golden diamond pip (Heroes only)
		if b.faction == EWTypes.Faction.HERO and not b.acted_this_turn:
			var dc := Vector2(housing.position.x - 5.0, bar_pos.y + bar_h * 0.5)
			var dr := 3.5
			var dia := PackedVector2Array([
				dc + Vector2(0, -dr), dc + Vector2(dr, 0),
				dc + Vector2(0, dr), dc + Vector2(-dr, 0),
			])
			canvas.draw_colored_polygon(dia, Color(0.88, 0.66, 0.18, 0.96))

		# Right inline high-contrast bold HP numeral with pill backing (readable on ALL 3 biomes!)
		var hp_str := "%d" % b.hp
		var hp_fsz := 11
		var hp_sz := font.get_string_size(hp_str, HORIZONTAL_ALIGNMENT_LEFT, -1, hp_fsz)
		var num_pill := Rect2(Vector2(housing.end.x + 2.0, housing.position.y - 2.0), Vector2(hp_sz.x + 6.0, housing.size.y + 4.0))
		canvas.draw_rect(num_pill, Color(0.08, 0.11, 0.18, 0.90), true)
		canvas.draw_rect(num_pill, rim_col, false, 1.0)
		var num_base_y := num_pill.position.y + (num_pill.size.y + font.get_ascent(hp_fsz) - font.get_descent(hp_fsz)) * 0.5
		canvas.draw_string(font, Vector2(num_pill.position.x + 3.0, num_base_y), hp_str, HORIZONTAL_ALIGNMENT_LEFT, -1, hp_fsz, Color(0.99, 0.96, 0.90))
		if b.armor > 0:
			var ar_str := "%d" % b.armor
			var ar_fsz := 10
			var sh_c := Vector2(num_pill.end.x + 7.5, housing.position.y + housing.size.y * 0.5)
			var sr := 6.6
			var hex_p := PackedVector2Array([
				sh_c + Vector2(0.0, -sr), sh_c + Vector2(sr * 0.88, -sr * 0.46),
				sh_c + Vector2(sr * 0.88, sr * 0.46), sh_c + Vector2(0.0, sr),
				sh_c + Vector2(-sr * 0.88, sr * 0.46), sh_c + Vector2(-sr * 0.88, -sr * 0.46),
			])
			canvas.draw_colored_polygon(hex_p, Color(0.11, 0.36, 0.62, 0.96))
			var hex_b := PackedVector2Array(hex_p)
			hex_b.append(hex_p[0])
			canvas.draw_polyline(hex_b, Color(0.84, 0.94, 1.0, 0.96), 1.15, true)
			var ar_sz := font.get_string_size(ar_str, HORIZONTAL_ALIGNMENT_LEFT, -1, ar_fsz)
			var ar_y := sh_c.y + (font.get_ascent(ar_fsz) - font.get_descent(ar_fsz)) * 0.5
			canvas.draw_string(font, Vector2(sh_c.x - ar_sz.x * 0.5, ar_y), ar_str, HORIZONTAL_ALIGNMENT_LEFT, -1, ar_fsz, Color.WHITE)

		# Compact status micro-pills strictly outside head_rects (enemies with active intent merge tags onto intent badge!)
		if not skip_tags.has(uid):
			var tags: PackedStringArray = _collect_crown_tags(b)
			if not tags.is_empty():
				var x_shift := -28.0 if b.faction == EWTypes.Faction.ENEMY else -14.0
				_draw_chamfer_badge(
					canvas, head_px + Vector2(x_shift, -18.0), " ".join(tags),
					Color(0.09, 0.13, 0.21, 0.93), Color(0.88, 0.72, 0.36, 0.94), Color(0.98, 0.94, 0.84),
					font, 10, Vector2(6.0, 2.2), {"placed": placed_rects, "avoid": head_rects, "track": badge_rects}
				)


static func _collect_crown_tags(b: EWState.BodyEntity) -> PackedStringArray:
	var tags: PackedStringArray = []
	var coat := EWState.get_effective_coating(b)
	if coat == EWTypes.Coating.WET: tags.append("濕")
	elif coat == EWTypes.Coating.OILED: tags.append("油")
	if b.frozen: tags.append("凍")
	elif b.stunned: tags.append("暈")
	if b.rooted: tags.append("定")
	if b.chilled_rounds > 0: tags.append("寒")
	if b.spark > 0: tags.append("雷")
	if b.burning_rounds > 0: tags.append("灼")
	if b.blight > 0: tags.append("蝕%d" % b.blight)
	if b.staggered: tags.append("踉")
	if b.brittle_rounds > 0: tags.append("脆")
	if b.temp_metallic_rounds > 0: tags.append("鍍")
	return tags


static func _draw_intent_badges(
	canvas: CanvasItem, skin: EWDioramaSkin, frame: EWPresentationFrame, _prev_st: EWState, font: Font,
	placed_rects: Array[Rect2], head_rects: Array[Rect2], badge_rects: Array[Rect2]
) -> void:
	## Sculpted warm-ivory/crimson & champagne-gold heraldic shoulder badges (#1 · 3),
	## mathematically placed outside EVERY unit head/torso exclusion rect!
	var st := frame.state
	var count := mini(st.intents.size(), frame.intent_now.size())
	for i in range(count):
		var it := st.intents[i]
		var now_d: Dictionary = frame.intent_now[i]
		if not st.bodies.has(it.enemy_id):
			continue
		var eb: EWState.BodyEntity = st.bodies[it.enemy_id]
		var stand_y := EWDioramaTerrainBuilder.unit_stand_y(st.cell_at(eb.pos))
		var h_off := 1.98 if eb.archetype == "BOSS_FURNACE" else 1.28
		var x_off := 36.0 if eb.archetype == "BOSS_FURNACE" else 28.0
		var px := skin.project_world_to_view(EWDioramaTerrainBuilder.coord_to_world(eb.pos, stand_y + h_off)) + Vector2(x_off, -14.0)

		if not bool(now_d.get("active", false)):
			_draw_chamfer_badge(
				canvas, px, "#%d 破" % (i + 1),
				Color(0.08, 0.34, 0.20, 0.95), Color(0.56, 0.94, 0.66, 0.95), Color(0.92, 1.0, 0.94),
				font, 11, Vector2(6.5, 2.5), {"placed": placed_rects, "avoid": head_rects, "track": badge_rects}
			)
			continue

		var aft_d: Dictionary = frame.intent_after[i] if i < frame.intent_after.size() else {}
		var canceled := not aft_d.is_empty() and not bool(aft_d.get("active", true))
		if canceled:
			_draw_chamfer_badge(
				canvas, px, "#%d 化解" % (i + 1),
				Color(0.07, 0.36, 0.22, 0.96), Color(0.62, 0.96, 0.70, 0.96), Color(0.94, 1.0, 0.95),
				font, 11, Vector2(6.5, 2.5), {"placed": placed_rects, "avoid": head_rects, "track": badge_rects}
			)
			continue

		var dmg := it.damage
		var label := "#%d · %d" % [i + 1, dmg] if dmg > 0 else "#%d · 技" % (i + 1)
		var st_tags: PackedStringArray = _collect_crown_tags(eb)
		if not st_tags.is_empty():
			label += " " + " ".join(st_tags)
		_draw_chamfer_badge(
			canvas, px, label,
			Color(0.46, 0.08, 0.14, 0.95), Color(0.94, 0.76, 0.38, 0.96), Color(1.0, 0.96, 0.88),
			font, 11, Vector2(7.0, 2.8), {"placed": placed_rects, "avoid": head_rects, "track": badge_rects}
		)


static func _draw_pulse_arrows(canvas: CanvasItem, skin: EWDioramaSkin, frame: EWPresentationFrame, font: Font, placed_rects: Array[Rect2]) -> void:
	var st := frame.state
	for raw_ev in frame.pulse_preview_events:
		if not (raw_ev is Dictionary):
			continue
		var ev: Dictionary = raw_ev
		var et := String(ev.get("type", ""))
		if et in ["FIRE_SPREAD", "FLOW", "CLOUD_DRIFT"]:
			var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
			var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
			if st.in_bounds(fp) and st.in_bounds(tp):
				var col := Color(0.96, 0.44, 0.14, 0.90) if et == "FIRE_SPREAD" else (
					Color(0.18, 0.72, 0.96, 0.90) if et == "FLOW" else Color(0.42, 0.88, 0.78, 0.88)
				)
				_draw_curved_arc(canvas, _proj_tile(skin, st, fp, 0.26), _proj_tile(skin, st, tp, 0.26), col, 2.2, 18.0, true)
		elif et == "PHASE_SHIFT":
			var p: Vector2i = ev.get("pos", Vector2i(-1, -1))
			if st.in_bounds(p):
				_draw_chamfer_badge(
					canvas, _proj_tile(skin, st, p, 0.32), "相變",
					Color(0.08, 0.28, 0.42, 0.94), Color(0.60, 0.90, 0.98), Color(0.94, 0.99, 1.0),
					font, 11, Vector2(6.5, 2.4), {"placed": placed_rects}
				)


static func _draw_live_preview_deltas(canvas: CanvasItem, skin: EWDioramaSkin, frame: EWPresentationFrame, font: Font, placed_rects: Array[Rect2]) -> void:
	var st := frame.state
	var pst := frame.preview_state
	for raw_id in st.bodies.keys():
		var bid := String(raw_id)
		var ob: EWState.BodyEntity = st.bodies[bid]
		if ob == null or ob.hp <= 0:
			continue
		var pb: EWState.BodyEntity = pst.bodies.get(bid, null) as EWState.BodyEntity
		var o_px := _proj_tile(skin, st, ob.pos, 0.95)
		if pb == null or pb.hp <= 0:
			_draw_chamfer_badge(
				canvas, o_px + Vector2(0, -18), "擊殺",
				Color(0.42, 0.06, 0.10, 0.96), Color(1.0, 0.82, 0.34), Color(1.0, 0.94, 0.80),
				font, 11, Vector2(7.0, 2.8), {"placed": placed_rects}
			)
		else:
			if pb.pos != ob.pos and st.in_bounds(pb.pos):
				_draw_curved_arc(
					canvas, _proj_tile(skin, st, ob.pos, 0.44), _proj_tile(skin, pst, pb.pos, 0.44),
					Color(0.98, 0.82, 0.26, 0.92), 2.4, 24.0, true
				)
			var d_hp := ob.hp - pb.hp
			var bits: PackedStringArray = []
			if d_hp > 0:
				bits.append("-%d" % d_hp)
			if pb.frozen and not ob.frozen:
				bits.append("凍")
			if pb.stunned and not ob.stunned:
				bits.append("暈")
			if pb.rooted and not ob.rooted:
				bits.append("定身")
			if not bits.is_empty():
				var t_px := _proj_tile(skin, pst, pb.pos, 1.25)
				_draw_chamfer_badge(
					canvas, t_px + Vector2(0, -12), " ".join(bits),
					Color(0.09, 0.13, 0.22, 0.94), Color(0.98, 0.82, 0.34), Color(1.0, 0.94, 0.62),
					font, 11, Vector2(7.0, 2.8), {"placed": placed_rects}
				)


static func _draw_cursor_tools(canvas: CanvasItem, skin: EWDioramaSkin, frame: EWPresentationFrame, font: Font, placed_rects: Array[Rect2]) -> void:
	var st := frame.state
	if frame.sandbox_edit_mode and frame.sandbox_brush_label != "" and st.in_bounds(frame.hovered_tile):
		var px := _proj_tile(skin, st, frame.hovered_tile, 0.45)
		_draw_chamfer_badge(
			canvas, px + Vector2(0, -24), "✎ " + frame.sandbox_brush_label,
			Color(0.08, 0.20, 0.30, 0.92), Color(0.45, 0.90, 0.98), Color(0.90, 0.99, 1.0),
			font, 10, Vector2(6.0, 2.5), {"placed": placed_rects}
		)

	if frame.drag_origin != Vector2i(-1, -1) and frame.drag_aimed_dir != EWTypes.Dir.NONE:
		var dest := frame.drag_origin + EWTypes.dir_vec(frame.drag_aimed_dir)
		var p0 := _proj_tile(skin, st, frame.drag_origin, 0.42)
		var o_y := EWDioramaTerrainBuilder.tile_top_y(st.cell_at(frame.drag_origin)) + 0.42
		var p1 := skin.project_world_to_view(EWDioramaTerrainBuilder.coord_to_world(dest, o_y))
		_draw_curved_arc(canvas, p0, p1, Color(1.0, 0.86, 0.26, 0.96), 3.0, 14.0, true)


static func _draw_tutorial_guides(canvas: CanvasItem, skin: EWDioramaSkin, frame: EWPresentationFrame, font: Font, placed_rects: Array[Rect2]) -> void:
	var st := frame.state
	var pulse := 0.55 + 0.45 * sin(frame.anim_time * 6.0)
	for fp: Vector2i in frame.tutorial_focus_tiles:
		if not st.in_bounds(fp):
			continue
		var px := _proj_tile(skin, st, fp, 0.25)
		canvas.draw_arc(px, 22.0 + pulse * 5.0, 0.0, TAU, 28, Color(0.98, 0.82, 0.24, 0.92), 2.5)
		if frame.tutorial_focus_label != "":
			_draw_chamfer_badge(
				canvas, px + Vector2(0, -32), frame.tutorial_focus_label,
				Color(0.98, 0.94, 0.84, 0.95), Color(0.84, 0.60, 0.14), Color(0.22, 0.14, 0.03),
				font, 10, Vector2(6.0, 2.5), {"placed": placed_rects}
			)
	if st.in_bounds(frame.tutorial_arrow_from) and st.in_bounds(frame.tutorial_arrow_to):
		var a0 := _proj_tile(skin, st, frame.tutorial_arrow_from, 0.45)
		var a1 := _proj_tile(skin, st, frame.tutorial_arrow_to, 0.45)
		_draw_curved_arc(canvas, a0, a1, Color(1.0, 0.86, 0.26, 0.94), 3.2, 26.0, true)


static func _draw_projected_floaters(canvas: CanvasItem, skin: EWDioramaSkin, st: EWState, fx: EWBoardFX, font: Font) -> void:
	if fx == null:
		return
	for fl: Dictionary in fx.floaters:
		if float(fl.get("delay", 0.0)) > 0.0:
			continue
		var u := clampf(1.0 - float(fl["life"]) / maxf(0.01, float(fl["max_life"])), 0.0, 1.0)
		var env := EWMotion.floater_envelope(u)
		var alpha := float(env["alpha"])
		var fsz := maxi(11, int(round(13.0 * float(env["scale"]))))
		var txt := String(fl["text"])
		var col: Color = fl["color"]
		col.a = alpha
		var coord: Vector2i = fl.get("coord", Vector2i(-1, -1))
		var base_px: Vector2
		if st.in_bounds(coord):
			var slot := int(fl.get("slot", 0))
			var rise := float(env["rise_frac"]) * 38.0 + float(slot) * 18.0
			base_px = _proj_tile(skin, st, coord, 1.22) - Vector2(0.0, rise)
		else:
			base_px = fl["pos_px"] as Vector2
		_draw_chamfer_badge(
			canvas, base_px, txt,
			Color(0.10, 0.13, 0.20, alpha * 0.88),
			Color(col.r, col.g, col.b, alpha * 0.90),
			col, font, fsz, Vector2(6.0, 2.5)
		)
