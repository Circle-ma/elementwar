class_name BoardView
extends Control

## ELEMENT WARS v5 - Vector 2D Tactical Board Renderer & Drag-to-Aim Controller
## Draws 3D elevation bevels, symmetric Water/Oil layers, Spawn Portals, Cardinal Sniper Rays,
## Boss Vent Eruptions, Overwatch TTL runes, Drag-to-Aim arrows, Smooth motion offsets & Flashover rings.

signal tile_hovered(coord: Vector2i)
signal tile_clicked(coord: Vector2i, button_index: int)
signal tile_drag_painted(coord: Vector2i, button_index: int)
signal tile_drag_aimed(coord: Vector2i, dir: int)
signal tile_drag_released(coord: Vector2i, dir: int)

var state: EWState = null
var preview_result: Dictionary = {}
var preview_cmd: Dictionary = {}
var pulse_preview_result: Dictionary = {}
var show_pulse_preview: bool = false
var sandbox_edit_mode: bool = false
var sandbox_brush_label: String = ""

var selected_hero_id: String = ""
var hovered_tile: Vector2i = Vector2i(-1, -1)
var reachable_tiles: Dictionary = {}
var valid_targets: Array[Vector2i] = []
var active_mode: String = "IDLE" # IDLE, MOVE, FLUX_SHIFT, SKILL, OVERWATCH, REWRITE_LAW
var active_skill_id: String = ""

# Drag-to-Aim state
var drag_aim_enabled: bool = false
var hovered_aim_dir: int = EWTypes.Dir.E
var drag_origin: Vector2i = Vector2i(-1, -1)
var drag_start_px: Vector2 = Vector2.ZERO
var drag_aimed_dir: int = EWTypes.Dir.NONE

# Tutorial spotlight beacons & directional arrow
var tutorial_focus_tiles: Array[Vector2i] = []
var tutorial_focus_label: String = ""
var tutorial_arrow_from: Vector2i = Vector2i(-1, -1)
var tutorial_arrow_to: Vector2i = Vector2i(-1, -1)

var ui_font: Font = null
var anim_time: float = 0.0
var shake_enabled: bool = true
var shake_timer: float = 0.0
var shake_strength: float = 0.0

# Smooth displacement interpolation & vector FX
var visual_offsets: Dictionary = {} # body_id -> { "offset": Vector2, "delay": float }
var floaters: Array[Dictionary] = []
var fx_bolts: Array[Dictionary] = []
var fx_rings: Array[Dictionary] = []

var board_origin: Vector2 = Vector2.ZERO
var tile_size: float = 72.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	set_process(true)


func _process(delta: float) -> void:
	anim_time += delta
	if shake_timer > 0.0:
		shake_timer = maxf(0.0, shake_timer - delta)

	# Decay body displacement offsets smoothly (respecting per-step visual cadence delay)
	var vkeys := visual_offsets.keys()
	for bid in vkeys:
		var raw_v: Variant = visual_offsets[bid]
		if raw_v is Dictionary:
			var vd: Dictionary = raw_v
			var dly: float = float(vd.get("delay", 0.0))
			if dly > 0.0:
				vd["delay"] = maxf(0.0, dly - delta)
				continue
			var off: Vector2 = vd.get("offset", Vector2.ZERO)
			off = off.lerp(Vector2.ZERO, clampf(delta * 16.0, 0.0, 1.0))
			if off.length() < 0.8:
				visual_offsets.erase(bid)
			else:
				vd["offset"] = off
		elif raw_v is Vector2:
			var off2: Vector2 = raw_v
			off2 = off2.lerp(Vector2.ZERO, clampf(delta * 16.0, 0.0, 1.0))
			if off2.length() < 0.8:
				visual_offsets.erase(bid)
			else:
				visual_offsets[bid] = off2

	for i in range(floaters.size() - 1, -1, -1):
		if float(floaters[i].get("delay", 0.0)) > 0.0:
			floaters[i]["delay"] = maxf(0.0, float(floaters[i]["delay"]) - delta)
			continue
		floaters[i]["life"] -= delta
		floaters[i]["pos_px"] += Vector2(0, -28.0 * delta)
		if floaters[i]["life"] <= 0.0:
			floaters.remove_at(i)

	for i in range(fx_bolts.size() - 1, -1, -1):
		if float(fx_bolts[i].get("delay", 0.0)) > 0.0:
			fx_bolts[i]["delay"] = maxf(0.0, float(fx_bolts[i]["delay"]) - delta)
			continue
		fx_bolts[i]["life"] -= delta
		if fx_bolts[i]["life"] <= 0.0:
			fx_bolts.remove_at(i)

	for i in range(fx_rings.size() - 1, -1, -1):
		if float(fx_rings[i].get("delay", 0.0)) > 0.0:
			fx_rings[i]["delay"] = maxf(0.0, float(fx_rings[i]["delay"]) - delta)
			continue
		fx_rings[i]["life"] -= delta
		if fx_rings[i]["life"] <= 0.0:
			fx_rings.remove_at(i)

	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if state == null:
		return
	if event is InputEventMouseMotion:
		var coord := _pixel_to_tile(event.position)
		if drag_origin != Vector2i(-1, -1):
			var delta_px: Vector2 = event.position - drag_start_px
			if delta_px.length() >= 14.0:
				var d := EWTypes.Dir.E if absf(delta_px.x) >= absf(delta_px.y) and delta_px.x > 0 else (
					EWTypes.Dir.W if absf(delta_px.x) >= absf(delta_px.y) else (
						EWTypes.Dir.S if delta_px.y > 0 else EWTypes.Dir.N
					)
				)
				if d != drag_aimed_dir:
					drag_aimed_dir = d
					tile_drag_aimed.emit(drag_origin, d)
			return
		if coord != hovered_tile:
			hovered_tile = coord
			tile_hovered.emit(coord)
			if sandbox_edit_mode and state.in_bounds(coord):
				if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
					tile_drag_painted.emit(coord, MOUSE_BUTTON_LEFT)
				elif event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
					tile_drag_painted.emit(coord, MOUSE_BUTTON_RIGHT)
	elif event is InputEventMouseButton:
		var coord := _pixel_to_tile(event.position)
		if event.pressed:
			if not sandbox_edit_mode and drag_aim_enabled and event.button_index == MOUSE_BUTTON_LEFT and valid_targets.has(coord):
				drag_origin = coord
				drag_start_px = event.position
				drag_aimed_dir = EWTypes.Dir.NONE
				return
			if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
				tile_clicked.emit(coord, event.button_index)
		else:
			if drag_origin != Vector2i(-1, -1) and event.button_index == MOUSE_BUTTON_LEFT:
				var rel_origin := drag_origin
				var rel_dir := drag_aimed_dir
				drag_origin = Vector2i(-1, -1)
				drag_aimed_dir = EWTypes.Dir.NONE
				tile_drag_released.emit(rel_origin, rel_dir)


func trigger_shake(strength: float = 6.0, duration: float = 0.22) -> void:
	if not shake_enabled:
		return
	shake_strength = maxf(shake_strength, strength)
	shake_timer = maxf(shake_timer, duration)


