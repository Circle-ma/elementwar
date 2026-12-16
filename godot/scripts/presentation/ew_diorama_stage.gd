class_name EWDioramaStage
extends Node3D

## ELEMENT WARS v5 - Sunlit 3D Japanese Papercraft Miniature Diorama Stage
## Owns Camera3D (auto-fitted to arbitrary grid sizes + HUD safe_rect + micro-parallax),
## 3 active biome lighting presets, sunlit cartographer desk backdrop, procedural 3D terrain,
## 3D unit rig pool, preview ghosts, and real-time 3D VFX. Strictly read-only vs EWState.

const SHADER_CARDSTOCK := preload("res://shaders/paper_cardstock_3d.gdshader")
const SHADER_ELEMENT := preload("res://shaders/paper_element_3d.gdshader")

const BASE_YAW_DEG: float = -32.0
const BASE_PITCH_DEG: float = 34.0
const CAMERA_FOV_DEG: float = 26.0

var camera: Camera3D = null
var sun_light: DirectionalLight3D = null
var fill_light: DirectionalLight3D = null
var rim_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null

var desk_root: Node3D = null
var godrays_root: Node3D = null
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
var _lantern_lights: Array[Dictionary] = []
var _astrolabe_rings: Array[Node3D] = []
var _banner_mats: Array[ShaderMaterial] = []

var _cur_biome: int = -99
var _cur_scenario_id: String = ""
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
var _orbit_yaw_deg: float = 0.0
var _smooth_orbit_yaw: float = 0.0
var _orbit_pitch_deg: float = 0.0
var _smooth_orbit_pitch: float = 0.0
var _zoom_factor: float = 1.0
var _smooth_zoom: float = 1.0
var _pan_offset: Vector2 = Vector2.ZERO
var _smooth_pan: Vector2 = Vector2.ZERO
var _camera_dragging: bool = false
var _focus_tile: Vector2i = Vector2i(-1, -1)
var _smooth_focus_offset: Vector3 = Vector3.ZERO
var _stage_time: float = 0.0
var _safe_rect: Rect2 = Rect2()
var _smooth_safe_rect: Rect2 = Rect2()
var _safe_rect_ready: bool = false
var _view_size: Vector2 = Vector2(1600, 900)
var _cam_yaw_rad: float = deg_to_rad(BASE_YAW_DEG)
var _sky_mat: ProceduralSkyMaterial = null
var _hover_reticle: MeshInstance3D = null
var _hover_sandbox_mode: int = -1


func _ready() -> void:
	_setup_environment()
	_setup_lights()
	_setup_camera()

	desk_root = Node3D.new()
	desk_root.name = "SanctuaryBackdrop"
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

	godrays_root = Node3D.new()
	godrays_root.name = "GodRaysRoot"
	add_child(godrays_root)

	fx_3d = EWDioramaFX3D.new()
	fx_3d.name = "DioramaFX3D"
	add_child(fx_3d)

	_apply_biome_atmosphere(EWTypes.AmbientTemp.TEMPERATE, "")
	_rebuild_desk_props(8, 8, EWTypes.AmbientTemp.TEMPERATE, "", null)
	_update_camera_transform(Vector2.ZERO)


func _setup_environment() -> void:
	var has_gpu := DisplayServer.get_name() != "headless"
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = Color(0.14, 0.28, 0.54)
	_sky_mat.sky_horizon_color = Color(0.86, 0.72, 0.54)
	_sky_mat.ground_bottom_color = Color(0.08, 0.10, 0.15)
	_sky_mat.ground_horizon_color = Color(0.32, 0.30, 0.28)
	_sky_mat.sun_angle_max = 26.0
	_sky_mat.sun_curve = 0.12
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.14, 0.18, 0.24)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.88
	env.ambient_light_energy = 0.18
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.94
	env.tonemap_white = 4.6
	env.adjustment_enabled = has_gpu
	env.adjustment_contrast = 1.14
	env.adjustment_saturation = 1.14
	env.glow_enabled = has_gpu
	env.glow_intensity = 0.32
	env.glow_strength = 0.56
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.42
	env.ssao_enabled = has_gpu
	env.ssao_radius = 0.64
	env.ssao_intensity = 3.10
	env.ssao_power = 1.95
	env.ssil_enabled = false
	env.fog_enabled = has_gpu
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.76, 0.66, 0.54)
	env.fog_light_energy = 0.65
	env.fog_depth_begin = 22.0
	env.fog_depth_end = 56.0
	env.fog_density = 0.65
	env.volumetric_fog_enabled = has_gpu
	env.volumetric_fog_density = 0.015
	env.volumetric_fog_albedo = Color(1.0, 0.92, 0.78)
	env.volumetric_fog_emission = Color(0.18, 0.14, 0.09)
	env.volumetric_fog_emission_energy = 0.26
	env.volumetric_fog_anisotropy = 0.56
	env.volumetric_fog_length = 42.0
	world_env.environment = env
	add_child(world_env)


func _setup_lights() -> void:
	var has_gpu := DisplayServer.get_name() != "headless"
	sun_light = DirectionalLight3D.new()
	sun_light.name = "SunLight"
	sun_light.light_color = Color(1.0, 0.90, 0.72)
	sun_light.light_energy = 2.05
	sun_light.shadow_enabled = has_gpu
	sun_light.shadow_blur = 1.45
	sun_light.shadow_bias = 0.014
	sun_light.shadow_normal_bias = 0.35
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun_light.directional_shadow_max_distance = 24.0
	sun_light.rotation_degrees = Vector3(-38.0, -36.0, 0.0)
	add_child(sun_light)

	fill_light = DirectionalLight3D.new()
	fill_light.name = "SkyFillLight"
	fill_light.light_color = Color(0.42, 0.66, 1.0)
	fill_light.light_energy = 0.22
	fill_light.shadow_enabled = false
	fill_light.rotation_degrees = Vector3(-24.0, 142.0, 0.0)
	add_child(fill_light)

	rim_light = DirectionalLight3D.new()
	rim_light.name = "SanctuaryRimLight"
	rim_light.light_color = Color(1.0, 0.88, 0.66)
	rim_light.light_energy = 0.34
	rim_light.shadow_enabled = false
	rim_light.rotation_degrees = Vector3(-22.0, 28.0, 0.0)
	add_child(rim_light)


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.name = "DioramaCamera"
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = CAMERA_FOV_DEG
	camera.near = 1.0
	camera.far = 140.0
	camera.current = true
	add_child(camera)


func set_dof_enabled(on: bool) -> void:
	_dof_enabled = on
	if camera == null or DisplayServer.get_name() == "headless":
		return
	if on:
		var attr := CameraAttributesPractical.new()
		attr.dof_blur_far_enabled = true
		attr.dof_blur_far_distance = 27.0
		attr.dof_blur_far_transition = 12.0
		attr.dof_blur_amount = 0.048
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


func set_camera_orbit(yaw_offset_deg: float, zoom_factor: float) -> void:
	_orbit_yaw_deg = clampf(yaw_offset_deg, -180.0, 180.0)
	_zoom_factor = clampf(zoom_factor, 0.58, 1.45)


func set_camera_pitch(pitch_offset_deg: float) -> void:
	_orbit_pitch_deg = clampf(pitch_offset_deg, -12.0, 22.0)


func set_camera_pan(pan: Vector2) -> void:
	_pan_offset = pan.limit_length(3.8)


func set_camera_dragging(active: bool) -> void:
	_camera_dragging = active


func set_focus_tile(coord: Vector2i) -> void:
	_focus_tile = coord


func play_timeline(state: EWState, timeline: Dictionary) -> void:
	if fx_3d != null:
		fx_3d.play_timeline(state, timeline)


func clear_fx() -> void:
	if fx_3d != null:
		fx_3d.clear()


