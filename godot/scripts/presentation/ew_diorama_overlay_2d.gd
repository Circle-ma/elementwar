class_name EWDioramaOverlay2D
extends RefCounted

## ELEMENT WARS v5 - Crisp Unprojected 2D Tactical Overlay for the 3D Papercraft Diorama
## Draws razor-sharp UI typography & tactical telemetry projected cleanly from 3D world space:
## HP/armor capsules, status pips, #1..#N enemy execution badges, Beat 3 pulse preview arrows,
## live hover preview delta pills, tutorial focus beacons, drag-to-aim arrow & combat floaters.


static func draw_overlay(
	canvas: CanvasItem,
	skin: EWDioramaSkin,
	frame: EWPresentationFrame,
	_pack: EWVisualPack,
	fx: EWBoardFX,
	font: Font
) -> void:
	var st := frame.state
	if st == null or skin == null:
		return

	var prev_st: EWState = frame.preview_state if (frame.preview_valid and frame.preview_cmd_type != "END_TURN") else null

	# 1. Overwatch Rune Labels & Spawn Portal Countdown Tags
	_draw_tile_markers(canvas, skin, st, font)

	# 2. Enemy Intent Lanes (3D-projected vector arrows for snipe/charge/boss magnet!)
	_draw_intent_arrows(canvas, skin, frame, prev_st, font)

	# 3. Unit Compact Status Pills (HP, Armor, Coatings, Marks, Acted)
	var preview_next := frame.preview_state if frame.preview_valid else null
	_draw_unit_pills(canvas, skin, st, frame, preview_next, font)

	# 4. Enemy #1..#N Execution Badges & Cancel Checks
	_draw_intent_badges(canvas, skin, frame, prev_st, font)

	# 5. Beat 3 World Pulse Preview Arrows ([P] Toggle)
	if frame.show_pulse_preview and frame.pulse_preview_valid:
		_draw_pulse_arrows(canvas, skin, frame, font)

	# 6. Live Hover Preview Displacement Arcs & Delta Badges + Dual-Layer Beat 3 Peek
	if frame.preview_valid and frame.preview_state != null:
		_draw_live_preview_deltas(canvas, skin, frame, font)

	# 7. Drag-to-Aim Arrow & Sandbox Brush Tag
	_draw_cursor_tools(canvas, skin, frame, font)

	# 8. Tutorial Focus Rings & Guidance Arrow
	_draw_tutorial_guides(canvas, skin, frame, font)

	# 9. Coordinate-Anchored Combat Floaters (Zero Drift on Camera Parallax!)
	_draw_projected_floaters(canvas, skin, st, fx, font)


static func _proj_tile(skin: EWDioramaSkin, st: EWState, c: Vector2i, y_extra: float = 0.08) -> Vector2:
	var ty := EWDioramaTerrainBuilder.tile_top_y(st.cell_at(c))
	return skin.project_world_to_view(EWDioramaTerrainBuilder.coord_to_world(c, ty + y_extra))