func spawn_event_fx(events: Array) -> void:
	if state == null:
		return
	var cascade_delay := 0.0
	var enemy_acts_seen := 0
	for ev in events:
		var et: String = ev.get("type", "")
		match et:
			"ENEMY_ACT":
				if enemy_acts_seen > 0:
					cascade_delay = minf(0.95, cascade_delay + 0.18)
				enemy_acts_seen += 1
				var ep: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if state.in_bounds(ep):
					_add_ring(ep, Color(1.0, 0.36, 0.36), tile_size * 0.72, 0.32, cascade_delay)
			"MOVE", "PUSH", "MAGNET_SNAP":
				var bid: String = String(ev.get("body_id", ""))
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				if bid != "" and state.in_bounds(fp) and state.in_bounds(tp) and fp != tp:
					var seg_off := _tile_center(fp) - _tile_center(tp)
					if visual_offsets.has(bid) and visual_offsets[bid] is Dictionary:
						visual_offsets[bid]["offset"] = (visual_offsets[bid]["offset"] as Vector2) + seg_off
					else:
						visual_offsets[bid] = {"offset": seg_off, "delay": cascade_delay}
				if et == "MAGNET_SNAP":
					_add_bolt(fp, tp, Color(0.42, 0.85, 1.0), 4.0, 0.55, cascade_delay)
					_add_floater(tp, "磁極相吸!", Color(0.55, 0.92, 1.0), cascade_delay)
					trigger_shake(9.0, 0.28)
					cascade_delay = minf(0.95, cascade_delay + 0.09)
			"DAMAGE":
				var p: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if state.in_bounds(p):
					var col := Color(1.0, 0.9, 0.25) if ev.get("pierce", false) else Color(1.0, 0.42, 0.36)
					_add_floater(p, ev.get("text", ""), col, cascade_delay)
			"OVERLOAD":
				var tiles: Array = ev.get("tiles", [])
				var org: Vector2i = ev.get("pos", Vector2i(-1, -1))
				for t in tiles:
					if t is Vector2i and t != org:
						_add_bolt(org, t, Color(1.0, 0.92, 0.3), 3.5, 0.55, cascade_delay)
				_add_ring(org, Color(1.0, 0.92, 0.3), tile_size * 1.4, 0.45, cascade_delay)
				_add_floater(org, "⚡ 過載震爆!", Color(1.0, 0.94, 0.35), cascade_delay)
				trigger_shake(8.0, 0.26)
				cascade_delay = minf(0.54, cascade_delay + 0.10)
			"FLASHOVER":
				var tiles: Array = ev.get("tiles", [])
				var org: Vector2i = ev.get("pos", Vector2i(-1, -1))
				for t in tiles:
					if t is Vector2i:
						_add_ring(t, Color(1.0, 0.48, 0.14), tile_size * 1.2, 0.48, cascade_delay)
				_add_floater(org, "💥 炭煙閃爆!", Color(1.0, 0.62, 0.22), cascade_delay)
				trigger_shake(9.5, 0.30)
				cascade_delay = minf(0.54, cascade_delay + 0.10)
			"SPARK_CHARGE":
				var tiles: Array = ev.get("tiles", [])
				var org: Vector2i = ev.get("pos", Vector2i(-1, -1))
				for t in tiles:
					if t is Vector2i and t != org:
						_add_bolt(org, t, Color(0.45, 0.88, 1.0), 2.2, 0.38, cascade_delay)
			"SHARD_WAVE":
				_add_bolt(ev.get("from", Vector2i.ZERO), ev.get("to", Vector2i.ZERO), Color(0.68, 0.95, 1.0), 4.0, 0.48, cascade_delay)
				_add_floater(ev.get("to", Vector2i.ZERO), "冰晶飛濺!", Color(0.7, 0.96, 1.0), cascade_delay)
				trigger_shake(6.0, 0.2)
				cascade_delay = minf(0.54, cascade_delay + 0.09)
			"BRITTLE_BURST":
				_add_ring(ev.get("pos", Vector2i.ZERO), Color(1.0, 0.48, 0.72), tile_size * 0.9, 0.36, cascade_delay)
				_add_floater(ev.get("pos", Vector2i.ZERO), "碎甲爆發!", Color(1.0, 0.48, 0.72), cascade_delay)
				trigger_shake(7.0, 0.22)
				cascade_delay = minf(0.54, cascade_delay + 0.09)
			"DROP_SLAM":
				_add_ring(ev.get("pos", Vector2i.ZERO), Color(0.95, 0.72, 0.35), tile_size * 0.9, 0.36, cascade_delay)
				_add_floater(ev.get("pos", Vector2i.ZERO), "高台墜撞!", Color(0.98, 0.78, 0.38), cascade_delay)
				trigger_shake(6.5, 0.22)
				cascade_delay = minf(0.54, cascade_delay + 0.08)
			"PIT_KILL":
				_add_floater(ev.get("pos", Vector2i.ZERO), "墜淵秒殺!", Color(1.0, 0.32, 0.38), cascade_delay)
				trigger_shake(7.0, 0.22)
				cascade_delay = minf(0.54, cascade_delay + 0.09)
			"OVERWATCH_TRIGGER":
				_add_ring(ev.get("pos", Vector2i.ZERO), Color(1.0, 0.88, 0.35), tile_size * 1.1, 0.45, cascade_delay)
				_add_floater(ev.get("pos", Vector2i.ZERO), ev.get("text", "延時觸發!"), Color(1.0, 0.92, 0.42), cascade_delay)
				trigger_shake(6.0, 0.2)
				cascade_delay = minf(0.54, cascade_delay + 0.09)
			"SPAWN_BLOCK", "SPAWN", "SPAWN_TELEGRAPH":
				var sp_p: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if state.in_bounds(sp_p):
					var scol := Color(1.0, 0.86, 0.32) if et == "SPAWN_BLOCK" else Color(0.95, 0.32, 0.58)
					_add_ring(sp_p, scol, tile_size * 1.05, 0.45, cascade_delay)
					_add_floater(sp_p, String(ev.get("text", "")), scol, cascade_delay)
					if et == "SPAWN_BLOCK":
						trigger_shake(5.5, 0.18)
						cascade_delay = minf(0.54, cascade_delay + 0.08)
			"PHASE_SHIFT", "STATUS", "FIRE_SPREAD", "FLUX_GAIN", "INTENT_CANCEL", "OVERWATCH_SET", "LAW_REWRITE":
				var p: Vector2i = ev.get("pos", Vector2i(-1, -1))
				var txt: String = ev.get("text", "")
				if txt != "" and state.in_bounds(p):
					var col := Color(0.95, 0.82, 0.4) if et == "FLUX_GAIN" else Color(0.82, 0.94, 1.0)
					_add_floater(p, txt, col, cascade_delay)


func _add_floater(coord: Vector2i, text: String, col: Color, delay: float = 0.0) -> void:
	var jitter := Vector2(randf_range(-10, 10), randf_range(-14, -4))
	floaters.append({
		"pos_px": _tile_center(coord) + jitter,
		"text": text,
		"color": col,
		"delay": delay,
		"life": 1.15,
		"max_life": 1.15,
	})


func _add_bolt(from_c: Vector2i, to_c: Vector2i, col: Color, w: float, dur: float, delay: float = 0.0) -> void:
	fx_bolts.append({
		"from_px": _tile_center(from_c),
		"to_px": _tile_center(to_c),
		"color": col,
		"width": w,
		"delay": delay,
		"life": dur,
		"max_life": dur,
	})


func _add_ring(coord: Vector2i, col: Color, max_r: float, dur: float, delay: float = 0.0) -> void:
	fx_rings.append({
		"center_px": _tile_center(coord),
		"color": col,
		"max_r": max_r,
		"delay": delay,
		"life": dur,
		"max_life": dur,
	})


func _compute_layout() -> void:
	if state == null:
		return
	var pad := clampf(minf(size.x, size.y) * 0.045, 22.0, 36.0)
	var avail_w := maxf(120.0, size.x - pad * 2.0)
	var avail_h := maxf(120.0, size.y - pad * 2.0)
	var raw_tile := floorf(minf(avail_w / float(state.width), avail_h / float(state.height)))
	tile_size = clampf(raw_tile, 28.0, 120.0)
	var total_w := tile_size * float(state.width)
	var total_h := tile_size * float(state.height)
	board_origin = Vector2(floorf((size.x - total_w) * 0.5), floorf((size.y - total_h) * 0.5))
	if shake_enabled and shake_timer > 0.0:
		var k := shake_timer / 0.25
		board_origin += Vector2(sin(anim_time * 68.0) * shake_strength * k, cos(anim_time * 57.0) * shake_strength * k)


func _tile_rect(c: Vector2i) -> Rect2:
	return Rect2(board_origin + Vector2(c.x * tile_size, c.y * tile_size), Vector2(tile_size, tile_size))


func _tile_center(c: Vector2i) -> Vector2:
	return board_origin + Vector2((c.x + 0.5) * tile_size, (c.y + 0.5) * tile_size)


func get_tile_global_rect(c: Vector2i) -> Rect2:
	_compute_layout()
	var local_r := _tile_rect(c)
	return Rect2(global_position + local_r.position, local_r.size)


