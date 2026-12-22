class_name EWDioramaStage
extends Node3D

## ELEMENT WARS v5 - Sunlit 3D Japanese Papercraft Miniature Diorama Stage
## Owns Camera3D (auto-fitted to arbitrary grid sizes + HUD safe_rect + micro-parallax),
## zero-flicker Forward+ biome lighting with single-pass orthogonal shadows, sculpted sanctuary
## kits, recursive-batched procedural terrain, 3D unit rig pool, preview ghosts & 3D VFX.
## Strictly read-only vs EWState.

const BASE_YAW_DEG: float = -32.0
const BASE_PITCH_DEG: float = 35.0
const CAMERA_FOV_DEG: float = 24.5

var camera: Camera3D = null
var sun_light: DirectionalLight3D = null
var fill_light: DirectionalLight3D = null
var rim_light: DirectionalLight3D = null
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
var _dying_rigs: Array[EWDioramaUnitRig] = []
var _ghost_rigs: Array[EWDioramaUnitRig] = []
var _lantern_lights: Array[Dictionary] = []
var _astrolabe_rings: Array[Node3D] = []
var _cam_impact_queue: Array[Dictionary] = []

var _cur_biome: int = -99
var _cur_scenario_id: String = ""
var _last_terrain_sig: int = -1
var _last_surface_sig: int = -1
var _last_tactical_sig: int = -1
var _last_ghost_sig: int = -1
var _last_grid_w: int = 8
var _last_grid_h: int = 8
var _last_pack_id: int = -1
var _last_dof_focus_d: float = -1.0

var _parallax_enabled: bool = true
var _dof_enabled: bool = true
var _shake_enabled: bool = true
var _pointer_ndc: Vector2 = Vector2.ZERO
var _orbit_yaw_deg: float = 0.0
var _orbit_pitch_deg: float = 0.0
var _zoom_factor: float = 1.0
var _pan_offset: Vector2 = Vector2.ZERO
var _camera_dragging: bool = false
var _focus_tile: Vector2i = Vector2i(-1, -1)
var _stage_time: float = 0.0
var _safe_rect: Rect2 = Rect2()
var _smooth_safe_rect: Rect2 = Rect2()
var _safe_rect_ready: bool = false
var _view_size: Vector2 = Vector2(1600, 900)
var _cam_yaw_rad: float = deg_to_rad(BASE_YAW_DEG)
var _sky_mat: ProceduralSkyMaterial = null
var _hover_reticle: MeshInstance3D = null
var _hover_sandbox_mode: int = -1
var _reticle_was_visible: bool = false
var _last_hover_coord: Vector2i = Vector2i(-1, -1)

# Second-order damped springs for weightless inertial camera & magnetic reticle glide
var _yaw_spring: EWMotion.SpringF = EWMotion.SpringF.new(
	EWMotion.SPRING_CAM_ORBIT.x, EWMotion.SPRING_CAM_ORBIT.y, EWMotion.SPRING_CAM_ORBIT.z, 0.0
)
var _pitch_spring: EWMotion.SpringF = EWMotion.SpringF.new(
	EWMotion.SPRING_CAM_ORBIT.x, EWMotion.SPRING_CAM_ORBIT.y, EWMotion.SPRING_CAM_ORBIT.z, 0.0
)
var _zoom_spring: EWMotion.SpringF = EWMotion.SpringF.new(4.2, 0.86, 0.90, 1.0)
var _pan_spring: EWMotion.Spring2 = EWMotion.Spring2.new(4.2, 0.88, 0.90, Vector2.ZERO)
var _focus_spring: EWMotion.Spring3 = EWMotion.Spring3.new(3.2, 0.92, 0.65, Vector3.ZERO)
var _parallax_spring: EWMotion.Spring2 = EWMotion.Spring2.new(2.8, 0.95, 0.50, Vector2.ZERO)
var _cam_zoom_kick: EWMotion.SpringF = EWMotion.SpringF.new(
	EWMotion.SPRING_CAM_KICK.x, EWMotion.SPRING_CAM_KICK.y, EWMotion.SPRING_CAM_KICK.z, 0.0
)
var _cam_pos_kick: EWMotion.Spring3 = EWMotion.Spring3.new(
	EWMotion.SPRING_CAM_KICK.x, EWMotion.SPRING_CAM_KICK.y, EWMotion.SPRING_CAM_KICK.z, Vector3.ZERO
)
var _reticle_spring: EWMotion.Spring3 = EWMotion.Spring3.new(
	EWMotion.SPRING_RETICLE.x, EWMotion.SPRING_RETICLE.y, EWMotion.SPRING_RETICLE.z, Vector3.ZERO
)
var _reticle_scale_spring: EWMotion.SpringF = EWMotion.SpringF.new(8.2, 0.62, 1.10, 1.0)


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
	fx_3d = EWDioramaFX3D.new()
	fx_3d.name = "DioramaFX3D"
	add_child(fx_3d)
	_apply_biome_atmosphere(EWTypes.AmbientTemp.TEMPERATE, "")
	_update_camera_transform(Vector2.ZERO)


