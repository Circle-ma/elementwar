class_name EWDioramaUnitRig
extends Node3D

## ELEMENT WARS v5 - 3D Papercraft Figurine Unit Wrapper
## Mounts a pre-rendered 3D papercraft figurine (zero white border, normal-mapped local relighting)
## or procedural 3D origami prop onto a real 3D octagonal champagne-brass plinth with SHADOWS_ONLY proxy.
## Designed for seamless future 1-node swap to true .glb origami meshes without refactoring.

const SHADER_UNIT := preload("res://shaders/papercraft_unit_3d.gdshader")
const SHADER_CARDSTOCK := preload("res://shaders/paper_cardstock_3d.gdshader")
const SHADER_ELEMENT := preload("res://shaders/paper_element_3d.gdshader")

var body_id: String = ""
var visual_key: String = ""
var archetype: String = ""
var faction: int = EWTypes.Faction.ENEMY
var is_ghost_preview: bool = false

var plinth_mesh: MeshInstance3D = null
var ring_mesh: MeshInstance3D = null
var shadow_proxy: MeshInstance3D = null
var visual_pivot: Node3D = null
var sprite_quad: MeshInstance3D = null
var sprite_mat: ShaderMaterial = null
var proc_model_root: Node3D = null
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


func setup(b: EWState.BodyEntity, pack: EWVisualPack, ghost: bool = false) -> void:
	body_id = b.id
	archetype = b.archetype
	faction = b.faction
	is_ghost_preview = ghost
	visual_key = EWVisualPack.get_body_visual_key(b)
	_build_rig(b, pack)


