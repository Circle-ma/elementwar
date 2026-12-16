class_name BoardView
extends Control

## ELEMENT WARS - Thin Tactical Board Input, Layout & Frame-Snapshot Controller
## Contains ZERO inline art/drawing code: delegates all rendering to a swappable EWBoardSkin
## configured by an EWVisualPack and transient EWBoardFX state.
## Swap art anytime via set_visual_pack(pack) (incremental textures/palette) or set_skin(skin).

signal tile_hovered(coord: Vector2i)
signal tile_clicked(coord: Vector2i, button_index: int)
signal tile_drag_painted(coord: Vector2i, button_index: int)
signal tile_drag_aimed(coord: Vector2i, dir: int)
signal tile_drag_released(coord: Vector2i, dir: int)
signal aim_cycle_requested(step: int)

var state: EWState = null
var preview_result: Dictionary = {}
var preview_cmd: Dictionary = {}
var secondary_pulse_result: Dictionary = {} # Beat 3 peek AFTER previewed Beat 2 action
var pulse_preview_result: Dictionary = {}
var show_pulse_preview: bool = false
var sandbox_edit_mode: bool = false
var sandbox_brush_label: String = ""

var selected_hero_id: String = ""
var active_enemy_id: String = "" # Highlighted during Beat 4 stepped #1 -> #N playback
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
var _orbit_dragging: bool = false
var _orbit_drag_btn: int = 0
var _right_press_pending: bool = false
var _right_press_pos: Vector2 = Vector2.ZERO
var _right_press_coord: Vector2i = Vector2i(-1, -1)

# Tutorial spotlight beacons & directional arrow
var tutorial_focus_tiles: Array[Vector2i] = []
var tutorial_focus_label: String = ""
var tutorial_arrow_from: Vector2i = Vector2i(-1, -1)
var tutorial_arrow_to: Vector2i = Vector2i(-1, -1)

# Pluggable Presentation Adapters
var ui_font: Font = null
var anim_time: float = 0.0
var fx: EWBoardFX = EWBoardFX.new()
var visual_pack: EWVisualPack = EWVisualPack.create_schematic()
var skin: EWBoardSkin = EWSchematicSkin.new()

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
var board_rect_px: Rect2 = Rect2()
var safe_rect: Rect2 = Rect2()
var dof_enabled: bool = false
var parallax_enabled: bool = true
var continuous_redraw: bool = true # Disabled automatically in minimal/wireframe idle mode
var event_text_formatter: Callable = Callable()
var _dirty_redraw: bool = true
var overlay_2d: Control = null

# Reusable read-only snapshot DTO & intent preview cache
var _frame: EWPresentationFrame = EWPresentationFrame.new()
var _cache_state_id: int = 0
var _cache_state_hash: int = 0
var _cache_prev_id: int = 0
var _intent_now_cache: Array[Dictionary] = []
var _intent_after_cache: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	overlay_2d = Control.new()
	overlay_2d.name = "BoardOverlay2D"
	overlay_2d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_2d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_2d.draw.connect(_on_overlay_draw)
	add_child(overlay_2d)
	if skin != null:
		skin.attach_to_view(self)
		skin.set_visual_options(dof_enabled, parallax_enabled)
		if safe_rect.size.x > 10.0:
			skin.set_safe_rect(safe_rect)
	move_child(overlay_2d, get_child_count() - 1)
	set_process(true)


func set_skin(new_skin: EWBoardSkin) -> void:
	if skin != null and is_inside_tree():
		skin.detach_from_view(self)
	skin = new_skin if new_skin != null else EWSchematicSkin.new()
	if is_inside_tree():
		skin.attach_to_view(self)
		skin.set_visual_options(dof_enabled, parallax_enabled)
		if safe_rect.size.x > 10.0:
			skin.set_safe_rect(safe_rect)
		if overlay_2d != null and overlay_2d.get_parent() == self:
			move_child(overlay_2d, get_child_count() - 1)
	mark_dirty()