func get_grid_geometry() -> Dictionary:
	_compute_layout()
	if state == null:
		return {"valid": false}
	var tiles: Dictionary = {}
	for y in range(state.height):
		for x in range(state.width):
			var gr := get_tile_global_rect(Vector2i(x, y))
			tiles["%d,%d" % [x, y]] = {
				"x": snappedf(gr.position.x, 0.1),
				"y": snappedf(gr.position.y, 0.1),
				"w": snappedf(gr.size.x, 0.1),
				"h": snappedf(gr.size.y, 0.1),
				"cx": snappedf(gr.position.x + gr.size.x * 0.5, 0.1),
				"cy": snappedf(gr.position.y + gr.size.y * 0.5, 0.1),
			}
	var b_pos := global_position + board_origin
	return {
		"valid": true,
		"width": state.width,
		"height": state.height,
		"tile_size": snappedf(tile_size, 0.1),
		"board_rect": {
			"x": snappedf(b_pos.x, 0.1),
			"y": snappedf(b_pos.y, 0.1),
			"w": snappedf(tile_size * float(state.width), 0.1),
			"h": snappedf(tile_size * float(state.height), 0.1),
		},
		"tiles": tiles,
	}


func _pixel_to_tile(px: Vector2) -> Vector2i:
	if state == null:
		return Vector2i(-1, -1)
	var local := px - board_origin
	if local.x < 0.0 or local.y < 0.0:
		return Vector2i(-1, -1)
	var cx := int(floorf(local.x / tile_size))
	var cy := int(floorf(local.y / tile_size))
	var coord := Vector2i(cx, cy)
	return coord if state.in_bounds(coord) else Vector2i(-1, -1)


func _get_font() -> Font:
	if ui_font != null:
		return ui_font
	return ThemeDB.fallback_font


# ==============================================================================
# MASTER DRAW PIPELINE
# ==============================================================================

func _draw() -> void:
	if state == null:
		return
	_compute_layout()

	var board_rect := Rect2(board_origin - Vector2(6, 6), Vector2(tile_size * state.width + 12, tile_size * state.height + 12))
	draw_rect(board_rect, Color(0.11, 0.13, 0.18), true)
	draw_rect(board_rect, Color(0.35, 0.88, 1.0) if sandbox_edit_mode else Color(0.32, 0.36, 0.46), false, 2.5 if sandbox_edit_mode else 2.0)

	var fnt := _get_font()
	for x in range(state.width):
		var tx := board_origin.x + (x + 0.5) * tile_size - 4
		draw_string(fnt, Vector2(tx, board_origin.y - 10), str(x), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.55, 0.62, 0.72))
	for y in range(state.height):
		var ty := board_origin.y + (y + 0.5) * tile_size + 4
		draw_string(fnt, Vector2(board_origin.x - 18, ty), str(y), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.55, 0.62, 0.72))

	# Pass 1: Terrain, Surfaces, Spawn Portals & Overwatch Runes
	for y in range(state.height):
		for x in range(state.width):
			var p := Vector2i(x, y)
			_draw_terrain(p, state.cell_at(p))
			_draw_surface(p, state.cell_at(p))
			if state.overwatch_traps.has(p):
				_draw_overwatch_rune(p, state.overwatch_traps[p])
	_draw_spawn_portals()

	# Pass 2: Tactical Highlights
	_draw_tactical_highlights()

	# Pass 3: Enemy Telegraphs
	_draw_enemy_intents()

	# Pass 4: Bodies (with smooth visual displacement offsets)
	for y in range(state.height):
		for x in range(state.width):
			var p := Vector2i(x, y)
			var b := state.body_at(p)
			if b != null:
				_draw_body(p, b)

	# Pass 5: Air Clouds & Wind Streams
	for y in range(state.height):
		for x in range(state.width):
			var p := Vector2i(x, y)
			if state.cell_at(p).air != null:
				_draw_air(p, state.cell_at(p).air)
	_draw_wind_streams()

	# Pass 6: Beat 3 Pulse Preview
	if show_pulse_preview:
		_draw_pulse_preview_arrows()

	# Pass 7: Live Deterministic Hover Preview
	if not preview_result.is_empty() and preview_result.get("valid", false):
		_draw_live_preview()

	# Pass 8: Hover Cursor & Drag-to-Aim Arrow
	if state.in_bounds(hovered_tile):
		var hr := _tile_rect(hovered_tile).grow(-1.5)
		draw_rect(hr, Color(0.45, 0.94, 1.0, 0.95) if sandbox_edit_mode else Color(1.0, 0.94, 0.68, 0.92), false, 2.5)
		if sandbox_edit_mode and sandbox_brush_label != "":
			var tag_pos := hr.position + Vector2(2, -5)
			var tw := maxf(54.0, sandbox_brush_label.length() * 11.5)
			draw_rect(Rect2(tag_pos - Vector2(2, 12), Vector2(tw, 15)), Color(0.06, 0.12, 0.18, 0.94), true)
			draw_rect(Rect2(tag_pos - Vector2(2, 12), Vector2(tw, 15)), Color(0.45, 0.92, 1.0), false, 1.0)
			draw_string(fnt, tag_pos, "✎" + sandbox_brush_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.85, 0.98, 1.0))

	if drag_origin != Vector2i(-1, -1) and drag_aimed_dir != EWTypes.Dir.NONE:
		var c0 := _tile_center(drag_origin)
		var dv := Vector2(EWTypes.dir_vec(drag_aimed_dir))
		_draw_arrow(c0, c0 + dv * tile_size * 0.78, Color(1.0, 0.92, 0.35, 0.96), 4.0)

	# Pass 8.5: Interactive Tutorial Spotlight & Directional Arrow
	_draw_tutorial_guides()

	# Pass 9: Transient FX Rings, Bolts & Floating Combat Text
	_draw_fx_overlays()


# ==============================================================================
# LAYER RENDERERS
# ==============================================================================

