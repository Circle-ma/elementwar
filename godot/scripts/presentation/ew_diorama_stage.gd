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
var _last_pack_id: int = -1

var _parallax_enabled: bool = true
var _dof_enabled: bool = true
var _pointer_ndc: Vector2 = Vector2.ZERO
var _smooth_parallax: Vector2 = Vector2.ZERO
var _safe_rect: Rect2 = Rect2()
var _view_size: Vector2 = Vector2(1600, 900)
var _cam_yaw_rad: float = deg_to_rad(BASE_YAW_DEG)
var _sky_mat: ProceduralSkyMaterial = null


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
	_rebuild_desk_props(8, 8, EWTypes.AmbientTemp.TEMPERATE, null)
	_update_camera_transform(Vector2.ZERO)


func _setup_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	# Genuine Studio ProceduralSky IBL so brushed gold, metal, water & oil reflect sunlit sky!
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = Color(0.46, 0.68, 0.94)
	_sky_mat.sky_horizon_color = Color(0.96, 0.91, 0.82)
	_sky_mat.ground_bottom_color = Color(0.48, 0.42, 0.36)
	_sky_mat.ground_horizon_color = Color(0.84, 0.78, 0.68)
	_sky_mat.sun_angle_max = 28.0
	_sky_mat.sun_curve = 0.14
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.76, 0.68, 0.56)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.85
	env.ambient_light_energy = 0.34
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.94
	env.glow_enabled = DisplayServer.get_name() != "headless"
	env.glow_intensity = 0.26
	env.glow_strength = 0.52
	env.glow_bloom = 0.07
	env.glow_hdr_threshold = 1.52
	env.ssao_enabled = DisplayServer.get_name() != "headless"
	env.ssao_radius = 0.48
	env.ssao_intensity = 2.25
	env.ssao_power = 1.65
	env.ssil_enabled = DisplayServer.get_name() != "headless"
	env.ssil_radius = 2.4
	env.ssil_intensity = 0.38
	world_env.environment = env
	add_child(world_env)


func _setup_lights() -> void:
	sun_light = DirectionalLight3D.new()
	sun_light.name = "SunLight"
	sun_light.light_color = Color(1.0, 0.93, 0.80)
	sun_light.light_energy = 1.42
	sun_light.shadow_enabled = DisplayServer.get_name() != "headless"
	sun_light.shadow_blur = 1.65
	sun_light.shadow_bias = 0.015
	sun_light.shadow_normal_bias = 0.45
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 22.0
	sun_light.rotation_degrees = Vector3(-44.0, -38.0, 0.0)
	add_child(sun_light)

	fill_light = DirectionalLight3D.new()
	fill_light.name = "SkyFillLight"
	fill_light.light_color = Color(0.56, 0.74, 1.0)
	fill_light.light_energy = 0.16
	fill_light.shadow_enabled = false
	fill_light.rotation_degrees = Vector3(-26.0, 134.0, 0.0)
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