func _apply_biome_atmosphere(ambient_temp: int, scenario_id: String = "") -> void:
	var is_boss := scenario_id == "boss_furnace"
	_cur_biome = ambient_temp
	_cur_scenario_id = scenario_id
	var env := world_env.environment
	if ambient_temp == EWTypes.AmbientTemp.ARID:
		env.background_color = Color(0.14, 0.08, 0.07) if is_boss else Color(0.19, 0.12, 0.09)
		if _sky_mat != null:
			_sky_mat.sky_top_color = Color(0.14, 0.14, 0.26) if is_boss else Color(0.24, 0.30, 0.48)
			_sky_mat.sky_horizon_color = Color(0.95, 0.56, 0.26)
			_sky_mat.ground_bottom_color = Color(0.08, 0.04, 0.04)
			_sky_mat.ground_horizon_color = Color(0.42, 0.22, 0.12)
		env.ambient_light_energy = 0.12 if is_boss else 0.14
		env.fog_light_color = Color(0.50, 0.26, 0.14)
		env.volumetric_fog_albedo = Color(1.0, 0.70, 0.40)
		env.volumetric_fog_emission = Color(0.24, 0.10, 0.03) if is_boss else Color(0.18, 0.08, 0.03)
		env.volumetric_fog_density = 0.016 if is_boss else 0.013
		sun_light.light_color = Color(1.0, 0.86, 0.58)
		sun_light.light_energy = 2.42
		sun_light.rotation_degrees = Vector3(-34.0, -42.0, 0.0)
		fill_light.light_color = Color(0.32, 0.42, 0.78)
		fill_light.light_energy = 0.14
		rim_light.light_color = Color(1.0, 0.60, 0.24)
		rim_light.light_energy = 0.42 if is_boss else 0.32
	elif ambient_temp == EWTypes.AmbientTemp.FROST:
		env.background_color = Color(0.07, 0.13, 0.24)
		if _sky_mat != null:
			_sky_mat.sky_top_color = Color(0.06, 0.18, 0.44)
			_sky_mat.sky_horizon_color = Color(0.54, 0.74, 0.94)
			_sky_mat.ground_bottom_color = Color(0.04, 0.08, 0.16)
			_sky_mat.ground_horizon_color = Color(0.18, 0.30, 0.48)
		env.ambient_light_energy = 0.18
		env.fog_light_color = Color(0.40, 0.58, 0.78)
		env.volumetric_fog_albedo = Color(0.66, 0.84, 1.0)
		env.volumetric_fog_emission = Color(0.06, 0.13, 0.24)
		env.volumetric_fog_density = 0.015
		sun_light.light_color = Color(0.90, 0.96, 1.0)
		sun_light.light_energy = 1.72
		sun_light.rotation_degrees = Vector3(-36.0, -30.0, 0.0)
		fill_light.light_color = Color(0.24, 0.56, 0.96)
		fill_light.light_energy = 0.20
		rim_light.light_color = Color(0.56, 0.88, 1.0)
		rim_light.light_energy = 0.38
	else:
		# TEMPERATE golden-hour sunlit sanctuary (deep rich shadow contrast + warm atmospheric scatter!)
		env.background_color = Color(0.10, 0.14, 0.20)
		if _sky_mat != null:
			_sky_mat.sky_top_color = Color(0.10, 0.24, 0.50)
			_sky_mat.sky_horizon_color = Color(0.88, 0.74, 0.56)
			_sky_mat.ground_bottom_color = Color(0.06, 0.08, 0.12)
			_sky_mat.ground_horizon_color = Color(0.26, 0.25, 0.22)
		env.ambient_light_energy = 0.18
		env.fog_light_color = Color(0.68, 0.60, 0.48)
		env.volumetric_fog_albedo = Color(1.0, 0.90, 0.72)
		env.volumetric_fog_emission = Color(0.15, 0.12, 0.07)
		env.volumetric_fog_density = 0.014
		sun_light.light_color = Color(1.0, 0.88, 0.68)
		sun_light.light_energy = 1.96
		sun_light.rotation_degrees = Vector3(-36.0, -36.0, 0.0)
		fill_light.light_color = Color(0.32, 0.56, 0.94)
		fill_light.light_energy = 0.18
		rim_light.light_color = Color(1.0, 0.86, 0.60)
		rim_light.light_energy = 0.32


func _make_stage_mat(
	base_col: Color, edge_col: Color, rough: float, metal: float,
	tex: Texture2D = null, nrm: Texture2D = null, rgh: Texture2D = null,
	t_scale: float = 0.42, n_depth: float = 0.85, t_blend: float = 0.86
) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_CARDSTOCK
	m.set_shader_parameter("base_color", base_col)
	m.set_shader_parameter("edge_color", edge_col)
	m.set_shader_parameter("roughness_val", rough)
	m.set_shader_parameter("metallic_val", metal)
	m.set_shader_parameter("tex_scale", t_scale)
	m.set_shader_parameter("normal_depth", n_depth)
	m.set_shader_parameter("tex_blend", t_blend)
	if tex != null:
		m.set_shader_parameter("use_albedo_tex", true)
		m.set_shader_parameter("albedo_tex", tex)
	if nrm != null:
		m.set_shader_parameter("use_normal_tex", true)
		m.set_shader_parameter("normal_tex", nrm)
	if rgh != null:
		m.set_shader_parameter("use_roughness_tex", true)
		m.set_shader_parameter("roughness_tex", rgh)
	return m


func _make_elem_mat(
	mode_i: int, pcol: Color, acol: Color, em_str: float,
	f_speed: float = 1.1, flow: Vector2 = Vector2.RIGHT, r_prio: int = 0
) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_ELEMENT
	m.render_priority = r_prio
	m.set_shader_parameter("mode", mode_i)
	m.set_shader_parameter("primary_color", pcol)
	m.set_shader_parameter("accent_color", acol)
	m.set_shader_parameter("emission_strength", em_str)
	m.set_shader_parameter("flow_speed", f_speed)
	m.set_shader_parameter("flow_dir", flow)
	return m


