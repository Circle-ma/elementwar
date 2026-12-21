class_name EWDioramaBiomeKits
extends RefCounted

## ELEMENT WARS v5 - Sculpted Blender .glb Studio Diorama Kits for Temperate Aqueduct & Arid Forge / Boss
## Mounts sunlit PBR atelier tabletops (mat_desk_atelier), velvet-lined brass museum trays (mat_velvet_cloth),
## sculpted architectural .glb colonnades, catch-basins, bonsai planters, foundry arches, braziers &
## rotating Boss astrolabe rings, then recursively batches all static meshes for 120+ FPS.
## Strictly read-only vs EWState and 100% headless-safe.

const TEMP_DIR := "res://assets/models/temperate/"
const ARID_DIR := "res://assets/models/arid/"

static var _scene_cache: Dictionary = {}
static var _temp_filigree_tex: ImageTexture = null
static var _arid_filigree_tex: ImageTexture = null


static func _load_glb(res_p: String) -> PackedScene:
	if _scene_cache.has(res_p):
		return _scene_cache[res_p] as PackedScene
	if not ResourceLoader.exists(res_p):
		return null
	var ps := load(res_p) as PackedScene
	if ps != null:
		_scene_cache[res_p] = ps
	return ps


static func _instantiate_glb(
	parent: Node3D, res_p: String, pos: Vector3, rot: Vector3, sc: Vector3, mats: Dictionary
) -> Node3D:
	var ps := _load_glb(res_p)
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
			elif "banner" in nm:
				chosen = mats.get("banner", null) as Material
			elif "blossom_lit" in nm:
				chosen = mats.get("blossom_lit", mats.get("blossom", null)) as Material
			elif "blossom" in nm:
				chosen = mats.get("blossom", null) as Material
			elif "moss_lit" in nm:
				chosen = mats.get("moss_lit", mats.get("moss", null)) as Material
			elif "moss" in nm or "vine" in nm:
				chosen = mats.get("moss", null) as Material
			elif "terracotta" in nm:
				chosen = mats.get("terracotta", null) as Material
			elif "water" in nm:
				chosen = mats.get("water", null) as Material
			elif "wood" in nm or "trunk" in nm:
				chosen = mats.get("wood", null) as Material
			elif "iron" in nm:
				chosen = mats.get("iron", null) as Material
			elif "basalt" in nm:
				chosen = mats.get("basalt", null) as Material
			elif "gold" in nm or "ring" in nm or "cornice" in nm or "finial" in nm:
				chosen = mats.get("gold", null) as Material
			else:
				chosen = mats.get("stone", null) as Material
		if chosen != null:
			mi.material_override = chosen
	for ch in node.get_children():
		_bind_materials_recursive(ch, mats)


static func _make_filigree_tex(col_outer: Color, col_inner: Color) -> ImageTexture:
	var sz := 512
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var m := 18
	for i in range(m, sz - m):
		for d in range(5):
			img.set_pixel(i, m + d, col_outer)
			img.set_pixel(i, sz - m - 1 - d, col_outer)
			img.set_pixel(m + d, i, col_outer)
			img.set_pixel(sz - m - 1 - d, i, col_outer)
	var m2 := 40
	for i in range(m2, sz - m2):
		for d in range(2):
			img.set_pixel(i, m2 + d, col_inner)
			img.set_pixel(i, sz - m2 - 1 - d, col_inner)
			img.set_pixel(m2 + d, i, col_inner)
			img.set_pixel(sz - m2 - 1 - d, i, col_inner)
	for c_pt: Vector2i in [
		Vector2i(m + 24, m + 24), Vector2i(sz - m - 25, m + 24),
		Vector2i(m + 24, sz - m - 25), Vector2i(sz - m - 25, sz - m - 25),
	]:
		for dy in range(-14, 15):
			for dx in range(-14, 15):
				var md := absi(dx) + absi(dy)
				if md == 12 or md == 13 or md == 14 or md <= 4:
					img.set_pixel(c_pt.x + dx, c_pt.y + dy, col_outer)
	for edge_mid: Vector2i in [
		Vector2i(sz / 2, m + 10), Vector2i(sz / 2, sz - m - 11),
		Vector2i(m + 10, sz / 2), Vector2i(sz - m - 11, sz / 2),
	]:
		for dy in range(-6, 7):
			for dx in range(-6, 7):
				if absi(dx) + absi(dy) <= 6:
					img.set_pixel(edge_mid.x + dx, edge_mid.y + dy, col_inner)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func make_temperate_filigree_mat() -> StandardMaterial3D:
	if _temp_filigree_tex == null:
		_temp_filigree_tex = _make_filigree_tex(Color(0.68, 0.50, 0.18, 0.88), Color(0.68, 0.50, 0.18, 0.48))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _temp_filigree_tex
	mat.render_priority = -2
	return mat


