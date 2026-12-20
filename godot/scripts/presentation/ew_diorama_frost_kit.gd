class_name EWDioramaFrostKit
extends RefCounted

## ELEMENT WARS v5 - Sculpted Blender .glb Frost Sanctuary Kit & Optical Studio Props
## Loads museum-grade sculpted paper-cut .glb models from res://assets/models/frost/,
## re-binds crisp PBR cardstock/gold/translucent-paper-SSS/ice materials, and mounts the
## sunlit Frost Sanctuary periphery, Window-Gobo projector, 2K horizon cyclorama & outer bokeh motes.
## Strictly read-only vs EWState and 100% headless-safe.

const MODEL_DIR := "res://assets/models/frost/"
const BACKDROP_PATH := "res://assets/papercraft/backdrops/backdrop_frost_sanctuary.png"

static var _scene_cache: Dictionary = {}
static var _gobo_tex: ImageTexture = null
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
		if "pennant" in nm:
			chosen = mats.get("teal", null) as Material
		elif "ice" in nm or "icicle" in nm or "crystal" in nm:
			chosen = mats.get("ice", null) as Material
		elif "drift" in nm or "snow_cap" in nm:
			chosen = mats.get("drift", null) as Material
		elif "wood" in nm:
			chosen = mats.get("wood", null) as Material
		elif "gold" in nm or "ring" in nm or "tracery" in nm or "abacus" in nm or "keystone" in nm or "finial" in nm or "niche" in nm or "cornice" in nm:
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

	var m_snow := EWDioramaTerrainBuilder.make_cardstock_mat(
		Color(0.95, 0.97, 1.0), Color(0.56, 0.69, 0.86), 0.78, 0.0, st_tex, st_nrm,
		{"rough_tex": st_rgh, "tex_scale": 0.34, "normal_depth": 0.42, "tex_blend": 0.55}
	)
	m_snow.set_shader_parameter("frost_continuous_mode", 1.0)
	m_snow.set_shader_parameter("backlight_tint", Color(0.74, 0.88, 1.0))
	m_snow.set_shader_parameter("backlight_strength", 0.14)

	var m_drift := StandardMaterial3D.new()
	m_drift.albedo_color = Color(0.96, 0.97, 0.99)
	m_drift.roughness = 0.88
	m_drift.backlight_enabled = true
	m_drift.backlight = Color(0.80, 0.91, 1.0)

	var m_gold := StandardMaterial3D.new()
	m_gold.albedo_color = Color(0.86, 0.73, 0.44)
	m_gold.metallic = 0.88
	m_gold.roughness = 0.22

	var m_teal := StandardMaterial3D.new()
	m_teal.albedo_color = Color(0.32, 0.76, 0.70)
	m_teal.roughness = 0.78
	m_teal.cull_mode = BaseMaterial3D.CULL_DISABLED
	m_teal.backlight_enabled = true
	m_teal.backlight = Color(0.55, 0.95, 0.88)

	var m_wood := StandardMaterial3D.new()
	m_wood.albedo_color = Color(0.60, 0.44, 0.32)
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
	m_ice.albedo_color = Color(0.24, 0.76, 0.94, 0.90)
	m_ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_ice.roughness = 0.06
	m_ice.metallic = 0.06
	m_ice.emission_enabled = true
	m_ice.emission = Color(0.14, 0.62, 0.84)
	m_ice.emission_energy_multiplier = 0.55
	m_ice.backlight_enabled = true
	m_ice.backlight = Color(0.45, 0.92, 1.0)
	if st_nrm != null:
		m_ice.normal_enabled = true
		m_ice.normal_texture = st_nrm
		m_ice.normal_scale = 0.25

	return {
		"snow": m_snow,
		"drift": m_drift,
		"gold": m_gold,
		"teal": m_teal,
		"wood": m_wood,
		"ice": m_ice,
	}


