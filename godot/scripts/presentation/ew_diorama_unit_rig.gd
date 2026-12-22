class_name EWDioramaUnitRig
extends Node3D

## ELEMENT WARS v5 - Tactile 2.5D Sculpted Figurine & 3D Prop Motion Rig
## Drives multi-segment causal displacement queues (MOVE / SLIDE / PUSH / MAGNET_SNAP / DROP_SLAM /
## COLLISION), frame-rate independent second-order squash/stretch & directional lean_x springs,
## cast lunges, timed hit recoils, and 3D death / pit-spiral choreography.

const SHADER_UNIT := preload("res://shaders/papercraft_unit_3d.gdshader")

static var _contact_shadow_tex: GradientTexture2D = null

var body_id: String = ""
var visual_key: String = ""
var archetype: String = ""
var faction: int = EWTypes.Faction.ENEMY
var is_ghost_preview: bool = false
var is_dying: bool = false
var death_finished: bool = false

var contact_shadow_mesh: MeshInstance3D = null
var ring_mesh: MeshInstance3D = null
var shadow_proxy: MeshInstance3D = null
var visual_pivot: Node3D = null
var sprite_quad: MeshInstance3D = null
var sprite_mat: ShaderMaterial = null
var proc_model_root: Node3D = null
var conduit_core_node: Node3D = null
var conduit_rings_node: Node3D = null
var frozen_shell: MeshInstance3D = null
var boss_ring_node: Node3D = null

# Second-order damped springs (Japanese-craft crisp rebound & volume-preserving elasticity)
var _squash_spring: EWMotion.SpringF = EWMotion.SpringF.new(
	EWMotion.SPRING_SQUASH.x, EWMotion.SPRING_SQUASH.y, EWMotion.SPRING_SQUASH.z, 0.0
)
var _lean_spring: EWMotion.SpringF = EWMotion.SpringF.new(
	EWMotion.SPRING_LEAN.x, EWMotion.SPRING_LEAN.y, EWMotion.SPRING_LEAN.z, 0.0
)
var _lift_spring: EWMotion.SpringF = EWMotion.SpringF.new(7.4, 0.68, 0.90, 0.0)

var _motion_queue: Array[Dictionary] = []
var _active_seg: Dictionary = {}
var _recoil_queue: Array[Dictionary] = []
var _death_state: Dictionary = {}

var _target_world: Vector3 = Vector3.ZERO
var _last_grid_pos: Vector2i = Vector2i(-1, -1)
var _last_cam_yaw: float = deg_to_rad(-32.0)
var _selected_lift: float = 0.0
var _lean_target: float = 0.0

var _use_back: bool = false
var _flip_h: bool = false
var _loaded_vk: String = ""
var _loaded_back: bool = false
var _loaded_cast: bool = false
var _cast_pose_t: float = 0.0
var _spin_time: float = 0.0
var _last_acted: bool = false
var _last_flash_peak: float = 0.0

var _cached_biome: int = -99
var _cached_flip: int = -1
var _cached_wind: int = -99
var _cached_flags: int = -1
var _cached_blight: int = -1
var _cached_flash: float = -1.0
var _cached_lean: float = 99.0
var _cached_ghost_a: float = -1.0
var _cached_ring_mode: int = -1


static func _get_contact_shadow_texture() -> GradientTexture2D:
	if _contact_shadow_tex != null:
		return _contact_shadow_tex
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.42, 0.78, 1.0])
	grad.colors = PackedColorArray([
		Color(0.14, 0.25, 0.44, 0.72), Color(0.22, 0.36, 0.58, 0.36),
		Color(0.32, 0.45, 0.66, 0.10), Color(0.42, 0.52, 0.72, 0.0),
	])
	var gt := GradientTexture2D.new()
	gt.width = 96
	gt.height = 96
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.02)
	gt.gradient = grad
	_contact_shadow_tex = gt
	return gt


func setup(b: EWState.BodyEntity, pack: EWVisualPack, ghost: bool = false) -> void:
	body_id = b.id
	archetype = b.archetype
	faction = b.faction
	is_ghost_preview = ghost
	visual_key = EWVisualPack.get_body_visual_key(b)
	_build_rig(b, pack)