func _setup_environment() -> void:
	var has_gpu := DisplayServer.get_name() != "headless"
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = Color(0.14, 0.36, 0.84)
	_sky_mat.sky_horizon_color = Color(0.80, 0.84, 0.88)
	_sky_mat.ground_bottom_color = Color(0.20, 0.34, 0.58)
	_sky_mat.ground_horizon_color = Color(0.52, 0.60, 0.72)
	_sky_mat.sun_angle_max = 26.0
	_sky_mat.sun_curve = 0.14
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.background_color = Color(0.82, 0.85, 0.88)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.86
	env.ambient_light_energy = 0.24
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.90
	env.tonemap_white = 6.0
	env.adjustment_enabled = has_gpu
	env.adjustment_contrast = 1.18
	env.adjustment_saturation = 1.06
	env.glow_enabled = has_gpu
	env.glow_intensity = 0.18
	env.glow_strength = 0.40
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.68
	# Crisp Medium SSAO grounds paper creases cleanly; zero SDFGI/SSIL/SSR/VolFog eliminates
	# temporal light-boiling flicker and triples frame rate on Apple Silicon & discrete GPUs.
	env.ssao_enabled = has_gpu
	env.ssao_radius = 0.46
	env.ssao_intensity = 1.65
	env.ssao_power = 1.55
	env.ssil_enabled = false
	env.ssr_enabled = false
	env.sdfgi_enabled = false
	env.volumetric_fog_enabled = false
	env.fog_enabled = has_gpu
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.84, 0.88, 0.94)
	env.fog_light_energy = 0.52
	env.fog_depth_begin = 36.0
	env.fog_depth_end = 82.0
	env.fog_density = 0.16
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
	sun_light = _add_dir_light("SunLight", Color(1.0, 0.93, 0.78), 2.15, Vector3(-30.0, -50.0, 0.0), has_gpu)
	# Single-pass orthogonal shadow map eliminates 3 extra shadow passes AND cascade-split swimming!
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun_light.directional_shadow_max_distance = 34.0
	sun_light.shadow_bias = 0.012
	sun_light.shadow_normal_bias = 0.24
	sun_light.shadow_blur = 1.6
	fill_light = _add_dir_light("SkyFillLight", Color(0.24, 0.52, 1.0), 0.32, Vector3(-26.0, 142.0, 0.0))
	rim_light = _add_dir_light("SanctuaryRimLight", Color(1.0, 0.90, 0.70), 0.16, Vector3(-22.0, 28.0, 0.0))
	rim_light.visible = false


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
	_last_dof_focus_d = -1.0
	if camera == null or DisplayServer.get_name() == "headless":
		return
	if on:
		var attr := CameraAttributesPractical.new()
		attr.dof_blur_near_enabled = true
		attr.dof_blur_near_distance = 18.8
		attr.dof_blur_near_transition = 3.0
		attr.dof_blur_far_enabled = true
		attr.dof_blur_far_distance = 27.2
		attr.dof_blur_far_transition = 3.8
		attr.dof_blur_amount = 0.18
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
	if _camera_dragging == active:
		return
	_camera_dragging = active
	var cfg := EWMotion.SPRING_CAM_DRAG if active else EWMotion.SPRING_CAM_ORBIT
	_yaw_spring.configure_vec(cfg)
	_pitch_spring.configure_vec(cfg)
	_pan_spring.configure_vec(cfg)


func set_shake_enabled(on: bool) -> void:
	_shake_enabled = on
	if not on:
		_cam_impact_queue.clear()
		_cam_zoom_kick.snap(0.0)
		_cam_pos_kick.snap(Vector3.ZERO)


func set_focus_tile(coord: Vector2i) -> void:
	_focus_tile = coord


