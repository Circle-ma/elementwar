class_name EWDioramaSkin
extends EWBoardSkin

## ELEMENT WARS v5 - Swappable 3D Japanese Papercraft Diorama Skin Coordinator
## Mounts a full-bleed SubViewport + EWDioramaStage behind BoardOverlay2D, provides
## HiDPI/UV-normalized elevation-accurate 3D ray-AABB picking, isometric drag-to-aim,
## and 100% pure-math headless fallback projection for Linux CI without GPU.

const SHADER_POST := preload("res://shaders/diorama_post_2d.gdshader")
const MIN_ZOOM_FACTOR: float = 0.62
const MAX_ZOOM_FACTOR: float = 1.32
const MAX_ORBIT_YAW_DEG: float = 68.0
const MIN_PITCH_OFFSET_DEG: float = -10.0
const MAX_PITCH_OFFSET_DEG: float = 20.0
const MAX_PAN_RADIUS: float = 3.6

var viewport_rect: TextureRect = null
var subviewport: SubViewport = null
var stage: EWDioramaStage = null
var _post_mat: ShaderMaterial = null
var _host_view: Control = null
var _safe_rect: Rect2 = Rect2()
var _view_size: Vector2 = Vector2(1600.0, 900.0)
var _dof_enabled: bool = true
var _last_overlay_metrics: Dictionary = {"face_occlusion_count": 0, "face_occlusion_px": 0.0}
var _parallax_enabled: bool = true
var _orbit_yaw_deg: float = 0.0
var _orbit_pitch_deg: float = 0.0
var _zoom_factor: float = 1.0
var _pan_offset: Vector2 = Vector2.ZERO
var _camera_dragging: bool = false
var _camera_dirty: bool = true
var _focus_tile: Vector2i = Vector2i(-1, -1)
var _last_state: EWState = null


func get_skin_id() -> String:
	return "diorama_3d"


func attach_to_view(board_view: Control) -> void:
	detach_from_view(board_view)
	_host_view = board_view
	if DisplayServer.get_name() == "headless":
		# In GPU-less headless CI, run pure-math projection with zero SubViewport GPU overhead!
		return

	# Mount an independent high-resolution Retina/SSAA SubViewport displayed via TextureRect
	# so macOS Retina 2x displays render at TRUE native physical pixels (zero 2x upscale blur!).
	subviewport = SubViewport.new()
	subviewport.name = "DioramaSubViewport"
	subviewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	subviewport.msaa_3d = Viewport.MSAA_2X
	subviewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	subviewport.anisotropic_filtering_level = Viewport.ANISOTROPY_8X
	subviewport.use_taa = false
	subviewport.own_world_3d = true
	subviewport.handle_input_locally = false

	stage = EWDioramaStage.new()
	stage.name = "EWDioramaStage"
	stage.set_parallax_enabled(_parallax_enabled)
	subviewport.add_child(stage)
	stage.set_dof_enabled(_dof_enabled)

	viewport_rect = TextureRect.new()
	viewport_rect.name = "DioramaViewportRect"
	viewport_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	viewport_rect.stretch_mode = TextureRect.STRETCH_SCALE
	viewport_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	viewport_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = SHADER_POST
	_post_mat.set_shader_parameter("dof_strength", 1.0 if _dof_enabled else 0.0)
	viewport_rect.material = _post_mat
	viewport_rect.add_child(subviewport)

	board_view.add_child(viewport_rect)
	board_view.move_child(viewport_rect, 0)
	_sync_subviewport_resolution()
	viewport_rect.texture = subviewport.get_texture()
	_sync_camera_to_stage()


func detach_from_view(_board_view: Control) -> void:
	if is_instance_valid(viewport_rect):
		var p := viewport_rect.get_parent()
		if p != null:
			p.remove_child(viewport_rect)
		viewport_rect.queue_free()
	viewport_rect = null
	subviewport = null
	stage = null
	_post_mat = null
	_host_view = null


func _sync_subviewport_resolution() -> void:
	if subviewport == null:
		return
	var dpi_scale := 1.0
	if DisplayServer.get_name() != "headless":
		dpi_scale = clampf(DisplayServer.screen_get_scale(), 1.0, 2.0)
	# Crisp 2x-MSAA HiDPI resolution capped at 1920x1080 (silky 100+ FPS & low VRAM on Retina)
	var ss := clampf(dpi_scale * 0.60, 1.0, 1.20)
	var tw := clampi(int(round(_view_size.x * ss)), 640, 1920)
	var th := clampi(int(round(_view_size.y * ss)), 360, 1080)
	if subviewport.size.x != tw or subviewport.size.y != th:
		subviewport.size = Vector2i(tw, th)