func _build_rig(b: EWState.BodyEntity, pack: EWVisualPack) -> void:
	var is_boss := archetype == "BOSS_FURNACE"
	var plinth_r := 0.48 if is_boss else (0.35 if faction != EWTypes.Faction.PROP else 0.31)

	var csm := PlaneMesh.new()
	csm.size = Vector2(plinth_r * 2.45, plinth_r * 2.25)
	var cs_mat := StandardMaterial3D.new()
	cs_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cs_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cs_mat.albedo_texture = _get_contact_shadow_texture()
	cs_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.88)
	cs_mat.render_priority = -1
	contact_shadow_mesh = EWDioramaTerrainBuilder.spawn_mesh(self, csm, cs_mat, Vector3(0.0, 0.014, 0.0), Vector3.ZERO, true)
	contact_shadow_mesh.visible = not is_ghost_preview

	var rmat := EWDioramaTerrainBuilder.make_element_mat(8, Color(0.92, 0.76, 0.34, 0.90), Color(1.0, 0.96, 0.76, 1.0), 0.72)
	ring_mesh = EWDioramaTerrainBuilder.spawn_mesh(
		self, EWDioramaTerrainBuilder.make_torus(plinth_r * 1.12, plinth_r * 1.20, 32, 8), rmat, Vector3(0.0, 0.018, 0.0), Vector3.ZERO, true
	)
	ring_mesh.visible = false

	var world_h := pack.get_world_height(visual_key, 1.72 if is_boss else 1.00) * (1.18 if is_boss else 1.22) if pack != null else 1.22
	var cap := CapsuleMesh.new()
	cap.radius = 0.32 if is_boss else 0.23
	cap.height = maxf(0.60, world_h * 0.90)
	shadow_proxy = EWDioramaTerrainBuilder.spawn_mesh(self, cap, null, Vector3(0.0, 0.07 + cap.height * 0.46, 0.0))
	shadow_proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shadow_proxy.visible = not is_ghost_preview

	visual_pivot = Node3D.new()
	visual_pivot.position = Vector3(0.0, 0.012, 0.0)
	add_child(visual_pivot)

	if pack != null and pack.get_unit_texture(visual_key) != null:
		_build_figurine_quad(pack, world_h)
	else:
		proc_model_root = Node3D.new()
		visual_pivot.add_child(proc_model_root)
		_build_procedural_3d_model(b, world_h)

	var fmat := EWDioramaTerrainBuilder.make_element_mat(1, Color(0.28, 0.90, 1.0, 0.54), Color(0.95, 1.0, 1.0, 1.0), 1.35)
	frozen_shell = EWDioramaTerrainBuilder.spawn_mesh(
		visual_pivot, EWDioramaTerrainBuilder.make_cyl(0.42 if is_boss else 0.22, 0.56 if is_boss else 0.36, world_h * 1.05, 6),
		fmat, Vector3(0.0, world_h * 0.50, 0.0), Vector3.ZERO, true
	)
	frozen_shell.visible = false

	if is_boss:
		boss_ring_node = Node3D.new()
		boss_ring_node.position = Vector3(0.0, world_h * 0.52, 0.0)
		var brm := EWDioramaTerrainBuilder.make_element_mat(8, Color(0.24, 0.86, 1.0, 0.84), Color(0.88, 0.99, 1.0, 1.0), 2.0)
		for ri in range(2):
			EWDioramaTerrainBuilder.spawn_mesh(
				boss_ring_node, EWDioramaTerrainBuilder.make_torus(0.58 + float(ri) * 0.14, 0.63 + float(ri) * 0.14, 32),
				brm, Vector3.ZERO, Vector3(0.32 if ri == 0 else -0.28, 0.0, 0.25 if ri == 0 else -0.35), true
			)
		visual_pivot.add_child(boss_ring_node)


func _build_figurine_quad(pack: EWVisualPack, world_h: float) -> void:
	sprite_mat = ShaderMaterial.new()
	sprite_mat.shader = SHADER_UNIT
	sprite_quad = EWDioramaTerrainBuilder.spawn_mesh(visual_pivot, null, sprite_mat, Vector3.ZERO, Vector3.ZERO, true)
	_apply_sprite_textures(pack, visual_key, false, world_h)


func _apply_sprite_textures(pack: EWVisualPack, vk: String, back: bool, world_h: float, use_cast: bool = false) -> void:
	if sprite_quad == null or sprite_mat == null or pack == null:
		return
	var tex: Texture2D = pack.get_cast_texture(vk) if use_cast else null
	if tex == null:
		tex = pack.get_unit_texture(vk, back)
		use_cast = false
	if tex == null:
		return
	_loaded_vk = vk
	_loaded_back = back
	_loaded_cast = use_cast
	var aspect := maxf(0.4, float(tex.get_width()) / maxf(1.0, float(tex.get_height())))
	sprite_quad.mesh = EWDioramaTerrainBuilder.make_quad(Vector2(world_h * aspect, world_h))
	sprite_quad.position = Vector3(0.0, world_h * 0.495, 0.0)
	sprite_mat.set_shader_parameter("albedo_tex", tex)
	var ntex := null if use_cast else pack.get_normal_texture(vk, back)
	sprite_mat.set_shader_parameter("use_normal_map", ntex != null)
	if ntex != null:
		sprite_mat.set_shader_parameter("normal_tex", ntex)
	var etex := null if use_cast else pack.get_emission_texture(vk, back)
	if etex != null:
		sprite_mat.set_shader_parameter("emission_tex", etex)
	var dtex := null if use_cast else pack.get_depth_texture(vk, back)
	sprite_mat.set_shader_parameter("use_depth_map", dtex != null)
	if dtex != null:
		sprite_mat.set_shader_parameter("depth_tex", dtex)
	var base_a := 0.56 if is_ghost_preview else 1.0
	sprite_mat.set_shader_parameter("ghost_alpha", base_a)
	_cached_ghost_a = base_a
	_cached_biome = -99
	_cached_flip = -1
	_cached_wind = -99
	_cached_flags = -1
	_cached_blight = -1
	_cached_flash = -1.0
	_cached_lean = 99.0