func _queue_waypoints_on_rig(
	rig: EWDioramaUnitRig, state: EWState, pts: Array, default_kind: String, delay: float
) -> void:
	var n := pts.size()
	if n < 2:
		return
	var first := true
	var seg_from: Vector2i = pts[0] as Vector2i
	var seg_kind := ""
	for i in range(1, n):
		var a: Vector2i = pts[i - 1] as Vector2i
		var b: Vector2i = pts[i] as Vector2i
		if not state.in_bounds(a) or not state.in_bounds(b) or a == b:
			continue
		var fa := state.cell_at(a)
		var fb := state.cell_at(b)
		var fy := EWDioramaTerrainBuilder.unit_stand_y(fa)
		var ty := EWDioramaTerrainBuilder.unit_stand_y(fb)
		var step_kind := default_kind
		if default_kind == "MOVE":
			step_kind = "STEP_MOVE" if n > 2 else "MOVE"
			if fb.surface != null and (
				(fb.surface.substance == EWTypes.Substance.WATER and fb.surface.phase == -1)
				or (fb.surface.substance == EWTypes.Substance.OIL and fb.surface.phase == 0)
			):
				step_kind = "SLIDE"
			elif fy > ty + 0.25:
				step_kind = "DROP_SLAM"
			rig.queue_motion_segment(
				a, b, EWDioramaTerrainBuilder.coord_to_world(a, fy),
				EWDioramaTerrainBuilder.coord_to_world(b, ty), step_kind, delay if first else 0.0
			)
			first = false
			continue

		# For PUSH / MAGNET_SNAP trails: coalesce consecutive flat slides while splitting at cliff drops!
		var cur_kind := default_kind
		if fy > ty + 0.25:
			cur_kind = "DROP_SLAM"
		elif default_kind == "PUSH" and fb.surface != null and (
			(fb.surface.substance == EWTypes.Substance.WATER and fb.surface.phase == -1)
			or (fb.surface.substance == EWTypes.Substance.OIL and fb.surface.phase == 0)
		):
			cur_kind = "SLIDE"
		if seg_kind == "":
			seg_from = a
			seg_kind = cur_kind
		if cur_kind != seg_kind or cur_kind == "DROP_SLAM":
			if seg_from != a:
				var sfy := EWDioramaTerrainBuilder.unit_stand_y(state.cell_at(seg_from))
				rig.queue_motion_segment(
					seg_from, a, EWDioramaTerrainBuilder.coord_to_world(seg_from, sfy),
					EWDioramaTerrainBuilder.coord_to_world(a, fy), seg_kind, delay if first else 0.0
				)
				first = false
			if cur_kind == "DROP_SLAM":
				rig.queue_motion_segment(
					a, b, EWDioramaTerrainBuilder.coord_to_world(a, fy),
					EWDioramaTerrainBuilder.coord_to_world(b, ty), "DROP_SLAM", delay if first else 0.0
				)
				first = false
				seg_from = b
				seg_kind = ""
			else:
				seg_from = a
				seg_kind = cur_kind
	if seg_kind != "":
		var last_p: Vector2i = pts[n - 1] as Vector2i
		if state.in_bounds(seg_from) and state.in_bounds(last_p) and seg_from != last_p:
			var lfy := EWDioramaTerrainBuilder.unit_stand_y(state.cell_at(seg_from))
			var lty := EWDioramaTerrainBuilder.unit_stand_y(state.cell_at(last_p))
			rig.queue_motion_segment(
				seg_from, last_p, EWDioramaTerrainBuilder.coord_to_world(seg_from, lfy),
				EWDioramaTerrainBuilder.coord_to_world(last_p, lty), seg_kind, delay if first else 0.0
			)


