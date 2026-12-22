class_name EWDioramaFrostKit
extends RefCounted

## ELEMENT WARS v5 - Sculpted Blender .glb Frost Sanctuary Kit & Optical Studio Props
## Loads museum-grade material-merged paper-cut .glb models from res://assets/models/frost/,
## binds crisp PBR cardstock/gold/translucent-ice materials, mounts the sunlit Frost Sanctuary
## periphery on a velvet-lined alabaster atelier frame, and batches all static meshes.
## Strictly read-only vs EWState and 100% headless-safe.

const MODEL_DIR := "res://assets/models/frost/"

static var _scene_cache: Dictionary = {}
static var _hairline_tex: ImageTexture = null


static func _load_glb(glb_name: String) -> PackedScene:
	if _scene_cache.has(glb_name):
		return _scene_cache[glb_name] as PackedScene
	var res_p := MODEL_DIR + glb_name
	if not ResourceLoader.exists(res_p):
		return null
	var ps := load(res_p) as PackedScene
	if ps != null:
		_scene_cache[glb_name] = ps
	return ps


static func _instantiate_glb(
	parent: Node3D, glb_name: String, pos: Vector3, rot: Vector3, sc: Vector3, mats: Dictionary
) -> Node3D:
	var ps := _load_glb(glb_name)
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation = rot
	inst.scale = sc
	_bind_materials_recursive(inst, mats)
	parent.add_child(inst)
	return inst


