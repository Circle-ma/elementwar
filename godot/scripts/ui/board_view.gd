class_name BoardView
extends Control

## ELEMENT WARS - 2.5D Tactical Board Renderer, Semantic Intent Visualizer & Smart Input Controller
## Delegates transient hitstop/shake/ghost-corpses/particles/floaters to EWBoardFX.
## Caches enemy intent previews by state hash to avoid redundant per-frame BFS inside _draw().

signal tile_hovered(coord: Vector2i)
signal tile_clicked(coord: Vector2i, button_index: int)
signal tile_drag_painted(coord: Vector2i, button_index: int)
signal tile_drag_aimed(coord: Vector2i, dir: int)
signal tile_drag_released(coord: Vector2i, dir: int)
signal aim_cycle_requested(step: int)

var state: EWState = null
var preview_result: Dictionary = {}
var preview_cmd: Dictionary = {}
var secondary_pulse_result: Dictionary = {} # Beat 3 peek AFTER previewed Beat 2 action!
var pulse_preview_result: Dictionary = {}
var show_pulse_preview: bool = false
var sandbox_edit_mode: bool = false
var sandbox_brush_label: String = ""

var selected_hero_id: String = ""
var hovered_tile: Vector2i = Vector2i(-1, -1)
var reachable_tiles: Dictionary = {}
var smart_reachable_tiles: Dictionary = {} # Direct-click move tiles shown gently in IDLE
var smart_flux_tiles: Array[Vector2i] = [] # Direct-click gold -1 Flux shift tiles in IDLE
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
var fx: EWBoardFX = EWBoardFX.new()

var shake_enabled: bool:
	get:
		return fx.shake_enabled
	set(v):
		fx.shake_enabled = v

var visual_offsets: Dictionary:
	get:
		return fx.visual_offsets

var floaters: Array[Dictionary]:
	get:
		return fx.floaters

var fx_bolts: Array[Dictionary]:
	get:
		return fx.fx_bolts

var fx_rings: Array[Dictionary]:
	get:
		return fx.fx_rings

var board_origin: Vector2 = Vector2.ZERO
var tile_size: float = 72.0

# Intent preview cache (invalidated whenever state or preview state changes)
var _cache_state_id: int = 0
var _cache_state_hash: int = 0
var _cache_prev_id: int = 0
var _intent_now_cache: Array[Dictionary] = []
var _intent_after_cache: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	set_process(true)


func _process(delta: float) -> void:
	anim_time += delta
	var b_rect := Rect2(board_origin, Vector2(tile_size * float(state.width), tile_size * float(state.height))) if state != null else Rect2()
	var amb := state.ambient_temp if state != null else EWTypes.AmbientTemp.TEMPERATE
	var wnd := state.wind if state != null else EWTypes.Dir.NONE
	fx.tick(delta, b_rect, amb, wnd)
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
			if not sandbox_edit_mode and drag_aim_enabled:
				if event.button_index == MOUSE_BUTTON_WHEEL_UP:
					aim_cycle_requested.emit(1)
					accept_event()
					return
				if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
					aim_cycle_requested.emit(-1)
					accept_event()
					return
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
	fx.trigger_shake(strength, duration)


func clear_fx() -> void:
	fx.clear()


func spawn_event_fx(events: Array) -> void:
	if state == null:
		return
	_compute_layout()
	fx.spawn_event_fx(state, events, tile_size, Callable(self, "_tile_center"))


func invalidate_intent_cache() -> void:
	_cache_state_id = 0
	_cache_prev_id = 0


func _ensure_intent_cache(prev_state: EWState) -> void:
	var sid := state.get_instance_id()
	var sh := state.compute_hash()
	var pid := prev_state.get_instance_id() if prev_state != null else 0
	if sid == _cache_state_id and sh == _cache_state_hash and pid == _cache_prev_id:
		return
	_cache_state_id = sid
	_cache_state_hash = sh
	_cache_prev_id = pid
	_intent_now_cache.clear()
	_intent_after_cache.clear()
	for it in state.intents:
		_intent_now_cache.append(EWQueries.compute_intent_preview(state, it))
		_intent_after_cache.append(EWQueries.compute_intent_preview(prev_state, it) if prev_state != null else {})


func _compute_layout() -> void:
	if state == null:
		return
	var pad := clampf(minf(size.x, size.y) * 0.036, 18.0, 30.0)
	var avail_w := maxf(120.0, size.x - pad * 2.0)
	var avail_h := maxf(120.0, size.y - pad * 2.0)
	var raw_tile := floorf(minf(avail_w / float(state.width), avail_h / float(state.height)))
	tile_size = clampf(raw_tile, 28.0, 128.0)
	var total_w := tile_size * float(state.width)
	var total_h := tile_size * float(state.height)
	board_origin = Vector2(floorf((size.x - total_w) * 0.5), floorf((size.y - total_h) * 0.5))
	board_origin += fx.compute_shake_offset(anim_time)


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
	var coord := Vector2i(int(floorf(local.x / tile_size)), int(floorf(local.y / tile_size)))
	return coord if state.in_bounds(coord) else Vector2i(-1, -1)


func _get_font() -> Font:
	return ui_font if ui_font != null else ThemeDB.fallback_font


# ==============================================================================
# MASTER DRAW PIPELINE
# ==============================================================================

func _draw() -> void:
	if state == null:
		return
	_compute_layout()
	var bw := tile_size * float(state.width)
	var bh := tile_size * float(state.height)

	# Atmospheric board shadow & biome-tinted ornate frame
	var shadow_r := Rect2(board_origin + Vector2(-4, 6), Vector2(bw + 16, bh + 12))
	draw_rect(shadow_r, Color(0.01, 0.015, 0.03, 0.65), true)
	var board_rect := Rect2(board_origin - Vector2(7, 7), Vector2(bw + 14, bh + 14))
	var frame_col := Color(0.42, 0.37, 0.28, 0.85)
	if sandbox_edit_mode:
		frame_col = Color(0.35, 0.90, 1.0, 0.95)
	elif state.ambient_temp == EWTypes.AmbientTemp.FROST:
		frame_col = Color(0.45, 0.80, 0.96, 0.88)
	elif state.ambient_temp == EWTypes.AmbientTemp.ARID:
		frame_col = Color(0.86, 0.48, 0.24, 0.88)
	draw_rect(board_rect, Color(0.075, 0.09, 0.13), true)
	draw_rect(board_rect, frame_col, false, 2.4)
	draw_rect(board_rect.grow(3.0), Color(frame_col.r, frame_col.g, frame_col.b, 0.22), false, 1.2)
	_draw_corner_brackets(board_rect, frame_col.lightened(0.25), 14.0)

	var fnt := _get_font()
	for x in range(state.width):
		var tx := board_origin.x + (float(x) + 0.5) * tile_size - 3.5
		draw_string(fnt, Vector2(tx, board_origin.y - 10), str(x), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.50, 0.57, 0.68, 0.78))
	for y in range(state.height):
		var ty := board_origin.y + (float(y) + 0.5) * tile_size + 4
		draw_string(fnt, Vector2(board_origin.x - 16, ty), str(y), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.50, 0.57, 0.68, 0.78))

	# Pass 1: 2.5D Terrain, Surfaces, Spawn Portals & Overwatch Runes
	for y in range(state.height):
		for x in range(state.width):
			var p := Vector2i(x, y)
			_draw_terrain(p, state.cell_at(p))
			_draw_surface(p, state.cell_at(p))
			if state.overwatch_traps.has(p):
				_draw_overwatch_rune(p, state.overwatch_traps[p])
	_draw_spawn_portals()

	# Pass 2: Tactical & Smart-Move Highlights
	_draw_tactical_highlights()

	# Pass 3: Semantic Enemy Telegraphs (under bodies for floor lanes, badges drawn above in Pass 4.5!)
	var is_end_turn_prev := String(preview_cmd.get("type", "")) == "END_TURN"
	var prev_state: EWState = preview_result.get("state", null) if (preview_result.get("valid", false) and not is_end_turn_prev) else null
	_ensure_intent_cache(prev_state)
	_draw_enemy_intent_lanes(prev_state)

	# Pass 4: Bodies (with smooth displacement offsets, hit-flash & live HP-bar damage delta!)
	var preview_next_st: EWState = preview_result.get("state", null) if preview_result.get("valid", false) else null
	for y in range(state.height):
		for x in range(state.width):
			var p := Vector2i(x, y)
			var b := state.body_at(p)
			if b != null:
				_draw_body(p, b, preview_next_st)
	fx.draw_ghosts(self, fnt, tile_size)

	# Pass 4.5: Crisp non-overlapping Enemy Order Badges (#1..#N) & Cancel checks
	_draw_enemy_intent_badges(prev_state)

	# Pass 5: Air Clouds, Wind Streams & Biome Ambient Particles
	for y in range(state.height):
		for x in range(state.width):
			var p := Vector2i(x, y)
			if state.cell_at(p).air != null:
				_draw_air(p, state.cell_at(p).air)
	_draw_wind_streams()
	fx.draw_ambient(self, state.ambient_temp)

	# Pass 6: Beat 3 Pulse Preview
	if show_pulse_preview:
		_draw_pulse_preview_arrows()

	# Pass 7: Live Deterministic Hover Preview + Dual-Layer Beat 3 Peek
	if not preview_result.is_empty() and preview_result.get("valid", false):
		_draw_live_preview()

	# Pass 8: Hover Cursor & Drag-to-Aim Arrow
	if state.in_bounds(hovered_tile):
		var hr := _tile_rect(hovered_tile).grow(-1.5)
		var hcol := Color(0.45, 0.94, 1.0, 0.96) if sandbox_edit_mode else Color(1.0, 0.93, 0.62, 0.95)
		draw_rect(hr, hcol, false, 2.6)
		_draw_corner_brackets(hr.grow(1.0), hcol, 9.0)
		if sandbox_edit_mode and sandbox_brush_label != "":
			var tag_pos := hr.position + Vector2(2, -5)
			var tw := maxf(54.0, float(sandbox_brush_label.length()) * 11.5)
			draw_rect(Rect2(tag_pos - Vector2(2, 12), Vector2(tw, 15)), Color(0.06, 0.12, 0.18, 0.94), true)
			draw_rect(Rect2(tag_pos - Vector2(2, 12), Vector2(tw, 15)), Color(0.45, 0.92, 1.0), false, 1.0)
			draw_string(fnt, tag_pos, "✎" + sandbox_brush_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.85, 0.98, 1.0))

	if drag_origin != Vector2i(-1, -1) and drag_aimed_dir != EWTypes.Dir.NONE:
		var c0 := _tile_center(drag_origin)
		var dv := Vector2(EWTypes.dir_vec(drag_aimed_dir))
		_draw_arrow(c0, c0 + dv * tile_size * 0.80, Color(1.0, 0.92, 0.35, 0.98), 4.2)

	# Pass 8.5: Interactive Tutorial Spotlight & Directional Arrow
	_draw_tutorial_guides()

	# Pass 9: Transient FX Rings, Jagged Bolts, Particles & De-Overlapped Floaters
	fx.draw_overlays(self, fnt)