func set_safe_rect(r: Rect2) -> void:
	safe_rect = r
	if skin != null:
		skin.set_safe_rect(r)
	mark_dirty()


func set_visual_options(use_dof: bool, use_parallax: bool) -> void:
	dof_enabled = use_dof
	parallax_enabled = use_parallax
	if skin != null:
		skin.set_visual_options(dof_enabled, parallax_enabled)
	mark_dirty()


func set_visual_pack(new_pack: EWVisualPack) -> void:
	visual_pack = new_pack if new_pack != null else EWVisualPack.create_schematic()
	mark_dirty()


func set_camera_orbit(yaw_offset_deg: float, zoom_factor: float) -> void:
	if skin != null and skin.has_method("set_camera_orbit"):
		skin.call("set_camera_orbit", yaw_offset_deg, zoom_factor)
		mark_dirty()


func adjust_camera_orbit(delta_yaw_deg: float) -> void:
	if skin != null and skin.has_method("adjust_camera_orbit"):
		skin.call("adjust_camera_orbit", delta_yaw_deg)
		mark_dirty()


func adjust_camera_pitch(delta_pitch_deg: float) -> void:
	if skin != null and skin.has_method("adjust_camera_pitch"):
		skin.call("adjust_camera_pitch", delta_pitch_deg)
		mark_dirty()


func adjust_camera_zoom(delta_zoom: float) -> void:
	if skin != null and skin.has_method("adjust_camera_zoom"):
		skin.call("adjust_camera_zoom", delta_zoom)
		mark_dirty()


func adjust_camera_zoom_mult(mult: float) -> void:
	if skin != null and skin.has_method("adjust_camera_zoom_mult"):
		skin.call("adjust_camera_zoom_mult", mult)
		mark_dirty()


func pan_camera_screen(delta_px: Vector2) -> void:
	if skin != null and skin.has_method("pan_camera_screen"):
		skin.call("pan_camera_screen", delta_px)
		mark_dirty()


func _set_camera_dragging(active: bool) -> void:
	_orbit_dragging = active
	if skin != null and skin.has_method("set_camera_dragging"):
		skin.call("set_camera_dragging", active)


func reset_camera() -> void:
	if skin != null and skin.has_method("reset_camera"):
		skin.call("reset_camera")
		mark_dirty()


func set_focus_tile(coord: Vector2i) -> void:
	if skin != null and skin.has_method("set_focus_tile"):
		skin.call("set_focus_tile", coord)


func get_camera_orbit() -> Dictionary:
	if skin != null and skin.has_method("get_camera_orbit"):
		return skin.call("get_camera_orbit") as Dictionary
	return {"yaw_offset_deg": 0.0, "zoom_factor": 1.0, "focus_tile": Vector2i(-1, -1)}


func _process(delta: float) -> void:
	anim_time += delta
	_tick_camera_hotkeys(delta)
	var minimal := visual_pack != null and visual_pack.minimal_mode
	var was_active := fx.has_active_fx()
	var amb := state.ambient_temp if state != null else EWTypes.AmbientTemp.TEMPERATE
	var wnd := state.wind if state != null else EWTypes.Dir.NONE
	if not minimal:
		var b_rect := board_rect_px if board_rect_px.size.x > 0.0 else (
			Rect2(board_origin, Vector2(tile_size * float(state.width), tile_size * float(state.height))) if state != null else Rect2()
		)
		fx.tick(delta, b_rect, amb, wnd)
	elif was_active:
		fx.tick(delta, Rect2(), EWTypes.AmbientTemp.TEMPERATE, EWTypes.Dir.NONE)
	var needs_anim := (
		was_active or fx.has_active_fx() or
		(continuous_redraw and not minimal and state != null)
	)
	if state != null and skin != null:
		var fr := build_presentation_frame()
		skin.tick_visuals(delta, fr, visual_pack, fx)
	if _dirty_redraw or needs_anim:
		_dirty_redraw = false
		queue_redraw()
		if overlay_2d != null:
			overlay_2d.queue_redraw()