func _rebuild_desk_props(w: int, h: int, ambient_temp: int, scenario_id: String = "", pack: EWVisualPack = null) -> void:
	terrain_builder.clear_children(desk_root)
	if godrays_root != null:
		terrain_builder.clear_children(godrays_root)
	_lantern_lights.clear()
	_astrolabe_rings.clear()
	_banner_mats.clear()

	var fw := float(w)
	var fh := float(h)
	var cx := fw * 0.5
	var cz := fh * 0.5
	var is_arid := ambient_temp == EWTypes.AmbientTemp.ARID
	var is_frost := ambient_temp == EWTypes.AmbientTemp.FROST
	var is_boss := scenario_id == "boss_furnace"
	var has_gpu := DisplayServer.get_name() != "headless"

	var stone_vk := "mat.stone_arid" if is_arid else ("mat.stone_frost" if is_frost else "mat.stone_temperate")
	var wall_vk := "mat.stone_wall" if (pack != null and pack.get_texture("mat.stone_wall") != null) else stone_vk
	var st_tex: Texture2D = pack.get_texture(wall_vk) if pack != null else null
	var st_nrm: Texture2D = pack.get_normal_texture(wall_vk) if pack != null else null
	var st_rgh: Texture2D = EWDioramaTerrainBuilder.get_optional_roughness(pack, wall_vk)
	var mt_tex: Texture2D = pack.get_texture("mat.metal_brass") if pack != null else null
	var mt_nrm: Texture2D = pack.get_normal_texture("mat.metal_brass") if pack != null else null
	var mt_rgh: Texture2D = EWDioramaTerrainBuilder.get_optional_roughness(pack, "mat.metal_brass")
	var vel_tex: Texture2D = pack.get_texture("mat.velvet_cloth") if pack != null else null
	var vel_nrm: Texture2D = pack.get_normal_texture("mat.velvet_cloth") if pack != null else null
	var desk_tex: Texture2D = pack.get_texture("mat.desk_atelier") if pack != null else null
	var desk_nrm: Texture2D = pack.get_normal_texture("mat.desk_atelier") if pack != null else null
	var desk_rgh: Texture2D = EWDioramaTerrainBuilder.get_optional_roughness(pack, "mat.desk_atelier")

	# 1. Deep Grounded Museum Gallery Plinth far below (ZERO bright empty flat beige desert!)
	var plinth_col := Color(0.08, 0.07, 0.08) if is_arid else (Color(0.06, 0.10, 0.18) if is_frost else Color(0.09, 0.09, 0.10))
	var plinth_mat := _make_stage_mat(plinth_col, plinth_col.darkened(0.45), 0.78, 0.04, desk_tex, desk_nrm, desk_rgh, 0.10, 0.65, 0.65)
	plinth_mat.set_shader_parameter("world_vignette", 0.88)
	plinth_mat.set_shader_parameter("vignette_center", Vector2(cx, cz))
	plinth_mat.set_shader_parameter("vignette_radius", maxf(fw, fh) * 1.45)
	var gallery_floor := MeshInstance3D.new()
	var gfm := PlaneMesh.new()
	gfm.size = Vector2(96.0, 96.0)
	gallery_floor.mesh = gfm
	gallery_floor.material_override = plinth_mat
	gallery_floor.position = Vector3(cx, -2.35, cz)
	gallery_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	desk_root.add_child(gallery_floor)

	# Shared Sanctuary Architectural Materials
	var arch_col := Color(0.76, 0.56, 0.40) if is_arid else (Color(0.74, 0.83, 0.92) if is_frost else Color(0.82, 0.77, 0.68))
	var dark_stone_col := Color(0.16, 0.11, 0.11) if is_arid else (Color(0.14, 0.22, 0.34) if is_frost else Color(0.19, 0.20, 0.21))
	var arch_mat := _make_stage_mat(arch_col, arch_col.darkened(0.28), 0.78, 0.0, st_tex, st_nrm, st_rgh, 0.46, 0.92, 0.88)
	var terrace_mat := _make_stage_mat(dark_stone_col, dark_stone_col.darkened(0.34), 0.82, 0.0, st_tex, st_nrm, st_rgh, 0.36, 0.96, 0.84)
	var brass_mat := _make_stage_mat(Color(0.88, 0.72, 0.36), Color(0.56, 0.42, 0.18), 0.22, 0.88, mt_tex, mt_nrm, mt_rgh, 0.90, 0.70, 0.75)
	var iron_mat := _make_stage_mat(Color(0.22, 0.25, 0.30), Color(0.11, 0.13, 0.17), 0.36, 0.78, mt_tex, mt_nrm, mt_rgh, 0.95, 0.75, 0.65)
	var velvet_col := Color(0.32, 0.12, 0.15) if is_arid else (Color(0.14, 0.26, 0.44) if is_frost else Color(0.14, 0.28, 0.38))
	var velvet_mat := _make_stage_mat(velvet_col, velvet_col.darkened(0.35), 0.92, 0.0, vel_tex, vel_nrm, null, 0.72, 0.85, 0.82)

	# 2. Multi-Tiered Sculpted Sanctuary Island Foundation + Recessed Elemental Moat!
	var t3 := MeshInstance3D.new()
	t3.mesh = terrain_builder._get_beveled_box(Vector3(fw + 6.4, 0.72, fh + 6.4), 0.16)
	t3.material_override = terrace_mat
	t3.position = Vector3(cx, -2.02, cz)
	desk_root.add_child(t3)

	var v_collar := MeshInstance3D.new()
	v_collar.mesh = terrain_builder._get_beveled_box(Vector3(fw + 7.1, 0.14, fh + 7.1), 0.04)
	v_collar.material_override = velvet_mat
	v_collar.position = Vector3(cx, -2.28, cz)
	v_collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	desk_root.add_child(v_collar)

	var v_trim := MeshInstance3D.new()
	v_trim.mesh = terrain_builder._get_beveled_box(Vector3(fw + 7.35, 0.06, fh + 7.35), 0.02)
	v_trim.material_override = brass_mat
	v_trim.position = Vector3(cx, -2.32, cz)
	v_trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	desk_root.add_child(v_trim)

	# Sunken Outer Moat Sheet circling the sanctuary (Water / Controlled Volcanic Magma / Deep Glacial Ice)
	var moat_mat: ShaderMaterial
	if is_arid:
		moat_mat = _make_elem_mat(9, Color(0.84, 0.24, 0.04, 0.96), Color(1.0, 0.66, 0.18), 1.22 if is_boss else 1.08, 1.2, Vector2(0.7, 0.4), -3)
	elif is_frost:
		moat_mat = _make_elem_mat(1, Color(0.07, 0.24, 0.48, 0.94), Color(0.62, 0.88, 1.0), 0.44, 0.8, Vector2(0.6, -0.4), -3)
	else:
		moat_mat = _make_elem_mat(0, Color(0.03, 0.32, 0.54, 0.92), Color(0.58, 0.90, 0.98), 0.32, 1.0, Vector2(0.8, 0.25), -3)
		if pack != null and pack.get_texture("mat.water_vellum") != null:
			moat_mat.set_shader_parameter("use_surface_tex", true)
			moat_mat.set_shader_parameter("surface_tex", pack.get_texture("mat.water_vellum"))
			if pack.get_normal_texture("mat.water_vellum") != null:
				moat_mat.set_shader_parameter("surface_normal_tex", pack.get_normal_texture("mat.water_vellum"))
	var moat := MeshInstance3D.new()
	var mm := PlaneMesh.new()
	mm.size = Vector2(fw + 5.7, fh + 5.7)
	moat.mesh = mm
	moat.material_override = moat_mat
	moat.position = Vector3(cx, -1.62, cz)
	moat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	desk_root.add_child(moat)

	# Tier 2 Stepped Masonry Promenade cradling the board + carved outer retaining curbs
	var t2 := MeshInstance3D.new()
	t2.mesh = terrain_builder._get_beveled_box(Vector3(fw + 3.4, 0.82, fh + 3.4), 0.12)
	t2.material_override = arch_mat if not is_arid else terrace_mat
	t2.position = Vector3(cx, -1.48, cz)
	desk_root.add_child(t2)

	var t1 := MeshInstance3D.new()
	t1.mesh = terrain_builder._get_beveled_box(Vector3(fw + 1.85, 0.42, fh + 1.85), 0.08)
	t1.material_override = arch_mat
	t1.position = Vector3(cx, -1.04, cz)
	desk_root.add_child(t1)

	# Carved stone buttress piers descending around all 4 flanks into the moat
	for bi in range(4):
		var frac := (float(bi) + 0.5) / 4.0
		var bx := lerpf(0.5, fw - 0.5, frac)
		var bz := lerpf(0.5, fh - 0.5, frac)
		for side_p: Vector3 in [
			Vector3(bx, -1.35, -1.55), Vector3(bx, -1.35, fh + 1.55),
			Vector3(-1.55, -1.35, bz), Vector3(fw + 1.55, -1.35, bz),
		]:
			var pier := MeshInstance3D.new()
			pier.mesh = terrain_builder._get_beveled_box(Vector3(0.46, 1.05, 0.46), 0.05)
			pier.material_override = terrace_mat
			pier.position = side_p
			desk_root.add_child(pier)

	# 3. Four Carved Corner Bastions (NW & NE tall triumphal towers; SW & SE low non-occluding!)
	var corners := [
		[Vector3(-1.05, -0.95, -1.05), true],
		[Vector3(fw + 1.05, -0.95, -1.05), true],
		[Vector3(-1.05, -1.02, fh + 1.05), false],
		[Vector3(fw + 1.05, -1.02, fh + 1.05), false],
	]
	for cr: Array in corners:
		var cp: Vector3 = cr[0] as Vector3
		var is_back: bool = bool(cr[1])
		var bh := 1.48 if is_back else 0.92
		var bast := MeshInstance3D.new()
		bast.mesh = terrain_builder._get_beveled_box(Vector3(1.18, bh, 1.18), 0.08)
		bast.material_override = terrace_mat
		bast.position = Vector3(cp.x, cp.y + bh * 0.5 - 0.45, cp.z)
		desk_root.add_child(bast)
		var cap := MeshInstance3D.new()
		cap.mesh = terrain_builder._get_beveled_box(Vector3(1.30, 0.14, 1.30), 0.03)
		cap.material_override = brass_mat
		cap.position = Vector3(cp.x, cp.y + bh - 0.42, cp.z)
		desk_root.add_child(cap)
		if not is_back:
			_add_lantern_post(Vector3(cp.x, cp.y + bh - 0.20, cp.z), brass_mat, iron_mat, is_frost, is_arid, has_gpu, 0.85)

	# Low carved stone balustrades framing South & West foreground edges (stay strictly below y = -0.35!)
	for bi in range(5):
		var t_pos := lerpf(0.4, fw - 0.4, float(bi) / 4.0)
		var post_s := MeshInstance3D.new()
		post_s.mesh = terrain_builder._get_beveled_box(Vector3(0.22, 0.36, 0.22), 0.03)
		post_s.material_override = arch_mat
		post_s.position = Vector3(t_pos, -0.78, fh + 0.85)
		desk_root.add_child(post_s)
		var post_w := MeshInstance3D.new()
		post_w.mesh = terrain_builder._get_beveled_box(Vector3(0.22, 0.36, 0.22), 0.03)
		post_w.material_override = arch_mat
		post_w.position = Vector3(-0.85, -0.78, t_pos)
		desk_root.add_child(post_w)
	var rail_s := MeshInstance3D.new()
	rail_s.mesh = terrain_builder._get_beveled_box(Vector3(fw + 0.6, 0.09, 0.18), 0.02)
	rail_s.material_override = brass_mat
	rail_s.position = Vector3(cx, -0.58, fh + 0.85)
	desk_root.add_child(rail_s)
	var rail_w := MeshInstance3D.new()
	rail_w.mesh = terrain_builder._get_beveled_box(Vector3(0.18, 0.09, fh + 0.6), 0.02)
	rail_w.material_override = brass_mat
	rail_w.position = Vector3(-0.85, -0.58, cz)
	desk_root.add_child(rail_w)

	# 4. Grand Interlocking Multi-Arch Sanctuary Colonnade wrapping BOTH North & East Edges!
	_build_colonnade_wing(fw, -1.02, false, arch_mat, terrace_mat, brass_mat, iron_mat, is_frost, is_arid, has_gpu)
	_build_colonnade_wing(fh, fw + 1.02, true, arch_mat, terrace_mat, brass_mat, iron_mat, is_frost, is_arid, has_gpu)

	# Wind-swaying silk banners draped from the North & East colonnade piers
	var ban_col := Color(0.68, 0.16, 0.14) if is_arid else (Color(0.14, 0.44, 0.72) if is_frost else Color(0.16, 0.34, 0.56))
	var ban_mat := _make_stage_mat(ban_col, ban_col.darkened(0.32), 0.86, 0.0, vel_tex, vel_nrm, null, 1.4, 0.7, 0.70)
	ban_mat.set_shader_parameter("banner_sway", 0.12)
	ban_mat.set_shader_parameter("banner_wind", Vector2(0.85, 0.35))
	_banner_mats.append(ban_mat)
	for bp: Array in [
		[Vector3(0.65, 1.15, -1.26), 0.0],
		[Vector3(fw - 0.65, 1.15, -1.26), 0.0],
		[Vector3(fw + 1.26, 1.15, 0.65), PI * 0.5],
		[Vector3(fw + 1.26, 1.15, fh - 0.65), PI * 0.5],
	]:
		_add_cloth_banner(bp[0] as Vector3, float(bp[1]), ban_mat, brass_mat)

	# 5. Bespoke Biome Living Architectural Set-Pieces + Dense Handcrafted Outer Periphery!
	if is_arid:
		_build_arid_forge_setpieces(fw, fh, is_boss, arch_mat, terrace_mat, brass_mat, iron_mat, has_gpu)
	elif is_frost:
		_build_frost_shrine_setpieces(fw, fh, arch_mat, terrace_mat, brass_mat, has_gpu)
	else:
		_build_temperate_aqueduct_setpieces(fw, fh, arch_mat, terrace_mat, brass_mat, has_gpu)

	terrain_builder.build_outer_periphery(
		desk_root, fw, fh, ambient_temp, is_boss,
		{"arch": arch_mat, "terrace": terrace_mat, "brass": brass_mat, "iron": iron_mat}, has_gpu
	)
	EWDioramaMeshBatcher.batch_static_children(desk_root)

	# 6. Slanted 3D Volumetric Sunbeam God-Ray Shafts in upper atmosphere!
	if has_gpu:
		_build_volumetric_god_rays(fw, fh, ambient_temp, is_boss)