static func _draw_pill(canvas: CanvasItem, center: Vector2, text: String, bg: Color, border: Color, txt_col: Color, font: Font, fsz: int = 11) -> void:
	var t_sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
	var w := t_sz.x + 12.0
	var h := float(fsz) + 6.0
	var r := Rect2(center - Vector2(w * 0.5, h * 0.5), Vector2(w, h))
	canvas.draw_rect(r, bg, true)
	canvas.draw_rect(r, border, false, 1.4)
	canvas.draw_string(font, Vector2(r.position.x + 6.0, r.position.y + float(fsz) + 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, txt_col)


static func _draw_arrow(canvas: CanvasItem, p0: Vector2, p1: Vector2, col: Color, width: float = 3.0) -> void:
	var diff := p1 - p0
	if diff.length_squared() < 9.0:
		return
	var dir := diff.normalized()
	var perp := Vector2(-dir.y, dir.x)
	var head := clampf(width * 3.0, 8.0, 14.0)
	canvas.draw_line(p0, p1 - dir * (head * 0.6), Color(0.12, 0.14, 0.20, col.a * 0.55), width + 2.4, true)
	canvas.draw_line(p0, p1 - dir * (head * 0.6), col, width, true)
	var tri := PackedVector2Array([p1, p1 - dir * head + perp * (head * 0.58), p1 - dir * head - perp * (head * 0.58)])
	canvas.draw_colored_polygon(tri, col)


static func _draw_tile_markers(canvas: CanvasItem, skin: EWDioramaSkin, st: EWState, font: Font) -> void:
	for raw_p in st.overwatch_traps.keys():
		if not (raw_p is Vector2i):
			continue
		var p: Vector2i = raw_p
		if not st.in_bounds(p):
			continue
		var trap: Dictionary = st.overwatch_traps[p]
		var verb_s := String(EWTypes.VERB_NAMES.get(int(trap.get("verb", 0)), "符"))
		var sc := _proj_tile(skin, st, p, 0.14)
		_draw_pill(
			canvas, sc, "符:%s %d" % [verb_s, int(trap.get("ttl", 1))],
			Color(0.97, 0.94, 0.86, 0.92), Color(0.84, 0.64, 0.16), Color(0.55, 0.34, 0.02), font, 10
		)

	for sp: EWState.SpawnTelegraph in st.pending_spawns:
		if not st.in_bounds(sp.pos):
			continue
		var sc := _proj_tile(skin, st, sp.pos, 0.34)
		var edef: Dictionary = EWTypes.ENEMIES.get(sp.archetype, {})
		var code := String(edef.get("short_code", "援"))
		_draw_pill(canvas, sc, "裂隙:%s %d輪" % [code, sp.rounds_until], Color(0.96, 0.18, 0.40, 0.92), Color(1.0, 0.85, 0.90), Color.WHITE, font, 10)


static func _draw_intent_arrows(canvas: CanvasItem, skin: EWDioramaSkin, frame: EWPresentationFrame, _prev_st: EWState, font: Font) -> void:
	var st := frame.state
	var count := mini(st.intents.size(), frame.intent_now.size())
	for i in range(count):
		var it := st.intents[i]
		var now_d: Dictionary = frame.intent_now[i]
		if not bool(now_d.get("active", false)):
			continue
		var aft_d: Dictionary = frame.intent_after[i] if i < frame.intent_after.size() else {}
		var canceled := not aft_d.is_empty() and not bool(aft_d.get("active", true))
		var col := Color(0.18, 0.78, 0.42, 0.90) if canceled else Color(0.95, 0.18, 0.40, 0.92)
		if not st.bodies.has(it.enemy_id):
			continue
		var eb: EWState.BodyEntity = st.bodies[it.enemy_id]
		var tiles: Array = now_d.get("tiles", [])
		if not tiles.is_empty():
			var last_t: Vector2i = tiles[tiles.size() - 1]
			if st.in_bounds(last_t) and last_t != eb.pos:
				_draw_arrow(canvas, _proj_tile(skin, st, eb.pos, 0.40), _proj_tile(skin, st, last_t, 0.25), col, 3.0)
		for pull_raw in now_d.get("pull_targets", []):
			if pull_raw is Dictionary and pull_raw.has("from") and pull_raw.has("to"):
				var pf: Vector2i = pull_raw["from"]
				var pt: Vector2i = pull_raw["to"]
				if st.in_bounds(pf) and st.in_bounds(pt):
					var p0 := _proj_tile(skin, st, pf, 0.42)
					var p1 := _proj_tile(skin, st, pt, 0.42)
					_draw_arrow(canvas, p0, p1, Color(0.20, 0.78, 0.98, 0.95), 3.0)
					_draw_pill(
						canvas, p0.lerp(p1, 0.5) + Vector2(0, -12), "磁吸!",
						Color(0.10, 0.46, 0.68, 0.92), Color(0.60, 0.94, 1.0), Color.WHITE, font, 10
					)


static func _draw_unit_pills(
	canvas: CanvasItem, skin: EWDioramaSkin, st: EWState, frame: EWPresentationFrame,
	preview_next: EWState, font: Font
) -> void:
	for raw_id in st.bodies.keys():
		var b: EWState.BodyEntity = st.bodies[raw_id]
		if b == null or b.hp <= 0 or not st.in_bounds(b.pos):
			continue
		var stand_y := EWDioramaTerrainBuilder.unit_stand_y(st.cell_at(b.pos))
		var base_px := skin.project_world_to_view(EWDioramaTerrainBuilder.coord_to_world(b.pos, stand_y + 0.05))
		var head_h := 1.88 if b.archetype == "BOSS_FURNACE" else (0.76 if b.faction == EWTypes.Faction.PROP else 1.12)
		var head_px := skin.project_world_to_view(EWDioramaTerrainBuilder.coord_to_world(b.pos, stand_y + head_h))

		# Compact HP + Armor bar nestled right at the front of the brass plinth
		var bar_w := 56.0 if b.archetype == "BOSS_FURNACE" else 42.0
		var bar_h := 6.0
		var bar_pos := base_px + Vector2(-bar_w * 0.5, 8.0)
		canvas.draw_rect(Rect2(bar_pos - Vector2(1.5, 1.5), Vector2(bar_w + 3.0, bar_h + 3.0)), Color(0.14, 0.17, 0.24, 0.88), true)
		var hp_col := Color(0.18, 0.78, 0.46) if b.faction == EWTypes.Faction.HERO else (
			Color(0.18, 0.76, 0.94) if b.is_objective else (
				Color(0.92, 0.24, 0.34) if b.faction == EWTypes.Faction.ENEMY else Color(0.68, 0.62, 0.52)
			)
		)
		var ratio := clampf(float(b.hp) / float(maxi(1, b.max_hp)), 0.0, 1.0)
		canvas.draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), hp_col, true)

		# Preview damage red blinking segment on HP bar!
		if preview_next != null:
			var pb: EWState.BodyEntity = preview_next.bodies.get(b.id, null) as EWState.BodyEntity
			var next_hp := pb.hp if pb != null else 0
			if next_hp < b.hp:
				var r_next := clampf(float(next_hp) / float(maxi(1, b.max_hp)), 0.0, 1.0)
				var blink := 0.55 + 0.45 * sin(frame.anim_time * 10.0)
				canvas.draw_rect(
					Rect2(bar_pos + Vector2(bar_w * r_next, 0.0), Vector2(bar_w * (ratio - r_next), bar_h)),
					Color(1.0, 0.94, 0.36, blink), true
				)

		# Crisp numeric HP + Armor badge beside bar
		var stat_txt := "%d" % b.hp
		if b.armor > 0:
			stat_txt += "🛡%d" % b.armor
		if b.faction == EWTypes.Faction.HERO and not b.acted_this_turn:
			stat_txt = "✦" + stat_txt
		_draw_pill(
			canvas, base_px + Vector2(0.0, 22.0), stat_txt,
			Color(0.97, 0.94, 0.88, 0.92),
			Color(0.80, 0.65, 0.34) if b.id == frame.selected_hero_id else Color(0.24, 0.30, 0.40, 0.70),
			Color(0.12, 0.16, 0.24), font, 10
		)

		# Compact status glyphs floating lightly above figurine head
		var tags: PackedStringArray = []
		var coat := EWState.get_effective_coating(b)
		if coat == EWTypes.Coating.WET:
			tags.append("濕")
		elif coat == EWTypes.Coating.OILED:
			tags.append("油")
		if b.frozen:
			tags.append("冰雕")
		elif b.stunned:
			tags.append("暈")
		if b.rooted:
			tags.append("定")
		if b.chilled_rounds > 0:
			tags.append("寒")
		if b.spark > 0:
			tags.append("⚡")
		if b.burning_rounds > 0:
			tags.append("🔥")
		if b.blight > 0:
			tags.append("蝕%d" % b.blight)
		if b.staggered:
			tags.append("踉蹌")
		if b.brittle_rounds > 0:
			tags.append("脆")
		if b.temp_metallic_rounds > 0:
			tags.append("鍍金")
		if not tags.is_empty():
			_draw_pill(
				canvas, head_px + Vector2(0.0, -10.0), " ".join(tags),
				Color(0.12, 0.16, 0.24, 0.84), Color(0.84, 0.72, 0.44, 0.85), Color(0.98, 0.96, 0.90), font, 10
			)


