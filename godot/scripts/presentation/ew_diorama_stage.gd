class_name EWDioramaStage
extends Node3D

## ELEMENT WARS v5 - Sunlit 3D Japanese Papercraft Miniature Diorama Stage
## Owns Camera3D (auto-fitted to arbitrary grid sizes + HUD safe_rect + micro-parallax),
## 3 active biome lighting presets, sunlit sanctuary backdrop, procedural 3D terrain,
## 3D unit rig pool, preview ghosts, and real-time 3D VFX. Strictly read-only vs EWState.

const BASE_YAW_DEG: float = -32.0
const BASE_PITCH_DEG: float = 35.0
const CAMERA_FOV_DEG: float = 24.5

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


func _add_layer(layer_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = layer_name
	add_child(n)
	return n


func _ready() -> void:
	_setup_environment()
	_setup_lights()
	_setup_camera()
	desk_root = _add_layer("SanctuaryBackdrop")
	terrain_root = _add_layer("TerrainRoot")
	surface_root = _add_layer("SurfaceRoot")
	tactical_root = _add_layer("TacticalRoot")
	units_root = _add_layer("UnitsRoot")
	ghosts_root = _add_layer("GhostsRoot")
	air_root = _add_layer("AirRoot")
	godrays_root = _add_layer("GodRaysRoot")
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
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.88
	env.tonemap_white = 6.0
	env.adjustment_enabled = has_gpu
	env.adjustment_contrast = 1.28
	env.adjustment_saturation = 1.07
	env.glow_enabled = has_gpu
	env.glow_intensity = 0.22
	env.glow_strength = 0.45
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.58
	env.ssao_enabled = has_gpu
	env.ssao_radius = 0.58
	env.ssao_intensity = 2.75
	env.ssao_power = 1.80
	env.ssil_enabled = has_gpu
	env.ssil_radius = 1.5
	env.ssil_intensity = 1.15
	env.ssr_enabled = has_gpu
	env.ssr_max_steps = 40
	env.sdfgi_enabled = false
	env.sdfgi_min_cell_size = 0.20
	env.sdfgi_cascades = 3
	env.sdfgi_bounce_feedback = 0.32
	env.sdfgi_use_occlusion = true
	env.fog_enabled = has_gpu
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.84, 0.90, 0.96)
	env.fog_light_energy = 0.55
	env.fog_depth_begin = 34.0
	env.fog_depth_end = 78.0
	env.fog_density = 0.18
	env.volumetric_fog_enabled = has_gpu
	env.volumetric_fog_density = 0.0032
	env.volumetric_fog_albedo = Color(0.95, 0.97, 1.0)
	env.volumetric_fog_emission = Color(0.08, 0.10, 0.14)
	env.volumetric_fog_emission_energy = 0.08
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_length = 42.0
	world_env.environment = env
	add_child(world_env)


func _add_dir_light(l_name: String, col: Color, energy: float, rot_deg: Vector3, shadows: bool = false) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.name = l_name
	l.light_color = col
	l.light_energy = energy
	l.shadow_enabled = shadows
	l.rotation_degrees = rot_deg
	add_child(l)
	return l


func _setup_lights() -> void:
	var has_gpu := DisplayServer.get_name() != "headless"
	sun_light = _add_dir_light("SunLight", Color(1.0, 0.90, 0.72), 2.05, Vector3(-38.0, -36.0, 0.0), has_gpu)
	sun_light.shadow_bias = 0.008
	sun_light.shadow_normal_bias = 0.22
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 58.0
	sun_light.shadow_blur = 2.0
	fill_light = _add_dir_light("SkyFillLight", Color(0.42, 0.66, 1.0), 0.22, Vector3(-24.0, 142.0, 0.0))
	rim_light = _add_dir_light("SanctuaryRimLight", Color(1.0, 0.88, 0.66), 0.34, Vector3(-22.0, 28.0, 0.0))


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
		attr.dof_blur_near_enabled = true
		attr.dof_blur_near_distance = 19.8
		attr.dof_blur_near_transition = 2.8
		attr.dof_blur_far_enabled = true
		attr.dof_blur_far_distance = 26.6
		attr.dof_blur_far_transition = 3.8
		attr.dof_blur_amount = 0.30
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
	var p: Dictionary
	if ambient_temp == EWTypes.AmbientTemp.ARID:
		p = {
			"bg": Color(0.72, 0.62, 0.54) if is_boss else Color(0.85, 0.78, 0.70), "bg_mode": Environment.BG_SKY,
			"sky_top": Color(0.12, 0.22, 0.56) if is_boss else Color(0.18, 0.36, 0.78),
			"sky_hor": Color(0.78, 0.58, 0.44) if is_boss else Color(0.88, 0.76, 0.64),
			"gnd_bot": Color(0.22, 0.24, 0.40), "gnd_hor": Color(0.50, 0.46, 0.46),
			"amb": 0.09 if is_boss else 0.10, "fog": Color(0.82, 0.72, 0.62), "vfog_alb": Color(0.94, 0.84, 0.72),
			"vfog_em": Color(0.06, 0.03, 0.02), "vfog_den": 0.0016 if is_boss else 0.0012,
			"sun_c": Color(1.0, 0.89, 0.68), "sun_e": 2.62, "sun_r": Vector3(-28.0, -54.0, 0.0),
			"fill_c": Color(0.24, 0.44, 0.96), "fill_e": 0.22,
			"rim_c": Color(1.0, 0.74, 0.40), "rim_e": 0.16 if is_boss else 0.13,
			"sdfgi": true,
		}
	elif ambient_temp == EWTypes.AmbientTemp.FROST:
		p = {
			"bg": Color(0.76, 0.84, 0.94), "bg_mode": Environment.BG_SKY,
			"sky_top": Color(0.10, 0.32, 0.82), "sky_hor": Color(0.40, 0.62, 0.92),
			"gnd_bot": Color(0.16, 0.30, 0.58), "gnd_hor": Color(0.34, 0.50, 0.76),
			"amb": 0.08, "fog": Color(0.74, 0.84, 0.95), "vfog_alb": Color(0.88, 0.94, 1.0),
			"vfog_em": Color(0.03, 0.06, 0.12), "vfog_den": 0.0012,
			"sun_c": Color(1.0, 0.96, 0.88), "sun_e": 2.75, "sun_r": Vector3(-28.0, -56.0, 0.0),
			"fill_c": Color(0.14, 0.42, 0.98), "fill_e": 0.15, "rim_c": Color(0.68, 0.88, 1.0), "rim_e": 0.09,
			"sdfgi": true,
		}
	else:
		p = {
			"bg": Color(0.86, 0.86, 0.84), "bg_mode": Environment.BG_SKY,
			"sky_top": Color(0.16, 0.46, 0.90), "sky_hor": Color(0.78, 0.86, 0.92),
			"gnd_bot": Color(0.24, 0.38, 0.62), "gnd_hor": Color(0.58, 0.66, 0.74),
			"amb": 0.10, "fog": Color(0.84, 0.86, 0.86), "vfog_alb": Color(0.94, 0.95, 0.92),
			"vfog_em": Color(0.03, 0.05, 0.07), "vfog_den": 0.0011,
			"sun_c": Color(1.0, 0.94, 0.80), "sun_e": 2.58, "sun_r": Vector3(-30.0, -50.0, 0.0),
			"fill_c": Color(0.22, 0.52, 0.98), "fill_e": 0.22, "rim_c": Color(1.0, 0.92, 0.74), "rim_e": 0.11,
			"sdfgi": true,
		}
	var env := world_env.environment
	var has_gpu := DisplayServer.get_name() != "headless"
	env.background_mode = int(p.get("bg_mode", Environment.BG_COLOR))
	env.background_color = p["bg"]
	env.sdfgi_enabled = has_gpu and bool(p.get("sdfgi", false))
	env.ssil_enabled = has_gpu and bool(p.get("sdfgi", false))
	env.ssr_enabled = has_gpu and bool(p.get("sdfgi", false))
	if _sky_mat != null:
		_sky_mat.sky_top_color = p["sky_top"]
		_sky_mat.sky_horizon_color = p["sky_hor"]
		_sky_mat.ground_bottom_color = p["gnd_bot"]
		_sky_mat.ground_horizon_color = p["gnd_hor"]
	env.ambient_light_energy = p["amb"]
	env.fog_light_color = p["fog"]
	env.volumetric_fog_albedo = p["vfog_alb"]
	env.volumetric_fog_emission = p["vfog_em"]
	env.volumetric_fog_density = p["vfog_den"]
	sun_light.light_color = p["sun_c"]; sun_light.light_energy = p["sun_e"]; sun_light.rotation_degrees = p["sun_r"]
	fill_light.light_color = p["fill_c"]; fill_light.light_energy = p["fill_e"]
	rim_light.light_color = p["rim_c"]; rim_light.light_energy = p["rim_e"]