func _project_lean_sign(dir_world: Vector3) -> float:
	var flat := Vector3(dir_world.x, 0.0, dir_world.z)
	if flat.length_squared() < 0.0001:
		return 0.0
	var right_xz := Vector3(cos(_last_cam_yaw), 0.0, -sin(_last_cam_yaw))
	var d := flat.normalized().dot(right_xz)
	if absf(d) < 0.15:
		return -0.65 if flat.z > 0.0 else 0.65
	return clampf(d * 1.15, -1.0, 1.0)


func trigger_cast_pose(dur: float = 0.46) -> void:
	_cast_pose_t = maxf(_cast_pose_t, dur)
	_squash_spring.kick(0.085)


func queue_cast_lunge(dir_world: Vector3, delay: float = 0.0) -> void:
	trigger_cast_pose(0.48)
	var sign_x := _project_lean_sign(dir_world)
	if delay <= 0.005:
		_lean_spring.kick(sign_x * 0.16)
	else:
		_recoil_queue.append({"delay": delay, "squash": 0.08, "lean": sign_x * 0.16})


func queue_hit_recoil(dir_world: Vector3, strength: float = 1.0, delay: float = 0.0) -> void:
	var sign_x := _project_lean_sign(dir_world)
	if absf(sign_x) < 0.1:
		sign_x = -0.8 if faction == EWTypes.Faction.HERO else 0.8
	var sq_k := -0.14 * clampf(strength, 0.5, 1.6)
	var ln_k := sign_x * 0.19 * clampf(strength, 0.5, 1.6)
	if delay <= 0.005:
		_squash_spring.kick(sq_k)
		_lean_spring.kick(ln_k)
	else:
		_recoil_queue.append({"delay": delay, "squash": sq_k, "lean": ln_k})


func queue_motion_segment(
	from_c: Vector2i, to_c: Vector2i, from_w: Vector3, to_w: Vector3, kind: String = "MOVE", delay: float = 0.0
) -> void:
	if is_ghost_preview:
		return
	var dur := 0.20
	var arc := 0.26
	match kind:
		"STEP_MOVE":
			dur = 0.115
			arc = 0.20
		"SLIDE":
			dur = 0.165
			arc = 0.035
		"PUSH":
			dur = 0.155
			arc = 0.08
		"MAGNET_SNAP":
			dur = 0.23
			arc = 0.10
		"DROP_SLAM":
			dur = 0.24
			arc = 0.11
		"COLLISION":
			dur = 0.135
			arc = 0.05
	var seg := {
		"from_c": from_c,
		"to_c": to_c,
		"from_w": from_w,
		"to_w": to_w,
		"kind": kind,
		"delay": maxf(0.0, delay),
		"elapsed": 0.0,
		"dur": dur,
		"arc": arc,
		"started": false,
	}
	# If previous segments are already queued, start seamlessly when they finish (no overlapping jump!)
	if not _active_seg.is_empty() or not _motion_queue.is_empty():
		seg["delay"] = 0.0
	_motion_queue.append(seg)
	if kind != "COLLISION":
		_last_grid_pos = to_c
		_target_world = to_w
		_update_facing(to_c - from_c)


func start_death_choreography(kind: String, delay: float, fall_dir: Vector3 = Vector3.ZERO) -> void:
	is_dying = true
	death_finished = false
	var is_pit := kind == "PIT_KILL"
	_death_state = {
		"kind": kind,
		"is_pit": is_pit,
		"delay": maxf(0.0, delay),
		"elapsed": 0.0,
		"dur": 0.34 if is_pit else 0.22,
		"started": false,
		"start_pos": _target_world if _motion_queue.is_empty() and _active_seg.is_empty() else position,
		"fall_dir": fall_dir,
	}


func clear_motion_queues() -> void:
	_motion_queue.clear()
	_active_seg.clear()
	_recoil_queue.clear()
	_death_state.clear()
	is_dying = false
	death_finished = false
	_squash_spring.snap(0.0)
	_lean_spring.snap(0.0)
	_lift_spring.snap(0.0)
	_lean_target = 0.0
	_cast_pose_t = 0.0


