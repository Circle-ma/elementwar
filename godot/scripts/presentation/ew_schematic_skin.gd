class_name EWSchematicSkin
extends EWBoardSkin

## ELEMENT WARS - Neutral Headless Schematic 2D Skin (Swappable Presentation Layer)
## Strictly read-only renderer consuming EWPresentationFrame + EWVisualPack + EWBoardFX.
## Supports incremental Texture2D overrides per semantic visual_key with zero-asset vector fallback.
## Set pack.minimal_mode = true (EWVisualPack.create_wireframe()) for flat blueprint prototyping.


func get_skin_id() -> String:
	return "schematic_2d"


func render(
	canvas: CanvasItem,
	frame: EWPresentationFrame,
	pack: EWVisualPack,
	fx: EWBoardFX,
	font: Font
) -> void:
	var st := frame.state
	if st == null:
		return
	var ts := frame.tile_size
	var bw := ts * float(st.width)
	var bh := ts * float(st.height)
	var minimal := pack.minimal_mode

	# Board backing & biome frame
	if not minimal:
		var shadow_r := Rect2(frame.board_origin + Vector2(-4, 6), Vector2(bw + 16, bh + 12))
		canvas.draw_rect(shadow_r, Color(0.01, 0.015, 0.03, 0.65), true)
	var board_rect := Rect2(frame.board_origin - Vector2(7, 7), Vector2(bw + 14, bh + 14))
	var frame_col := pack.color("frame_temperate")
	if frame.sandbox_edit_mode:
		frame_col = pack.color("frame_sandbox")
	elif st.ambient_temp == EWTypes.AmbientTemp.FROST:
		frame_col = pack.color("frame_frost")
	elif st.ambient_temp == EWTypes.AmbientTemp.ARID:
		frame_col = pack.color("frame_arid")
	canvas.draw_rect(board_rect, pack.color("board_bg"), true)
	canvas.draw_rect(board_rect, frame_col, false, 1.6 if minimal else 2.4)
	if not minimal:
		canvas.draw_rect(board_rect.grow(3.0), Color(frame_col.r, frame_col.g, frame_col.b, 0.22), false, 1.2)
		_draw_corner_brackets(canvas, board_rect, frame_col.lightened(0.25), 14.0)

	var coord_col := pack.color("coord_label")
	for x in range(st.width):
		var tx := frame.board_origin.x + (float(x) + 0.5) * ts - 3.5
		canvas.draw_string(font, Vector2(tx, frame.board_origin.y - 10), str(x), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, coord_col)
	for y in range(st.height):
		var ty := frame.board_origin.y + (float(y) + 0.5) * ts + 4
		canvas.draw_string(font, Vector2(frame.board_origin.x - 16, ty), str(y), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, coord_col)

	# Pass 1: Terrain, Surfaces, Spawn Portals & Overwatch Runes
	for y in range(st.height):
		for x in range(st.width):
			var p := Vector2i(x, y)
			var cell := st.cell_at(p)
			_draw_terrain(canvas, frame, pack, font, p, cell)
			_draw_surface(canvas, frame, pack, font, p, cell)
			if st.overwatch_traps.has(p):
				_draw_overwatch_rune(canvas, frame, pack, font, p, st.overwatch_traps[p])
	_draw_spawn_portals(canvas, frame, font)

	# Pass 2: Tactical & Smart-Move Highlights
	_draw_tactical_highlights(canvas, frame, pack, font)

	# Pass 3: Semantic Enemy Telegraphs (under bodies; badges in Pass 4.5)
	var prev_state: EWState = frame.preview_state if (frame.preview_valid and frame.preview_cmd_type != "END_TURN") else null
	_draw_enemy_intent_lanes(canvas, frame, pack, font, prev_state)

	# Pass 4: Bodies & Ghost Corpses
	var preview_next_st: EWState = frame.preview_state if frame.preview_valid else null
	for y in range(st.height):
		for x in range(st.width):
			var p := Vector2i(x, y)
			var b := st.body_at(p)
			if b != null:
				_draw_body(canvas, frame, pack, fx, font, p, b, preview_next_st)
	fx.draw_ghosts(canvas, font, ts)

	# Pass 4.5: Non-overlapping Enemy Order Badges (#1..#N) & Cancel checks
	_draw_enemy_intent_badges(canvas, frame, fx, font, prev_state)

	# Pass 5: Air Clouds, Wind Streams & Biome Ambient Particles
	for y in range(st.height):
		for x in range(st.width):
			var p := Vector2i(x, y)
			var air := st.cell_at(p).air
			if air != null:
				_draw_air(canvas, frame, pack, font, p, air)
	_draw_wind_streams(canvas, frame)
	if not minimal:
		fx.draw_ambient(canvas, st.ambient_temp)

	# Pass 6: Beat 3 Pulse Preview
	if frame.show_pulse_preview and frame.pulse_preview_valid:
		_draw_pulse_preview_arrows(canvas, frame, font)

	# Pass 7: Live Deterministic Hover Preview + Dual-Layer Beat 3 Peek
	if frame.preview_valid and frame.preview_state != null:
		_draw_live_preview(canvas, frame, font)

	# Pass 8: Hover Cursor & Drag-to-Aim Arrow
	if st.in_bounds(frame.hovered_tile):
		var hr := frame.tile_rect(frame.hovered_tile).grow(-1.5)
		var hcol := pack.color("hover_sandbox") if frame.sandbox_edit_mode else pack.color("hover_cursor")
		canvas.draw_rect(hr, hcol, false, 2.2 if minimal else 2.6)
		if not minimal:
			_draw_corner_brackets(canvas, hr.grow(1.0), hcol, 9.0)
		if frame.sandbox_edit_mode and frame.sandbox_brush_label != "":
			var tag_pos := hr.position + Vector2(2, -5)
			var tw := maxf(54.0, float(frame.sandbox_brush_label.length()) * 11.5)
			canvas.draw_rect(Rect2(tag_pos - Vector2(2, 12), Vector2(tw, 15)), Color(0.06, 0.12, 0.18, 0.94), true)
			canvas.draw_rect(Rect2(tag_pos - Vector2(2, 12), Vector2(tw, 15)), Color(0.45, 0.92, 1.0), false, 1.0)
			canvas.draw_string(font, tag_pos, "✎" + frame.sandbox_brush_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.85, 0.98, 1.0))

	if frame.drag_origin != Vector2i(-1, -1) and frame.drag_aimed_dir != EWTypes.Dir.NONE:
		var c0 := frame.tile_center(frame.drag_origin)
		var dv := Vector2(EWTypes.dir_vec(frame.drag_aimed_dir))
		_draw_arrow(canvas, c0, c0 + dv * ts * 0.80, Color(1.0, 0.92, 0.35, 0.98), 4.2)

	# Pass 8.5: Tutorial Guides
	_draw_tutorial_guides(canvas, frame, font)

	# Pass 9: Transient FX Overlays
	fx.draw_overlays(canvas, font)


# ==============================================================================
# TERRAIN & SURFACE RENDERERS (WITH OPTIONAL TEXTURE2D OVERRIDES)
# ==============================================================================

