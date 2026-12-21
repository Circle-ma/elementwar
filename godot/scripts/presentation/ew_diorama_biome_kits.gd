class_name EWDioramaBiomeKits
extends RefCounted

## ELEMENT WARS v5 - Sculpted Blender .glb Studio Diorama Kits for Temperate Aqueduct & Arid Forge / Boss
## Mirrors EWDioramaFrostKit: sunlit studio tabletop + physical SHADOWS_ONLY window-mullion shadows +
## sculpted .glb architecture, bridges, walls, origami trees, folded-paper flame braziers & 3 rotating
## astrolabe rings for boss_furnace. Strictly read-only vs EWState and 100% headless-safe.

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
		if "flame_core" in nm:
			chosen = mats.get("flame_core", null) as Material
		elif "flame_mid" in nm:
			chosen = mats.get("flame_mid", null) as Material
		elif "flame" in nm:
			chosen = mats.get("flame_out", null) as Material
		elif "banner" in nm:
			chosen = mats.get("banner", null) as Material
		elif "blossom" in nm:
			chosen = mats.get("blossom", null) as Material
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
		elif "gold" in nm or "ring" in nm or "cornice" in nm or "finial" in nm or "rivet" in nm or "tooth" in nm or "strut" in nm:
			chosen = mats.get("gold", null) as Material
		else:
			chosen = mats.get("stone", null) as Material
		if chosen != null:
			mi.material_override = chosen
	for ch in node.get_children():
		_bind_materials_recursive(ch, mats)


static func _make_filigree_tex(col_outer: Color, col_inner: Color) -> ImageTexture:
	var sz := 256
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var m := 10
	for i in range(m, sz - m):
		for d in range(3):
			img.set_pixel(i, m + d, col_outer)
			img.set_pixel(i, sz - m - 1 - d, col_outer)
			img.set_pixel(m + d, i, col_outer)
			img.set_pixel(sz - m - 1 - d, i, col_outer)
	var m2 := 21
	for i in range(m2, sz - m2):
		img.set_pixel(i, m2, col_inner)
		img.set_pixel(i, sz - m2 - 1, col_inner)
		img.set_pixel(m2, i, col_inner)
		img.set_pixel(sz - m2 - 1, i, col_inner)
	for c_pt: Vector2i in [
		Vector2i(m + 14, m + 14), Vector2i(sz - m - 15, m + 14),
		Vector2i(m + 14, sz - m - 15), Vector2i(sz - m - 15, sz - m - 15),
	]:
		for dy in range(-7, 8):
			for dx in range(-7, 8):
				var md := absi(dx) + absi(dy)
				if md == 6 or md == 7 or md <= 2:
					img.set_pixel(c_pt.x + dx, c_pt.y + dy, col_outer)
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
		_arid_filigree_tex = _make_filigree_tex(Color(0.84, 0.58, 0.22, 0.88), Color(0.84, 0.58, 0.22, 0.45))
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

	var m_stone := EWDioramaTerrainBuilder.make_cardstock_mat(
		Color(0.90, 0.85, 0.76), Color(0.56, 0.52, 0.48), 0.80, 0.0, st_tex, st_nrm,
		{"rough_tex": st_rgh, "tex_scale": 0.36, "normal_depth": 0.52, "tex_blend": 0.62}
	)
	m_stone.set_shader_parameter("frost_continuous_mode", 1.0)
	m_stone.set_shader_parameter("backlight_tint", Color(1.0, 0.94, 0.82))
	m_stone.set_shader_parameter("backlight_strength", 0.10)

	var m_gold := StandardMaterial3D.new()
	m_gold.albedo_color = Color(0.86, 0.69, 0.34)
	m_gold.metallic = 0.86
	m_gold.roughness = 0.24

	var m_wood := StandardMaterial3D.new()
	m_wood.albedo_color = Color(0.56, 0.38, 0.24)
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
	m_moss.albedo_color = Color(0.38, 0.50, 0.42)
	m_moss.roughness = 0.88
	m_moss.backlight_enabled = true
	m_moss.backlight = Color(0.56, 0.68, 0.56)

	var m_blossom := StandardMaterial3D.new()
	m_blossom.albedo_color = Color(0.96, 0.76, 0.80)
	m_blossom.roughness = 0.80
	m_blossom.backlight_enabled = true
	m_blossom.backlight = Color(1.0, 0.86, 0.90)

	var m_terra := StandardMaterial3D.new()
	m_terra.albedo_color = Color(0.76, 0.42, 0.28)
	m_terra.roughness = 0.78

	var m_water := EWDioramaTerrainBuilder.make_element_mat(0, Color(0.08, 0.58, 0.84, 0.92), Color(0.84, 0.98, 1.0), 0.46, Vector2.RIGHT, null, null, -1, 1.2)
	return {
		"stone": m_stone, "gold": m_gold, "wood": m_wood,
		"moss": m_moss, "blossom": m_blossom, "terracotta": m_terra, "water": m_water,
	}


