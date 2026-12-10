class_name EWDioramaStage
extends Node3D

## ELEMENT WARS v5 - Sunlit 3D Japanese Papercraft Miniature Diorama Stage
## Owns Camera3D (auto-fitted to arbitrary grid sizes + HUD safe_rect + micro-parallax),
## 3 active biome lighting presets, sunlit cartographer desk backdrop, procedural 3D terrain,
## 3D unit rig pool, preview ghosts, and real-time 3D VFX. Strictly read-only vs EWState.

const SHADER_CARDSTOCK := preload("res://shaders/paper_cardstock_3d.gdshader")
const SHADER_ELEMENT := preload("res://shaders/paper_element_3d.gdshader")

const BASE_YAW_DEG: float = -32.0
const BASE_PITCH_DEG: float = 36.0
const CAMERA_FOV_DEG: float = 25.0

var camera: Camera3D = null
var sun_light: DirectionalLight3D = null
var fill_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null

var desk_root: Node3D = null
var terrain_root: Node3D = null
var surface_root: Node3D = null
var air_root: Node3D = null
var tactical_root: Node3D = null
var units_root: Node3D = null
var ghosts_root: Node3D = null
var fx_3d: EWDioramaFX3D = null

var terrain_builder: EWDioramaTerrainBuilder = EWDioramaTerrainBuilder.new()
var unit_rigs: Dictionary = {} # body_id -> EWDioramaUnitRig
var _ghost_rigs: Array[EWDioramaUnitRig] = []

var _cur_biome: int = -99
var _last_terrain_sig: int = -1
var _last_surface_sig: int = -1
var _last_tactical_sig: int = -1
var _last_ghost_sig: int = -1
var _last_grid_w: int = 8
var _last_grid_h: int = 8

var _parallax_enabled: bool = true
var _pointer_ndc: Vector2 = Vector2.ZERO
var _smooth_parallax: Vector2 = Vector2.ZERO
var _safe_rect: Rect2 = Rect2()
var _view_size: Vector2 = Vector2(1600, 900)
var _cam_yaw_rad: float = deg_to_rad(BASE_YAW_DEG)


func _ready() -> void:
	_setup_environment()
	_setup_lights()
	_setup_camera()

	desk_root = Node3D.new()
	desk_root.name = "DeskBackdrop"
	add_child(desk_root)

	terrain_root = Node3D.new()
	terrain_root.name = "TerrainRoot"
	add_child(terrain_root)

	surface_root = Node3D.new()
	surface_root.name = "SurfaceRoot"
	add_child(surface_root)

	tactical_root = Node3D.new()
	tactical_root.name = "TacticalRoot"
	add_child(tactical_root)

	units_root = Node3D.new()
	units_root.name = "UnitsRoot"
	add_child(units_root)

	ghosts_root = Node3D.new()
	ghosts_root.name = "GhostsRoot"
	add_child(ghosts_root)

	air_root = Node3D.new()
	air_root.name = "AirRoot"
	add_child(air_root)

	fx_3d = EWDioramaFX3D.new()
	fx_3d.name = "DioramaFX3D"
	add_child(fx_3d)

	_apply_biome_atmosphere(EWTypes.AmbientTemp.TEMPERATE)
	_rebuild_desk_props(8, 8, EWTypes.AmbientTemp.TEMPERATE)
	_update_camera_transform(Vector2.ZERO)


func _setup_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.56, 0.46, 0.36)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.68, 0.74, 0.88)
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.glow_enabled = DisplayServer.get_name() != "headless"
	env.glow_intensity = 0.42
	env.glow_strength = 0.65
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 1.38
	env.ssao_enabled = DisplayServer.get_name() != "headless"
	env.ssao_radius = 0.65
	env.ssao_intensity = 1.45
	world_env.environment = env
	add_child(world_env)


func _setup_lights() -> void:
	sun_light = DirectionalLight3D.new()
	sun_light.name = "SunLight"
	sun_light.light_color = Color(1.0, 0.93, 0.80)
	sun_light.light_energy = 1.02
	sun_light.shadow_enabled = DisplayServer.get_name() != "headless"
	sun_light.shadow_blur = 2.0
	sun_light.shadow_bias = 0.03
	sun_light.shadow_normal_bias = 0.80
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun_light.directional_shadow_max_distance = 45.0
	sun_light.rotation_degrees = Vector3(-46.0, -38.0, 0.0)
	add_child(sun_light)

	fill_light = DirectionalLight3D.new()
	fill_light.name = "SkyFillLight"
	fill_light.light_color = Color(0.62, 0.76, 0.98)
	fill_light.light_energy = 0.24
	fill_light.shadow_enabled = false
	fill_light.rotation_degrees = Vector3(-28.0, 134.0, 0.0)
	add_child(fill_light)


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.name = "DioramaCamera"
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = CAMERA_FOV_DEG
	camera.near = 1.0
	camera.far = 120.0
	camera.current = true
	add_child(camera)