func _stage_mat(
	base_col: Color, edge_col: Color, rough: float, metal: float,
	tex: Texture2D = null, nrm: Texture2D = null, rgh: Texture2D = null,
	t_scale: float = 0.42, n_depth: float = 0.85, t_blend: float = 0.86
) -> ShaderMaterial:
	return EWDioramaTerrainBuilder.make_cardstock_mat(
		base_col, edge_col, rough, metal, tex, nrm,
		{"rough_tex": rgh, "tex_scale": t_scale, "normal_depth": n_depth, "tex_blend": t_blend}
	)


func _elem_mat(
	mode_i: int, pcol: Color, acol: Color, em_str: float,
	f_speed: float = 1.1, flow: Vector2 = Vector2.RIGHT, r_prio: int = 0
) -> ShaderMaterial:
	return EWDioramaTerrainBuilder.make_element_mat(mode_i, pcol, acol, em_str, flow, null, null, r_prio, f_speed)


func _rebuild_desk_props(w: int, h: int, ambient_temp: int, scenario_id: String = "", pack: EWVisualPack = null) -> void:
	terrain_builder.clear_children(desk_root)
	if godrays_root != null:
		terrain_builder.clear_children(godrays_root)
	_lantern_lights.clear()
	_astrolabe_rings.clear()
	_banner_mats.clear()

	var fw := float(w); var fh := float(h); var cx := fw * 0.5; var cz := fh * 0.5
	var is_arid := ambient_temp == EWTypes.AmbientTemp.ARID
	var is_frost := ambient_temp == EWTypes.AmbientTemp.FROST
	var is_boss := scenario_id == "boss_furnace"
	var has_gpu := DisplayServer.get_name() != "headless"

	if is_frost:
		EWDioramaFrostKit.spawn_frost_sanctuary_periphery(desk_root, fw, fh, pack, has_gpu, _lantern_lights)
		return
	if is_arid:
		EWDioramaBiomeKits.spawn_arid_forge_periphery(desk_root, fw, fh, is_boss, pack, has_gpu, _lantern_lights, _astrolabe_rings)
		return
	EWDioramaBiomeKits.spawn_temperate_aqueduct_periphery(desk_root, fw, fh, pack, has_gpu, _lantern_lights)
	return

	var stone_vk := "mat.stone_arid" if is_arid else "mat.stone_temperate"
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

	var plinth_col := Color(0.08, 0.07, 0.08) if is_arid else (Color(0.06, 0.10, 0.18) if is_frost else Color(0.09, 0.09, 0.10))
	var plinth_mat := _stage_mat(plinth_col, plinth_col.darkened(0.45), 0.78, 0.04, desk_tex, desk_nrm, desk_rgh, 0.10, 0.65, 0.65)
	plinth_mat.set_shader_parameter("world_vignette", 0.88)
	plinth_mat.set_shader_parameter("vignette_center", Vector2(cx, cz))
	plinth_mat.set_shader_parameter("vignette_radius", maxf(fw, fh) * 1.45)
	var gfm := PlaneMesh.new()
	gfm.size = Vector2(96.0, 96.0)
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, gfm, plinth_mat, Vector3(cx, -2.35, cz), Vector3.ZERO, true)

	var arch_col := Color(0.76, 0.56, 0.40) if is_arid else (Color(0.74, 0.83, 0.92) if is_frost else Color(0.82, 0.77, 0.68))
	var dark_stone_col := Color(0.16, 0.11, 0.11) if is_arid else (Color(0.14, 0.22, 0.34) if is_frost else Color(0.19, 0.20, 0.21))
	var arch_mat := _stage_mat(arch_col, arch_col.darkened(0.28), 0.78, 0.0, st_tex, st_nrm, st_rgh, 0.46, 0.92, 0.88)
	var terrace_mat := _stage_mat(dark_stone_col, dark_stone_col.darkened(0.34), 0.82, 0.0, st_tex, st_nrm, st_rgh, 0.36, 0.96, 0.84)
	var brass_mat := _stage_mat(Color(0.88, 0.72, 0.36), Color(0.56, 0.42, 0.18), 0.22, 0.88, mt_tex, mt_nrm, mt_rgh, 0.90, 0.70, 0.75)
	var iron_mat := _stage_mat(Color(0.22, 0.25, 0.30), Color(0.11, 0.13, 0.17), 0.36, 0.78, mt_tex, mt_nrm, mt_rgh, 0.95, 0.75, 0.65)
	var velvet_col := Color(0.32, 0.12, 0.15) if is_arid else (Color(0.14, 0.26, 0.44) if is_frost else Color(0.14, 0.28, 0.38))
	var velvet_mat := _stage_mat(velvet_col, velvet_col.darkened(0.35), 0.92, 0.0, vel_tex, vel_nrm, null, 0.72, 0.85, 0.82)

	EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(fw + 6.4, 0.72, fh + 6.4), 0.16), terrace_mat, Vector3(cx, -2.02, cz))
	EWDioramaTerrainBuilder.spawn_mesh(
		desk_root, terrain_builder.get_beveled_box(Vector3(fw + 7.1, 0.14, fh + 7.1), 0.04), velvet_mat, Vector3(cx, -2.28, cz), Vector3.ZERO, true
	)
	EWDioramaTerrainBuilder.spawn_mesh(
		desk_root, terrain_builder.get_beveled_box(Vector3(fw + 7.35, 0.06, fh + 7.35), 0.02), brass_mat, Vector3(cx, -2.32, cz), Vector3.ZERO, true
	)

	var moat_mat: ShaderMaterial
	if is_arid:
		moat_mat = _elem_mat(9, Color(0.84, 0.24, 0.04, 0.96), Color(1.0, 0.66, 0.18), 1.22 if is_boss else 1.08, 1.2, Vector2(0.7, 0.4), -3)
	elif is_frost:
		moat_mat = _elem_mat(1, Color(0.07, 0.24, 0.48, 0.94), Color(0.62, 0.88, 1.0), 0.44, 0.8, Vector2(0.6, -0.4), -3)
	else:
		moat_mat = _elem_mat(0, Color(0.03, 0.32, 0.54, 0.92), Color(0.58, 0.90, 0.98), 0.32, 1.0, Vector2(0.8, 0.25), -3)
		if pack != null and pack.get_texture("mat.water_vellum") != null:
			moat_mat.set_shader_parameter("use_surface_tex", true)
			moat_mat.set_shader_parameter("surface_tex", pack.get_texture("mat.water_vellum"))
			if pack.get_normal_texture("mat.water_vellum") != null:
				moat_mat.set_shader_parameter("surface_normal_tex", pack.get_normal_texture("mat.water_vellum"))
	var mm := PlaneMesh.new()
	mm.size = Vector2(fw + 5.7, fh + 5.7)
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, mm, moat_mat, Vector3(cx, -1.62, cz), Vector3.ZERO, true)

	EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(fw + 3.4, 0.82, fh + 3.4), 0.12),
		arch_mat if not is_arid else terrace_mat, Vector3(cx, -1.48, cz))
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(fw + 1.85, 0.42, fh + 1.85), 0.08), arch_mat, Vector3(cx, -1.04, cz))

	for bi in range(4):
		var frac := (float(bi) + 0.5) / 4.0
		var bx := lerpf(0.5, fw - 0.5, frac); var bz := lerpf(0.5, fh - 0.5, frac)
		for side_p: Vector3 in [
			Vector3(bx, -1.35, -1.55), Vector3(bx, -1.35, fh + 1.55), Vector3(-1.55, -1.35, bz), Vector3(fw + 1.55, -1.35, bz),
		]:
			EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(0.46, 1.05, 0.46), 0.05), terrace_mat, side_p)

	for cr: Array in [
		[Vector3(-1.05, -0.95, -1.05), true], [Vector3(fw + 1.05, -0.95, -1.05), true],
		[Vector3(-1.05, -1.02, fh + 1.05), false], [Vector3(fw + 1.05, -1.02, fh + 1.05), false],
	]:
		var cp: Vector3 = cr[0] as Vector3; var is_back: bool = bool(cr[1]); var bh := 1.48 if is_back else 0.92
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(1.18, bh, 1.18), 0.08),
			terrace_mat, Vector3(cp.x, cp.y + bh * 0.5 - 0.45, cp.z))
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(1.30, 0.14, 1.30), 0.03),
			brass_mat, Vector3(cp.x, cp.y + bh - 0.42, cp.z))
		if not is_back:
			_add_lantern_post(Vector3(cp.x, cp.y + bh - 0.20, cp.z), brass_mat, iron_mat, is_frost, is_arid, has_gpu, 0.85)

	for bi in range(5):
		var t_pos := lerpf(0.4, fw - 0.4, float(bi) / 4.0)
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(0.22, 0.36, 0.22), 0.03), arch_mat, Vector3(t_pos, -0.78, fh + 0.85))
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(0.22, 0.36, 0.22), 0.03), arch_mat, Vector3(-0.85, -0.78, t_pos))
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(fw + 0.6, 0.09, 0.18), 0.02), brass_mat, Vector3(cx, -0.58, fh + 0.85))
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(0.18, 0.09, fh + 0.6), 0.02), brass_mat, Vector3(-0.85, -0.58, cz))

	_build_colonnade_wing(fw, -1.02, false, arch_mat, terrace_mat, brass_mat, iron_mat, is_frost, is_arid, has_gpu)
	_build_colonnade_wing(fh, fw + 1.02, true, arch_mat, terrace_mat, brass_mat, iron_mat, is_frost, is_arid, has_gpu)

	var ban_col := Color(0.68, 0.16, 0.14) if is_arid else (Color(0.14, 0.44, 0.72) if is_frost else Color(0.16, 0.34, 0.56))
	var ban_mat := _stage_mat(ban_col, ban_col.darkened(0.32), 0.86, 0.0, vel_tex, vel_nrm, null, 1.4, 0.7, 0.70)
	ban_mat.set_shader_parameter("banner_sway", 0.12)
	ban_mat.set_shader_parameter("banner_wind", Vector2(0.85, 0.35))
	_banner_mats.append(ban_mat)
	for bp: Array in [
		[Vector3(0.65, 1.15, -1.26), 0.0], [Vector3(fw - 0.65, 1.15, -1.26), 0.0],
		[Vector3(fw + 1.26, 1.15, 0.65), PI * 0.5], [Vector3(fw + 1.26, 1.15, fh - 0.65), PI * 0.5],
	]:
		_add_cloth_banner(bp[0] as Vector3, float(bp[1]), ban_mat, brass_mat)

	if is_arid:
		_build_arid_forge_setpieces(fw, fh, is_boss, terrace_mat, brass_mat, iron_mat, has_gpu)
	elif is_frost:
		_build_frost_shrine_setpieces(fw, fh, arch_mat, terrace_mat, brass_mat, has_gpu)
	else:
		_build_temperate_aqueduct_setpieces(fw, fh, terrace_mat, brass_mat, has_gpu)

	terrain_builder.build_outer_periphery(
		desk_root, fw, fh, ambient_temp, is_boss,
		{"arch": arch_mat, "terrace": terrace_mat, "brass": brass_mat, "iron": iron_mat}, has_gpu
	)
	EWDioramaMeshBatcher.batch_static_children(desk_root)
	if has_gpu:
		_build_volumetric_god_rays(fw, fh, ambient_temp, is_boss)