static func _draw_intent_badges(canvas: CanvasItem, skin: EWDioramaSkin, frame: EWPresentationFrame, _prev_st: EWState, font: Font) -> void:
	var st := frame.state
	var count := mini(st.intents.size(), frame.intent_now.size())
	for i in range(count):
		var it := st.intents[i]
		var now_d: Dictionary = frame.intent_now[i]
		if not st.bodies.has(it.enemy_id):
			continue
		var eb: EWState.BodyEntity = st.bodies[it.enemy_id]
		var stand_y := EWDioramaTerrainBuilder.unit_stand_y(st.cell_at(eb.pos))
		var h_off := 2.25 if eb.archetype == "BOSS_FURNACE" else 1.48
		var px := skin.project_world_to_view(EWDioramaTerrainBuilder.coord_to_world(eb.pos, stand_y + h_off)) + Vector2(26.0, -4.0)

		if not bool(now_d.get("active", false)):
			var partial_b := bool(now_d.get("partial_pull", false)) or bool(now_d.get("partial_vent", false))
			_draw_pill(canvas, px, "#%d ✓破招" % (i + 1) if partial_b else "#%d ✓" % (i + 1), Color(0.14, 0.64, 0.34, 0.94), Color(0.84, 1.0, 0.88), Color.WHITE, font, 10)
			continue

		var aft_d: Dictionary = frame.intent_after[i] if i < frame.intent_after.size() else {}
		var canceled := not aft_d.is_empty() and not bool(aft_d.get("active", true))
		var dmg := it.damage
		var label := "#%d ✓破招" % (i + 1) if canceled else ("#%d ⚔%d" % [i + 1, dmg] if dmg > 0 else "#%d 技" % (i + 1))
		var bg := Color(0.14, 0.64, 0.34, 0.94) if canceled else Color(0.88, 0.16, 0.34, 0.94)
		_draw_pill(canvas, px, label, bg, Color(1.0, 0.94, 0.88), Color.WHITE, font, 10)