static func make_arid_filigree_mat() -> StandardMaterial3D:
	if _arid_filigree_tex == null:
		_arid_filigree_tex = _make_filigree_tex(Color(0.84, 0.58, 0.22, 0.88), Color(0.84, 0.58, 0.22, 0.46))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _arid_filigree_tex
	mat.render_priority = -2
	return mat


static func make_temperate_bank(pack: EWVisualPack) -> Dictionary:
	var st_tex: Texture2D = pack.get_texture("mat.stone_temperate") if pack != null else null
	var st_nrm: Texture2D = pack.get_normal_texture("mat.stone_temperate") if pack != null else null
	var st_rgh: Texture2D = EWDioramaTerrainBuilder.get_optional_roughness(pack, "mat.stone_temperate")
	var wd_tex: Texture2D = pack.get_texture("mat.wood_craft") if pack != null else null
	var wd_nrm: Texture2D = pack.get_normal_texture("mat.wood_craft") if pack != null else null
	var mt_tex: Texture2D = pack.get_texture("mat.metal_brass") if pack != null else null
	var mt_nrm: Texture2D = pack.get_normal_texture("mat.metal_brass") if pack != null else null

	var m_stone := EWDioramaTerrainBuilder.make_cardstock_mat(
		Color(0.88, 0.83, 0.74), Color(0.54, 0.50, 0.46), 0.80, 0.0, st_tex, st_nrm,
		{"rough_tex": st_rgh, "tex_scale": 0.36, "normal_depth": 0.52, "tex_blend": 0.64}
	)
	m_stone.set_shader_parameter("frost_continuous_mode", 1.0)
	m_stone.set_shader_parameter("backlight_tint", Color(1.0, 0.94, 0.82))
	m_stone.set_shader_parameter("backlight_strength", 0.10)

	var m_gold := StandardMaterial3D.new()
	m_gold.albedo_color = Color(0.90, 0.72, 0.36)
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

	var m_wood := StandardMaterial3D.new()
	m_wood.albedo_color = Color(0.54, 0.36, 0.22)
	m_wood.roughness = 0.72
	if wd_tex != null:
		m_wood.albedo_texture = wd_tex
		m_wood.uv1_triplanar = true
		m_wood.uv1_scale = Vector3(0.85, 0.85, 0.85)
	if wd_nrm != null:
		m_wood.normal_enabled = true
		m_wood.normal_texture = wd_nrm
		m_wood.normal_scale = 0.52

	var m_moss := StandardMaterial3D.new()
	m_moss.albedo_color = Color(0.24, 0.44, 0.32)
	m_moss.roughness = 0.88
	m_moss.backlight_enabled = true
	m_moss.backlight = Color(0.42, 0.62, 0.48)

	var m_moss_lit := StandardMaterial3D.new()
	m_moss_lit.albedo_color = Color(0.42, 0.62, 0.44)
	m_moss_lit.roughness = 0.84
	m_moss_lit.backlight_enabled = true
	m_moss_lit.backlight = Color(0.64, 0.82, 0.60)

	var m_blossom := StandardMaterial3D.new()
	m_blossom.albedo_color = Color(0.88, 0.58, 0.66)
	m_blossom.roughness = 0.82
	m_blossom.backlight_enabled = true
	m_blossom.backlight = Color(0.98, 0.74, 0.80)

	var m_blossom_lit := StandardMaterial3D.new()
	m_blossom_lit.albedo_color = Color(0.97, 0.82, 0.86)
	m_blossom_lit.roughness = 0.78
	m_blossom_lit.backlight_enabled = true
	m_blossom_lit.backlight = Color(1.0, 0.90, 0.94)

	var m_terra := StandardMaterial3D.new()
	m_terra.albedo_color = Color(0.74, 0.40, 0.26)
	m_terra.roughness = 0.76

	var m_water := EWDioramaTerrainBuilder.make_element_mat(0, Color(0.08, 0.58, 0.84, 0.92), Color(0.84, 0.98, 1.0), 0.46, Vector2.RIGHT, null, null, -1, 1.2)
	return {
		"stone": m_stone, "gold": m_gold, "wood": m_wood,
		"moss": m_moss, "moss_lit": m_moss_lit,
		"blossom": m_blossom, "blossom_lit": m_blossom_lit,
		"terracotta": m_terra, "water": m_water,
	}