func set_dof_enabled(on: bool) -> void:
	_dof_enabled = on
	if camera == null or DisplayServer.get_name() == "headless":
		return
	# Optional real physical far-only bokeh strictly behind the diorama (keeps 100% of board razor sharp!)
	if on:
		var attr := CameraAttributesPractical.new()
		attr.dof_blur_far_enabled = true
		attr.dof_blur_far_distance = 28.0
		attr.dof_blur_far_transition = 12.0
		attr.dof_blur_amount = 0.045
		camera.attributes = attr
	else:
		camera.attributes = null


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
		env.background_color = Color(0.74, 0.58, 0.44)
		if _sky_mat != null:
			_sky_mat.sky_top_color = Color(0.46, 0.62, 0.86)
			_sky_mat.sky_horizon_color = Color(0.98, 0.80, 0.60)
			_sky_mat.ground_horizon_color = Color(0.78, 0.58, 0.42)
		env.ambient_light_energy = 0.34
		sun_light.light_color = Color(1.0, 0.85, 0.64)
		sun_light.light_energy = 1.48
		sun_light.rotation_degrees = Vector3(-36.0, -44.0, 0.0)
		fill_light.light_color = Color(0.58, 0.68, 0.94)
		fill_light.light_energy = 0.16
	elif ambient_temp == EWTypes.AmbientTemp.FROST:
		env.background_color = Color(0.64, 0.74, 0.84)
		if _sky_mat != null:
			_sky_mat.sky_top_color = Color(0.32, 0.58, 0.94)
			_sky_mat.sky_horizon_color = Color(0.84, 0.92, 0.98)
			_sky_mat.ground_horizon_color = Color(0.64, 0.76, 0.88)
		env.ambient_light_energy = 0.38
		sun_light.light_color = Color(0.96, 0.98, 1.0)
		sun_light.light_energy = 1.28
		sun_light.rotation_degrees = Vector3(-40.0, -28.0, 0.0)
		fill_light.light_color = Color(0.54, 0.76, 1.0)
		fill_light.light_energy = 0.18
	else:
		# TEMPERATE sunlit golden afternoon (rich sunlit contrast & airy cool shadow crevices!)
		env.background_color = Color(0.74, 0.65, 0.52)
		if _sky_mat != null:
			_sky_mat.sky_top_color = Color(0.38, 0.62, 0.92)
			_sky_mat.sky_horizon_color = Color(0.94, 0.87, 0.76)
			_sky_mat.ground_horizon_color = Color(0.76, 0.68, 0.58)
		env.ambient_light_energy = 0.34
		sun_light.light_color = Color(1.0, 0.93, 0.80)
		sun_light.light_energy = 1.42
		sun_light.rotation_degrees = Vector3(-44.0, -38.0, 0.0)
		fill_light.light_color = Color(0.56, 0.74, 1.0)
		fill_light.light_energy = 0.16