func mark_dirty() -> void:
	_dirty_redraw = true
	queue_redraw()
	if overlay_2d != null:
		overlay_2d.queue_redraw()


func _tick_camera_hotkeys(delta: float) -> void:
	if state == null or sandbox_edit_mode or DisplayServer.get_name() == "headless":
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit:
		return
	var dt := clampf(delta, 0.001, 0.05)
	var yaw_dir := 0.0
	if Input.is_key_pressed(KEY_BRACKETLEFT) or Input.is_key_pressed(KEY_COMMA) or Input.is_key_pressed(KEY_LEFT):
		yaw_dir -= 1.0
	if Input.is_key_pressed(KEY_BRACKETRIGHT) or Input.is_key_pressed(KEY_PERIOD) or Input.is_key_pressed(KEY_RIGHT):
		yaw_dir += 1.0
	if yaw_dir != 0.0:
		adjust_camera_orbit(yaw_dir * 68.0 * dt)
	var pitch_dir := 0.0
	if Input.is_key_pressed(KEY_UP):
		pitch_dir += 1.0
	if Input.is_key_pressed(KEY_DOWN):
		pitch_dir -= 1.0
	if pitch_dir != 0.0:
		adjust_camera_pitch(pitch_dir * 38.0 * dt)
	var zoom_dir := 0.0
	if Input.is_key_pressed(KEY_MINUS):
		zoom_dir += 1.0
	if Input.is_key_pressed(KEY_EQUAL):
		zoom_dir -= 1.0
	if zoom_dir != 0.0:
		adjust_camera_zoom_mult(pow(1.65, zoom_dir * dt))


func _gui_input(event: InputEvent) -> void:
	if state == null:
		return
	if event is InputEventMouseMotion:
		_handle_mouse_motion(event as InputEventMouseMotion)
	elif event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		if mg.factor > 0.01:
			adjust_camera_zoom_mult(1.0 / clampf(mg.factor, 0.5, 2.0))
			accept_event()
	elif event is InputEventPanGesture:
		var pg := event as InputEventPanGesture
		if pg.shift_pressed:
			pan_camera_screen(-pg.delta * 26.0)
		elif absf(pg.delta.x) > absf(pg.delta.y) * 1.15:
			adjust_camera_orbit(pg.delta.x * 3.2)
		else:
			adjust_camera_zoom_mult(pow(1.045, pg.delta.y))
		accept_event()


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	if _right_press_pending and not _orbit_dragging:
		if event.position.distance_to(_right_press_pos) >= 6.0:
			_right_press_pending = false
			_orbit_drag_btn = MOUSE_BUTTON_RIGHT
			_set_camera_dragging(true)
	if _orbit_dragging:
		if event.shift_pressed:
			pan_camera_screen(event.relative)
		else:
			adjust_camera_orbit(event.relative.x * 0.22)
			adjust_camera_pitch(event.relative.y * 0.16)
		accept_event()
		return
	if skin != null:
		skin.update_hover_pointer(event.position)
	var coord := _pixel_to_tile(event.position)
	if drag_origin != Vector2i(-1, -1):
		var delta_px: Vector2 = event.position - drag_start_px
		if delta_px.length() >= 14.0:
			var d := skin.screen_delta_to_dir(drag_origin, delta_px) if skin != null else EWTypes.Dir.E
			if d != drag_aimed_dir:
				drag_aimed_dir = d
				mark_dirty()
				tile_drag_aimed.emit(drag_origin, d)
		return
	if coord != hovered_tile:
		hovered_tile = coord
		mark_dirty()
		tile_hovered.emit(coord)
		if sandbox_edit_mode and state.in_bounds(coord):
			if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
				tile_drag_painted.emit(coord, MOUSE_BUTTON_LEFT)
			elif event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
				tile_drag_painted.emit(coord, MOUSE_BUTTON_RIGHT)


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	var coord := _pixel_to_tile(event.position)
	if not event.pressed:
		if _right_press_pending and event.button_index == MOUSE_BUTTON_RIGHT:
			_right_press_pending = false
			tile_clicked.emit(_right_press_coord, MOUSE_BUTTON_RIGHT)
			accept_event()
			return
		if _orbit_dragging and (
			event.button_index == _orbit_drag_btn
			or event.button_index == MOUSE_BUTTON_MIDDLE
			or event.button_index == MOUSE_BUTTON_RIGHT
			or event.button_index == MOUSE_BUTTON_LEFT
		):
			_set_camera_dragging(false)
			_orbit_drag_btn = 0
			accept_event()
		elif drag_origin != Vector2i(-1, -1) and event.button_index == MOUSE_BUTTON_LEFT:
			var rel_origin := drag_origin
			var rel_dir := drag_aimed_dir
			drag_origin = Vector2i(-1, -1)
			drag_aimed_dir = EWTypes.Dir.NONE
			tile_drag_released.emit(rel_origin, rel_dir)
		return
	# Middle-drag, Alt+Left-drag, or Right-drag (>6px) smoothly orbits (Shift+Drag pans) the 3D diorama!
	if event.button_index == MOUSE_BUTTON_MIDDLE or (event.button_index == MOUSE_BUTTON_LEFT and event.alt_pressed):
		_orbit_drag_btn = event.button_index
		_set_camera_dragging(true)
		accept_event()
	elif not sandbox_edit_mode and event.button_index == MOUSE_BUTTON_RIGHT:
		_right_press_pending = true
		_right_press_pos = event.position
		_right_press_coord = coord
		accept_event()
	elif event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		var step := 1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1
		if not sandbox_edit_mode and drag_aim_enabled:
			aim_cycle_requested.emit(step)
		else:
			var f := clampf(event.factor if event.factor > 0.0 else 1.0, 0.05, 3.0)
			adjust_camera_zoom_mult(pow(0.92, f) if step > 0 else pow(1.08, f))
		accept_event()
	elif not sandbox_edit_mode and drag_aim_enabled and event.button_index == MOUSE_BUTTON_LEFT and valid_targets.has(coord):
		drag_origin = coord
		drag_start_px = event.position
		drag_aimed_dir = EWTypes.Dir.NONE
	elif event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
		tile_clicked.emit(coord, event.button_index)