func _build_rig(b: EWState.BodyEntity, pack: EWVisualPack) -> void:
	var is_boss := archetype == "BOSS_FURNACE"
	var plinth_r := 0.46 if is_boss else (0.34 if faction != EWTypes.Faction.PROP else 0.30)

	# 1. Luxury 2-Tiered Brushed Champagne-Brass Plinth + Recessed Velvet Cushion
	plinth_mesh = MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = plinth_r * 0.98
	pm.bottom_radius = plinth_r * 1.09
	pm.height = 0.070
	pm.radial_segments = 16
	plinth_mesh.mesh = pm
	var pmat := ShaderMaterial.new()
	pmat.shader = SHADER_CARDSTOCK
	pmat.set_shader_parameter("base_color", Color(0.88, 0.74, 0.42))
	pmat.set_shader_parameter("edge_color", Color(0.64, 0.50, 0.24))
	pmat.set_shader_parameter("roughness_val", 0.22)
	pmat.set_shader_parameter("metallic_val", 0.86)
	plinth_mesh.material_override = pmat
	plinth_mesh.position = Vector3(0.0, 0.035, 0.0)
	plinth_mesh.visible = not is_ghost_preview
	add_child(plinth_mesh)

	var pad := MeshInstance3D.new()
	var pad_m := CylinderMesh.new()
	pad_m.top_radius = plinth_r * 0.82
	pad_m.bottom_radius = plinth_r * 0.85
	pad_m.height = 0.016
	pad_m.radial_segments = 16
	pad.mesh = pad_m
	var pad_mat := ShaderMaterial.new()
	pad_mat.shader = SHADER_CARDSTOCK
	var pad_col := Color(0.18, 0.30, 0.46) if faction == EWTypes.Faction.HERO else (
		Color(0.42, 0.16, 0.22) if faction == EWTypes.Faction.ENEMY else Color(0.32, 0.30, 0.26)
	)
	pad_mat.set_shader_parameter("base_color", pad_col)
	pad_mat.set_shader_parameter("edge_color", pad_col.darkened(0.25))
	pad_mat.set_shader_parameter("roughness_val", 0.92)
	pad.material_override = pad_mat
	pad.position = Vector3(0.0, 0.072, 0.0)
	pad.visible = not is_ghost_preview
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pad)

	# Selection / Active Faction Halo Ring around plinth
	ring_mesh = MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = plinth_r * 1.04
	rm.outer_radius = plinth_r * 1.24
	rm.rings = 24
	rm.ring_segments = 10
	ring_mesh.mesh = rm
	var rmat := ShaderMaterial.new()
	rmat.shader = SHADER_ELEMENT
	rmat.set_shader_parameter("mode", 6)
	rmat.set_shader_parameter("primary_color", Color(1.0, 0.86, 0.32, 0.92))
	rmat.set_shader_parameter("accent_color", Color(1.0, 0.98, 0.78, 1.0))
	rmat.set_shader_parameter("emission_strength", 2.2)
	ring_mesh.material_override = rmat
	ring_mesh.position = Vector3(0.0, 0.06, 0.0)
	ring_mesh.visible = false
	ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring_mesh)

	# 2. Hidden SHADOWS_ONLY 3D Capsule Proxy (crisp directional shadow on cardstock, ZERO shadow acne!)
	var world_h := pack.get_world_height(visual_key, 1.85 if is_boss else 1.02) * (1.28 if is_boss else 1.40)
	shadow_proxy = MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.28 if is_boss else 0.19
	cap.height = maxf(0.55, world_h * 0.82)
	shadow_proxy.mesh = cap
	shadow_proxy.position = Vector3(0.0, 0.07 + cap.height * 0.46, 0.0)
	shadow_proxy.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if is_ghost_preview
		else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	)
	add_child(shadow_proxy)

	# 3. Animated Visual Pivot (handles arc hop, lean, hit squash/stretch, breath!)
	visual_pivot = Node3D.new()
	visual_pivot.position = Vector3(0.0, 0.068, 0.0)
	add_child(visual_pivot)

	# Pure Procedural 3D Props (CONDUIT, ICE_BLOCK, IRON_SPIKE) or AI Papercraft Figurine
	if archetype in ["CONDUIT", "ICE_BLOCK", "IRON_SPIKE"] or pack.get_unit_texture(visual_key) == null:
		proc_model_root = Node3D.new()
		visual_pivot.add_child(proc_model_root)
		_build_procedural_3d_model(b, world_h)
	else:
		_build_figurine_quad(pack, world_h)

	# 4. Translucent 3D Faceted Origami Ice Shell when FROZEN
	frozen_shell = MeshInstance3D.new()
	var fmesh := CylinderMesh.new()
	fmesh.top_radius = 0.22 if not is_boss else 0.42
	fmesh.bottom_radius = 0.36 if not is_boss else 0.56
	fmesh.height = world_h * 1.05
	fmesh.radial_segments = 6
	frozen_shell.mesh = fmesh
	var fmat := ShaderMaterial.new()
	fmat.shader = SHADER_ELEMENT
	fmat.set_shader_parameter("mode", 1)
	fmat.set_shader_parameter("primary_color", Color(0.28, 0.90, 1.0, 0.56))
	fmat.set_shader_parameter("accent_color", Color(0.95, 1.0, 1.0, 1.0))
	fmat.set_shader_parameter("emission_strength", 1.5)
	frozen_shell.material_override = fmat
	frozen_shell.position = Vector3(0.0, world_h * 0.50, 0.0)
	frozen_shell.visible = false
	frozen_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual_pivot.add_child(frozen_shell)

	# 5. Boss Phase Magnetic Rings (orbiting glowing sky-cyan rings during odd rounds!)
	if is_boss:
		boss_ring_node = Node3D.new()
		boss_ring_node.position = Vector3(0.0, world_h * 0.52, 0.0)
		for ri in range(2):
			var br := MeshInstance3D.new()
			var btm := TorusMesh.new()
			btm.inner_radius = 0.58 + float(ri) * 0.14
			btm.outer_radius = 0.63 + float(ri) * 0.14
			btm.rings = 28
			br.mesh = btm
			var brm := ShaderMaterial.new()
			brm.shader = SHADER_ELEMENT
			brm.set_shader_parameter("mode", 6)
			brm.set_shader_parameter("primary_color", Color(0.28, 0.88, 1.0, 0.82))
			brm.set_shader_parameter("accent_color", Color(0.88, 0.99, 1.0, 1.0))
			brm.set_shader_parameter("emission_strength", 2.4)
			br.material_override = brm
			br.rotation = Vector3(0.32 if ri == 0 else -0.28, 0.0, 0.25 if ri == 0 else -0.35)
			br.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			boss_ring_node.add_child(br)
		visual_pivot.add_child(boss_ring_node)