func _build_colonnade_wing(
	span: float, fixed_axis: float, is_east: bool,
	arch_mat: Material, terrace_mat: Material, brass_mat: Material, iron_mat: Material,
	is_frost: bool, is_arid: bool, has_gpu: bool
) -> void:
	var pts: Array[float] = [0.65, span * 0.36, span * 0.64, span - 0.65]
	var base_y := -0.78
	var col_h := 1.92
	var cap_y := base_y + col_h

	for p_val: float in pts:
		var pos := Vector3(fixed_axis, 0.0, p_val) if is_east else Vector3(p_val, 0.0, fixed_axis)
		var plinth := MeshInstance3D.new()
		plinth.mesh = terrain_builder._get_beveled_box(Vector3(0.60, 0.36, 0.60), 0.04)
		plinth.material_override = terrace_mat
		plinth.position = Vector3(pos.x, base_y + 0.18, pos.z)
		desk_root.add_child(plinth)

		var pil := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.17
		pm.bottom_radius = 0.21
		pm.height = col_h - 0.32
		pm.radial_segments = 12
		pil.mesh = pm
		pil.material_override = arch_mat
		pil.position = Vector3(pos.x, base_y + 0.32 + pm.height * 0.5, pos.z)
		desk_root.add_child(pil)

		var collar := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.25
		cm.bottom_radius = 0.17
		cm.height = 0.15
		cm.radial_segments = 12
		collar.mesh = cm
		collar.material_override = brass_mat
		collar.position = Vector3(pos.x, cap_y - 0.02, pos.z)
		desk_root.add_child(collar)

		var abac := MeshInstance3D.new()
		abac.mesh = terrain_builder._get_beveled_box(Vector3(0.56, 0.12, 0.56), 0.025)
		abac.material_override = arch_mat
		abac.position = Vector3(pos.x, cap_y + 0.10, pos.z)
		desk_root.add_child(abac)

	# 3 interlocking semicircular voussoir stone arches + hanging flickering brass lanterns!
	var arch_rise := 0.56
	for bay in range(pts.size() - 1):
		var a_start: float = pts[bay] + 0.16
		var a_end: float = pts[bay + 1] - 0.16
		var mid_v := (a_start + a_end) * 0.5
		var rad := (a_end - a_start) * 0.5
		var segs := 12
		for si in range(segs):
			var th0 := PI * float(si) / float(segs)
			var th1 := PI * float(si + 1) / float(segs)
			var p0 := Vector2(mid_v - cos(th0) * rad, cap_y + 0.08 + sin(th0) * arch_rise)
			var p1 := Vector2(mid_v - cos(th1) * rad, cap_y + 0.08 + sin(th1) * arch_rise)
			var pm2 := (p0 + p1) * 0.5
			var sv := p1 - p0
			var v_box := MeshInstance3D.new()
			var vsz := Vector3(0.36, 0.24, sv.length() * 1.18) if is_east else Vector3(sv.length() * 1.18, 0.24, 0.36)
			v_box.mesh = terrain_builder._get_beveled_box(vsz, 0.022)
			v_box.material_override = brass_mat if (si == 5 or si == 6) else arch_mat
			v_box.position = Vector3(fixed_axis, pm2.y, pm2.x) if is_east else Vector3(pm2.x, pm2.y, fixed_axis)
			var ang := atan2(sv.y, sv.x)
			if is_east:
				v_box.rotation.x = -ang
			else:
				v_box.rotation.z = ang
			desk_root.add_child(v_box)

		# Hanging brass lantern suspended from the crown of the central & outer arch bays
		if bay == 1 or (bay == 0 and not is_east) or (bay == 2 and is_east):
			var lpos := Vector3(fixed_axis, cap_y + 0.24, mid_v) if is_east else Vector3(mid_v, cap_y + 0.24, fixed_axis)
			_add_hanging_lantern(lpos, brass_mat, iron_mat, is_frost, is_arid, has_gpu)

	# Continuous overhanging stone entablature + gilded cornice crowning the colonnade!
	var top_y := cap_y + arch_rise + 0.22
	var lintel_sz := Vector3(0.48, 0.26, span - 0.65) if is_east else Vector3(span - 0.65, 0.26, 0.48)
	var lintel := MeshInstance3D.new()
	lintel.mesh = terrain_builder._get_beveled_box(lintel_sz, 0.036)
	lintel.material_override = arch_mat
	lintel.position = Vector3(fixed_axis, top_y, span * 0.5) if is_east else Vector3(span * 0.5, top_y, fixed_axis)
	desk_root.add_child(lintel)

	var corn_sz := Vector3(0.62, 0.10, span - 0.35) if is_east else Vector3(span - 0.35, 0.10, 0.62)
	var cornice := MeshInstance3D.new()
	cornice.mesh = terrain_builder._get_beveled_box(corn_sz, 0.025)
	cornice.material_override = brass_mat
	cornice.position = Vector3(fixed_axis, top_y + 0.16, span * 0.5) if is_east else Vector3(span * 0.5, top_y + 0.16, fixed_axis)
	desk_root.add_child(cornice)


func _add_hanging_lantern(
	pos: Vector3, brass_mat: Material, iron_mat: Material,
	is_frost: bool, is_arid: bool, has_gpu: bool
) -> void:
	var rod := MeshInstance3D.new()
	rod.mesh = terrain_builder._get_cyl(0.018, 0.44)
	rod.material_override = iron_mat
	rod.position = pos + Vector3(0.0, 0.22, 0.0)
	desk_root.add_child(rod)
	_add_lantern_body(pos, brass_mat, is_frost, is_arid, has_gpu, 1.35)


func _add_lantern_post(
	pos: Vector3, brass_mat: Material, iron_mat: Material,
	is_frost: bool, is_arid: bool, has_gpu: bool, energy: float
) -> void:
	var pole := MeshInstance3D.new()
	pole.mesh = terrain_builder._get_cyl(0.032, 0.36)
	pole.material_override = iron_mat
	pole.position = pos + Vector3(0.0, -0.14, 0.0)
	desk_root.add_child(pole)
	_add_lantern_body(pos + Vector3(0.0, 0.08, 0.0), brass_mat, is_frost, is_arid, has_gpu, energy)


func _add_lantern_body(
	pos: Vector3, brass_mat: Material, is_frost: bool, is_arid: bool, has_gpu: bool, energy: float
) -> void:
	var cap := MeshInstance3D.new()
	cap.mesh = terrain_builder._get_cyl(0.14, 0.06)
	cap.material_override = brass_mat
	cap.position = pos + Vector3(0.0, 0.10, 0.0)
	desk_root.add_child(cap)
	var foot := MeshInstance3D.new()
	foot.mesh = terrain_builder._get_cyl(0.11, 0.05)
	foot.material_override = brass_mat
	foot.position = pos + Vector3(0.0, -0.10, 0.0)
	desk_root.add_child(foot)

	var lcol := Color(0.54, 0.90, 1.0) if is_frost else (Color(1.0, 0.52, 0.16) if is_arid else Color(1.0, 0.76, 0.32))
	var glass := MeshInstance3D.new()
	glass.mesh = terrain_builder._get_cyl(0.095, 0.16)
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.albedo_color = lcol.lightened(0.28)
	gmat.emission_enabled = true
	gmat.emission = lcol
	gmat.emission_energy_multiplier = 2.6
	glass.material_override = gmat
	glass.position = pos
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	desk_root.add_child(glass)

	if has_gpu:
		var omni := OmniLight3D.new()
		omni.light_color = lcol
		omni.light_energy = energy
		omni.omni_range = 5.2
		omni.omni_attenuation = 1.35
		omni.position = pos + Vector3(0.0, -0.05, 0.0)
		desk_root.add_child(omni)
		_lantern_lights.append({"light": omni, "base": energy, "phase": pos.x * 1.7 + pos.z * 2.3})


func _add_cloth_banner(pos: Vector3, yaw_rot: float, ban_mat: Material, brass_mat: Material) -> void:
	var bar := MeshInstance3D.new()
	bar.mesh = terrain_builder._get_beveled_box(Vector3(0.56, 0.05, 0.05), 0.01)
	bar.material_override = brass_mat
	bar.position = pos + Vector3(0.0, 0.52, 0.0)
	bar.rotation.y = yaw_rot
	desk_root.add_child(bar)

	var cloth := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.46, 1.05)
	qm.subdivide_depth = 6
	qm.subdivide_width = 2
	cloth.mesh = qm
	cloth.material_override = ban_mat
	cloth.position = pos
	cloth.rotation.y = yaw_rot
	desk_root.add_child(cloth)