# ==============================================================================
# 2.5D TERRAIN & SURFACE RENDERERS
# ==============================================================================

func _neighbor_elev(p: Vector2i, offset: Vector2i) -> int:
	var np := p + offset
	if not state.in_bounds(np):
		return 1
	return state.cell_at(np).terrain.elevation


func _draw_terrain(p: Vector2i, c: EWState.Cell) -> void:
	var r := _tile_rect(p)
	var t := c.terrain
	var fnt := _get_font()
	var checker := ((p.x + p.y) % 2) == 0

	match t.kind:
		EWTypes.TerrainKind.PIT:
			draw_rect(r, Color(0.022, 0.026, 0.048), true)
			draw_rect(r.grow(-4), Color(0.012, 0.014, 0.030), true)
			# Upper chasm cliff lip when northern tile is solid
			if _neighbor_elev(p, Vector2i(0, -1)) > 0:
				var lip_h := clampf(tile_size * 0.17, 9.0, 15.0)
				draw_rect(Rect2(r.position, Vector2(tile_size, lip_h)), Color(0.09, 0.11, 0.17), true)
				draw_line(r.position + Vector2(0, lip_h), r.position + Vector2(tile_size, lip_h), Color(0.03, 0.04, 0.07), 1.5)
			for i in range(1, 4):
				var off := float(i) * (tile_size * 0.26)
				draw_line(r.position + Vector2(off, 4), r.position + Vector2(4, off), Color(0.18, 0.22, 0.35, 0.38), 1.2)
				draw_line(r.end - Vector2(off, 4), r.end - Vector2(4, off), Color(0.16, 0.20, 0.32, 0.28), 1.0)
			draw_rect(r.grow(-1.0), Color(0.28, 0.34, 0.50, 0.62), false, 1.4)
			var p_sz := fnt.get_string_size("深淵", HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			draw_string(fnt, r.get_center() + Vector2(-p_sz.x * 0.5, 4), "深淵", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.50, 0.58, 0.76, 0.80))

		EWTypes.TerrainKind.WALL:
			# 2.5D extruded masonry / timber / iron block
			draw_rect(r, Color(0.06, 0.07, 0.10), true)
			var face_h := clampf(tile_size * 0.21, 11.0, 17.0)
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
			var cap_r := Rect2(r.position + Vector2(2, 1), Vector2(tile_size - 4, tile_size - face_h - 1))
			var face_r := Rect2(Vector2(cap_r.position.x, cap_r.end.y), Vector2(cap_r.size.x, face_h - 1))
			draw_rect(face_r, front_col, true)
			draw_rect(cap_r, top_col, true)
			# Subtle material lines
			if t.material == EWTypes.TerrainMaterial.WOOD:
				for i in range(1, 3):
					var wy := cap_r.position.y + cap_r.size.y * (float(i) / 3.0)
					draw_line(Vector2(cap_r.position.x + 2, wy), Vector2(cap_r.end.x - 2, wy), front_col, 1.4)
			else:
				var mid_y := cap_r.get_center().y
				draw_line(Vector2(cap_r.position.x + 4, mid_y), Vector2(cap_r.end.x - 4, mid_y), Color(0, 0, 0, 0.20), 1.2)
				draw_line(Vector2(cap_r.get_center().x, cap_r.position.y + 4), Vector2(cap_r.get_center().x, mid_y), Color(0, 0, 0, 0.18), 1.2)
			draw_line(cap_r.position, Vector2(cap_r.end.x, cap_r.position.y), edge_col, 2.0)
			draw_rect(cap_r, Color(edge_col.r, edge_col.g, edge_col.b, 0.55), false, 1.2)
			draw_rect(face_r, Color(0.05, 0.06, 0.09, 0.8), false, 1.0)
			if t.durability > 0:
				_draw_pips(r.position + Vector2(8, tile_size - 8), t.durability, 3, Color(1.0, 0.82, 0.38))

		EWTypes.TerrainKind.BRIDGE:
			draw_rect(r, Color(0.025, 0.032, 0.055), true)
			var br := r.grow(-3.5)
			draw_rect(Rect2(br.position + Vector2(0, br.size.y - 5), Vector2(br.size.x, 7)), Color(0.10, 0.07, 0.04, 0.9), true)
			var bcol := Color(0.49, 0.33, 0.18) if t.burning_fuel == 0 else Color(0.76, 0.31, 0.12)
			draw_rect(br, bcol, true)
			for i in range(1, 4):
				var yline := br.position.y + br.size.y * (float(i) / 4.0)
				draw_line(Vector2(br.position.x + 2, yline), Vector2(br.end.x - 2, yline), Color(0.24, 0.15, 0.08), 1.6)
			draw_rect(Rect2(br.position, Vector2(4, br.size.y)), Color(0.68, 0.50, 0.29, 0.9), true)
			draw_rect(Rect2(Vector2(br.end.x - 4, br.position.y), Vector2(4, br.size.y)), Color(0.68, 0.50, 0.29, 0.9), true)
			draw_rect(br, Color(0.76, 0.58, 0.36, 0.9), false, 1.4)
			if t.durability > 0:
				_draw_pips(r.position + Vector2(10, r.size.y - 9), t.durability, 2, Color(1.0, 0.82, 0.36))

		EWTypes.TerrainKind.FLOOR:
			var is_high := t.elevation >= 2
			var base_col := Color(0.14, 0.16, 0.205) if checker else Color(0.125, 0.145, 0.188)
			if state.ambient_temp == EWTypes.AmbientTemp.FROST:
				base_col = base_col.lerp(Color(0.13, 0.19, 0.26), 0.35)
			elif state.ambient_temp == EWTypes.AmbientTemp.ARID:
				base_col = base_col.lerp(Color(0.22, 0.15, 0.13), 0.28)
			if is_high:
				base_col = Color(0.29, 0.33, 0.42) if checker else Color(0.265, 0.305, 0.39)
			if t.material == EWTypes.TerrainMaterial.WOOD:
				base_col = (Color(0.42, 0.30, 0.19) if is_high else Color(0.32, 0.23, 0.15)) if t.burning_fuel == 0 else Color(0.68, 0.26, 0.10)
			elif t.material == EWTypes.TerrainMaterial.METAL:
				base_col = Color(0.27, 0.36, 0.46)
			draw_rect(r, base_col, true)
			if t.material == EWTypes.TerrainMaterial.WOOD:
				for i in range(1, 3):
					var py := r.position.y + r.size.y * (float(i) / 3.0)
					draw_line(Vector2(r.position.x + 2, py), Vector2(r.end.x - 2, py), Color(0.18, 0.11, 0.06, 0.45), 1.2)
			if is_high:
				# Crisp 2.5D stepped cliff drop along exposed borders
				if _neighbor_elev(p, Vector2i(0, 1)) < t.elevation:
					var cliff_h := clampf(tile_size * 0.14, 8.0, 12.0)
					draw_rect(Rect2(r.position + Vector2(0, tile_size - cliff_h), Vector2(tile_size, cliff_h)), Color(0.07, 0.085, 0.125, 0.94), true)
					draw_line(r.position + Vector2(0, tile_size - cliff_h), r.position + Vector2(tile_size, tile_size - cliff_h), Color(0.55, 0.62, 0.78, 0.6), 1.2)
				if _neighbor_elev(p, Vector2i(0, -1)) < t.elevation:
					draw_rect(Rect2(r.position, Vector2(tile_size, 3.5)), Color(0.86, 0.91, 1.0, 0.82), true)
				if _neighbor_elev(p, Vector2i(-1, 0)) < t.elevation:
					draw_rect(Rect2(r.position, Vector2(3.0, tile_size)), Color(0.74, 0.82, 0.96, 0.68), true)
				if _neighbor_elev(p, Vector2i(1, 0)) < t.elevation:
					draw_rect(Rect2(r.position + Vector2(tile_size - 3.5, 0), Vector2(3.5, tile_size)), Color(0.05, 0.06, 0.10, 0.72), true)
				var has_body := state.body_at(p) != null
				if not has_body:
					var bp := r.position + Vector2(4, 4)
					draw_rect(Rect2(bp, Vector2(22, 13)), Color(0.08, 0.10, 0.16, 0.72), true)
					draw_string(fnt, bp + Vector2(2, 10), "▲2", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.96, 0.92, 0.74, 0.95))
				if t.durability > 0 and t.material == EWTypes.TerrainMaterial.WOOD:
					_draw_pips(r.position + Vector2(tile_size - 22, 6), t.durability, 2, Color(1.0, 0.82, 0.36))
			if t.material == EWTypes.TerrainMaterial.METAL:
				draw_string(fnt, r.position + Vector2(tile_size - 15, 13), "⚡", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.55, 0.90, 1.0, 0.85))
			draw_rect(r, Color(0.22, 0.25, 0.33, 0.65), false, 1.0)

	if t.temp_conductive_rounds > 0:
		_draw_crackling_border(r.grow(-2), Color(0.45, 0.96, 1.0))
	if t.temp_brittle_rounds > 0:
		_draw_crackling_border(r.grow(-4), Color(1.0, 0.45, 0.82))
	if t.burning_fuel > 0:
		_draw_flame_fx(r)
	if t.is_water_source:
		var pulse := 0.5 + 0.5 * sin(anim_time * 3.2)
		draw_arc(r.get_center(), tile_size * (0.20 + 0.09 * pulse), 0, TAU, 22, Color(0.45, 0.90, 1.0, 0.78), 2.0)
		draw_arc(r.get_center(), tile_size * 0.11, 0, TAU, 14, Color(0.85, 0.98, 1.0, 0.85), 1.6)