func has_active_motion() -> bool:
	return (
		not _active_seg.is_empty()
		or not _motion_queue.is_empty()
		or not _recoil_queue.is_empty()
		or is_dying
		or not _squash_spring.is_settled(0.0, 0.008)
		or not _lean_spring.is_settled(0.0, 0.008)
	)


func _build_procedural_3d_model(b: EWState.BodyEntity, world_h: float) -> void:
	var gmat := EWDioramaTerrainBuilder.make_cardstock_mat(Color(0.88, 0.72, 0.36), Color(0.56, 0.42, 0.18), 0.34, 0.54)
	var stmat := EWDioramaTerrainBuilder.make_cardstock_mat(Color(0.32, 0.36, 0.44), Color(0.18, 0.21, 0.28), 0.72, 0.0)

	if archetype == "CONDUIT":
		EWDioramaTerrainBuilder.spawn_mesh(proc_model_root, EWDioramaTerrainBuilder.make_cyl(0.24, 0.30, 0.20, 8), stmat, Vector3(0.0, 0.10, 0.0))
		EWDioramaTerrainBuilder.spawn_mesh(proc_model_root, EWDioramaTerrainBuilder.make_cyl(0.28, 0.16, 0.12, 8), gmat, Vector3(0.0, 0.24, 0.0))
		var stm := BoxMesh.new()
		stm.size = Vector3(0.042, 0.54, 0.042)
		for si in range(4):
			var ang := float(si) * PI * 0.5 + 0.4
			EWDioramaTerrainBuilder.spawn_mesh(
				proc_model_root, stm, gmat, Vector3(cos(ang) * 0.22, 0.46, sin(ang) * 0.22), Vector3(sin(ang) * 0.16, -ang, -cos(ang) * 0.16)
			)
		conduit_core_node = Node3D.new()
		conduit_core_node.position = Vector3(0.0, 0.78, 0.0)
		proc_model_root.add_child(conduit_core_node)
		var cmat := EWDioramaTerrainBuilder.make_element_mat(1, Color(0.08, 0.72, 0.92, 0.90), Color(0.84, 0.99, 1.0), 1.15)
		EWDioramaTerrainBuilder.spawn_mesh(conduit_core_node, EWDioramaTerrainBuilder.make_cyl(0.01, 0.18, 0.48, 6), cmat, Vector3(0.0, 0.24, 0.0))
		EWDioramaTerrainBuilder.spawn_mesh(conduit_core_node, EWDioramaTerrainBuilder.make_cyl(0.18, 0.01, 0.34, 6), cmat, Vector3(0.0, -0.17, 0.0))
		var om := SphereMesh.new()
		om.radius = 0.09
		om.height = 0.18
		var omat := EWDioramaTerrainBuilder.make_glow_mat(Color(0.75, 0.98, 1.0), Color(0.32, 0.94, 1.0), 2.4)
		EWDioramaTerrainBuilder.spawn_mesh(conduit_core_node, om, omat, Vector3.ZERO)

		conduit_rings_node = Node3D.new()
		conduit_rings_node.position = Vector3(0.0, 0.78, 0.0)
		proc_model_root.add_child(conduit_rings_node)
		for rs: Array in [
			[0.31, 0.345, Vector3(0.62, 0.2, 0.35)], [0.39, 0.425, Vector3(-0.55, 1.25, -0.40)], [0.46, 0.490, Vector3(0.24, 2.1, -0.72)],
		]:
			EWDioramaTerrainBuilder.spawn_mesh(
				conduit_rings_node, EWDioramaTerrainBuilder.make_torus(float(rs[0]), float(rs[1]), 32, 10),
				gmat, Vector3.ZERO, rs[2] as Vector3
			)
		if DisplayServer.get_name() != "headless" and not is_ghost_preview:
			EWDioramaTerrainBuilder.spawn_omni_light(proc_model_root, Vector3(0.0, 0.82, 0.0), Color(0.34, 0.88, 1.0), 1.25, 2.8)
	elif archetype == "ICE_BLOCK":
		var imat := EWDioramaTerrainBuilder.make_element_mat(1, Color(0.28, 0.88, 1.0, 0.88), Color(0.96, 1.0, 1.0), 1.25)
		for cs: Array in [
			[Vector3(0.0, 0.44, 0.0), 0.03, 0.22, 0.88, Vector3(0.04, 0.2, -0.04)],
			[Vector3(-0.18, 0.28, 0.14), 0.02, 0.14, 0.56, Vector3(0.22, 0.8, -0.26)],
			[Vector3(0.18, 0.26, -0.13), 0.02, 0.14, 0.52, Vector3(-0.20, 1.6, 0.24)],
			[Vector3(0.14, 0.20, 0.18), 0.02, 0.12, 0.42, Vector3(0.28, 2.3, 0.18)],
			[Vector3(-0.16, 0.19, -0.16), 0.02, 0.11, 0.38, Vector3(-0.26, 3.0, -0.20)],
		]:
			EWDioramaTerrainBuilder.spawn_mesh(
				proc_model_root, EWDioramaTerrainBuilder.make_cyl(float(cs[1]), float(cs[2]), float(cs[3]), 6), imat, cs[0] as Vector3, cs[4] as Vector3
			)
	elif archetype == "IRON_SPIKE":
		var smat := EWDioramaTerrainBuilder.make_cardstock_mat(Color(0.28, 0.34, 0.44), Color(0.15, 0.19, 0.26), 0.38, 0.62)
		EWDioramaTerrainBuilder.spawn_mesh(proc_model_root, EWDioramaTerrainBuilder.make_cyl(0.035, 0.20, 0.88, 8), smat, Vector3(0.0, 0.44, 0.0))
		EWDioramaTerrainBuilder.spawn_mesh(proc_model_root, EWDioramaTerrainBuilder.make_cyl(0.19, 0.22, 0.10, 8), gmat, Vector3(0.0, 0.28, 0.0))
		var fm := PrismMesh.new()
		fm.size = Vector3(0.07, 0.46, 0.14)
		for fi in range(4):
			var ang := float(fi) * PI * 0.5
			EWDioramaTerrainBuilder.spawn_mesh(proc_model_root, fm, smat, Vector3(cos(ang) * 0.18, 0.23, sin(ang) * 0.18), Vector3(0.0, -ang + PI * 0.5, 0.0))
	else:
		var col := Color(0.22, 0.48, 0.84) if b.faction == EWTypes.Faction.HERO else (
			Color(0.76, 0.22, 0.28) if b.faction == EWTypes.Faction.ENEMY else Color(0.56, 0.62, 0.68)
		)
		var fmat := EWDioramaTerrainBuilder.make_cardstock_mat(col, col.darkened(0.28), 0.84, 0.0)
		var bh := world_h * 0.62
		EWDioramaTerrainBuilder.spawn_mesh(proc_model_root, EWDioramaTerrainBuilder.make_cyl(0.15, 0.26, bh, 6), fmat, Vector3(0.0, bh * 0.5, 0.0))
		var hm := SphereMesh.new()
		hm.radius = 0.16
		hm.height = 0.32
		hm.radial_segments = 10
		hm.rings = 6
		EWDioramaTerrainBuilder.spawn_mesh(proc_model_root, hm, fmat, Vector3(0.0, bh + 0.16, 0.0))