func _rebuild_desk_props(w: int, h: int, ambient_temp: int, pack: EWVisualPack = null) -> void:
	terrain_builder.clear_children(desk_root)
	var cx := float(w) * 0.5
	var cz := float(h) * 0.5

	# Sunlit honey-oak atelier desk (with real seamless oak wood PBR texture!) + jewel-toned linen mat
	var desk_col := Color(0.86, 0.78, 0.66)
	var mat_col := Color(0.20, 0.34, 0.48)
	if ambient_temp == EWTypes.AmbientTemp.FROST:
		desk_col = Color(0.76, 0.82, 0.88)
		mat_col = Color(0.22, 0.34, 0.54)
	elif ambient_temp == EWTypes.AmbientTemp.ARID:
		desk_col = Color(0.86, 0.72, 0.58)
		mat_col = Color(0.36, 0.24, 0.28)

	var desk_tex: Texture2D = pack.get_texture("mat.desk_atelier") if pack != null else null
	var desk_nrm: Texture2D = pack.get_normal_texture("mat.desk_atelier") if pack != null else null
	var desk_mat := ShaderMaterial.new()
	desk_mat.shader = SHADER_CARDSTOCK
	desk_mat.set_shader_parameter("base_color", desk_col)
	desk_mat.set_shader_parameter("edge_color", desk_col.darkened(0.20))
	desk_mat.set_shader_parameter("tex_scale", 0.14)
	desk_mat.set_shader_parameter("tex_blend", 0.90)
	desk_mat.set_shader_parameter("normal_depth", 0.72)
	desk_mat.set_shader_parameter("roughness_val", 0.68)
	if desk_tex != null:
		desk_mat.set_shader_parameter("use_albedo_tex", true)
		desk_mat.set_shader_parameter("albedo_tex", desk_tex)
	if desk_nrm != null:
		desk_mat.set_shader_parameter("use_normal_tex", true)
		desk_mat.set_shader_parameter("normal_tex", desk_nrm)

	var table := MeshInstance3D.new()
	var tm := PlaneMesh.new()
	tm.size = Vector2(56.0, 56.0)
	table.mesh = tm
	table.material_override = desk_mat
	table.position = Vector3(cx, EWDioramaTerrainBuilder.ELEV_PIT_Y - 0.34, cz)
	table.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	desk_root.add_child(table)

	# Velvet presentation mat with gleaming champagne-gold beveled frame cradling the diorama!
	var velvet_mat := ShaderMaterial.new()
	velvet_mat.shader = SHADER_CARDSTOCK
	velvet_mat.set_shader_parameter("base_color", mat_col)
	velvet_mat.set_shader_parameter("edge_color", mat_col.darkened(0.28))
	velvet_mat.set_shader_parameter("roughness_val", 0.92)
	velvet_mat.set_shader_parameter("grain_scale", 34.0)
	var mat_sheet := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(float(w) + 2.1, 0.048, float(h) + 2.1)
	mat_sheet.mesh = mm
	mat_sheet.material_override = velvet_mat
	mat_sheet.position = Vector3(cx, EWDioramaTerrainBuilder.ELEV_PIT_Y - 0.30, cz)
	mat_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	desk_root.add_child(mat_sheet)

	var brass_mat := ShaderMaterial.new()
	brass_mat.shader = SHADER_CARDSTOCK
	brass_mat.set_shader_parameter("base_color", Color(0.88, 0.74, 0.42))
	brass_mat.set_shader_parameter("edge_color", Color(0.64, 0.50, 0.24))
	brass_mat.set_shader_parameter("roughness_val", 0.22)
	brass_mat.set_shader_parameter("metallic_val", 0.88)

	# Champagne-gold trim border around velvet mat
	var trim := MeshInstance3D.new()
	var trm := BoxMesh.new()
	trm.size = Vector3(float(w) + 2.28, 0.036, float(h) + 2.28)
	trim.mesh = trm
	trim.material_override = brass_mat
	trim.position = Vector3(cx, EWDioramaTerrainBuilder.ELEV_PIT_Y - 0.315, cz)
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	desk_root.add_child(trim)

	# Sculpted Classical Japanese Papercraft Twin-Arch Colonnade Backdrop along North rim!
	var stone_vk := "mat.stone_arid" if ambient_temp == EWTypes.AmbientTemp.ARID else (
		"mat.stone_frost" if ambient_temp == EWTypes.AmbientTemp.FROST else "mat.stone_temperate"
	)
	var arch_col := Color(0.86, 0.82, 0.74)
	if ambient_temp == EWTypes.AmbientTemp.ARID:
		arch_col = Color(0.84, 0.66, 0.48)
	elif ambient_temp == EWTypes.AmbientTemp.FROST:
		arch_col = Color(0.84, 0.90, 0.96)
	var arch_mat := ShaderMaterial.new()
	arch_mat.shader = SHADER_CARDSTOCK
	arch_mat.set_shader_parameter("base_color", arch_col)
	arch_mat.set_shader_parameter("edge_color", arch_col.darkened(0.24))
	arch_mat.set_shader_parameter("tex_scale", 0.45)
	arch_mat.set_shader_parameter("normal_depth", 0.78)
	if pack != null and pack.get_texture(stone_vk) != null:
		arch_mat.set_shader_parameter("use_albedo_tex", true)
		arch_mat.set_shader_parameter("albedo_tex", pack.get_texture(stone_vk))
		if pack.get_normal_texture(stone_vk) != null:
			arch_mat.set_shader_parameter("use_normal_tex", true)
			arch_mat.set_shader_parameter("normal_tex", pack.get_normal_texture(stone_vk))

	var col_xs: Array[float] = [1.15, float(w) * 0.5, float(w) - 1.15]
	var az := -0.62
	for px: float in col_xs:
		# Stepped base plinth
		var plinth := MeshInstance3D.new()
		plinth.mesh = terrain_builder._get_beveled_box(Vector3(0.54, 0.24, 0.48), 0.035)
		plinth.material_override = arch_mat
		plinth.position = Vector3(px, -0.50, az)
		desk_root.add_child(plinth)
		# Fluted 12-sided cylindrical classical column
		var pil := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.165
		pm.bottom_radius = 0.195
		pm.height = 1.88
		pm.radial_segments = 12
		pil.mesh = pm
		pil.material_override = arch_mat
		pil.position = Vector3(px, 0.52, az)
		desk_root.add_child(pil)
		# Gilded capital collar + abacus
		var collar := MeshInstance3D.new()
		var clm := CylinderMesh.new()
		clm.top_radius = 0.23
		clm.bottom_radius = 0.17
		clm.height = 0.14
		clm.radial_segments = 12
		collar.mesh = clm
		collar.material_override = brass_mat
		collar.position = Vector3(px, 1.50, az)
		desk_root.add_child(collar)
		var abacus := MeshInstance3D.new()
		abacus.mesh = terrain_builder._get_beveled_box(Vector3(0.52, 0.11, 0.44), 0.025)
		abacus.material_override = arch_mat
		abacus.position = Vector3(px, 1.62, az)
		desk_root.add_child(abacus)

	# Twin graceful semicircular sculpted arches springing cleanly between column capitals!
	var arch_rise := 0.52
	for bay in range(2):
		var x0: float = col_xs[bay] + 0.14
		var x1: float = col_xs[bay + 1] - 0.14
		var mid_x := (x0 + x1) * 0.5
		var rad := (x1 - x0) * 0.5
		var segs := 14
		for si in range(segs):
			var a0 := PI * float(si) / float(segs)
			var a1 := PI * float(si + 1) / float(segs)
			var am := (a0 + a1) * 0.5
			var p0 := Vector2(mid_x - cos(a0) * rad, 1.54 + sin(a0) * arch_rise)
			var p1 := Vector2(mid_x - cos(a1) * rad, 1.54 + sin(a1) * arch_rise)
			var pm_2d := (p0 + p1) * 0.5
			var seg_v := p1 - p0
			var voussoir := MeshInstance3D.new()
			voussoir.mesh = terrain_builder._get_beveled_box(Vector3(seg_v.length() * 1.16, 0.22, 0.32), 0.022)
			voussoir.material_override = brass_mat if (si == 6 or si == 7) else arch_mat
			voussoir.position = Vector3(pm_2d.x, pm_2d.y, az)
			voussoir.rotation.z = atan2(seg_v.y, seg_v.x)
			desk_root.add_child(voussoir)

	# Molded overhanging top entablature resting flush across the arch crowns!
	var top_y: float = 1.54 + arch_rise + 0.16
	var lintel := MeshInstance3D.new()
	lintel.mesh = terrain_builder._get_beveled_box(Vector3(float(w) - 1.55, 0.20, 0.38), 0.032)
	lintel.material_override = arch_mat
	lintel.position = Vector3(cx, top_y, az)
	desk_root.add_child(lintel)
	var cornice := MeshInstance3D.new()
	cornice.mesh = terrain_builder._get_beveled_box(Vector3(float(w) - 1.32, 0.085, 0.48), 0.022)
	cornice.material_override = brass_mat
	cornice.position = Vector3(cx, top_y + 0.135, az)
	desk_root.add_child(cornice)