func set_viewport_metrics(view_sz: Vector2, safe_r: Rect2) -> void:
	_view_size = Vector2(maxf(320.0, view_sz.x), maxf(200.0, view_sz.y))
	_safe_rect = safe_r


func set_parallax_enabled(on: bool) -> void:
	_parallax_enabled = on
	if not on:
		_pointer_ndc = Vector2.ZERO


func set_pointer_ndc(ndc: Vector2) -> void:
	_pointer_ndc = Vector2(clampf(ndc.x, -1.0, 1.0), clampf(ndc.y, -1.0, 1.0))


func play_timeline(state: EWState, timeline: Dictionary) -> void:
	if fx_3d != null:
		fx_3d.play_timeline(state, timeline)


func clear_fx() -> void:
	if fx_3d != null:
		fx_3d.clear()


func _apply_biome_atmosphere(ambient_temp: int) -> void:
	if _cur_biome == ambient_temp:
		return
	_cur_biome = ambient_temp
	var env := world_env.environment
	if ambient_temp == EWTypes.AmbientTemp.ARID:
		env.background_color = Color(0.56, 0.42, 0.32)
		env.ambient_light_color = Color(0.84, 0.68, 0.62)
		env.ambient_light_energy = 0.32
		sun_light.light_color = Color(1.0, 0.82, 0.58)
		sun_light.light_energy = 1.12
		sun_light.rotation_degrees = Vector3(-36.0, -44.0, 0.0)
		fill_light.light_color = Color(0.60, 0.66, 0.90)
		fill_light.light_energy = 0.25
	elif ambient_temp == EWTypes.AmbientTemp.FROST:
		env.background_color = Color(0.58, 0.68, 0.78)
		env.ambient_light_color = Color(0.70, 0.80, 0.96)
		env.ambient_light_energy = 0.40
		sun_light.light_color = Color(0.96, 0.98, 1.0)
		sun_light.light_energy = 0.96
		sun_light.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
		fill_light.light_color = Color(0.62, 0.78, 0.98)
		fill_light.light_energy = 0.28
	else:
		# TEMPERATE sunlit golden afternoon
		env.background_color = Color(0.54, 0.44, 0.34)
		env.ambient_light_color = Color(0.70, 0.76, 0.90)
		env.ambient_light_energy = 0.34
		sun_light.light_color = Color(1.0, 0.93, 0.80)
		sun_light.light_energy = 1.02
		sun_light.rotation_degrees = Vector3(-46.0, -38.0, 0.0)
		fill_light.light_color = Color(0.62, 0.76, 0.98)
		fill_light.light_energy = 0.24