func _draw_terrain(
	canvas: CanvasItem,
	frame: EWPresentationFrame,
	pack: EWVisualPack,
	font: Font,
	p: Vector2i,
	c: EWState.Cell
) -> void:
	var r := frame.tile_rect(p)
	var t := c.terrain
	var ts := frame.tile_size
	var st := frame.state
	var minimal := pack.minimal_mode
	var checker := ((p.x + p.y) % 2) == 0

	var tex := pack.get_texture(EWVisualPack.get_terrain_visual_key(t))
	if tex != null:
		canvas.draw_texture_rect(tex, r, false)
	else:
		match t.kind:
			EWTypes.TerrainKind.PIT:
				canvas.draw_rect(r, Color(0.022, 0.026, 0.048), true)
				if not minimal:
					canvas.draw_rect(r.grow(-4), Color(0.012, 0.014, 0.030), true)
					if frame.neighbor_elev(p, Vector2i(0, -1)) > 0:
						var lip_h := clampf(ts * 0.17, 9.0, 15.0)
						canvas.draw_rect(Rect2(r.position, Vector2(ts, lip_h)), Color(0.09, 0.11, 0.17), true)
						canvas.draw_line(r.position + Vector2(0, lip_h), r.position + Vector2(ts, lip_h), Color(0.03, 0.04, 0.07), 1.5)
				for i in range(1, 4):
					var off := float(i) * (ts * 0.26)
					canvas.draw_line(r.position + Vector2(off, 4), r.position + Vector2(4, off), Color(0.18, 0.22, 0.35, 0.38), 1.2)
					canvas.draw_line(r.end - Vector2(off, 4), r.end - Vector2(4, off), Color(0.16, 0.20, 0.32, 0.28), 1.0)
				canvas.draw_rect(r.grow(-1.0), Color(0.28, 0.34, 0.50, 0.62), false, 1.4)
				var p_sz := font.get_string_size("深淵", HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
				canvas.draw_string(font, r.get_center() + Vector2(-p_sz.x * 0.5, 4), "深淵", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.50, 0.58, 0.76, 0.80))

			EWTypes.TerrainKind.WALL:
				canvas.draw_rect(r, Color(0.06, 0.07, 0.10), true)
				var top_col := Color(0.40, 0.44, 0.53)
				var front_col := Color(0.20, 0.23, 0.30)
				var edge_col := Color(0.72, 0.78, 0.88, 0.85)
				if t.material == EWTypes.TerrainMaterial.WOOD:
					top_col = Color(0.54, 0.36, 0.21) if t.burning_fuel == 0 else Color(0.78, 0.32, 0.12)
					front_col = Color(0.29, 0.18, 0.10) if t.burning_fuel == 0 else Color(0.45, 0.16, 0.06)
					edge_col = Color(0.78, 0.58, 0.36, 0.85)
				elif t.material == EWTypes.TerrainMaterial.METAL:
					top_col = Color(0.44, 0.54, 0.66)
					front_col = Color(0.22, 0.29, 0.38)
					edge_col = Color(0.68, 0.88, 1.0, 0.88)
				if minimal:
					canvas.draw_rect(r.grow(-2), top_col.darkened(0.2), true)
					canvas.draw_rect(r.grow(-2), edge_col, false, 1.6)
					canvas.draw_line(r.position + Vector2(4, 4), r.end - Vector2(4, 4), Color(edge_col.r, edge_col.g, edge_col.b, 0.35), 1.0)
				else:
					var face_h := clampf(ts * 0.21, 11.0, 17.0)
					var cap_r := Rect2(r.position + Vector2(2, 1), Vector2(ts - 4, ts - face_h - 1))
					var face_r := Rect2(Vector2(cap_r.position.x, cap_r.end.y), Vector2(cap_r.size.x, face_h - 1))
					canvas.draw_rect(face_r, front_col, true)
					canvas.draw_rect(cap_r, top_col, true)
					if t.material == EWTypes.TerrainMaterial.WOOD:
						for i in range(1, 3):
							var wy := cap_r.position.y + cap_r.size.y * (float(i) / 3.0)
							canvas.draw_line(Vector2(cap_r.position.x + 2, wy), Vector2(cap_r.end.x - 2, wy), front_col, 1.4)
					else:
						var mid_y := cap_r.get_center().y
						canvas.draw_line(Vector2(cap_r.position.x + 4, mid_y), Vector2(cap_r.end.x - 4, mid_y), Color(0, 0, 0, 0.20), 1.2)
						canvas.draw_line(Vector2(cap_r.get_center().x, cap_r.position.y + 4), Vector2(cap_r.get_center().x, mid_y), Color(0, 0, 0, 0.18), 1.2)
					canvas.draw_line(cap_r.position, Vector2(cap_r.end.x, cap_r.position.y), edge_col, 2.0)
					canvas.draw_rect(cap_r, Color(edge_col.r, edge_col.g, edge_col.b, 0.55), false, 1.2)
					canvas.draw_rect(face_r, Color(0.05, 0.06, 0.09, 0.8), false, 1.0)
				if t.durability > 0:
					_draw_pips(canvas, r.position + Vector2(8, ts - 8), t.durability, 3, Color(1.0, 0.82, 0.38))

			EWTypes.TerrainKind.BRIDGE:
				canvas.draw_rect(r, Color(0.025, 0.032, 0.055), true)
				var br := r.grow(-3.5)
				if not minimal:
					canvas.draw_rect(Rect2(br.position + Vector2(0, br.size.y - 5), Vector2(br.size.x, 7)), Color(0.10, 0.07, 0.04, 0.9), true)
				var bcol := Color(0.49, 0.33, 0.18) if t.burning_fuel == 0 else Color(0.76, 0.31, 0.12)
				canvas.draw_rect(br, bcol, true)
				for i in range(1, 4):
					var yline := br.position.y + br.size.y * (float(i) / 4.0)
					canvas.draw_line(Vector2(br.position.x + 2, yline), Vector2(br.end.x - 2, yline), Color(0.24, 0.15, 0.08), 1.6)
				if not minimal:
					canvas.draw_rect(Rect2(br.position, Vector2(4, br.size.y)), Color(0.68, 0.50, 0.29, 0.9), true)
					canvas.draw_rect(Rect2(Vector2(br.end.x - 4, br.position.y), Vector2(4, br.size.y)), Color(0.68, 0.50, 0.29, 0.9), true)
				canvas.draw_rect(br, Color(0.76, 0.58, 0.36, 0.9), false, 1.4)
				if t.durability > 0:
					_draw_pips(canvas, r.position + Vector2(10, r.size.y - 9), t.durability, 2, Color(1.0, 0.82, 0.36))

			EWTypes.TerrainKind.FLOOR:
				var is_high := t.elevation >= 2
				var base_col := Color(0.14, 0.16, 0.205) if checker else Color(0.125, 0.145, 0.188)
				if not minimal:
					if st.ambient_temp == EWTypes.AmbientTemp.FROST:
						base_col = base_col.lerp(Color(0.13, 0.19, 0.26), 0.35)
					elif st.ambient_temp == EWTypes.AmbientTemp.ARID:
						base_col = base_col.lerp(Color(0.22, 0.15, 0.13), 0.28)
				if is_high:
					base_col = Color(0.29, 0.33, 0.42) if checker else Color(0.265, 0.305, 0.39)
				if t.material == EWTypes.TerrainMaterial.WOOD:
					var w_base := Color(0.42, 0.30, 0.19) if is_high else Color(0.32, 0.23, 0.15)
					base_col = w_base if t.burning_fuel == 0 else Color(0.68, 0.26, 0.10)
				elif t.material == EWTypes.TerrainMaterial.METAL:
					base_col = Color(0.27, 0.36, 0.46)
				canvas.draw_rect(r, base_col, true)
				if not minimal and t.material == EWTypes.TerrainMaterial.WOOD:
					for i in range(1, 3):
						var py := r.position.y + r.size.y * (float(i) / 3.0)
						canvas.draw_line(Vector2(r.position.x + 2, py), Vector2(r.end.x - 2, py), Color(0.18, 0.11, 0.06, 0.45), 1.2)
				if is_high:
					_draw_high_ground_edges(canvas, frame, font, p, r, t, minimal)
				if t.material == EWTypes.TerrainMaterial.METAL:
					canvas.draw_string(font, r.position + Vector2(ts - 15, 13), "⚡", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.55, 0.90, 1.0, 0.85))
				canvas.draw_rect(r, Color(0.22, 0.25, 0.33, 0.65), false, 1.0)

	if t.temp_conductive_rounds > 0:
		_draw_crackling_border(canvas, frame.anim_time, r.grow(-2), Color(0.45, 0.96, 1.0))
	if t.temp_brittle_rounds > 0:
		_draw_crackling_border(canvas, frame.anim_time, r.grow(-4), Color(1.0, 0.45, 0.82))
	if t.burning_fuel > 0:
		_draw_flame_fx(canvas, frame, r)
	if t.is_water_source:
		var pulse := 0.5 + 0.5 * sin(frame.anim_time * 3.2)
		canvas.draw_arc(r.get_center(), ts * (0.20 + 0.09 * pulse), 0, TAU, 22, Color(0.45, 0.90, 1.0, 0.78), 2.0)
		canvas.draw_arc(r.get_center(), ts * 0.11, 0, TAU, 14, Color(0.85, 0.98, 1.0, 0.85), 1.6)


func _draw_high_ground_edges(
	canvas: CanvasItem,
	frame: EWPresentationFrame,
	font: Font,
	p: Vector2i,
	r: Rect2,
	t: EWState.TerrainLayer,
	minimal: bool
) -> void:
	var ts := frame.tile_size
	if not minimal:
		if frame.neighbor_elev(p, Vector2i(0, 1)) < t.elevation:
			var cliff_h := clampf(ts * 0.14, 8.0, 12.0)
			canvas.draw_rect(Rect2(r.position + Vector2(0, ts - cliff_h), Vector2(ts, cliff_h)), Color(0.07, 0.085, 0.125, 0.94), true)
			canvas.draw_line(
				r.position + Vector2(0, ts - cliff_h), r.position + Vector2(ts, ts - cliff_h), Color(0.55, 0.62, 0.78, 0.6), 1.2
			)
		if frame.neighbor_elev(p, Vector2i(0, -1)) < t.elevation:
			canvas.draw_rect(Rect2(r.position, Vector2(ts, 3.5)), Color(0.86, 0.91, 1.0, 0.82), true)
		if frame.neighbor_elev(p, Vector2i(-1, 0)) < t.elevation:
			canvas.draw_rect(Rect2(r.position, Vector2(3.0, ts)), Color(0.74, 0.82, 0.96, 0.68), true)
		if frame.neighbor_elev(p, Vector2i(1, 0)) < t.elevation:
			canvas.draw_rect(Rect2(r.position + Vector2(ts - 3.5, 0), Vector2(3.5, ts)), Color(0.05, 0.06, 0.10, 0.72), true)
	else:
		canvas.draw_rect(r.grow(-2.0), Color(0.76, 0.82, 0.96, 0.65), false, 1.5)
	if frame.state.body_at(p) == null:
		var bp := r.position + Vector2(4, 4)
		canvas.draw_rect(Rect2(bp, Vector2(22, 13)), Color(0.08, 0.10, 0.16, 0.72), true)
		canvas.draw_string(font, bp + Vector2(2, 10), "▲2", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.96, 0.92, 0.74, 0.95))
	if t.durability > 0 and t.material == EWTypes.TerrainMaterial.WOOD:
		_draw_pips(canvas, r.position + Vector2(ts - 22, 6), t.durability, 2, Color(1.0, 0.82, 0.36))


func _draw_overwatch_rune(
	canvas: CanvasItem,
	frame: EWPresentationFrame,
	pack: EWVisualPack,
	font: Font,
	p: Vector2i,
	trap: Dictionary
) -> void:
	var c := frame.tile_center(p)
	var verb: int = int(trap.get("verb", 0))
	var ttl: int = int(trap.get("ttl", 1))
	var pulse := 1.0 + 0.07 * sin(frame.anim_time * 5.2)
	var r_rad := frame.tile_size * 0.36 * pulse
	var ow_c := pack.color("overwatch")
	canvas.draw_circle(c, r_rad, Color(ow_c.r, ow_c.g, ow_c.b, 0.10))
	canvas.draw_arc(c, r_rad, 0, TAU, 24, Color(ow_c.r, ow_c.g, ow_c.b, 0.92), 2.2)
	if not pack.minimal_mode:
		canvas.draw_arc(c, r_rad * 0.72, frame.anim_time * 1.5, frame.anim_time * 1.5 + PI * 1.2, 14, Color(1.0, 0.95, 0.62, 0.65), 1.4)
	var ico := pack.get_verb_icon(verb)
	canvas.draw_string(font, c + Vector2(-15, frame.tile_size * 0.40), "延%s%d" % [ico, ttl], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.94, 0.50))