func _build_temperate_aqueduct_setpieces(
	fw: float, fh: float, arch_mat: Material, terrace_mat: Material, brass_mat: Material, has_gpu: bool
) -> void:
	# 1. Animated Cascading 3D Waterfalls spilling from bronze aqueduct sluices into swirling mist!
	var wf_mat := _make_elem_mat(7, Color(0.08, 0.56, 0.84, 0.88), Color(0.88, 0.98, 1.0), 0.42, 3.4, Vector2(0.0, 1.0), 1)
	var mist_mat := _make_elem_mat(5, Color(0.86, 0.96, 1.0, 0.52), Color(1.0, 0.98, 0.92), 0.48, 1.0, Vector2(0.6, 0.3), 1)

	var falls := [
		[Vector3(-1.38, -0.58, 2.35), Vector3(0.0, -PI * 0.5, 0.12), 0.82, 2.15],
		[Vector3(fw + 0.86, 0.02, 2.55), Vector3(0.0, -PI * 0.5, -0.10), 0.72, 3.25],
		[Vector3(2.45, 0.02, -0.86), Vector3(0.10, 0.0, 0.0), 0.78, 3.25],
	]
	for fl: Array in falls:
		var fp: Vector3 = fl[0] as Vector3
		var frot: Vector3 = fl[1] as Vector3
		var fw_w := float(fl[2])
		var fh_h := float(fl[3])
		# Bronze sluice spout lip
		var spout := MeshInstance3D.new()
		spout.mesh = terrain_builder._get_beveled_box(Vector3(fw_w * 0.85, 0.14, 0.48), 0.025)
		spout.material_override = brass_mat
		spout.position = fp + Vector3(0.0, fh_h * 0.5 + 0.04, 0.0)
		spout.rotation = frot
		desk_root.add_child(spout)

		var sheet := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(fw_w, fh_h)
		qm.subdivide_depth = 6
		sheet.mesh = qm
		sheet.material_override = wf_mat
		sheet.position = fp
		sheet.rotation = frot
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		desk_root.add_child(sheet)

		# Swirling 3D volumetric plunge-pool mist clouds at waterfall base!
		for mi in range(4):
			var ang := float(mi) * PI * 0.5 + 0.3
			var puff := MeshInstance3D.new()
			puff.mesh = terrain_builder._get_sphere(0.32 + float(mi % 2) * 0.10)
			puff.material_override = mist_mat
			puff.position = Vector3(fp.x + cos(ang) * 0.36, -1.52 + float(mi % 2) * 0.14, fp.z + sin(ang) * 0.36)
			puff.scale = Vector3(1.2, 0.65, 1.2)
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			desk_root.add_child(puff)

	# 2. Sculptural Multi-Tiered Folded-Origami Cedar & Sakura Bonsai Trees (ZERO pink blobs / bottom clutter!)
	var cyp_dark := _make_stage_mat(Color(0.13, 0.32, 0.20), Color(0.06, 0.18, 0.11), 0.86, 0.0)
	var cyp_lit := _make_stage_mat(Color(0.24, 0.48, 0.28), Color(0.12, 0.28, 0.16), 0.84, 0.0)
	var blos_deep := _make_stage_mat(Color(0.82, 0.46, 0.54), Color(0.54, 0.24, 0.32), 0.84, 0.0)
	var blos_top := _make_stage_mat(Color(0.96, 0.80, 0.82), Color(0.76, 0.52, 0.58), 0.80, 0.0)
	var trunk_mat := _make_stage_mat(Color(0.32, 0.20, 0.13), Color(0.16, 0.10, 0.06), 0.86, 0.0)

	for cp: Vector3 in [
		Vector3(-2.15, -1.10, -1.45), Vector3(-2.30, -1.10, 0.65),
		Vector3(fw + 2.15, -1.10, -1.35), Vector3(fw + 2.25, -1.10, 1.65),
		Vector3(1.15, -1.10, -2.25), Vector3(fw - 1.25, -1.10, -2.20),
	]:
		_add_origami_cypress(cp, cyp_dark, cyp_lit, trunk_mat, terrace_mat, 0.96 + fmod(absf(cp.x * 0.29 + cp.z * 0.17), 0.36))

	# Positioned cleanly on back/east outer sanctuary gardens — ZERO overlap with bottom command dock!
	for bp: Vector3 in [
		Vector3(fw + 2.15, -1.08, fh - 1.25),
		Vector3(fw * 0.50, -1.08, -2.25),
	]:
		_add_origami_blossom(bp, blos_deep, blos_top, trunk_mat, terrace_mat)

	# Subtle warm aqua caustic bounce under the main waterfall
	if has_gpu:
		var wlgt := OmniLight3D.new()
		wlgt.light_color = Color(0.38, 0.86, 1.0)
		wlgt.light_energy = 1.05
		wlgt.omni_range = 4.6
		wlgt.position = Vector3(-1.6, -1.1, 2.35)
		desk_root.add_child(wlgt)

	# Ornamental stone aqueduct crown channel running atop North & East arches
	var top_w := _make_elem_mat(0, Color(0.06, 0.48, 0.76, 0.90), Color(0.78, 0.96, 1.0), 0.38, 1.4, Vector2.RIGHT, -1)
	var ch_n := MeshInstance3D.new()
	ch_n.mesh = terrain_builder._get_box(Vector3(fw - 0.9, 0.05, 0.24))
	ch_n.material_override = top_w
	ch_n.position = Vector3(fw * 0.5, 2.05, -1.02)
	desk_root.add_child(ch_n)
	var ch_e := MeshInstance3D.new()
	ch_e.mesh = terrain_builder._get_box(Vector3(0.24, 0.05, fh - 0.9))
	ch_e.material_override = top_w
	ch_e.position = Vector3(fw + 1.02, 2.05, fh * 0.5)
	desk_root.add_child(ch_e)
	var _unused_refs := [arch_mat, terrace_mat]
	if _unused_refs.is_empty():
		pass


func _add_origami_cypress(
	base_p: Vector3, dark_mat: Material, lit_mat: Material, trunk_mat: Material, stone_mat: Material, sc: float
) -> void:
	## Sculptural Japanese folded-origami tiered cedar with stone planter & wide angled hexagonal boughs!
	var planter := MeshInstance3D.new()
	planter.mesh = terrain_builder._get_beveled_box(Vector3(0.56 * sc, 0.18 * sc, 0.56 * sc), 0.03 * sc)
	planter.material_override = stone_mat
	planter.position = base_p + Vector3(0.0, 0.09 * sc, 0.0)
	desk_root.add_child(planter)

	var tr := MeshInstance3D.new()
	var trm := CylinderMesh.new()
	trm.top_radius = 0.055 * sc
	trm.bottom_radius = 0.105 * sc
	trm.height = 0.95 * sc
	trm.radial_segments = 6
	tr.mesh = trm
	tr.material_override = trunk_mat
	tr.position = base_p + Vector3(0.0, 0.56 * sc, 0.0)
	desk_root.add_child(tr)

	for ti in range(5):
		var tier := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		var r_bot := (0.58 - float(ti) * 0.095) * sc
		cm.top_radius = (0.14 if ti < 4 else 0.025) * sc
		cm.bottom_radius = r_bot
		cm.height = (0.30 - float(ti) * 0.015) * sc
		cm.radial_segments = 6
		tier.mesh = cm
		tier.material_override = lit_mat if (ti % 2 == 1) else dark_mat
		tier.position = base_p + Vector3(0.0, (0.86 + float(ti) * 0.30) * sc, 0.0)
		tier.rotation.y = float(ti) * 0.52
		desk_root.add_child(tier)