func sync_from_state(
	b: EWState.BodyEntity, state: EWState, frame: EWPresentationFrame,
	pack: EWVisualPack, fx: EWBoardFX, camera_yaw_rad: float
) -> void:
	_last_cam_yaw = camera_yaw_rad
	var cell := state.cell_at(b.pos)
	var desired := EWDioramaTerrainBuilder.coord_to_world(b.pos, EWDioramaTerrainBuilder.unit_stand_y(cell))

	if _last_grid_pos == Vector2i(-1, -1):
		_last_grid_pos = b.pos
		_target_world = desired
		position = desired
	elif _last_grid_pos != b.pos:
		# Fallback when a state change occurred without a timeline cue (e.g. Undo / Sandbox / unit test)
		var slid := cell.surface != null and (
			(cell.surface.substance == EWTypes.Substance.WATER and cell.surface.phase == -1)
			or (cell.surface.substance == EWTypes.Substance.OIL and cell.surface.phase == 0)
		)
		queue_motion_segment(_last_grid_pos, b.pos, position, desired, "SLIDE" if slid else "MOVE", 0.0)
	elif _active_seg.is_empty() and _motion_queue.is_empty():
		_target_world = desired

	var target_vk := visual_key
	if archetype == "BOSS_FURNACE":
		var is_vent := (state.round % 2) == 0
		if is_vent and pack != null and pack.get_unit_texture("enemy.boss_furnace_vent") != null:
			target_vk = "enemy.boss_furnace_vent"
		if boss_ring_node != null:
			boss_ring_node.visible = not is_vent
	if b.faction == EWTypes.Faction.HERO and b.acted_this_turn and not _last_acted and not is_ghost_preview:
		trigger_cast_pose(0.46)
	_last_acted = b.acted_this_turn
	var want_cast := _cast_pose_t > 0.0 and pack != null and pack.get_cast_texture(target_vk) != null
	if sprite_quad != null and pack != null and (_loaded_vk != target_vk or _loaded_back != _use_back or _loaded_cast != want_cast):
		var is_b := archetype == "BOSS_FURNACE"
		_apply_sprite_textures(
			pack, target_vk, _use_back,
			pack.get_world_height(target_vk, 1.72 if is_b else 1.00) * (1.18 if is_b else 1.22),
			want_cast
		)

	var is_sel := b.id == frame.selected_hero_id
	var is_act_e := b.id == frame.active_enemy_id
	_selected_lift = 0.032 if (is_sel and not is_ghost_preview and b.faction == EWTypes.Faction.HERO) else 0.0
	if ring_mesh != null:
		var show_ring := (is_sel or is_act_e) and not is_ghost_preview
		ring_mesh.visible = show_ring
		if show_ring:
			var r_mode := 2 if is_act_e else 1
			if r_mode != _cached_ring_mode:
				_cached_ring_mode = r_mode
				var rmat: ShaderMaterial = ring_mesh.material_override as ShaderMaterial
				rmat.set_shader_parameter("primary_color", Color(0.98, 0.22, 0.42, 0.95) if is_act_e else Color(1.0, 0.84, 0.28, 0.95))
				rmat.set_shader_parameter("accent_color", Color(1.0, 0.78, 0.84) if is_act_e else Color(1.0, 0.98, 0.78))

	if frozen_shell != null:
		frozen_shell.visible = b.frozen

	if sprite_mat != null:
		if state.ambient_temp != _cached_biome:
			_cached_biome = state.ambient_temp
			var btint := Color(1.0, 0.99, 0.95)
			var rim_c := Color(1.0, 0.92, 0.72)
			var sky_c := Color(0.50, 0.72, 1.0)
			if state.ambient_temp == EWTypes.AmbientTemp.ARID:
				btint = Color(1.04, 0.96, 0.88)
				rim_c = Color(1.0, 0.76, 0.44)
				sky_c = Color(0.56, 0.56, 0.86)
			elif state.ambient_temp == EWTypes.AmbientTemp.FROST:
				btint = Color(0.95, 0.98, 1.04)
				rim_c = Color(0.84, 0.96, 1.0)
				sky_c = Color(0.46, 0.78, 1.0)
			sprite_mat.set_shader_parameter("biome_tint", btint)
			sprite_mat.set_shader_parameter("rim_tint", rim_c)
			sprite_mat.set_shader_parameter("sky_fill_tint", sky_c)
		var flip_i := int(_flip_h)
		if flip_i != _cached_flip:
			_cached_flip = flip_i
			sprite_mat.set_shader_parameter("flip_h", _flip_h)
		if state.wind != _cached_wind:
			_cached_wind = state.wind
			sprite_mat.set_shader_parameter("wind_sway", Vector2(EWTypes.dir_vec(state.wind)))
		var eff_coat := EWState.get_effective_coating(b)
		var acted := b.faction == EWTypes.Faction.HERO and b.acted_this_turn
		var flags := (
			(1 if acted else 0)
			| (2 if eff_coat == EWTypes.Coating.WET else 0)
			| (4 if eff_coat == EWTypes.Coating.OILED else 0)
			| (8 if b.brittle_rounds > 0 else 0)
			| (16 if b.spark > 0 else 0)
			| (32 if b.burning_rounds > 0 else 0)
		)
		if flags != _cached_flags:
			_cached_flags = flags
			sprite_mat.set_shader_parameter("acted_dim", 1.0 if acted else 0.0)
			sprite_mat.set_shader_parameter("wet_amount", 1.0 if eff_coat == EWTypes.Coating.WET else 0.0)
			sprite_mat.set_shader_parameter("oiled_amount", 1.0 if eff_coat == EWTypes.Coating.OILED else 0.0)
			sprite_mat.set_shader_parameter("brittle_amount", 1.0 if b.brittle_rounds > 0 else 0.0)
			sprite_mat.set_shader_parameter("spark_amount", 1.0 if b.spark > 0 else 0.0)
			sprite_mat.set_shader_parameter("burn_amount", 1.0 if b.burning_rounds > 0 else 0.0)
		if b.blight != _cached_blight:
			_cached_blight = b.blight
			sprite_mat.set_shader_parameter("blight_amount", clampf(float(b.blight) * 0.6, 0.0, 1.0))
		var flash_a := fx.get_flash_alpha(b.id) if fx != null else 0.0
		if flash_a > 0.35 and _last_flash_peak <= 0.35:
			_squash_spring.kick(-0.11)
		_last_flash_peak = flash_a
		if absf(flash_a - _cached_flash) > 0.005:
			_cached_flash = flash_a
			sprite_mat.set_shader_parameter("flash_amount", flash_a)

	if sprite_quad != null:
		sprite_quad.rotation = Vector3(-0.20, camera_yaw_rad, 0.0)