func play_timeline(state: EWState, timeline: Dictionary) -> void:
	if fx_3d != null:
		fx_3d.play_timeline(state, timeline)
	if state == null:
		return
	var rig_lookup: Dictionary = unit_rigs.duplicate()
	var cues: Array = timeline.get("cues", [])
	for raw_c in cues:
		if not (raw_c is Dictionary):
			continue
		var cue: Dictionary = raw_c
		var delay := float(cue.get("time", 0.0))
		var ev: Dictionary = cue.get("event", {})
		var et := String(cue.get("type", ev.get("type", "")))
		var bid := String(ev.get("body_id", ""))
		if et in ["MOVE", "PUSH", "MAGNET_SNAP", "DROP_SLAM"]:
			var rig: EWDioramaUnitRig = rig_lookup.get(bid, null) as EWDioramaUnitRig
			if rig == null:
				continue
			var pts: Array = ev.get("path", ev.get("trail", []))
			if pts.size() >= 2:
				_queue_waypoints_on_rig(rig, state, pts, et, delay)
			else:
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				if state.in_bounds(fp) and state.in_bounds(tp) and fp != tp:
					_queue_waypoints_on_rig(rig, state, [fp, tp], et, delay)
		elif et == "COLLISION":
			var cp: Vector2i = ev.get("pos", Vector2i(-1, -1))
			var mover_id := String(ev.get("mover_id", ""))
			if mover_id != "":
				var rig_m: EWDioramaUnitRig = rig_lookup.get(mover_id, null) as EWDioramaUnitRig
				var rig_b: EWDioramaUnitRig = rig_lookup.get(bid, null) as EWDioramaUnitRig
				if rig_m != null and state.in_bounds(cp):
					var cy := EWDioramaTerrainBuilder.unit_stand_y(state.cell_at(cp))
					var target_w := EWDioramaTerrainBuilder.coord_to_world(cp, cy)
					rig_m.queue_motion_segment(cp, cp, rig_m.position, target_w, "COLLISION", delay)
					if rig_b != null:
						rig_b.queue_hit_recoil((target_w - rig_m.position).normalized(), 1.15, delay)
			else:
				var rig_c: EWDioramaUnitRig = rig_lookup.get(bid, null) as EWDioramaUnitRig
				var hit_p: Vector2i = ev.get("hit_pos", Vector2i(-1, -1))
				if rig_c != null and state.in_bounds(cp):
					var cy := EWDioramaTerrainBuilder.unit_stand_y(state.cell_at(cp))
					var cw := EWDioramaTerrainBuilder.coord_to_world(cp, cy)
					var d_vec := Vector2(hit_p - cp) if hit_p.x >= 0 and hit_p != cp else Vector2(EWTypes.dir_vec(int(ev.get("dir", EWTypes.Dir.E))))
					var target_w := cw + Vector3(d_vec.x, 0.0, d_vec.y)
					rig_c.queue_motion_segment(cp, cp, cw, target_w, "COLLISION", delay)
		elif et == "ENEMY_ACT":
			var eid := String(ev.get("body_id", ev.get("enemy_id", "")))
			var rig_e: EWDioramaUnitRig = rig_lookup.get(eid, null) as EWDioramaUnitRig
			if rig_e != null:
				var ep: Vector2i = ev.get("pos", Vector2i(-1, -1))
				var tiles: Array = ev.get("tiles", [])
				var ldir := Vector3(0.0, 0.0, 1.0)
				if ep.x >= 0 and not tiles.is_empty() and tiles[0] is Vector2i:
					var dv := Vector2((tiles[0] as Vector2i) - ep)
					if dv.length_squared() > 0.01:
						ldir = Vector3(dv.x, 0.0, dv.y).normalized()
				rig_e.queue_cast_lunge(ldir, delay)
		elif et == "DAMAGE":
			var rig_d: EWDioramaUnitRig = rig_lookup.get(bid, null) as EWDioramaUnitRig
			if rig_d != null:
				var dmg_amt := float(ev.get("amount", 2))
				var rec_dir := Vector3.ZERO
				var src_p: Vector2i = ev.get("from", ev.get("source_pos", Vector2i(-1, -1)))
				var dst_p: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if src_p.x >= 0 and dst_p.x >= 0 and src_p != dst_p:
					var dv := Vector2(dst_p - src_p).normalized()
					rec_dir = Vector3(dv.x, 0.0, dv.y)
				rig_d.queue_hit_recoil(rec_dir, clampf(0.75 + dmg_amt * 0.22, 0.75, 1.5), delay)
		elif et in ["DEATH", "PIT_KILL", "SHATTER"]:
			var rig_k: EWDioramaUnitRig = unit_rigs.get(bid, null) as EWDioramaUnitRig
			if rig_k != null:
				var death_kind := "PIT_KILL" if (et == "PIT_KILL" or String(ev.get("source", "")) == "PIT_FALL") else et
				unit_rigs.erase(bid)
				rig_k.start_death_choreography(death_kind, delay)
				_dying_rigs.append(rig_k)

	# Light dramatic camera impact punches (3-4% micro zoom-punch + directional spring kick)
	if _shake_enabled:
		for raw_imp in timeline.get("impact_cues", []):
			if raw_imp is Dictionary:
				var imp: Dictionary = raw_imp
				_cam_impact_queue.append({
					"delay": float(imp.get("time", 0.0)),
					"level": int(imp.get("level", 1)),
					"dir": imp.get("dir", Vector2.ZERO) as Vector2,
				})