func _rebuild_desk_props(w: int, h: int, ambient_temp: int) -> void:
	terrain_builder.clear_children(desk_root)
	var cx := float(w) * 0.5
	var cz := float(h) * 0.5

	# Bright sunlit atelier oak/linen desk + rich jewel-toned velvet mat (warm Frieren daylight bridge!)
	var desk_col := Color(0.76, 0.67, 0.54)
	var mat_col := Color(0.24, 0.36, 0.48)
	if ambient_temp == EWTypes.AmbientTemp.FROST:
		desk_col = Color(0.64, 0.72, 0.80)
		mat_col = Color(0.24, 0.35, 0.54)
	elif ambient_temp == EWTypes.AmbientTemp.ARID:
		desk_col = Color(0.74, 0.59, 0.45)
		mat_col = Color(0.38, 0.26, 0.28)

	var desk_mat := ShaderMaterial.new()
	desk_mat.shader = SHADER_CARDSTOCK
	desk_mat.set_shader_parameter("base_color", desk_col)
	desk_mat.set_shader_parameter("edge_color", desk_col.darkened(0.25))
	desk_mat.set_shader_parameter("grain_scale", 9.0)
	desk_mat.set_shader_parameter("roughness_val", 0.80)

	var table := MeshInstance3D.new()
	var tm := PlaneMesh.new()
	tm.size = Vector2(48.0, 48.0)
	table.mesh = tm
	table.material_override = desk_mat
	table.position = Vector3(cx, EWDioramaTerrainBuilder.ELEV_PIT_Y - 0.34, cz)
	table.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	desk_root.add_child(table)

	# Velvet presentation mat with champagne-gold trim frame cleanly cradling the diorama!
	var velvet_mat := ShaderMaterial.new()
	velvet_mat.shader = SHADER_CARDSTOCK
	velvet_mat.set_shader_parameter("base_color", mat_col)
	velvet_mat.set_shader_parameter("edge_color", mat_col.darkened(0.25))
	velvet_mat.set_shader_parameter("roughness_val", 0.94)
	var mat_sheet := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(float(w) + 2.2, 0.05, float(h) + 2.2)
	mat_sheet.mesh = mm
	mat_sheet.material_override = velvet_mat
	mat_sheet.position = Vector3(cx, EWDioramaTerrainBuilder.ELEV_PIT_Y - 0.30, cz)
	mat_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	desk_root.add_child(mat_sheet)

	var brass_mat := ShaderMaterial.new()
	brass_mat.shader = SHADER_CARDSTOCK
	brass_mat.set_shader_parameter("base_color", Color(0.84, 0.69, 0.38))
	brass_mat.set_shader_parameter("edge_color", Color(0.60, 0.46, 0.22))
	brass_mat.set_shader_parameter("roughness_val", 0.28)
	brass_mat.set_shader_parameter("metallic_val", 0.78)

	# Champagne-gold trim border around velvet mat
	var trim := MeshInstance3D.new()
	var trm := BoxMesh.new()
	trm.size = Vector3(float(w) + 2.36, 0.036, float(h) + 2.36)
	trim.mesh = trm
	trim.material_override = brass_mat
	trim.position = Vector3(cx, EWDioramaTerrainBuilder.ELEV_PIT_Y - 0.315, cz)
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	desk_root.add_child(trim)

	# Miniature antique brass astrolabe compass resting beside front-left desk edge
	var compass := MeshInstance3D.new()
	var crm := TorusMesh.new()
	crm.inner_radius = 0.85
	crm.outer_radius = 1.02
	crm.rings = 32
	compass.mesh = crm
	compass.material_override = brass_mat
	compass.position = Vector3(-1.35, EWDioramaTerrainBuilder.ELEV_PIT_Y - 0.22, float(h) - 0.7)
	desk_root.add_child(compass)

	# Sculpted multi-layered paper-cut colonnade arch frame along the far North edge!
	var arch_col := Color(0.78, 0.72, 0.62)
	if ambient_temp == EWTypes.AmbientTemp.ARID:
		arch_col = Color(0.76, 0.58, 0.42)
	elif ambient_temp == EWTypes.AmbientTemp.FROST:
		arch_col = Color(0.78, 0.85, 0.92)
	var arch_mat := ShaderMaterial.new()
	arch_mat.shader = SHADER_CARDSTOCK
	arch_mat.set_shader_parameter("base_color", arch_col)
	arch_mat.set_shader_parameter("edge_color", arch_col.darkened(0.26))
	var col_xs := [1.2, float(w) * 0.5, float(w) - 1.2]
	for px: float in col_xs:
		var pil := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.38, 2.05, 0.32)
		pil.mesh = pm
		pil.material_override = arch_mat
		pil.position = Vector3(px, 0.36, -0.58)
		desk_root.add_child(pil)
		var cap := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.52, 0.14, 0.42)
		cap.mesh = cm
		cap.material_override = brass_mat
		cap.position = Vector3(px, 1.42, -0.58)
		desk_root.add_child(cap)
	# Overhead arch beam uniting the colonnade pillars!
	var lintel := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(float(w) - 1.8, 0.28, 0.34)
	lintel.mesh = lm
	lintel.material_override = arch_mat
	lintel.position = Vector3(cx, 1.62, -0.58)
	desk_root.add_child(lintel)
	var cornice := MeshInstance3D.new()
	var cbm := BoxMesh.new()
	cbm.size = Vector3(float(w) - 1.5, 0.08, 0.44)
	cornice.mesh = cbm
	cornice.material_override = brass_mat
	cornice.position = Vector3(cx, 1.80, -0.58)
	desk_root.add_child(cornice)