func _update_facing(delta_grid: Vector2i) -> void:
	if delta_grid == Vector2i.ZERO:
		return
	var is_hero := faction == EWTypes.Faction.HERO
	if delta_grid.y < 0 and abs(delta_grid.y) >= abs(delta_grid.x):
		_use_back = true
	elif delta_grid.y > 0:
		_use_back = false
	if delta_grid.x != 0:
		_flip_h = (delta_grid.x < 0) if is_hero else (delta_grid.x > 0)


func _tick_recoil_queue(dt: float) -> void:
	for i in range(_recoil_queue.size() - 1, -1, -1):
		var rq := _recoil_queue[i]
		var dly := float(rq["delay"]) - dt
		if dly > 0.0:
			rq["delay"] = dly
			continue
		_squash_spring.kick(float(rq["squash"]))
		_lean_spring.kick(float(rq["lean"]))
		_recoil_queue.remove_at(i)


func _tick_motion_queue(dt: float, delay_dt: float) -> void:
	_lean_target = 0.0
	if _active_seg.is_empty() and not _motion_queue.is_empty():
		var nxt := _motion_queue[0]
		var dly := float(nxt["delay"])
		if dly > 0.0:
			nxt["delay"] = maxf(0.0, dly - delay_dt)
			return
		_active_seg = nxt
		_motion_queue.remove_at(0)

	if _active_seg.is_empty():
		position = EWMotion.damp_v3(position, _target_world, 18.0, dt)
		return

	var kind := String(_active_seg["kind"])
	var fw: Vector3 = _active_seg["from_w"] as Vector3
	var tw: Vector3 = _active_seg["to_w"] as Vector3
	var dir_w := tw - fw
	var lean_s := _project_lean_sign(dir_w)

	if not bool(_active_seg["started"]):
		_active_seg["started"] = true
		match kind:
			"MOVE":
				_squash_spring.kick(0.085)
			"STEP_MOVE":
				_squash_spring.kick(0.055)
			"MAGNET_SNAP":
				_squash_spring.kick(-0.075)
				_lean_spring.kick(-lean_s * 0.13)
			"PUSH":
				_squash_spring.kick(-0.095)
				_lean_spring.kick(-lean_s * 0.19)
			"SLIDE":
				_lean_spring.kick(lean_s * 0.12)
			"COLLISION":
				_squash_spring.kick(-0.145)
				_lean_spring.kick(-lean_s * 0.18)

	var elapsed := float(_active_seg["elapsed"]) + dt
	var dur := maxf(0.05, float(_active_seg["dur"]))
	var u := clampf(elapsed / dur, 0.0, 1.0)
	_active_seg["elapsed"] = elapsed

	match kind:
		"SLIDE":
			var s := EWMotion.slide_curve(u)
			var p := fw.lerp(tw, s)
			p.y += sin(u * PI) * float(_active_seg["arc"])
			position = p
			_lean_target = lean_s * 0.16 * (1.0 - u)
		"PUSH":
			var s := EWMotion.push_curve(u)
			var p := fw.lerp(tw, s)
			p.y += EWMotion.hop_arc(u, 0.32) * float(_active_seg["arc"])
			position = p
			_lean_target = -lean_s * 0.20 * (1.0 - u * 0.7)
		"MAGNET_SNAP":
			var s := EWMotion.magnet_curve(u)
			var p := fw.lerp(tw, s)
			if u > 0.18:
				var su := (u - 0.18) / 0.82
				p.y += EWMotion.hop_arc(su, 0.35) * float(_active_seg["arc"])
			position = p
			_lean_target = (-lean_s * 0.14) if u < 0.18 else (lean_s * 0.22 * (1.0 - u))
		"DROP_SLAM":
			position = EWMotion.drop_trajectory(u, fw, tw)
			_lean_target = lean_s * 0.18 * (1.0 - u * 0.5)
		"COLLISION":
			var bump := sin(u * PI)
			var bump_dir := Vector3(dir_w.x, 0.0, dir_w.z).normalized() if dir_w.length_squared() > 0.001 else Vector3.RIGHT
			position = fw + bump_dir * (0.24 * bump) + Vector3(0.0, bump * 0.04, 0.0)
			_lean_target = -lean_s * 0.22 * bump
		_:
			var s := EWMotion.ease_out_cubic(u)
			var p := fw.lerp(tw, s)
			p.y += EWMotion.hop_arc(u, 0.40) * float(_active_seg["arc"])
			position = p
			_lean_target = lean_s * 0.13 * sin(u * PI)

	if u >= 1.0:
		if kind == "COLLISION":
			position = fw
			_squash_spring.kick(-0.155)
		else:
			position = tw
			var land_kick := -0.125
			if kind == "DROP_SLAM":
				land_kick = -0.225
			elif kind == "MAGNET_SNAP":
				land_kick = -0.185
			elif kind == "PUSH":
				land_kick = -0.165
			elif kind == "SLIDE":
				land_kick = -0.065
			elif kind == "STEP_MOVE" and not _motion_queue.is_empty():
				land_kick = -0.070
			_squash_spring.kick(land_kick)
		_active_seg.clear()