func _draw_spawn_portals(canvas: CanvasItem, frame: EWPresentationFrame, font: Font) -> void:
	var st := frame.state
	var ts := frame.tile_size
	for sp in st.pending_spawns:
		if not st.in_bounds(sp.pos):
			continue
		var c := frame.tile_center(sp.pos)
		var r := frame.tile_rect(sp.pos)
		var pulse := 0.5 + 0.5 * sin(frame.anim_time * 4.8 + float(sp.pos.x + sp.pos.y))
		var blocked := st.body_at(sp.pos) != null
		var col := Color(1.0, 0.85, 0.28) if blocked else Color(0.96, 0.26, 0.54)
		canvas.draw_circle(c, ts * (0.29 + 0.05 * pulse), Color(col.r, col.g, col.b, 0.20 + 0.12 * pulse))
		canvas.draw_arc(c, ts * (0.35 + 0.04 * pulse), 0, TAU, 24, Color(col.r, col.g, col.b, 0.90), 2.4)
		canvas.draw_arc(c, ts * 0.22, frame.anim_time * 2.4, frame.anim_time * 2.4 + PI * 1.35, 16, Color(1.0, 0.74, 0.88, 0.82), 1.8)
		var edef: Dictionary = EWTypes.ENEMIES.get(sp.archetype, {})
		var sc: String = String(edef.get("short_code", "敵"))
		if blocked:
			var bpos := r.position + Vector2(ts * 0.16, -2)
			canvas.draw_rect(Rect2(bpos - Vector2(2, 10), Vector2(ts * 0.68, 13)), Color(0.14, 0.10, 0.03, 0.92), true)
			canvas.draw_string(font, bpos, "🛡堵門", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.92, 0.50))
		else:
			var tag_pos := r.position + Vector2(4, 14)
			canvas.draw_rect(Rect2(tag_pos - Vector2(2, 10), Vector2(ts - 8, 13)), Color(0.11, 0.04, 0.09, 0.88), true)
			canvas.draw_string(font, tag_pos, "裂隙·%s" % sc, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.68, 0.84))


func _draw_surface(
	canvas: CanvasItem,
	frame: EWPresentationFrame,
	pack: EWVisualPack,
	font: Font,
	p: Vector2i,
	c: EWState.Cell
) -> void:
	var s := c.surface
	if s == null:
		return
	var r := frame.tile_rect(p).grow(-2.5)
	var st := frame.state
	var ts := frame.tile_size
	var minimal := pack.minimal_mode
	var has_body := st.body_at(p) != null

	var tex := pack.get_texture(EWVisualPack.get_surface_visual_key(s))
	if tex != null:
		canvas.draw_texture_rect(tex, r, false)
	elif s.substance == EWTypes.Substance.WATER:
		if s.phase == 0:
			var wcol := Color(0.10, 0.44, 0.80, 0.72) if s.blight == 0 else Color(0.16, 0.58, 0.34, 0.76)
			canvas.draw_rect(r, wcol, true)
			canvas.draw_rect(r, Color(0.45, 0.82, 1.0, 0.48) if s.blight == 0 else Color(0.55, 0.96, 0.45, 0.55), false, 1.4)
			if not minimal:
				var wave_off := sin(frame.anim_time * 3.0 + float(p.x + p.y)) * 2.8
				canvas.draw_line(
					r.position + Vector2(8, r.size.y * 0.34 + wave_off),
					r.position + Vector2(r.size.x - 10, r.size.y * 0.34 - wave_off),
					Color(0.65, 0.92, 1.0, 0.52), 1.7
				)
				canvas.draw_line(
					r.position + Vector2(12, r.size.y * 0.68 - wave_off),
					r.position + Vector2(r.size.x - 8, r.size.y * 0.68 + wave_off),
					Color(0.65, 0.92, 1.0, 0.40), 1.4
				)
		elif s.phase == -1:
			var is_thin := s.ice_decay_pulses == 1 and st.ambient_temp != EWTypes.AmbientTemp.FROST
			var icol := Color(0.52, 0.86, 0.98, 0.56 if is_thin else 0.78)
			canvas.draw_rect(r, icol, true)
			if not minimal:
				var sheen := PackedVector2Array([
					r.position + Vector2(3, 3), r.position + Vector2(r.size.x * 0.55, 3),
					r.position + Vector2(3, r.size.y * 0.42),
				])
				canvas.draw_colored_polygon(sheen, Color(1.0, 1.0, 1.0, 0.20 if is_thin else 0.30))
				canvas.draw_line(r.position + Vector2(8, 10), r.position + Vector2(r.size.x * 0.56, r.size.y * 0.48), Color(1, 1, 1, 0.62), 1.4)
				canvas.draw_line(r.position + Vector2(r.size.x * 0.56, r.size.y * 0.48), r.position + Vector2(r.size.x - 8, r.size.y * 0.28), Color(1, 1, 1, 0.45), 1.2)
				canvas.draw_line(r.position + Vector2(r.size.x * 0.30, r.size.y - 8), r.position + Vector2(r.size.x * 0.56, r.size.y * 0.48), Color(1, 1, 1, 0.45), 1.2)
			canvas.draw_rect(r, Color(0.86, 0.98, 1.0, 0.68 if is_thin else 0.94), false, 1.5 if is_thin else 2.2)
	else:
		if s.phase == 0:
			canvas.draw_rect(r, Color(0.20, 0.13, 0.09, 0.88), true)
			canvas.draw_rect(r, Color(0.76, 0.54, 0.26, 0.72), false, 1.5)
			if not minimal:
				canvas.draw_arc(r.get_center(), ts * 0.22, 0.2, 2.3, 12, Color(0.88, 0.68, 0.38, 0.52), 2.1)
				canvas.draw_arc(r.get_center() + Vector2(-4, -3), ts * 0.14, 3.4, 5.2, 10, Color(0.58, 0.44, 0.76, 0.38), 1.6)
		elif s.phase == -1:
			canvas.draw_rect(r, Color(0.48, 0.35, 0.15, 0.88), true)
			canvas.draw_rect(r, Color(0.86, 0.70, 0.34), false, 1.8)
			if not minimal:
				for k in range(3):
					var ox := r.position.x + 12.0 + float(k) * (r.size.x * 0.26)
					canvas.draw_line(Vector2(ox, r.position.y + 8), Vector2(ox - 8, r.end.y - 16), Color(0.28, 0.19, 0.08, 0.42), 1.6)
		elif s.phase == 1:
			canvas.draw_rect(r, Color(0.78, 0.22, 0.06, 0.82), true)
			canvas.draw_rect(r, Color(1.0, 0.58, 0.16, 0.85), false, 1.6)
			_draw_flame_fx(canvas, frame, r)

	# Semantic charge/blight/phase overlays & labels (independent of sprite vs schematic)
	if s.substance == EWTypes.Substance.WATER and s.phase == 0:
		if s.spark == 1:
			_draw_crackling_border(canvas, frame.anim_time, r, Color(1.0, 0.92, 0.25))
			if not has_body:
				canvas.draw_string(font, r.position + Vector2(4, r.size.y - 4), "⚡電水", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.96, 0.42))
		elif s.blight == 1 and not has_body:
			canvas.draw_string(font, r.position + Vector2(4, r.size.y - 4), "☣蝕水", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.70, 1.0, 0.50))
	elif s.substance == EWTypes.Substance.WATER and s.phase == -1:
		var is_thin := s.ice_decay_pulses == 1 and st.ambient_temp != EWTypes.AmbientTemp.FROST
		if s.spark == 1:
			var glow := 0.7 + 0.3 * sin(frame.anim_time * 5.5)
			canvas.draw_circle(r.get_center(), 11.0, Color(1.0, 0.86, 0.22, 0.52 * glow))
			if not has_body:
				canvas.draw_string(font, r.position + Vector2(4, r.size.y - 4), "⚡封雷", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.97, 0.45))
		elif s.blight == 1:
			canvas.draw_circle(r.get_center(), 10.0, Color(0.45, 0.96, 0.36, 0.50))
			if not has_body:
				canvas.draw_string(font, r.position + Vector2(4, r.size.y - 4), "☣封蝕", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.75, 1.0, 0.52))
		elif not has_body:
			canvas.draw_string(font, r.position + Vector2(4, r.size.y - 4), "薄冰" if is_thin else "冰滑", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.08, 0.22, 0.36))
	elif s.substance == EWTypes.Substance.OIL:
		if s.phase == 0 and not has_body:
			canvas.draw_string(font, r.position + Vector2(4, r.size.y - 4), "油滑", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.95, 0.78, 0.45))
		elif s.phase == -1 and not has_body:
			canvas.draw_string(font, r.position + Vector2(4, r.size.y - 4), "黏脂", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.90, 0.58))
		elif s.phase == 1:
			_draw_pips(canvas, r.position + Vector2(4, r.size.y - 8), s.fuel, maxi(2, EWState.get_effective_blaze_fuel(st)), Color(1.0, 0.88, 0.32))


func _draw_flame_fx(canvas: CanvasItem, frame: EWPresentationFrame, r: Rect2) -> void:
	var c := r.get_center()
	var ts := frame.tile_size
	for i in range(3):
		var phase := frame.anim_time * 8.2 + float(i) * 2.1
		var fx_x := c.x + (float(i - 1) * ts * 0.19)
		var fh := ts * (0.24 + 0.09 * sin(phase))
		var base_y := r.end.y - 6.0
		var tip := Vector2(fx_x + sin(phase * 1.3) * 3.0, base_y - fh)
		canvas.draw_colored_polygon(
			PackedVector2Array([Vector2(fx_x - 8, base_y), tip, Vector2(fx_x + 8, base_y)]),
			Color(1.0, 0.44 + 0.14 * float(i), 0.10, 0.88)
		)
		var inner_tip := Vector2(fx_x + sin(phase * 1.5) * 1.8, base_y - fh * 0.58)
		canvas.draw_colored_polygon(
			PackedVector2Array([Vector2(fx_x - 4, base_y), inner_tip, Vector2(fx_x + 4, base_y)]),
			Color(1.0, 0.92, 0.45, 0.85)
		)


func _draw_crackling_border(canvas: CanvasItem, anim_time: float, r: Rect2, col: Color) -> void:
	var alpha := 0.65 + 0.35 * sin(anim_time * 10.5)
	canvas.draw_rect(r, Color(col.r, col.g, col.b, alpha), false, 2.5)


# ==============================================================================
# BODY TOKENS (SPRITE SLOT OR VECTOR FALLBACK), DIEGETIC STATUSES & HP DELTA
# ==============================================================================