func _draw_overwatch_rune(p: Vector2i, trap: Dictionary) -> void:
	var c := _tile_center(p)
	var verb := int(trap.get("verb", 0))
	var ttl := int(trap.get("ttl", 1))
	var pulse := 1.0 + 0.07 * sin(anim_time * 5.2)
	var r_rad := tile_size * 0.36 * pulse
	draw_circle(c, r_rad, Color(1.0, 0.85, 0.28, 0.10))
	draw_arc(c, r_rad, 0, TAU, 24, Color(1.0, 0.88, 0.36, 0.92), 2.2)
	draw_arc(c, r_rad * 0.72, anim_time * 1.5, anim_time * 1.5 + PI * 1.2, 14, Color(1.0, 0.95, 0.62, 0.65), 1.4)
	var ico: String = String(EWTypes.VERB_ICONS.get(verb, "✦"))
	draw_string(_get_font(), c + Vector2(-15, tile_size * 0.40), "延%s%d" % [ico, ttl], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.94, 0.50))


func _draw_spawn_portals() -> void:
	var fnt := _get_font()
	for sp in state.pending_spawns:
		if not state.in_bounds(sp.pos):
			continue
		var c := _tile_center(sp.pos)
		var r := _tile_rect(sp.pos)
		var pulse := 0.5 + 0.5 * sin(anim_time * 4.8 + float(sp.pos.x + sp.pos.y))
		var blocked := state.body_at(sp.pos) != null
		var col := Color(1.0, 0.85, 0.28) if blocked else Color(0.96, 0.26, 0.54)
		draw_circle(c, tile_size * (0.29 + 0.05 * pulse), Color(col.r, col.g, col.b, 0.20 + 0.12 * pulse))
		draw_arc(c, tile_size * (0.35 + 0.04 * pulse), 0, TAU, 24, Color(col.r, col.g, col.b, 0.90), 2.4)
		draw_arc(c, tile_size * 0.22, anim_time * 2.4, anim_time * 2.4 + PI * 1.35, 16, Color(1.0, 0.74, 0.88, 0.82), 1.8)
		var edef: Dictionary = EWTypes.ENEMIES.get(sp.archetype, {})
		var sc: String = String(edef.get("short_code", "敵"))
		if blocked:
			var bpos := r.position + Vector2(tile_size * 0.16, -2)
			draw_rect(Rect2(bpos - Vector2(2, 10), Vector2(tile_size * 0.68, 13)), Color(0.14, 0.10, 0.03, 0.92), true)
			draw_string(fnt, bpos, "🛡堵門", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.92, 0.50))
		else:
			var tag_pos := r.position + Vector2(4, 14)
			draw_rect(Rect2(tag_pos - Vector2(2, 10), Vector2(tile_size - 8, 13)), Color(0.11, 0.04, 0.09, 0.88), true)
			draw_string(fnt, tag_pos, "裂隙·%s" % sc, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.68, 0.84))


func _draw_surface(p: Vector2i, c: EWState.Cell) -> void:
	var s := c.surface
	if s == null:
		return
	var r := _tile_rect(p).grow(-2.5)
	var fnt := _get_font()
	var has_body := state.body_at(p) != null

	if s.substance == EWTypes.Substance.WATER:
		if s.phase == 0:
			var wcol := Color(0.10, 0.44, 0.80, 0.72) if s.blight == 0 else Color(0.16, 0.58, 0.34, 0.76)
			draw_rect(r, wcol, true)
			draw_rect(r, Color(0.45, 0.82, 1.0, 0.48) if s.blight == 0 else Color(0.55, 0.96, 0.45, 0.55), false, 1.4)
			var wave_off := sin(anim_time * 3.0 + float(p.x + p.y)) * 2.8
			draw_line(r.position + Vector2(8, r.size.y * 0.34 + wave_off), r.position + Vector2(r.size.x - 10, r.size.y * 0.34 - wave_off),
				Color(0.65, 0.92, 1.0, 0.52), 1.7)
			draw_line(r.position + Vector2(12, r.size.y * 0.68 - wave_off), r.position + Vector2(r.size.x - 8, r.size.y * 0.68 + wave_off),
				Color(0.65, 0.92, 1.0, 0.40), 1.4)
			if s.spark == 1:
				_draw_crackling_border(r, Color(1.0, 0.92, 0.25))
				if not has_body:
					draw_string(fnt, r.position + Vector2(4, r.size.y - 4), "⚡電水", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.96, 0.42))
			elif s.blight == 1 and not has_body:
				draw_string(fnt, r.position + Vector2(4, r.size.y - 4), "☣蝕水", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.70, 1.0, 0.50))
		elif s.phase == -1:
			var is_thin := s.ice_decay_pulses == 1 and state.ambient_temp != EWTypes.AmbientTemp.FROST
			var icol := Color(0.52, 0.86, 0.98, 0.56 if is_thin else 0.78)
			draw_rect(r, icol, true)
			# Specular glass sheen polygon
			var sheen := PackedVector2Array([
				r.position + Vector2(3, 3), r.position + Vector2(r.size.x * 0.55, 3),
				r.position + Vector2(3, r.size.y * 0.42),
			])
			draw_colored_polygon(sheen, Color(1.0, 1.0, 1.0, 0.20 if is_thin else 0.30))
			draw_rect(r, Color(0.86, 0.98, 1.0, 0.68 if is_thin else 0.94), false, 1.5 if is_thin else 2.2)
			draw_line(r.position + Vector2(8, 10), r.position + Vector2(r.size.x * 0.56, r.size.y * 0.48), Color(1, 1, 1, 0.62), 1.4)
			draw_line(r.position + Vector2(r.size.x * 0.56, r.size.y * 0.48), r.position + Vector2(r.size.x - 8, r.size.y * 0.28), Color(1, 1, 1, 0.45), 1.2)
			draw_line(r.position + Vector2(r.size.x * 0.30, r.size.y - 8), r.position + Vector2(r.size.x * 0.56, r.size.y * 0.48), Color(1, 1, 1, 0.45), 1.2)
			if s.spark == 1:
				var glow := 0.7 + 0.3 * sin(anim_time * 5.5)
				draw_circle(r.get_center(), 11.0, Color(1.0, 0.86, 0.22, 0.52 * glow))
				if not has_body:
					draw_string(fnt, r.position + Vector2(4, r.size.y - 4), "⚡封雷", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.97, 0.45))
			elif s.blight == 1:
				draw_circle(r.get_center(), 10.0, Color(0.45, 0.96, 0.36, 0.50))
				if not has_body:
					draw_string(fnt, r.position + Vector2(4, r.size.y - 4), "☣封蝕", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.75, 1.0, 0.52))
			elif not has_body:
				draw_string(fnt, r.position + Vector2(4, r.size.y - 4), "薄冰" if is_thin else "冰滑", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.08, 0.22, 0.36))
	else:
		if s.phase == 0:
			draw_rect(r, Color(0.20, 0.13, 0.09, 0.88), true)
			draw_rect(r, Color(0.76, 0.54, 0.26, 0.72), false, 1.5)
			draw_arc(r.get_center(), tile_size * 0.22, 0.2, 2.3, 12, Color(0.88, 0.68, 0.38, 0.52), 2.1)
			draw_arc(r.get_center() + Vector2(-4, -3), tile_size * 0.14, 3.4, 5.2, 10, Color(0.58, 0.44, 0.76, 0.38), 1.6)
			if not has_body:
				draw_string(fnt, r.position + Vector2(4, r.size.y - 4), "油滑", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.95, 0.78, 0.45))
		elif s.phase == -1:
			draw_rect(r, Color(0.48, 0.35, 0.15, 0.88), true)
			draw_rect(r, Color(0.86, 0.70, 0.34), false, 1.8)
			for k in range(3):
				var ox := r.position.x + 12.0 + float(k) * (r.size.x * 0.26)
				draw_line(Vector2(ox, r.position.y + 8), Vector2(ox - 8, r.end.y - 16), Color(0.28, 0.19, 0.08, 0.42), 1.6)
			if not has_body:
				draw_string(fnt, r.position + Vector2(4, r.size.y - 4), "黏脂", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.90, 0.58))
		elif s.phase == 1:
			draw_rect(r, Color(0.78, 0.22, 0.06, 0.82), true)
			draw_rect(r, Color(1.0, 0.58, 0.16, 0.85), false, 1.6)
			_draw_flame_fx(r)
			_draw_pips(r.position + Vector2(4, r.size.y - 8), s.fuel, maxi(2, EWState.get_effective_blaze_fuel(state)), Color(1.0, 0.88, 0.32))


