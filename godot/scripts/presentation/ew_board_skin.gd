class_name EWBoardSkin
extends RefCounted

## ELEMENT WARS - Abstract Swappable Board Skin & Coordinate Projection Interface
## Implement a subclass and call board_view.set_skin(my_skin) to completely replace
## both visual style AND spatial projection (orthogonal 2D, pixel art, isometric 2.5D,
## illustrated sprites, wireframe) without modifying core logic, input handling, or HUD.


var _base_safe_rect: Rect2 = Rect2()


func get_skin_id() -> String:
	return "abstract"


func compute_layout(
	view_size: Vector2,
	grid_w: int,
	grid_h: int,
	shake_offset: Vector2 = Vector2.ZERO
) -> Dictionary:
	## Default orthogonal square-grid layout respecting safe_rect when full-bleed.
	var area := _base_safe_rect if (_base_safe_rect.size.x > 80.0 and _base_safe_rect.size.y > 80.0) else Rect2(Vector2.ZERO, view_size)
	var pad := clampf(minf(area.size.x, area.size.y) * 0.036, 16.0, 28.0)
	var avail_w := maxf(120.0, area.size.x - pad * 2.0)
	var avail_h := maxf(120.0, area.size.y - pad * 2.0)
	var raw_tile := floorf(minf(avail_w / float(maxi(1, grid_w)), avail_h / float(maxi(1, grid_h))))
	var ts := clampf(raw_tile, 28.0, 128.0)
	var total_w := ts * float(grid_w)
	var total_h := ts * float(grid_h)
	var origin := Vector2(
		floorf(area.position.x + (area.size.x - total_w) * 0.5),
		floorf(area.position.y + (area.size.y - total_h) * 0.5)
	) + shake_offset
	return {
		"origin": origin,
		"tile_size": ts,
		"board_rect": Rect2(origin, Vector2(total_w, total_h)),
	}


func tile_to_rect(coord: Vector2i, origin: Vector2, tile_size: float) -> Rect2:
	return Rect2(origin + Vector2(float(coord.x) * tile_size, float(coord.y) * tile_size), Vector2(tile_size, tile_size))


func tile_to_center(coord: Vector2i, origin: Vector2, tile_size: float) -> Vector2:
	return origin + Vector2((float(coord.x) + 0.5) * tile_size, (float(coord.y) + 0.5) * tile_size)


func tile_to_polygon(coord: Vector2i, origin: Vector2, tile_size: float) -> PackedVector2Array:
	## Returns the screen-space footprint polygon (rectangle in ortho, diamond in isometric).
	var r := tile_to_rect(coord, origin, tile_size)
	return PackedVector2Array([
		r.position,
		Vector2(r.end.x, r.position.y),
		r.end,
		Vector2(r.position.x, r.end.y),
	])


func screen_to_tile(px: Vector2, origin: Vector2, tile_size: float, grid_w: int, grid_h: int) -> Vector2i:
	if tile_size <= 0.001:
		return Vector2i(-1, -1)
	var local := px - origin
	if local.x < 0.0 or local.y < 0.0:
		return Vector2i(-1, -1)
	var coord := Vector2i(int(floorf(local.x / tile_size)), int(floorf(local.y / tile_size)))
	if coord.x < 0 or coord.y < 0 or coord.x >= grid_w or coord.y >= grid_h:
		return Vector2i(-1, -1)
	return coord


func pick_tile(px: Vector2, origin: Vector2, tile_size: float, state: EWState) -> Vector2i:
	## Elevation-aware screen picking hook (overridden by 3D diorama skins via ray-AABB intersection).
	if state == null:
		return Vector2i(-1, -1)
	return screen_to_tile(px, origin, tile_size, state.width, state.height)


func tile_surface_center(coord: Vector2i, origin: Vector2, tile_size: float, _state: EWState) -> Vector2:
	## Elevation-aware tile top-surface center in BoardView local coordinates.
	return tile_to_center(coord, origin, tile_size)


func screen_delta_to_dir(_origin_coord: Vector2i, delta_px: Vector2) -> int:
	## Maps a screen-space mouse drag delta into canonical grid cardinal direction.
	if absf(delta_px.x) >= absf(delta_px.y):
		return EWTypes.Dir.E if delta_px.x > 0.0 else EWTypes.Dir.W
	return EWTypes.Dir.S if delta_px.y > 0.0 else EWTypes.Dir.N


func attach_to_view(_board_view: Control) -> void:
	pass


func detach_from_view(_board_view: Control) -> void:
	pass


func set_safe_rect(rect: Rect2) -> void:
	_base_safe_rect = rect


func set_visual_options(_dof_enabled: bool, _parallax_enabled: bool) -> void:
	pass


func update_hover_pointer(_local_px: Vector2) -> void:
	pass


func on_timeline_played(_state: EWState, _timeline: Dictionary) -> void:
	pass


func tick_visuals(
	_delta: float,
	_frame: EWPresentationFrame,
	_pack: EWVisualPack,
	_fx: EWBoardFX
) -> void:
	pass


func render(
	_canvas: CanvasItem,
	_frame: EWPresentationFrame,
	_pack: EWVisualPack,
	_fx: EWBoardFX,
	_font: Font
) -> void:
	pass