func _draw_body(
	canvas: CanvasItem,
	frame: EWPresentationFrame,
	pack: EWVisualPack,
	fx: EWBoardFX,
	font: Font,
	p: Vector2i,
	b: EWState.BodyEntity,
	preview_next_st: EWState
) -> void:
	var v_off := fx.get_visual_offset(b.id)
	var pop := fx.get_scale_pop(b.id)
	var flash_a := fx.get_flash_alpha(b.id)
	var r := frame.tile_rect(p)
	r.position += v_off
	var ts := frame.tile_size
	var center := r.get_center() + Vector2(0, 2.0)
	var rad := ts * 0.315 * pop
	var traits := EWState.get_body_traits(b)
	var eff_coat := EWState.get_effective_coating(b)
	var eff_w := EWState.get_effective_weight(b)
	var minimal := pack.minimal_mode

	if not minimal:
		canvas.draw_circle(center + Vector2(0, 5), rad * 0.96, Color(0, 0, 0, 0.50))

	# Selected hero rotating aura
	if b.id == frame.selected_hero_id:
		var pulse := 1.0 + 0.06 * sin(frame.anim_time * 6.0)
		var sel_c := pack.color("selected_ring")
		canvas.draw_arc(center, rad * 1.26 * pulse, 0, TAU, 32, sel_c, 2.8)
		if not minimal:
			canvas.draw_arc(center, rad * 1.38, frame.anim_time * 1.2, frame.anim_time * 1.2 + PI * 0.7, 14, Color(1.0, 0.94, 0.65, 0.55), 1.4)
			canvas.draw_arc(center, rad * 1.38, frame.anim_time * 1.2 + PI, frame.anim_time * 1.2 + PI * 1.7, 14, Color(1.0, 0.94, 0.65, 0.55), 1.4)

	# Beat 4 stepped active-enemy focus ring (#1 -> #N)
	if b.id == frame.active_enemy_id:
		var epulse := 1.0 + 0.12 * sin(frame.anim_time * 12.0)
		var act_c := pack.color("active_enemy_ring")
		canvas.draw_arc(center, rad * 1.34 * epulse, 0, TAU, 32, act_c, 3.2)
		canvas.draw_circle(center, rad * 1.24, Color(act_c.r, act_c.g, act_c.b, 0.18))

	# Diegetic Coating Halo
	if eff_coat == EWTypes.Coating.WET:
		canvas.draw_arc(center, rad * 1.11, 0, TAU, 24, Color(0.32, 0.78, 1.0, 0.90), 2.2)
		canvas.draw_circle(center + Vector2(-rad * 0.85, rad * 0.68), 3.0, Color(0.48, 0.88, 1.0, 0.92))
	elif eff_coat == EWTypes.Coating.OILED:
		canvas.draw_arc(center, rad * 1.11, 0, TAU, 24, Color(0.95, 0.64, 0.22, 0.92), 2.4)
		canvas.draw_circle(center + Vector2(rad * 0.82, rad * 0.65), 3.2, Color(0.96, 0.68, 0.24, 0.95))

	# Diegetic Magnetized / Charged / Temp Metallic arcs
	if EWState.is_magnetized(b):
		var mp := 1.0 + 0.09 * sin(frame.anim_time * 8.5)
		canvas.draw_arc(center, rad * 1.20 * mp, 0, TAU, 24, Color(0.38, 0.94, 1.0, 0.96), 2.4)
	elif b.spark == 1:
		for si in range(4):
			var ang := frame.anim_time * 5.0 + float(si) * PI * 0.5
			var p1 := center + Vector2(cos(ang), sin(ang)) * (rad * 0.96)
			var p2 := center + Vector2(cos(ang + 0.18), sin(ang + 0.18)) * (rad * 1.28)
			canvas.draw_line(p1, p2, Color(1.0, 0.94, 0.30, 0.94), 2.0)
	if b.temp_metallic_rounds > 0:
		canvas.draw_arc(center, rad * 1.15, 0, TAU, 16, Color(0.82, 0.70, 1.0, 0.92), 2.0)

	# Body Sprite override OR clean schematic silhouette
	var body_tex := pack.get_texture(EWVisualPack.get_body_visual_key(b))
	if body_tex != null:
		var s_rad := rad * 1.14
		var spr_r := Rect2(center - Vector2(s_rad, s_rad), Vector2(s_rad * 2.0, s_rad * 2.0))
		var mod := Color(0.64, 0.66, 0.72) if (b.faction == EWTypes.Faction.HERO and b.acted_this_turn) else Color.WHITE
		if flash_a > 0.0:
			mod = mod.lerp(Color(1.8, 1.8, 1.8, 1.0), flash_a * 0.85)
		canvas.draw_texture_rect(body_tex, spr_r, false, mod)
	elif b.faction == EWTypes.Faction.HERO:
		var fill := pack.get_hero_fill(b.archetype)
		var accent := pack.get_hero_accent(b.archetype)
		if b.acted_this_turn:
			fill = fill.darkened(0.36)
		if flash_a > 0.0:
			fill = fill.lerp(Color.WHITE, flash_a * 0.82)
		var rim := Color(0.98, 0.86, 0.50) if not b.acted_this_turn else Color(0.52, 0.56, 0.64)
		_draw_polygon_circle(canvas, center, rad, 6, fill, rim, 2.6 if eff_w == EWTypes.WeightClass.HEAVY else 2.2)
		if not minimal:
			_draw_polygon_circle(canvas, center, rad * 0.78, 6, accent, Color(1, 1, 1, 0.16), 1.0)
	elif b.faction == EWTypes.Faction.ENEMY:
		var is_boss := traits.has("UNSTOPPABLE")
		var fill := pack.color("boss_fill") if is_boss else pack.color("enemy_fill")
		if flash_a > 0.0:
			fill = fill.lerp(Color.WHITE, flash_a * 0.85)
		var rim := Color(1.0, 0.80, 0.30) if is_boss else (Color(0.80, 0.88, 0.96) if traits.has("METALLIC") else Color(1.0, 0.48, 0.48))
		var er := rad * (1.16 if is_boss else 1.02)
		if eff_w == EWTypes.WeightClass.HEAVY and not is_boss and not minimal:
			_draw_polygon_circle(canvas, center, er * 1.07, 4, Color(0.18, 0.20, 0.26, 0.9), Color(0.65, 0.72, 0.82, 0.7), 1.2)
		_draw_polygon_circle(canvas, center, er, 8 if is_boss else 4, fill, rim, 3.2 if is_boss else 2.3)
		if is_boss:
			var phase_col := Color(0.38, 0.92, 1.0, 0.75) if frame.state.round % 2 == 1 else Color(1.0, 0.56, 0.16, 0.75)
			canvas.draw_arc(center, er * 0.76, 0, TAU, 16, phase_col, 1.8)
	else:
		_draw_prop_token(canvas, frame, pack, center, rad, b, flash_a)

	# Hero ready action pips (Move | Action)
	if b.faction == EWTypes.Faction.HERO:
		var mv_col := Color(0.45, 0.92, 1.0) if not b.moved_this_turn else Color(0.22, 0.25, 0.32)
		var ac_col := Color(1.0, 0.88, 0.38) if not b.acted_this_turn else Color(0.22, 0.25, 0.32)
		canvas.draw_circle(center + Vector2(-5.5, rad * 0.68), 2.6, mv_col)
		canvas.draw_circle(center + Vector2(5.5, rad * 0.68), 2.6, ac_col)

	_draw_body_diegetic_statuses(canvas, frame.anim_time, center, rad, b)

	# Centered schematic glyph (only when no custom sprite overrides it)
	if body_tex == null:
		var font_sz := 18 if ts >= 68.0 else (16 if ts >= 56.0 else 13)
		var g_sz := font.get_string_size(b.short_code, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz)
		var g_pos := center + Vector2(-g_sz.x * 0.5, font_sz * 0.34)
		if not minimal:
			canvas.draw_string(font, g_pos + Vector2(1, 1), b.short_code, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, Color(0, 0, 0, 0.65))
		canvas.draw_string(font, g_pos, b.short_code, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, Color.WHITE)

	_draw_body_hud_bars(canvas, frame, pack, font, r, b, eff_coat, preview_next_st)


func _draw_body_diegetic_statuses(canvas: CanvasItem, anim_time: float, center: Vector2, rad: float, b: EWState.BodyEntity) -> void:
	if b.brittle_rounds > 0:
		var ccol := Color(1.0, 0.56, 0.84, 0.95)
		canvas.draw_line(center + Vector2(-rad * 0.62, -rad * 0.50), center + Vector2(-rad * 0.15, -rad * 0.10), ccol, 2.0)
		canvas.draw_line(center + Vector2(-rad * 0.15, -rad * 0.10), center + Vector2(-rad * 0.42, rad * 0.28), ccol, 1.6)
		canvas.draw_line(center + Vector2(rad * 0.52, -rad * 0.42), center + Vector2(rad * 0.16, -rad * 0.05), ccol, 1.6)
	for bi in range(b.blight):
		var ang := anim_time * 3.4 + float(bi) * PI
		var sp_p := center + Vector2(cos(ang), sin(ang)) * (rad * 1.06)
		canvas.draw_circle(sp_p, 3.8, Color(0.45, 0.98, 0.34, 0.95))
	if b.burning_rounds > 0:
		var fl_off := sin(anim_time * 11.0) * 2.0
		var fp := center + Vector2(rad * 0.55, -rad * 0.58)
		canvas.draw_colored_polygon(
			PackedVector2Array([fp + Vector2(-4, 4), fp + Vector2(fl_off, -6), fp + Vector2(4, 4)]),
			Color(1.0, 0.55, 0.14, 0.95)
		)
	if b.rooted:
		canvas.draw_rect(Rect2(center + Vector2(-rad * 0.72, rad * 0.56), Vector2(rad * 1.44, 5.5)), Color(0.92, 0.74, 0.28, 0.95), true)
	if b.frozen:
		var fr := Rect2(center - Vector2(rad * 1.04, rad * 1.04), Vector2(rad * 2.08, rad * 2.08))
		canvas.draw_rect(fr, Color(0.56, 0.94, 1.0, 0.44), true)
		canvas.draw_rect(fr, Color(0.92, 1.0, 1.0, 0.95), false, 2.2)
	if b.stunned or b.staggered:
		for si in range(2):
			var ang := anim_time * 5.8 + float(si) * PI
			var sp := center + Vector2(cos(ang) * rad * 0.58, -rad * 0.92 + sin(ang) * 2.5)
			canvas.draw_circle(sp, 3.1, Color(1.0, 0.94, 0.32, 0.96))