func _add_origami_blossom(
	base_p: Vector3, deep_mat: Material, top_mat: Material, trunk_mat: Material, stone_mat: Material
) -> void:
	## Sculptural Japanese folded-origami sakura bonsai with faceted hexagonal petal canopies (ZERO spheres!)
	var planter := MeshInstance3D.new()
	planter.mesh = terrain_builder._get_beveled_box(Vector3(0.62, 0.20, 0.62), 0.035)
	planter.material_override = stone_mat
	planter.position = base_p + Vector3(0.0, 0.10, 0.0)
	desk_root.add_child(planter)

	var tr := MeshInstance3D.new()
	var trm := CylinderMesh.new()
	trm.top_radius = 0.055
	trm.bottom_radius = 0.115
	trm.height = 1.05
	trm.radial_segments = 6
	tr.mesh = trm
	tr.material_override = trunk_mat
	tr.position = base_p + Vector3(0.0, 0.62, 0.0)
	tr.rotation = Vector3(0.12, 0.35, -0.14)
	desk_root.add_child(tr)

	# Forked bough supporting asymmetric folded-origami canopy pads!
	var bough := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.035
	bm.bottom_radius = 0.06
	bm.height = 0.62
	bm.radial_segments = 6
	bough.mesh = bm
	bough.material_override = trunk_mat
	bough.position = base_p + Vector3(-0.24, 0.88, 0.14)
	bough.rotation = Vector3(0.32, 0.4, 0.68)
	desk_root.add_child(bough)

	var pads := [
		[Vector3(0.04, 1.18, -0.04), 0.56, 0.24, 0.15, deep_mat],
		[Vector3(0.06, 1.34, -0.02), 0.42, 0.20, 0.68, top_mat],
		[Vector3(-0.36, 1.02, 0.20), 0.38, 0.18, 0.42, deep_mat],
		[Vector3(-0.34, 1.15, 0.20), 0.28, 0.15, 0.94, top_mat],
		[Vector3(0.38, 1.06, -0.18), 0.36, 0.17, 1.15, top_mat],
	]
	for pd: Array in pads:
		var fan := MeshInstance3D.new()
		var fm := CylinderMesh.new()
		fm.top_radius = float(pd[1]) * 0.48
		fm.bottom_radius = float(pd[1])
		fm.height = float(pd[2])
		fm.radial_segments = 6
		fan.mesh = fm
		fan.material_override = pd[4] as Material
		fan.position = base_p + (pd[0] as Vector3)
		fan.rotation = Vector3(0.06, float(pd[3]), -0.05)
		desk_root.add_child(fan)


func _build_arid_forge_setpieces(
	fw: float, fh: float, is_boss: bool,
	arch_mat: Material, terrace_mat: Material, brass_mat: Material, iron_mat: Material, has_gpu: bool
) -> void:
	# 1. Molten Forge Slag Conduits & Pouring Lava-Amber Cascades + Cooled Basalt Rock Shelves!
	var slag_mat := _make_elem_mat(9, Color(0.92, 0.30, 0.05, 0.96), Color(1.0, 0.76, 0.24), 1.48, 2.0, Vector2(0.0, 1.0), 0)
	var basalt_mat := _make_stage_mat(Color(0.13, 0.10, 0.12), Color(0.05, 0.04, 0.05), 0.84, 0.08)
	var basalt_rocks := [
		[Vector3(-2.35, -1.52, 1.65), 0.62, 0.34], [Vector3(-2.15, -1.55, 5.20), 0.74, 0.28],
		[Vector3(-1.85, -1.50, 7.65), 0.68, 0.32], [Vector3(1.55, -1.54, fh + 2.25), 0.76, 0.30],
		[Vector3(5.45, -1.52, fh + 2.18), 0.68, 0.34], [Vector3(fw + 2.15, -1.52, 6.20), 0.72, 0.32],
		[Vector3(fw + 2.25, -1.50, 2.40), 0.66, 0.36], [Vector3(2.85, -1.54, -2.25), 0.70, 0.30],
	]
	for br: Array in basalt_rocks:
		var bp: Vector3 = br[0] as Vector3
		var rad := float(br[1])
		var bh := float(br[2])
		var rock := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = rad * 0.78
		cm.bottom_radius = rad * 1.08
		cm.height = bh
		cm.radial_segments = 6
		rock.mesh = cm
		rock.material_override = basalt_mat
		rock.position = bp
		rock.rotation.y = bp.x * 0.7 + bp.z * 0.5
		desk_root.add_child(rock)
	var spouts := [
		[Vector3(-1.38, -0.58, 3.2), Vector3(0.0, -PI * 0.5, 0.12), 0.62, 2.05],
		[Vector3(fw + 0.86, 0.04, 3.8), Vector3(0.0, -PI * 0.5, -0.10), 0.56, 3.15],
		[Vector3(4.0, 0.04, -0.86), Vector3(0.10, 0.0, 0.0), 0.64, 3.15],
	]
	for sp: Array in spouts:
		var sp_p: Vector3 = sp[0] as Vector3
		var sp_r: Vector3 = sp[1] as Vector3
		var sw := float(sp[2])
		var sh := float(sp[3])
		var chute := MeshInstance3D.new()
		chute.mesh = terrain_builder._get_beveled_box(Vector3(sw + 0.24, 0.22, 0.56), 0.03)
		chute.material_override = iron_mat
		chute.position = sp_p + Vector3(0.0, sh * 0.5 + 0.06, 0.0)
		chute.rotation = sp_r
		desk_root.add_child(chute)

		var fall := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(sw, sh)
		fall.mesh = qm
		fall.material_override = slag_mat
		fall.position = sp_p
		fall.rotation = sp_r
		fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		desk_root.add_child(fall)

		if has_gpu:
			var mlgt := OmniLight3D.new()
			mlgt.light_color = Color(1.0, 0.44, 0.12)
			mlgt.light_energy = 2.15 if is_boss else 1.75
			mlgt.omni_range = 6.2
			mlgt.position = Vector3(sp_p.x, -1.05, sp_p.z)
			desk_root.add_child(mlgt)
			_lantern_lights.append({"light": mlgt, "base": mlgt.light_energy, "phase": sp_p.x + sp_p.z})

	# 2. Industrial Foundry Smokestack Towers & Suspended Brass Chains!
	for fp: Vector3 in [
		Vector3(-2.15, -1.25, -1.65), Vector3(fw + 2.15, -1.25, -1.65),
		Vector3(fw + 2.25, -1.25, fh - 1.25),
	]:
		var stack := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.28
		cm.bottom_radius = 0.46
		cm.height = 3.2
		cm.radial_segments = 8
		stack.mesh = cm
		stack.material_override = terrace_mat
		stack.position = fp + Vector3(0.0, 1.6, 0.0)
		desk_root.add_child(stack)
		var crown := MeshInstance3D.new()
		crown.mesh = terrain_builder._get_torus(0.28, 0.36)
		crown.material_override = brass_mat
		crown.position = fp + Vector3(0.0, 3.15, 0.0)
		desk_root.add_child(crown)
		var braz := MeshInstance3D.new()
		braz.mesh = terrain_builder._get_sphere(0.24)
		braz.material_override = slag_mat
		braz.position = fp + Vector3(0.0, 3.24, 0.0)
		desk_root.add_child(braz)

	# Suspended segmented brass chains hanging between corner bastions and foundry arches
	for ch_x: float in [1.9, fw - 1.9]:
		for link_i in range(6):
			var lk := MeshInstance3D.new()
			lk.mesh = terrain_builder._get_torus(0.045, 0.072)
			lk.material_override = brass_mat
			lk.position = Vector3(ch_x, 1.92 - float(link_i) * 0.14, -1.45)
			lk.rotation = Vector3(PI * 0.5, float(link_i % 2) * PI * 0.5, 0.0)
			desk_root.add_child(lk)

	# 3. BOSS FURNACE MONUMENTAL ROTATING GOLDEN CELESTIAL ASTROLABE RINGS!
	if is_boss:
		var astro_center := Vector3(fw + 0.55, 1.82, -0.55)
		var rune_mat := _make_elem_mat(8, Color(0.20, 0.84, 1.0, 0.90), Color(1.0, 0.88, 0.44), 1.65, 1.4, Vector2.RIGHT, 1)
		var ring_defs := [
			[1.48, 1.66, Vector3(1.18, -0.68, 0.26), brass_mat],
			[1.98, 2.14, Vector3(0.95, -0.68, -0.42), brass_mat],
			[2.48, 2.60, Vector3(1.36, -0.68, 0.14), rune_mat],
		]
		for rd: Array in ring_defs:
			var pivot := Node3D.new()
			pivot.position = astro_center
			pivot.rotation = rd[2] as Vector3
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = float(rd[0])
			tm.outer_radius = float(rd[1])
			tm.rings = 48
			tm.ring_segments = 12
			ring.mesh = tm
			ring.material_override = rd[3] as Material
			pivot.add_child(ring)
			# 4 gilded astrolabe cardinal nodes mounted around each ring
			for ni in range(4):
				var na := float(ni) * PI * 0.5
				var rad_m := (float(rd[0]) + float(rd[1])) * 0.5
				var node_orb := MeshInstance3D.new()
				node_orb.mesh = terrain_builder._get_sphere(0.16)
				node_orb.material_override = brass_mat
				node_orb.position = Vector3(cos(na) * rad_m, 0.0, sin(na) * rad_m)
				pivot.add_child(node_orb)
			desk_root.add_child(pivot)
			_astrolabe_rings.append(pivot)

		if has_gpu:
			var blgt := OmniLight3D.new()
			blgt.light_color = Color(1.0, 0.74, 0.34)
			blgt.light_energy = 2.6
			blgt.omni_range = 10.5
			blgt.position = astro_center
			desk_root.add_child(blgt)
	var _keep_ref := arch_mat
	if _keep_ref == null:
		pass