func _build_colonnade_wing(
	span: float, fixed_axis: float, is_east: bool,
	arch_mat: Material, terrace_mat: Material, brass_mat: Material, iron_mat: Material,
	is_frost: bool, is_arid: bool, has_gpu: bool
) -> void:
	var pts: Array[float] = [0.65, span * 0.36, span * 0.64, span - 0.65]
	var base_y := -0.78; var col_h := 1.92; var cap_y := base_y + col_h
	for p_val: float in pts:
		var pos := Vector3(fixed_axis, 0.0, p_val) if is_east else Vector3(p_val, 0.0, fixed_axis)
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(0.60, 0.36, 0.60), 0.04),
			terrace_mat, Vector3(pos.x, base_y + 0.18, pos.z))
		var pil_h := col_h - 0.32
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, EWDioramaTerrainBuilder.make_cyl(0.17, 0.21, pil_h, 12),
			arch_mat, Vector3(pos.x, base_y + 0.32 + pil_h * 0.5, pos.z))
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, EWDioramaTerrainBuilder.make_cyl(0.25, 0.17, 0.15, 12),
			brass_mat, Vector3(pos.x, cap_y - 0.02, pos.z))
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(0.56, 0.12, 0.56), 0.025),
			arch_mat, Vector3(pos.x, cap_y + 0.10, pos.z))

	var arch_rise := 0.56
	for bay in range(pts.size() - 1):
		var a_start: float = pts[bay] + 0.16; var a_end: float = pts[bay + 1] - 0.16
		var mid_v := (a_start + a_end) * 0.5; var rad := (a_end - a_start) * 0.5
		for si in range(12):
			var th0 := PI * float(si) / 12.0; var th1 := PI * float(si + 1) / 12.0
			var p0 := Vector2(mid_v - cos(th0) * rad, cap_y + 0.08 + sin(th0) * arch_rise)
			var p1 := Vector2(mid_v - cos(th1) * rad, cap_y + 0.08 + sin(th1) * arch_rise)
			var pm2 := (p0 + p1) * 0.5; var sv := p1 - p0
			var vsz := Vector3(0.36, 0.24, sv.length() * 1.18) if is_east else Vector3(sv.length() * 1.18, 0.24, 0.36)
			var vpos := Vector3(fixed_axis, pm2.y, pm2.x) if is_east else Vector3(pm2.x, pm2.y, fixed_axis)
			var ang := atan2(sv.y, sv.x)
			EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(vsz, 0.022),
				brass_mat if (si == 5 or si == 6) else arch_mat, vpos, Vector3(-ang, 0.0, 0.0) if is_east else Vector3(0.0, 0.0, ang))
		if bay == 1 or (bay == 0 and not is_east) or (bay == 2 and is_east):
			var lpos := Vector3(fixed_axis, cap_y + 0.24, mid_v) if is_east else Vector3(mid_v, cap_y + 0.24, fixed_axis)
			_add_hanging_lantern(lpos, brass_mat, iron_mat, is_frost, is_arid, has_gpu)

	var top_y := cap_y + arch_rise + 0.22
	var lintel_sz := Vector3(0.48, 0.26, span - 0.65) if is_east else Vector3(span - 0.65, 0.26, 0.48)
	var corn_sz := Vector3(0.62, 0.10, span - 0.35) if is_east else Vector3(span - 0.35, 0.10, 0.62)
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(lintel_sz, 0.036), arch_mat,
		Vector3(fixed_axis, top_y, span * 0.5) if is_east else Vector3(span * 0.5, top_y, fixed_axis))
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(corn_sz, 0.025), brass_mat,
		Vector3(fixed_axis, top_y + 0.16, span * 0.5) if is_east else Vector3(span * 0.5, top_y + 0.16, fixed_axis))