func _draw_terrain(p: Vector2i, c: EWState.Cell) -> void:
	var r := _tile_rect(p)
	var t := c.terrain
	var checker := ((p.x + p.y) % 2) == 0

	match t.kind:
		EWTypes.TerrainKind.PIT:
			draw_rect(r, Color(0.03, 0.035, 0.055), true)
			for i in range(4):
				var off := float(i) * (tile_size * 0.28)
				draw_line(r.position + Vector2(off, 4), r.position + Vector2(4, off), Color(0.11, 0.13, 0.2, 0.5), 1.2)
			draw_rect(r.grow(-2), Color(0.18, 0.22, 0.34, 0.45), false, 1.5)
			draw_string(_get_font(), r.position + Vector2(tile_size * 0.32, tile_size * 0.56), "深淵", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.32, 0.38, 0.52, 0.7))

		EWTypes.TerrainKind.WALL:
			draw_rect(r, Color(0.14, 0.16, 0.20), true)
			var top_r := Rect2(r.position + Vector2(3, 2), Vector2(tile_size - 6, tile_size - 10))
			var top_col := Color(0.34, 0.37, 0.44)
			if t.material == EWTypes.TerrainMaterial.WOOD:
				top_col = Color(0.45, 0.30, 0.18) if t.burning_fuel == 0 else Color(0.68, 0.28, 0.12)
			elif t.material == EWTypes.TerrainMaterial.METAL:
				top_col = Color(0.40, 0.48, 0.56)
			draw_rect(top_r, top_col, true)
			draw_rect(top_r, Color(0.58, 0.63, 0.72, 0.65), false, 1.5)
			if t.durability > 0:
				_draw_pips(r.position + Vector2(8, tile_size - 8), t.durability, 3, Color(0.9, 0.78, 0.45))

		EWTypes.TerrainKind.BRIDGE:
			draw_rect(r, Color(0.04, 0.05, 0.08), true)
			var br := r.grow(-4)
			var bcol := Color(0.42, 0.28, 0.15) if t.burning_fuel == 0 else Color(0.68, 0.30, 0.12)
			draw_rect(br, bcol, true)
			for i in range(1, 4):
				var yline := br.position.y + br.size.y * (float(i) / 4.0)
				draw_line(Vector2(br.position.x, yline), Vector2(br.end.x, yline), Color(0.22, 0.14, 0.08), 1.5)
			draw_rect(br, Color(0.62, 0.45, 0.26), false, 1.5)
			if t.durability > 0:
				_draw_pips(r.position + Vector2(8, r.size.y - 9), t.durability, 2, Color(0.95, 0.76, 0.36))

		EWTypes.TerrainKind.FLOOR:
			var base_col := Color(0.145, 0.165, 0.21) if checker else Color(0.13, 0.148, 0.19)
			if t.elevation >= 2:
				base_col = Color(0.24, 0.27, 0.34) if checker else Color(0.22, 0.25, 0.32)
			if t.material == EWTypes.TerrainMaterial.WOOD:
				base_col = Color(0.32, 0.23, 0.15) if t.burning_fuel == 0 else Color(0.62, 0.25, 0.10)
			elif t.material == EWTypes.TerrainMaterial.METAL:
				base_col = Color(0.25, 0.33, 0.42)
			draw_rect(r, base_col, true)
			if t.elevation >= 2:
				draw_rect(Rect2(r.position, Vector2(tile_size, 3)), Color(0.68, 0.78, 0.94, 0.72), true)
				draw_rect(Rect2(r.position + Vector2(0, tile_size - 7), Vector2(tile_size, 7)), Color(0.04, 0.05, 0.08, 0.85), true)
				draw_string(_get_font(), r.position + Vector2(4, 14), "▲2", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.84, 0.90, 1.0, 0.78))
			if t.material == EWTypes.TerrainMaterial.METAL:
				draw_string(_get_font(), r.position + Vector2(tile_size - 15, 13), "⚡", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.55, 0.88, 1.0, 0.75))
			draw_rect(r, Color(0.20, 0.23, 0.30, 0.7), false, 1.0)

	# Law Rewrite visual indicators
	if t.temp_conductive_rounds > 0:
		_draw_crackling_border(r.grow(-2), Color(0.45, 0.95, 1.0))
	if t.temp_brittle_rounds > 0:
		_draw_crackling_border(r.grow(-4), Color(1.0, 0.45, 0.82))

	if t.burning_fuel > 0:
		_draw_flame_fx(r)

	if t.is_water_source:
		var pulse := 0.5 + 0.5 * sin(anim_time * 3.2)
		draw_arc(r.get_center(), tile_size * (0.22 + 0.08 * pulse), 0, TAU, 20, Color(0.35, 0.85, 1.0, 0.7), 2.0)


func _draw_overwatch_rune(p: Vector2i, trap: Dictionary) -> void:
	var c := _tile_center(p)
	var verb := int(trap.get("verb", 0))
	var ttl := int(trap.get("ttl", 1))
	var pulse := 1.0 + 0.08 * sin(anim_time * 5.5)
	draw_arc(c, tile_size * 0.36 * pulse, 0, TAU, 24, Color(1.0, 0.86, 0.35, 0.88), 2.2)
	var ico: String = String(EWTypes.VERB_ICONS.get(verb, "✦"))
	draw_string(_get_font(), c + Vector2(-16, tile_size * 0.38), "延%s%d" % [ico, ttl], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.92, 0.45))


func _draw_spawn_portals() -> void:
	var fnt := _get_font()
	for sp in state.pending_spawns:
		if not state.in_bounds(sp.pos):
			continue
		var c := _tile_center(sp.pos)
		var r := _tile_rect(sp.pos)
		var pulse := 0.5 + 0.5 * sin(anim_time * 4.8 + float(sp.pos.x + sp.pos.y))
		var blocked := state.body_at(sp.pos) != null
		var col := Color(1.0, 0.84, 0.28) if blocked else Color(0.95, 0.26, 0.52)
		draw_circle(c, tile_size * (0.28 + 0.05 * pulse), Color(col.r, col.g, col.b, 0.20 + 0.12 * pulse))
		draw_arc(c, tile_size * (0.34 + 0.04 * pulse), 0, TAU, 24, Color(col.r, col.g, col.b, 0.88), 2.4)
		draw_arc(c, tile_size * 0.22, anim_time * 2.2, anim_time * 2.2 + PI * 1.35, 16, Color(1.0, 0.72, 0.86, 0.78), 1.8)
		var edef: Dictionary = EWTypes.ENEMIES.get(sp.archetype, {})
		var sc: String = String(edef.get("short_code", "敵"))
		if blocked:
			var bpos := r.position + Vector2(tile_size * 0.14, -2)
			draw_rect(Rect2(bpos - Vector2(2, 10), Vector2(tile_size * 0.72, 13)), Color(0.14, 0.10, 0.03, 0.92), true)
			draw_string(fnt, bpos, "🛡堵門", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.92, 0.50))
		else:
			var tag_pos := r.position + Vector2(4, 13)
			draw_rect(Rect2(tag_pos - Vector2(2, 10), Vector2(tile_size - 6, 13)), Color(0.10, 0.04, 0.09, 0.88), true)
			draw_string(fnt, tag_pos, "裂隙·%s" % sc, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.65, 0.82))


func _draw_surface(p: Vector2i, c: EWState.Cell) -> void:
	var s := c.surface
	if s == null:
		return
	var r := _tile_rect(p).grow(-3.0)
	var fnt := _get_font()
	var has_body := state.body_at(p) != null

	if s.substance == EWTypes.Substance.WATER:
		if s.phase == 0:
			var wcol := Color(0.12, 0.45, 0.78, 0.68)
			if s.blight == 1:
				wcol = Color(0.18, 0.56, 0.34, 0.74)
			draw_rect(r, wcol, true)
			var wave_off := sin(anim_time * 3.0 + float(p.x + p.y)) * 3.0
			var w1_a := r.position + Vector2(8, r.size.y * 0.35 + wave_off)
			var w1_b := r.position + Vector2(r.size.x - 10, r.size.y * 0.35 - wave_off)
			draw_line(w1_a, w1_b, Color(0.55, 0.86, 1.0, 0.5), 1.6)
			var w2_a := r.position + Vector2(12, r.size.y * 0.7 - wave_off)
			var w2_b := r.position + Vector2(r.size.x - 8, r.size.y * 0.7 + wave_off)
			draw_line(w2_a, w2_b, Color(0.55, 0.86, 1.0, 0.4), 1.4)
			if s.spark == 1:
				_draw_crackling_border(r, Color(1.0, 0.90, 0.25))
				if not has_body:
					draw_string(fnt, r.position + Vector2(4, r.size.y - 4), "⚡電水", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.95, 0.4))
			elif s.blight == 1 and not has_body:
				draw_string(fnt, r.position + Vector2(4, r.size.y - 4), "蝕水", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.65, 1.0, 0.45))

		elif s.phase == -1:
			draw_rect(r, Color(0.52, 0.84, 0.96, 0.72), true)
			draw_rect(r, Color(0.85, 0.97, 1.0, 0.9), false, 2.0)
			draw_line(r.position + Vector2(6, 8), r.position + Vector2(r.size.x * 0.55, r.size.y * 0.48), Color(1, 1, 1, 0.65), 1.5)
			draw_line(r.position + Vector2(r.size.x * 0.55, r.size.y * 0.48), r.position + Vector2(r.size.x - 7, r.size.y * 0.28), Color(1, 1, 1, 0.5), 1.2)
			draw_line(r.position + Vector2(r.size.x * 0.3, r.size.y - 8), r.position + Vector2(r.size.x * 0.55, r.size.y * 0.48), Color(1, 1, 1, 0.5), 1.2)
			if s.spark == 1:
				var glow := 0.7 + 0.3 * sin(anim_time * 5.0)
				draw_circle(r.get_center(), 10.0, Color(1.0, 0.84, 0.2, 0.45 * glow))
				if not has_body:
					draw_string(fnt, r.position + Vector2(4, r.size.y - 4), "封雷冰", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.96, 0.45))
			elif s.blight == 1:
				draw_circle(r.get_center(), 9.0, Color(0.45, 0.95, 0.35, 0.45))
				if not has_body:
					draw_string(fnt, r.position + Vector2(4, r.size.y - 4), "封蝕冰", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.7, 1.0, 0.5))
			elif not has_body:
				draw_string(fnt, r.position + Vector2(4, r.size.y - 4), "冰滑", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.1, 0.25, 0.38))

	else:
		if s.phase == 0:
			draw_rect(r, Color(0.24, 0.16, 0.10, 0.82), true)
			draw_rect(r, Color(0.68, 0.48, 0.24, 0.65), false, 1.5)
			draw_arc(r.get_center(), tile_size * 0.2, 0.3, 2.2, 10, Color(0.75, 0.62, 0.42, 0.45), 2.0)
			if not has_body:
				draw_string(fnt, r.position + Vector2(4, r.size.y - 4), "油滑", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.9, 0.72, 0.42))
		elif s.phase == -1:
			draw_rect(r, Color(0.46, 0.34, 0.16, 0.84), true)
			draw_rect(r, Color(0.78, 0.64, 0.32), false, 1.8)
			if not has_body:
				draw_string(fnt, r.position + Vector2(4, r.size.y - 4), "黏脂", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.88, 0.56))
		elif s.phase == 1:
			draw_rect(r, Color(0.78, 0.24, 0.08, 0.78), true)
			_draw_flame_fx(r)
			_draw_pips(r.position + Vector2(4, r.size.y - 8), s.fuel, maxi(2, EWState.get_effective_blaze_fuel(state)), Color(1.0, 0.86, 0.3))


