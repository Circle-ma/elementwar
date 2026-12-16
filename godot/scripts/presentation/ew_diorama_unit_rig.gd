class_name EWDioramaUnitRig
extends Node3D

## ELEMENT WARS v5 - Next-Gen 2.5D Depth-Relieved Figurine & Sculptural 3D Prop Wrapper
## Supports 2K AI figurines with depth-map 2.5D parallax occlusion relief, smooth anti-aliased alpha,
## grounded dark contact-shadow discs on velvet brass plinths, SHADOWS_ONLY directional cast proxies,
## and multi-part museum-grade sculptural 3D fallbacks when prop textures are absent.

const SHADER_UNIT := preload("res://shaders/papercraft_unit_3d.gdshader")

static var _contact_shadow_tex: GradientTexture2D = null

var body_id: String = ""
var visual_key: String = ""
var archetype: String = ""
var faction: int = EWTypes.Faction.ENEMY
var is_ghost_preview: bool = false

var plinth_mesh: MeshInstance3D = null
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

var _target_world: Vector3 = Vector3.ZERO
var _from_world: Vector3 = Vector3.ZERO
var _move_t: float = 1.0
var _move_dur: float = 0.22
var _move_arc: float = 0.30
var _squash_t: float = 0.0
var _use_back: bool = false
var _flip_h: bool = false
var _loaded_vk: String = ""
var _loaded_back: bool = false
var _last_grid_pos: Vector2i = Vector2i(-1, -1)
var _spin_time: float = 0.0