func _add_hanging_lantern(pos: Vector3, brass_mat: Material, iron_mat: Material, is_frost: bool, is_arid: bool, has_gpu: bool) -> void:
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_cyl(0.018, 0.44), iron_mat, pos + Vector3(0.0, 0.22, 0.0))
	_add_lantern_body(pos, brass_mat, is_frost, is_arid, has_gpu, 1.35)


func _add_lantern_post(pos: Vector3, brass_mat: Material, iron_mat: Material, is_frost: bool, is_arid: bool, has_gpu: bool, energy: float) -> void:
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_cyl(0.032, 0.36), iron_mat, pos + Vector3(0.0, -0.14, 0.0))
	_add_lantern_body(pos + Vector3(0.0, 0.08, 0.0), brass_mat, is_frost, is_arid, has_gpu, energy)


func _add_lantern_body(pos: Vector3, brass_mat: Material, is_frost: bool, is_arid: bool, has_gpu: bool, energy: float) -> void:
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_cyl(0.14, 0.06), brass_mat, pos + Vector3(0.0, 0.10, 0.0))
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_cyl(0.11, 0.05), brass_mat, pos + Vector3(0.0, -0.10, 0.0))
	var lcol := Color(0.54, 0.90, 1.0) if is_frost else (Color(1.0, 0.52, 0.16) if is_arid else Color(1.0, 0.76, 0.32))
	var gmat := EWDioramaTerrainBuilder.make_glow_mat(lcol.lightened(0.28), lcol, 2.6)
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_cyl(0.095, 0.16), gmat, pos, Vector3.ZERO, true)
	if has_gpu:
		var omni := EWDioramaTerrainBuilder.spawn_omni_light(desk_root, pos + Vector3(0.0, -0.05, 0.0), lcol, energy, 5.2, 1.35)
		_lantern_lights.append({"light": omni, "base": energy, "phase": pos.x * 1.7 + pos.z * 2.3})


func _add_cloth_banner(pos: Vector3, yaw_rot: float, ban_mat: Material, brass_mat: Material) -> void:
	var yr := Vector3(0.0, yaw_rot, 0.0)
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(0.56, 0.05, 0.05), 0.01), brass_mat, pos + Vector3(0.0, 0.52, 0.0), yr)
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, EWDioramaTerrainBuilder.make_quad(Vector2(0.46, 1.05), 6, 2), ban_mat, pos, yr)