func _draw_flame_fx(r: Rect2) -> void:
	var c := r.get_center()
	for i in range(3):
		var phase := anim_time * 8.2 + float(i) * 2.1
		var fx_x := c.x + (float(i - 1) * tile_size * 0.19)
		var fh := tile_size * (0.24 + 0.09 * sin(phase))
		var base_y := r.end.y - 6.0
		var tip := Vector2(fx_x + sin(phase * 1.3) * 3.0, base_y - fh)
		draw_colored_polygon(PackedVector2Array([Vector2(fx_x - 8, base_y), tip, Vector2(fx_x + 8, base_y)]),
			Color(1.0, 0.44 + 0.14 * float(i), 0.10, 0.88))
		var inner_tip := Vector2(fx_x + sin(phase * 1.5) * 1.8, base_y - fh * 0.58)
		draw_colored_polygon(PackedVector2Array([Vector2(fx_x - 4, base_y), inner_tip, Vector2(fx_x + 4, base_y)]),
			Color(1.0, 0.92, 0.45, 0.85))


func _draw_crackling_border(r: Rect2, col: Color) -> void:
	var alpha := 0.65 + 0.35 * sin(anim_time * 10.5)
	draw_rect(r, Color(col.r, col.g, col.b, alpha), false, 2.5)


# ==============================================================================
# BODY TOKENS, VECTOR EMBLEMS, DIEGETIC STATUSES & LIVE HP-BAR DELTA
# ==============================================================================

func _draw_body(p: Vector2i, b: EWState.BodyEntity, preview_next_st: EWState) -> void:
	var v_off := fx.get_visual_offset(b.id)
	var pop := fx.get_scale_pop(b.id)
	var flash_a := fx.get_flash_alpha(b.id)
	var r := _tile_rect(p)
	r.position += v_off
	var center := r.get_center() + Vector2(0, 2.0)
	var rad := tile_size * 0.315 * pop
	var fnt := _get_font()
	var traits := EWState.get_body_traits(b)
	var eff_coat := EWState.get_effective_coating(b)
	var eff_w := EWState.get_effective_weight(b)

	# Grounded contact shadow
	draw_circle(center + Vector2(0, 5), rad * 0.96, Color(0, 0, 0, 0.50))

	# Selected hero rotating occult aura
	if b.id == selected_hero_id:
		var pulse := 1.0 + 0.06 * sin(anim_time * 6.0)
		draw_arc(center, rad * 1.26 * pulse, 0, TAU, 32, Color(1.0, 0.88, 0.42, 0.96), 2.8)
		draw_arc(center, rad * 1.38, anim_time * 1.2, anim_time * 1.2 + PI * 0.7, 14, Color(1.0, 0.94, 0.65, 0.55), 1.4)
		draw_arc(center, rad * 1.38, anim_time * 1.2 + PI, anim_time * 1.2 + PI * 1.7, 14, Color(1.0, 0.94, 0.65, 0.55), 1.4)

	# Diegetic Coating Halo (WET aqua vs OILED amber droplets)
	if eff_coat == EWTypes.Coating.WET:
		draw_arc(center, rad * 1.11, 0, TAU, 24, Color(0.32, 0.78, 1.0, 0.90), 2.2)
		draw_circle(center + Vector2(-rad * 0.85, rad * 0.68), 3.0, Color(0.48, 0.88, 1.0, 0.92))
	elif eff_coat == EWTypes.Coating.OILED:
		draw_arc(center, rad * 1.11, 0, TAU, 24, Color(0.95, 0.64, 0.22, 0.92), 2.4)
		draw_circle(center + Vector2(rad * 0.82, rad * 0.65), 3.2, Color(0.96, 0.68, 0.24, 0.95))

	# Diegetic Magnetized / Charged / Temp Metallic arcs
	if EWState.is_magnetized(b):
		var mp := 1.0 + 0.09 * sin(anim_time * 8.5)
		draw_arc(center, rad * 1.20 * mp, 0, TAU, 24, Color(0.38, 0.94, 1.0, 0.96), 2.4)
	elif b.spark == 1:
		for si in range(4):
			var ang := anim_time * 5.0 + float(si) * PI * 0.5
			var p1 := center + Vector2(cos(ang), sin(ang)) * (rad * 0.96)
			var p2 := center + Vector2(cos(ang + 0.18), sin(ang + 0.18)) * (rad * 1.28)
			draw_line(p1, p2, Color(1.0, 0.94, 0.30, 0.94), 2.0)
	if b.temp_metallic_rounds > 0:
		draw_arc(center, rad * 1.15, 0, TAU, 16, Color(0.82, 0.70, 1.0, 0.92), 2.0)

	# Token geometry & faction vector silhouette
	if b.faction == EWTypes.Faction.HERO:
		var fill := Color(0.16, 0.40, 0.78)
		var accent := Color(0.55, 0.88, 1.0, 0.36)
		if b.archetype == "FROST_ALCHEMIST":
			fill = Color(0.12, 0.54, 0.68)
			accent = Color(0.68, 0.98, 1.0, 0.38)
		elif b.archetype == "PYRO_GALE":
			fill = Color(0.76, 0.30, 0.14)
			accent = Color(1.0, 0.80, 0.40, 0.36)
		if b.acted_this_turn:
			fill = fill.darkened(0.36)
		if flash_a > 0.0:
			fill = fill.lerp(Color.WHITE, flash_a * 0.82)
		var rim := Color(0.98, 0.86, 0.50) if not b.acted_this_turn else Color(0.52, 0.56, 0.64)
		_draw_polygon_circle(center, rad, 6, fill, rim, 2.6 if eff_w == EWTypes.WeightClass.HEAVY else 2.2)
		_draw_polygon_circle(center, rad * 0.78, 6, accent, Color(1, 1, 1, 0.16), 1.0)
		# Ready action pips right on hero token bottom-center (Move | Action)
		var mv_col := Color(0.45, 0.92, 1.0) if not b.moved_this_turn else Color(0.22, 0.25, 0.32)
		var ac_col := Color(1.0, 0.88, 0.38) if not b.acted_this_turn else Color(0.22, 0.25, 0.32)
		draw_circle(center + Vector2(-5.5, rad * 0.68), 2.6, mv_col)
		draw_circle(center + Vector2(5.5, rad * 0.68), 2.6, ac_col)
	elif b.faction == EWTypes.Faction.ENEMY:
		var is_boss := traits.has("UNSTOPPABLE")
		var fill := Color(0.68, 0.16, 0.22) if not is_boss else Color(0.48, 0.10, 0.34)
		if flash_a > 0.0:
			fill = fill.lerp(Color.WHITE, flash_a * 0.85)
		var rim := Color(1.0, 0.80, 0.30) if is_boss else (Color(0.80, 0.88, 0.96) if traits.has("METALLIC") else Color(1.0, 0.48, 0.48))
		var er := rad * (1.16 if is_boss else 1.02)
		if eff_w == EWTypes.WeightClass.HEAVY and not is_boss:
			_draw_polygon_circle(center, er * 1.07, 4, Color(0.18, 0.20, 0.26, 0.9), Color(0.65, 0.72, 0.82, 0.7), 1.2)
		_draw_polygon_circle(center, er, 8 if is_boss else 4, fill, rim, 3.2 if is_boss else 2.3)
		if is_boss:
			var phase_col := Color(0.38, 0.92, 1.0, 0.75) if state.round % 2 == 1 else Color(1.0, 0.56, 0.16, 0.75)
			draw_arc(center, er * 0.76, 0, TAU, 16, phase_col, 1.8)
	else:
		_draw_prop_token(center, rad, b, flash_a)

	# Diegetic Brittle Fracture Cracks
	if b.brittle_rounds > 0:
		var ccol := Color(1.0, 0.56, 0.84, 0.95)
		draw_line(center + Vector2(-rad * 0.62, -rad * 0.50), center + Vector2(-rad * 0.15, -rad * 0.10), ccol, 2.0)
		draw_line(center + Vector2(-rad * 0.15, -rad * 0.10), center + Vector2(-rad * 0.42, rad * 0.28), ccol, 1.6)
		draw_line(center + Vector2(rad * 0.52, -rad * 0.42), center + Vector2(rad * 0.16, -rad * 0.05), ccol, 1.6)

	# Diegetic Blight Spore Orbs (1 or 2)
	for bi in range(b.blight):
		var ang := anim_time * 3.4 + float(bi) * PI
		var sp_p := center + Vector2(cos(ang), sin(ang)) * (rad * 1.06)
		draw_circle(sp_p, 3.8, Color(0.45, 0.98, 0.34, 0.95))

	# Diegetic Burning Mini-Flames
	if b.burning_rounds > 0:
		var fl_off := sin(anim_time * 11.0) * 2.0
		var fp := center + Vector2(rad * 0.55, -rad * 0.58)
		draw_colored_polygon(PackedVector2Array([fp + Vector2(-4, 4), fp + Vector2(fl_off, -6), fp + Vector2(4, 4)]), Color(1.0, 0.55, 0.14, 0.95))

	# Diegetic Wax Root Clamp
	if b.rooted:
		draw_rect(Rect2(center + Vector2(-rad * 0.72, rad * 0.56), Vector2(rad * 1.44, 5.5)), Color(0.92, 0.74, 0.28, 0.95), true)

	# Diegetic Frozen Ice Prism
	if b.frozen:
		var fr := Rect2(center - Vector2(rad * 1.04, rad * 1.04), Vector2(rad * 2.08, rad * 2.08))
		draw_rect(fr, Color(0.56, 0.94, 1.0, 0.44), true)
		draw_rect(fr, Color(0.92, 1.0, 1.0, 0.95), false, 2.2)

	# Diegetic Stunned / Staggered Orbiting Stars
	if b.stunned or b.staggered:
		for si in range(2):
			var ang := anim_time * 5.8 + float(si) * PI
			var sp := center + Vector2(cos(ang) * rad * 0.58, -rad * 0.92 + sin(ang) * 2.5)
			draw_circle(sp, 3.1, Color(1.0, 0.94, 0.32, 0.96))

	# Crisp centered glyph
	var font_sz := 18 if tile_size >= 68.0 else (16 if tile_size >= 56.0 else 13)
	var g_sz := fnt.get_string_size(b.short_code, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz)
	var g_pos := center + Vector2(-g_sz.x * 0.5, font_sz * 0.34)
	draw_string(fnt, g_pos + Vector2(1, 1), b.short_code, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, Color(0, 0, 0, 0.65))
	draw_string(fnt, g_pos, b.short_code, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, Color.WHITE)

	# Top HP bar with Into-the-Breach style FLASHING damage/lethal delta!
	var bar_w := tile_size - 10.0
	var bar_pos := r.position + Vector2(5, 3)
	draw_rect(Rect2(bar_pos, Vector2(bar_w, 6.5)), Color(0.04, 0.05, 0.08, 0.94), true)
	var inner_w := bar_w - 2.0
	var hp_ratio := clampf(float(b.hp) / float(maxi(1, b.max_hp)), 0.0, 1.0)
	var hp_col := Color(0.30, 0.90, 0.54) if b.faction == EWTypes.Faction.HERO else (
		Color(0.34, 0.90, 0.98) if b.is_objective else Color(0.95, 0.30, 0.34)
	)
	var pred_hp := b.hp
	if preview_next_st != null:
		pred_hp = preview_next_st.bodies[b.id].hp if preview_next_st.bodies.has(b.id) else 0
	if pred_hp < b.hp:
		var remain_ratio := clampf(float(pred_hp) / float(maxi(1, b.max_hp)), 0.0, 1.0)
		draw_rect(Rect2(bar_pos + Vector2(1, 1), Vector2(inner_w * remain_ratio, 4.5)), hp_col, true)
		var blink := 0.55 + 0.45 * sin(anim_time * 16.0)
		var dmg_col := Color(1.0, 0.95, 0.36, blink) if b.faction == EWTypes.Faction.ENEMY else Color(1.0, 0.32, 0.42, blink)
		var dx0 := inner_w * remain_ratio
		draw_rect(Rect2(bar_pos + Vector2(1 + dx0, 1), Vector2(inner_w * (hp_ratio - remain_ratio), 4.5)), dmg_col, true)
	else:
		draw_rect(Rect2(bar_pos + Vector2(1, 1), Vector2(inner_w * hp_ratio, 4.5)), hp_col, true)

	# Top-left compact HP / Armor readout (strictly clear of top-right #N order badge)
	var stat_str := "%d" % b.hp
	if b.armor > 0:
		stat_str += "甲%d" % b.armor
	var st_sz := fnt.get_string_size(stat_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	draw_rect(Rect2(r.position + Vector2(4, 11), Vector2(st_sz.x + 5, 12)), Color(0.04, 0.05, 0.09, 0.84), true)
	draw_string(fnt, r.position + Vector2(6, 20), stat_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.96, 0.97, 1.0))

	# Compact bottom micro-badge strip (up to 4 items; critical effects are also shown diegetically above)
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
		var pill_r := Rect2(r.position + Vector2(4, tile_size - 15), Vector2(tile_size - 8, 12))
		draw_rect(pill_r, Color(0.04, 0.05, 0.09, 0.84), true)
		var bcol := Color(1.0, 0.90, 0.36) if (b.stunned or b.spark == 1) else (
			Color(1.0, 0.58, 0.82) if b.brittle_rounds > 0 else Color(0.78, 0.95, 1.0)
		)
		draw_string(fnt, pill_r.position + Vector2(3, 9.5), b_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, bcol)