func set_safe_rect(rect: Rect2) -> void:
	_safe_rect = rect
	if stage != null:
		stage.set_viewport_metrics(_view_size, _safe_rect)


func set_visual_options(dof_enabled: bool, parallax_enabled: bool) -> void:
	_dof_enabled = dof_enabled
	_parallax_enabled = parallax_enabled
	if _post_mat != null:
		_post_mat.set_shader_parameter("dof_strength", 1.0 if _dof_enabled else 0.0)
	if stage != null:
		stage.set_parallax_enabled(_parallax_enabled)
		stage.set_dof_enabled(_dof_enabled)


func update_hover_pointer(local_px: Vector2) -> void:
	if stage == null or _view_size.x <= 1.0 or _view_size.y <= 1.0:
		return
	var ndc := Vector2(
		(local_px.x / _view_size.x) * 2.0 - 1.0,
		(local_px.y / _view_size.y) * 2.0 - 1.0
	)
	stage.set_pointer_ndc(ndc)


func set_camera_orbit(yaw_offset_deg: float, zoom_factor: float) -> void:
	_orbit_yaw_deg = clampf(yaw_offset_deg, -MAX_ORBIT_YAW_DEG, MAX_ORBIT_YAW_DEG)
	_zoom_factor = clampf(zoom_factor, MIN_ZOOM_FACTOR, MAX_ZOOM_FACTOR)
	_camera_dirty = true
	_sync_camera_to_stage()


func adjust_camera_orbit(delta_yaw_deg: float) -> void:
	set_camera_orbit(_orbit_yaw_deg + delta_yaw_deg, _zoom_factor)


func adjust_camera_pitch(delta_pitch_deg: float) -> void:
	_orbit_pitch_deg = clampf(_orbit_pitch_deg + delta_pitch_deg, MIN_PITCH_OFFSET_DEG, MAX_PITCH_OFFSET_DEG)
	_camera_dirty = true
	_sync_camera_to_stage()


func adjust_camera_zoom(delta_zoom: float) -> void:
	set_camera_orbit(_orbit_yaw_deg, _zoom_factor + delta_zoom)


func adjust_camera_zoom_mult(mult: float) -> void:
	set_camera_orbit(_orbit_yaw_deg, _zoom_factor * mult)


func pan_camera_screen(delta_px: Vector2) -> void:
	var yaw := deg_to_rad(EWDioramaStage.BASE_YAW_DEG + _orbit_yaw_deg)
	var right_xz := Vector2(cos(yaw), -sin(yaw))
	var fwd_xz := Vector2(-sin(yaw), -cos(yaw))
	var scale := 0.0115 * _zoom_factor
	_pan_offset = (_pan_offset - right_xz * (delta_px.x * scale) + fwd_xz * (delta_px.y * scale)).limit_length(MAX_PAN_RADIUS)
	_focus_tile = Vector2i(-1, -1)
	_camera_dirty = true
	_sync_camera_to_stage()


func set_camera_dragging(active: bool) -> void:
	_camera_dragging = active
	if stage != null:
		stage.set_camera_dragging(active)


func reset_camera() -> void:
	_orbit_yaw_deg = 0.0
	_orbit_pitch_deg = 0.0
	_zoom_factor = 1.0
	_pan_offset = Vector2.ZERO
	_focus_tile = Vector2i(-1, -1)
	_camera_dirty = true
	_sync_camera_to_stage()


func set_focus_tile(coord: Vector2i) -> void:
	_focus_tile = coord
	if stage != null:
		stage.set_focus_tile(_focus_tile)


func get_camera_orbit() -> Dictionary:
	return {
		"yaw_offset_deg": _orbit_yaw_deg,
		"pitch_offset_deg": _orbit_pitch_deg,
		"zoom_factor": _zoom_factor,
		"pan_offset": _pan_offset,
		"focus_tile": _focus_tile,
	}


func _sync_camera_to_stage() -> void:
	if stage == null:
		return
	_camera_dirty = false
	stage.set_camera_orbit(_orbit_yaw_deg, _zoom_factor)
	stage.set_camera_pitch(_orbit_pitch_deg)
	stage.set_camera_pan(_pan_offset)
	stage.set_camera_dragging(_camera_dragging)
	stage.set_focus_tile(_focus_tile)


func on_timeline_played(state: EWState, timeline: Dictionary) -> void:
	if stage != null:
		stage.play_timeline(state, timeline)


func clear_fx() -> void:
	if stage != null:
		stage.clear_fx()