func _build_temperate_aqueduct_setpieces(fw: float, fh: float, terrace_mat: Material, brass_mat: Material, has_gpu: bool) -> void:
	var wf_mat := _elem_mat(7, Color(0.08, 0.56, 0.84, 0.88), Color(0.88, 0.98, 1.0), 0.42, 3.4, Vector2(0.0, 1.0), 1)
	var mist_mat := _elem_mat(5, Color(0.86, 0.96, 1.0, 0.52), Color(1.0, 0.98, 0.92), 0.48, 1.0, Vector2(0.6, 0.3), 1)
	for fl: Array in [
		[Vector3(-1.38, -0.58, 2.35), Vector3(0.0, -PI * 0.5, 0.12), 0.82, 2.15],
		[Vector3(fw + 0.86, 0.02, 2.55), Vector3(0.0, -PI * 0.5, -0.10), 0.72, 3.25],
		[Vector3(2.45, 0.02, -0.86), Vector3(0.10, 0.0, 0.0), 0.78, 3.25],
	]:
		var fp: Vector3 = fl[0] as Vector3; var frot: Vector3 = fl[1] as Vector3; var fw_w := float(fl[2]); var fh_h := float(fl[3])
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(fw_w * 0.85, 0.14, 0.48), 0.025),
			brass_mat, fp + Vector3(0.0, fh_h * 0.5 + 0.04, 0.0), frot)
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, EWDioramaTerrainBuilder.make_quad(Vector2(fw_w, fh_h), 6), wf_mat, fp, frot, true)
		for mi in range(4):
			var ang := float(mi) * PI * 0.5 + 0.3
			EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_sphere(0.32 + float(mi % 2) * 0.10), mist_mat,
				Vector3(fp.x + cos(ang) * 0.36, -1.52 + float(mi % 2) * 0.14, fp.z + sin(ang) * 0.36), Vector3.ZERO, true, Vector3(1.2, 0.65, 1.2))

	var cyp_dark := _stage_mat(Color(0.13, 0.32, 0.20), Color(0.06, 0.18, 0.11), 0.86, 0.0)
	var cyp_lit := _stage_mat(Color(0.24, 0.48, 0.28), Color(0.12, 0.28, 0.16), 0.84, 0.0)
	var blos_deep := _stage_mat(Color(0.82, 0.46, 0.54), Color(0.54, 0.24, 0.32), 0.84, 0.0)
	var blos_top := _stage_mat(Color(0.96, 0.80, 0.82), Color(0.76, 0.52, 0.58), 0.80, 0.0)
	var trunk_mat := _stage_mat(Color(0.32, 0.20, 0.13), Color(0.16, 0.10, 0.06), 0.86, 0.0)
	for cp: Vector3 in [
		Vector3(-2.15, -1.10, -1.45), Vector3(-2.30, -1.10, 0.65), Vector3(fw + 2.15, -1.10, -1.35),
		Vector3(fw + 2.25, -1.10, 1.65), Vector3(1.15, -1.10, -2.25), Vector3(fw - 1.25, -1.10, -2.20),
	]:
		_add_origami_cypress(cp, cyp_dark, cyp_lit, trunk_mat, terrace_mat, 0.96 + fmod(absf(cp.x * 0.29 + cp.z * 0.17), 0.36))
	for bp: Vector3 in [Vector3(fw + 2.15, -1.08, fh - 1.25), Vector3(fw * 0.50, -1.08, -2.25)]:
		_add_origami_blossom(bp, blos_deep, blos_top, trunk_mat, terrace_mat)
	if has_gpu:
		EWDioramaTerrainBuilder.spawn_omni_light(desk_root, Vector3(-1.6, -1.1, 2.35), Color(0.38, 0.86, 1.0), 1.05, 4.6)

	var top_w := _elem_mat(0, Color(0.06, 0.48, 0.76, 0.90), Color(0.78, 0.96, 1.0), 0.38, 1.4, Vector2.RIGHT, -1)
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_box(Vector3(fw - 0.9, 0.05, 0.24)), top_w, Vector3(fw * 0.5, 2.05, -1.02))
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_box(Vector3(0.24, 0.05, fh - 0.9)), top_w, Vector3(fw + 1.02, 2.05, fh * 0.5))


func _add_origami_cypress(base_p: Vector3, dark_mat: Material, lit_mat: Material, trunk_mat: Material, stone_mat: Material, sc: float) -> void:
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(0.56 * sc, 0.18 * sc, 0.56 * sc), 0.03 * sc),
		stone_mat, base_p + Vector3(0.0, 0.09 * sc, 0.0))
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, EWDioramaTerrainBuilder.make_cyl(0.055 * sc, 0.105 * sc, 0.95 * sc, 6),
		trunk_mat, base_p + Vector3(0.0, 0.56 * sc, 0.0))
	for ti in range(5):
		var cm := EWDioramaTerrainBuilder.make_cyl((0.14 if ti < 4 else 0.025) * sc, (0.58 - float(ti) * 0.095) * sc, (0.30 - float(ti) * 0.015) * sc, 6)
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, cm, lit_mat if (ti % 2 == 1) else dark_mat,
			base_p + Vector3(0.0, (0.86 + float(ti) * 0.30) * sc, 0.0), Vector3(0.0, float(ti) * 0.52, 0.0))


func _add_origami_blossom(base_p: Vector3, deep_mat: Material, top_mat: Material, trunk_mat: Material, stone_mat: Material) -> void:
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(0.62, 0.20, 0.62), 0.035), stone_mat, base_p + Vector3(0.0, 0.10, 0.0))
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, EWDioramaTerrainBuilder.make_cyl(0.055, 0.115, 1.05, 6),
		trunk_mat, base_p + Vector3(0.0, 0.62, 0.0), Vector3(0.12, 0.35, -0.14))
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, EWDioramaTerrainBuilder.make_cyl(0.035, 0.06, 0.62, 6),
		trunk_mat, base_p + Vector3(-0.24, 0.88, 0.14), Vector3(0.32, 0.4, 0.68))
	for pd: Array in [
		[Vector3(0.04, 1.18, -0.04), 0.56, 0.24, 0.15, deep_mat], [Vector3(0.06, 1.34, -0.02), 0.42, 0.20, 0.68, top_mat],
		[Vector3(-0.36, 1.02, 0.20), 0.38, 0.18, 0.42, deep_mat], [Vector3(-0.34, 1.15, 0.20), 0.28, 0.15, 0.94, top_mat],
		[Vector3(0.38, 1.06, -0.18), 0.36, 0.17, 1.15, top_mat],
	]:
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, EWDioramaTerrainBuilder.make_cyl(float(pd[1]) * 0.48, float(pd[1]), float(pd[2]), 6),
			pd[4] as Material, base_p + (pd[0] as Vector3), Vector3(0.06, float(pd[3]), -0.05))