func _draw_prop_token(center: Vector2, rad: float, b: EWState.BodyEntity, flash_a: float) -> void:
	var fill := Color(0.42, 0.48, 0.56)
	var rim := Color(0.78, 0.85, 0.94)
	if b.is_objective:
		fill = Color(0.14, 0.78, 0.92)
		rim = Color(0.86, 0.99, 1.0)
		if flash_a > 0.0:
			fill = fill.lerp(Color.WHITE, flash_a * 0.8)
		var pulse := 1.0 + 0.06 * sin(anim_time * 3.8)
		draw_circle(center, rad * 1.05 * pulse, Color(0.28, 0.90, 1.0, 0.22))
		_draw_polygon_circle(center, rad * 0.96, 6, fill, rim, 2.5)
		return
	if b.archetype == "OIL_BARREL":
		fill = Color(0.56, 0.26, 0.10); rim = Color(0.98, 0.66, 0.28)
	elif b.archetype == "WATER_TANK":
		fill = Color(0.14, 0.48, 0.74); rim = Color(0.62, 0.92, 1.0)
	elif b.archetype == "ICE_BLOCK":
		fill = Color(0.58, 0.92, 1.0); rim = Color.WHITE
	elif b.archetype == "IRON_SPIKE":
		fill = Color(0.46, 0.52, 0.62); rim = Color(0.85, 0.92, 1.0)
	if flash_a > 0.0:
		fill = fill.lerp(Color.WHITE, flash_a * 0.8)
	var pr := Rect2(center - Vector2(rad * 0.78, rad * 0.78), Vector2(rad * 1.56, rad * 1.56))
	draw_rect(pr, fill, true)
	draw_rect(pr, rim, false, 2.2)
	if b.archetype == "OIL_BARREL":
		draw_line(pr.position + Vector2(2, pr.size.y * 0.28), Vector2(pr.end.x - 2, pr.position.y + pr.size.y * 0.28), rim, 1.4)
		draw_line(pr.position + Vector2(2, pr.size.y * 0.72), Vector2(pr.end.x - 2, pr.position.y + pr.size.y * 0.72), rim, 1.4)
	elif b.archetype == "IRON_PILLAR":
		for off: Vector2 in [Vector2(4, 4), Vector2(-4, 4), Vector2(4, -4), Vector2(-4, -4)]:
			var rp := Vector2(pr.position.x if off.x > 0 else pr.end.x, pr.position.y if off.y > 0 else pr.end.y) + off
			draw_circle(rp, 1.8, rim)


func _draw_air(p: Vector2i, a: EWState.AirLayer) -> void:
	var r := _tile_rect(p)
	var c := r.get_center() + Vector2(sin(anim_time * 2.1 + float(p.x)) * 3.0, -4.0)
	var col := Color(0.84, 0.93, 0.99, 0.45)
	if a.kind == EWTypes.AirKind.SMOKE:
		col = Color(0.22, 0.19, 0.18, 0.74)
	elif a.blight == 1:
		col = Color(0.44, 0.94, 0.36, 0.52)
	elif a.spark == 1:
		col = Color(0.98, 0.92, 0.40, 0.52)
	draw_circle(c + Vector2(-10, 2), tile_size * 0.21, col)
	draw_circle(c + Vector2(10, 3), tile_size * 0.20, col)
	draw_circle(c + Vector2(0, -6), tile_size * 0.24, col)
	if a.kind == EWTypes.AirKind.SMOKE:
		var glow := 0.55 + 0.45 * sin(anim_time * 7.2 + float(p.x + p.y))
		draw_circle(c + Vector2(-6, -2), 2.8, Color(1.0, 0.52, 0.14, glow))
		draw_circle(c + Vector2(7, 4), 2.4, Color(1.0, 0.68, 0.20, glow))
	var label := "炭煙" if a.kind == EWTypes.AirKind.SMOKE else ("雷霧" if a.spark == 1 else ("瘴霧" if a.blight == 1 else "水霧"))
	var lcol := Color(1.0, 0.78, 0.42, 0.96) if a.kind == EWTypes.AirKind.SMOKE else Color(1, 1, 1, 0.92)
	var air_pos := r.position + (Vector2(4, tile_size - 24) if state.body_at(p) != null else Vector2(tile_size - 32, 18))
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
			var t := fmod(anim_time * 0.9 + float(x) * 0.23 + float(y) * 0.37, 1.0)
			var base := _tile_center(p) + wv * ((t - 0.5) * tile_size * 0.62)
			var alpha := sin(t * PI) * 0.34
			draw_line(base - wv * 9.5, base + wv * 9.5, Color(0.75, 0.92, 1.0, alpha), 1.5)