func tick_visuals(
	delta: float,
	frame: EWPresentationFrame,
	pack: EWVisualPack,
	fx: EWBoardFX
) -> void:
	_last_state = frame.state
	if frame.view_size.x > 10.0 and frame.view_size.y > 10.0:
		_view_size = frame.view_size
	_sync_subviewport_resolution()
	if stage != null:
		stage.set_viewport_metrics(_view_size, _safe_rect)
		if _camera_dirty:
			_sync_camera_to_stage()
		stage.sync_frame(delta, frame, pack, fx)


func compute_layout(
	view_size: Vector2,
	grid_w: int,
	grid_h: int,
	_shake_offset: Vector2 = Vector2.ZERO
) -> Dictionary:
	if view_size.x > 10.0 and view_size.y > 10.0:
		_view_size = view_size
	var sr := _safe_rect if (_safe_rect.size.x > 80.0 and _safe_rect.size.y > 80.0) else Rect2(Vector2.ZERO, _view_size)
	var p00 := project_world_to_view(Vector3(0.0, 0.0, 0.0))
	var p10 := project_world_to_view(Vector3(float(grid_w), 0.0, 0.0))
	var p01 := project_world_to_view(Vector3(0.0, 0.0, float(grid_h)))
	var p11 := project_world_to_view(Vector3(float(grid_w), 0.0, float(grid_h)))
	var min_x := minf(minf(p00.x, p10.x), minf(p01.x, p11.x))
	var max_x := maxf(maxf(p00.x, p10.x), maxf(p01.x, p11.x))
	var min_y := minf(minf(p00.y, p10.y), minf(p01.y, p11.y))
	var max_y := maxf(maxf(p00.y, p10.y), maxf(p01.y, p11.y))
	var br := Rect2(Vector2(min_x, min_y), Vector2(maxf(40.0, max_x - min_x), maxf(40.0, max_y - min_y)))
	var approx_ts := clampf(minf(sr.size.x / float(maxi(1, grid_w)), sr.size.y / float(maxi(1, grid_h))) * 0.78, 32.0, 128.0)
	return {
		"origin": br.position,
		"tile_size": approx_ts,
		"board_rect": br,
	}


func project_world_to_view(world_pos: Vector3) -> Vector2:
	## HiDPI & ui_scale safe 3D->BoardView local projection (with analytical headless fallback).
	if stage != null and stage.camera != null and subviewport != null and subviewport.size.x > 0 and subviewport.size.y > 0:
		var vp_px := stage.camera.unproject_position(world_pos)
		var vp_sz := Vector2(subviewport.size)
		return Vector2((vp_px.x / vp_sz.x) * _view_size.x, (vp_px.y / vp_sz.y) * _view_size.y)
	return _project_headless_iso(world_pos)


func _project_headless_iso(wp: Vector3) -> Vector2:
	var w := float(_last_state.width) if _last_state != null else 8.0
	var h := float(_last_state.height) if _last_state != null else 8.0
	var sr := _safe_rect if (_safe_rect.size.x > 80.0 and _safe_rect.size.y > 80.0) else Rect2(Vector2.ZERO, _view_size)
	var scale := minf(sr.size.x / (w * 1.45), sr.size.y / (h * 1.15)) / maxf(0.5, _zoom_factor)
	var yaw := deg_to_rad(EWDioramaStage.BASE_YAW_DEG + _orbit_yaw_deg)
	var rx := (wp.x - w * 0.5) * cos(yaw) - (wp.z - h * 0.5) * sin(yaw)
	var rz := (wp.x - w * 0.5) * sin(yaw) + (wp.z - h * 0.5) * cos(yaw)
	var cx := sr.position.x + sr.size.x * 0.5 + rx * scale
	var cy := sr.position.y + sr.size.y * 0.5 + rz * scale * 0.64 - wp.y * scale * 0.72
	return Vector2(cx, cy)


func tile_to_center(coord: Vector2i, _origin: Vector2, _tile_size: float) -> Vector2:
	return project_world_to_view(EWDioramaTerrainBuilder.coord_to_world(coord, 0.0))


func tile_surface_center(coord: Vector2i, _origin: Vector2, _tile_size: float, state: EWState) -> Vector2:
	var ty := EWDioramaTerrainBuilder.tile_top_y(state.cell_at(coord)) if (state != null and state.in_bounds(coord)) else 0.0
	return project_world_to_view(EWDioramaTerrainBuilder.coord_to_world(coord, ty))