func _build_arid_forge_setpieces(
	fw: float, fh: float, is_boss: bool, terrace_mat: Material, brass_mat: Material, iron_mat: Material, has_gpu: bool
) -> void:
	var slag_mat := _elem_mat(9, Color(0.92, 0.30, 0.05, 0.96), Color(1.0, 0.76, 0.24), 1.48, 2.0, Vector2(0.0, 1.0), 0)
	var basalt_mat := _stage_mat(Color(0.13, 0.10, 0.12), Color(0.05, 0.04, 0.05), 0.84, 0.08)
	for br: Array in [
		[Vector3(-2.35, -1.52, 1.65), 0.62, 0.34], [Vector3(-2.15, -1.55, 5.20), 0.74, 0.28],
		[Vector3(-1.85, -1.50, 7.65), 0.68, 0.32], [Vector3(1.55, -1.54, fh + 2.25), 0.76, 0.30],
		[Vector3(5.45, -1.52, fh + 2.18), 0.68, 0.34], [Vector3(fw + 2.15, -1.52, 6.20), 0.72, 0.32],
		[Vector3(fw + 2.25, -1.50, 2.40), 0.66, 0.36], [Vector3(2.85, -1.54, -2.25), 0.70, 0.30],
	]:
		var bp: Vector3 = br[0] as Vector3; var rad := float(br[1])
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, EWDioramaTerrainBuilder.make_cyl(rad * 0.78, rad * 1.08, float(br[2]), 6),
			basalt_mat, bp, Vector3(0.0, bp.x * 0.7 + bp.z * 0.5, 0.0))

	for sp: Array in [
		[Vector3(-1.38, -0.58, 3.2), Vector3(0.0, -PI * 0.5, 0.12), 0.62, 2.05],
		[Vector3(fw + 0.86, 0.04, 3.8), Vector3(0.0, -PI * 0.5, -0.10), 0.56, 3.15],
		[Vector3(4.0, 0.04, -0.86), Vector3(0.10, 0.0, 0.0), 0.64, 3.15],
	]:
		var sp_p: Vector3 = sp[0] as Vector3; var sp_r: Vector3 = sp[1] as Vector3; var sw := float(sp[2]); var sh := float(sp[3])
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(sw + 0.24, 0.22, 0.56), 0.03),
			iron_mat, sp_p + Vector3(0.0, sh * 0.5 + 0.06, 0.0), sp_r)
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, EWDioramaTerrainBuilder.make_quad(Vector2(sw, sh)), slag_mat, sp_p, sp_r, true)
		if has_gpu:
			var mlgt := EWDioramaTerrainBuilder.spawn_omni_light(desk_root, Vector3(sp_p.x, -1.05, sp_p.z),
				Color(1.0, 0.44, 0.12), 2.15 if is_boss else 1.75, 6.2)
			_lantern_lights.append({"light": mlgt, "base": mlgt.light_energy, "phase": sp_p.x + sp_p.z})

	for fp: Vector3 in [Vector3(-2.15, -1.25, -1.65), Vector3(fw + 2.15, -1.25, -1.65), Vector3(fw + 2.25, -1.25, fh - 1.25)]:
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, EWDioramaTerrainBuilder.make_cyl(0.28, 0.46, 3.2, 8), terrace_mat, fp + Vector3(0.0, 1.6, 0.0))
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_torus(0.28, 0.36), brass_mat, fp + Vector3(0.0, 3.15, 0.0))
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_sphere(0.24), slag_mat, fp + Vector3(0.0, 3.24, 0.0))

	for ch_x: float in [1.9, fw - 1.9]:
		for link_i in range(6):
			EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_torus(0.045, 0.072), brass_mat,
				Vector3(ch_x, 1.92 - float(link_i) * 0.14, -1.45), Vector3(PI * 0.5, float(link_i % 2) * PI * 0.5, 0.0))

	if is_boss:
		var astro_center := Vector3(fw + 0.55, 1.82, -0.55)
		var rune_mat := _elem_mat(8, Color(0.20, 0.84, 1.0, 0.90), Color(1.0, 0.88, 0.44), 1.65, 1.4, Vector2.RIGHT, 1)
		for rd: Array in [
			[1.48, 1.66, Vector3(1.18, -0.68, 0.26), brass_mat],
			[1.98, 2.14, Vector3(0.95, -0.68, -0.42), brass_mat],
			[2.48, 2.60, Vector3(1.36, -0.68, 0.14), rune_mat],
		]:
			var pivot := Node3D.new()
			pivot.position = astro_center; pivot.rotation = rd[2] as Vector3
			EWDioramaTerrainBuilder.spawn_mesh(pivot, EWDioramaTerrainBuilder.make_torus(float(rd[0]), float(rd[1]), 48, 12),
				rd[3] as Material, Vector3.ZERO)
			var rad_m := (float(rd[0]) + float(rd[1])) * 0.5
			for ni in range(4):
				var na := float(ni) * PI * 0.5
				EWDioramaTerrainBuilder.spawn_mesh(pivot, terrain_builder.get_sphere(0.16), brass_mat, Vector3(cos(na) * rad_m, 0.0, sin(na) * rad_m))
			desk_root.add_child(pivot)
			_astrolabe_rings.append(pivot)
		if has_gpu:
			EWDioramaTerrainBuilder.spawn_omni_light(desk_root, astro_center, Color(1.0, 0.74, 0.34), 2.6, 10.5)