static func make_arid_bank(pack: EWVisualPack) -> Dictionary:
	var st_tex: Texture2D = pack.get_texture("mat.stone_arid") if pack != null else null
	var st_nrm: Texture2D = pack.get_normal_texture("mat.stone_arid") if pack != null else null
	var st_rgh: Texture2D = EWDioramaTerrainBuilder.get_optional_roughness(pack, "mat.stone_arid")
	var mt_tex: Texture2D = pack.get_texture("mat.metal_brass") if pack != null else null
	var mt_nrm: Texture2D = pack.get_normal_texture("mat.metal_brass") if pack != null else null

	var m_stone := EWDioramaTerrainBuilder.make_cardstock_mat(
		Color(0.78, 0.60, 0.42), Color(0.42, 0.30, 0.26), 0.80, 0.0, st_tex, st_nrm,
		{"rough_tex": st_rgh, "tex_scale": 0.38, "normal_depth": 0.56, "tex_blend": 0.64}
	)
	m_stone.set_shader_parameter("frost_continuous_mode", 1.0)
	m_stone.set_shader_parameter("backlight_tint", Color(1.0, 0.76, 0.48))
	m_stone.set_shader_parameter("backlight_strength", 0.08)

	var m_basalt := StandardMaterial3D.new()
	m_basalt.albedo_color = Color(0.22, 0.19, 0.21)
	m_basalt.roughness = 0.86
	m_basalt.metallic = 0.0

	var m_gold := StandardMaterial3D.new()
	m_gold.albedo_color = Color(0.92, 0.70, 0.34)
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

	var m_iron := StandardMaterial3D.new()
	m_iron.albedo_color = Color(0.20, 0.19, 0.22)
	m_iron.metallic = 0.58
	m_iron.roughness = 0.48

	var m_banner := StandardMaterial3D.new()
	m_banner.albedo_color = Color(0.74, 0.18, 0.14)
	m_banner.roughness = 0.84
	m_banner.cull_mode = BaseMaterial3D.CULL_DISABLED
	m_banner.backlight_enabled = true
	m_banner.backlight = Color(1.0, 0.42, 0.28)

	var m_ember := EWDioramaTerrainBuilder.make_glow_mat(Color(0.96, 0.36, 0.08), Color(1.0, 0.40, 0.08), 2.1)
	var m_fl_out := EWDioramaTerrainBuilder.make_glow_mat(Color(1.0, 0.40, 0.10), Color(1.0, 0.34, 0.06), 2.5)
	var m_fl_mid := EWDioramaTerrainBuilder.make_glow_mat(Color(1.0, 0.66, 0.18), Color(1.0, 0.58, 0.12), 3.0)
	var m_fl_core := EWDioramaTerrainBuilder.make_glow_mat(Color(1.0, 0.94, 0.56), Color(1.0, 0.86, 0.34), 3.6)
	return {
		"stone": m_stone, "basalt": m_basalt, "gold": m_gold, "iron": m_iron,
		"banner": m_banner, "ember": m_ember,
		"flame_out": m_fl_out, "flame_mid": m_fl_mid, "flame_core": m_fl_core,
	}


static func spawn_temperate_wall(root: Node3D, cx: float, base_y: float, cz: float, bank: Dictionary) -> bool:
	return _instantiate_glb(root, TEMP_DIR + "temp_wall_pillar.glb", Vector3(cx, base_y, cz), Vector3.ZERO, Vector3(0.98, 1.0, 0.98), bank) != null


static func spawn_temperate_bridge(
	root: Node3D, cx: float, floor_y: float, cz: float, bank: Dictionary, rot_y: float = 0.0
) -> bool:
	return _instantiate_glb(
		root, TEMP_DIR + "temp_bridge_arched.glb",
		Vector3(cx, floor_y - 0.04, cz), Vector3(0.0, rot_y, 0.0), Vector3.ONE, bank
	) != null