func _draw_flame_fx(r: Rect2) -> void:
	var c := r.get_center()
	for i in range(3):
		var phase := anim_time * 7.5 + float(i) * 2.1
		var fx := c.x + (float(i - 1) * tile_size * 0.18)
		var fh := tile_size * (0.22 + 0.08 * sin(phase))
		var pts := PackedVector2Array([
			Vector2(fx - 7, r.end.y - 6),
			Vector2(fx + sin(phase * 1.3) * 3.0, r.end.y - 6 - fh),
			Vector2(fx + 7, r.end.y - 6),
		])
		draw_colored_polygon(pts, Color(1.0, 0.52 + 0.14 * float(i), 0.12, 0.88))


func _draw_crackling_border(r: Rect2, col: Color) -> void:
	var alpha := 0.65 + 0.35 * sin(anim_time * 10.0)
	draw_rect(r, Color(col.r, col.g, col.b, alpha), false, 2.5)


func _draw_body(p: Vector2i, b: EWState.BodyEntity) -> void:
	var v_off := Vector2.ZERO
	if visual_offsets.has(b.id):
		var raw_v: Variant = visual_offsets[b.id]
		if raw_v is Dictionary:
			v_off = raw_v.get("offset", Vector2.ZERO)
		elif raw_v is Vector2:
			v_off = raw_v
	var r := _tile_rect(p)
	r.position += v_off
	var center := r.get_center()
	var rad := tile_size * 0.33
	var fnt := _get_font()
	var traits := EWState.get_body_traits(b)
	var eff_coat := EWState.get_effective_coating(b)

	draw_circle(center + Vector2(0, 4), rad * 0.96, Color(0, 0, 0, 0.45))

	if b.id == selected_hero_id:
		var pulse := 1.0 + 0.08 * sin(anim_time * 6.0)
		draw_arc(center, rad * 1.24 * pulse, 0, TAU, 28, Color(0.98, 0.86, 0.42, 0.95), 3.0)

	# Single-slot Coating Halo (WET blue vs OILED amber!)
	if eff_coat == EWTypes.Coating.WET:
		draw_arc(center, rad * 1.08, 0, TAU, 20, Color(0.32, 0.72, 1.0, 0.85), 2.0)
	elif eff_coat == EWTypes.Coating.OILED:
		draw_arc(center, rad * 1.08, 0, TAU, 20, Color(0.92, 0.62, 0.22, 0.88), 2.2)

	if EWState.is_magnetized(b):
		var mp := 1.0 + 0.1 * sin(anim_time * 8.0)
		draw_arc(center, rad * 1.18 * mp, 0, TAU, 24, Color(0.38, 0.92, 1.0, 0.95), 2.5)

	if b.faction == EWTypes.Faction.HERO:
		var fill := Color(0.18, 0.42, 0.78)
		if b.archetype == "FROST_ALCHEMIST":
			fill = Color(0.15, 0.56, 0.68)
		elif b.archetype == "PYRO_GALE":
			fill = Color(0.76, 0.32, 0.16)
		if b.acted_this_turn:
			fill = fill.darkened(0.35)
		_draw_polygon_circle(center, rad, 6, fill, Color(0.95, 0.84, 0.52) if not b.acted_this_turn else Color(0.55, 0.58, 0.65), 2.5)
	elif b.faction == EWTypes.Faction.ENEMY:
		var is_boss := traits.has("UNSTOPPABLE")
		var fill := Color(0.68, 0.16, 0.22) if not is_boss else Color(0.52, 0.10, 0.36)
		var rim := Color(1.0, 0.78, 0.28) if is_boss else (Color(0.75, 0.82, 0.9) if traits.has("METALLIC") else Color(1.0, 0.45, 0.45))
		var er := rad * (1.14 if is_boss else 1.0)
		_draw_polygon_circle(center, er, 4 if not is_boss else 8, fill, rim, 3.0 if is_boss else 2.2)
	else:
		var fill := Color(0.42, 0.48, 0.56)
		var rim := Color(0.78, 0.84, 0.92)
		if b.is_objective:
			fill = Color(0.18, 0.76, 0.88)
			rim = Color(0.82, 0.98, 1.0)
		elif b.archetype == "OIL_BARREL":
			fill = Color(0.54, 0.26, 0.12)
			rim = Color(0.94, 0.62, 0.28)
		elif b.archetype == "ICE_BLOCK":
			fill = Color(0.58, 0.90, 1.0)
			rim = Color(1.0, 1.0, 1.0)
		var pr := Rect2(center - Vector2(rad * 0.8, rad * 0.8), Vector2(rad * 1.6, rad * 1.6))
		draw_rect(pr, fill, true)
		draw_rect(pr, rim, false, 2.2)

	if b.frozen:
		draw_rect(Rect2(center - Vector2(rad, rad), Vector2(rad * 2, rad * 2)), Color(0.58, 0.92, 1.0, 0.42), true)
		draw_rect(Rect2(center - Vector2(rad, rad), Vector2(rad * 2, rad * 2)), Color(0.9, 1.0, 1.0), false, 2.0)

	var font_sz := 18 if tile_size >= 62.0 else 15
	draw_string(fnt, center + Vector2(-font_sz * 0.5, font_sz * 0.36), b.short_code, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, Color.WHITE)

	var bar_w := tile_size - 12.0
	var bar_pos := r.position + Vector2(6, 4)
	draw_rect(Rect2(bar_pos, Vector2(bar_w, 6)), Color(0.06, 0.07, 0.10, 0.9), true)
	var hp_ratio := clampf(float(b.hp) / float(maxi(1, b.max_hp)), 0.0, 1.0)
	var hp_col := Color(0.32, 0.88, 0.52) if b.faction == EWTypes.Faction.HERO else (Color(0.35, 0.88, 0.96) if b.is_objective else Color(0.94, 0.30, 0.34))
	draw_rect(Rect2(bar_pos + Vector2(1, 1), Vector2((bar_w - 2.0) * hp_ratio, 4)), hp_col, true)

	var stat_str := "%d" % b.hp
	if b.armor > 0:
		stat_str += "甲%d" % b.armor
	var st_w := 14.0 if b.armor == 0 else 30.0
	draw_rect(Rect2(r.position + Vector2(4, 11), Vector2(st_w, 12)), Color(0.05, 0.06, 0.09, 0.78), true)
	draw_string(fnt, r.position + Vector2(6, 20), stat_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.95, 0.96, 1.0))

	var badges: PackedStringArray = []
	if b.stunned: badges.append("麻")
	if b.staggered: badges.append("踉")
	if b.frozen: badges.append("凍")
	if b.rooted: badges.append("鎖")
	if b.chilled_rounds > 0 and not b.frozen: badges.append("寒")
	if b.brittle_rounds > 0: badges.append("脆")
	if b.temp_metallic_rounds > 0: badges.append("金")
	if EWState.is_magnetized(b): badges.append("磁")
	elif b.spark == 1: badges.append("電")
	if b.blight > 0: badges.append("蝕%d" % b.blight)
	if b.burning_rounds > 0: badges.append("燃")
	if eff_coat == EWTypes.Coating.WET: badges.append("濕")
	elif eff_coat == EWTypes.Coating.OILED: badges.append("油")
	if not badges.is_empty():
		var shown: PackedStringArray = badges.slice(0, mini(3, badges.size()))
		if badges.size() > 3:
			shown.append("+%d" % (badges.size() - 3))
		var b_str := " ".join(shown)
		var pill_r := Rect2(r.position + Vector2(4, tile_size - 16), Vector2(tile_size - 8, 13))
		draw_rect(pill_r, Color(0.05, 0.06, 0.09, 0.84), true)
		var bcol := Color(1.0, 0.88, 0.35) if (b.stunned or b.spark == 1) else (Color(1.0, 0.55, 0.78) if b.brittle_rounds > 0 else Color(0.75, 0.94, 1.0))
		draw_string(fnt, pill_r.position + Vector2(3, 10), b_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, bcol)