func _build_frost_shrine_setpieces(
	fw: float, fh: float, arch_mat: Material, terrace_mat: Material, brass_mat: Material, has_gpu: bool
) -> void:
	var crys_mat := _elem_mat(1, Color(0.12, 0.52, 0.88, 0.88), Color(0.84, 0.97, 1.0), 0.82, 0.8, Vector2.RIGHT, 0)
	for cl: Array in [
		[Vector3(-1.85, -1.15, 0.65), 1.25], [Vector3(-1.75, -1.15, -1.55), 1.38], [Vector3(fw + 1.75, -1.15, -1.45), 1.45],
		[Vector3(fw + 1.85, -1.15, fh - 1.55), 1.15], [Vector3(2.25, -1.15, -1.95), 1.22], [Vector3(fw - 1.95, -1.15, -1.95), 1.18],
	]:
		var cp: Vector3 = cl[0] as Vector3; var sc := float(cl[1])
		for ss: Array in [
			[Vector3(0.0, 1.45 * sc, 0.0), 0.04 * sc, 0.34 * sc, 2.9 * sc, Vector3(0.06, 0.3, -0.05)],
			[Vector3(-0.36 * sc, 0.92 * sc, 0.24 * sc), 0.03 * sc, 0.24 * sc, 1.85 * sc, Vector3(0.22, 1.1, -0.24)],
			[Vector3(0.34 * sc, 0.84 * sc, -0.22 * sc), 0.03 * sc, 0.22 * sc, 1.68 * sc, Vector3(-0.18, 2.0, 0.26)],
		]:
			EWDioramaTerrainBuilder.spawn_mesh(desk_root, EWDioramaTerrainBuilder.make_cyl(float(ss[1]), float(ss[2]), float(ss[3]), 6),
				crys_mat, cp + (ss[0] as Vector3), ss[4] as Vector3)

	var gate_pos := Vector3(fw + 0.95, -0.35, -0.95)
	for side_off: float in [-0.72, 0.72]:
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(0.28, 2.75, 0.28), 0.04),
			terrace_mat, gate_pos + Vector3(side_off * 0.7, 1.38, side_off * 0.7), Vector3(0.0, PI * 0.25, 0.0))
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(2.45, 0.26, 0.38), 0.04),
		arch_mat, gate_pos + Vector3(0.0, 2.68, 0.0), Vector3(0.0, -PI * 0.25, 0.0))
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(Vector3(2.85, 0.12, 0.50), 0.025),
		brass_mat, gate_pos + Vector3(0.0, 2.88, 0.0), Vector3(0.0, -PI * 0.25, 0.0))

	var floe_mat := _stage_mat(Color(0.62, 0.80, 0.94), Color(0.24, 0.44, 0.68), 0.24, 0.05)
	for fl: Array in [
		[Vector3(-2.30, -1.54, 2.10), Vector3(1.15, 0.14, 0.82), 0.35], [Vector3(-2.10, -1.54, 5.65), Vector3(1.32, 0.16, 0.94), -0.42],
		[Vector3(1.85, -1.54, fh + 2.25), Vector3(1.42, 0.15, 0.88), 0.28], [Vector3(5.60, -1.54, fh + 2.18), Vector3(1.24, 0.16, 0.86), -0.55],
		[Vector3(fw + 2.20, -1.54, 5.45), Vector3(1.05, 0.15, 1.28), 0.48], [Vector3(fw + 2.25, -1.54, 1.85), Vector3(0.95, 0.16, 1.18), -0.25],
		[Vector3(2.45, -1.54, -2.28), Vector3(1.36, 0.15, 0.78), 0.18],
	]:
		var fp: Vector3 = fl[0] as Vector3; var rot_y := float(fl[2])
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_beveled_box(fl[1] as Vector3, 0.045), floe_mat, fp, Vector3(0.0, rot_y, 0.0))
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, terrain_builder.get_prism(Vector3(0.32, 0.36, 0.28)),
			crys_mat, fp + Vector3(0.14, 0.20, -0.08), Vector3(0.12, rot_y * 2.0, -0.15))
	for ic_x: float in [1.6, 2.2, 2.8, 5.2, 5.8]:
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, EWDioramaTerrainBuilder.make_cyl(0.14, 0.015, 1.45 + fmod(ic_x * 0.37, 0.65), 6),
			crys_mat, Vector3(ic_x, -0.75, -1.42))
	if has_gpu:
		for al_p: Vector3 in [Vector3(-1.8, 0.6, -1.4), Vector3(fw + 1.8, 0.9, -1.2), Vector3(fw + 1.8, 0.4, fh - 1.5)]:
			EWDioramaTerrainBuilder.spawn_omni_light(desk_root, al_p, Color(0.36, 0.84, 1.0), 1.45, 6.8)


func _build_volumetric_god_rays(fw: float, fh: float, ambient_temp: int, is_boss: bool) -> void:
	var ray_col := Color(1.0, 0.86, 0.56, 0.13)
	var ray_acc := Color(1.0, 0.96, 0.82, 1.0)
	if ambient_temp == EWTypes.AmbientTemp.ARID:
		ray_col = Color(1.0, 0.66, 0.34, 0.15 if is_boss else 0.12)
		ray_acc = Color(1.0, 0.88, 0.58, 1.0)
	elif ambient_temp == EWTypes.AmbientTemp.FROST:
		ray_col = Color(0.68, 0.90, 1.0, 0.13)
		ray_acc = Color(0.92, 0.98, 1.0, 1.0)
	var ray_mat := _elem_mat(7, ray_col, ray_acc, 1.15, 0.75, Vector2(0.5, 1.0), 3)
	var rot := Vector3(deg_to_rad(18.0), deg_to_rad(-32.0), deg_to_rad(-28.0))
	for sh: Array in [
		[Vector3(1.6, 2.8, -0.9), Vector2(2.4, 7.2)], [Vector3(fw * 0.58, 3.0, -1.1), Vector2(2.8, 7.6)],
		[Vector3(fw + 0.8, 2.9, fh * 0.22), Vector2(2.5, 7.2)], [Vector3(fw + 0.9, 2.7, fh * 0.62), Vector2(2.2, 6.8)],
	]:
		EWDioramaTerrainBuilder.spawn_mesh(godrays_root, EWDioramaTerrainBuilder.make_quad(sh[1] as Vector2), ray_mat, sh[0] as Vector3, rot, true)


func sync_frame(delta: float, frame: EWPresentationFrame, pack: EWVisualPack, fx: EWBoardFX) -> void:
	var st := frame.state
	if st == null:
		return
	_stage_time += delta
	var p_id := pack.get_instance_id() if pack != null else 0
	if st.width != _last_grid_w or st.height != _last_grid_h or st.ambient_temp != _cur_biome or st.scenario_id != _cur_scenario_id or p_id != _last_pack_id:
		_last_grid_w = st.width; _last_grid_h = st.height; _last_pack_id = p_id
		_apply_biome_atmosphere(st.ambient_temp, st.scenario_id)
		_rebuild_desk_props(st.width, st.height, st.ambient_temp, st.scenario_id, pack)
		if fx_3d != null:
			fx_3d.set_board_bounds(st.width, st.height)
		_last_terrain_sig = -1; _last_surface_sig = -1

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

	var dt := clampf(delta, 0.001, 0.05)
	var damp := clampf(1.0 - exp(-dt * (24.0 if _camera_dragging else 13.0)), 0.0, 1.0)
	var use_px := _parallax_enabled and not _camera_dragging and absf(_orbit_yaw_deg) < 1.0 and _pan_offset.length_squared() < 0.01
	_smooth_parallax = _smooth_parallax.lerp(_pointer_ndc if use_px else Vector2.ZERO, clampf(1.0 - exp(-dt * 5.0), 0.0, 1.0))
	_smooth_orbit_yaw = lerpf(_smooth_orbit_yaw, _orbit_yaw_deg, damp)
	_smooth_orbit_pitch = lerpf(_smooth_orbit_pitch, _orbit_pitch_deg, damp)
	_smooth_zoom = lerpf(_smooth_zoom, _zoom_factor, clampf(1.0 - exp(-dt * 14.0), 0.0, 1.0))
	_smooth_pan = _smooth_pan.lerp(_pan_offset, damp)
	if _safe_rect.size.x > 80.0 and _safe_rect.size.y > 80.0:
		if not _safe_rect_ready:
			_smooth_safe_rect = _safe_rect; _safe_rect_ready = true
		else:
			var sr_t := clampf(1.0 - exp(-dt * 12.0), 0.0, 1.0)
			_smooth_safe_rect = Rect2(_smooth_safe_rect.position.lerp(_safe_rect.position, sr_t), _smooth_safe_rect.size.lerp(_safe_rect.size, sr_t))

	var desired_focus := Vector3.ZERO
	if st.in_bounds(_focus_tile) and _pan_offset.length_squared() < 0.01:
		desired_focus = (EWDioramaTerrainBuilder.coord_to_world(_focus_tile, 0.0) - Vector3(float(st.width) * 0.5, 0.0, float(st.height) * 0.5)) * 0.06
		desired_focus.y = 0.0
	_smooth_focus_offset = _smooth_focus_offset.lerp(desired_focus, clampf(1.0 - exp(-dt * 7.5), 0.0, 1.0))

	_update_camera_transform(fx.compute_shake_offset(frame.anim_time) if fx != null else Vector2.ZERO)
	_tick_living_sanctuary(delta, st.wind)
	_sync_units(delta, st, frame, pack, fx)
	_sync_preview_ghosts(frame, pack)
	if fx_3d != null:
		fx_3d.tick(delta, st.ambient_temp, st.wind)