func _draw_body_hud_bars(
	canvas: CanvasItem,
	frame: EWPresentationFrame,
	pack: EWVisualPack,
	font: Font,
	r: Rect2,
	b: EWState.BodyEntity,
	eff_coat: int,
	preview_next_st: EWState
) -> void:
	var ts := frame.tile_size
	var bar_w := ts - 10.0
	var bar_pos := r.position + Vector2(5, 3)
	canvas.draw_rect(Rect2(bar_pos, Vector2(bar_w, 6.5)), Color(0.04, 0.05, 0.08, 0.94), true)
	var inner_w := bar_w - 2.0
	var hp_ratio := clampf(float(b.hp) / float(maxi(1, b.max_hp)), 0.0, 1.0)
	var hp_col := pack.color("hp_hero") if b.faction == EWTypes.Faction.HERO else (
		pack.color("hp_objective") if b.is_objective else pack.color("hp_enemy")
	)
	var pred_hp: int = b.hp
	if preview_next_st != null:
		pred_hp = (preview_next_st.bodies[b.id] as EWState.BodyEntity).hp if preview_next_st.bodies.has(b.id) else 0
	if pred_hp < b.hp:
		var remain_ratio := clampf(float(pred_hp) / float(maxi(1, b.max_hp)), 0.0, 1.0)
		canvas.draw_rect(Rect2(bar_pos + Vector2(1, 1), Vector2(inner_w * remain_ratio, 4.5)), hp_col, true)
		var blink := 0.55 + 0.45 * sin(frame.anim_time * 16.0)
		var dmg_col := Color(1.0, 0.95, 0.36, blink) if b.faction == EWTypes.Faction.ENEMY else Color(1.0, 0.32, 0.42, blink)
		var dx0 := inner_w * remain_ratio
		canvas.draw_rect(Rect2(bar_pos + Vector2(1 + dx0, 1), Vector2(inner_w * (hp_ratio - remain_ratio), 4.5)), dmg_col, true)
	else:
		canvas.draw_rect(Rect2(bar_pos + Vector2(1, 1), Vector2(inner_w * hp_ratio, 4.5)), hp_col, true)

	var stat_str := "%d" % b.hp
	if b.armor > 0:
		stat_str += "甲%d" % b.armor
	var st_sz := font.get_string_size(stat_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	canvas.draw_rect(Rect2(r.position + Vector2(4, 11), Vector2(st_sz.x + 5, 12)), Color(0.04, 0.05, 0.09, 0.84), true)
	canvas.draw_string(font, r.position + Vector2(6, 20), stat_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.96, 0.97, 1.0))

	var badges: PackedStringArray = []
	if b.stunned: badges.append("麻")
	if b.staggered: badges.append("踉")
	if b.frozen: badges.append("凍")
	if b.rooted: badges.append("鎖")
	if b.brittle_rounds > 0: badges.append("脆")
	if b.chilled_rounds > 0 and not b.frozen: badges.append("寒")
	if b.temp_metallic_rounds > 0: badges.append("金")
	if EWState.is_magnetized(b): badges.append("磁")
	elif b.spark == 1: badges.append("電")
	if b.blight > 0: badges.append("蝕%d" % b.blight)
	if b.burning_rounds > 0: badges.append("燃")
	if eff_coat == EWTypes.Coating.WET: badges.append("濕")
	elif eff_coat == EWTypes.Coating.OILED: badges.append("油")
	if not badges.is_empty():
		var shown: PackedStringArray = badges.slice(0, mini(4, badges.size()))
		var b_str := "".join(shown) if shown.size() >= 4 else " ".join(shown)
		if badges.size() > 4:
			b_str += "+"
		var pill_r := Rect2(r.position + Vector2(4, ts - 15), Vector2(ts - 8, 12))
		canvas.draw_rect(pill_r, Color(0.04, 0.05, 0.09, 0.84), true)
		var bcol := Color(1.0, 0.90, 0.36) if (b.stunned or b.spark == 1) else (
			Color(1.0, 0.58, 0.82) if b.brittle_rounds > 0 else Color(0.78, 0.95, 1.0)
		)
		canvas.draw_string(font, pill_r.position + Vector2(3, 9.5), b_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, bcol)


func _draw_prop_token(
	canvas: CanvasItem,
	frame: EWPresentationFrame,
	pack: EWVisualPack,
	center: Vector2,
	rad: float,
	b: EWState.BodyEntity,
	flash_a: float
) -> void:
	var pstyle := pack.get_prop_style(b.archetype, b.is_objective)
	var fill: Color = pstyle["fill"] as Color
	var rim: Color = pstyle["rim"] as Color
	if flash_a > 0.0:
		fill = fill.lerp(Color.WHITE, flash_a * 0.8)
	if b.is_objective:
		if not pack.minimal_mode:
			var pulse := 1.0 + 0.06 * sin(frame.anim_time * 3.8)
			canvas.draw_circle(center, rad * 1.05 * pulse, Color(0.28, 0.90, 1.0, 0.22))
		_draw_polygon_circle(canvas, center, rad * 0.96, 6, fill, rim, 2.5)
		return
	var pr := Rect2(center - Vector2(rad * 0.78, rad * 0.78), Vector2(rad * 1.56, rad * 1.56))
	canvas.draw_rect(pr, fill, true)
	canvas.draw_rect(pr, rim, false, 2.2)
	if not pack.minimal_mode:
		if b.archetype == "OIL_BARREL":
			canvas.draw_line(pr.position + Vector2(2, pr.size.y * 0.28), Vector2(pr.end.x - 2, pr.position.y + pr.size.y * 0.28), rim, 1.4)
			canvas.draw_line(pr.position + Vector2(2, pr.size.y * 0.72), Vector2(pr.end.x - 2, pr.position.y + pr.size.y * 0.72), rim, 1.4)
		elif b.archetype == "IRON_PILLAR":
			for off: Vector2 in [Vector2(4, 4), Vector2(-4, 4), Vector2(4, -4), Vector2(-4, -4)]:
				var rp := Vector2(pr.position.x if off.x > 0 else pr.end.x, pr.position.y if off.y > 0 else pr.end.y) + off
				canvas.draw_circle(rp, 1.8, rim)


func _draw_air(
	canvas: CanvasItem,
	frame: EWPresentationFrame,
	pack: EWVisualPack,
	font: Font,
	p: Vector2i,
	a: EWState.AirLayer
) -> void:
	var r := frame.tile_rect(p)
	var ts := frame.tile_size
	var tex := pack.get_texture(EWVisualPack.get_air_visual_key(a))
	if tex != null:
		canvas.draw_texture_rect(tex, r, false, Color(1, 1, 1, 0.85))
	else:
		var c := r.get_center() + Vector2(sin(frame.anim_time * 2.1 + float(p.x)) * 3.0, -4.0)
		var col := Color(0.84, 0.93, 0.99, 0.45)
		if a.kind == EWTypes.AirKind.SMOKE:
			col = Color(0.22, 0.19, 0.18, 0.74)
		elif a.blight == 1:
			col = Color(0.44, 0.94, 0.36, 0.52)
		elif a.spark == 1:
			col = Color(0.98, 0.92, 0.40, 0.52)
		canvas.draw_circle(c + Vector2(-10, 2), ts * 0.21, col)
		canvas.draw_circle(c + Vector2(10, 3), ts * 0.20, col)
		canvas.draw_circle(c + Vector2(0, -6), ts * 0.24, col)
		if a.kind == EWTypes.AirKind.SMOKE and not pack.minimal_mode:
			var glow := 0.55 + 0.45 * sin(frame.anim_time * 7.2 + float(p.x + p.y))
			canvas.draw_circle(c + Vector2(-6, -2), 2.8, Color(1.0, 0.52, 0.14, glow))
			canvas.draw_circle(c + Vector2(7, 4), 2.4, Color(1.0, 0.68, 0.20, glow))
	var label := "炭煙" if a.kind == EWTypes.AirKind.SMOKE else ("雷霧" if a.spark == 1 else ("瘴霧" if a.blight == 1 else "水霧"))
	var lcol := Color(1.0, 0.78, 0.42, 0.96) if a.kind == EWTypes.AirKind.SMOKE else Color(1, 1, 1, 0.92)
	var air_pos := r.position + (Vector2(4, ts - 24) if frame.state.body_at(p) != null else Vector2(ts - 32, 18))
	canvas.draw_string(font, air_pos, "%s%d" % [label, a.lifespan], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, lcol)


func _draw_wind_streams(canvas: CanvasItem, frame: EWPresentationFrame) -> void:
	var st := frame.state
	if st.wind == EWTypes.Dir.NONE:
		return
	var wv := Vector2(EWTypes.dir_vec(st.wind))
	for y in range(st.height):
		for x in range(st.width):
			var p := Vector2i(x, y)
			if st.cell_at(p).terrain.kind == EWTypes.TerrainKind.WALL:
				continue
			var upwind := p - EWTypes.dir_vec(st.wind)
			if st.in_bounds(upwind) and st.cell_at(upwind).terrain.kind == EWTypes.TerrainKind.WALL:
				continue
			var t := fmod(frame.anim_time * 0.9 + float(x) * 0.23 + float(y) * 0.37, 1.0)
			var base := frame.tile_center(p) + wv * ((t - 0.5) * frame.tile_size * 0.62)
			var alpha := sin(t * PI) * 0.34
			canvas.draw_line(base - wv * 9.5, base + wv * 9.5, Color(0.75, 0.92, 1.0, alpha), 1.5)