static func make_arid_bank(pack: EWVisualPack) -> Dictionary:
	var st_tex: Texture2D = pack.get_texture("mat.stone_arid") if pack != null else null
	var st_nrm: Texture2D = pack.get_normal_texture("mat.stone_arid") if pack != null else null
	var st_rgh: Texture2D = EWDioramaTerrainBuilder.get_optional_roughness(pack, "mat.stone_arid")

	var m_stone := EWDioramaTerrainBuilder.make_cardstock_mat(
		Color(0.80, 0.62, 0.44), Color(0.42, 0.30, 0.26), 0.80, 0.0, st_tex, st_nrm,
		{"rough_tex": st_rgh, "tex_scale": 0.38, "normal_depth": 0.56, "tex_blend": 0.64}
	)
	m_stone.set_shader_parameter("frost_continuous_mode", 1.0)
	m_stone.set_shader_parameter("backlight_tint", Color(1.0, 0.76, 0.48))
	m_stone.set_shader_parameter("backlight_strength", 0.08)

	var m_basalt := StandardMaterial3D.new()
	m_basalt.albedo_color = Color(0.22, 0.20, 0.25)
	m_basalt.roughness = 0.74
	m_basalt.metallic = 0.12

	var m_gold := StandardMaterial3D.new()
	m_gold.albedo_color = Color(0.88, 0.66, 0.30)
	m_gold.metallic = 0.88
	m_gold.roughness = 0.24

	var m_iron := StandardMaterial3D.new()
	m_iron.albedo_color = Color(0.24, 0.27, 0.34)
	m_iron.metallic = 0.80
	m_iron.roughness = 0.38

	var m_banner := StandardMaterial3D.new()
	m_banner.albedo_color = Color(0.76, 0.18, 0.14)
	m_banner.roughness = 0.82
	m_banner.cull_mode = BaseMaterial3D.CULL_DISABLED
	m_banner.backlight_enabled = true
	m_banner.backlight = Color(1.0, 0.42, 0.28)

	var m_fl_out := EWDioramaTerrainBuilder.make_glow_mat(Color(1.0, 0.40, 0.10), Color(1.0, 0.34, 0.06), 2.8)
	var m_fl_mid := EWDioramaTerrainBuilder.make_glow_mat(Color(1.0, 0.66, 0.18), Color(1.0, 0.58, 0.12), 3.4)
	var m_fl_core := EWDioramaTerrainBuilder.make_glow_mat(Color(1.0, 0.94, 0.56), Color(1.0, 0.86, 0.34), 4.2)
	return {
		"stone": m_stone, "basalt": m_basalt, "gold": m_gold, "iron": m_iron,
		"banner": m_banner, "flame_out": m_fl_out, "flame_mid": m_fl_mid, "flame_core": m_fl_core,
	}


static func spawn_temperate_wall(root: Node3D, cx: float, base_y: float, cz: float, bank: Dictionary) -> bool:
	return _instantiate_glb(root, TEMP_DIR + "temp_wall_pillar.glb", Vector3(cx, base_y, cz), Vector3.ZERO, Vector3(0.96, 1.0, 0.96), bank) != null


static func spawn_temperate_bridge(
	root: Node3D, cx: float, floor_y: float, cz: float, bank: Dictionary, rot_y: float = 0.0
) -> bool:
	return _instantiate_glb(
		root, TEMP_DIR + "temp_bridge_arched.glb",
		Vector3(cx, floor_y - 0.04, cz), Vector3(0.0, rot_y, 0.0), Vector3(0.94, 1.0, 0.96), bank
	) != null


static func spawn_arid_wall(root: Node3D, cx: float, base_y: float, cz: float, bank: Dictionary) -> bool:
	return _instantiate_glb(root, ARID_DIR + "arid_wall_buttress.glb", Vector3(cx, base_y, cz), Vector3.ZERO, Vector3(0.96, 1.0, 0.96), bank) != null


static func spawn_arid_bridge(
	root: Node3D, cx: float, floor_y: float, cz: float, bank: Dictionary, rot_y: float = 0.0
) -> bool:
	return _instantiate_glb(
		root, ARID_DIR + "arid_bridge_iron.glb",
		Vector3(cx, floor_y - 0.04, cz), Vector3(0.0, rot_y, 0.0), Vector3(0.94, 1.0, 0.96), bank
	) != null


