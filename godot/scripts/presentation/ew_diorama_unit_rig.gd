class_name EWDioramaUnitRig
extends Node3D

## ELEMENT WARS v5 - Next-Gen 2.5D Depth-Relieved Figurine & Sculptural 3D Prop Wrapper
## Supports 2K AI figurines with depth-map 2.5D parallax occlusion relief, smooth anti-aliased alpha,
## grounded dark contact-shadow discs on velvet brass plinths, SHADOWS_ONLY directional cast proxies,
## and multi-part museum-grade sculptural 3D fallbacks when prop textures are absent.

const SHADER_UNIT := preload("res://shaders/papercraft_unit_3d.gdshader")
const SHADER_CARDSTOCK := preload("res://shaders/paper_cardstock_3d.gdshader")
const SHADER_ELEMENT := preload("res://shaders/paper_element_3d.gdshader")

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
		Color(0.03, 0.03, 0.06, 0.76),
		Color(0.04, 0.04, 0.07, 0.48),
		Color(0.05, 0.05, 0.08, 0.14),
		Color(0.05, 0.05, 0.08, 0.0),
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

	# 1. Luxury 2-Tiered Brushed Champagne-Brass Plinth + Engraved Collar + Recessed Velvet Cushion
	var mt_tex: Texture2D = pack.get_texture("mat.metal_brass") if pack != null else null
	var mt_nrm: Texture2D = pack.get_normal_texture("mat.metal_brass") if pack != null else null
	var mt_rgh: Texture2D = EWDioramaTerrainBuilder.get_optional_roughness(pack, "mat.metal_brass")
	var pmat := ShaderMaterial.new()
	pmat.shader = SHADER_CARDSTOCK
	pmat.set_shader_parameter("base_color", Color(0.88, 0.73, 0.40))
	pmat.set_shader_parameter("edge_color", Color(0.58, 0.44, 0.20))
	pmat.set_shader_parameter("roughness_val", 0.22)
	pmat.set_shader_parameter("metallic_val", 0.88)
	pmat.set_shader_parameter("tex_scale", 1.1)
	if mt_tex != null:
		pmat.set_shader_parameter("use_albedo_tex", true)
		pmat.set_shader_parameter("albedo_tex", mt_tex)
	if mt_nrm != null:
		pmat.set_shader_parameter("use_normal_tex", true)
		pmat.set_shader_parameter("normal_tex", mt_nrm)
	if mt_rgh != null:
		pmat.set_shader_parameter("use_roughness_tex", true)
		pmat.set_shader_parameter("roughness_tex", mt_rgh)

	plinth_mesh = MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = plinth_r * 0.96
	pm.bottom_radius = plinth_r * 1.10
	pm.height = 0.068
	pm.radial_segments = 20
	plinth_mesh.mesh = pm
	plinth_mesh.material_override = pmat
	plinth_mesh.position = Vector3(0.0, 0.034, 0.0)
	plinth_mesh.visible = not is_ghost_preview
	add_child(plinth_mesh)

	var lip := MeshInstance3D.new()
	var lip_m := TorusMesh.new()
	lip_m.inner_radius = plinth_r * 0.86
	lip_m.outer_radius = plinth_r * 0.97
	lip_m.rings = 24
	lip_m.ring_segments = 8
	lip.mesh = lip_m
	lip.material_override = pmat
	lip.position = Vector3(0.0, 0.068, 0.0)
	lip.scale = Vector3(1.0, 0.48, 1.0)
	lip.visible = not is_ghost_preview
	lip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lip)

	var pad := MeshInstance3D.new()
	var pad_m := CylinderMesh.new()
	pad_m.top_radius = plinth_r * 0.86
	pad_m.bottom_radius = plinth_r * 0.88
	pad_m.height = 0.016
	pad_m.radial_segments = 20
	pad.mesh = pad_m
	var pad_mat := ShaderMaterial.new()
	pad_mat.shader = SHADER_CARDSTOCK
	var pad_col := Color(0.14, 0.25, 0.42) if faction == EWTypes.Faction.HERO else (
		Color(0.38, 0.13, 0.19) if faction == EWTypes.Faction.ENEMY else Color(0.26, 0.24, 0.21)
	)
	pad_mat.set_shader_parameter("base_color", pad_col)
	pad_mat.set_shader_parameter("edge_color", pad_col.darkened(0.30))
	pad_mat.set_shader_parameter("roughness_val", 0.92)
	var vel_tex: Texture2D = pack.get_texture("mat.velvet_cloth") if pack != null else null
	var vel_nrm: Texture2D = pack.get_normal_texture("mat.velvet_cloth") if pack != null else null
	if vel_tex != null:
		pad_mat.set_shader_parameter("use_albedo_tex", true)
		pad_mat.set_shader_parameter("albedo_tex", vel_tex)
		pad_mat.set_shader_parameter("tex_scale", 1.8)
		pad_mat.set_shader_parameter("tex_blend", 0.55)
	if vel_nrm != null:
		pad_mat.set_shader_parameter("use_normal_tex", true)
		pad_mat.set_shader_parameter("normal_tex", vel_nrm)
	pad.material_override = pad_mat
	pad.position = Vector3(0.0, 0.070, 0.0)
	pad.visible = not is_ghost_preview
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pad)

	# 1b. Soft Grounded Dark Contact Shadow Disc directly under the figurine's feet on top of velvet!
	contact_shadow_mesh = MeshInstance3D.new()
	var csm := PlaneMesh.new()
	var cs_sz := plinth_r * 1.54
	csm.size = Vector2(cs_sz, cs_sz)
	contact_shadow_mesh.mesh = csm
	var cs_mat := StandardMaterial3D.new()
	cs_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cs_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cs_mat.no_depth_test = false
	cs_mat.albedo_texture = _get_contact_shadow_texture()
	cs_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.92)
	cs_mat.render_priority = -1
	contact_shadow_mesh.material_override = cs_mat
	contact_shadow_mesh.position = Vector3(0.0, 0.081, 0.0)
	contact_shadow_mesh.visible = not is_ghost_preview
	contact_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(contact_shadow_mesh)

	# Selection / Active Faction Halo Ring around plinth
	ring_mesh = MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = plinth_r * 1.05
	rm.outer_radius = plinth_r * 1.24
	rm.rings = 28
	rm.ring_segments = 10
	ring_mesh.mesh = rm
	var rmat := ShaderMaterial.new()
	rmat.shader = SHADER_ELEMENT
	rmat.set_shader_parameter("mode", 8)
	rmat.set_shader_parameter("primary_color", Color(1.0, 0.86, 0.30, 0.92))
	rmat.set_shader_parameter("accent_color", Color(1.0, 0.98, 0.80, 1.0))
	rmat.set_shader_parameter("emission_strength", 1.75)
	ring_mesh.material_override = rmat
	ring_mesh.position = Vector3(0.0, 0.062, 0.0)
	ring_mesh.visible = false
	ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring_mesh)

	# 2. Hidden SHADOWS_ONLY 3D Capsule Proxy (crisp directional cast shadow, ZERO shadow acne!)
	var world_h := pack.get_world_height(visual_key, 1.85 if is_boss else 1.02) * (1.28 if is_boss else 1.40) if pack != null else 1.35
	shadow_proxy = MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.30 if is_boss else 0.20
	cap.height = maxf(0.55, world_h * 0.84)
	shadow_proxy.mesh = cap
	shadow_proxy.position = Vector3(0.0, 0.07 + cap.height * 0.46, 0.0)
	shadow_proxy.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if is_ghost_preview
		else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	)
	add_child(shadow_proxy)

	# 3. Animated Visual Pivot (handles arc hop, lean, hit squash/stretch, breath!)
	visual_pivot = Node3D.new()
	visual_pivot.position = Vector3(0.0, 0.072, 0.0)
	add_child(visual_pivot)

	# Always prefer bespoke 2K AI Figurine textures (including prop.conduit, prop.ice_block, prop.iron_spike!)
	# Fall back to dramatically upgraded museum sculptural 3D meshes ONLY when texture is absent.
	if pack != null and pack.get_unit_texture(visual_key) != null:
		_build_figurine_quad(pack, world_h)
	else:
		proc_model_root = Node3D.new()
		visual_pivot.add_child(proc_model_root)
		_build_procedural_3d_model(b, world_h)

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
	fmat.set_shader_parameter("primary_color", Color(0.28, 0.90, 1.0, 0.54))
	fmat.set_shader_parameter("accent_color", Color(0.95, 1.0, 1.0, 1.0))
	fmat.set_shader_parameter("emission_strength", 1.35)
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
			btm.rings = 32
			br.mesh = btm
			var brm := ShaderMaterial.new()
			brm.shader = SHADER_ELEMENT
			brm.set_shader_parameter("mode", 8)
			brm.set_shader_parameter("primary_color", Color(0.24, 0.86, 1.0, 0.84))
			brm.set_shader_parameter("accent_color", Color(0.88, 0.99, 1.0, 1.0))
			brm.set_shader_parameter("emission_strength", 2.0)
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
	if sprite_quad == null or sprite_mat == null or pack == null:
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
	# Anchor feet cleanly onto plinth contact shadow (y = 0 in visual_pivot)
	sprite_quad.position = Vector3(0.0, world_h * 0.49, 0.0)
	sprite_mat.set_shader_parameter("albedo_tex", tex)

	var ntex := pack.get_normal_texture(vk, back)
	sprite_mat.set_shader_parameter("use_normal_map", ntex != null)
	if ntex != null:
		sprite_mat.set_shader_parameter("normal_tex", ntex)

	var etex := pack.get_emission_texture(vk, back)
	if etex != null:
		sprite_mat.set_shader_parameter("emission_tex", etex)

	# Safely bind optional 2.5D depth-relief texture when provided by upgraded EWVisualPack!
	var dtex: Texture2D = pack.call("get_depth_texture", vk, back) as Texture2D if pack.has_method("get_depth_texture") else null
	sprite_mat.set_shader_parameter("use_depth_map", dtex != null)
	if dtex != null:
		sprite_mat.set_shader_parameter("depth_tex", dtex)