func clear_fx() -> void:
	if fx_3d != null:
		fx_3d.clear()
	_cam_impact_queue.clear()
	_cam_zoom_kick.snap(0.0)
	_cam_pos_kick.snap(Vector3.ZERO)
	for dr: EWDioramaUnitRig in _dying_rigs:
		if is_instance_valid(dr):
			dr.queue_free()
	_dying_rigs.clear()
	for rig_raw in unit_rigs.values():
		var r: EWDioramaUnitRig = rig_raw as EWDioramaUnitRig
		if is_instance_valid(r):
			r.clear_motion_queues()


func _apply_biome_atmosphere(ambient_temp: int, scenario_id: String = "") -> void:
	var is_boss := scenario_id == "boss_furnace"
	_cur_biome = ambient_temp
	_cur_scenario_id = scenario_id
	var p: Dictionary
	if ambient_temp == EWTypes.AmbientTemp.ARID:
		p = {
			"bg": Color(0.70, 0.60, 0.52) if is_boss else Color(0.84, 0.77, 0.69),
			"sky_top": Color(0.12, 0.24, 0.58) if is_boss else Color(0.16, 0.36, 0.78),
			"sky_hor": Color(0.76, 0.56, 0.44) if is_boss else Color(0.86, 0.74, 0.62),
			"gnd_bot": Color(0.20, 0.24, 0.42), "gnd_hor": Color(0.48, 0.45, 0.46),
			"amb": 0.22 if is_boss else 0.24, "exp": 0.90,
			"fog": Color(0.80, 0.70, 0.60),
			"sun_c": Color(1.0, 0.89, 0.68), "sun_e": 2.25, "sun_r": Vector3(-28.0, -54.0, 0.0),
			"fill_c": Color(0.24, 0.46, 0.98), "fill_e": 0.34,
			"rim_c": Color(1.0, 0.74, 0.42), "rim_e": 0.24 if is_boss else 0.20,
		}
	elif ambient_temp == EWTypes.AmbientTemp.FROST:
		p = {
			"bg": Color(0.74, 0.83, 0.94),
			"sky_top": Color(0.10, 0.32, 0.84), "sky_hor": Color(0.42, 0.64, 0.92),
			"gnd_bot": Color(0.14, 0.30, 0.62), "gnd_hor": Color(0.32, 0.50, 0.78),
			"amb": 0.20, "exp": 0.86,
			"fog": Color(0.74, 0.84, 0.95),
			"sun_c": Color(1.0, 0.95, 0.86), "sun_e": 2.32, "sun_r": Vector3(-28.0, -56.0, 0.0),
			"fill_c": Color(0.14, 0.44, 1.0), "fill_e": 0.28,
			"rim_c": Color(0.68, 0.88, 1.0), "rim_e": 0.14,
		}
	else:
		p = {
			"bg": Color(0.84, 0.85, 0.83),
			"sky_top": Color(0.14, 0.44, 0.90), "sky_hor": Color(0.76, 0.84, 0.90),
			"gnd_bot": Color(0.22, 0.38, 0.64), "gnd_hor": Color(0.56, 0.64, 0.74),
			"amb": 0.25, "exp": 0.90,
			"fog": Color(0.82, 0.85, 0.86),
			"sun_c": Color(1.0, 0.94, 0.80), "sun_e": 2.18, "sun_r": Vector3(-30.0, -50.0, 0.0),
			"fill_c": Color(0.22, 0.54, 1.0), "fill_e": 0.34,
			"rim_c": Color(1.0, 0.92, 0.74), "rim_e": 0.18,
		}
	var env := world_env.environment
	env.background_mode = Environment.BG_SKY
	env.background_color = p["bg"]
	env.tonemap_exposure = float(p["exp"])
	if _sky_mat != null:
		_sky_mat.sky_top_color = p["sky_top"]
		_sky_mat.sky_horizon_color = p["sky_hor"]
		_sky_mat.ground_bottom_color = p["gnd_bot"]
		_sky_mat.ground_horizon_color = p["gnd_hor"]
	env.ambient_light_energy = float(p["amb"])
	env.fog_light_color = p["fog"]
	sun_light.light_color = p["sun_c"]
	sun_light.light_energy = float(p["sun_e"])
	sun_light.rotation_degrees = p["sun_r"]
	fill_light.light_color = p["fill_c"]
	fill_light.light_energy = float(p["fill_e"])
	rim_light.light_color = p["rim_c"]
	rim_light.light_energy = float(p["rim_e"])