func _tick_death(dt: float, delay_dt: float) -> void:
	if _death_state.is_empty():
		death_finished = true
		return
	# Wait for any final knockback/push segment before triggering fatal fall/shatter!
	if not _active_seg.is_empty() or not _motion_queue.is_empty():
		return
	var dly := float(_death_state["delay"])
	if dly > 0.0:
		_death_state["delay"] = maxf(0.0, dly - delay_dt)
		return
	var is_pit := bool(_death_state["is_pit"])
	if not bool(_death_state["started"]):
		_death_state["started"] = true
		_death_state["start_pos"] = position
		if ring_mesh != null:
			ring_mesh.visible = false
		if shadow_proxy != null:
			shadow_proxy.visible = false
		if contact_shadow_mesh != null:
			contact_shadow_mesh.visible = false
		if is_pit:
			_squash_spring.kick(0.12)
		else:
			_squash_spring.kick(-0.18)
			_lean_spring.kick(-0.19)
			if sprite_mat != null:
				sprite_mat.set_shader_parameter("flash_amount", 1.0)
				_cached_flash = 1.0

	var elapsed := float(_death_state["elapsed"]) + dt
	var dur := maxf(0.08, float(_death_state["dur"]))
	var u := clampf(elapsed / dur, 0.0, 1.0)
	_death_state["elapsed"] = elapsed
	var sp: Vector3 = _death_state["start_pos"] as Vector3

	if is_pit:
		var drop_k := EWMotion.ease_in_cubic(u)
		position = sp + Vector3(0.0, -2.4 * drop_k, 0.0)
		if visual_pivot != null:
			visual_pivot.rotation.y += dt * 11.5
			var sc := lerpf(1.0, 0.14, drop_k)
			visual_pivot.scale = Vector3(sc, sc * (1.0 + 0.25 * u), sc)
		_set_ghost_alpha(1.0 - EWMotion.ease_in_cubic(u))
	else:
		if sprite_mat != null:
			var sc := lerpf(1.0, 1.18, EWMotion.ease_out_cubic(u))
			if visual_pivot != null:
				visual_pivot.scale = Vector3(sc, lerpf(1.0, 0.84, u), sc)
			_set_ghost_alpha(1.0 - EWMotion.ease_out_cubic(u))
		elif visual_pivot != null:
			# 3D procedural props (ICE_BLOCK / CONDUIT / SPIKE): crisp shatter pop -> rapid implosion
			var ps := lerpf(1.0, 1.16, u / 0.24) if u < 0.24 else lerpf(1.16, 0.04, EWMotion.ease_in_cubic((u - 0.24) / 0.76))
			visual_pivot.scale = Vector3(ps, ps, ps)

	if u >= 1.0:
		death_finished = true