func _build_procedural_3d_model(b: EWState.BodyEntity, world_h: float) -> void:
	var gmat := ShaderMaterial.new()
	gmat.shader = SHADER_CARDSTOCK
	gmat.set_shader_parameter("base_color", Color(0.88, 0.72, 0.36))
	gmat.set_shader_parameter("edge_color", Color(0.56, 0.42, 0.18))
	gmat.set_shader_parameter("roughness_val", 0.22)
	gmat.set_shader_parameter("metallic_val", 0.88)

	var stmat := ShaderMaterial.new()
	stmat.shader = SHADER_CARDSTOCK
	stmat.set_shader_parameter("base_color", Color(0.32, 0.36, 0.44))
	stmat.set_shader_parameter("edge_color", Color(0.18, 0.21, 0.28))
	stmat.set_shader_parameter("roughness_val", 0.72)

	if archetype == "CONDUIT":
		# Sculpted Sanctuary Astrolabe Obelisk: carved stone lantern collar + gilded calyx
		# + levitating faceted double-ended sapphire crystal + 3 nested celestial astrolabe rings!
		var base_collar := MeshInstance3D.new()
		var bcm := CylinderMesh.new()
		bcm.top_radius = 0.24
		bcm.bottom_radius = 0.30
		bcm.height = 0.20
		bcm.radial_segments = 8
		base_collar.mesh = bcm
		base_collar.material_override = stmat
		base_collar.position = Vector3(0.0, 0.10, 0.0)
		proc_model_root.add_child(base_collar)

		var calyx := MeshInstance3D.new()
		var clm := CylinderMesh.new()
		clm.top_radius = 0.28
		clm.bottom_radius = 0.16
		clm.height = 0.12
		clm.radial_segments = 8
		calyx.mesh = clm
		calyx.material_override = gmat
		calyx.position = Vector3(0.0, 0.24, 0.0)
		proc_model_root.add_child(calyx)

		# 4 gilded lantern struts curving around the crystal cradle
		for si in range(4):
			var ang := float(si) * PI * 0.5 + 0.4
			var strut := MeshInstance3D.new()
			var stm := BoxMesh.new()
			stm.size = Vector3(0.042, 0.54, 0.042)
			strut.mesh = stm
			strut.material_override = gmat
			strut.position = Vector3(cos(ang) * 0.22, 0.46, sin(ang) * 0.22)
			strut.rotation = Vector3(sin(ang) * 0.16, -ang, -cos(ang) * 0.16)
			proc_model_root.add_child(strut)

		conduit_core_node = Node3D.new()
		conduit_core_node.position = Vector3(0.0, 0.78, 0.0)
		proc_model_root.add_child(conduit_core_node)

		var cmat := ShaderMaterial.new()
		cmat.shader = SHADER_ELEMENT
		cmat.set_shader_parameter("mode", 1)
		cmat.set_shader_parameter("primary_color", Color(0.08, 0.72, 0.92, 0.90))
		cmat.set_shader_parameter("accent_color", Color(0.84, 0.99, 1.0))
		cmat.set_shader_parameter("emission_strength", 1.15)

		# Double-ended faceted hexagonal crystal spire
		var top_pyr := MeshInstance3D.new()
		var tpm := CylinderMesh.new()
		tpm.top_radius = 0.01
		tpm.bottom_radius = 0.18
		tpm.height = 0.48
		tpm.radial_segments = 6
		top_pyr.mesh = tpm
		top_pyr.material_override = cmat
		top_pyr.position = Vector3(0.0, 0.24, 0.0)
		conduit_core_node.add_child(top_pyr)

		var bot_pyr := MeshInstance3D.new()
		var bpm := CylinderMesh.new()
		bpm.top_radius = 0.18
		bpm.bottom_radius = 0.01
		bpm.height = 0.34
		bpm.radial_segments = 6
		bot_pyr.mesh = bpm
		bot_pyr.material_override = cmat
		bot_pyr.position = Vector3(0.0, -0.17, 0.0)
		conduit_core_node.add_child(bot_pyr)

		# Luminous heart orb inside crystal
		var orb := MeshInstance3D.new()
		var om := SphereMesh.new()
		om.radius = 0.09
		om.height = 0.18
		orb.mesh = om
		var omat := StandardMaterial3D.new()
		omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		omat.albedo_color = Color(0.75, 0.98, 1.0)
		omat.emission_enabled = true
		omat.emission = Color(0.32, 0.94, 1.0)
		omat.emission_energy_multiplier = 2.4
		orb.material_override = omat
		conduit_core_node.add_child(orb)

		# 3 nested tilted gilded astrolabe rings with planetary beads
		conduit_rings_node = Node3D.new()
		conduit_rings_node.position = Vector3(0.0, 0.78, 0.0)
		proc_model_root.add_child(conduit_rings_node)
		var ring_specs := [
			[0.31, 0.345, Vector3(0.62, 0.2, 0.35)],
			[0.39, 0.425, Vector3(-0.55, 1.25, -0.40)],
			[0.46, 0.490, Vector3(0.24, 2.1, -0.72)],
		]
		for rs: Array in ring_specs:
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = float(rs[0])
			tm.outer_radius = float(rs[1])
			tm.rings = 32
			tm.ring_segments = 10
			ring.mesh = tm
			ring.material_override = gmat
			ring.rotation = rs[2] as Vector3
			conduit_rings_node.add_child(ring)

		if DisplayServer.get_name() != "headless" and not is_ghost_preview:
			var clgt := OmniLight3D.new()
			clgt.light_color = Color(0.34, 0.88, 1.0)
			clgt.light_energy = 1.25
			clgt.omni_range = 2.8
			clgt.position = Vector3(0.0, 0.82, 0.0)
			proc_model_root.add_child(clgt)
	elif archetype == "ICE_BLOCK":
		var imat := ShaderMaterial.new()
		imat.shader = SHADER_ELEMENT
		imat.set_shader_parameter("mode", 1)
		imat.set_shader_parameter("primary_color", Color(0.28, 0.88, 1.0, 0.88))
		imat.set_shader_parameter("accent_color", Color(0.96, 1.0, 1.0))
		imat.set_shader_parameter("emission_strength", 1.25)
		var crystal_specs := [
			[Vector3(0.0, 0.44, 0.0), 0.03, 0.22, 0.88, Vector3(0.04, 0.2, -0.04)],
			[Vector3(-0.18, 0.28, 0.14), 0.02, 0.14, 0.56, Vector3(0.22, 0.8, -0.26)],
			[Vector3(0.18, 0.26, -0.13), 0.02, 0.14, 0.52, Vector3(-0.20, 1.6, 0.24)],
			[Vector3(0.14, 0.20, 0.18), 0.02, 0.12, 0.42, Vector3(0.28, 2.3, 0.18)],
			[Vector3(-0.16, 0.19, -0.16), 0.02, 0.11, 0.38, Vector3(-0.26, 3.0, -0.20)],
		]
		for cs: Array in crystal_specs:
			var m := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = float(cs[1])
			cm.bottom_radius = float(cs[2])
			cm.height = float(cs[3])
			cm.radial_segments = 6
			m.mesh = cm
			m.material_override = imat
			m.position = cs[0] as Vector3
			m.rotation = cs[4] as Vector3
			proc_model_root.add_child(m)
	elif archetype == "IRON_SPIKE":
		var smat := ShaderMaterial.new()
		smat.shader = SHADER_CARDSTOCK
		smat.set_shader_parameter("base_color", Color(0.28, 0.34, 0.44))
		smat.set_shader_parameter("edge_color", Color(0.15, 0.19, 0.26))
		smat.set_shader_parameter("roughness_val", 0.28)
		smat.set_shader_parameter("metallic_val", 0.84)
		# Octagonal forged anchor obelisk + 4 flared buttress fins + gilded runic collar!
		var sp := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.035
		cm.bottom_radius = 0.20
		cm.height = 0.88
		cm.radial_segments = 8
		sp.mesh = cm
		sp.material_override = smat
		sp.position = Vector3(0.0, 0.44, 0.0)
		proc_model_root.add_child(sp)
		var collar := MeshInstance3D.new()
		var ccm := CylinderMesh.new()
		ccm.top_radius = 0.19
		ccm.bottom_radius = 0.22
		ccm.height = 0.10
		ccm.radial_segments = 8
		collar.mesh = ccm
		collar.material_override = gmat
		collar.position = Vector3(0.0, 0.28, 0.0)
		proc_model_root.add_child(collar)
		for fi in range(4):
			var ang := float(fi) * PI * 0.5
			var fin := MeshInstance3D.new()
			var fm := PrismMesh.new()
			fm.size = Vector3(0.07, 0.46, 0.14)
			fin.mesh = fm
			fin.material_override = smat
			fin.position = Vector3(cos(ang) * 0.18, 0.23, sin(ang) * 0.18)
			fin.rotation.y = -ang + PI * 0.5
			proc_model_root.add_child(fin)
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
		if is_vent and pack != null and pack.get_unit_texture("enemy.boss_furnace_vent") != null:
			target_vk = "enemy.boss_furnace_vent"
		if boss_ring_node != null:
			boss_ring_node.visible = not is_vent
	if sprite_quad != null and pack != null and (_loaded_vk != target_vk or _loaded_back != _use_back):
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

	# Update figurine shader uniforms with biome-harmonized rim & sky bounce lighting!
	if sprite_mat != null:
		var btint := Color(1.0, 0.99, 0.95)
		var rim_c := Color(1.0, 0.92, 0.72)
		var sky_c := Color(0.50, 0.72, 1.0)
		if state.ambient_temp == EWTypes.AmbientTemp.ARID:
			btint = Color(1.05, 0.96, 0.87)
			rim_c = Color(1.0, 0.76, 0.44)
			sky_c = Color(0.60, 0.56, 0.82)
		elif state.ambient_temp == EWTypes.AmbientTemp.FROST:
			btint = Color(0.94, 0.98, 1.06)
			rim_c = Color(0.84, 0.96, 1.0)
			sky_c = Color(0.46, 0.78, 1.0)
		var eff_coat := EWState.get_effective_coating(b)
		var wv := Vector2(EWTypes.dir_vec(state.wind))
		var flash_a := fx.get_flash_alpha(b.id) if fx != null else 0.0
		if flash_a > 0.01:
			_squash_t = maxf(_squash_t, flash_a)
		sprite_mat.set_shader_parameter("biome_tint", btint)
		sprite_mat.set_shader_parameter("rim_tint", rim_c)
		sprite_mat.set_shader_parameter("sky_fill_tint", sky_c)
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

	# Keep sprite billboarded smoothly toward live camera yaw (supports orbit & parallax!)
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

	if conduit_core_node != null:
		conduit_core_node.rotation.y = _spin_time * 0.85
		conduit_core_node.position.y = 0.78 + sin(_spin_time * 2.6) * 0.05
	if conduit_rings_node != null:
		conduit_rings_node.rotation.y = -_spin_time * 0.55
		conduit_rings_node.rotation.x = sin(_spin_time * 0.9) * 0.14
	if boss_ring_node != null and boss_ring_node.visible:
		boss_ring_node.rotation.y = _spin_time * 1.15