func _build_frost_shrine_setpieces(
	fw: float, fh: float, arch_mat: Material, terrace_mat: Material, brass_mat: Material, has_gpu: bool
) -> void:
	# 1. Towering Translucent Faceted Glacial Crystal Spires rising around the Frost Altar!
	var crys_mat := _make_elem_mat(1, Color(0.12, 0.52, 0.88, 0.88), Color(0.84, 0.97, 1.0), 0.82, 0.8, Vector2.RIGHT, 0)
	var clusters := [
		[Vector3(-1.85, -1.15, 0.65), 1.25],
		[Vector3(-1.75, -1.15, -1.55), 1.38],
		[Vector3(fw + 1.75, -1.15, -1.45), 1.45],
		[Vector3(fw + 1.85, -1.15, fh - 1.55), 1.15],
		[Vector3(2.25, -1.15, -1.95), 1.22],
		[Vector3(fw - 1.95, -1.15, -1.95), 1.18],
	]
	for cl: Array in clusters:
		var cp: Vector3 = cl[0] as Vector3
		var sc := float(cl[1])
		var sub_spires := [
			[Vector3(0.0, 1.45 * sc, 0.0), 0.04 * sc, 0.34 * sc, 2.9 * sc, Vector3(0.06, 0.3, -0.05)],
			[Vector3(-0.36 * sc, 0.92 * sc, 0.24 * sc), 0.03 * sc, 0.24 * sc, 1.85 * sc, Vector3(0.22, 1.1, -0.24)],
			[Vector3(0.34 * sc, 0.84 * sc, -0.22 * sc), 0.03 * sc, 0.22 * sc, 1.68 * sc, Vector3(-0.18, 2.0, 0.26)],
		]
		for ss: Array in sub_spires:
			var sp := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = float(ss[1])
			cm.bottom_radius = float(ss[2])
			cm.height = float(ss[3])
			cm.radial_segments = 6
			sp.mesh = cm
			sp.material_override = crys_mat
			sp.position = cp + (ss[0] as Vector3)
			sp.rotation = ss[4] as Vector3
			desk_root.add_child(sp)

	# 2. Carved Nordic Wind-Shrine Gate crowning the NE Sanctum Corner!
	var gate_pos := Vector3(fw + 0.95, -0.35, -0.95)
	for side_off: float in [-0.72, 0.72]:
		var gp := MeshInstance3D.new()
		gp.mesh = terrain_builder._get_beveled_box(Vector3(0.28, 2.75, 0.28), 0.04)
		gp.material_override = terrace_mat
		gp.position = gate_pos + Vector3(side_off * 0.7, 1.38, side_off * 0.7)
		gp.rotation.y = PI * 0.25
		desk_root.add_child(gp)
	var beam := MeshInstance3D.new()
	beam.mesh = terrain_builder._get_beveled_box(Vector3(2.45, 0.26, 0.38), 0.04)
	beam.material_override = arch_mat
	beam.position = gate_pos + Vector3(0.0, 2.68, 0.0)
	beam.rotation.y = -PI * 0.25
	desk_root.add_child(beam)
	var crest := MeshInstance3D.new()
	crest.mesh = terrain_builder._get_beveled_box(Vector3(2.85, 0.12, 0.50), 0.025)
	crest.material_override = brass_mat
	crest.position = gate_pos + Vector3(0.0, 2.88, 0.0)
	crest.rotation.y = -PI * 0.25
	desk_root.add_child(crest)

	# 3. Frozen Cascading Icicle Falls + Sculpted Fractured Sapphire Ice Floes across the Moat!
	var floe_mat := _make_stage_mat(Color(0.62, 0.80, 0.94), Color(0.24, 0.44, 0.68), 0.24, 0.05)
	var floes := [
		[Vector3(-2.30, -1.54, 2.10), Vector3(1.15, 0.14, 0.82), 0.35],
		[Vector3(-2.10, -1.54, 5.65), Vector3(1.32, 0.16, 0.94), -0.42],
		[Vector3(1.85, -1.54, fh + 2.25), Vector3(1.42, 0.15, 0.88), 0.28],
		[Vector3(5.60, -1.54, fh + 2.18), Vector3(1.24, 0.16, 0.86), -0.55],
		[Vector3(fw + 2.20, -1.54, 5.45), Vector3(1.05, 0.15, 1.28), 0.48],
		[Vector3(fw + 2.25, -1.54, 1.85), Vector3(0.95, 0.16, 1.18), -0.25],
		[Vector3(2.45, -1.54, -2.28), Vector3(1.36, 0.15, 0.78), 0.18],
	]
	for fl: Array in floes:
		var fp: Vector3 = fl[0] as Vector3
		var fsz: Vector3 = fl[1] as Vector3
		var floe := MeshInstance3D.new()
		floe.mesh = terrain_builder._get_beveled_box(fsz, 0.045)
		floe.material_override = floe_mat
		floe.position = fp
		floe.rotation.y = float(fl[2])
		desk_root.add_child(floe)
		var ridge := MeshInstance3D.new()
		ridge.mesh = terrain_builder._get_prism(Vector3(0.32, 0.36, 0.28))
		ridge.material_override = crys_mat
		ridge.position = fp + Vector3(0.14, 0.20, -0.08)
		ridge.rotation = Vector3(0.12, float(fl[2]) * 2.0, -0.15)
		desk_root.add_child(ridge)

	for ic_x: float in [1.6, 2.2, 2.8, 5.2, 5.8]:
		var ic := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.14
		cm.bottom_radius = 0.015
		cm.height = 1.45 + fmod(ic_x * 0.37, 0.65)
		cm.radial_segments = 6
		ic.mesh = cm
		ic.material_override = crys_mat
		ic.position = Vector3(ic_x, -0.75, -1.42)
		desk_root.add_child(ic)

	# Cool Cerulean Aurora Sky-Bounce OmniLight3D pools around crystal spires
	if has_gpu:
		for al_p: Vector3 in [Vector3(-1.8, 0.6, -1.4), Vector3(fw + 1.8, 0.9, -1.2), Vector3(fw + 1.8, 0.4, fh - 1.5)]:
			var algt := OmniLight3D.new()
			algt.light_color = Color(0.36, 0.84, 1.0)
			algt.light_energy = 1.45
			algt.omni_range = 6.8
			algt.position = al_p
			desk_root.add_child(algt)


func _build_volumetric_god_rays(fw: float, fh: float, ambient_temp: int, is_boss: bool) -> void:
	## 3D Slanted Volumetric Sunbeam God-Ray Shafts bathing the upper sanctuary arches in atmosphere!
	var ray_col := Color(1.0, 0.86, 0.56, 0.13)
	var ray_acc := Color(1.0, 0.96, 0.82, 1.0)
	if ambient_temp == EWTypes.AmbientTemp.ARID:
		ray_col = Color(1.0, 0.66, 0.34, 0.15 if is_boss else 0.12)
		ray_acc = Color(1.0, 0.88, 0.58, 1.0)
	elif ambient_temp == EWTypes.AmbientTemp.FROST:
		ray_col = Color(0.68, 0.90, 1.0, 0.13)
		ray_acc = Color(0.92, 0.98, 1.0, 1.0)

	var ray_mat := _make_elem_mat(7, ray_col, ray_acc, 1.15, 0.75, Vector2(0.5, 1.0), 3)
	var shafts := [
		[Vector3(1.6, 2.8, -0.9), Vector2(2.4, 7.2)],
		[Vector3(fw * 0.58, 3.0, -1.1), Vector2(2.8, 7.6)],
		[Vector3(fw + 0.8, 2.9, fh * 0.22), Vector2(2.5, 7.2)],
		[Vector3(fw + 0.9, 2.7, fh * 0.62), Vector2(2.2, 6.8)],
	]
	for sh: Array in shafts:
		var sp: Vector3 = sh[0] as Vector3
		var sz: Vector2 = sh[1] as Vector2
		var shaft := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = sz
		shaft.mesh = qm
		shaft.material_override = ray_mat
		shaft.position = sp
		shaft.rotation_degrees = Vector3(18.0, -32.0, -28.0)
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		godrays_root.add_child(shaft)