func _rebuild_desk_props(w: int, h: int, ambient_temp: int, scenario_id: String = "", pack: EWVisualPack = null) -> void:
	terrain_builder.clear_children(desk_root)
	_lantern_lights.clear()
	_astrolabe_rings.clear()

	var fw := float(w)
	var fh := float(h)
	var is_arid := ambient_temp == EWTypes.AmbientTemp.ARID
	var is_frost := ambient_temp == EWTypes.AmbientTemp.FROST
	var is_boss := scenario_id == "boss_furnace"
	var has_gpu := DisplayServer.get_name() != "headless"

	if is_frost:
		EWDioramaFrostKit.spawn_frost_sanctuary_periphery(desk_root, fw, fh, pack, has_gpu, _lantern_lights)
	elif is_arid:
		EWDioramaBiomeKits.spawn_arid_forge_periphery(desk_root, fw, fh, is_boss, pack, has_gpu, _lantern_lights, _astrolabe_rings)
	else:
		EWDioramaBiomeKits.spawn_temperate_aqueduct_periphery(desk_root, fw, fh, pack, has_gpu, _lantern_lights)


func sync_frame(delta: float, frame: EWPresentationFrame, pack: EWVisualPack, fx: EWBoardFX) -> void:
	var st := frame.state
	if st == null:
		return
	_stage_time += delta
	var p_id := pack.get_instance_id() if pack != null else 0
	if st.width != _last_grid_w or st.height != _last_grid_h or st.ambient_temp != _cur_biome or st.scenario_id != _cur_scenario_id or p_id != _last_pack_id:
		_last_grid_w = st.width
		_last_grid_h = st.height
		_last_pack_id = p_id
		_apply_biome_atmosphere(st.ambient_temp, st.scenario_id)
		_rebuild_desk_props(st.width, st.height, st.ambient_temp, st.scenario_id, pack)
		if fx_3d != null:
			fx_3d.set_board_bounds(st.width, st.height)
		_last_terrain_sig = -1
		_last_surface_sig = -1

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
	var dt := clampf(delta, 0.001, 0.05)
	var hitstop_scale := fx.get_time_scale() if fx != null else 1.0
	var anim_spd := clampf(fx.anim_speed, 0.5, 4.0) if fx != null else 1.0
	var eff_dt := dt * anim_spd * hitstop_scale
	var delay_dt := dt * hitstop_scale
	if fx != null:
		_shake_enabled = fx.shake_enabled

	_sync_hover_reticle(st, frame.hovered_tile, frame.sandbox_edit_mode, dt)

	var use_px := _parallax_enabled and not _camera_dragging and absf(_orbit_yaw_deg) < 1.0 and _pan_offset.length_squared() < 0.01
	_parallax_spring.step(dt, _pointer_ndc if use_px else Vector2.ZERO)
	_yaw_spring.step(dt, _orbit_yaw_deg)
	_pitch_spring.step(dt, _orbit_pitch_deg)
	_zoom_spring.step(dt, _zoom_factor)
	_pan_spring.step(dt, _pan_offset)

	if _safe_rect.size.x > 80.0 and _safe_rect.size.y > 80.0:
		if not _safe_rect_ready:
			_smooth_safe_rect = _safe_rect
			_safe_rect_ready = true
		else:
			var sr_t := EWMotion.exp_alpha(12.0, dt)
			_smooth_safe_rect = Rect2(_smooth_safe_rect.position.lerp(_safe_rect.position, sr_t), _smooth_safe_rect.size.lerp(_safe_rect.size, sr_t))

	var desired_focus := Vector3.ZERO
	if st.in_bounds(_focus_tile) and _pan_offset.length_squared() < 0.01:
		desired_focus = (EWDioramaTerrainBuilder.coord_to_world(_focus_tile, 0.0) - Vector3(float(st.width) * 0.5, 0.0, float(st.height) * 0.5)) * 0.06
		desired_focus.y = 0.0
	_focus_spring.step(dt, desired_focus)
	_tick_camera_impacts(dt)

	_update_camera_transform(fx.compute_shake_offset(frame.anim_time) if fx != null else Vector2.ZERO)
	_tick_living_sanctuary(dt)
	_sync_units(eff_dt, delay_dt, st, frame, pack, fx)
	_sync_preview_ghosts(frame, pack)
	if fx_3d != null:
		fx_3d.tick(eff_dt, st.ambient_temp, st.wind, delay_dt)