func _draw_air(p: Vector2i, a: EWState.AirLayer) -> void:
	var r := _tile_rect(p)
	var c := r.get_center() + Vector2(sin(anim_time * 2.1 + float(p.x)) * 3.0, -4.0)
	var col := Color(0.84, 0.92, 0.98, 0.46)
	if a.kind == EWTypes.AirKind.SMOKE:
		col = Color(0.26, 0.22, 0.20, 0.72)
	elif a.blight == 1:
		col = Color(0.45, 0.92, 0.38, 0.52)
	elif a.spark == 1:
		col = Color(0.95, 0.90, 0.42, 0.52)

	draw_circle(c + Vector2(-10, 2), tile_size * 0.21, col)
	draw_circle(c + Vector2(10, 3), tile_size * 0.20, col)
	draw_circle(c + Vector2(0, -6), tile_size * 0.24, col)

	if a.kind == EWTypes.AirKind.SMOKE:
		# Glowing volatile ember dots inside smoke!
		var glow := 0.55 + 0.45 * sin(anim_time * 7.0 + float(p.x + p.y))
		draw_circle(c + Vector2(-6, -2), 2.5, Color(1.0, 0.52, 0.14, glow))
		draw_circle(c + Vector2(7, 4), 2.2, Color(1.0, 0.65, 0.18, glow))

	var label := "炭煙" if a.kind == EWTypes.AirKind.SMOKE else ("雷霧" if a.spark == 1 else ("瘴霧" if a.blight == 1 else "水霧"))
	var lcol := Color(1.0, 0.76, 0.42, 0.95) if a.kind == EWTypes.AirKind.SMOKE else Color(1, 1, 1, 0.92)
	var air_pos := r.position + (Vector2(4, tile_size - 26) if state.body_at(p) != null else Vector2(tile_size - 32, 19))
	draw_string(_get_font(), air_pos, "%s%d" % [label, a.lifespan], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, lcol)


func _draw_wind_streams() -> void:
	if state.wind == EWTypes.Dir.NONE:
		return
	var wv := Vector2(EWTypes.dir_vec(state.wind))
	for y in range(state.height):
		for x in range(state.width):
			var p := Vector2i(x, y)
			if state.cell_at(p).terrain.kind == EWTypes.TerrainKind.WALL:
				continue
			var upwind := p - EWTypes.dir_vec(state.wind)
			if state.in_bounds(upwind) and state.cell_at(upwind).terrain.kind == EWTypes.TerrainKind.WALL:
				continue
			var t := fmod(anim_time * 0.85 + float(x) * 0.23 + float(y) * 0.37, 1.0)
			var base := _tile_center(p) + wv * ((t - 0.5) * tile_size * 0.6)
			var alpha := sin(t * PI) * 0.36
			draw_line(base - wv * 9.0, base + wv * 9.0, Color(0.75, 0.92, 1.0, alpha), 1.6)


func _draw_tactical_highlights() -> void:
	if active_mode == "MOVE":
		for p in reachable_tiles.keys():
			var r := _tile_rect(p).grow(-2.0)
			draw_rect(r, Color(0.24, 0.72, 0.95, 0.26), true)
			draw_rect(r, Color(0.40, 0.85, 1.0, 0.72), false, 1.6)
	elif active_mode == "FLUX_SHIFT":
		for p in valid_targets:
			var r := _tile_rect(p).grow(-2.0)
			draw_rect(r, Color(0.95, 0.78, 0.28, 0.28), true)
			draw_rect(r, Color(1.0, 0.86, 0.35, 0.85), false, 2.0)
	elif active_mode in ["SKILL", "OVERWATCH", "REWRITE_LAW"]:
		var sk_col := Color(0.95, 0.76, 0.32)
		if active_mode == "OVERWATCH":
			sk_col = Color(1.0, 0.85, 0.32)
		elif active_mode == "REWRITE_LAW":
			sk_col = Color(0.86, 0.52, 1.0)
		elif EWTypes.SKILLS.has(active_skill_id):
			sk_col = EWTypes.SKILLS[active_skill_id]["color"]
		for p in valid_targets:
			var r := _tile_rect(p).grow(-2.0)
			draw_rect(r, Color(sk_col.r, sk_col.g, sk_col.b, 0.16), true)
			draw_rect(r, Color(sk_col.r, sk_col.g, sk_col.b, 0.58), false, 1.4)