func sync_frame(delta: float, frame: EWPresentationFrame, pack: EWVisualPack, fx: EWBoardFX) -> void:
	var st := frame.state
	if st == null:
		return
	_stage_time += delta

	var p_id := pack.get_instance_id() if pack != null else 0
	var need_rebuild := (
		st.width != _last_grid_w
		or st.height != _last_grid_h
		or st.ambient_temp != _cur_biome
		or st.scenario_id != _cur_scenario_id
		or p_id != _last_pack_id
	)
	if need_rebuild:
		_last_grid_w = st.width
		_last_grid_h = st.height
		_last_pack_id = p_id
		_apply_biome_atmosphere(st.ambient_temp, st.scenario_id)
		_rebuild_desk_props(st.width, st.height, st.ambient_temp, st.scenario_id, pack)
		if fx_3d != null:
			fx_3d.set_board_bounds(st.width, st.height)
		_last_terrain_sig = -1
		_last_surface_sig = -1

	# 1. Diff-Sync Terrain & Surfaces/Air (zero per-frame mesh rebuild when idle!)
	var t_sig := EWDioramaMeshBatcher.compute_terrain_sig(st)
	if t_sig != _last_terrain_sig:
		_last_terrain_sig = t_sig
		terrain_builder.rebuild_terrain(terrain_root, st, pack)

	var s_sig := EWDioramaMeshBatcher.compute_surface_air_sig(st)
	if s_sig != _last_surface_sig:
		_last_surface_sig = s_sig
		terrain_builder.rebuild_surfaces_and_air(surface_root, air_root, st, pack)

	var tac_sig := EWDioramaMeshBatcher.compute_tactical_sig(frame)
	if tac_sig != _last_tactical_sig:
		_last_tactical_sig = tac_sig
		terrain_builder.rebuild_tactical_inlays(tactical_root, frame)
	_sync_hover_reticle(st, frame.hovered_tile, frame.sandbox_edit_mode)

	# 2. Silky Critically-Damped Camera Turntable (Yaw, Pitch, Zoom, Pan & Zero-Snap Safe Rect)
	var dt := clampf(delta, 0.001, 0.05)
	var cam_rate := 24.0 if _camera_dragging else 13.0
	var damp := clampf(1.0 - exp(-dt * cam_rate), 0.0, 1.0)
	var use_px := _parallax_enabled and not _camera_dragging and absf(_orbit_yaw_deg) < 1.0 and _pan_offset.length_squared() < 0.01
	var target_px := _pointer_ndc if use_px else Vector2.ZERO
	_smooth_parallax = _smooth_parallax.lerp(target_px, clampf(1.0 - exp(-dt * 5.0), 0.0, 1.0))
	_smooth_orbit_yaw = lerpf(_smooth_orbit_yaw, _orbit_yaw_deg, damp)
	_smooth_orbit_pitch = lerpf(_smooth_orbit_pitch, _orbit_pitch_deg, damp)
	_smooth_zoom = lerpf(_smooth_zoom, _zoom_factor, clampf(1.0 - exp(-dt * 14.0), 0.0, 1.0))
	_smooth_pan = _smooth_pan.lerp(_pan_offset, damp)
	if _safe_rect.size.x > 80.0 and _safe_rect.size.y > 80.0:
		if not _safe_rect_ready:
			_smooth_safe_rect = _safe_rect
			_safe_rect_ready = true
		else:
			var sr_t := clampf(1.0 - exp(-dt * 12.0), 0.0, 1.0)
			_smooth_safe_rect = Rect2(_smooth_safe_rect.position.lerp(_safe_rect.position, sr_t), _smooth_safe_rect.size.lerp(_safe_rect.size, sr_t))

	var desired_focus := Vector3.ZERO
	if st.in_bounds(_focus_tile) and _pan_offset.length_squared() < 0.01:
		var f_world := EWDioramaTerrainBuilder.coord_to_world(_focus_tile, 0.0)
		var board_ctr := Vector3(float(st.width) * 0.5, 0.0, float(st.height) * 0.5)
		desired_focus = (f_world - board_ctr) * 0.06
		desired_focus.y = 0.0
	_smooth_focus_offset = _smooth_focus_offset.lerp(desired_focus, clampf(1.0 - exp(-dt * 7.5), 0.0, 1.0))

	var shake := fx.compute_shake_offset(frame.anim_time) if fx != null else Vector2.ZERO
	_update_camera_transform(shake)

	# 3. Animate Living Sanctuary Set-Pieces (Flickering Lanterns, Boss Astrolabe Rings, Banners!)
	_tick_living_sanctuary(delta, st.wind)

	# 4. Sync Unit Rigs & Smooth Procedural Animations
	_sync_units(delta, st, frame, pack, fx)
	_sync_preview_ghosts(frame, pack)

	# 5. Tick 3D VFX & Ambient Particles
	if fx_3d != null:
		fx_3d.tick(delta, st.ambient_temp, st.wind)


func _tick_living_sanctuary(delta: float, wind: int) -> void:
	for ld: Dictionary in _lantern_lights:
		var lgt: OmniLight3D = ld.get("light", null) as OmniLight3D
		if is_instance_valid(lgt):
			var ph := float(ld.get("phase", 0.0))
			var base_e := float(ld.get("base", 1.2))
			var flick := 1.0 + sin(_stage_time * 5.4 + ph) * 0.08 + sin(_stage_time * 11.7 + ph * 1.9) * 0.04
			lgt.light_energy = base_e * flick

	for ri in range(_astrolabe_rings.size()):
		var ring_p: Node3D = _astrolabe_rings[ri]
		if is_instance_valid(ring_p):
			var spd := (0.14 if (ri % 2 == 0) else -0.10) * (1.0 + float(ri) * 0.15)
			ring_p.rotate_object_local(Vector3.UP, delta * spd)
			ring_p.rotate_object_local(Vector3.RIGHT, delta * spd * 0.22)

	if not _banner_mats.is_empty():
		var wv := Vector2(EWTypes.dir_vec(wind))
		if wv.length_squared() < 0.01:
			wv = Vector2(0.75, 0.30)
		for bm: ShaderMaterial in _banner_mats:
			bm.set_shader_parameter("banner_wind", wv)


func _update_camera_transform(shake_px: Vector2) -> void:
	if camera == null:
		return
	var w := float(maxi(4, _last_grid_w))
	var h := float(maxi(4, _last_grid_h))
	var yaw_rad := deg_to_rad(BASE_YAW_DEG + _smooth_orbit_yaw + _smooth_parallax.x * 0.42)
	var pitch_rad := deg_to_rad(clampf(BASE_PITCH_DEG + _smooth_orbit_pitch - _smooth_parallax.y * 0.26, 20.0, 58.0))
	_cam_yaw_rad = yaw_rad

	var vw := maxf(320.0, _view_size.x)
	var vh := maxf(200.0, _view_size.y)
	var active_sr := _smooth_safe_rect if _safe_rect_ready else _safe_rect
	var sr := active_sr if (active_sr.size.x > 80.0 and active_sr.size.y > 80.0) else Rect2(Vector2.ZERO, _view_size)
	var safe_frac_x := clampf(sr.size.x / vw, 0.35, 1.0)
	var safe_frac_y := clampf(sr.size.y / vh, 0.35, 1.0)
	var aspect := vw / vh
	var tan_half_v := tan(deg_to_rad(CAMERA_FOV_DEG * 0.5))

	# Constant base orbit radius from BASE_YAW/BASE_PITCH (zero V-kink or accordion zoom-pumping on orbit!)
	var base_ay := absf(deg_to_rad(BASE_YAW_DEG))
	var base_pitch := deg_to_rad(BASE_PITCH_DEG)
	var span_x := w * cos(base_ay) + h * sin(base_ay)
	var span_z_proj := (w * sin(base_ay) + h * cos(base_ay)) * sin(base_pitch) + 2.15
	var dist_y := span_z_proj / maxf(0.1, 2.0 * tan_half_v * safe_frac_y)
	var dist_x := (span_x * 0.98) / maxf(0.1, 2.0 * tan_half_v * aspect * safe_frac_x)
	var dist := clampf(maxf(dist_x, dist_y) * _smooth_zoom, 8.2, 42.0)

	var board_center := Vector3(w * 0.5 + _smooth_pan.x, 0.22, h * 0.5 + _smooth_pan.y) + _smooth_focus_offset
	var offset_dir := Vector3(sin(yaw_rad) * cos(pitch_rad), sin(pitch_rad), cos(yaw_rad) * cos(pitch_rad)).normalized()
	var cam_pos := board_center + offset_dir * dist

	var fwd := (board_center - cam_pos).normalized()
	var right_v := fwd.cross(Vector3.UP).normalized()
	var up_v := right_v.cross(fwd).normalized()

	var safe_center := sr.position + sr.size * 0.5
	var ndc_shift_x := (safe_center.x - vw * 0.5) / (vw * 0.5)
	var ndc_shift_y := (safe_center.y - vh * 0.5) / (vh * 0.5) - 0.055
	var half_world_h := dist * tan_half_v
	var half_world_w := half_world_h * aspect

	var target := board_center - right_v * (ndc_shift_x * half_world_w) + up_v * (ndc_shift_y * half_world_h)
	target += right_v * (shake_px.x * 0.014) - up_v * (shake_px.y * 0.014)
	camera.look_at_from_position(target + offset_dir * dist, target, Vector3.UP)


func _sync_hover_reticle(st: EWState, hovered: Vector2i, is_sandbox: bool) -> void:
	if not st.in_bounds(hovered):
		if is_instance_valid(_hover_reticle):
			_hover_reticle.visible = false
		return
	var mode_i := int(is_sandbox)
	if not is_instance_valid(_hover_reticle):
		_hover_reticle = MeshInstance3D.new()
		_hover_reticle.name = "HoverReticle"
		_hover_reticle.mesh = terrain_builder._get_plane(0.93)
		_hover_reticle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_hover_reticle)
		_hover_sandbox_mode = -1
	if _hover_sandbox_mode != mode_i:
		_hover_sandbox_mode = mode_i
		var hc := Color(0.20, 0.84, 0.98, 0.94) if is_sandbox else Color(0.98, 0.78, 0.24, 0.94)
		_hover_reticle.material_override = terrain_builder._element_mat("tac_hov_%d" % mode_i, 6, hc, Color(1.0, 0.98, 0.84), 0.88, Vector2.RIGHT, null, null, 0)
	_hover_reticle.position = EWDioramaTerrainBuilder.coord_to_world(hovered, EWDioramaTerrainBuilder.tile_top_y(st.cell_at(hovered)) + 0.064)
	_hover_reticle.visible = true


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
				gr.sprite_quad.rotation = Vector3(-0.20, _cam_yaw_rad, 0.0)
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