static func _draw_pulse_arrows(canvas: CanvasItem, skin: EWDioramaSkin, frame: EWPresentationFrame, font: Font) -> void:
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
				var col := Color(1.0, 0.44, 0.14, 0.95) if et == "FIRE_SPREAD" else (
					Color(0.20, 0.72, 0.98, 0.95) if et == "FLOW" else Color(0.45, 0.92, 0.82, 0.95)
				)
				_draw_arrow(canvas, _proj_tile(skin, st, fp, 0.32), _proj_tile(skin, st, tp, 0.32), col, 3.0)
		elif et == "PHASE_SHIFT":
			var p: Vector2i = ev.get("pos", Vector2i(-1, -1))
			if st.in_bounds(p):
				_draw_pill(canvas, _proj_tile(skin, st, p, 0.35), "脈搏相變", Color(0.14, 0.48, 0.68, 0.90), Color(0.70, 0.96, 1.0), Color.WHITE, font, 10)


static func _draw_live_preview_deltas(canvas: CanvasItem, skin: EWDioramaSkin, frame: EWPresentationFrame, font: Font) -> void:
	var st := frame.state
	var pst := frame.preview_state
	for raw_id in st.bodies.keys():
		var bid := String(raw_id)
		var ob: EWState.BodyEntity = st.bodies[bid]
		if ob == null or ob.hp <= 0:
			continue
		var pb: EWState.BodyEntity = pst.bodies.get(bid, null) as EWState.BodyEntity
		var o_px := _proj_tile(skin, st, ob.pos, 0.85)
		if pb == null or pb.hp <= 0:
			_draw_pill(canvas, o_px + Vector2(0, -18), "💀 擊殺!", Color(0.84, 0.14, 0.28, 0.96), Color(1.0, 0.88, 0.40), Color.WHITE, font, 11)
		else:
			if pb.pos != ob.pos and st.in_bounds(pb.pos):
				_draw_arrow(canvas, _proj_tile(skin, st, ob.pos, 0.48), _proj_tile(skin, pst, pb.pos, 0.48), Color(1.0, 0.86, 0.28, 0.95), 3.2)
			var d_hp := ob.hp - pb.hp
			var bits: PackedStringArray = []
			if d_hp > 0:
				bits.append("-%d HP" % d_hp)
			if pb.frozen and not ob.frozen:
				bits.append("❄凍")
			if pb.stunned and not ob.stunned:
				bits.append("⚡暈")
			if pb.rooted and not ob.rooted:
				bits.append("定身")
			if not bits.is_empty():
				var t_px := _proj_tile(skin, pst, pb.pos, 1.15)
				_draw_pill(canvas, t_px + Vector2(0, -14), " ".join(bits), Color(0.16, 0.20, 0.30, 0.94), Color(1.0, 0.86, 0.34), Color(1.0, 0.94, 0.56), font, 11)