func _draw_tactical_highlights(canvas: CanvasItem, frame: EWPresentationFrame, pack: EWVisualPack, font: Font) -> void:
	var st := frame.state
	if frame.active_mode == "IDLE" and not frame.sandbox_edit_mode:
		for raw_p in frame.smart_reachable_tiles.keys():
			var p: Vector2i = raw_p
			var r := frame.tile_rect(p).grow(-2.5)
			canvas.draw_rect(r, Color(0.24, 0.74, 0.98, 0.11), true)
			canvas.draw_rect(r, Color(0.42, 0.86, 1.0, 0.36), false, 1.2)
		for p in frame.smart_flux_tiles:
			var r := frame.tile_rect(p).grow(-3.0)
			canvas.draw_rect(r, Color(1.0, 0.84, 0.28, 0.11), true)
			_draw_corner_brackets(canvas, r, Color(1.0, 0.86, 0.34, 0.65), 7.0)
			if p == frame.hovered_tile:
				canvas.draw_string(font, r.position + Vector2(4, r.size.y - 4), "靈步-1◆", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.92, 0.48))
		return

	if frame.active_mode == "MOVE":
		var mf := pack.color("move_fill")
		var mb := pack.color("move_border")
		for raw_p in frame.reachable_tiles.keys():
			var r := frame.tile_rect(raw_p as Vector2i).grow(-2.0)
			canvas.draw_rect(r, mf, true)
			canvas.draw_rect(r, mb, false, 1.8)
	elif frame.active_mode == "FLUX_SHIFT":
		var ff := pack.color("flux_shift_fill")
		var fb := pack.color("flux_shift_border")
		for p in frame.valid_targets:
			var r := frame.tile_rect(p).grow(-2.0)
			canvas.draw_rect(r, ff, true)
			canvas.draw_rect(r, fb, false, 2.0)
	elif frame.active_mode in ["SKILL", "OVERWATCH", "REWRITE_LAW"]:
		var sk_col := Color(0.95, 0.76, 0.32)
		if frame.active_mode == "OVERWATCH":
			sk_col = pack.color("overwatch")
		elif frame.active_mode == "REWRITE_LAW":
			sk_col = pack.color("rewrite_law")
		else:
			sk_col = pack.get_skill_color(frame.active_skill_id)
		var is_arc := frame.active_mode == "SKILL" and frame.active_skill_id == "ARC_LANCE"
		for p in frame.valid_targets:
			var r := frame.tile_rect(p).grow(-2.0)
			var is_dud := is_arc and not st.is_tile_conductive(p) and (
				st.cell_at(p).air == null or st.cell_at(p).air.kind != EWTypes.AirKind.SMOKE
			)
			var fa := 0.04 if is_dud else 0.18
			var ba := 0.20 if is_dud else 0.68
			canvas.draw_rect(r, Color(sk_col.r, sk_col.g, sk_col.b, fa), true)
			canvas.draw_rect(r, Color(sk_col.r, sk_col.g, sk_col.b, ba), false, 1.1 if is_dud else 1.6)
			if is_dud and p == frame.hovered_tile:
				canvas.draw_string(font, r.position + Vector2(4, r.size.y - 4), "×絕緣", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.70, 0.74, 0.82, 0.88))


# ==============================================================================
# SEMANTIC ENEMY INTENT TELEGRAPHS & ORDER BADGES
# ==============================================================================

func _draw_enemy_intent_lanes(
	canvas: CanvasItem,
	frame: EWPresentationFrame,
	pack: EWVisualPack,
	font: Font,
	prev_state: EWState
) -> void:
	var st := frame.state
	var ts := frame.tile_size
	var count := mini(st.intents.size(), frame.intent_now.size())
	for idx in range(count):
		var it := st.intents[idx]
		var now_prev: Dictionary = frame.intent_now[idx]
		var after_prev: Dictionary = frame.intent_after[idx] if idx < frame.intent_after.size() else {}

		for pl: Dictionary in now_prev.get("pull_targets", []):
			var pf: Vector2i = pl.get("from", Vector2i(-1, -1))
			var pt: Vector2i = pl.get("to", Vector2i(-1, -1))
			if st.in_bounds(pf) and st.in_bounds(pt) and pf != pt:
				_draw_arrow(canvas, frame.tile_center(pf), frame.tile_center(pt), Color(0.38, 0.94, 1.0, 0.88), 2.5)
				canvas.draw_string(font, frame.tile_rect(pf).position + Vector2(4, -2), "磁吸!", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.55, 0.96, 1.0))

		if not bool(now_prev.get("active", false)):
			if bool(now_prev.get("partial_vent", false)):
				for op: Vector2i in now_prev.get("oil_tiles", []):
					var or_r := frame.tile_rect(op).grow(-6.0)
					canvas.draw_rect(or_r, Color(0.88, 0.56, 0.18, 0.24), true)
					canvas.draw_rect(or_r, Color(0.98, 0.70, 0.24, 0.86), false, 1.6)
			continue

		var will_cancel: bool = (prev_state != null and not bool(after_prev.get("active", true)))
		var tiles: Array = now_prev["tiles"]
		var origin: Vector2i = now_prev["origin"]
		var fill_col := pack.color("intent_cancel_fill") if will_cancel else pack.color("intent_fill")
		var line_col := pack.color("intent_cancel_line") if will_cancel else pack.color("intent_line")

		match it.kind:
			EWTypes.IntentKind.WIND_SHIFT:
				var g_col := Color(0.35, 0.95, 0.55, 0.78) if will_cancel else Color(0.45, 0.90, 1.0, 0.62)
				var wdv := Vector2(EWTypes.dir_vec(it.dir))
				for tp in tiles:
					var tc := frame.tile_center(tp as Vector2i)
					_draw_arrow(canvas, tc - wdv * 9.0, tc + wdv * 11.0, g_col, 1.8)
			EWTypes.IntentKind.RANGED_SNIPE:
				for tp in tiles:
					canvas.draw_rect(frame.tile_rect(tp as Vector2i).grow(-7.0), Color(line_col.r, line_col.g, line_col.b, 0.14), true)
				if not tiles.is_empty():
					var p0 := frame.tile_center(origin)
					var last_tp: Vector2i = tiles[tiles.size() - 1]
					var p1 := frame.tile_center(last_tp)
					canvas.draw_line(p0, p1, Color(line_col.r, line_col.g, line_col.b, 0.42), 4.0, true)
					canvas.draw_line(p0, p1, line_col, 2.0, true)
					var travel := fmod(frame.anim_time * 1.8, 1.0)
					canvas.draw_circle(p0.lerp(p1, travel), 3.0, Color(1.0, 0.85, 0.85, 0.90))
					if st.body_at(last_tp) != null:
						canvas.draw_arc(p1, ts * 0.36, 0, TAU, 24, line_col, 2.4)
			EWTypes.IntentKind.CHANNEL_ARC:
				var arc_col := Color(0.36, 0.96, 0.58, 0.85) if will_cancel else Color(1.0, 0.62, 0.28, 0.88)
				for tp in tiles:
					var r := frame.tile_rect(tp as Vector2i).grow(-4.0)
					canvas.draw_rect(r, Color(arc_col.r, arc_col.g, arc_col.b, 0.18), true)
					canvas.draw_rect(r, Color(arc_col.r, arc_col.g, arc_col.b, 0.72), false, 1.6)
				for pair: Array in now_prev.get("arc_edges", []):
					if pair.size() == 2:
						var a_px := frame.tile_center(pair[0] as Vector2i)
						var b_px := frame.tile_center(pair[1] as Vector2i)
						var jitter := sin(frame.anim_time * 12.0 + float((pair[0] as Vector2i).x)) * 3.5
						var mid := (a_px + b_px) * 0.5 + (b_px - a_px).orthogonal().normalized() * jitter
						canvas.draw_polyline(PackedVector2Array([a_px, mid, b_px]), arc_col, 2.2, true)
			EWTypes.IntentKind.BOSS_MAGNET_SLAM:
				var pulse := 0.72 + 0.28 * sin(frame.anim_time * 5.0)
				for tp in tiles:
					var r := frame.tile_rect(tp as Vector2i).grow(-3.5)
					canvas.draw_rect(r, Color(fill_col.r, fill_col.g, fill_col.b, fill_col.a * pulse), true)
					canvas.draw_rect(r, Color(line_col.r, line_col.g, line_col.b, 0.75), false, 1.8)
				var outer_tl := frame.tile_rect(origin).position - Vector2(ts, ts)
				var ring_r := Rect2(outer_tl, Vector2(ts * 3.0, ts * 3.0)).grow(-2.0)
				_draw_corner_brackets(canvas, ring_r, Color(line_col.r, line_col.g, line_col.b, 0.92 * pulse), 16.0)
				canvas.draw_arc(frame.tile_center(origin), ts * (0.95 + 0.12 * pulse), 0, TAU, 36, Color(line_col.r, line_col.g, line_col.b, 0.42), 2.0)
			EWTypes.IntentKind.BOSS_VENT_ERUPTION:
				var vcol := Color(0.35, 0.95, 0.55, 0.30) if will_cancel else Color(1.0, 0.48, 0.12, 0.30)
				var vline := Color(0.35, 0.95, 0.55, 0.90) if will_cancel else Color(1.0, 0.68, 0.20, 0.92)
				for tp in tiles:
					var r := frame.tile_rect(tp as Vector2i).grow(-4.0)
					canvas.draw_rect(r, vcol, true)
					canvas.draw_rect(r, vline, false, 1.9)
				for op: Vector2i in now_prev.get("oil_tiles", []):
					canvas.draw_circle(frame.tile_rect(op).position + Vector2(10, ts - 10), 3.4, Color(0.95, 0.68, 0.22, 0.90))
			EWTypes.IntentKind.FIREBOMB:
				for tp in tiles:
					var tp_v: Vector2i = tp
					var r := frame.tile_rect(tp_v).grow(-4.0)
					canvas.draw_rect(r, Color(1.0, 0.42, 0.14, 0.28), true)
					canvas.draw_rect(r, line_col, false, 2.0)
					_draw_parabolic_arc(canvas, frame.tile_center(origin), frame.tile_center(tp_v), line_col, 2.2)
			EWTypes.IntentKind.BUILD_WALL:
				for tp in tiles:
					var r := frame.tile_rect(tp as Vector2i).grow(-7.0)
					canvas.draw_rect(r, Color(0.62, 0.42, 0.22, 0.28), true)
					canvas.draw_rect(r, Color(0.92, 0.72, 0.40, 0.88), false, 2.0)
					canvas.draw_line(r.position, r.end, Color(0.92, 0.72, 0.40, 0.45), 1.4)
			_:
				for tp in tiles:
					var r := frame.tile_rect(tp as Vector2i).grow(-4.0)
					canvas.draw_rect(r, fill_col, true)
					canvas.draw_rect(r, line_col, false, 1.8)
				if not tiles.is_empty():
					_draw_arrow(canvas, frame.tile_center(origin), frame.tile_center(tiles[tiles.size() - 1] as Vector2i), line_col, 2.6)

		if prev_state != null and bool(after_prev.get("active", false)):
			var new_tiles: Array = after_prev["tiles"]
			var new_origin: Vector2i = after_prev["origin"]
			if (new_origin != origin or new_tiles != tiles) and not new_tiles.is_empty():
				for ntp in new_tiles:
					var nr := frame.tile_rect(ntp as Vector2i).grow(-5.0)
					canvas.draw_rect(nr, Color(1.0, 0.80, 0.18, 0.30), true)
					canvas.draw_rect(nr, Color(1.0, 0.88, 0.28, 0.95), false, 2.2)
				if it.kind in [EWTypes.IntentKind.CHARGE, EWTypes.IntentKind.MELEE_LINE, EWTypes.IntentKind.RANGED_SNIPE]:
					var end_px := frame.tile_center(new_tiles[new_tiles.size() - 1] as Vector2i)
					_draw_arrow(canvas, frame.tile_center(new_origin), end_px, Color(1.0, 0.90, 0.28), 3.0)