func sync_frame(delta: float, frame: EWPresentationFrame, pack: EWVisualPack, fx: EWBoardFX) -> void:
	var st := frame.state
	if st == null:
		return

	if st.width != _last_grid_w or st.height != _last_grid_h or st.ambient_temp != _cur_biome:
		_last_grid_w = st.width
		_last_grid_h = st.height
		_apply_biome_atmosphere(st.ambient_temp)
		_rebuild_desk_props(st.width, st.height, st.ambient_temp)
		if fx_3d != null:
			fx_3d.set_board_bounds(st.width, st.height)
		_last_terrain_sig = -1
		_last_surface_sig = -1

	# 1. Diff-Sync Terrain & Surfaces/Air (zero per-frame mesh rebuild when idle!)
	var t_sig := _compute_terrain_sig(st)
	if t_sig != _last_terrain_sig:
		_last_terrain_sig = t_sig
		terrain_builder.rebuild_terrain(terrain_root, st)

	var s_sig := _compute_surface_air_sig(st)
	if s_sig != _last_surface_sig:
		_last_surface_sig = s_sig
		terrain_builder.rebuild_surfaces_and_air(surface_root, air_root, st)

	var tac_sig := _compute_tactical_sig(frame)
	if tac_sig != _last_tactical_sig:
		_last_tactical_sig = tac_sig
		terrain_builder.rebuild_tactical_inlays(tactical_root, frame)

	# 2. Update Camera (auto-fitted to grid + safe_rect + micro-parallax + shake!)
	var target_px := _pointer_ndc if _parallax_enabled else Vector2.ZERO
	_smooth_parallax = _smooth_parallax.lerp(target_px, clampf(delta * 5.0, 0.0, 1.0))
	var shake := fx.compute_shake_offset(frame.anim_time) if fx != null else Vector2.ZERO
	_update_camera_transform(shake)

	# 3. Sync Unit Rigs & Smooth Procedural Animations
	_sync_units(delta, st, frame, pack, fx)
	_sync_preview_ghosts(frame, pack)

	# 4. Tick 3D VFX & Ambient Particles
	if fx_3d != null:
		fx_3d.tick(delta, st.ambient_temp, st.wind)


func _update_camera_transform(shake_px: Vector2) -> void:
	if camera == null:
		return
	var w := float(maxi(4, _last_grid_w))
	var h := float(maxi(4, _last_grid_h))
	var yaw_rad := deg_to_rad(BASE_YAW_DEG + _smooth_parallax.x * 1.45)
	var pitch_rad := deg_to_rad(BASE_PITCH_DEG - _smooth_parallax.y * 1.10)
	_cam_yaw_rad = yaw_rad

	# Compute exact distance so the isometric board diamond fits squarely inside safe_rect!
	var vw := maxf(320.0, _view_size.x)
	var vh := maxf(200.0, _view_size.y)
	var sr := _safe_rect if (_safe_rect.size.x > 80.0 and _safe_rect.size.y > 80.0) else Rect2(Vector2.ZERO, _view_size)
	var safe_frac_x := clampf(sr.size.x / vw, 0.35, 1.0)
	var safe_frac_y := clampf(sr.size.y / vh, 0.35, 1.0)
	var aspect := vw / vh
	var tan_half_v := tan(deg_to_rad(CAMERA_FOV_DEG * 0.5))

	var ay := absf(yaw_rad)
	var span_x := w * cos(ay) + h * sin(ay)
	var span_z_proj := (w * sin(ay) + h * cos(ay)) * sin(pitch_rad) + 2.10
	var dist_y := (span_z_proj * 0.96) / maxf(0.1, 2.0 * tan_half_v * safe_frac_y)
	var dist_x := (span_x * 1.00) / maxf(0.1, 2.0 * tan_half_v * aspect * safe_frac_x)
	var dist := clampf(maxf(dist_x, dist_y), 11.5, 38.0)

	var board_center := Vector3(w * 0.5, 0.32, h * 0.5)
	var offset_dir := Vector3(sin(yaw_rad) * cos(pitch_rad), sin(pitch_rad), cos(yaw_rad) * cos(pitch_rad)).normalized()
	var cam_pos := board_center + offset_dir * dist

	# Build temporary look basis to compute screen-space offset for safe_rect centering + shake!
	var fwd := (board_center - cam_pos).normalized()
	var right_v := fwd.cross(Vector3.UP).normalized()
	var up_v := right_v.cross(fwd).normalized()

	var safe_center := sr.position + sr.size * 0.5
	var ndc_shift_x := (safe_center.x - vw * 0.5) / (vw * 0.5)
	var ndc_shift_y := (safe_center.y - vh * 0.5) / (vh * 0.5)
	var half_world_h := dist * tan_half_v
	var half_world_w := half_world_h * aspect

	# Shift look-at target opposite to safe_rect center so board lands DEAD CENTER inside safe_rect!
	var target := board_center - right_v * (ndc_shift_x * half_world_w) + up_v * (ndc_shift_y * half_world_h)
	target += right_v * (shake_px.x * 0.014) - up_v * (shake_px.y * 0.014)
	camera.look_at_from_position(target + offset_dir * dist, target, Vector3.UP)