static func _spawn_window_mullions(desk_root: Node3D, pos: Vector3, rot_deg: Vector3) -> void:
	var mull_root := Node3D.new()
	mull_root.name = "WindowMullionShadowCaster"
	mull_root.position = pos
	mull_root.rotation_degrees = rot_deg
	desk_root.add_child(mull_root)
	for mx: float in [-5.0, 0.0, 5.0]:
		var vbar := EWDioramaTerrainBuilder.spawn_mesh(mull_root, BoxMesh.new(), null, Vector3(mx, 0.0, 0.0))
		(vbar.mesh as BoxMesh).size = Vector3(0.52, 14.0, 0.24)
		vbar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for my: float in [-4.5, 0.0, 4.5]:
		var hbar := EWDioramaTerrainBuilder.spawn_mesh(mull_root, BoxMesh.new(), null, Vector3(0.0, my, 0.0))
		(hbar.mesh as BoxMesh).size = Vector3(14.0, 0.52, 0.24)
		hbar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


static func spawn_temperate_aqueduct_periphery(
	desk_root: Node3D, fw: float, fh: float, pack: EWVisualPack, has_gpu: bool, lantern_lights: Array[Dictionary]
) -> void:
	var bank := make_temperate_bank(pack)
	var cx := fw * 0.5
	var cz := fh * 0.5

	# 1. Sunlit Warm-Cream Travertine Atelier Tabletop (receiving real window-mullion shadows!)
	var studio_mat := StandardMaterial3D.new()
	studio_mat.albedo_color = Color(0.91, 0.88, 0.82)
	studio_mat.roughness = 0.93
	var gfm := PlaneMesh.new()
	gfm.size = Vector2(90.0, 90.0)
	var floor_mi := EWDioramaTerrainBuilder.spawn_mesh(desk_root, gfm, studio_mat, Vector3(cx, -0.95, cz), Vector3.ZERO, false)
	floor_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC

	# 2. Sleek Flush Travertine Plinth Base
	var terr_a := EWDioramaTerrainBuilder.spawn_mesh(desk_root, BoxMesh.new(), bank["stone"] as Material, Vector3(cx, -0.82, cz))
	(terr_a.mesh as BoxMesh).size = Vector3(fw + 0.44, 0.26, fh + 0.44)
	terr_a.gi_mode = GeometryInstance3D.GI_MODE_STATIC

	# 3. Sculpted Aqueduct Colonnade Wings Framing North & East Sanctuary
	_instantiate_glb(desk_root, TEMP_DIR + "temp_aqueduct_arch.glb", Vector3(cx - 0.15, -0.68, -0.58), Vector3.ZERO, Vector3(1.06, 0.90, 0.96), bank)
	_instantiate_glb(
		desk_root, TEMP_DIR + "temp_aqueduct_arch.glb",
		Vector3(fw + 0.58, -0.68, cz - 0.25), Vector3(0.0, -PI * 0.5, 0.0), Vector3(1.02, 0.88, 0.94), bank
	)

	# 4. Sculpted Travertine Ceremonial Steps on outer plinth perimeter (never obstructing playable tiles!)
	_instantiate_glb(desk_root, TEMP_DIR + "temp_stairs.glb", Vector3(-0.36, -0.78, 3.5), Vector3(0.0, -PI * 0.5, 0.0), Vector3(0.95, 1.05, 0.95), bank)
	_instantiate_glb(desk_root, TEMP_DIR + "temp_stairs.glb", Vector3(3.5, -0.78, fh + 0.36), Vector3.ZERO, Vector3(0.95, 1.05, 0.95), bank)

	# 5. Sculpted Waterfall Spouts & Translucent Aqua Cascades
	var wf_mat := EWDioramaTerrainBuilder.make_element_mat(7, Color(0.08, 0.62, 0.88, 0.86), Color(0.90, 0.99, 1.0), 0.52, Vector2(0.0, 1.0), null, null, 1, 3.2)
	for sp_d: Array in [
		[Vector3(2.2, 1.85, -0.45), Vector3.ZERO, Vector3(2.2, 0.72, -0.32), Vector2(0.42, 2.1)],
		[Vector3(fw + 0.45, 1.82, 2.4), Vector3(0.0, -PI * 0.5, 0.0), Vector3(fw + 0.32, 0.70, 2.4), Vector2(0.42, 2.1)],
	]:
		_instantiate_glb(desk_root, TEMP_DIR + "temp_waterfall_spout.glb", sp_d[0] as Vector3, sp_d[1] as Vector3, Vector3(0.9, 0.9, 0.9), bank)
		EWDioramaTerrainBuilder.spawn_mesh(desk_root, EWDioramaTerrainBuilder.make_quad(sp_d[3] as Vector2, 5), wf_mat, sp_d[2] as Vector3, sp_d[1] as Vector3, true)

	# 6. Origami Cypress & Sakura Blossom Trees in Stone Planters framing the Courtyard
	for cp: Array in [
		[Vector3(-1.05, -0.92, 0.65), 0.3, 0.96], [Vector3(-1.10, -0.92, 4.85), 1.4, 0.88],
		[Vector3(fw + 1.15, -0.92, -0.95), -0.6, 1.02], [Vector3(fw + 1.18, -0.92, fh - 1.1), 0.9, 0.92],
	]:
		var s := float(cp[2])
		_instantiate_glb(desk_root, TEMP_DIR + "temp_cypress_origami.glb", cp[0] as Vector3, Vector3(0.0, float(cp[1]), 0.0), Vector3(s, s, s), bank)
	for bp: Array in [
		[Vector3(-1.02, -0.92, -0.95), 0.45, 0.98], [Vector3(fw + 1.15, -0.92, 5.25), -0.8, 0.92],
	]:
		var bs := float(bp[2])
		_instantiate_glb(desk_root, TEMP_DIR + "temp_blossom_origami.glb", bp[0] as Vector3, Vector3(0.0, float(bp[1]), 0.0), Vector3(bs, bs, bs), bank)

	if has_gpu:
		_spawn_window_mullions(desk_root, Vector3(-7.6, 7.6, -1.8), Vector3(-30.0, -50.0, 0.0))
		for lp: Vector3 in [Vector3(cx - 1.0, 1.55, -0.45), Vector3(fw + 0.45, 1.55, cz)]:
			var omni := EWDioramaTerrainBuilder.spawn_omni_light(desk_root, lp, Color(1.0, 0.84, 0.52), 1.25, 5.8, 1.25)
			lantern_lights.append({"light": omni, "base": 1.25, "phase": lp.x + lp.z})
		var rp := ReflectionProbe.new()
		rp.position = Vector3(cx, 1.4, cz)
		rp.size = Vector3(fw + 10.0, 9.0, fh + 10.0)
		rp.update_mode = ReflectionProbe.UPDATE_ONCE
		desk_root.add_child(rp)