func _draw_enemy_intent_badges(
	canvas: CanvasItem,
	frame: EWPresentationFrame,
	fx: EWBoardFX,
	font: Font,
	prev_state: EWState
) -> void:
	var st := frame.state
	var ts := frame.tile_size
	var count := mini(st.intents.size(), frame.intent_now.size())
	for idx in range(count):
		var it := st.intents[idx]
		var now_prev: Dictionary = frame.intent_now[idx]
		var after_prev: Dictionary = frame.intent_after[idx] if idx < frame.intent_after.size() else {}
		if not st.bodies.has(it.enemy_id):
			continue
		var ep: Vector2i = (st.bodies[it.enemy_id] as EWState.BodyEntity).pos
		var r := frame.tile_rect(ep)
		r.position += fx.get_visual_offset(it.enemy_id)

		if not bool(now_prev.get("active", false)):
			var partial_boss := bool(now_prev.get("partial_pull", false)) or bool(now_prev.get("partial_vent", false))
			var done_tag := "✓破招" if partial_boss else "✓"
			var d_sz := font.get_string_size(done_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
			var bp := r.position + Vector2(ts - d_sz.x - 6, 11)
			canvas.draw_rect(Rect2(bp, Vector2(d_sz.x + 4, 12)), Color(0.06, 0.22, 0.12, 0.92), true)
			canvas.draw_string(font, bp + Vector2(2, 9.5), done_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.42, 0.98, 0.62))
			continue

		var will_cancel: bool = (prev_state != null and not bool(after_prev.get("active", true)))
		var badge_c := r.position + Vector2(ts - 12.5, 19.0)
		var is_wind := it.kind == EWTypes.IntentKind.WIND_SHIFT
		var b_fill := Color(0.16, 0.66, 0.34) if will_cancel else (Color(0.16, 0.50, 0.68) if is_wind else Color(0.84, 0.16, 0.24))
		canvas.draw_circle(badge_c, 8.5, Color(0.04, 0.05, 0.08, 0.9))
		canvas.draw_circle(badge_c, 7.6, b_fill)
		var ord_str := "#%d" % it.order
		var o_sz := font.get_string_size(ord_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
		canvas.draw_string(font, badge_c + Vector2(-o_sz.x * 0.5, 3.2), ord_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
		if is_wind:
			var wtag := "風%s" % String(EWTypes.DIR_ARROWS[it.dir])
			canvas.draw_rect(Rect2(r.position + Vector2(ts - 26, ts - 28), Vector2(22, 12)), Color(0.10, 0.32, 0.46, 0.92), true)
			canvas.draw_string(font, r.position + Vector2(ts - 24, ts - 19), wtag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.82, 0.98, 1.0))
		if will_cancel:
			var cp := r.position + Vector2(4, -3)
			canvas.draw_rect(Rect2(cp - Vector2(2, 10), Vector2(42, 12)), Color(0.05, 0.22, 0.11, 0.92), true)
			canvas.draw_string(font, cp, "✓化解!", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.42, 1.0, 0.62))


# ==============================================================================
# BEAT 3 PULSE PREVIEW, LIVE HOVER PREVIEW & TUTORIAL GUIDES
# ==============================================================================

func _draw_pulse_preview_arrows(canvas: CanvasItem, frame: EWPresentationFrame, font: Font) -> void:
	var st := frame.state
	var next_st := frame.pulse_preview_state
	if next_st == null:
		return
	for ev in frame.pulse_preview_events:
		var et: String = String(ev.get("type", ""))
		match et:
			"FLOW":
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				if st.in_bounds(fp) and st.in_bounds(tp):
					_draw_arrow(canvas, frame.tile_center(fp), frame.tile_center(tp), Color(0.28, 0.80, 1.0, 0.92), 3.0)
			"AIR_MOVE":
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				if st.in_bounds(fp) and st.in_bounds(tp):
					_draw_arrow(canvas, frame.tile_center(fp), frame.tile_center(tp), Color(0.82, 0.96, 1.0, 0.88), 2.4)
			"FIRE_SPREAD":
				var p: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if st.in_bounds(p):
					var r := frame.tile_rect(p).grow(-4.0)
					canvas.draw_rect(r, Color(1.0, 0.45, 0.12, 0.34), true)
					canvas.draw_rect(r, Color(1.0, 0.64, 0.22, 0.95), false, 2.2)
					canvas.draw_string(font, r.position + Vector2(4, 14), "延燒!", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.88, 0.4))
			"TERRAIN_BREAK":
				var p: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if st.in_bounds(p):
					var r := frame.tile_rect(p).grow(-3.0)
					canvas.draw_rect(r, Color(0.95, 0.22, 0.22, 0.36), true)
					canvas.draw_rect(r, Color(1.0, 0.42, 0.25, 0.96), false, 2.4)
					canvas.draw_string(font, r.position + Vector2(4, 14), "坍塌!", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.88, 0.72))

	for bid in st.bodies.keys():
		var old_b: EWState.BodyEntity = st.bodies[bid]
		if not next_st.bodies.has(bid):
			var pos := frame.tile_rect(old_b.pos).position + Vector2(4, 34)
			canvas.draw_rect(Rect2(pos - Vector2(2, 10), Vector2(frame.tile_size - 8, 13)), Color(0.78, 0.20, 0.08, 0.92), true)
			canvas.draw_string(font, pos, "脈搏致死!", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.95, 0.7))
		else:
			var new_b: EWState.BodyEntity = next_st.bodies[bid]
			if new_b.hp < old_b.hp:
				var pos := frame.tile_rect(old_b.pos).position + Vector2(4, 34)
				canvas.draw_rect(Rect2(pos - Vector2(2, 10), Vector2(44, 13)), Color(0.20, 0.11, 0.06, 0.90), true)
				canvas.draw_string(font, pos, "脈搏-%d" % (old_b.hp - new_b.hp), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.74, 0.36))