func _set_ghost_alpha(alpha_val: float) -> void:
	if sprite_mat != null and absf(alpha_val - _cached_ghost_a) > 0.01:
		_cached_ghost_a = alpha_val
		sprite_mat.set_shader_parameter("ghost_alpha", clampf(alpha_val, 0.0, 1.0))


func tick_motion(delta: float, anim_time: float, delay_delta: float = -1.0) -> void:
	var dt := clampf(delta, 0.0, 0.08)
	var d_dt := dt if delay_delta < 0.0 else clampf(delay_delta, 0.0, 0.08)
	_spin_time += dt
	_tick_recoil_queue(d_dt)
	_tick_motion_queue(dt, d_dt)

	if is_dying:
		_tick_death(dt, d_dt)
		if bool(_death_state.get("started", false)):
			return

	if _cast_pose_t > 0.0:
		_cast_pose_t = maxf(0.0, _cast_pose_t - dt)

	var sq := clampf(_squash_spring.step(dt, 0.0), -0.26, 0.28)
	var lean_v := clampf(_lean_spring.step(dt, _lean_target), -0.32, 0.32)
	var lift_y := _lift_spring.step(dt, _selected_lift)

	if visual_pivot != null:
		var breath := sin(anim_time * 2.25 + float(body_id.hash() % 17)) * 0.012
		var sy := clampf(1.0 + sq + breath, 0.74, 1.30)
		var sxz := clampf(1.0 / sqrt(maxf(0.65, 1.0 + sq)), 0.78, 1.24)
		visual_pivot.scale = Vector3(sxz, sy, sxz)
		visual_pivot.position.y = 0.012 + maxf(0.0, lift_y)

	if sprite_mat != null and absf(lean_v - _cached_lean) > 0.002:
		_cached_lean = lean_v
		sprite_mat.set_shader_parameter("lean_x", lean_v)

	if conduit_core_node != null:
		conduit_core_node.rotation.y = _spin_time * 0.85
		conduit_core_node.position.y = 0.78 + sin(_spin_time * 2.6) * 0.05
	if conduit_rings_node != null:
		conduit_rings_node.rotation.y = -_spin_time * 0.55
		conduit_rings_node.rotation.x = sin(_spin_time * 0.9) * 0.14
	if boss_ring_node != null and boss_ring_node.visible:
		boss_ring_node.rotation.y = _spin_time * 1.15