func _tick_camera_impacts(dt: float) -> void:
	for i in range(_cam_impact_queue.size() - 1, -1, -1):
		var imp := _cam_impact_queue[i]
		var dly := float(imp["delay"]) - dt
		if dly > 0.0:
			imp["delay"] = dly
			continue
		_cam_impact_queue.remove_at(i)
		if _shake_enabled:
			var lvl := int(imp["level"])
			var d2: Vector2 = imp["dir"] as Vector2
			var kick_z := -0.038 if lvl >= 2 else -0.020
			_cam_zoom_kick.kick(kick_z)
			var kdir := Vector3(d2.x, -0.35, d2.y).normalized() if d2.length_squared() > 0.01 else Vector3(0.25, -0.85, 0.25).normalized()
			_cam_pos_kick.kick(kdir * (0.28 if lvl >= 2 else 0.14))
	_cam_zoom_kick.step(dt, 0.0)
	_cam_pos_kick.step(dt, Vector3.ZERO)


func _tick_living_sanctuary(delta: float) -> void:
	# Calm, candle-gentle breathing (zero high-frequency flicker!)
	for ld: Dictionary in _lantern_lights:
		var lgt: OmniLight3D = ld.get("light", null) as OmniLight3D
		if is_instance_valid(lgt):
			var ph := float(ld.get("phase", 0.0))
			lgt.light_energy = float(ld.get("base", 1.2)) * (1.0 + sin(_stage_time * 1.45 + ph) * 0.022)
	for ri in range(_astrolabe_rings.size()):
		var ring_p: Node3D = _astrolabe_rings[ri]
		if is_instance_valid(ring_p):
			var spd := (0.14 if (ri % 2 == 0) else -0.10) * (1.0 + float(ri) * 0.15)
			ring_p.rotate_object_local(Vector3.UP, delta * spd)
			ring_p.rotate_object_local(Vector3.RIGHT, delta * spd * 0.22)


func _update_camera_transform(shake_px: Vector2) -> void:
	if camera == null:
		return
	var w := float(maxi(4, _last_grid_w))
	var h := float(maxi(4, _last_grid_h))
	var px_v := _parallax_spring.y
	var yaw_rad := deg_to_rad(BASE_YAW_DEG + _yaw_spring.y + px_v.x * 0.42)
	var pitch_rad := deg_to_rad(clampf(BASE_PITCH_DEG + _pitch_spring.y - px_v.y * 0.26, 20.0, 58.0))
	_cam_yaw_rad = yaw_rad
	var vw := maxf(320.0, _view_size.x)
	var vh := maxf(200.0, _view_size.y)
	var active_sr := _smooth_safe_rect if _safe_rect_ready else _safe_rect
	var sr := active_sr if (active_sr.size.x > 80.0 and active_sr.size.y > 80.0) else Rect2(Vector2.ZERO, _view_size)
	var aspect := vw / vh
	var tan_half_v := tan(deg_to_rad(CAMERA_FOV_DEG * 0.5))
	var base_ay := absf(deg_to_rad(BASE_YAW_DEG))
	var span_z := (w * sin(base_ay) + h * cos(base_ay)) * sin(deg_to_rad(BASE_PITCH_DEG)) + 2.15
	var dist_y := span_z / maxf(0.1, 2.0 * tan_half_v * clampf(sr.size.y / vh, 0.35, 1.0))
	var dist_x := ((w * cos(base_ay) + h * sin(base_ay)) * 0.98) / maxf(0.1, 2.0 * tan_half_v * aspect * clampf(sr.size.x / vw, 0.35, 1.0))
	var eff_zoom := clampf(_zoom_spring.y + clampf(_cam_zoom_kick.y, -0.055, 0.04), 0.54, 1.50)
	var dist := clampf(maxf(dist_x, dist_y) * eff_zoom, 8.2, 42.0)

	var pan_v := _pan_spring.y
	var board_center := Vector3(w * 0.5 + pan_v.x, 0.22, h * 0.5 + pan_v.y) + _focus_spring.y + _cam_pos_kick.y * 0.35
	var offset_dir := Vector3(sin(yaw_rad) * cos(pitch_rad), sin(pitch_rad), cos(yaw_rad) * cos(pitch_rad)).normalized()
	var fwd := -offset_dir
	var right_v := fwd.cross(Vector3.UP).normalized()
	var up_v := right_v.cross(fwd).normalized()
	var safe_center := sr.position + sr.size * 0.5
	var half_world_h := dist * tan_half_v
	var target := board_center - right_v * (((safe_center.x - vw * 0.5) / (vw * 0.5)) * half_world_h * aspect) \
		+ up_v * ((((safe_center.y - vh * 0.5) / (vh * 0.5)) - 0.055) * half_world_h) \
		+ right_v * (shake_px.x * 0.013) - up_v * (shake_px.y * 0.013)
	camera.look_at_from_position(target + offset_dir * dist, target, Vector3.UP)

	# Temporally stable jitter-free tilt-shift rack focus (board razor-sharp, distant periphery softly blurred)
	if _dof_enabled and camera.attributes is CameraAttributesPractical:
		var focus_d := camera.global_position.distance_to(board_center)
		if absf(focus_d - _last_dof_focus_d) > 0.03:
			_last_dof_focus_d = focus_d
			var attr := camera.attributes as CameraAttributesPractical
			attr.dof_blur_near_distance = maxf(2.0, focus_d - 4.6)
			attr.dof_blur_near_transition = 3.0
			attr.dof_blur_far_distance = focus_d + 3.1
			attr.dof_blur_far_transition = 3.8
			attr.dof_blur_amount = 0.18