static func _get_contact_shadow_texture() -> GradientTexture2D:
	if _contact_shadow_tex != null:
		return _contact_shadow_tex
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.42, 0.78, 1.0])
	grad.colors = PackedColorArray([
		Color(0.03, 0.03, 0.06, 0.76), Color(0.04, 0.04, 0.07, 0.48),
		Color(0.05, 0.05, 0.08, 0.14), Color(0.05, 0.05, 0.08, 0.0),
	])
	var gt := GradientTexture2D.new()
	gt.width = 96; gt.height = 96
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(0.5, 0.02)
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
	var show_base := not is_ghost_preview

	# 1. Luxury 2-Tiered Brushed Champagne-Brass Plinth + Recessed Velvet Cushion
	var mt_tex: Texture2D = pack.get_texture("mat.metal_brass") if pack != null else null
	var mt_nrm: Texture2D = pack.get_normal_texture("mat.metal_brass") if pack != null else null
	var pmat := EWDioramaTerrainBuilder.make_cardstock_mat(
		Color(0.88, 0.73, 0.40), Color(0.58, 0.44, 0.20), 0.22, 0.88, mt_tex, mt_nrm,
		{"tex_scale": 1.1, "rough_tex": EWDioramaTerrainBuilder.get_optional_roughness(pack, "mat.metal_brass")}
	)
	plinth_mesh = EWDioramaTerrainBuilder.spawn_mesh(
		self, EWDioramaTerrainBuilder.make_cyl(plinth_r * 0.96, plinth_r * 1.10, 0.068, 20), pmat, Vector3(0.0, 0.034, 0.0)
	)
	plinth_mesh.visible = show_base

	var lip := EWDioramaTerrainBuilder.spawn_mesh(
		self, EWDioramaTerrainBuilder.make_torus(plinth_r * 0.86, plinth_r * 0.97, 24, 8),
		pmat, Vector3(0.0, 0.068, 0.0), Vector3.ZERO, true, Vector3(1.0, 0.48, 1.0)
	)
	lip.visible = show_base

	var pad_col := Color(0.14, 0.25, 0.42) if faction == EWTypes.Faction.HERO else (
		Color(0.38, 0.13, 0.19) if faction == EWTypes.Faction.ENEMY else Color(0.26, 0.24, 0.21)
	)
	var vel_tex: Texture2D = pack.get_texture("mat.velvet_cloth") if pack != null else null
	var vel_nrm: Texture2D = pack.get_normal_texture("mat.velvet_cloth") if pack != null else null
	var pad_opts := {"tex_scale": 1.8, "tex_blend": 0.55} if vel_tex != null else {}
	var pad_mat := EWDioramaTerrainBuilder.make_cardstock_mat(pad_col, pad_col.darkened(0.30), 0.92, 0.0, vel_tex, vel_nrm, pad_opts)
	var pad := EWDioramaTerrainBuilder.spawn_mesh(
		self, EWDioramaTerrainBuilder.make_cyl(plinth_r * 0.86, plinth_r * 0.88, 0.016, 20), pad_mat, Vector3(0.0, 0.070, 0.0), Vector3.ZERO, true
	)
	pad.visible = show_base

	# 1b. Grounded Dark Contact Shadow Disc
	var csm := PlaneMesh.new()
	csm.size = Vector2(plinth_r * 1.54, plinth_r * 1.54)
	var cs_mat := StandardMaterial3D.new()
	cs_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cs_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cs_mat.albedo_texture = _get_contact_shadow_texture()
	cs_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.92)
	cs_mat.render_priority = -1
	contact_shadow_mesh = EWDioramaTerrainBuilder.spawn_mesh(self, csm, cs_mat, Vector3(0.0, 0.081, 0.0), Vector3.ZERO, true)
	contact_shadow_mesh.visible = show_base

	# Selection / Active Faction Halo Ring
	var rmat := EWDioramaTerrainBuilder.make_element_mat(8, Color(1.0, 0.86, 0.30, 0.92), Color(1.0, 0.98, 0.80, 1.0), 1.75)
	ring_mesh = EWDioramaTerrainBuilder.spawn_mesh(
		self, EWDioramaTerrainBuilder.make_torus(plinth_r * 1.05, plinth_r * 1.24, 28, 10), rmat, Vector3(0.0, 0.062, 0.0), Vector3.ZERO, true
	)
	ring_mesh.visible = false

	# 2. Hidden SHADOWS_ONLY 3D Capsule Proxy
	var world_h := pack.get_world_height(visual_key, 1.85 if is_boss else 1.02) * (1.28 if is_boss else 1.40) if pack != null else 1.35
	var cap := CapsuleMesh.new()
	cap.radius = 0.30 if is_boss else 0.20
	cap.height = maxf(0.55, world_h * 0.84)
	shadow_proxy = EWDioramaTerrainBuilder.spawn_mesh(self, cap, null, Vector3(0.0, 0.07 + cap.height * 0.46, 0.0))
	shadow_proxy.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if is_ghost_preview else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	)

	# 3. Animated Visual Pivot
	visual_pivot = Node3D.new()
	visual_pivot.position = Vector3(0.0, 0.072, 0.0)
	add_child(visual_pivot)

	if pack != null and pack.get_unit_texture(visual_key) != null:
		_build_figurine_quad(pack, world_h)
	else:
		proc_model_root = Node3D.new()
		visual_pivot.add_child(proc_model_root)
		_build_procedural_3d_model(b, world_h)

	# 4. Translucent 3D Faceted Origami Ice Shell when FROZEN
	var fmat := EWDioramaTerrainBuilder.make_element_mat(1, Color(0.28, 0.90, 1.0, 0.54), Color(0.95, 1.0, 1.0, 1.0), 1.35)
	frozen_shell = EWDioramaTerrainBuilder.spawn_mesh(
		visual_pivot, EWDioramaTerrainBuilder.make_cyl(0.42 if is_boss else 0.22, 0.56 if is_boss else 0.36, world_h * 1.05, 6),
		fmat, Vector3(0.0, world_h * 0.50, 0.0), Vector3.ZERO, true
	)
	frozen_shell.visible = false

	# 5. Boss Phase Magnetic Rings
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