func _draw_tactical_highlights() -> void:
	var fnt := _get_font()
	if active_mode == "IDLE" and not sandbox_edit_mode:
		# Frictionless Smart-Move cues: subtle clickable blue tiles & gold -1 Flux adjacent steps!
		for p in smart_reachable_tiles.keys():
			var r := _tile_rect(p).grow(-2.5)
			draw_rect(r, Color(0.24, 0.74, 0.98, 0.11), true)
			draw_rect(r, Color(0.42, 0.86, 1.0, 0.36), false, 1.2)
		for p in smart_flux_tiles:
			var r := _tile_rect(p).grow(-3.0)
			draw_rect(r, Color(1.0, 0.84, 0.28, 0.11), true)
			_draw_corner_brackets(r, Color(1.0, 0.86, 0.34, 0.65), 7.0)
			if p == hovered_tile:
				draw_string(fnt, r.position + Vector2(4, r.size.y - 4), "靈步-1◆", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.92, 0.48))
		return

	if active_mode == "MOVE":
		for p in reachable_tiles.keys():
			var r := _tile_rect(p).grow(-2.0)
			draw_rect(r, Color(0.24, 0.74, 0.98, 0.26), true)
			draw_rect(r, Color(0.44, 0.88, 1.0, 0.78), false, 1.8)
	elif active_mode == "FLUX_SHIFT":
		for p in valid_targets:
			var r := _tile_rect(p).grow(-2.0)
			draw_rect(r, Color(0.98, 0.80, 0.28, 0.28), true)
			draw_rect(r, Color(1.0, 0.88, 0.36, 0.88), false, 2.0)
	elif active_mode in ["SKILL", "OVERWATCH", "REWRITE_LAW"]:
		var sk_col := Color(0.95, 0.76, 0.32)
		if active_mode == "OVERWATCH":
			sk_col = Color(1.0, 0.86, 0.32)
		elif active_mode == "REWRITE_LAW":
			sk_col = Color(0.86, 0.54, 1.0)
		elif EWTypes.SKILLS.has(active_skill_id):
			sk_col = EWTypes.SKILLS[active_skill_id]["color"]
		var is_arc := active_mode == "SKILL" and active_skill_id == "ARC_LANCE"
		for p in valid_targets:
			var r := _tile_rect(p).grow(-2.0)
			# Newcomer anti-whiff cue: gently dim insulated non-smoke tiles when aiming ARC_LANCE
			var is_dud := is_arc and not state.is_tile_conductive(p) and (
				state.cell_at(p).air == null or state.cell_at(p).air.kind != EWTypes.AirKind.SMOKE
			)
			var fa := 0.04 if is_dud else 0.18
			var ba := 0.20 if is_dud else 0.68
			draw_rect(r, Color(sk_col.r, sk_col.g, sk_col.b, fa), true)
			draw_rect(r, Color(sk_col.r, sk_col.g, sk_col.b, ba), false, 1.1 if is_dud else 1.6)
			if is_dud and p == hovered_tile:
				draw_string(fnt, r.position + Vector2(4, r.size.y - 4), "×絕緣", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.70, 0.74, 0.82, 0.88))


# ==============================================================================
# SEMANTIC ENEMY INTENT TELEGRAPHS (NO BOGUS DIAGONAL ARROWS, NO OVERLAP!)
# ==============================================================================

func _draw_enemy_intent_lanes(prev_state: EWState) -> void:
	var fnt := _get_font()
	for idx in range(state.intents.size()):
		var it := state.intents[idx]
		var now_prev: Dictionary = _intent_now_cache[idx]
		var after_prev: Dictionary = _intent_after_cache[idx]

		# Honest Boss Phase-A Magnet Pull chevrons (shown even when staggered)
		for pl: Dictionary in now_prev.get("pull_targets", []):
			var pf: Vector2i = pl.get("from", Vector2i(-1, -1))
			var pt: Vector2i = pl.get("to", Vector2i(-1, -1))
			if state.in_bounds(pf) and state.in_bounds(pt) and pf != pt:
				_draw_arrow(_tile_center(pf), _tile_center(pt), Color(0.38, 0.94, 1.0, 0.88), 2.5)
				draw_string(fnt, _tile_rect(pf).position + Vector2(4, -2), "磁吸!", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.55, 0.96, 1.0))

		if not bool(now_prev.get("active", false)):
			if bool(now_prev.get("partial_vent", false)):
				for op: Vector2i in now_prev.get("oil_tiles", []):
					var or_r := _tile_rect(op).grow(-6.0)
					draw_rect(or_r, Color(0.88, 0.56, 0.18, 0.24), true)
					draw_rect(or_r, Color(0.98, 0.70, 0.24, 0.86), false, 1.6)
			continue

		var will_cancel: bool = (prev_state != null and not bool(after_prev.get("active", true)))
		var tiles: Array = now_prev["tiles"]
		var origin: Vector2i = now_prev["origin"]
		var fill_col := Color(0.32, 0.92, 0.54, 0.30) if will_cancel else Color(0.96, 0.22, 0.28, 0.22)
		var line_col := Color(0.36, 0.96, 0.58, 0.88) if will_cancel else Color(1.0, 0.36, 0.40, 0.86)

		match it.kind:
			EWTypes.IntentKind.WIND_SHIFT:
				var g_col := Color(0.35, 0.95, 0.55, 0.78) if will_cancel else Color(0.45, 0.90, 1.0, 0.62)
				var wdv := Vector2(EWTypes.dir_vec(it.dir))
				for tp in tiles:
					var tc := _tile_center(tp)
					_draw_arrow(tc - wdv * 9.0, tc + wdv * 11.0, g_col, 1.8)
			EWTypes.IntentKind.RANGED_SNIPE:
				for tp in tiles:
					draw_rect(_tile_rect(tp).grow(-7.0), Color(line_col.r, line_col.g, line_col.b, 0.14), true)
				if not tiles.is_empty():
					var p0 := _tile_center(origin)
					var p1 := _tile_center(tiles[tiles.size() - 1])
					draw_line(p0, p1, Color(line_col.r, line_col.g, line_col.b, 0.42), 4.0, true)
					draw_line(p0, p1, line_col, 2.0, true)
					var travel := fmod(anim_time * 1.8, 1.0)
					draw_circle(p0.lerp(p1, travel), 3.0, Color(1.0, 0.85, 0.85, 0.90))
					var last_tp: Vector2i = tiles[tiles.size() - 1]
					if state.body_at(last_tp) != null:
						draw_arc(p1, tile_size * 0.36, 0, TAU, 24, line_col, 2.4)
			EWTypes.IntentKind.CHANNEL_ARC:
				# Authentic orthogonal conductive network arcs (NEVER diagonal wall-piercing arrow!)
				var arc_col := Color(0.36, 0.96, 0.58, 0.85) if will_cancel else Color(1.0, 0.62, 0.28, 0.88)
				for tp in tiles:
					var r := _tile_rect(tp).grow(-4.0)
					draw_rect(r, Color(arc_col.r, arc_col.g, arc_col.b, 0.18), true)
					draw_rect(r, Color(arc_col.r, arc_col.g, arc_col.b, 0.72), false, 1.6)
				for pair: Array in now_prev.get("arc_edges", []):
					if pair.size() == 2:
						var a_px := _tile_center(pair[0])
						var b_px := _tile_center(pair[1])
						var perp := (b_px - a_px).orthogonal().normalized() * (sin(anim_time * 12.0 + float((pair[0] as Vector2i).x)) * 3.5)
						var mid := (a_px + b_px) * 0.5 + perp
						draw_polyline(PackedVector2Array([a_px, mid, b_px]), arc_col, 2.2, true)
			EWTypes.IntentKind.BOSS_MAGNET_SLAM:
				# Pulsing 3x3 shockwave perimeter (NO misleading diagonal arrow to corner!)
				var pulse := 0.72 + 0.28 * sin(anim_time * 5.0)
				for tp in tiles:
					var r := _tile_rect(tp).grow(-3.5)
					draw_rect(r, Color(fill_col.r, fill_col.g, fill_col.b, fill_col.a * pulse), true)
					draw_rect(r, Color(line_col.r, line_col.g, line_col.b, 0.75), false, 1.8)
				var outer_tl := _tile_rect(origin).position - Vector2(tile_size, tile_size)
				var ring_r := Rect2(outer_tl, Vector2(tile_size * 3.0, tile_size * 3.0)).grow(-2.0)
				_draw_corner_brackets(ring_r, Color(line_col.r, line_col.g, line_col.b, 0.92 * pulse), 16.0)
				draw_arc(_tile_center(origin), tile_size * (0.95 + 0.12 * pulse), 0, TAU, 36, Color(line_col.r, line_col.g, line_col.b, 0.42), 2.0)
			EWTypes.IntentKind.BOSS_VENT_ERUPTION:
				var vcol := Color(0.35, 0.95, 0.55, 0.30) if will_cancel else Color(1.0, 0.48, 0.12, 0.30)
				var vline := Color(0.35, 0.95, 0.55, 0.90) if will_cancel else Color(1.0, 0.68, 0.20, 0.92)
				for tp in tiles:
					var r := _tile_rect(tp).grow(-4.0)
					draw_rect(r, vcol, true)
					draw_rect(r, vline, false, 1.9)
				for op: Vector2i in now_prev.get("oil_tiles", []):
					draw_circle(_tile_rect(op).position + Vector2(10, tile_size - 10), 3.4, Color(0.95, 0.68, 0.22, 0.90))
			EWTypes.IntentKind.FIREBOMB:
				for tp in tiles:
					var r := _tile_rect(tp).grow(-4.0)
					draw_rect(r, Color(1.0, 0.42, 0.14, 0.28), true)
					draw_rect(r, line_col, false, 2.0)
					_draw_parabolic_arc(_tile_center(origin), _tile_center(tp), line_col, 2.2)
			EWTypes.IntentKind.BUILD_WALL:
				for tp in tiles:
					var r := _tile_rect(tp).grow(-7.0)
					draw_rect(r, Color(0.62, 0.42, 0.22, 0.28), true)
					draw_rect(r, Color(0.92, 0.72, 0.40, 0.88), false, 2.0)
					draw_line(r.position, r.end, Color(0.92, 0.72, 0.40, 0.45), 1.4)
			_:
				# CHARGE / MELEE_LINE directional lane
				for tp in tiles:
					var r := _tile_rect(tp).grow(-4.0)
					draw_rect(r, fill_col, true)
					draw_rect(r, line_col, false, 1.8)
				if not tiles.is_empty():
					_draw_arrow(_tile_center(origin), _tile_center(tiles[tiles.size() - 1]), line_col, 2.6)

		# Redirected intent preview (gold highlight when hovering a shove/pull that changes trajectory!)
		if prev_state != null and bool(after_prev.get("active", false)):
			var new_tiles: Array = after_prev["tiles"]
			var new_origin: Vector2i = after_prev["origin"]
			if (new_origin != origin or new_tiles != tiles) and not new_tiles.is_empty():
				for ntp in new_tiles:
					var nr := _tile_rect(ntp).grow(-5.0)
					draw_rect(nr, Color(1.0, 0.80, 0.18, 0.30), true)
					draw_rect(nr, Color(1.0, 0.88, 0.28, 0.95), false, 2.2)
				if it.kind in [EWTypes.IntentKind.CHARGE, EWTypes.IntentKind.MELEE_LINE, EWTypes.IntentKind.RANGED_SNIPE]:
					_draw_arrow(_tile_center(new_origin), _tile_center(new_tiles[new_tiles.size() - 1]), Color(1.0, 0.90, 0.28), 3.0)


