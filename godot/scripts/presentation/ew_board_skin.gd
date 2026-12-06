class_name EWBoardSkin
extends RefCounted

## ELEMENT WARS - Abstract Swappable Board Skin & Coordinate Projection Interface
## Implement a subclass and call board_view.set_skin(my_skin) to completely replace
## both visual style AND spatial projection (orthogonal 2D, pixel art, isometric 2.5D,
## illustrated sprites, wireframe) without modifying core logic, input handling, or HUD.


func get_skin_id() -> String:
	return "abstract"


func compute_layout(
	view_size: Vector2,
	grid_w: int,
	grid_h: int,
	shake_offset: Vector2 = Vector2.ZERO
) -> Dictionary:
	## Default orthogonal square-grid layout. Override for isometric / 2.5D projections.
	var pad := clampf(minf(view_size.x, view_size.y) * 0.036, 18.0, 30.0)
	var avail_w := maxf(120.0, view_size.x - pad * 2.0)
	var avail_h := maxf(120.0, view_size.y - pad * 2.0)
	var raw_tile := floorf(minf(avail_w / float(maxi(1, grid_w)), avail_h / float(maxi(1, grid_h))))
	var ts := clampf(raw_tile, 28.0, 128.0)
	var total_w := ts * float(grid_w)
	var total_h := ts * float(grid_h)
	var origin := Vector2(floorf((view_size.x - total_w) * 0.5), floorf((view_size.y - total_h) * 0.5)) + shake_offset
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


func render(
	_canvas: CanvasItem,
	_frame: EWPresentationFrame,
	_pack: EWVisualPack,
	_fx: EWBoardFX,
	_font: Font
) -> void:
	pass