static func spawn_temperate_stairs(root: Node3D, pos: Vector3, rot_y: float, bank: Dictionary) -> bool:
	return _instantiate_glb(root, TEMP_DIR + "temp_stairs.glb", pos, Vector3(0.0, rot_y, 0.0), Vector3(0.96, 1.0, 0.96), bank) != null


static func spawn_arid_wall(root: Node3D, cx: float, base_y: float, cz: float, bank: Dictionary) -> bool:
	return _instantiate_glb(root, ARID_DIR + "arid_wall_buttress.glb", Vector3(cx, base_y, cz), Vector3.ZERO, Vector3(0.98, 1.0, 0.98), bank) != null


static func spawn_arid_bridge(
	root: Node3D, cx: float, floor_y: float, cz: float, bank: Dictionary, rot_y: float = 0.0
) -> bool:
	return _instantiate_glb(
		root, ARID_DIR + "arid_bridge_iron.glb",
		Vector3(cx, floor_y - 0.04, cz), Vector3(0.0, rot_y, 0.0), Vector3.ONE, bank
	) != null


static func spawn_arid_stairs(root: Node3D, pos: Vector3, rot_y: float, bank: Dictionary) -> bool:
	return _instantiate_glb(root, ARID_DIR + "arid_stairs.glb", pos, Vector3(0.0, rot_y, 0.0), Vector3(0.96, 1.0, 0.96), bank) != null


static func _spawn_atelier_table_and_tray(
	desk_root: Node3D, fw: float, fh: float, pack: EWVisualPack,
	desk_tint: Color, velvet_col: Color, apron_mat: Material, gold_m: Material
) -> void:
	var cx := fw * 0.5
	var cz := fh * 0.5
	var dk_tex: Texture2D = pack.get_texture("mat.desk_atelier") if pack != null else null
	var dk_nrm: Texture2D = pack.get_normal_texture("mat.desk_atelier") if pack != null else null
	var studio_mat := StandardMaterial3D.new()
	studio_mat.albedo_color = desk_tint
	studio_mat.roughness = 0.90
	studio_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	if dk_tex != null:
		studio_mat.albedo_texture = dk_tex
		studio_mat.uv1_scale = Vector3(11.0, 11.0, 1.0)
	if dk_nrm != null:
		studio_mat.normal_enabled = true
		studio_mat.normal_texture = dk_nrm
		studio_mat.normal_scale = 0.26
	var gfm := PlaneMesh.new()
	gfm.size = Vector2(54.0, 54.0)
	var floor_mi := EWDioramaTerrainBuilder.spawn_mesh(desk_root, gfm, studio_mat, Vector3(cx, -1.08, cz), Vector3.ZERO, true)
	floor_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC

	# Recessed velvet-lined brass gallery mat + stepped sanctuary courtyard apron (zero overlap w/ board plinth!)
	var vel_tex: Texture2D = pack.get_texture("mat.velvet_cloth") if pack != null else null
	var vel_nrm: Texture2D = pack.get_normal_texture("mat.velvet_cloth") if pack != null else null
	var vel_mat := StandardMaterial3D.new()
	vel_mat.albedo_color = velvet_col
	vel_mat.roughness = 0.92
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
	var apron_mi := EWDioramaTerrainBuilder.spawn_mesh(desk_root, apron_bm, apron_mat, Vector3(cx, -0.93, cz))
	apron_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	# Champagne-gold base fillet strictly at apron base (y=-0.985) so carved stone apron top stays 100% exposed!
	var apron_trim := BoxMesh.new()
	apron_trim.size = Vector3(fw + 2.44, 0.048, fh + 2.44)
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, apron_trim, gold_m, Vector3(cx, -0.985, cz), Vector3.ZERO, true)