func _apply_sprite_textures(pack: EWVisualPack, vk: String, back: bool, world_h: float) -> void:
	if sprite_quad == null or sprite_mat == null or pack == null:
		return
	var tex := pack.get_unit_texture(vk, back)
	if tex == null:
		return
	_loaded_vk = vk
	_loaded_back = back
	var aspect := maxf(1.0, float(tex.get_width())) / maxf(1.0, float(tex.get_height()))
	sprite_quad.mesh = EWDioramaTerrainBuilder.make_quad(Vector2(world_h * aspect, world_h))
	sprite_quad.position = Vector3(0.0, world_h * 0.49, 0.0)
	sprite_mat.set_shader_parameter("albedo_tex", tex)
	var ntex := pack.get_normal_texture(vk, back)
	sprite_mat.set_shader_parameter("use_normal_map", ntex != null)
	if ntex != null:
		sprite_mat.set_shader_parameter("normal_tex", ntex)
	var etex := pack.get_emission_texture(vk, back)
	if etex != null:
		sprite_mat.set_shader_parameter("emission_tex", etex)
	var dtex := pack.get_depth_texture(vk, back)
	sprite_mat.set_shader_parameter("use_depth_map", dtex != null)
	if dtex != null:
		sprite_mat.set_shader_parameter("depth_tex", dtex)


func _build_procedural_3d_model(b: EWState.BodyEntity, world_h: float) -> void:
	var gmat := EWDioramaTerrainBuilder.make_cardstock_mat(Color(0.88, 0.72, 0.36), Color(0.56, 0.42, 0.18), 0.22, 0.88)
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
		om.radius = 0.09; om.height = 0.18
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
		var smat := EWDioramaTerrainBuilder.make_cardstock_mat(Color(0.28, 0.34, 0.44), Color(0.15, 0.19, 0.26), 0.28, 0.84)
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
		hm.radius = 0.16; hm.height = 0.32; hm.radial_segments = 10; hm.rings = 6
		EWDioramaTerrainBuilder.spawn_mesh(proc_model_root, hm, fmat, Vector3(0.0, bh + 0.16, 0.0))