func trigger_shake(strength: float = 6.0, duration: float = 0.22) -> void:
	fx.trigger_shake(strength, duration)


func clear_fx() -> void:
	fx.clear()


func spawn_event_fx(events: Array) -> void:
	if state == null:
		return
	play_timeline(EWTimeline.compile(events))


func play_timeline(timeline: Dictionary) -> void:
	if state == null:
		return
	_compute_layout()
	fx.play_timeline(state, timeline, tile_size, Callable(self, "_tile_center"), event_text_formatter)
	if skin != null:
		skin.on_timeline_played(state, timeline)
	mark_dirty()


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
	var shake_off := fx.compute_shake_offset(anim_time)
	var lay := skin.compute_layout(size, state.width, state.height, shake_off)
	board_origin = lay["origin"] as Vector2
	tile_size = float(lay["tile_size"])
	board_rect_px = lay["board_rect"] as Rect2


func _tile_rect(c: Vector2i) -> Rect2:
	return skin.tile_to_rect(c, board_origin, tile_size)


func _tile_center(c: Vector2i) -> Vector2:
	return skin.tile_surface_center(c, board_origin, tile_size, state)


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
			var c := Vector2i(x, y)
			var gr := get_tile_global_rect(c)
			var gc := global_position + _tile_center(c)
			tiles["%d,%d" % [x, y]] = {
				"x": snappedf(gr.position.x, 0.1),
				"y": snappedf(gr.position.y, 0.1),
				"w": snappedf(gr.size.x, 0.1),
				"h": snappedf(gr.size.y, 0.1),
				"cx": snappedf(gc.x, 0.1),
				"cy": snappedf(gc.y, 0.1),
			}
	var b_pos := global_position + board_rect_px.position
	return {
		"valid": true,
		"skin_id": skin.get_skin_id(),
		"width": state.width,
		"height": state.height,
		"tile_size": snappedf(tile_size, 0.1),
		"board_rect": {
			"x": snappedf(b_pos.x, 0.1),
			"y": snappedf(b_pos.y, 0.1),
			"w": snappedf(board_rect_px.size.x, 0.1),
			"h": snappedf(board_rect_px.size.y, 0.1),
		},
		"tiles": tiles,
	}