static func _spawn_window_mullions(desk_root: Node3D, pos: Vector3, rot_deg: Vector3) -> void:
	var mull_root := Node3D.new()
	mull_root.name = "WindowMullionShadowCaster"
	mull_root.set_meta("no_batch", true)
	mull_root.position = pos
	mull_root.rotation_degrees = rot_deg
	desk_root.add_child(mull_root)
	for mx: float in [-4.8, 0.0, 4.8]:
		var vbar := EWDioramaTerrainBuilder.spawn_mesh(mull_root, BoxMesh.new(), null, Vector3(mx, 0.0, 0.0))
		(vbar.mesh as BoxMesh).size = Vector3(0.46, 13.0, 0.22)
		vbar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for my: float in [-4.4, 0.0, 4.4]:
		var hbar := EWDioramaTerrainBuilder.spawn_mesh(mull_root, BoxMesh.new(), null, Vector3(0.0, my, 0.0))
		(hbar.mesh as BoxMesh).size = Vector3(13.0, 0.46, 0.22)
		hbar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


static func _spawn_catch_basin(desk_root: Node3D, pos: Vector3, yaw: float, bank: Dictionary) -> void:
	var st_m := bank["stone"] as Material
	var g_m := bank["gold"] as Material
	var w_m := bank["water"] as Material
	var rot := Vector3(0.0, yaw, 0.0)
	var rim := BoxMesh.new()
	rim.size = Vector3(1.10, 0.18, 0.72)
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, rim, st_m, pos + Vector3(0.0, 0.09, 0.0), rot)
	var trim := BoxMesh.new()
	trim.size = Vector3(1.14, 0.028, 0.76)
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, trim, g_m, pos + Vector3(0.0, 0.185, 0.0), rot, true)
	var pool := PlaneMesh.new()
	pool.size = Vector2(0.88, 0.52)
	EWDioramaTerrainBuilder.spawn_mesh(desk_root, pool, w_m, pos + Vector3(0.0, 0.188, 0.0), rot, true)


static func spawn_temperate_aqueduct_periphery(
	desk_root: Node3D, fw: float, fh: float, pack: EWVisualPack, has_gpu: bool, lantern_lights: Array[Dictionary]
) -> void:
	var bank := make_temperate_bank(pack)
	var cx := fw * 0.5
	var cz := fh * 0.5
	var apron_y := -0.82

	# 1. Sunlit Pale-Oak Atelier Tabletop + Peacock-Teal Velvet & Brass Gallery Frame + Courtyard Apron
	_spawn_atelier_table_and_tray(
		desk_root, fw, fh, pack, Color(0.88, 0.84, 0.77),
		Color(0.36, 0.64, 0.66), bank["stone"] as Material, bank["gold"] as Material
	)

	# 2. Sculpted Aqueduct Colonnade Wings Framing North & East Sanctuary
	_instantiate_glb(desk_root, TEMP_DIR + "temp_aqueduct_arch.glb", Vector3(cx - 0.15, apron_y, -0.64), Vector3.ZERO, Vector3(1.04, 0.88, 0.94), bank)
	_instantiate_glb(
		desk_root, TEMP_DIR + "temp_aqueduct_arch.glb",
		Vector3(fw + 0.64, apron_y, cz - 0.25), Vector3(0.0, -PI * 0.5, 0.0), Vector3(1.00, 0.86, 0.92), bank
	)

	# 3. Sculpted Travertine Ceremonial Steps flush against outer apron perimeter
	_instantiate_glb(desk_root, TEMP_DIR + "temp_stairs.glb", Vector3(-1.38, -1.01, 3.3), Vector3(0.0, -PI * 0.5, 0.0), Vector3(0.92, 0.38, 0.92), bank)
	_instantiate_glb(desk_root, TEMP_DIR + "temp_stairs.glb", Vector3(3.5, -1.01, fh + 1.38), Vector3.ZERO, Vector3(0.92, 0.38, 0.92), bank)

	# 4. Sculpted Waterfall Spouts, Translucent Aqua Cascades & Carved Catch-Basins
	var wf_mat := EWDioramaTerrainBuilder.make_element_mat(7, Color(0.08, 0.60, 0.86, 0.86), Color(0.90, 0.99, 1.0), 0.48, Vector2(0.0, 1.0), null, null, 1, 2.4)
	for sp_d: Array in [
		[Vector3(2.2, 1.68, -0.50), Vector3.ZERO, Vector3(2.2, 0.48, -0.34), Vector2(0.42, 2.2), Vector3(2.2, apron_y, -0.46), 0.0],
		[Vector3(fw + 0.50, 1.65, 2.4), Vector3(0.0, -PI * 0.5, 0.0), Vector3(fw + 0.34, 0.46, 2.4), Vector2(0.42, 2.2), Vector3(fw + 0.46, apron_y, 2.4), -PI * 0.5],
	]:
		_instantiate_glb(desk_root, TEMP_DIR + "temp_waterfall_spout.glb", sp_d[0] as Vector3, sp_d[1] as Vector3, Vector3(0.88, 0.88, 0.88), bank)
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, EWDioramaTerrainBuilder.make_quad(sp_d[3] as Vector2, 5), wf_mat, sp_d[2] as Vector3, sp_d[1] as Vector3, true)
		_spawn_catch_basin(desk_root, sp_d[4] as Vector3, float(sp_d[5]), bank)

	# 5. Sculpted Bonsai Hinoki Cypress & Sakura Blossom Planters Framing the Courtyard
	for cp: Array in [
		[Vector3(-1.46, -1.01, 0.95), 0.3, 0.94], [Vector3(-1.48, -1.01, 5.75), 1.4, 0.90],
		[Vector3(fw + 1.46, -1.01, -1.05), -0.6, 1.00], [Vector3(fw + 1.46, -1.01, fh - 1.05), 0.9, 0.92],
	]:
		var s := float(cp[2])
		_instantiate_glb(desk_root, TEMP_DIR + "temp_cypress_origami.glb", cp[0] as Vector3, Vector3(0.0, float(cp[1]), 0.0), Vector3(s, s, s), bank)
	for bp: Array in [
		[Vector3(-1.38, -1.01, -1.05), 0.45, 0.96], [Vector3(fw + 1.46, -1.01, 5.10), -0.8, 0.94],
	]:
		var bs := float(bp[2])
		_instantiate_glb(desk_root, TEMP_DIR + "temp_blossom_origami.glb", bp[0] as Vector3, Vector3(0.0, float(bp[1]), 0.0), Vector3(bs, bs, bs), bank)

	if has_gpu:
		_spawn_window_mullions(desk_root, Vector3(-6.4, 6.6, -1.6), Vector3(-30.0, -50.0, 0.0))
		for lp: Vector3 in [Vector3(cx - 1.0, 1.45, -0.52), Vector3(fw + 0.52, 1.45, cz)]:
			var omni := EWDioramaTerrainBuilder.spawn_omni_light(desk_root, lp, Color(1.0, 0.84, 0.52), 1.05, 4.4, 1.35)
			lantern_lights.append({"light": omni, "base": 1.05, "phase": lp.x + lp.z})

	EWDioramaMeshBatcher.batch_static_subtree(desk_root)