func _draw_enemy_intent_badges(prev_state: EWState) -> void:
	var fnt := _get_font()
	for idx in range(state.intents.size()):
		var it := state.intents[idx]
		var now_prev: Dictionary = _intent_now_cache[idx]
		var after_prev: Dictionary = _intent_after_cache[idx]
		if not state.bodies.has(it.enemy_id):
			continue
		var ep: Vector2i = state.bodies[it.enemy_id].pos
		var r := _tile_rect(ep)
		r.position += fx.get_visual_offset(it.enemy_id)

		if not bool(now_prev.get("active", false)):
			var partial_boss := bool(now_prev.get("partial_pull", false)) or bool(now_prev.get("partial_vent", false))
			var done_tag := "✓破招" if partial_boss else "✓"
			var d_sz := fnt.get_string_size(done_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
			var bp := r.position + Vector2(tile_size - d_sz.x - 6, 11)
			draw_rect(Rect2(bp, Vector2(d_sz.x + 4, 12)), Color(0.06, 0.22, 0.12, 0.92), true)
			draw_string(fnt, bp + Vector2(2, 9.5), done_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.42, 0.98, 0.62))
			continue

		var will_cancel: bool = (prev_state != null and not bool(after_prev.get("active", true)))
		# Clean top-right circular order badge (strictly below the HP bar and right of HP text!)
		var badge_c := r.position + Vector2(tile_size - 12.5, 19.0)
		var is_wind := it.kind == EWTypes.IntentKind.WIND_SHIFT
		var b_fill := Color(0.16, 0.66, 0.34) if will_cancel else (Color(0.16, 0.50, 0.68) if is_wind else Color(0.84, 0.16, 0.24))
		draw_circle(badge_c, 8.5, Color(0.04, 0.05, 0.08, 0.9))
		draw_circle(badge_c, 7.6, b_fill)
		var ord_str := "#%d" % it.order
		var o_sz := fnt.get_string_size(ord_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
		draw_string(fnt, badge_c + Vector2(-o_sz.x * 0.5, 3.2), ord_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
		if is_wind:
			var wtag := "風%s" % EWTypes.DIR_ARROWS[it.dir]
			draw_rect(Rect2(r.position + Vector2(tile_size - 26, tile_size - 28), Vector2(22, 12)), Color(0.10, 0.32, 0.46, 0.92), true)
			draw_string(fnt, r.position + Vector2(tile_size - 24, tile_size - 19), wtag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.82, 0.98, 1.0))
		if will_cancel:
			var cp := r.position + Vector2(4, -3)
			draw_rect(Rect2(cp - Vector2(2, 10), Vector2(42, 12)), Color(0.05, 0.22, 0.11, 0.92), true)
			draw_string(fnt, cp, "✓化解!", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.42, 1.0, 0.62))


func _draw_pulse_preview_arrows() -> void:
	if pulse_preview_result.is_empty() or not bool(pulse_preview_result.get("valid", false)):
		return
	var events: Array = pulse_preview_result.get("events", [])
	var next_st: EWState = pulse_preview_result["state"]
	var fnt := _get_font()
	for ev in events:
		var et: String = String(ev.get("type", ""))
		match et:
			"FLOW":
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				if state.in_bounds(fp) and state.in_bounds(tp):
					_draw_arrow(_tile_center(fp), _tile_center(tp), Color(0.28, 0.80, 1.0, 0.92), 3.0)
			"AIR_MOVE":
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				if state.in_bounds(fp) and state.in_bounds(tp):
					_draw_arrow(_tile_center(fp), _tile_center(tp), Color(0.82, 0.96, 1.0, 0.88), 2.4)
			"FIRE_SPREAD":
				var p: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if state.in_bounds(p):
					var r := _tile_rect(p).grow(-4.0)
					draw_rect(r, Color(1.0, 0.45, 0.12, 0.34), true)
					draw_rect(r, Color(1.0, 0.64, 0.22, 0.95), false, 2.2)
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
			var pos := _tile_rect(old_b.pos).position + Vector2(4, 34)
			draw_rect(Rect2(pos - Vector2(2, 10), Vector2(tile_size - 8, 13)), Color(0.78, 0.20, 0.08, 0.92), true)
			draw_string(fnt, pos, "脈搏致死!", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.95, 0.7))
		else:
			var new_b: EWState.BodyEntity = next_st.bodies[bid]
			if new_b.hp < old_b.hp:
				var pos := _tile_rect(old_b.pos).position + Vector2(4, 34)
				draw_rect(Rect2(pos - Vector2(2, 10), Vector2(44, 13)), Color(0.20, 0.11, 0.06, 0.90), true)
				draw_string(fnt, pos, "脈搏-%d" % (old_b.hp - new_b.hp), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.74, 0.36))