func _sync_hover_reticle(st: EWState, hovered: Vector2i, is_sandbox: bool, dt: float) -> void:
	if not st.in_bounds(hovered):
		_reticle_was_visible = false
		_last_hover_coord = Vector2i(-1, -1)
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
		_hover_reticle.material_override = terrain_builder.element_mat("tac_hov_%d" % mode_i, 6, hc, Color(1.0, 0.98, 0.84), 0.84)
	var desired := EWDioramaTerrainBuilder.coord_to_world(hovered, EWDioramaTerrainBuilder.tile_top_y(st.cell_at(hovered)) + 0.064)
	if not _reticle_was_visible:
		_reticle_was_visible = true
		_last_hover_coord = hovered
		_reticle_spring.snap(desired)
		_reticle_scale_spring.snap(0.86)
		_reticle_scale_spring.kick(0.10)
	elif hovered != _last_hover_coord:
		_last_hover_coord = hovered
		_reticle_scale_spring.kick(0.075)
	_hover_reticle.position = _reticle_spring.step(dt, desired)
	var breathe := 1.0 + 0.016 * sin(_stage_time * 3.8)
	var rsc := clampf(_reticle_scale_spring.step(dt, 1.0) * breathe, 0.78, 1.14)
	_hover_reticle.scale = Vector3(rsc, 1.0, rsc)
	_hover_reticle.visible = true


func _sync_units(eff_dt: float, delay_dt: float, st: EWState, frame: EWPresentationFrame, pack: EWVisualPack, fx: EWBoardFX) -> void:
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
		rig.tick_motion(eff_dt, frame.anim_time, delay_dt)

	for old_id in unit_rigs.keys():
		if not alive_ids.has(old_id):
			var old_rig: EWDioramaUnitRig = unit_rigs[old_id] as EWDioramaUnitRig
			if is_instance_valid(old_rig):
				old_rig.queue_free()
			unit_rigs.erase(old_id)

	# Tick active 3D death / pit-fall rigs cleanly and dispose once choreography finishes
	for i in range(_dying_rigs.size() - 1, -1, -1):
		var dr := _dying_rigs[i]
		if not is_instance_valid(dr):
			_dying_rigs.remove_at(i)
			continue
		if dr.sprite_quad != null and not bool(dr.is_dying and dr.death_finished):
			dr.sprite_quad.rotation = Vector3(-0.20, _cam_yaw_rad, 0.0)
		dr.tick_motion(eff_dt, frame.anim_time, delay_dt)
		if dr.death_finished:
			dr.queue_free()
			_dying_rigs.remove_at(i)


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