func _build_figurine_quad(pack: EWVisualPack, world_h: float) -> void:
	sprite_quad = MeshInstance3D.new()
	sprite_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite_mat = ShaderMaterial.new()
	sprite_mat.shader = SHADER_UNIT
	sprite_quad.material_override = sprite_mat
	visual_pivot.add_child(sprite_quad)
	_apply_sprite_textures(pack, visual_key, false, world_h)


func _apply_sprite_textures(pack: EWVisualPack, vk: String, back: bool, world_h: float) -> void:
	if sprite_quad == null or sprite_mat == null:
		return
	var tex := pack.get_unit_texture(vk, back)
	if tex == null:
		return
	_loaded_vk = vk
	_loaded_back = back
	var tw := maxf(1.0, float(tex.get_width()))
	var th := maxf(1.0, float(tex.get_height()))
	var aspect := tw / th
	var qm := QuadMesh.new()
	qm.size = Vector2(world_h * aspect, world_h)
	sprite_quad.mesh = qm
	# Anchor feet cleanly onto plinth top (y = 0 in visual_pivot)
	sprite_quad.position = Vector3(0.0, world_h * 0.49, 0.0)
	sprite_mat.set_shader_parameter("albedo_tex", tex)
	var ntex := pack.get_normal_texture(vk, back)
	sprite_mat.set_shader_parameter("use_normal_map", ntex != null)
	if ntex != null:
		sprite_mat.set_shader_parameter("normal_tex", ntex)
	var etex := pack.get_emission_texture(vk, back)
	if etex != null:
		sprite_mat.set_shader_parameter("emission_tex", etex)