func _tick_living_sanctuary(delta: float, wind: int) -> void:
	for ld: Dictionary in _lantern_lights:
		var lgt: OmniLight3D = ld.get("light", null) as OmniLight3D
		if is_instance_valid(lgt):
			var ph := float(ld.get("phase", 0.0))
			lgt.light_energy = float(ld.get("base", 1.2)) * (1.0 + sin(_stage_time * 5.4 + ph) * 0.08 + sin(_stage_time * 11.7 + ph * 1.9) * 0.04)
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
	var w := float(maxi(4, _last_grid_w)); var h := float(maxi(4, _last_grid_h))
	var yaw_rad := deg_to_rad(BASE_YAW_DEG + _smooth_orbit_yaw + _smooth_parallax.x * 0.42)
	var pitch_rad := deg_to_rad(clampf(BASE_PITCH_DEG + _smooth_orbit_pitch - _smooth_parallax.y * 0.26, 20.0, 58.0))
	_cam_yaw_rad = yaw_rad
	var vw := maxf(320.0, _view_size.x); var vh := maxf(200.0, _view_size.y)
	var active_sr := _smooth_safe_rect if _safe_rect_ready else _safe_rect
	var sr := active_sr if (active_sr.size.x > 80.0 and active_sr.size.y > 80.0) else Rect2(Vector2.ZERO, _view_size)
	var aspect := vw / vh
	var tan_half_v := tan(deg_to_rad(CAMERA_FOV_DEG * 0.5))
	var base_ay := absf(deg_to_rad(BASE_YAW_DEG))
	var span_z := (w * sin(base_ay) + h * cos(base_ay)) * sin(deg_to_rad(BASE_PITCH_DEG)) + 2.15
	var dist_y := span_z / maxf(0.1, 2.0 * tan_half_v * clampf(sr.size.y / vh, 0.35, 1.0))
	var dist_x := ((w * cos(base_ay) + h * sin(base_ay)) * 0.98) / maxf(0.1, 2.0 * tan_half_v * aspect * clampf(sr.size.x / vw, 0.35, 1.0))
	var dist := clampf(maxf(dist_x, dist_y) * _smooth_zoom, 8.2, 42.0)

	var board_center := Vector3(w * 0.5 + _smooth_pan.x, 0.22, h * 0.5 + _smooth_pan.y) + _smooth_focus_offset
	var offset_dir := Vector3(sin(yaw_rad) * cos(pitch_rad), sin(pitch_rad), cos(yaw_rad) * cos(pitch_rad)).normalized()
	var fwd := -offset_dir
	var right_v := fwd.cross(Vector3.UP).normalized()
	var up_v := right_v.cross(fwd).normalized()
	var safe_center := sr.position + sr.size * 0.5
	var half_world_h := dist * tan_half_v
	var target := board_center - right_v * (((safe_center.x - vw * 0.5) / (vw * 0.5)) * half_world_h * aspect) \
		+ up_v * ((((safe_center.y - vh * 0.5) / (vh * 0.5)) - 0.055) * half_world_h) \
		+ right_v * (shake_px.x * 0.014) - up_v * (shake_px.y * 0.014)
	camera.look_at_from_position(target + offset_dir * dist, target, Vector3.UP)
	# Dynamic Rack Focus: keep entire 8x8 playable board razor-sharp while blurring outer studio periphery
	if _dof_enabled and camera.attributes is CameraAttributesPractical:
		var attr := camera.attributes as CameraAttributesPractical
		var focus_d := camera.global_position.distance_to(board_center)
		attr.dof_blur_near_distance = maxf(2.0, focus_d - 4.2)
		attr.dof_blur_near_transition = 2.8
		attr.dof_blur_far_distance = focus_d + 2.6
		attr.dof_blur_far_transition = 3.8
		attr.dof_blur_amount = 0.30


func _sync_hover_reticle(st: EWState, hovered: Vector2i, is_sandbox: bool) -> void:
	if not st.in_bounds(hovered):
		if is_instance_valid(_hover_reticle):
			_hover_reticle.visible = false
		return
	var mode_i := int(is_sandbox)
	if not is_instance_valid(_hover_reticle):
		_hover_reticle = EWDioramaTerrainBuilder.spawn_mesh(self, terrain_builder.get_plane(0.93), null, Vector3.ZERO, Vector3.ZERO, true)
		_hover_reticle.name = "HoverReticle"
		_hover_sandbox_mode = -1
	if _hover_sandbox_mode != mode_i:
		_hover_sandbox_mode = mode_i
		var hc := Color(0.20, 0.84, 0.98, 0.94) if is_sandbox else Color(0.98, 0.78, 0.24, 0.94)
		_hover_reticle.material_override = terrain_builder.element_mat("tac_hov_%d" % mode_i, 6, hc, Color(1.0, 0.98, 0.84), 0.88)
	_hover_reticle.position = EWDioramaTerrainBuilder.coord_to_world(hovered, EWDioramaTerrainBuilder.tile_top_y(st.cell_at(hovered)) + 0.064)
	_hover_reticle.visible = true


func _sync_units(delta: float, st: EWState, frame: EWPresentationFrame, pack: EWVisualPack, fx: EWBoardFX) -> void:
	var alive_ids: Dictionary = {}
	for raw_id in st.bodies.keys():
		var bid := String(raw_id)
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
	for raw_id in frame.preview_state.bodies.keys():
		var bid := String(raw_id)
		var pb: EWState.BodyEntity = frame.preview_state.bodies[bid]
		var ob: EWState.BodyEntity = frame.state.bodies.get(bid, null) as EWState.BodyEntity
		if pb == null or pb.hp <= 0 or (ob != null and ob.pos == pb.pos):
			continue
		var gr := EWDioramaUnitRig.new()
		gr.setup(pb, pack, true)
		ghosts_root.add_child(gr)
		gr.sync_from_state(pb, frame.preview_state, frame, pack, null, _cam_yaw_rad)
		_ghost_rigs.append(gr)