func _draw_enemy_intents() -> void:
	var fnt := _get_font()
	var is_end_turn_prev := String(preview_cmd.get("type", "")) == "END_TURN"
	var prev_state: EWState = preview_result.get("state", null) if (preview_result.get("valid", false) and not is_end_turn_prev) else null

	for it in state.intents:
		var now_prev := EWQueries.compute_intent_preview(state, it)
		var after_prev: Dictionary = EWQueries.compute_intent_preview(prev_state, it) if prev_state != null else {}

		# Honest Boss Phase-A Telegraphs: always draw Magnet Pull lines or Oil Splash tiles even when staggered!
		var pulls: Array = now_prev.get("pull_targets", [])
		for pl in pulls:
			var pf: Vector2i = pl.get("from", Vector2i(-1, -1))
			var pt: Vector2i = pl.get("to", Vector2i(-1, -1))
			if state.in_bounds(pf) and state.in_bounds(pt) and pf != pt:
				_draw_arrow(_tile_center(pf), _tile_center(pt), Color(0.38, 0.92, 1.0, 0.86), 2.4)
				draw_string(fnt, _tile_rect(pf).position + Vector2(4, -2), "磁吸!", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.55, 0.96, 1.0))

		if not now_prev["active"]:
			if bool(now_prev.get("partial_vent", false)):
				for op: Vector2i in now_prev.get("oil_tiles", []):
					var or_r := _tile_rect(op).grow(-6.0)
					draw_rect(or_r, Color(0.86, 0.56, 0.18, 0.22), true)
					draw_rect(or_r, Color(0.95, 0.68, 0.24, 0.82), false, 1.6)
			if state.bodies.has(it.enemy_id):
				var ep: Vector2i = state.bodies[it.enemy_id].pos
				var pr := _tile_rect(ep)
				var partial_boss := bool(now_prev.get("partial_pull", false)) or bool(now_prev.get("partial_vent", false))
				var done_tag := "✓破招" if partial_boss else "✓"
				var tag_dx := tile_size - 32 if done_tag.length() > 1 else tile_size - 20
				var tag_sz := 11 if done_tag.length() > 1 else 14
				draw_string(
					fnt, pr.position + Vector2(tag_dx, tile_size - 20),
					done_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_sz, Color(0.35, 0.95, 0.55)
				)
			continue

		var will_cancel: bool = (prev_state != null and not bool(after_prev.get("active", true)))
		var tiles: Array = now_prev["tiles"]
		var origin: Vector2i = now_prev["origin"]
		var col := Color(0.35, 0.92, 0.52, 0.38) if will_cancel else Color(0.96, 0.22, 0.28, 0.28)
		var line_col := Color(0.35, 0.95, 0.55, 0.85) if will_cancel else Color(1.0, 0.32, 0.36, 0.86)

		if it.kind == EWTypes.IntentKind.WIND_SHIFT:
			var g_col := Color(0.35, 0.95, 0.55, 0.78) if will_cancel else Color(0.45, 0.90, 1.0, 0.65)
			var wdv := Vector2(EWTypes.dir_vec(it.dir))
			for tp in tiles:
				var tc := _tile_center(tp)
				_draw_arrow(tc - wdv * 10.0, tc + wdv * 12.0, g_col, 2.0)
		elif it.kind == EWTypes.IntentKind.RANGED_SNIPE:
			for tp in tiles:
				var r := _tile_rect(tp).grow(-6.0)
				draw_rect(r, Color(line_col.r, line_col.g, line_col.b, 0.14), true)
			if not tiles.is_empty():
				var last_tp: Vector2i = tiles[tiles.size() - 1]
				draw_line(_tile_center(origin), _tile_center(last_tp), line_col, 2.6, true)
				if state.body_at(last_tp) != null:
					draw_arc(_tile_center(last_tp), tile_size * 0.32, 0, TAU, 20, line_col, 2.4)
		elif it.kind == EWTypes.IntentKind.BOSS_VENT_ERUPTION:
			var vcol := Color(0.35, 0.95, 0.55, 0.36) if will_cancel else Color(1.0, 0.48, 0.12, 0.34)
			var vline := Color(0.35, 0.95, 0.55, 0.9) if will_cancel else Color(1.0, 0.65, 0.18, 0.92)
			for tp in tiles:
				var r := _tile_rect(tp).grow(-4.0)
				draw_rect(r, vcol, true)
				draw_rect(r, vline, false, 2.0)
		else:
			for tp in tiles:
				var r := _tile_rect(tp).grow(-4.0)
				draw_rect(r, col, true)
				draw_rect(r, line_col, false, 1.8)
				draw_line(r.position, r.end, Color(line_col.r, line_col.g, line_col.b, 0.28), 1.0)

		if not tiles.is_empty():
			if it.kind == EWTypes.IntentKind.WIND_SHIFT:
				var wbadge := _tile_rect(origin).position + Vector2(tile_size - 48, 15)
				draw_rect(Rect2(wbadge - Vector2(4, 11), Vector2(46, 15)), Color(0.16, 0.42, 0.56, 0.92), true)
				draw_string(fnt, wbadge, "改風%s #%d" % [EWTypes.DIR_ARROWS[it.dir], it.order], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.95, 0.98, 1.0))
			else:
				if it.kind != EWTypes.IntentKind.RANGED_SNIPE and it.kind != EWTypes.IntentKind.BOSS_VENT_ERUPTION:
					var last_tp: Vector2i = tiles[tiles.size() - 1]
					_draw_arrow(_tile_center(origin), _tile_center(last_tp), line_col, 2.2)
				var badge_pos := _tile_rect(origin).position + Vector2(tile_size - 16, 15)
				draw_circle(badge_pos, 9.0, Color(0.86, 0.16, 0.22) if not will_cancel else Color(0.16, 0.66, 0.34))
				draw_string(fnt, badge_pos + Vector2(-6, 4), "#%d" % it.order, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
			if will_cancel:
				draw_string(fnt, _tile_rect(origin).position + Vector2(4, -4), "✓化解!", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.4, 1.0, 0.6))

		if prev_state != null and after_prev.get("active", false):
			var new_tiles: Array = after_prev["tiles"]
			var new_origin: Vector2i = after_prev["origin"]
			if (new_origin != origin or new_tiles != tiles) and not new_tiles.is_empty():
				for ntp in new_tiles:
					var nr := _tile_rect(ntp).grow(-5.0)
					draw_rect(nr, Color(1.0, 0.78, 0.18, 0.35), true)
					draw_rect(nr, Color(1.0, 0.86, 0.25, 0.95), false, 2.2)
				_draw_arrow(_tile_center(new_origin), _tile_center(new_tiles[new_tiles.size() - 1]), Color(1.0, 0.88, 0.25), 3.0)


func _draw_pulse_preview_arrows() -> void:
	if pulse_preview_result.is_empty() or not pulse_preview_result.get("valid", false):
		return
	var events: Array = pulse_preview_result.get("events", [])
	var next_st: EWState = pulse_preview_result["state"]
	var fnt := _get_font()

	for ev in events:
		var et: String = ev.get("type", "")
		match et:
			"FLOW":
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				if state.in_bounds(fp) and state.in_bounds(tp):
					_draw_arrow(_tile_center(fp), _tile_center(tp), Color(0.28, 0.78, 1.0, 0.92), 3.0)
			"AIR_MOVE":
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				if state.in_bounds(fp) and state.in_bounds(tp):
					_draw_arrow(_tile_center(fp), _tile_center(tp), Color(0.80, 0.96, 1.0, 0.88), 2.5)
			"FIRE_SPREAD":
				var p: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if state.in_bounds(p):
					var r := _tile_rect(p).grow(-4.0)
					draw_rect(r, Color(1.0, 0.45, 0.12, 0.34), true)
					draw_rect(r, Color(1.0, 0.62, 0.22, 0.95), false, 2.2)
					draw_string(fnt, r.position + Vector2(4, 14), "延燒!", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.88, 0.4))
			"TERRAIN_BREAK":
				var p: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if state.in_bounds(p):
					var r := _tile_rect(p).grow(-3.0)
					draw_rect(r, Color(0.95, 0.22, 0.22, 0.36), true)
					draw_rect(r, Color(1.0, 0.42, 0.25, 0.96), false, 2.4)
					draw_string(fnt, r.position + Vector2(4, 14), "坍塌!", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.88, 0.72))

	for bid in state.bodies.keys():
		var old_b: EWState.BodyEntity = state.bodies[bid]
		if not next_st.bodies.has(bid):
			var pos := _tile_rect(old_b.pos).position + Vector2(4, 14)
			draw_rect(Rect2(pos - Vector2(2, 11), Vector2(tile_size - 6, 15)), Color(0.82, 0.24, 0.08, 0.94), true)
			draw_string(fnt, pos, "脈搏致死!", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.95, 0.7))
		else:
			var new_b: EWState.BodyEntity = next_st.bodies[bid]
			if new_b.hp < old_b.hp:
				var pos := _tile_rect(old_b.pos).position + Vector2(4, 14)
				draw_rect(Rect2(pos - Vector2(2, 11), Vector2(48, 15)), Color(0.2, 0.12, 0.08, 0.9), true)
				draw_string(fnt, pos, "脈搏-%d" % (old_b.hp - new_b.hp), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.72, 0.35))