static func spawn_arid_forge_periphery(
	desk_root: Node3D, fw: float, fh: float, is_boss: bool, pack: EWVisualPack,
	has_gpu: bool, lantern_lights: Array[Dictionary], astrolabe_rings: Array[Node3D]
) -> void:
	var bank := make_arid_bank(pack)
	var cx := fw * 0.5
	var cz := fh * 0.5
	var gold_m := bank["gold"] as Material

	# 1. Sun-Warmed Alabaster-Sandstone Atelier Tabletop (clean cool-shadow bounce against terracotta board!)
	var studio_mat := StandardMaterial3D.new()
	studio_mat.albedo_color = Color(0.76, 0.72, 0.69) if is_boss else Color(0.88, 0.84, 0.79)
	studio_mat.roughness = 0.92
	var gfm := PlaneMesh.new()
	gfm.size = Vector2(90.0, 90.0)
	var floor_mi := EWDioramaTerrainBuilder.spawn_mesh(desk_root, gfm, studio_mat, Vector3(cx, -0.95, cz), Vector3.ZERO, false)
	floor_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC

	# 2. Sleek Flush Obsidian-Sandstone Diorama Plinth
	var terr_a := EWDioramaTerrainBuilder.spawn_mesh(desk_root, BoxMesh.new(), bank["basalt"] as Material, Vector3(cx, -0.82, cz))
	(terr_a.mesh as BoxMesh).size = Vector3(fw + 0.46, 0.26, fh + 0.46)
	terr_a.gi_mode = GeometryInstance3D.GI_MODE_STATIC

	# 3. Sculpted Pointed Foundry Forge Arches Framing North & East Periphery
	_instantiate_glb(desk_root, ARID_DIR + "arid_forge_arch.glb", Vector3(cx - 1.55, -0.68, -0.56), Vector3(0.0, 0.04, 0.0), Vector3(0.92, 0.86, 0.92), bank)
	_instantiate_glb(desk_root, ARID_DIR + "arid_forge_arch.glb", Vector3(cx + 1.85, -0.68, -0.56), Vector3(0.0, -0.04, 0.0), Vector3(0.92, 0.86, 0.92), bank)
	_instantiate_glb(
		desk_root, ARID_DIR + "arid_forge_arch.glb",
		Vector3(fw + 0.56, -0.68, cz + 0.45), Vector3(0.0, -PI * 0.5, 0.0), Vector3(0.90, 0.84, 0.90), bank
	)

	# 4. Sculpted Origami-Flame Foundry Smokestack Braziers + Basalt Column Clusters
	for bp: Array in [
		[Vector3(-0.88, -0.92, -0.78), 0.35, 0.96], [Vector3(fw + 0.95, -0.92, -0.82), -0.4, 1.02],
		[Vector3(fw + 1.05, -0.92, fh - 0.95), 0.8, 0.92],
	]:
		var s := float(bp[2])
		var pos := bp[0] as Vector3
		_instantiate_glb(desk_root, ARID_DIR + "arid_smokestack_brazier.glb", pos, Vector3(0.0, float(bp[1]), 0.0), Vector3(s, s, s), bank)
		if has_gpu:
			var bl := EWDioramaTerrainBuilder.spawn_omni_light(desk_root, pos + Vector3(0.0, 1.95 * s, 0.0), Color(1.0, 0.54, 0.16), 2.4, 6.2, 1.2)
			lantern_lights.append({"light": bl, "base": 2.4, "phase": pos.x * 1.9 + pos.z})

	for col_p: Array in [
		[Vector3(-1.25, -0.94, 1.85), 0.5, 0.95], [Vector3(-1.18, -0.94, 5.45), -0.7, 0.88],
		[Vector3(fw + 1.35, -0.94, 2.10), 1.1, 1.00], [Vector3(1.65, -0.94, fh + 0.92), 0.2, 0.82],
	]:
		var cs := float(col_p[2])
		_instantiate_glb(desk_root, ARID_DIR + "arid_basalt_column.glb", col_p[0] as Vector3, Vector3(0.0, float(col_p[1]), 0.0), Vector3(cs, cs, cs), bank)

	# 5. Boss Furnace Sculpted Astrolabe Pedestal + 3 Animated Rotating Astrolabe Rings (Test Contract!)
	if is_boss:
		var astro_center := Vector3(fw + 0.36, 1.38, -0.45)
		_instantiate_glb(desk_root, ARID_DIR + "arid_boss_astrolabe.glb", Vector3(fw + 0.36, -0.92, -0.45), Vector3.ZERO, Vector3(0.88, 0.82, 0.88), bank)
		var rune_mat := EWDioramaTerrainBuilder.make_element_mat(8, Color(0.20, 0.84, 1.0, 0.92), Color(1.0, 0.88, 0.44), 1.65, Vector2.RIGHT, null, null, 1, 1.4)
		for rd: Array in [
			[1.06, 1.20, Vector3(1.18, -0.68, 0.26), gold_m],
			[1.44, 1.56, Vector3(0.95, -0.68, -0.42), gold_m],
			[1.80, 1.90, Vector3(1.36, -0.68, 0.14), rune_mat],
		]:
			var pivot := Node3D.new()
			pivot.position = astro_center
			pivot.rotation = rd[2] as Vector3
			EWDioramaTerrainBuilder.spawn_mesh(pivot, EWDioramaTerrainBuilder.make_torus(float(rd[0]), float(rd[1]), 48, 12), rd[3] as Material, Vector3.ZERO)
			var rad_m := (float(rd[0]) + float(rd[1])) * 0.5
			for ni in range(4):
				var na := float(ni) * PI * 0.5
				var orb := SphereMesh.new()
				orb.radius = 0.13; orb.height = 0.26
				EWDioramaTerrainBuilder.spawn_mesh(pivot, orb, gold_m, Vector3(cos(na) * rad_m, 0.0, sin(na) * rad_m))
			desk_root.add_child(pivot)
			astrolabe_rings.append(pivot)
		if has_gpu:
			EWDioramaTerrainBuilder.spawn_omni_light(desk_root, astro_center, Color(1.0, 0.74, 0.34), 2.8, 10.5)

	if has_gpu:
		_spawn_window_mullions(desk_root, Vector3(-7.6, 7.2, -1.6), Vector3(-28.0, -54.0, 0.0))
		var rp := ReflectionProbe.new()
		rp.position = Vector3(cx, 1.4, cz)
		rp.size = Vector3(fw + 10.0, 9.0, fh + 10.0)
		rp.update_mode = ReflectionProbe.UPDATE_ONCE
		desk_root.add_child(rp)