func _build_procedural_3d_model(b: EWState.BodyEntity, world_h: float) -> void:
	if archetype == "CONDUIT":
		# Spinning glowing aqua origami crystal obelisk encircled by golden astrolabe rings!
		var cmat := ShaderMaterial.new()
		cmat.shader = SHADER_ELEMENT
		cmat.set_shader_parameter("mode", 1)
		cmat.set_shader_parameter("primary_color", Color(0.06, 0.68, 0.84, 0.94))
		cmat.set_shader_parameter("accent_color", Color(0.76, 0.98, 1.0))
		cmat.set_shader_parameter("emission_strength", 0.72)
		var ob := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.25
		cm.height = 1.18
		cm.radial_segments = 6
		ob.mesh = cm
		ob.material_override = cmat
		ob.position = Vector3(0.0, 0.64, 0.0)
		proc_model_root.add_child(ob)
		var gmat := ShaderMaterial.new()
		gmat.shader = SHADER_CARDSTOCK
		gmat.set_shader_parameter("base_color", Color(0.84, 0.68, 0.34))
		gmat.set_shader_parameter("edge_color", Color(0.58, 0.44, 0.20))
		gmat.set_shader_parameter("roughness_val", 0.26)
		gmat.set_shader_parameter("metallic_val", 0.80)
		for ri in range(2):
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.34 + float(ri) * 0.09
			tm.outer_radius = 0.38 + float(ri) * 0.09
			tm.rings = 24
			ring.mesh = tm
			ring.material_override = gmat
			ring.position = Vector3(0.0, 0.68, 0.0)
			ring.rotation = Vector3(0.65 if ri == 0 else -0.55, float(ri) * 1.1, 0.42)
			proc_model_root.add_child(ring)
	elif archetype == "ICE_BLOCK":
		var imat := ShaderMaterial.new()
		imat.shader = SHADER_ELEMENT
		imat.set_shader_parameter("mode", 1)
		imat.set_shader_parameter("primary_color", Color(0.32, 0.90, 1.0, 0.88))
		imat.set_shader_parameter("accent_color", Color(0.96, 1.0, 1.0))
		imat.set_shader_parameter("emission_strength", 1.4)
		var peaks := [
			[Vector3(0.0, 0.34, 0.0), Vector3(0.42, 0.68, 0.42), Vector3(0.0, 0.2, 0.0)],
			[Vector3(-0.18, 0.22, 0.14), Vector3(0.26, 0.44, 0.26), Vector3(0.18, 0.9, -0.22)],
			[Vector3(0.18, 0.20, -0.12), Vector3(0.24, 0.40, 0.24), Vector3(-0.16, 1.8, 0.20)],
		]
		for pk: Array in peaks:
			var m := MeshInstance3D.new()
			var pr := PrismMesh.new()
			pr.size = pk[1] as Vector3
			m.mesh = pr
			m.material_override = imat
			m.position = pk[0] as Vector3
			m.rotation = pk[2] as Vector3
			proc_model_root.add_child(m)
	elif archetype == "IRON_SPIKE":
		var smat := ShaderMaterial.new()
		smat.shader = SHADER_CARDSTOCK
		smat.set_shader_parameter("base_color", Color(0.56, 0.62, 0.70))
		smat.set_shader_parameter("edge_color", Color(0.36, 0.42, 0.50))
		smat.set_shader_parameter("roughness_val", 0.32)
		smat.set_shader_parameter("metallic_val", 0.78)
		var sp := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.03
		cm.bottom_radius = 0.18
		cm.height = 0.74
		cm.radial_segments = 6
		sp.mesh = cm
		sp.material_override = smat
		sp.position = Vector3(0.0, 0.37, 0.0)
		proc_model_root.add_child(sp)
	else:
		# Graceful stylized folded-paper pawn fallback when a texture isn't loaded yet
		var col := Color(0.22, 0.48, 0.84) if b.faction == EWTypes.Faction.HERO else (
			Color(0.76, 0.22, 0.28) if b.faction == EWTypes.Faction.ENEMY else Color(0.56, 0.62, 0.68)
		)
		var fmat := ShaderMaterial.new()
		fmat.shader = SHADER_CARDSTOCK
		fmat.set_shader_parameter("base_color", col)
		fmat.set_shader_parameter("edge_color", col.darkened(0.28))
		var body_m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.15
		cm.bottom_radius = 0.26
		cm.height = world_h * 0.62
		cm.radial_segments = 6
		body_m.mesh = cm
		body_m.material_override = fmat
		body_m.position = Vector3(0.0, cm.height * 0.5, 0.0)
		proc_model_root.add_child(body_m)
		var head_m := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = 0.16
		hm.height = 0.32
		hm.radial_segments = 10
		hm.rings = 6
		head_m.mesh = hm
		head_m.material_override = fmat
		head_m.position = Vector3(0.0, cm.height + 0.16, 0.0)
		proc_model_root.add_child(head_m)