func _pixel_to_tile(px: Vector2) -> Vector2i:
	if state == null:
		return Vector2i(-1, -1)
	var coord := skin.pick_tile(px, board_origin, tile_size, state)
	return coord if state.in_bounds(coord) else Vector2i(-1, -1)


func _get_font() -> Font:
	return ui_font if ui_font != null else ThemeDB.fallback_font


func build_presentation_frame() -> EWPresentationFrame:
	_compute_layout()
	var prev_valid: bool = not preview_result.is_empty() and bool(preview_result.get("valid", false))
	var cmd_type: String = String(preview_cmd.get("type", ""))
	var prev_st: EWState = preview_result.get("state", null) as EWState if prev_valid else null
	_ensure_intent_cache(prev_st if cmd_type != "END_TURN" else null)

	_frame.state = state
	_frame.preview_valid = prev_valid
	_frame.preview_state = prev_st
	_frame.preview_events = preview_result.get("events", []) as Array if prev_valid else []
	_frame.preview_cmd_type = cmd_type

	var sec_valid: bool = not secondary_pulse_result.is_empty() and bool(secondary_pulse_result.get("valid", false))
	_frame.secondary_pulse_valid = sec_valid
	_frame.secondary_pulse_state = secondary_pulse_result.get("state", null) as EWState if sec_valid else null

	var pulse_valid: bool = not pulse_preview_result.is_empty() and bool(pulse_preview_result.get("valid", false))
	_frame.show_pulse_preview = show_pulse_preview
	_frame.pulse_preview_valid = pulse_valid
	_frame.pulse_preview_state = pulse_preview_result.get("state", null) as EWState if pulse_valid else null
	_frame.pulse_preview_events = pulse_preview_result.get("events", []) as Array if pulse_valid else []

	_frame.intent_now = _intent_now_cache
	_frame.intent_after = _intent_after_cache
	_frame.selected_hero_id = selected_hero_id
	_frame.active_enemy_id = active_enemy_id
	_frame.hovered_tile = hovered_tile
	_frame.active_mode = active_mode
	_frame.active_skill_id = active_skill_id
	_frame.reachable_tiles = reachable_tiles
	_frame.smart_reachable_tiles = smart_reachable_tiles
	_frame.smart_flux_tiles = smart_flux_tiles
	_frame.valid_targets = valid_targets
	_frame.drag_origin = drag_origin
	_frame.drag_aimed_dir = drag_aimed_dir
	_frame.sandbox_edit_mode = sandbox_edit_mode
	_frame.sandbox_brush_label = sandbox_brush_label
	_frame.tutorial_focus_tiles = tutorial_focus_tiles
	_frame.tutorial_focus_label = tutorial_focus_label
	_frame.tutorial_arrow_from = tutorial_arrow_from
	_frame.tutorial_arrow_to = tutorial_arrow_to
	_frame.board_origin = board_origin
	_frame.tile_size = tile_size
	_frame.view_size = size
	_frame.anim_time = anim_time
	_frame.skin = skin
	return _frame


func _draw() -> void:
	if overlay_2d == null and state != null and skin != null:
		var frame := build_presentation_frame()
		skin.render(self, frame, visual_pack, fx, _get_font())


func _on_overlay_draw() -> void:
	if state == null or skin == null or overlay_2d == null:
		return
	var frame := build_presentation_frame()
	skin.render(overlay_2d, frame, visual_pack, fx, _get_font())