func sync_frame(delta: float, frame: EWPresentationFrame, pack: EWVisualPack, fx: EWBoardFX) -> void:
	var st := frame.state
	if st == null:
		return

	var p_id := pack.get_instance_id() if pack != null else 0
	if st.width != _last_grid_w or st.height != _last_grid_h or st.ambient_temp != _cur_biome or p_id != _last_pack_id:
		_last_grid_w = st.width
		_last_grid_h = st.height
		_last_pack_id = p_id
		_apply_biome_atmosphere(st.ambient_temp)
		_rebuild_desk_props(st.width, st.height, st.ambient_temp, pack)
		if fx_3d != null:
			fx_3d.set_board_bounds(st.width, st.height)
		_last_terrain_sig = -1
		_last_surface_sig = -1

	# 1. Diff-Sync Terrain & Surfaces/Air (zero per-frame mesh rebuild when idle!)
	var t_sig := _compute_terrain_sig(st)
	if t_sig != _last_terrain_sig:
		_last_terrain_sig = t_sig
		terrain_builder.rebuild_terrain(terrain_root, st, pack)

	var s_sig := _compute_surface_air_sig(st)
	if s_sig != _last_surface_sig:
		_last_surface_sig = s_sig
		terrain_builder.rebuild_surfaces_and_air(surface_root, air_root, st, pack)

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