func sync_from_state(
	b: EWState.BodyEntity,
	state: EWState,
	frame: EWPresentationFrame,
	pack: EWVisualPack,
	fx: EWBoardFX,
	camera_yaw_rad: float
) -> void:
	var cell := state.cell_at(b.pos)
	var desired := EWDioramaTerrainBuilder.coord_to_world(b.pos, EWDioramaTerrainBuilder.unit_stand_y(cell))

	if _last_grid_pos == Vector2i(-1, -1):
		_last_grid_pos = b.pos
		_target_world = desired
		_from_world = desired
		position = desired
		_move_t = 1.0
	elif _last_grid_pos != b.pos:
		var delta_grid := b.pos - _last_grid_pos
		_update_facing(delta_grid)
		_from_world = position
		_target_world = desired
		_move_t = 0.0
		var slid := cell.surface != null and (
			(cell.surface.substance == EWTypes.Substance.WATER and cell.surface.phase == -1) or
			(cell.surface.substance == EWTypes.Substance.OIL and cell.surface.phase == 0)
		)
		_move_arc = 0.08 if slid else 0.30
		_move_dur = 0.19 if slid else 0.23
		_last_grid_pos = b.pos
	else:
		_target_world = desired

	# Boss dual-phase sprite swap (odd round = Magnet Slam, even round = Vent Eruption!)
	var target_vk := visual_key
	if archetype == "BOSS_FURNACE":
		var is_vent := (state.round % 2) == 0
		if is_vent and pack.get_unit_texture("enemy.boss_furnace_vent") != null:
			target_vk = "enemy.boss_furnace_vent"
		if boss_ring_node != null:
			boss_ring_node.visible = not is_vent
	if sprite_quad != null and (_loaded_vk != target_vk or _loaded_back != _use_back):
		var is_b := archetype == "BOSS_FURNACE"
		var wh := pack.get_world_height(target_vk, 1.85 if is_b else 1.02) * (1.28 if is_b else 1.40)
		_apply_sprite_textures(pack, target_vk, _use_back, wh)

	# Plinth selection / active enemy halo ring
	var is_sel := b.id == frame.selected_hero_id
	var is_act_e := b.id == frame.active_enemy_id
	if ring_mesh != null:
		ring_mesh.visible = (is_sel or is_act_e) and not is_ghost_preview
		if ring_mesh.visible:
			var rmat: ShaderMaterial = ring_mesh.material_override as ShaderMaterial
			if is_act_e:
				rmat.set_shader_parameter("primary_color", Color(0.98, 0.22, 0.42, 0.95))
				rmat.set_shader_parameter("accent_color", Color(1.0, 0.78, 0.84))
			else:
				rmat.set_shader_parameter("primary_color", Color(1.0, 0.84, 0.28, 0.95))
				rmat.set_shader_parameter("accent_color", Color(1.0, 0.98, 0.78))

	if frozen_shell != null:
		frozen_shell.visible = b.frozen

	# Update figurine shader uniforms
	if sprite_mat != null:
		var btint := Color(1.0, 0.99, 0.95)
		if state.ambient_temp == EWTypes.AmbientTemp.ARID:
			btint = Color(1.04, 0.96, 0.88)
		elif state.ambient_temp == EWTypes.AmbientTemp.FROST:
			btint = Color(0.95, 0.98, 1.05)
		var eff_coat := EWState.get_effective_coating(b)
		var wv := Vector2(EWTypes.dir_vec(state.wind))
		var flash_a := fx.get_flash_alpha(b.id) if fx != null else 0.0
		if flash_a > 0.01:
			_squash_t = maxf(_squash_t, flash_a)
		sprite_mat.set_shader_parameter("biome_tint", btint)
		sprite_mat.set_shader_parameter("flip_h", _flip_h)
		sprite_mat.set_shader_parameter("wind_sway", wv)
		sprite_mat.set_shader_parameter("acted_dim", 1.0 if (b.faction == EWTypes.Faction.HERO and b.acted_this_turn) else 0.0)
		sprite_mat.set_shader_parameter("ghost_alpha", 0.56 if is_ghost_preview else 1.0)
		sprite_mat.set_shader_parameter("wet_amount", 1.0 if eff_coat == EWTypes.Coating.WET else 0.0)
		sprite_mat.set_shader_parameter("oiled_amount", 1.0 if eff_coat == EWTypes.Coating.OILED else 0.0)
		sprite_mat.set_shader_parameter("brittle_amount", 1.0 if b.brittle_rounds > 0 else 0.0)
		sprite_mat.set_shader_parameter("spark_amount", 1.0 if b.spark > 0 else 0.0)
		sprite_mat.set_shader_parameter("blight_amount", clampf(float(b.blight) * 0.6, 0.0, 1.0))
		sprite_mat.set_shader_parameter("burn_amount", 1.0 if b.burning_rounds > 0 else 0.0)
		sprite_mat.set_shader_parameter("flash_amount", flash_a)

	# Keep sprite billboarded toward camera yaw (with subtle backward pitch matching 38° macro capture)
	if sprite_quad != null:
		sprite_quad.rotation = Vector3(-0.22, camera_yaw_rad, 0.0)


func _update_facing(delta_grid: Vector2i) -> void:
	if delta_grid == Vector2i.ZERO:
		return
	var is_hero := faction == EWTypes.Faction.HERO
	# Front-facing studio photos have heroes angled front-right, enemies front-left.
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
		var e := 1.0 - pow(1.0 - _move_t, 3.0)
		var p := _from_world.lerp(_target_world, e)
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

	if proc_model_root != null and archetype == "CONDUIT":
		proc_model_root.rotation.y = _spin_time * 0.55
	if boss_ring_node != null and boss_ring_node.visible:
		boss_ring_node.rotation.y = _spin_time * 1.15