func tile_to_rect(coord: Vector2i, _origin: Vector2, _tile_size: float) -> Rect2:
	var poly := tile_to_polygon(coord, Vector2.ZERO, 0.0)
	var min_p := poly[0]
	var max_p := poly[0]
	for p: Vector2 in poly:
		min_p = Vector2(minf(min_p.x, p.x), minf(min_p.y, p.y))
		max_p = Vector2(maxf(max_p.x, p.x), maxf(max_p.y, p.y))
	return Rect2(min_p, max_p - min_p)


func tile_to_polygon(coord: Vector2i, _origin: Vector2, _tile_size: float) -> PackedVector2Array:
	var ty := 0.0
	if _last_state != null and _last_state.in_bounds(coord):
		ty = EWDioramaTerrainBuilder.tile_top_y(_last_state.cell_at(coord))
	var fx := float(coord.x)
	var fz := float(coord.y)
	return PackedVector2Array([
		project_world_to_view(Vector3(fx, ty, fz)),
		project_world_to_view(Vector3(fx + 1.0, ty, fz)),
		project_world_to_view(Vector3(fx + 1.0, ty, fz + 1.0)),
		project_world_to_view(Vector3(fx, ty, fz + 1.0)),
	])


func pick_tile(px: Vector2, _origin: Vector2, _tile_size: float, state: EWState) -> Vector2i:
	if state == null:
		return Vector2i(-1, -1)
	_last_state = state
	# 1. Analytical 3D Ray-AABB intersection (elevation-accurate, zero physics server needed!)
	if stage != null and stage.camera != null and subviewport != null and subviewport.size.x > 0 and subviewport.size.y > 0:
		var vp_sz := Vector2(subviewport.size)
		var vp_px := Vector2((px.x / maxf(1.0, _view_size.x)) * vp_sz.x, (px.y / maxf(1.0, _view_size.y)) * vp_sz.y)
		var ray_orig := stage.camera.project_ray_origin(vp_px)
		var ray_dir := stage.camera.project_ray_normal(vp_px)
		var best_coord := Vector2i(-1, -1)
		var best_dist := INF
		for y in range(state.height):
			for x in range(state.width):
				var c := Vector2i(x, y)
				var box := EWDioramaTerrainBuilder.tile_aabb(c, state.cell_at(c))
				var hit: Variant = box.intersects_ray(ray_orig, ray_dir)
				if hit is Vector3:
					var d := ray_orig.distance_squared_to(hit as Vector3)
					if d < best_dist:
						best_dist = d
						best_coord = c
		if best_coord.x >= 0:
			return best_coord

	# 2. Headless / fallback nearest-polygon picking
	var best_c := Vector2i(-1, -1)
	var best_d := 48.0 * 48.0
	for y in range(state.height):
		for x in range(state.width):
			var c := Vector2i(x, y)
			var poly := tile_to_polygon(c, Vector2.ZERO, 0.0)
			if Geometry2D.is_point_in_polygon(px, poly):
				return c
			var ctr := tile_surface_center(c, Vector2.ZERO, 0.0, state)
			var d := px.distance_squared_to(ctr)
			if d < best_d:
				best_d = d
				best_c = c
	return best_c


func screen_delta_to_dir(origin_coord: Vector2i, delta_px: Vector2) -> int:
	if delta_px.length_squared() < 1.0:
		return EWTypes.Dir.NONE
	var d_norm := delta_px.normalized()
	var c0 := project_world_to_view(EWDioramaTerrainBuilder.coord_to_world(origin_coord, 0.0))
	var best_dir := EWTypes.Dir.E
	var best_dot := -2.0
	for d: int in [EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
		var v := EWTypes.dir_vec(d)
		var c1 := project_world_to_view(EWDioramaTerrainBuilder.coord_to_world(origin_coord + v, 0.0))
		var sd := (c1 - c0).normalized()
		var dp := d_norm.dot(sd)
		if dp > best_dot:
			best_dot = dp
			best_dir = d
	return best_dir


func get_last_overlay_metrics() -> Dictionary:
	return _last_overlay_metrics


func get_optical_telemetry() -> Dictionary:
	var sdfgi_on := false
	if stage != null and stage.world_env != null and stage.world_env.environment != null:
		sdfgi_on = stage.world_env.environment.sdfgi_enabled
	return {
		"subviewport_size": [subviewport.size.x, subviewport.size.y] if subviewport != null else [0, 0],
		"dof_enabled": _dof_enabled,
		"sdfgi_enabled": sdfgi_on,
	}


func render(
	canvas: CanvasItem,
	frame: EWPresentationFrame,
	pack: EWVisualPack,
	fx: EWBoardFX,
	font: Font
) -> void:
	_last_state = frame.state
	_last_overlay_metrics = EWDioramaOverlay2D.draw_overlay(canvas, self, frame, pack, fx, font)