static func get_window_gobo_texture() -> ImageTexture:
	if _gobo_tex != null:
		return _gobo_tex
	var sz := 256
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	for y in range(sz):
		var v := float(y) / float(sz - 1)
		for x in range(sz):
			var u := float(x) / float(sz - 1)
			var dx := (u - 0.5) * 2.0
			var dy := (v - 0.5) * 2.0
			var vig := clampf(1.0 - smoothstep(0.54, 1.02, sqrt(dx * dx + dy * dy)), 0.0, 1.0)
			var mv1 := smoothstep(0.025, 0.065, absf(u - 0.34))
			var mv2 := smoothstep(0.025, 0.065, absf(u - 0.67))
			var mh1 := smoothstep(0.025, 0.065, absf(v - 0.34))
			var mh2 := smoothstep(0.025, 0.065, absf(v - 0.67))
			var val := clampf(vig * lerpf(0.04, 1.0, mv1 * mv2 * mh1 * mh2), 0.0, 1.0)
			img.set_pixel(x, y, Color(val, val, val * 0.98))
	_gobo_tex = ImageTexture.create_from_image(img)
	return _gobo_tex


static func make_gold_hairline_decal_mat() -> StandardMaterial3D:
	if _hairline_tex == null:
		var sz := 256
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var gold := Color(0.74, 0.54, 0.18, 0.92)
		var inner := Color(0.74, 0.54, 0.18, 0.58)
		var m := 10
		for i in range(m, sz - m):
			for d in range(3):
				img.set_pixel(i, m + d, gold)
				img.set_pixel(i, sz - m - 1 - d, gold)
				img.set_pixel(m + d, i, gold)
				img.set_pixel(sz - m - 1 - d, i, gold)
		var m2 := 22
		for i in range(m2, sz - m2):
			img.set_pixel(i, m2, inner)
			img.set_pixel(i, sz - m2 - 1, inner)
			img.set_pixel(m2, i, inner)
			img.set_pixel(sz - m2 - 1, i, inner)
		# Ornate corner filigree brackets & diamonds echoing anchor_biome_frost.jpg
		for c_pt: Vector2i in [
			Vector2i(m + 14, m + 14), Vector2i(sz - m - 15, m + 14),
			Vector2i(m + 14, sz - m - 15), Vector2i(sz - m - 15, sz - m - 15),
		]:
			for dy in range(-8, 9):
				for dx in range(-8, 9):
					var md := absi(dx) + absi(dy)
					if md == 7 or md == 8 or md <= 2:
						img.set_pixel(c_pt.x + dx, c_pt.y + dy, gold)
		for edge_mid: Vector2i in [
			Vector2i(sz / 2, m + 6), Vector2i(sz / 2, sz - m - 7),
			Vector2i(m + 6, sz / 2), Vector2i(sz - m - 7, sz / 2),
		]:
			for dy in range(-4, 5):
				for dx in range(-4, 5):
					if absi(dx) + absi(dy) <= 4:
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
	var n := _instantiate_glb(root, "frost_wall_monolith.glb", Vector3(cx, base_y, cz), Vector3(0.0, 0.0, 0.0), Vector3(0.96, 1.0, 0.96), bank)
	return n != null


static func spawn_frost_bridge(root: Node3D, cx: float, floor_y: float, cz: float, bank: Dictionary) -> bool:
	var n := _instantiate_glb(root, "frost_bridge_arched.glb", Vector3(cx, floor_y - 0.06, cz), Vector3(0.0, 0.0, 0.0), Vector3(0.76, 1.0, 1.0), bank)
	return n != null


static func spawn_frost_altar_pad(root: Node3D, cx: float, floor_y: float, cz: float, bank: Dictionary) -> bool:
	var n := _instantiate_glb(root, "frost_altar_pedestal.glb", Vector3(cx, floor_y, cz), Vector3.ZERO, Vector3(0.86, 0.85, 0.86), bank)
	return n != null