static func _draw_cursor_tools(canvas: CanvasItem, skin: EWDioramaSkin, frame: EWPresentationFrame, font: Font) -> void:
	var st := frame.state
	if frame.sandbox_edit_mode and frame.sandbox_brush_label != "" and st.in_bounds(frame.hovered_tile):
		var px := _proj_tile(skin, st, frame.hovered_tile, 0.45)
		_draw_pill(
			canvas, px + Vector2(0, -24), "✎ " + frame.sandbox_brush_label,
			Color(0.10, 0.24, 0.34, 0.94), Color(0.45, 0.94, 1.0), Color(0.88, 0.99, 1.0), font, 10
		)

	if frame.drag_origin != Vector2i(-1, -1) and frame.drag_aimed_dir != EWTypes.Dir.NONE:
		var dest := frame.drag_origin + EWTypes.dir_vec(frame.drag_aimed_dir)
		var p0 := _proj_tile(skin, st, frame.drag_origin, 0.45)
		var o_y := EWDioramaTerrainBuilder.tile_top_y(st.cell_at(frame.drag_origin)) + 0.45
		var p1 := skin.project_world_to_view(EWDioramaTerrainBuilder.coord_to_world(dest, o_y))
		_draw_arrow(canvas, p0, p1, Color(1.0, 0.88, 0.26, 0.98), 4.0)


static func _draw_tutorial_guides(canvas: CanvasItem, skin: EWDioramaSkin, frame: EWPresentationFrame, font: Font) -> void:
	var st := frame.state
	var pulse := 0.55 + 0.45 * sin(frame.anim_time * 6.0)
	for fp: Vector2i in frame.tutorial_focus_tiles:
		if not st.in_bounds(fp):
			continue
		var px := _proj_tile(skin, st, fp, 0.25)
		canvas.draw_arc(px, 24.0 + pulse * 6.0, 0.0, TAU, 28, Color(1.0, 0.84, 0.24, 0.95), 3.0)
		if frame.tutorial_focus_label != "":
			_draw_pill(
				canvas, px + Vector2(0, -34), frame.tutorial_focus_label,
				Color(0.98, 0.94, 0.82, 0.96), Color(0.86, 0.62, 0.12), Color(0.24, 0.16, 0.04), font, 11
			)
	if st.in_bounds(frame.tutorial_arrow_from) and st.in_bounds(frame.tutorial_arrow_to):
		var a0 := _proj_tile(skin, st, frame.tutorial_arrow_from, 0.45)
		var a1 := _proj_tile(skin, st, frame.tutorial_arrow_to, 0.45)
		_draw_arrow(canvas, a0, a1, Color(1.0, 0.86, 0.26, 0.95), 4.0)


static func _draw_projected_floaters(canvas: CanvasItem, skin: EWDioramaSkin, st: EWState, fx: EWBoardFX, font: Font) -> void:
	if fx == null:
		return
	for fl: Dictionary in fx.floaters:
		if float(fl.get("delay", 0.0)) > 0.0:
			continue
		var k := clampf(float(fl["life"]) / maxf(0.01, float(fl["max_life"])), 0.0, 1.0)
		var alpha := minf(1.0, k * 2.2)
		var txt := String(fl["text"])
		var col: Color = fl["color"]
		col.a = alpha
		var coord: Vector2i = fl.get("coord", Vector2i(-1, -1))
		var base_px: Vector2
		if st.in_bounds(coord):
			var slot := int(fl.get("slot", 0))
			var rise := (1.0 - k) * 34.0 + float(slot) * 20.0
			base_px = _proj_tile(skin, st, coord, 1.15) - Vector2(0.0, rise)
		else:
			base_px = fl["pos_px"] as Vector2
		_draw_pill(
			canvas, base_px, txt,
			Color(0.12, 0.15, 0.22, alpha * 0.88),
			Color(col.r, col.g, col.b, alpha * 0.9),
			col, font, 12
		)