func _draw_live_preview() -> void:
	var events: Array = preview_result.get("events", [])
	var next_st: EWState = preview_result["state"]
	var fnt := _get_font()

	for ev in events:
		var et: String = ev.get("type", "")
		match et:
			"PUSH", "MAGNET_SNAP", "MOVE":
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				if state.in_bounds(fp) and state.in_bounds(tp) and fp != tp:
					var col := Color(0.45, 0.95, 1.0, 0.92) if et == "MAGNET_SNAP" else Color(1.0, 0.92, 0.35, 0.92)
					_draw_arrow(_tile_center(fp), _tile_center(tp), col, 3.2)
					draw_circle(_tile_center(tp), 7.0, col)
			"SHARD_WAVE":
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				if state.in_bounds(fp) and state.in_bounds(tp):
					_draw_arrow(_tile_center(fp), _tile_center(tp), Color(0.65, 0.98, 1.0, 0.95), 3.6)
			"AIR_MOVE":
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				if state.in_bounds(fp) and state.in_bounds(tp):
					_draw_arrow(_tile_center(fp), _tile_center(tp), Color(0.75, 0.96, 1.0, 0.90), 2.8)
			"SURFACE":
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				var sp: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if state.in_bounds(fp) and state.in_bounds(tp):
					_draw_arrow(_tile_center(fp), _tile_center(tp), Color(0.32, 0.78, 1.0, 0.92), 2.8)
				elif state.in_bounds(sp):
					var sr := _tile_rect(sp).grow(-5.0)
					var is_oil := String(ev.get("text", "")).contains("油")
					var scol := Color(0.95, 0.65, 0.25, 0.88) if is_oil else Color(0.35, 0.82, 1.0, 0.88)
					draw_rect(sr, Color(scol.r, scol.g, scol.b, 0.22), true)
					draw_rect(sr, scol, false, 1.8)
			"TERRAIN_BREAK":
				var tp: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if state.in_bounds(tp):
					draw_rect(_tile_rect(tp).grow(-3.0), Color(1.0, 0.35, 0.25, 0.34), true)
					draw_rect(_tile_rect(tp).grow(-3.0), Color(1.0, 0.52, 0.30, 0.95), false, 2.0)
			"FLASHOVER":
				var tiles: Array = ev.get("tiles", [])
				for t in tiles:
					if t is Vector2i:
						draw_rect(_tile_rect(t).grow(-3), Color(1.0, 0.45, 0.12, 0.30), true)
						draw_rect(_tile_rect(t).grow(-3), Color(1.0, 0.65, 0.20, 0.92), false, 2.0)
			"OVERLOAD", "SPARK_CHARGE":
				var tiles: Array = ev.get("tiles", [])
				var org: Vector2i = ev.get("pos", Vector2i(-1, -1))
				var col := Color(1.0, 0.92, 0.25, 0.92) if et == "OVERLOAD" else Color(0.48, 0.88, 1.0, 0.82)
				for t in tiles:
					if t is Vector2i:
						draw_rect(_tile_rect(t).grow(-3), Color(col.r, col.g, col.b, 0.22), true)
						if t != org:
							draw_line(_tile_center(org), _tile_center(t), col, 2.2)

	for bid in state.bodies.keys():
		var old_b: EWState.BodyEntity = state.bodies[bid]
		if not next_st.bodies.has(bid):
			var pos := _tile_rect(old_b.pos).position + Vector2(4, -2)
			draw_rect(Rect2(pos - Vector2(2, 12), Vector2(tile_size - 4, 16)), Color(0.75, 0.1, 0.15, 0.94), true)
			draw_string(fnt, pos, "☠ 擊殺!", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.95, 0.7))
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
				var pos := _tile_rect(new_b.pos).position + Vector2(2, -2)
				draw_rect(Rect2(pos - Vector2(2, 12), Vector2(maxf(tile_size - 2, txt.length() * 8.5), 16)), Color(0.08, 0.10, 0.16, 0.94), true)
				draw_rect(Rect2(pos - Vector2(2, 12), Vector2(maxf(tile_size - 2, txt.length() * 8.5), 16)), Color(1.0, 0.85, 0.3), false, 1.2)
				draw_string(fnt, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.94, 0.45))


func _draw_tutorial_guides() -> void:
	if tutorial_focus_tiles.is_empty() and not state.in_bounds(tutorial_arrow_from):
		return
	var pulse := 0.5 + 0.5 * sin(anim_time * 5.2)
	var gold := Color(1.0, 0.88, 0.28, 0.85 + 0.15 * pulse)

	if state.in_bounds(tutorial_arrow_from) and state.in_bounds(tutorial_arrow_to) and tutorial_arrow_from != tutorial_arrow_to:
		var p_from := _tile_center(tutorial_arrow_from)
		var p_to := _tile_center(tutorial_arrow_to)
		var dv := (p_to - p_from).normalized()
		_draw_arrow(p_from + dv * 12.0, p_to - dv * 10.0, Color(1.0, 0.9, 0.32, 0.55 + 0.35 * pulse), 4.5)
		var travel := fmod(anim_time * 1.4, 1.0)
		var dot_p := p_from.lerp(p_to, travel)
		draw_circle(dot_p, 4.5, Color(1.0, 0.96, 0.65, 0.92))

	for p in tutorial_focus_tiles:
		if not state.in_bounds(p):
			continue
		var r := _tile_rect(p)
		draw_rect(r.grow(-2.0), Color(1.0, 0.86, 0.24, 0.14 + 0.12 * pulse), true)
		draw_rect(r.grow(-2.0), gold, false, 3.0)
		var outer := r.grow(1.5 + pulse * 4.5)
		draw_rect(outer, Color(1.0, 0.88, 0.30, 0.52 * (1.0 - pulse * 0.55)), false, 2.0)

	if tutorial_focus_label != "" and not tutorial_focus_tiles.is_empty():
		var first_p := tutorial_focus_tiles[0]
		if state.in_bounds(first_p):
			var fnt := _get_font()
			var r0 := _tile_rect(first_p)
			var txt := "✦ " + tutorial_focus_label
			var pill_w := maxf(84.0, float(txt.length()) * 11.5 + 16.0)
			var pill_h := 22.0
			var px := clampf(r0.position.x + (r0.size.x - pill_w) * 0.5, 4.0, maxf(4.0, size.x - pill_w - 4.0))
			var py := r0.position.y - pill_h - 6.0 - pulse * 3.0
			if py < 4.0:
				py = r0.end.y + 6.0 + pulse * 3.0
			var pill_r := Rect2(Vector2(px, py), Vector2(pill_w, pill_h))
			draw_rect(pill_r, Color(0.06, 0.08, 0.13, 0.96), true)
			draw_rect(pill_r, gold, false, 1.8)
			draw_string(fnt, Vector2(px + 8.0, py + 15.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.94, 0.52))


func _draw_fx_overlays() -> void:
	for ring in fx_rings:
		if float(ring.get("delay", 0.0)) > 0.0:
			continue
		var k: float = clampf(ring["life"] / ring["max_life"], 0.0, 1.0)
		var col: Color = ring["color"]
		col.a = k
		var rad := float(ring["max_r"]) * (1.0 - k * 0.75)
		draw_arc(ring["center_px"], rad, 0, TAU, 28, col, 3.0 * k + 1.0)

	for bolt in fx_bolts:
		if float(bolt.get("delay", 0.0)) > 0.0:
			continue
		var k: float = clampf(bolt["life"] / bolt["max_life"], 0.0, 1.0)
		var col: Color = bolt["color"]
		col.a = k
		var p1: Vector2 = bolt["from_px"]
		var p2: Vector2 = bolt["to_px"]
		var mid := (p1 + p2) * 0.5 + Vector2(randf_range(-8, 8), randf_range(-8, 8))
		draw_line(p1, mid, col, bolt["width"])
		draw_line(mid, p2, col, bolt["width"])

	var fnt := _get_font()
	for fl in floaters:
		if float(fl.get("delay", 0.0)) > 0.0:
			continue
		var k: float = clampf(fl["life"] / fl["max_life"], 0.0, 1.0)
		var col: Color = fl["color"]
		col.a = k
		var pos: Vector2 = fl["pos_px"]
		draw_string(fnt, pos + Vector2(1, 1), fl["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0, 0, 0, k * 0.9))
		draw_string(fnt, pos, fl["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)


func _draw_polygon_circle(center: Vector2, radius: float, sides: int, fill: Color, border: Color, bw: float) -> void:
	var pts := PackedVector2Array()
	for i in range(sides):
		var ang := (TAU * float(i) / float(sides)) - PI * 0.5
		pts.append(center + Vector2(cos(ang), sin(ang)) * radius)
	draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	draw_polyline(pts, border, bw, true)


func _draw_arrow(from_px: Vector2, to_px: Vector2, col: Color, width: float) -> void:
	if from_px.distance_to(to_px) < 4.0:
		return
	var dir := (to_px - from_px).normalized()
	var end_p := to_px - dir * 10.0
	draw_line(from_px, end_p, col, width, true)
	var perp := Vector2(-dir.y, dir.x)
	var head := PackedVector2Array([
		to_px - dir * 3.0,
		end_p - dir * 6.0 + perp * 6.5,
		end_p - dir * 6.0 - perp * 6.5,
	])
	draw_colored_polygon(head, col)


func _draw_pips(origin: Vector2, current: int, maximum: int, col: Color) -> void:
	for i in range(maximum):
		var r := Rect2(origin + Vector2(float(i) * 9.0, 0), Vector2(6, 4))
		draw_rect(r, col if i < current else Color(0.15, 0.17, 0.22), true)