func _sync_units(delta: float, st: EWState, frame: EWPresentationFrame, pack: EWVisualPack, fx: EWBoardFX) -> void:
	var alive_ids: Dictionary = {}
	for raw_id in st.bodies.keys():
		var bid: String = String(raw_id)
		var b: EWState.BodyEntity = st.bodies[bid]
		if b == null or b.hp <= 0:
			continue
		alive_ids[bid] = true
		var rig: EWDioramaUnitRig = unit_rigs.get(bid, null) as EWDioramaUnitRig
		if rig == null or rig.archetype != b.archetype:
			if rig != null:
				rig.queue_free()
			rig = EWDioramaUnitRig.new()
			rig.name = "Unit_" + bid
			rig.setup(b, pack, false)
			units_root.add_child(rig)
			unit_rigs[bid] = rig
		rig.sync_from_state(b, st, frame, pack, fx, _cam_yaw_rad)
		rig.tick_motion(delta, frame.anim_time)

	for old_id in unit_rigs.keys():
		if not alive_ids.has(old_id):
			var old_rig: EWDioramaUnitRig = unit_rigs[old_id] as EWDioramaUnitRig
			if is_instance_valid(old_rig):
				old_rig.queue_free()
			unit_rigs.erase(old_id)


func _sync_preview_ghosts(frame: EWPresentationFrame, pack: EWVisualPack) -> void:
	var gsig := 0
	if frame.preview_valid and frame.preview_state != null:
		gsig = frame.preview_state.compute_hash() ^ int(frame.hovered_tile.x * 919 + frame.hovered_tile.y * 37)
	if gsig == _last_ghost_sig:
		for gr: EWDioramaUnitRig in _ghost_rigs:
			if gr.sprite_quad != null:
				gr.sprite_quad.rotation = Vector3(-0.22, _cam_yaw_rad, 0.0)
		return
	_last_ghost_sig = gsig
	for gr: EWDioramaUnitRig in _ghost_rigs:
		if is_instance_valid(gr):
			gr.queue_free()
	_ghost_rigs.clear()

	if not frame.preview_valid or frame.preview_state == null or frame.state == null:
		return
	var st := frame.state
	var pst := frame.preview_state
	for raw_id in pst.bodies.keys():
		var bid: String = String(raw_id)
		var pb: EWState.BodyEntity = pst.bodies[bid]
		var ob: EWState.BodyEntity = st.bodies.get(bid, null) as EWState.BodyEntity
		if pb == null or pb.hp <= 0:
			continue
		if ob != null and ob.pos == pb.pos:
			continue
		var gr := EWDioramaUnitRig.new()
		gr.setup(pb, pack, true)
		ghosts_root.add_child(gr)
		gr.sync_from_state(pb, pst, frame, pack, null, _cam_yaw_rad)
		_ghost_rigs.append(gr)


func _compute_terrain_sig(st: EWState) -> int:
	var h := st.width * 31 + st.height * 97 + st.ambient_temp * 131
	for y in range(st.height):
		for x in range(st.width):
			var t := st.cell_at(Vector2i(x, y)).terrain
			h = hash([h, t.kind, t.material, t.elevation, t.durability, t.burning_fuel, t.temp_conductive_rounds, t.temp_brittle_rounds, t.is_water_source])
	return h


func _compute_surface_air_sig(st: EWState) -> int:
	var h := st.wind * 19
	for y in range(st.height):
		for x in range(st.width):
			var c := st.cell_at(Vector2i(x, y))
			if c.surface != null:
				var s := c.surface
				h = hash([h, x, y, s.substance, s.phase, s.spark, s.blight, s.fuel, s.ice_decay_pulses])
			if c.air != null:
				var a := c.air
				h = hash([h, x, y, 77, a.kind, a.spark, a.blight, a.lifespan])
	return h


func _compute_tactical_sig(frame: EWPresentationFrame) -> int:
	var st := frame.state
	return hash([
		st.compute_hash(),
		frame.hovered_tile,
		frame.active_mode,
		frame.active_skill_id,
		frame.selected_hero_id,
		frame.sandbox_edit_mode,
		frame.reachable_tiles.size(),
		frame.smart_reachable_tiles.size(),
		frame.smart_flux_tiles.size(),
		frame.valid_targets.size(),
		frame.preview_valid,
		frame.preview_state.compute_hash() if frame.preview_state != null else 0,
		frame.intent_now.size(),
	])