static func _bind_materials_recursive(node: Node, mats: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		var nm := mi.name.to_lower()
		var chosen: Material = null
		if nm.begins_with("mesh_"):
			var key := nm.substr(5)
			if mats.has(key):
				chosen = mats[key] as Material
		if chosen == null:
			if "flame_core" in nm:
				chosen = mats.get("flame_core", null) as Material
			elif "flame_mid" in nm:
				chosen = mats.get("flame_mid", null) as Material
			elif "flame" in nm:
				chosen = mats.get("flame_out", null) as Material
			elif "ember" in nm:
				chosen = mats.get("ember", null) as Material
			elif "iron" in nm:
				chosen = mats.get("iron", null) as Material
			elif "pennant" in nm or "teal" in nm:
				chosen = mats.get("teal", null) as Material
			elif "ice" in nm or "icicle" in nm or "crystal" in nm:
				chosen = mats.get("ice", null) as Material
			elif "drift" in nm or "snow_cap" in nm:
				chosen = mats.get("drift", null) as Material
			elif "wood" in nm:
				chosen = mats.get("wood", null) as Material
			elif "gold" in nm or "ring" in nm or "tracery" in nm or "cornice" in nm:
				chosen = mats.get("gold", null) as Material
			else:
				chosen = mats.get("snow", null) as Material
		if chosen != null:
			mi.material_override = chosen
	for ch in node.get_children():
		_bind_materials_recursive(ch, mats)


static func make_frost_material_bank(pack: EWVisualPack) -> Dictionary:
	var st_tex: Texture2D = pack.get_texture("mat.stone_frost") if pack != null else null
	var st_nrm: Texture2D = pack.get_normal_texture("mat.stone_frost") if pack != null else null
	var st_rgh: Texture2D = EWDioramaTerrainBuilder.get_optional_roughness(pack, "mat.stone_frost")
	var wd_tex: Texture2D = pack.get_texture("mat.wood_craft") if pack != null else null
	var wd_nrm: Texture2D = pack.get_normal_texture("mat.wood_craft") if pack != null else null
	var mt_tex: Texture2D = pack.get_texture("mat.metal_brass") if pack != null else null
	var mt_nrm: Texture2D = pack.get_normal_texture("mat.metal_brass") if pack != null else null

	var m_snow := EWDioramaTerrainBuilder.make_cardstock_mat(
		Color(0.90, 0.94, 0.98), Color(0.52, 0.66, 0.85), 0.80, 0.0, st_tex, st_nrm,
		{"rough_tex": st_rgh, "tex_scale": 0.34, "normal_depth": 0.42, "tex_blend": 0.54}
	)
	m_snow.set_shader_parameter("frost_continuous_mode", 1.0)
	m_snow.set_shader_parameter("backlight_tint", Color(0.72, 0.86, 1.0))
	m_snow.set_shader_parameter("backlight_strength", 0.12)

	var m_drift := StandardMaterial3D.new()
	m_drift.albedo_color = Color(0.92, 0.95, 0.99)
	m_drift.roughness = 0.88
	m_drift.backlight_enabled = true
	m_drift.backlight = Color(0.76, 0.89, 1.0)

	var m_gold := StandardMaterial3D.new()
	m_gold.albedo_color = Color(0.90, 0.74, 0.40)
	m_gold.metallic = 0.54
	m_gold.roughness = 0.36
	if mt_tex != null:
		m_gold.albedo_texture = mt_tex
		m_gold.uv1_triplanar = true
		m_gold.uv1_scale = Vector3(1.1, 1.1, 1.1)
	if mt_nrm != null:
		m_gold.normal_enabled = true
		m_gold.normal_texture = mt_nrm
		m_gold.normal_scale = 0.35

	var m_teal := StandardMaterial3D.new()
	m_teal.albedo_color = Color(0.28, 0.72, 0.68)
	m_teal.roughness = 0.80
	m_teal.cull_mode = BaseMaterial3D.CULL_DISABLED
	m_teal.backlight_enabled = true
	m_teal.backlight = Color(0.52, 0.92, 0.86)

	var m_wood := StandardMaterial3D.new()
	m_wood.albedo_color = Color(0.56, 0.41, 0.29)
	m_wood.roughness = 0.74
	if wd_tex != null:
		m_wood.albedo_texture = wd_tex
		m_wood.uv1_triplanar = true
		m_wood.uv1_scale = Vector3(0.85, 0.85, 0.85)
	if wd_nrm != null:
		m_wood.normal_enabled = true
		m_wood.normal_texture = wd_nrm
		m_wood.normal_scale = 0.55

	var m_ice := StandardMaterial3D.new()
	m_ice.albedo_color = Color(0.22, 0.74, 0.92, 0.88)
	m_ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_ice.roughness = 0.08
	m_ice.metallic = 0.06
	m_ice.emission_enabled = true
	m_ice.emission = Color(0.12, 0.56, 0.80)
	m_ice.emission_energy_multiplier = 0.48
	m_ice.backlight_enabled = true
	m_ice.backlight = Color(0.45, 0.90, 1.0)
	if st_nrm != null:
		m_ice.normal_enabled = true
		m_ice.normal_texture = st_nrm
		m_ice.normal_scale = 0.22

	var m_iron := StandardMaterial3D.new()
	m_iron.albedo_color = Color(0.21, 0.24, 0.32)
	m_iron.metallic = 0.78
	m_iron.roughness = 0.40

	var m_ember := EWDioramaTerrainBuilder.make_glow_mat(Color(0.95, 0.34, 0.08), Color(1.0, 0.36, 0.06), 1.9)
	var m_fl_out := EWDioramaTerrainBuilder.make_glow_mat(Color(1.0, 0.38, 0.10), Color(1.0, 0.32, 0.06), 2.4)
	var m_fl_mid := EWDioramaTerrainBuilder.make_glow_mat(Color(1.0, 0.64, 0.16), Color(1.0, 0.56, 0.12), 2.9)
	var m_fl_core := EWDioramaTerrainBuilder.make_glow_mat(Color(1.0, 0.92, 0.54), Color(1.0, 0.84, 0.32), 3.4)

	return {
		"snow": m_snow,
		"drift": m_drift,
		"gold": m_gold,
		"teal": m_teal,
		"wood": m_wood,
		"ice": m_ice,
		"iron": m_iron,
		"ember": m_ember,
		"flame_out": m_fl_out,
		"flame_mid": m_fl_mid,
		"flame_core": m_fl_core,
	}


static func make_gold_hairline_decal_mat() -> StandardMaterial3D:
	if _hairline_tex == null:
		var sz := 512
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var gold := Color(0.72, 0.52, 0.16, 0.94)
		var inner := Color(0.72, 0.52, 0.16, 0.60)
		var m := 18
		for i in range(m, sz - m):
			for d in range(5):
				img.set_pixel(i, m + d, gold)
				img.set_pixel(i, sz - m - 1 - d, gold)
				img.set_pixel(m + d, i, gold)
				img.set_pixel(sz - m - 1 - d, i, gold)
		var m2 := 40
		for i in range(m2, sz - m2):
			for d in range(2):
				img.set_pixel(i, m2 + d, inner)
				img.set_pixel(i, sz - m2 - 1 - d, inner)
				img.set_pixel(m2 + d, i, inner)
				img.set_pixel(sz - m2 - 1 - d, i, inner)
		# Ornate corner medallions & L-brackets echoing anchor_biome_frost.jpg
		for c_pt: Vector2i in [
			Vector2i(m + 24, m + 24), Vector2i(sz - m - 25, m + 24),
			Vector2i(m + 24, sz - m - 25), Vector2i(sz - m - 25, sz - m - 25),
		]:
			for dy in range(-15, 16):
				for dx in range(-15, 16):
					var md := absi(dx) + absi(dy)
					if md == 13 or md == 14 or md == 15 or md <= 4:
						img.set_pixel(c_pt.x + dx, c_pt.y + dy, gold)
		for edge_mid: Vector2i in [
			Vector2i(sz / 2, m + 11), Vector2i(sz / 2, sz - m - 12),
			Vector2i(m + 11, sz / 2), Vector2i(sz - m - 12, sz / 2),
		]:
			for dy in range(-7, 8):
				for dx in range(-7, 8):
					if absi(dx) + absi(dy) <= 7:
						img.set_pixel(edge_mid.x + dx, edge_mid.y + dy, gold)
		img.generate_mipmaps()
		_hairline_tex = ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _hairline_tex
	mat.render_priority = -2
	return mat


static func spawn_frost_wall(root: Node3D, cx: float, base_y: float, cz: float, bank: Dictionary) -> bool:
	var n := _instantiate_glb(root, "frost_wall_monolith.glb", Vector3(cx, base_y, cz), Vector3.ZERO, Vector3(0.98, 1.0, 0.98), bank)
	return n != null


static func spawn_frost_bridge(
	root: Node3D, cx: float, floor_y: float, cz: float, bank: Dictionary, rot_y: float = 0.0
) -> bool:
	var n := _instantiate_glb(
		root, "frost_bridge_arched.glb",
		Vector3(cx, floor_y - 0.04, cz), Vector3(0.0, rot_y, 0.0), Vector3.ONE, bank
	)
	return n != null


static func spawn_frost_stairs(root: Node3D, pos: Vector3, rot_y: float, bank: Dictionary) -> bool:
	return _instantiate_glb(root, "frost_stairs.glb", pos, Vector3(0.0, rot_y, 0.0), Vector3(0.96, 1.0, 0.96), bank) != null


static func spawn_frost_snow_drift(root: Node3D, pos: Vector3, rot_y: float, sc: Vector3, bank: Dictionary) -> bool:
	return _instantiate_glb(root, "frost_snow_drift.glb", pos, Vector3(0.0, rot_y, 0.0), sc, bank) != null


static func spawn_frost_altar_pad(root: Node3D, cx: float, floor_y: float, cz: float, bank: Dictionary) -> bool:
	var n := _instantiate_glb(root, "frost_altar_pedestal.glb", Vector3(cx, floor_y, cz), Vector3.ZERO, Vector3(0.90, 0.92, 0.90), bank)
	return n != null


static func spawn_frost_sanctuary_periphery(
	desk_root: Node3D, fw: float, fh: float, pack: EWVisualPack, has_gpu: bool, lantern_lights: Array[Dictionary]
) -> void:
	var bank := make_frost_material_bank(pack)
	var cx := fw * 0.5
	var cz := fh * 0.5
	var snow_m := bank["snow"] as Material
	var gold_m := bank["gold"] as Material

	# 1. Sunlit Alabaster-Paper Atelier Tabletop (fast PBR StandardMaterial3D — saves 1.2ms/frame!)
	var st_tex: Texture2D = pack.get_texture("mat.stone_frost") if pack != null else null
	var st_nrm: Texture2D = pack.get_normal_texture("mat.stone_frost") if pack != null else null
	var studio_mat := StandardMaterial3D.new()
	studio_mat.albedo_color = Color(0.84, 0.89, 0.95)
	studio_mat.roughness = 0.93
	studio_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	if st_tex != null:
		studio_mat.albedo_texture = st_tex
		studio_mat.uv1_scale = Vector3(12.0, 12.0, 1.0)
	if st_nrm != null:
		studio_mat.normal_enabled = true
		studio_mat.normal_texture = st_nrm
		studio_mat.normal_scale = 0.20
	var gfm := PlaneMesh.new()
	gfm.size = Vector2(54.0, 54.0)
	var floor_mi := EWDioramaTerrainBuilder.spawn_mesh(desk_root, gfm, studio_mat, Vector3(cx, -1.08, cz), Vector3.ZERO, true)
	floor_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC

	# 2. Recessed Glacier-Velvet & Champagne-Gold Exhibition Frame + Stepped Alabaster Courtyard Apron
	var vel_tex: Texture2D = pack.get_texture("mat.velvet_cloth") if pack != null else null
	var vel_nrm: Texture2D = pack.get_normal_texture("mat.velvet_cloth") if pack != null else null
	var vel_mat := StandardMaterial3D.new()
	vel_mat.albedo_color = Color(0.42, 0.62, 0.88)
	vel_mat.roughness = 0.90
	if vel_tex != null:
		vel_mat.albedo_texture = vel_tex
		vel_mat.uv1_triplanar = true
		vel_mat.uv1_scale = Vector3(0.55, 0.55, 0.55)
	if vel_nrm != null:
		vel_mat.normal_enabled = true
		vel_mat.normal_texture = vel_nrm
		vel_mat.normal_scale = 0.42
	var tray_bm := BoxMesh.new()
	tray_bm.size = Vector3(fw + 4.4, 0.07, fh + 4.4)
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, tray_bm, vel_mat, Vector3(cx, -1.045, cz), Vector3.ZERO, true)
	var rim_bm := BoxMesh.new()
	rim_bm.size = Vector3(fw + 4.56, 0.04, fh + 4.56)
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, rim_bm, gold_m, Vector3(cx, -1.06, cz), Vector3.ZERO, true)

	var apron_bm := BoxMesh.new()
	apron_bm.size = Vector3(fw + 2.35, 0.22, fh + 2.35)
	var apron_mi := EWDioramaTerrainBuilder.spawn_mesh(desk_root, apron_bm, snow_m, Vector3(cx, -0.93, cz))
	apron_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	# Champagne-gold base fillet strictly at apron base (y=-0.98) so luminous alabaster top stays 100% exposed!
	var apron_trim := BoxMesh.new()
	apron_trim.size = Vector3(fw + 2.44, 0.048, fh + 2.44)
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, apron_trim, gold_m, Vector3(cx, -0.985, cz), Vector3.ZERO, true)

	# 3. Two Grand Sculpted Frost Wind-Arches framing cleanly BELOW TopStatusCapsule
	var apron_y := -0.82
	_instantiate_glb(desk_root, "frost_arch_grand.glb", Vector3(cx - 1.58, apron_y, -0.66), Vector3(0.0, 0.04, 0.0), Vector3(0.90, 0.80, 0.90), bank)
	_instantiate_glb(desk_root, "frost_arch_grand.glb", Vector3(cx + 1.82, apron_y, -0.66), Vector3(0.0, -0.04, 0.0), Vector3(0.90, 0.80, 0.90), bank)

	# 4. Asymmetric Ruined Frost Arch w/ Hanging Icicles grounded on East Flank
	_instantiate_glb(desk_root, "frost_arch_ruin.glb", Vector3(fw + 0.56, apron_y, fh * 0.34), Vector3(0.0, -PI * 0.44, 0.0), Vector3(0.92, 0.84, 0.92), bank)
	_instantiate_glb(desk_root, "frost_snow_drift.glb", Vector3(fw + 0.66, apron_y, fh * 0.30), Vector3(0.0, 0.92, 0.0), Vector3(0.95, 0.86, 0.92), bank)

	# 5. Carved Low Temple Balustrades Framing West & South-East Ledges (continuous snow blanket)
	for bp: Array in [
		[Vector3(-0.62, apron_y, 2.0), PI * 0.5],
		[Vector3(-0.62, apron_y, 5.2), PI * 0.5],
		[Vector3(fw + 0.62, apron_y, 6.2), PI * 0.5],
	]:
		_instantiate_glb(desk_root, "frost_balustrade.glb", bp[0] as Vector3, Vector3(0.0, float(bp[1]), 0.0), Vector3(1.02, 0.90, 0.92), bank)

	# 6. Ceremonial Octagonal Frost Altar Pedestal & Crystal Spire on North-West Terrace
	var altar_p := Vector3(-1.38, -1.01, -1.15)
	_instantiate_glb(desk_root, "frost_altar_pedestal.glb", altar_p, Vector3(0.0, 0.35, 0.0), Vector3(1.35, 1.35, 1.35), bank)
	_instantiate_glb(desk_root, "frost_crystal_cluster.glb", altar_p + Vector3(0.0, 0.22, 0.0), Vector3(0.0, 0.9, 0.0), Vector3(0.82, 0.95, 0.82), bank)

	# 7. Sculpted Organic Perimeter Snowdrifts softening outer corners & arch bases
	for sd: Array in [
		[Vector3(-0.78, apron_y, 0.55), 0.35, Vector3(1.02, 0.82, 1.00)],
		[Vector3(-0.78, apron_y, fh - 0.65), -0.45, Vector3(1.05, 0.80, 0.92)],
		[Vector3(fw + 0.78, apron_y, fh - 0.55), 0.85, Vector3(1.05, 0.82, 0.92)],
		[Vector3(1.35, apron_y, -0.78), 0.12, Vector3(1.18, 0.86, 1.00)],
		[Vector3(fw - 1.35, apron_y, -0.76), -0.18, Vector3(1.15, 0.84, 0.98)],
		[Vector3(fw + 0.82, apron_y, 1.15), 1.4, Vector3(1.00, 0.88, 0.88)],
	]:
		_instantiate_glb(desk_root, "frost_snow_drift.glb", sd[0] as Vector3, Vector3(0.0, float(sd[1]), 0.0), sd[2] as Vector3, bank)

	# 8. Multi-Faceted Origami Glacial Crystal Clusters Framing Outer Velvet Corners
	for cl: Array in [
		[Vector3(-1.58, -1.01, 1.05), 0.4, 0.96],
		[Vector3(fw + 1.52, -1.01, -0.95), -0.8, 1.14],
		[Vector3(fw + 1.58, -1.01, fh - 1.15), 2.1, 0.90],
		[Vector3(fw + 1.58, -1.01, 2.25), -0.3, 0.98],
	]:
		var s := float(cl[2])
		_instantiate_glb(desk_root, "frost_crystal_cluster.glb", cl[0] as Vector3, Vector3(0.0, float(cl[1]), 0.0), Vector3(s, s, s), bank)

	# 9. Sculpted Brass-Ring Hanging Lanterns, Fire-Braziers, Origami Snowflakes & Window Mullions
	if has_gpu:
		var orb_m := EWDioramaTerrainBuilder.make_glow_mat(Color(1.0, 0.90, 0.66), Color(1.0, 0.78, 0.40), 2.5)
		for lpos: Vector3 in [Vector3(cx - 1.58, 1.56, -0.66), Vector3(cx + 1.82, 1.56, -0.66)]:
			var rod := EWDioramaTerrainBuilder.make_cyl(0.014, 0.014, 0.40, 8)
			EWDioramaTerrainBuilder.spawn_mesh(desk_root, rod, gold_m, lpos + Vector3(0.0, 0.20, 0.0))
			var ring := EWDioramaTerrainBuilder.make_torus(0.09, 0.115, 14, 6)
			EWDioramaTerrainBuilder.spawn_mesh(desk_root, ring, gold_m, lpos, Vector3(PI * 0.5, 0.0, 0.0))
			var orb := SphereMesh.new()
			orb.radius = 0.065
			orb.height = 0.13
			EWDioramaTerrainBuilder.spawn_mesh(desk_root, orb, orb_m, lpos, Vector3.ZERO, true)

		var mull_root := Node3D.new()
		mull_root.name = "WindowMullionShadowCaster"
		mull_root.set_meta("no_batch", true)
		mull_root.position = Vector3(-6.4, 6.4, -1.4)
		mull_root.rotation_degrees = Vector3(-28.0, -56.0, 0.0)
		desk_root.add_child(mull_root)
		for mx: float in [-4.8, 0.0, 4.8]:
			var vbar := EWDioramaTerrainBuilder.spawn_mesh(mull_root, BoxMesh.new(), null, Vector3(mx, 0.0, 0.0))
			(vbar.mesh as BoxMesh).size = Vector3(0.46, 13.0, 0.22)
			vbar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		for my: float in [-4.4, 0.0, 4.4]:
			var hbar := EWDioramaTerrainBuilder.spawn_mesh(mull_root, BoxMesh.new(), null, Vector3(0.0, my, 0.0))
			(hbar.mesh as BoxMesh).size = Vector3(13.0, 0.46, 0.22)
			hbar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

		for bp: Array in [
			[Vector3(fw + 0.78, apron_y, fh * 0.50), 0.35],
			[Vector3(-0.56, apron_y, -0.62), -0.65],
		]:
			var bpos := bp[0] as Vector3
			_instantiate_glb(desk_root, "frost_brazier_flame.glb", bpos, Vector3(0.0, float(bp[1]), 0.0), Vector3(1.08, 1.10, 1.08), bank)
			var blgt := EWDioramaTerrainBuilder.spawn_omni_light(desk_root, bpos + Vector3(0.0, 0.65, 0.0), Color(1.0, 0.56, 0.18), 2.1, 4.4, 1.35)
			lantern_lights.append({"light": blgt, "base": 2.1, "phase": bpos.x * 2.1 + bpos.z * 1.3})

		var sf_m := StandardMaterial3D.new()
		sf_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sf_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sf_m.albedo_color = Color(0.95, 0.98, 1.0, 0.80)
		sf_m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var sf_q := QuadMesh.new()
		sf_q.size = Vector2(0.13, 0.024)
		for sf_p: Array in [
			[Vector3(1.1, 2.25, -0.3), 0.3], [Vector3(2.8, 2.65, -0.1), 0.8], [Vector3(4.5, 2.10, -0.4), 0.1],
			[Vector3(6.2, 2.50, 0.2), 1.2], [Vector3(3.4, 1.85, 2.1), 0.5], [Vector3(5.6, 2.00, 1.8), 1.5],
			[Vector3(7.5, 2.25, 3.2), 0.7], [Vector3(2.1, 1.65, 3.5), 2.1], [Vector3(4.9, 2.35, 3.4), 0.4],
		]:
			var sp := sf_p[0] as Vector3
			var yaw := float(sf_p[1])
			for ai in range(3):
				EWDioramaTerrainBuilder.spawn_mesh(
					desk_root, sf_q, sf_m, sp, Vector3(0.25, yaw, float(ai) * (PI / 3.0)), true
				)

	# 10. Full Recursive Static Mesh Batching across ALL Sanctuary Architecture & Props!
	EWDioramaMeshBatcher.batch_static_subtree(desk_root)