func _draw_live_preview(canvas: CanvasItem, frame: EWPresentationFrame, font: Font) -> void:
	var st := frame.state
	var next_st := frame.preview_state
	var ts := frame.tile_size
	for ev in frame.preview_events:
		var et: String = String(ev.get("type", ""))
		match et:
			"MOVE":
				var path: Array = ev.get("path", [])
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				if path.size() > 1 and st.in_bounds(fp):
					var pts := PackedVector2Array([frame.tile_center(fp)])
					for step_p in path:
						if step_p is Vector2i:
							pts.append(frame.tile_center(step_p as Vector2i))
					canvas.draw_polyline(pts, Color(0.45, 0.92, 1.0, 0.92), 3.0, true)
					canvas.draw_circle(pts[pts.size() - 1], 6.5, Color(0.45, 0.94, 1.0, 0.95))
				else:
					var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
					if st.in_bounds(fp) and st.in_bounds(tp) and fp != tp:
						var is_shift := frame.preview_cmd_type == "FLUX_SHIFT"
						var col := Color(1.0, 0.88, 0.34, 0.95) if is_shift else Color(0.45, 0.92, 1.0, 0.92)
						_draw_arrow(canvas, frame.tile_center(fp), frame.tile_center(tp), col, 3.2)
			"PUSH", "MAGNET_SNAP":
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				if st.in_bounds(fp) and st.in_bounds(tp) and fp != tp:
					var col := Color(0.45, 0.95, 1.0, 0.94) if et == "MAGNET_SNAP" else Color(1.0, 0.92, 0.35, 0.94)
					_draw_arrow(canvas, frame.tile_center(fp), frame.tile_center(tp), col, 3.4)
					canvas.draw_circle(frame.tile_center(tp), 6.5, col)
			"SHARD_WAVE":
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				if st.in_bounds(fp) and st.in_bounds(tp):
					_draw_arrow(canvas, frame.tile_center(fp), frame.tile_center(tp), Color(0.68, 0.98, 1.0, 0.96), 3.6)
			"AIR_MOVE":
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				if st.in_bounds(fp) and st.in_bounds(tp):
					_draw_arrow(canvas, frame.tile_center(fp), frame.tile_center(tp), Color(0.76, 0.96, 1.0, 0.90), 2.8)
			"SURFACE":
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				var sp: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if st.in_bounds(fp) and st.in_bounds(tp):
					_draw_arrow(canvas, frame.tile_center(fp), frame.tile_center(tp), Color(0.32, 0.80, 1.0, 0.92), 2.8)
				elif st.in_bounds(sp):
					var sr := frame.tile_rect(sp).grow(-5.0)
					var is_oil := String(ev.get("substance", "")) == "OIL"
					var scol := Color(0.95, 0.65, 0.25, 0.90) if is_oil else Color(0.35, 0.84, 1.0, 0.90)
					canvas.draw_rect(sr, Color(scol.r, scol.g, scol.b, 0.24), true)
					canvas.draw_rect(sr, scol, false, 1.9)
			"TERRAIN_BREAK":
				var tp: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if st.in_bounds(tp):
					canvas.draw_rect(frame.tile_rect(tp).grow(-3.0), Color(1.0, 0.35, 0.25, 0.34), true)
					canvas.draw_rect(frame.tile_rect(tp).grow(-3.0), Color(1.0, 0.54, 0.30, 0.96), false, 2.2)
			"FLASHOVER":
				for t in ev.get("tiles", []):
					if t is Vector2i:
						var tr := frame.tile_rect(t as Vector2i).grow(-3)
						canvas.draw_rect(tr, Color(1.0, 0.45, 0.12, 0.30), true)
						canvas.draw_rect(tr, Color(1.0, 0.68, 0.20, 0.94), false, 2.1)
			"OVERLOAD", "SPARK_CHARGE":
				var col := Color(1.0, 0.92, 0.28, 0.94) if et == "OVERLOAD" else Color(0.48, 0.90, 1.0, 0.86)
				for t in ev.get("tiles", []):
					if t is Vector2i:
						canvas.draw_rect(frame.tile_rect(t as Vector2i).grow(-3), Color(col.r, col.g, col.b, 0.22), true)
				var edges: Array = ev.get("edges", [])
				if not edges.is_empty():
					for pair: Array in edges:
						if pair.size() == 2:
							canvas.draw_line(frame.tile_center(pair[0] as Vector2i), frame.tile_center(pair[1] as Vector2i), col, 2.4, true)
				else:
					var org: Vector2i = ev.get("pos", Vector2i(-1, -1))
					for t in ev.get("tiles", []):
						if t is Vector2i and (t as Vector2i) != org:
							canvas.draw_line(frame.tile_center(org), frame.tile_center(t as Vector2i), col, 2.2, true)

	for bid in st.bodies.keys():
		var old_b: EWState.BodyEntity = st.bodies[bid]
		if not next_st.bodies.has(bid):
			var pos := frame.tile_rect(old_b.pos).position + Vector2(4, -3)
			canvas.draw_rect(Rect2(pos - Vector2(2, 12), Vector2(ts - 4, 15)), Color(0.76, 0.10, 0.16, 0.95), true)
			canvas.draw_string(font, pos, "☠ 擊殺!", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.96, 0.72))
		else:
			var new_b: EWState.BodyEntity = next_st.bodies[bid]
			var parts: PackedStringArray = []
			if new_b.hp < old_b.hp: parts.append("-%dHP" % (old_b.hp - new_b.hp))
			if new_b.armor < old_b.armor: parts.append("甲-%d" % (old_b.armor - new_b.armor))
			if new_b.stunned and not old_b.stunned: parts.append("麻痺!")
			if new_b.staggered and not old_b.staggered: parts.append("破招!")
			if new_b.frozen and not old_b.frozen: parts.append("冰雕!")
			if new_b.rooted and not old_b.rooted: parts.append("定身!")
			if new_b.brittle_rounds > old_b.brittle_rounds: parts.append("易碎")
			if EWState.is_magnetized(new_b) and not EWState.is_magnetized(old_b): parts.append("磁化")
			if not parts.is_empty():
				var txt := " ".join(parts)
				var t_sz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
				var pos := frame.tile_rect(new_b.pos).position + Vector2(2, -3)
				var pw := maxf(t_sz.x + 8.0, 40.0)
				canvas.draw_rect(Rect2(pos - Vector2(2, 12), Vector2(pw, 15)), Color(0.06, 0.08, 0.14, 0.95), true)
				var border_c := Color(1.0, 0.42, 0.45) if old_b.faction == EWTypes.Faction.HERO else Color(1.0, 0.86, 0.30)
				canvas.draw_rect(Rect2(pos - Vector2(2, 12), Vector2(pw, 15)), border_c, false, 1.3)
				var txt_c := Color(1.0, 0.94, 0.46) if old_b.faction != EWTypes.Faction.HERO else Color(1.0, 0.72, 0.74)
				canvas.draw_string(font, pos + Vector2(1, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, txt_c)

	if frame.secondary_pulse_valid and frame.secondary_pulse_state != null:
		var post_p := frame.secondary_pulse_state
		for bid in next_st.bodies.keys():
			var b2: EWState.BodyEntity = next_st.bodies[bid]
			if not post_p.bodies.has(bid):
				var pp := frame.tile_rect(b2.pos).position + Vector2(4, ts - 2)
				var is_ally := b2.faction == EWTypes.Faction.HERO or b2.is_objective
				var bg := Color(0.75, 0.14, 0.14, 0.90) if is_ally else Color(0.45, 0.22, 0.04, 0.90)
				canvas.draw_rect(Rect2(pp - Vector2(2, 10), Vector2(56, 12)), bg, true)
				canvas.draw_string(font, pp, "⚠脈搏亡" if is_ally else "🔥脈搏斬", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.92, 0.62))
			elif (b2.faction == EWTypes.Faction.HERO or b2.is_objective) and (post_p.bodies[bid] as EWState.BodyEntity).hp < b2.hp:
				var diff: int = b2.hp - (post_p.bodies[bid] as EWState.BodyEntity).hp
				var pp := frame.tile_rect(b2.pos).position + Vector2(4, ts - 2)
				canvas.draw_rect(Rect2(pp - Vector2(2, 10), Vector2(52, 12)), Color(0.55, 0.12, 0.12, 0.90), true)
				canvas.draw_string(font, pp, "⚠脈搏-%d" % diff, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.78, 0.76))


func _draw_tutorial_guides(canvas: CanvasItem, frame: EWPresentationFrame, font: Font) -> void:
	var st := frame.state
	if frame.tutorial_focus_tiles.is_empty() and not st.in_bounds(frame.tutorial_arrow_from):
		return
	var pulse := 0.5 + 0.5 * sin(frame.anim_time * 5.2)
	var gold := Color(1.0, 0.88, 0.28, 0.85 + 0.15 * pulse)
	if st.in_bounds(frame.tutorial_arrow_from) and st.in_bounds(frame.tutorial_arrow_to) and frame.tutorial_arrow_from != frame.tutorial_arrow_to:
		var p_from := frame.tile_center(frame.tutorial_arrow_from)
		var p_to := frame.tile_center(frame.tutorial_arrow_to)
		var dv := (p_to - p_from).normalized()
		_draw_arrow(canvas, p_from + dv * 12.0, p_to - dv * 10.0, Color(1.0, 0.9, 0.32, 0.55 + 0.35 * pulse), 4.5)
		canvas.draw_circle(p_from.lerp(p_to, fmod(frame.anim_time * 1.4, 1.0)), 4.5, Color(1.0, 0.96, 0.65, 0.92))
	for p in frame.tutorial_focus_tiles:
		if not st.in_bounds(p):
			continue
		var r := frame.tile_rect(p)
		canvas.draw_rect(r.grow(-2.0), Color(1.0, 0.86, 0.24, 0.14 + 0.12 * pulse), true)
		canvas.draw_rect(r.grow(-2.0), gold, false, 3.0)
		canvas.draw_rect(r.grow(1.5 + pulse * 4.5), Color(1.0, 0.88, 0.30, 0.52 * (1.0 - pulse * 0.55)), false, 2.0)
	if frame.tutorial_focus_label != "" and not frame.tutorial_focus_tiles.is_empty():
		var first_p := frame.tutorial_focus_tiles[0]
		if st.in_bounds(first_p):
			var r0 := frame.tile_rect(first_p)
			var txt := "✦ " + frame.tutorial_focus_label
			var t_sz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			var pill_w := maxf(84.0, t_sz.x + 16.0)
			var pill_h := 22.0
			var px := clampf(r0.position.x + (r0.size.x - pill_w) * 0.5, 4.0, maxf(4.0, frame.view_size.x - pill_w - 4.0))
			var py := r0.position.y - pill_h - 6.0 - pulse * 3.0
			if py < 4.0:
				py = r0.end.y + 6.0 + pulse * 3.0
			var pill_r := Rect2(Vector2(px, py), Vector2(pill_w, pill_h))
			canvas.draw_rect(pill_r, Color(0.06, 0.08, 0.13, 0.96), true)
			canvas.draw_rect(pill_r, gold, false, 1.8)
			canvas.draw_string(font, Vector2(px + 8.0, py + 15.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.94, 0.52))


# ==============================================================================
# VECTOR PRIMITIVES
# ==============================================================================

func _draw_corner_brackets(canvas: CanvasItem, r: Rect2, col: Color, length: float) -> void:
	var l := minf(length, minf(r.size.x, r.size.y) * 0.4)
	canvas.draw_line(r.position, r.position + Vector2(l, 0), col, 2.0)
	canvas.draw_line(r.position, r.position + Vector2(0, l), col, 2.0)
	canvas.draw_line(Vector2(r.end.x, r.position.y), Vector2(r.end.x - l, r.position.y), col, 2.0)
	canvas.draw_line(Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.position.y + l), col, 2.0)
	canvas.draw_line(Vector2(r.position.x, r.end.y), Vector2(r.position.x + l, r.end.y), col, 2.0)
	canvas.draw_line(Vector2(r.position.x, r.end.y), Vector2(r.position.x, r.end.y - l), col, 2.0)
	canvas.draw_line(r.end, r.end - Vector2(l, 0), col, 2.0)
	canvas.draw_line(r.end, r.end - Vector2(0, l), col, 2.0)


func _draw_parabolic_arc(canvas: CanvasItem, from_px: Vector2, to_px: Vector2, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	var mid := (from_px + to_px) * 0.5 + Vector2(0, -minf(46.0, from_px.distance_to(to_px) * 0.30))
	for i in range(13):
		var t := float(i) / 12.0
		var u := 1.0 - t
		pts.append(u * u * from_px + 2.0 * u * t * mid + t * t * to_px)
	canvas.draw_polyline(pts, col, width, true)
	canvas.draw_circle(to_px, 4.5, col)


func _draw_polygon_circle(canvas: CanvasItem, center: Vector2, radius: float, sides: int, fill: Color, border: Color, bw: float) -> void:
	var pts := PackedVector2Array()
	for i in range(sides):
		var ang := (TAU * float(i) / float(sides)) - PI * 0.5
		pts.append(center + Vector2(cos(ang), sin(ang)) * radius)
	canvas.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	canvas.draw_polyline(pts, border, bw, true)


func _draw_arrow(canvas: CanvasItem, from_px: Vector2, to_px: Vector2, col: Color, width: float) -> void:
	if from_px.distance_to(to_px) < 4.0:
		return
	var dir := (to_px - from_px).normalized()
	var end_p := to_px - dir * 10.0
	canvas.draw_line(from_px, end_p, col, width, true)
	var perp := Vector2(-dir.y, dir.x)
	canvas.draw_colored_polygon(PackedVector2Array([
		to_px - dir * 3.0,
		end_p - dir * 6.0 + perp * 6.5,
		end_p - dir * 6.0 - perp * 6.5,
	]), col)


func _draw_pips(canvas: CanvasItem, origin: Vector2, current: int, maximum: int, col: Color) -> void:
	for i in range(maximum):
		var r := Rect2(origin + Vector2(float(i) * 9.0, 0), Vector2(6, 4))
		canvas.draw_rect(r, col if i < current else Color(0.15, 0.17, 0.22), true)