static func spawn_arid_forge_periphery(
	desk_root: Node3D, fw: float, fh: float, is_boss: bool, pack: EWVisualPack,
	has_gpu: bool, lantern_lights: Array[Dictionary], astrolabe_rings: Array[Node3D]
) -> void:
	var bank := make_arid_bank(pack)
	var cx := fw * 0.5
	var cz := fh * 0.5
	var apron_y := -0.82
	var gold_m := bank["gold"] as Material

	# 1. Sun-Warmed Sandstone Atelier Tabletop + Royal-Crimson Velvet & Brass Tray + Obsidian Foundry Apron
	var dk_tint := Color(0.70, 0.65, 0.62) if is_boss else Color(0.86, 0.81, 0.75)
	_spawn_atelier_table_and_tray(
		desk_root, fw, fh, pack, dk_tint,
		Color(0.66, 0.30, 0.28), bank["basalt"] as Material, gold_m
	)

	# 2. Sculpted Pointed Foundry Forge Arches (with properly anchored iron-bar cloth banners!)
	_instantiate_glb(desk_root, ARID_DIR + "arid_forge_arch.glb", Vector3(cx - 1.55, apron_y, -0.64), Vector3(0.0, 0.04, 0.0), Vector3(0.90, 0.84, 0.90), bank)
	_instantiate_glb(desk_root, ARID_DIR + "arid_forge_arch.glb", Vector3(cx + 1.85, apron_y, -0.64), Vector3(0.0, -0.04, 0.0), Vector3(0.90, 0.84, 0.90), bank)
	_instantiate_glb(
		desk_root, ARID_DIR + "arid_forge_arch.glb",
		Vector3(fw + 0.64, apron_y, cz + 0.45), Vector3(0.0, -PI * 0.5, 0.0), Vector3(0.88, 0.82, 0.88), bank
	)

	# 3. Sculpted Origami-Flame Foundry Smokestack Braziers + Hexagonal Basalt Column Clusters
	for bi in range(3):
		var bp_list: Array = [
			[Vector3(-1.38, -1.01, -0.96), 0.35, 0.94], [Vector3(fw + 1.42, -1.01, -1.02), -0.4, 0.98],
			[Vector3(fw + 1.44, -1.01, fh - 1.05), 0.8, 0.90],
		]
		var bp: Array = bp_list[bi]
		var s := float(bp[2])
		var pos := bp[0] as Vector3
		_instantiate_glb(desk_root, ARID_DIR + "arid_smokestack_brazier.glb", pos, Vector3(0.0, float(bp[1]), 0.0), Vector3(s, s, s), bank)
		if has_gpu and bi != 1:
			var bl := EWDioramaTerrainBuilder.spawn_omni_light(desk_root, pos + Vector3(0.0, 1.92 * s, 0.0), Color(1.0, 0.54, 0.16), 2.1, 4.6, 1.35)
			lantern_lights.append({"light": bl, "base": 2.1, "phase": pos.x * 1.9 + pos.z})

	for col_p: Array in [
		[Vector3(-1.52, -1.01, 1.90), 0.5, 0.94], [Vector3(-1.48, -1.01, 5.45), -0.7, 0.88],
		[Vector3(fw + 1.56, -1.01, 2.10), 1.1, 0.98], [Vector3(1.65, -1.01, fh + 1.42), 0.2, 0.80],
	]:
		var cs := float(col_p[2])
		_instantiate_glb(desk_root, ARID_DIR + "arid_basalt_column.glb", col_p[0] as Vector3, Vector3(0.0, float(col_p[1]), 0.0), Vector3(cs, cs, cs), bank)

	# 4. Boss Furnace Sculpted Astrolabe Pedestal + 3 Animated Rotating Astrolabe Rings (no_batch!)
	if is_boss:
		var astro_center := Vector3(fw + 0.52, 1.32, -0.52)
		_instantiate_glb(desk_root, ARID_DIR + "arid_boss_astrolabe.glb", Vector3(fw + 0.52, -1.01, -0.52), Vector3.ZERO, Vector3(0.88, 0.84, 0.88), bank)
		var rune_mat := EWDioramaTerrainBuilder.make_element_mat(8, Color(0.20, 0.84, 1.0, 0.92), Color(1.0, 0.88, 0.44), 1.45, Vector2.RIGHT, null, null, 1, 1.2)
		for rd: Array in [
			[1.06, 1.18, Vector3(1.18, -0.68, 0.26), gold_m],
			[1.42, 1.54, Vector3(0.95, -0.68, -0.42), gold_m],
			[1.76, 1.86, Vector3(1.36, -0.68, 0.14), rune_mat],
		]:
			var pivot := Node3D.new()
			pivot.set_meta("no_batch", true)
			pivot.position = astro_center
			pivot.rotation = rd[2] as Vector3
			EWDioramaTerrainBuilder.spawn_mesh(pivot, EWDioramaTerrainBuilder.make_torus(float(rd[0]), float(rd[1]), 36, 8), rd[3] as Material, Vector3.ZERO)
			var rad_m := (float(rd[0]) + float(rd[1])) * 0.5
			for ni in range(4):
				var na := float(ni) * PI * 0.5
				var orb := SphereMesh.new()
				orb.radius = 0.12
				orb.height = 0.24
				EWDioramaTerrainBuilder.spawn_mesh(pivot, orb, gold_m, Vector3(cos(na) * rad_m, 0.0, sin(na) * rad_m))
			desk_root.add_child(pivot)
			astrolabe_rings.append(pivot)
		if has_gpu:
			EWDioramaTerrainBuilder.spawn_omni_light(desk_root, astro_center, Color(1.0, 0.74, 0.34), 2.2, 6.2, 1.3)

	if has_gpu:
		_spawn_window_mullions(desk_root, Vector3(-6.4, 6.4, -1.4), Vector3(-28.0, -54.0, 0.0))

	EWDioramaMeshBatcher.batch_static_subtree(desk_root)