func sync_from_state(
	b: EWState.BodyEntity, state: EWState, frame: EWPresentationFrame,
	pack: EWVisualPack, fx: EWBoardFX, camera_yaw_rad: float
) -> void:
	var cell := state.cell_at(b.pos)
	var desired := EWDioramaTerrainBuilder.coord_to_world(b.pos, EWDioramaTerrainBuilder.unit_stand_y(cell))

	if _last_grid_pos == Vector2i(-1, -1):
		_last_grid_pos = b.pos; _target_world = desired; _from_world = desired; position = desired; _move_t = 1.0
	elif _last_grid_pos != b.pos:
		_update_facing(b.pos - _last_grid_pos)
		_from_world = position; _target_world = desired; _move_t = 0.0
		var slid := cell.surface != null and (
			(cell.surface.substance == EWTypes.Substance.WATER and cell.surface.phase == -1)
			or (cell.surface.substance == EWTypes.Substance.OIL and cell.surface.phase == 0)
		)
		_move_arc = 0.08 if slid else 0.30
		_move_dur = 0.19 if slid else 0.23
		_last_grid_pos = b.pos
	else:
		_target_world = desired

	var target_vk := visual_key
	if archetype == "BOSS_FURNACE":
		var is_vent := (state.round % 2) == 0
		if is_vent and pack != null and pack.get_unit_texture("enemy.boss_furnace_vent") != null:
			target_vk = "enemy.boss_furnace_vent"
		if boss_ring_node != null:
			boss_ring_node.visible = not is_vent
	if sprite_quad != null and pack != null and (_loaded_vk != target_vk or _loaded_back != _use_back):
		var is_b := archetype == "BOSS_FURNACE"
		_apply_sprite_textures(pack, target_vk, _use_back, pack.get_world_height(target_vk, 1.85 if is_b else 1.02) * (1.28 if is_b else 1.40))

	var is_sel := b.id == frame.selected_hero_id
	var is_act_e := b.id == frame.active_enemy_id
	if ring_mesh != null:
		ring_mesh.visible = (is_sel or is_act_e) and not is_ghost_preview
		if ring_mesh.visible:
			var rmat: ShaderMaterial = ring_mesh.material_override as ShaderMaterial
			rmat.set_shader_parameter("primary_color", Color(0.98, 0.22, 0.42, 0.95) if is_act_e else Color(1.0, 0.84, 0.28, 0.95))
			rmat.set_shader_parameter("accent_color", Color(1.0, 0.78, 0.84) if is_act_e else Color(1.0, 0.98, 0.78))

	if frozen_shell != null:
		frozen_shell.visible = b.frozen

	if sprite_mat != null:
		var btint := Color(1.0, 0.99, 0.95); var rim_c := Color(1.0, 0.92, 0.72); var sky_c := Color(0.50, 0.72, 1.0)
		if state.ambient_temp == EWTypes.AmbientTemp.ARID:
			btint = Color(1.05, 0.96, 0.87); rim_c = Color(1.0, 0.76, 0.44); sky_c = Color(0.60, 0.56, 0.82)
		elif state.ambient_temp == EWTypes.AmbientTemp.FROST:
			btint = Color(0.94, 0.98, 1.06); rim_c = Color(0.84, 0.96, 1.0); sky_c = Color(0.46, 0.78, 1.0)
		var eff_coat := EWState.get_effective_coating(b)
		var flash_a := fx.get_flash_alpha(b.id) if fx != null else 0.0
		if flash_a > 0.01:
			_squash_t = maxf(_squash_t, flash_a)
		sprite_mat.set_shader_parameter("biome_tint", btint)
		sprite_mat.set_shader_parameter("rim_tint", rim_c)
		sprite_mat.set_shader_parameter("sky_fill_tint", sky_c)
		sprite_mat.set_shader_parameter("flip_h", _flip_h)
		sprite_mat.set_shader_parameter("wind_sway", Vector2(EWTypes.dir_vec(state.wind)))
		sprite_mat.set_shader_parameter("acted_dim", 1.0 if (b.faction == EWTypes.Faction.HERO and b.acted_this_turn) else 0.0)
		sprite_mat.set_shader_parameter("ghost_alpha", 0.56 if is_ghost_preview else 1.0)
		sprite_mat.set_shader_parameter("wet_amount", 1.0 if eff_coat == EWTypes.Coating.WET else 0.0)
		sprite_mat.set_shader_parameter("oiled_amount", 1.0 if eff_coat == EWTypes.Coating.OILED else 0.0)
		sprite_mat.set_shader_parameter("brittle_amount", 1.0 if b.brittle_rounds > 0 else 0.0)
		sprite_mat.set_shader_parameter("spark_amount", 1.0 if b.spark > 0 else 0.0)
		sprite_mat.set_shader_parameter("blight_amount", clampf(float(b.blight) * 0.6, 0.0, 1.0))
		sprite_mat.set_shader_parameter("burn_amount", 1.0 if b.burning_rounds > 0 else 0.0)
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


func tick_motion(delta: float, anim_time: float) -> void:
	_spin_time += delta
	if _move_t < 1.0:
		_move_t = minf(1.0, _move_t + delta / maxf(0.06, _move_dur))
		var p := _from_world.lerp(_target_world, 1.0 - pow(1.0 - _move_t, 3.0))
		p.y += sin(_move_t * PI) * _move_arc
		position = p
		if _move_t >= 1.0:
			_squash_t = maxf(_squash_t, 0.45)
	else:
		position = position.lerp(_target_world, clampf(delta * 16.0, 0.0, 1.0))

	if _squash_t > 0.0:
		_squash_t = maxf(0.0, _squash_t - delta * 4.5)
	if visual_pivot != null:
		var sq := sin(_squash_t * PI) * 0.14
		var breath := sin(anim_time * 2.4 + float(body_id.hash() % 17)) * 0.014
		visual_pivot.scale = Vector3(1.0 + sq * 0.65, 1.0 - sq + breath, 1.0 + sq * 0.65)
	if conduit_core_node != null:
		conduit_core_node.rotation.y = _spin_time * 0.85
		conduit_core_node.position.y = 0.78 + sin(_spin_time * 2.6) * 0.05
	if conduit_rings_node != null:
		conduit_rings_node.rotation.y = -_spin_time * 0.55
		conduit_rings_node.rotation.x = sin(_spin_time * 0.9) * 0.14
	if boss_ring_node != null and boss_ring_node.visible:
		boss_ring_node.rotation.y = _spin_time * 1.15