static func spawn_frost_sanctuary_periphery(
	desk_root: Node3D, fw: float, fh: float, pack: EWVisualPack, has_gpu: bool, lantern_lights: Array[Dictionary]
) -> void:
	var bank := make_frost_material_bank(pack)
	var cx := fw * 0.5
	var cz := fh * 0.5

	# 1. Pure Sunlit Alabaster Studio Tabletop (swept by real directional window-mullion shadows!)
	var studio_mat := StandardMaterial3D.new()
	studio_mat.albedo_color = Color(0.84, 0.88, 0.94)
	studio_mat.roughness = 0.94
	var gfm := PlaneMesh.new()
	gfm.size = Vector2(90.0, 90.0)
	var floor_mi := EWDioramaTerrainBuilder.spawn_mesh(desk_root, gfm, studio_mat, Vector3(cx, -0.95, cz), Vector3.ZERO, false)
	floor_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC

	# 2. Single Sleek Flush Diorama Plinth (ZERO thick wide step / flat cyan squares)
	var snow_m := bank["snow"] as Material
	var gold_m := bank["gold"] as Material
	var terr_a := EWDioramaTerrainBuilder.spawn_mesh(desk_root, BoxMesh.new(), snow_m, Vector3(cx, -0.82, cz))
	(terr_a.mesh as BoxMesh).size = Vector3(fw + 0.42, 0.26, fh + 0.42)
	terr_a.gi_mode = GeometryInstance3D.GI_MODE_STATIC

	# 3. Sculpted Terrace Stairs descending from elevation-2 altar platform
	_instantiate_glb(desk_root, "frost_stairs.glb", Vector3(2.55, 0.0, 3.5), Vector3(0.0, -PI * 0.5, 0.0), Vector3(0.96, 1.0, 0.92), bank)
	_instantiate_glb(desk_root, "frost_stairs.glb", Vector3(4.5, 0.0, 4.92), Vector3(0.0, 0.0, 0.0), Vector3(0.96, 1.0, 0.92), bank)

	# 3. Two Grand Sculpted Blender .glb Frost Wind-Arches framing cleanly BELOW TopStatusCapsule
	_instantiate_glb(desk_root, "frost_arch_grand.glb", Vector3(cx - 1.55, -0.68, -0.52), Vector3(0.0, 0.05, 0.0), Vector3(0.94, 0.88, 0.94), bank)
	_instantiate_glb(desk_root, "frost_arch_grand.glb", Vector3(cx + 1.85, -0.68, -0.52), Vector3(0.0, -0.04, 0.0), Vector3(0.94, 0.88, 0.94), bank)

	# 4. Asymmetric Ruined Frost Arch w/ Hanging Icicles on East Flank
	_instantiate_glb(desk_root, "frost_arch_ruin.glb", Vector3(fw + 0.56, -0.68, fh * 0.36), Vector3(0.0, -PI * 0.48, 0.0), Vector3(0.98, 0.92, 0.98), bank)

	# 5. Carved Low Temple Balustrades Framing West & North-West Ledges (snow-capped)
	for bp: Array in [
		[Vector3(-0.56, -0.68, 2.0), PI * 0.5],
		[Vector3(-0.56, -0.68, 5.2), PI * 0.5],
		[Vector3(fw + 0.56, -0.68, 6.2), PI * 0.5],
	]:
		_instantiate_glb(desk_root, "frost_balustrade.glb", bp[0] as Vector3, Vector3(0.0, float(bp[1]), 0.0), Vector3(1.04, 0.92, 0.92), bank)

	# 6. Sculpted Organic Snowdrifts softening outer corners, arch bases & inner terrace seams
	for sd: Array in [
		[Vector3(-0.85, -0.68, 0.45), 0.35, Vector3(1.05, 0.85, 1.05)],
		[Vector3(-0.85, -0.68, fh - 0.6), -0.45, Vector3(1.1, 0.82, 0.95)],
		[Vector3(fw + 0.85, -0.68, fh - 0.5), 0.85, Vector3(1.1, 0.85, 0.95)],
		[Vector3(1.35, -0.68, -0.82), 0.12, Vector3(1.25, 0.90, 1.05)],
		[Vector3(fw - 1.35, -0.68, -0.80), -0.18, Vector3(1.2, 0.86, 1.0)],
		[Vector3(fw + 0.95, -0.68, 1.1), 1.4, Vector3(1.05, 0.92, 0.9)],
		[Vector3(2.62, 0.0, 2.45), 0.25, Vector3(0.55, 0.42, 0.55)],
		[Vector3(2.62, 0.0, 4.35), -0.35, Vector3(0.55, 0.42, 0.55)],
		[Vector3(6.15, 0.0, 4.25), 0.95, Vector3(0.55, 0.42, 0.55)],
		[Vector3(4.15, 0.0, 4.92), 0.12, Vector3(0.55, 0.42, 0.55)],
	]:
		_instantiate_glb(desk_root, "frost_snow_drift.glb", sd[0] as Vector3, Vector3(0.0, float(sd[1]), 0.0), sd[2] as Vector3, bank)

	# 7. Multi-Faceted Origami Glacial Crystal Clusters Framing the Corners
	for cl: Array in [
		[Vector3(-1.48, -0.92, 0.95), 0.4, 1.00],
		[Vector3(-1.38, -0.92, -1.05), 1.2, 1.12],
		[Vector3(fw + 1.45, -0.92, -0.95), -0.8, 1.18],
		[Vector3(fw + 1.55, -0.92, fh - 1.15), 2.1, 0.92],
		[Vector3(fw + 1.55, -0.92, 2.1), -0.3, 1.02],
	]:
		var s := float(cl[2])
		_instantiate_glb(desk_root, "frost_crystal_cluster.glb", cl[0] as Vector3, Vector3(0.0, float(cl[1]), 0.0), Vector3(s, s, s), bank)

	# 8. Two Tiny Sculpted Brass-Ring Hanging Lanterns Directly Under Grand Arch Keystones
	if has_gpu:
		for lpos: Vector3 in [Vector3(cx - 1.55, 1.92, -0.52), Vector3(cx + 1.85, 1.92, -0.52)]:
			var rod := EWDioramaTerrainBuilder.make_cyl(0.014, 0.014, 0.48, 8)
			EWDioramaTerrainBuilder.spawn_mesh(desk_root, rod, gold_m, lpos + Vector3(0.0, 0.24, 0.0))
			var ring := EWDioramaTerrainBuilder.make_torus(0.09, 0.115, 16, 8)
			EWDioramaTerrainBuilder.spawn_mesh(desk_root, ring, gold_m, lpos, Vector3(PI * 0.5, 0.0, 0.0))
			var orb_m := EWDioramaTerrainBuilder.make_glow_mat(Color(1.0, 0.90, 0.68), Color(1.0, 0.78, 0.42), 2.8)
			var orb := SphereMesh.new()
			orb.radius = 0.065; orb.height = 0.13
			EWDioramaTerrainBuilder.spawn_mesh(desk_root, orb, orb_m, lpos, Vector3.ZERO, true)
			var omni := EWDioramaTerrainBuilder.spawn_omni_light(desk_root, lpos, Color(1.0, 0.84, 0.56), 0.95, 5.2, 1.3)
			lantern_lights.append({"light": omni, "base": 0.95, "phase": lpos.x * 1.4 + lpos.z * 2.1})

		# 9. Physical SHADOWS_ONLY Studio Window-Mullion Shadow Caster Bars (real directional shadows!)
		var mull_root := Node3D.new()
		mull_root.name = "WindowMullionShadowCaster"
		mull_root.position = Vector3(-11.0, 9.5, -2.5)
		mull_root.rotation_degrees = Vector3(-28.0, -56.0, 0.0)
		desk_root.add_child(mull_root)
		for mx: float in [-4.5, 0.0, 4.5]:
			var vbar := EWDioramaTerrainBuilder.spawn_mesh(mull_root, BoxMesh.new(), null, Vector3(mx, 0.0, 0.0))
			(vbar.mesh as BoxMesh).size = Vector3(0.45, 13.0, 0.22)
			vbar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		for my: float in [-4.0, 0.0, 4.0]:
			var hbar := EWDioramaTerrainBuilder.spawn_mesh(mull_root, BoxMesh.new(), null, Vector3(0.0, my, 0.0))
			(hbar.mesh as BoxMesh).size = Vector3(13.0, 0.45, 0.22)
			hbar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

		# 10. Two Sculpted Paper-Craft Sanctuary Fire-Braziers (warm fire vs cool snow-shadow HD-2D drama!)
		var br_iron := StandardMaterial3D.new()
		br_iron.albedo_color = Color(0.24, 0.27, 0.34)
		br_iron.metallic = 0.72
		br_iron.roughness = 0.42
		var fl_outer := EWDioramaTerrainBuilder.make_glow_mat(Color(1.0, 0.48, 0.12), Color(1.0, 0.42, 0.08), 3.4)
		var fl_inner := EWDioramaTerrainBuilder.make_glow_mat(Color(1.0, 0.90, 0.48), Color(1.0, 0.80, 0.28), 4.2)
		for bpos: Vector3 in [Vector3(fw + 0.85, -0.58, fh * 0.48), Vector3(-0.45, -0.58, -0.55)]:
			EWDioramaTerrainBuilder.spawn_mesh(desk_root, EWDioramaTerrainBuilder.make_cyl(0.26, 0.16, 0.28, 8), br_iron, bpos)
			EWDioramaTerrainBuilder.spawn_mesh(desk_root, EWDioramaTerrainBuilder.make_torus(0.24, 0.28, 16, 8), gold_m, bpos + Vector3(0.0, 0.14, 0.0))
			for fi in range(4):
				var fang := float(fi) * PI * 0.5 + 0.3
				var fh_fin := 0.46 if fi % 2 == 0 else 0.34
				EWDioramaTerrainBuilder.spawn_mesh(
					desk_root, EWDioramaTerrainBuilder.make_cyl(0.02, 0.13, fh_fin, 5), fl_outer,
					bpos + Vector3(cos(fang) * 0.07, 0.26 + fh_fin * 0.42, sin(fang) * 0.07),
					Vector3(sin(fang) * 0.18, fang, -cos(fang) * 0.18), true
				)
			EWDioramaTerrainBuilder.spawn_mesh(
				desk_root, EWDioramaTerrainBuilder.make_cyl(0.015, 0.09, 0.36, 5), fl_inner, bpos + Vector3(0.0, 0.32, 0.0), Vector3.ZERO, true
			)
			var blgt := EWDioramaTerrainBuilder.spawn_omni_light(desk_root, bpos + Vector3(0.0, 0.42, 0.0), Color(1.0, 0.56, 0.18), 2.6, 5.5, 1.2)
			lantern_lights.append({"light": blgt, "base": 2.6, "phase": bpos.x * 2.1 + bpos.z * 1.3})

		# 11. 10 Delicate White Origami Paper Snowflake Stars Drifting Gently Near Arches & Altar
		var sf_m := StandardMaterial3D.new()
		sf_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sf_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sf_m.albedo_color = Color(0.96, 0.98, 1.0, 0.85)
		sf_m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var sf_q := QuadMesh.new()
		sf_q.size = Vector2(0.14, 0.026)
		for sf_p: Array in [
			[Vector3(1.1, 2.35, -0.3), 0.3], [Vector3(2.8, 2.75, -0.1), 0.8], [Vector3(4.5, 2.15, -0.4), 0.1],
			[Vector3(6.2, 2.60, 0.2), 1.2], [Vector3(3.4, 1.85, 2.1), 0.5], [Vector3(5.6, 2.05, 1.8), 1.5],
			[Vector3(7.5, 2.35, 3.2), 0.7], [Vector3(2.1, 1.65, 3.5), 2.1], [Vector3(4.9, 2.45, 3.4), 0.4],
			[Vector3(6.8, 1.75, 5.1), 1.0],
		]:
			var sp := sf_p[0] as Vector3
			var yaw := float(sf_p[1])
			for ai in range(3):
				EWDioramaTerrainBuilder.spawn_mesh(
					desk_root, sf_q, sf_m, sp, Vector3(0.25, yaw, float(ai) * (PI / 3.0)), true
				)

		# 12. Local ReflectionProbe for razor-crisp glacial ice & brass speculars
		var rp := ReflectionProbe.new()
		rp.position = Vector3(cx, 1.4, cz)
		rp.size = Vector3(fw + 10.0, 9.0, fh + 10.0)
		rp.update_mode = ReflectionProbe.UPDATE_ONCE
		desk_root.add_child(rp)