func _draw_live_preview() -> void:
	var events: Array = preview_result.get("events", [])
	var next_st: EWState = preview_result["state"]
	var fnt := _get_font()

	for ev in events:
		var et: String = String(ev.get("type", ""))
		match et:
			"MOVE":
				var path: Array = ev.get("path", [])
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				if path.size() > 1 and state.in_bounds(fp):
					var pts := PackedVector2Array([_tile_center(fp)])
					for step_p in path:
						if step_p is Vector2i:
							pts.append(_tile_center(step_p))
					draw_polyline(pts, Color(0.45, 0.92, 1.0, 0.92), 3.0, true)
					draw_circle(pts[pts.size() - 1], 6.5, Color(0.45, 0.94, 1.0, 0.95))
				else:
					var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
					if state.in_bounds(fp) and state.in_bounds(tp) and fp != tp:
						var is_shift := String(preview_cmd.get("type", "")) == "FLUX_SHIFT"
						var col := Color(1.0, 0.88, 0.34, 0.95) if is_shift else Color(0.45, 0.92, 1.0, 0.92)
						_draw_arrow(_tile_center(fp), _tile_center(tp), col, 3.2)
			"PUSH", "MAGNET_SNAP":
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				if state.in_bounds(fp) and state.in_bounds(tp) and fp != tp:
					var col := Color(0.45, 0.95, 1.0, 0.94) if et == "MAGNET_SNAP" else Color(1.0, 0.92, 0.35, 0.94)
					_draw_arrow(_tile_center(fp), _tile_center(tp), col, 3.4)
					draw_circle(_tile_center(tp), 6.5, col)
			"SHARD_WAVE":
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				if state.in_bounds(fp) and state.in_bounds(tp):
					_draw_arrow(_tile_center(fp), _tile_center(tp), Color(0.68, 0.98, 1.0, 0.96), 3.6)
			"AIR_MOVE":
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				if state.in_bounds(fp) and state.in_bounds(tp):
					_draw_arrow(_tile_center(fp), _tile_center(tp), Color(0.76, 0.96, 1.0, 0.90), 2.8)
			"SURFACE":
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				var sp: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if state.in_bounds(fp) and state.in_bounds(tp):
					_draw_arrow(_tile_center(fp), _tile_center(tp), Color(0.32, 0.80, 1.0, 0.92), 2.8)
				elif state.in_bounds(sp):
					var sr := _tile_rect(sp).grow(-5.0)
					var is_oil := String(ev.get("substance", "")) == "OIL"
					var scol := Color(0.95, 0.65, 0.25, 0.90) if is_oil else Color(0.35, 0.84, 1.0, 0.90)
					draw_rect(sr, Color(scol.r, scol.g, scol.b, 0.24), true)
					draw_rect(sr, scol, false, 1.9)
			"TERRAIN_BREAK":
				var tp: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if state.in_bounds(tp):
					draw_rect(_tile_rect(tp).grow(-3.0), Color(1.0, 0.35, 0.25, 0.34), true)
					draw_rect(_tile_rect(tp).grow(-3.0), Color(1.0, 0.54, 0.30, 0.96), false, 2.2)
			"FLASHOVER":
				for t in ev.get("tiles", []):
					if t is Vector2i:
						draw_rect(_tile_rect(t).grow(-3), Color(1.0, 0.45, 0.12, 0.30), true)
						draw_rect(_tile_rect(t).grow(-3), Color(1.0, 0.68, 0.20, 0.94), false, 2.1)
			"OVERLOAD", "SPARK_CHARGE":
				var col := Color(1.0, 0.92, 0.28, 0.94) if et == "OVERLOAD" else Color(0.48, 0.90, 1.0, 0.86)
				for t in ev.get("tiles", []):
					if t is Vector2i:
						draw_rect(_tile_rect(t).grow(-3), Color(col.r, col.g, col.b, 0.22), true)
				var edges: Array = ev.get("edges", [])
				if not edges.is_empty():
					for pair: Array in edges:
						if pair.size() == 2:
							draw_line(_tile_center(pair[0]), _tile_center(pair[1]), col, 2.4, true)
				else:
					var org: Vector2i = ev.get("pos", Vector2i(-1, -1))
					for t in ev.get("tiles", []):
						if t is Vector2i and t != org:
							draw_line(_tile_center(org), _tile_center(t), col, 2.2, true)

	# Body impact callout pills
	for bid in state.bodies.keys():
		var old_b: EWState.BodyEntity = state.bodies[bid]
		if not next_st.bodies.has(bid):
			var pos := _tile_rect(old_b.pos).position + Vector2(4, -3)
			draw_rect(Rect2(pos - Vector2(2, 12), Vector2(tile_size - 4, 15)), Color(0.76, 0.10, 0.16, 0.95), true)
			draw_string(fnt, pos, "☠ 擊殺!", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.96, 0.72))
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
				var t_sz := fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
				var pos := _tile_rect(new_b.pos).position + Vector2(2, -3)
				var pw := maxf(t_sz.x + 8.0, 40.0)
				draw_rect(Rect2(pos - Vector2(2, 12), Vector2(pw, 15)), Color(0.06, 0.08, 0.14, 0.95), true)
				var border_c := Color(1.0, 0.42, 0.45) if old_b.faction == EWTypes.Faction.HERO else Color(1.0, 0.86, 0.30)
				draw_rect(Rect2(pos - Vector2(2, 12), Vector2(pw, 15)), border_c, false, 1.3)
				var txt_c := Color(1.0, 0.94, 0.46) if old_b.faction != EWTypes.Faction.HERO else Color(1.0, 0.72, 0.74)
				draw_string(fnt, pos + Vector2(1, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, txt_c)

	# Dual-Layer Beat 3 Peek: subtle warning if this Beat 2 move causes a Beat 3 kill/burn!
	if not secondary_pulse_result.is_empty() and bool(secondary_pulse_result.get("valid", false)):
		var post_p: EWState = secondary_pulse_result["state"]
		for bid in next_st.bodies.keys():
			var b2: EWState.BodyEntity = next_st.bodies[bid]
			if not post_p.bodies.has(bid):
				var pp := _tile_rect(b2.pos).position + Vector2(4, tile_size - 2)
				var is_ally := b2.faction == EWTypes.Faction.HERO or b2.is_objective
				draw_rect(Rect2(pp - Vector2(2, 10), Vector2(56, 12)), Color(0.75, 0.14, 0.14, 0.90) if is_ally else Color(0.45, 0.22, 0.04, 0.90), true)
				draw_string(fnt, pp, "⚠脈搏亡" if is_ally else "🔥脈搏斬", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.92, 0.62))
			elif (b2.faction == EWTypes.Faction.HERO or b2.is_objective) and (post_p.bodies[bid] as EWState.BodyEntity).hp < b2.hp:
				var diff: int = b2.hp - (post_p.bodies[bid] as EWState.BodyEntity).hp
				var pp := _tile_rect(b2.pos).position + Vector2(4, tile_size - 2)
				draw_rect(Rect2(pp - Vector2(2, 10), Vector2(52, 12)), Color(0.55, 0.12, 0.12, 0.90), true)
				draw_string(fnt, pp, "⚠脈搏-%d" % diff, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.78, 0.76))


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
		draw_circle(p_from.lerp(p_to, fmod(anim_time * 1.4, 1.0)), 4.5, Color(1.0, 0.96, 0.65, 0.92))
	for p in tutorial_focus_tiles:
		if not state.in_bounds(p):
			continue
		var r := _tile_rect(p)
		draw_rect(r.grow(-2.0), Color(1.0, 0.86, 0.24, 0.14 + 0.12 * pulse), true)
		draw_rect(r.grow(-2.0), gold, false, 3.0)
		draw_rect(r.grow(1.5 + pulse * 4.5), Color(1.0, 0.88, 0.30, 0.52 * (1.0 - pulse * 0.55)), false, 2.0)
	if tutorial_focus_label != "" and not tutorial_focus_tiles.is_empty():
		var first_p := tutorial_focus_tiles[0]
		if state.in_bounds(first_p):
			var fnt := _get_font()
			var r0 := _tile_rect(first_p)
			var txt := "✦ " + tutorial_focus_label
			var t_sz := fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			var pill_w := maxf(84.0, t_sz.x + 16.0)
			var pill_h := 22.0
			var px := clampf(r0.position.x + (r0.size.x - pill_w) * 0.5, 4.0, maxf(4.0, size.x - pill_w - 4.0))
			var py := r0.position.y - pill_h - 6.0 - pulse * 3.0
			if py < 4.0:
				py = r0.end.y + 6.0 + pulse * 3.0
			var pill_r := Rect2(Vector2(px, py), Vector2(pill_w, pill_h))
			draw_rect(pill_r, Color(0.06, 0.08, 0.13, 0.96), true)
			draw_rect(pill_r, gold, false, 1.8)
			draw_string(fnt, Vector2(px + 8.0, py + 15.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.94, 0.52))


# ==============================================================================
# VECTOR PRIMITIVES
# ==============================================================================

func _draw_corner_brackets(r: Rect2, col: Color, length: float) -> void:
	var l := minf(length, minf(r.size.x, r.size.y) * 0.4)
	draw_line(r.position, r.position + Vector2(l, 0), col, 2.0)
	draw_line(r.position, r.position + Vector2(0, l), col, 2.0)
	draw_line(Vector2(r.end.x, r.position.y), Vector2(r.end.x - l, r.position.y), col, 2.0)
	draw_line(Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.position.y + l), col, 2.0)
	draw_line(Vector2(r.position.x, r.end.y), Vector2(r.position.x + l, r.end.y), col, 2.0)
	draw_line(Vector2(r.position.x, r.end.y), Vector2(r.position.x, r.end.y - l), col, 2.0)
	draw_line(r.end, r.end - Vector2(l, 0), col, 2.0)
	draw_line(r.end, r.end - Vector2(0, l), col, 2.0)


func _draw_parabolic_arc(from_px: Vector2, to_px: Vector2, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	var mid := (from_px + to_px) * 0.5 + Vector2(0, -minf(46.0, from_px.distance_to(to_px) * 0.30))
	for i in range(13):
		var t := float(i) / 12.0
		var u := 1.0 - t
		pts.append(u * u * from_px + 2.0 * u * t * mid + t * t * to_px)
	draw_polyline(pts, col, width, true)
	draw_circle(to_px, 4.5, col)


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
	draw_colored_polygon(PackedVector2Array([
		to_px - dir * 3.0,
		end_p - dir * 6.0 + perp * 6.5,
		end_p - dir * 6.0 - perp * 6.5,
	]), col)


func _draw_pips(origin: Vector2, current: int, maximum: int, col: Color) -> void:
	for i in range(maximum):
		var r := Rect2(origin + Vector2(float(i) * 9.0, 0), Vector2(6, 4))
		draw_rect(r, col if i < current else Color(0.15, 0.17, 0.22), true)
