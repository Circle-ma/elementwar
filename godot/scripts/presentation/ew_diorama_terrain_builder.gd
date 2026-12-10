class_name EWDioramaTerrainBuilder
extends RefCounted

## ELEMENT WARS v5 - Procedural 3D Japanese Papercraft Terrain, Matter & Tactical Inlay Builder
## Pure read-only geometry generator driven by EWState. Zero Blender assets required.

const TILE_SIZE: float = 1.0
const ELEV_PIT_Y: float = -0.68
const ELEV_FLOOR1_Y: float = 0.0
const ELEV_FLOOR2_Y: float = 0.50
const WALL_HEIGHT: float = 1.04

const SHADER_CARDSTOCK := preload("res://shaders/paper_cardstock_3d.gdshader")
const SHADER_ELEMENT := preload("res://shaders/paper_element_3d.gdshader")

var _mat_cache: Dictionary = {}
var _box_cache: Dictionary = {}
var _plane_mesh: PlaneMesh = null
var _cyl_mesh: CylinderMesh = null
var _prism_mesh: PrismMesh = null


static func tile_top_y(cell: EWState.Cell) -> float:
	if cell == null:
		return ELEV_FLOOR1_Y
	var t := cell.terrain
	if t.kind == EWTypes.TerrainKind.PIT:
		return ELEV_PIT_Y
	if t.kind == EWTypes.TerrainKind.WALL:
		return ELEV_FLOOR2_Y + WALL_HEIGHT * 0.55
	if t.elevation >= 2:
		return ELEV_FLOOR2_Y
	return ELEV_FLOOR1_Y


static func unit_stand_y(cell: EWState.Cell) -> float:
	if cell == null:
		return ELEV_FLOOR1_Y
	if cell.terrain.kind == EWTypes.TerrainKind.PIT:
		return ELEV_PIT_Y
	return ELEV_FLOOR2_Y if cell.terrain.elevation >= 2 else ELEV_FLOOR1_Y


static func coord_to_world(c: Vector2i, y_val: float = 0.0) -> Vector3:
	return Vector3(float(c.x) + 0.5, y_val, float(c.y) + 0.5)


static func tile_aabb(c: Vector2i, cell: EWState.Cell) -> AABB:
	var top_y := tile_top_y(cell)
	var min_y := ELEV_PIT_Y - 0.12
	if cell != null and cell.terrain.kind == EWTypes.TerrainKind.PIT:
		top_y = -0.04
	return AABB(
		Vector3(float(c.x) + 0.02, min_y, float(c.y) + 0.02),
		Vector3(0.96, maxf(0.18, top_y - min_y + 0.06), 0.96)
	)


static func biome_palette(ambient_temp: int) -> Dictionary:
	if ambient_temp == EWTypes.AmbientTemp.ARID:
		return {
			"stone": Color(0.78, 0.62, 0.45),
			"stone_alt": Color(0.71, 0.54, 0.39),
			"stone_edge": Color(0.48, 0.33, 0.24),
			"wood": Color(0.46, 0.29, 0.18),
			"wood_edge": Color(0.30, 0.18, 0.11),
			"metal": Color(0.30, 0.38, 0.48),
			"metal_edge": Color(0.18, 0.24, 0.32),
			"moss": Color(0.48, 0.46, 0.26),
			"pit": Color(0.18, 0.20, 0.30),
			"gold": Color(0.84, 0.66, 0.34),
			"shadow_tint": Color(0.42, 0.36, 0.52),
		}
	if ambient_temp == EWTypes.AmbientTemp.FROST:
		return {
			"stone": Color(0.66, 0.76, 0.86),
			"stone_alt": Color(0.56, 0.67, 0.79),
			"stone_edge": Color(0.34, 0.44, 0.58),
			"wood": Color(0.48, 0.38, 0.30),
			"wood_edge": Color(0.32, 0.24, 0.19),
			"metal": Color(0.40, 0.50, 0.64),
			"metal_edge": Color(0.24, 0.32, 0.44),
			"moss": Color(0.34, 0.64, 0.66),
			"pit": Color(0.10, 0.24, 0.42),
			"gold": Color(0.84, 0.74, 0.48),
			"shadow_tint": Color(0.34, 0.46, 0.68),
		}
	# TEMPERATE (Rich sunlit limestone & travertine cardstock + fresh botanical sage + champagne brass)
	return {
		"stone": Color(0.76, 0.71, 0.60),
		"stone_alt": Color(0.66, 0.61, 0.51),
		"stone_edge": Color(0.44, 0.40, 0.34),
		"wood": Color(0.56, 0.37, 0.23),
		"wood_edge": Color(0.36, 0.22, 0.13),
		"metal": Color(0.36, 0.44, 0.54),
		"metal_edge": Color(0.22, 0.28, 0.36),
		"moss": Color(0.28, 0.54, 0.30),
		"pit": Color(0.08, 0.24, 0.36),
		"gold": Color(0.86, 0.70, 0.38),
		"shadow_tint": Color(0.34, 0.42, 0.58),
	}


func clear_children(node: Node3D) -> void:
	for ch in node.get_children():
		node.remove_child(ch)
		ch.queue_free()


func rebuild_terrain(root: Node3D, state: EWState, pack: EWVisualPack = null) -> void:
	clear_children(root)
	if state == null:
		return
	var pal := biome_palette(state.ambient_temp)
	var stone_vk := "mat.stone_arid" if state.ambient_temp == EWTypes.AmbientTemp.ARID else (
		"mat.stone_frost" if state.ambient_temp == EWTypes.AmbientTemp.FROST else "mat.stone_temperate"
	)
	var st_tex: Texture2D = pack.get_texture(stone_vk) if pack != null else null
	var st_nrm: Texture2D = pack.get_normal_texture(stone_vk) if pack != null else null
	var wd_tex: Texture2D = pack.get_texture("mat.wood_craft") if pack != null else null
	var wd_nrm: Texture2D = pack.get_normal_texture("mat.wood_craft") if pack != null else null
	var mt_tex: Texture2D = pack.get_texture("mat.metal_brass") if pack != null else null
	var mt_nrm: Texture2D = pack.get_normal_texture("mat.metal_brass") if pack != null else null
	var mats_ctx := {
		"st_tex": st_tex, "st_nrm": st_nrm,
		"wd_tex": wd_tex, "wd_nrm": wd_nrm,
		"mt_tex": mt_tex, "mt_nrm": mt_nrm,
		"biome": state.ambient_temp,
	}

	var gold_mat := _cardstock_mat("gold_%d" % state.ambient_temp, pal["gold"], (pal["gold"] as Color).darkened(0.20), 0.24, 0.86)
	var moss_mat := _cardstock_mat("moss_%d" % state.ambient_temp, pal["moss"], (pal["moss"] as Color).darkened(0.24), 0.88, 0.0)
	var daisy_mat := _cardstock_mat("daisy", Color(0.99, 0.97, 0.92), Color(0.90, 0.86, 0.74), 0.82, 0.0)
	var pit_mat := _cardstock_mat("pit_%d" % state.ambient_temp, pal["pit"], (pal["pit"] as Color).darkened(0.28), 0.78, 0.0)

	# Chasm floor plane beneath the entire board
	var chasm := MeshInstance3D.new()
	chasm.mesh = _get_box(Vector3(float(state.width) + 0.36, 0.16, float(state.height) + 0.36))
	chasm.material_override = pit_mat
	chasm.position = Vector3(float(state.width) * 0.5, ELEV_PIT_Y - 0.08, float(state.height) * 0.5)
	chasm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(chasm)

	# Outer beveled diorama board plinth + champagne-gold mitered fillet trim
	var rim_mat := _cardstock_mat(
		"frame_%d" % state.ambient_temp, pal["stone_edge"], (pal["stone_edge"] as Color).darkened(0.26),
		0.84, 0.0, st_tex, st_nrm, 0.42, 0.65
	)
	var frame_box := MeshInstance3D.new()
	frame_box.mesh = _get_beveled_box(Vector3(float(state.width) + 0.54, 0.24, float(state.height) + 0.54), 0.045)
	frame_box.material_override = rim_mat
	frame_box.position = Vector3(float(state.width) * 0.5, ELEV_PIT_Y - 0.19, float(state.height) * 0.5)
	root.add_child(frame_box)

	var rim_gold := MeshInstance3D.new()
	rim_gold.mesh = _get_beveled_box(Vector3(float(state.width) + 0.62, 0.055, float(state.height) + 0.62), 0.018)
	rim_gold.material_override = gold_mat
	rim_gold.position = Vector3(float(state.width) * 0.5, ELEV_PIT_Y - 0.27, float(state.height) * 0.5)
	root.add_child(rim_gold)

	for y in range(state.height):
		for x in range(state.width):
			var c := Vector2i(x, y)
			var cell := state.cell_at(c)
			var t := cell.terrain
			if t.kind == EWTypes.TerrainKind.PIT:
				continue
			if t.kind == EWTypes.TerrainKind.BRIDGE:
				_build_bridge_tile(root, c, t, pal, mats_ctx, gold_mat)
			elif t.kind == EWTypes.TerrainKind.WALL:
				_build_wall_tile(root, c, t, pal, mats_ctx, gold_mat)
			else:
				_build_floor_tile(root, c, t, pal, mats_ctx, gold_mat, moss_mat, daisy_mat)


func _build_floor_tile(
	root: Node3D, c: Vector2i, t: EWState.TerrainLayer, pal: Dictionary,
	mats_ctx: Dictionary, gold_mat: Material, moss_mat: Material, daisy_mat: Material
) -> void:
	var checker := ((c.x + c.y) % 2) == 0
	var base_c: Color = pal["stone"] if checker else pal["stone_alt"]
	var edge_c: Color = pal["stone_edge"]
	var rough := 0.84
	var metal := 0.0
	var tex: Texture2D = mats_ctx["st_tex"] as Texture2D
	var nrm: Texture2D = mats_ctx["st_nrm"] as Texture2D
	var t_scale := 0.44
	var n_depth := 0.88
	var key := "fl_st_%d_%d_%d" % [int(mats_ctx["biome"]), int(checker), int(t.elevation)]
	if t.material == EWTypes.TerrainMaterial.WOOD:
		base_c = pal["wood"]
		edge_c = pal["wood_edge"]
		rough = 0.72
		tex = mats_ctx["wd_tex"] as Texture2D
		nrm = mats_ctx["wd_nrm"] as Texture2D
		t_scale = 0.55
		n_depth = 0.95
		key = "fl_wd_%d_%d" % [int(mats_ctx["biome"]), t.burning_fuel]
		if t.burning_fuel > 0:
			base_c = base_c.lerp(Color(0.32, 0.16, 0.10), 0.45)
	elif t.material == EWTypes.TerrainMaterial.METAL:
		base_c = pal["metal"]
		edge_c = pal["metal_edge"]
		rough = 0.34
		metal = 0.64
		tex = mats_ctx["mt_tex"] as Texture2D
		nrm = mats_ctx["mt_nrm"] as Texture2D
		t_scale = 0.95
		n_depth = 1.05
		key = "fl_mt_%d" % int(mats_ctx["biome"])

	var top_y := ELEV_FLOOR2_Y if t.elevation >= 2 else ELEV_FLOOR1_Y
	var bot_y := ELEV_PIT_Y
	var total_h := top_y - bot_y
	var mat := _cardstock_mat(key, base_c, edge_c, rough, metal, tex, nrm, t_scale, n_depth)

	# Multi-layered beveled cardstock stack: base plinth + crisp 45-deg chamfered upper crown sheet!
	var lower_h := maxf(0.18, total_h - 0.15)
	var m_low := MeshInstance3D.new()
	m_low.mesh = _get_box(Vector3(0.985, lower_h, 0.985))
	m_low.material_override = mat
	m_low.position = Vector3(float(c.x) + 0.5, bot_y + lower_h * 0.5, float(c.y) + 0.5)
	root.add_child(m_low)

	var m_top := MeshInstance3D.new()
	m_top.mesh = _get_beveled_box(Vector3(0.962, 0.15, 0.962), 0.042)
	m_top.material_override = mat
	m_top.position = Vector3(float(c.x) + 0.5, top_y - 0.075, float(c.y) + 0.5)
	root.add_child(m_top)

	# Elevated high-ground gets gleaming beveled champagne-gold fillet moulding!
	if t.elevation >= 2:
		var mid_step := MeshInstance3D.new()
		mid_step.mesh = _get_beveled_box(Vector3(0.985, 0.058, 0.985), 0.018)
		mid_step.material_override = gold_mat
		mid_step.position = Vector3(float(c.x) + 0.5, top_y - 0.165, float(c.y) + 0.5)
		root.add_child(mid_step)

	# Metal floor conductive brass inlay strips (chamfered gleaming astrolabe rails)
	if t.material == EWTypes.TerrainMaterial.METAL or t.temp_conductive_rounds > 0:
		var inlay_m := gold_mat if t.temp_conductive_rounds == 0 else _element_mat("law_cond", 6, Color(0.28, 0.90, 1.0, 0.9), Color(1.0, 0.95, 0.55), 0.90)
		var strip := MeshInstance3D.new()
		strip.mesh = _get_beveled_box(Vector3(0.74, 0.022, 0.075), 0.008)
		strip.material_override = inlay_m
		strip.position = Vector3(float(c.x) + 0.5, top_y + 0.008, float(c.y) + 0.5)
		root.add_child(strip)
		var strip2 := MeshInstance3D.new()
		strip2.mesh = _get_beveled_box(Vector3(0.075, 0.022, 0.74), 0.008)
		strip2.material_override = inlay_m
		strip2.position = Vector3(float(c.x) + 0.5, top_y + 0.008, float(c.y) + 0.5)
		root.add_child(strip2)

	# Water source ornate brass-and-aqua valve badge
	if t.is_water_source:
		var valve := MeshInstance3D.new()
		valve.mesh = _get_cyl(0.24, 0.055)
		valve.material_override = gold_mat
		valve.position = Vector3(float(c.x) + 0.5, top_y + 0.028, float(c.y) + 0.5)
		root.add_child(valve)
		var core := MeshInstance3D.new()
		core.mesh = _get_cyl(0.15, 0.070)
		core.material_override = _element_mat("src_water", 0, Color(0.12, 0.72, 0.94, 0.95), Color(0.84, 0.98, 1.0), 0.75)
		core.position = Vector3(float(c.x) + 0.5, top_y + 0.036, float(c.y) + 0.5)
		root.add_child(core)

	# Delicate radial paper-cut origami botanical rosette & tiny golden blossom (zero blocky cubes!)
	var h := (c.x * 73 + c.y * 37 + t.elevation * 13) % 15
	if t.material == EWTypes.TerrainMaterial.STONE and h <= 2:
		var corner_x := 0.35 if (h % 2 == 0) else -0.35
		var corner_z := 0.35 if (c.x % 2 == 0) else -0.35
		var base_p := Vector3(float(c.x) + 0.5 + corner_x, top_y + 0.015, float(c.y) + 0.5 + corner_z)
		for li in range(3):
			var leaf := MeshInstance3D.new()
			leaf.mesh = _get_prism(Vector3(0.09, 0.14, 0.018))
			leaf.material_override = moss_mat
			var ang := float(h) * 0.7 + float(li) * 2.1
			leaf.position = base_p + Vector3(cos(ang) * 0.045, 0.02, sin(ang) * 0.045)
			leaf.rotation = Vector3(0.95, -ang, 0.25)
			root.add_child(leaf)
		if h == 0:
			var flw := MeshInstance3D.new()
			flw.mesh = _get_cyl(0.036, 0.022)
			flw.material_override = daisy_mat
			flw.position = base_p + Vector3(0.0, 0.04, 0.0)
			root.add_child(flw)
			var bud := MeshInstance3D.new()
			bud.mesh = _get_cyl(0.016, 0.028)
			bud.material_override = gold_mat
			bud.position = base_p + Vector3(0.0, 0.045, 0.0)
			root.add_child(bud)


func _build_bridge_tile(
	root: Node3D, c: Vector2i, t: EWState.TerrainLayer, pal: Dictionary,
	mats_ctx: Dictionary, gold_mat: Material
) -> void:
	var wc: Color = pal["wood"]
	if t.burning_fuel > 0:
		wc = wc.lerp(Color(0.32, 0.14, 0.08), 0.5)
	elif t.durability <= 1:
		wc = wc.darkened(0.22)
	var mat := _cardstock_mat(
		"bridge_%d_%d_%d" % [int(mats_ctx["biome"]), t.burning_fuel, t.durability],
		wc, pal["wood_edge"], 0.70, 0.0,
		mats_ctx["wd_tex"] as Texture2D, mats_ctx["wd_nrm"] as Texture2D, 0.65, 0.95
	)
	var cx := float(c.x) + 0.5
	var cz := float(c.y) + 0.5
	# 5 chamfered laser-cut slatted wooden bridge planks spanning the chasm
	for i in range(5):
		var plank := MeshInstance3D.new()
		plank.mesh = _get_beveled_box(Vector3(0.155, 0.088, 0.92), 0.016)
		plank.material_override = mat
		plank.position = Vector3(cx - 0.36 + float(i) * 0.18, ELEV_FLOOR1_Y - 0.044, cz)
		root.add_child(plank)
	# Twin chamfered side beams + decorative brass bolt posts
	for sz in [-0.43, 0.43]:
		var rail := MeshInstance3D.new()
		rail.mesh = _get_beveled_box(Vector3(0.96, 0.11, 0.072), 0.015)
		rail.material_override = mat
		rail.position = Vector3(cx, ELEV_FLOOR1_Y + 0.025, cz + sz)
		root.add_child(rail)
		for sx in [-0.40, 0.40]:
			var post := MeshInstance3D.new()
			post.mesh = _get_cyl(0.036, 0.18)
			post.material_override = gold_mat
			post.position = Vector3(cx + sx, ELEV_FLOOR1_Y + 0.07, cz + sz)
			root.add_child(post)


func _build_wall_tile(
	root: Node3D, c: Vector2i, t: EWState.TerrainLayer, pal: Dictionary,
	mats_ctx: Dictionary, gold_mat: Material
) -> void:
	var base_c: Color = (pal["stone"] as Color).darkened(0.06)
	var edge_c: Color = (pal["stone_edge"] as Color).darkened(0.10)
	var rough := 0.82
	var metal := 0.0
	var tex: Texture2D = mats_ctx["st_tex"] as Texture2D
	var nrm: Texture2D = mats_ctx["st_nrm"] as Texture2D
	var t_scale := 0.46
	if t.material == EWTypes.TerrainMaterial.WOOD:
		base_c = pal["wood"]
		edge_c = pal["wood_edge"]
		rough = 0.72
		tex = mats_ctx["wd_tex"] as Texture2D
		nrm = mats_ctx["wd_nrm"] as Texture2D
		t_scale = 0.62
	elif t.material == EWTypes.TerrainMaterial.METAL:
		base_c = pal["metal"]
		edge_c = pal["metal_edge"]
		rough = 0.32
		metal = 0.66
		tex = mats_ctx["mt_tex"] as Texture2D
		nrm = mats_ctx["mt_nrm"] as Texture2D
		t_scale = 0.90

	var mat := _cardstock_mat(
		"wall_%d_%d_%d" % [int(mats_ctx["biome"]), t.material, t.burning_fuel],
		base_c, edge_c, rough, metal, tex, nrm, t_scale, 0.95
	)
	var cx := float(c.x) + 0.5
	var cz := float(c.y) + 0.5
	var top_y := ELEV_FLOOR2_Y + WALL_HEIGHT * 0.55
	var h := top_y - ELEV_PIT_Y

	# Multi-tiered beveled architectural parapet (plinth base + sculpted shaft + overhanging beveled crown!)
	var base_plinth := MeshInstance3D.new()
	base_plinth.mesh = _get_beveled_box(Vector3(0.97, 0.28, 0.97), 0.032)
	base_plinth.material_override = mat
	base_plinth.position = Vector3(cx, ELEV_FLOOR1_Y + 0.06, cz)
	root.add_child(base_plinth)

	var body := MeshInstance3D.new()
	body.mesh = _get_beveled_box(Vector3(0.88, h, 0.88), 0.035)
	body.material_override = mat
	body.position = Vector3(cx, ELEV_PIT_Y + h * 0.5, cz)
	root.add_child(body)

	# Champagne-gold architectural frieze molding below overhanging crown
	var frieze := MeshInstance3D.new()
	frieze.mesh = _get_beveled_box(Vector3(0.94, 0.065, 0.94), 0.016)
	frieze.material_override = gold_mat
	frieze.position = Vector3(cx, top_y - 0.16, cz)
	root.add_child(frieze)

	var cap := MeshInstance3D.new()
	cap.mesh = _get_beveled_box(Vector3(0.98, 0.125, 0.98), 0.036)
	cap.material_override = gold_mat if t.material == EWTypes.TerrainMaterial.METAL else mat
	cap.position = Vector3(cx, top_y - 0.062, cz)
	root.add_child(cap)

	# 4 small beveled stone crenellations on corners for crafted miniature silhouette!
	for ox in [-0.34, 0.34]:
		for oz in [-0.34, 0.34]:
			var merlon := MeshInstance3D.new()
			merlon.mesh = _get_beveled_box(Vector3(0.22, 0.085, 0.22), 0.022)
			merlon.material_override = mat
			merlon.position = Vector3(cx + ox, top_y + 0.038, cz + oz)
			root.add_child(merlon)

	if t.temp_conductive_rounds > 0:
		var band := MeshInstance3D.new()
		band.mesh = _get_box(Vector3(0.99, 0.10, 0.99))
		band.material_override = _element_mat("wall_cond", 6, Color(0.28, 0.92, 1.0, 0.92), Color(1.0, 0.94, 0.45), 0.92)
		band.position = Vector3(cx, top_y - 0.34, cz)
		root.add_child(band)
	if t.temp_brittle_rounds > 0:
		var b_band := MeshInstance3D.new()
		b_band.mesh = _get_box(Vector3(1.00, 0.09, 1.00))
		b_band.material_override = _element_mat("wall_brit", 6, Color(1.0, 0.42, 0.72, 0.92), Color(1.0, 0.92, 0.96), 0.92)
		b_band.position = Vector3(cx, top_y - 0.52, cz)
		root.add_child(b_band)


func rebuild_surfaces_and_air(surf_root: Node3D, air_root: Node3D, state: EWState, pack: EWVisualPack = null) -> void:
	clear_children(surf_root)
	clear_children(air_root)
	if state == null:
		return
	var wind_v := Vector2(EWTypes.dir_vec(state.wind))
	if wind_v.length_squared() < 0.01:
		wind_v = Vector2(0.7, 0.3)
	var w_tex: Texture2D = pack.get_texture("mat.water_vellum") if pack != null else null
	var w_nrm: Texture2D = pack.get_normal_texture("mat.water_vellum") if pack != null else null
	var blaze_lights := 0

	for y in range(state.height):
		for x in range(state.width):
			var c := Vector2i(x, y)
			var cell := state.cell_at(c)
			var top_y := unit_stand_y(cell)
			var cx := float(x) + 0.5
			var cz := float(y) + 0.5

			if cell.surface != null:
				_build_surface_tile(surf_root, cell.surface, cx, top_y, cz, wind_v, blaze_lights < 6, w_tex, w_nrm)
				if cell.surface.substance == EWTypes.Substance.OIL and cell.surface.phase == 1:
					blaze_lights += 1
			if cell.air != null:
				_build_air_cloud(air_root, cell.air, cx, top_y, cz)


func _build_surface_tile(
	root: Node3D, s: EWState.SurfaceLayer, cx: float, top_y: float, cz: float,
	wind_v: Vector2, allow_light: bool, w_tex: Texture2D = null, w_nrm: Texture2D = null
) -> void:
	if s.substance == EWTypes.Substance.WATER and s.phase == 0:
		# Handcrafted layered Washi-vellum jewel cerulean water with flowing specular ripples!
		var m_deep := _element_mat("water_deep", 0, Color(0.03, 0.34, 0.62, 0.96), Color(0.46, 0.86, 0.98), 0.20, wind_v, w_tex, w_nrm)
		var p1 := MeshInstance3D.new()
		p1.mesh = _get_beveled_box(Vector3(0.93, 0.044, 0.93), 0.014)
		p1.material_override = m_deep
		p1.position = Vector3(cx, top_y + 0.022, cz)
		root.add_child(p1)
		var m_top := _element_mat("water_top", 0, Color(0.10, 0.58, 0.84, 0.86), Color(0.80, 0.96, 1.0), 0.26, wind_v, w_tex, w_nrm)
		var p2 := MeshInstance3D.new()
		p2.mesh = _get_beveled_box(Vector3(0.76, 0.022, 0.76), 0.008)
		p2.material_override = m_top
		p2.position = Vector3(cx, top_y + 0.052, cz)
		root.add_child(p2)
	elif s.substance == EWTypes.Substance.WATER and s.phase == -1:
		# Faceted origami translucent cyan ice slab + corner crystal spikes
		var m_ice := _element_mat("ice_surf", 1, Color(0.28, 0.88, 1.0, 0.86), Color(0.94, 0.99, 1.0), 1.05)
		var slab := MeshInstance3D.new()
		slab.mesh = _get_box(Vector3(0.92, 0.055 if s.ice_decay_pulses != 1 else 0.032, 0.92))
		slab.material_override = m_ice
		slab.position = Vector3(cx, top_y + 0.028, cz)
		root.add_child(slab)
		var shard := MeshInstance3D.new()
		shard.mesh = _get_prism(Vector3(0.20, 0.22, 0.20))
		shard.material_override = m_ice
		shard.position = Vector3(cx - 0.30, top_y + 0.11, cz - 0.28)
		shard.rotation = Vector3(0.15, 0.6, -0.18)
		root.add_child(shard)
	elif s.substance == EWTypes.Substance.OIL and s.phase == 0:
		var m_oil := _element_mat("oil_surf", 2, Color(0.11, 0.07, 0.04, 0.96), Color(0.46, 0.26, 0.10), 0.10)
		var p := MeshInstance3D.new()
		p.mesh = _get_cyl(0.45, 0.030)
		p.material_override = m_oil
		p.position = Vector3(cx, top_y + 0.015, cz)
		root.add_child(p)
	elif s.substance == EWTypes.Substance.OIL and s.phase == -1:
		var m_wax := _element_mat("wax_surf", 3, Color(0.68, 0.44, 0.20, 0.96), Color(0.86, 0.64, 0.34), 0.15)
		var p := MeshInstance3D.new()
		p.mesh = _get_cyl(0.44, 0.065)
		p.material_override = m_wax
		p.position = Vector3(cx, top_y + 0.032, cz)
		root.add_child(p)
	elif s.substance == EWTypes.Substance.OIL and s.phase == 1:
		# Curled translucent cut-paper flames + real warm orange local light!
		var m_fire := _element_mat("blaze_surf", 4, Color(1.0, 0.36, 0.08, 0.92), Color(1.0, 0.94, 0.48), 2.4)
		var offsets := [Vector2(-0.22, -0.14), Vector2(0.18, -0.18), Vector2(0.0, 0.20)]
		for idx in range(offsets.size()):
			var o: Vector2 = offsets[idx]
			var fin := MeshInstance3D.new()
			fin.mesh = _get_prism(Vector3(0.32, 0.42 + float(idx % 2) * 0.16, 0.06))
			fin.material_override = m_fire
			fin.position = Vector3(cx + o.x, top_y + 0.22, cz + o.y)
			fin.rotation.y = float(idx) * 1.05
			root.add_child(fin)
		if allow_light:
			var lgt := OmniLight3D.new()
			lgt.light_color = Color(1.0, 0.54, 0.18)
			lgt.light_energy = 1.65
			lgt.omni_range = 2.6
			lgt.position = Vector3(cx, top_y + 0.52, cz)
			root.add_child(lgt)

	# Imprint indicators (Spark gold-violet arc ring / Blight emerald glow — also visible when sealed in ice!)
	if s.spark == 1:
		var sm := _element_mat("imp_spark", 6, Color(1.0, 0.88, 0.24, 0.92), Color(0.72, 0.52, 1.0), 2.3)
		var ring := MeshInstance3D.new()
		ring.mesh = _get_box(Vector3(0.68, 0.03, 0.68))
		ring.material_override = sm
		ring.position = Vector3(cx, top_y + 0.068, cz)
		root.add_child(ring)
	if s.blight == 1:
		var bm := _element_mat("imp_blight", 6, Color(0.24, 0.94, 0.42, 0.88), Color(0.78, 1.0, 0.72), 1.9)
		var dot := MeshInstance3D.new()
		dot.mesh = _get_cyl(0.26, 0.04)
		dot.material_override = bm
		dot.position = Vector3(cx + 0.16, top_y + 0.064, cz + 0.14)
		root.add_child(dot)


func _build_air_cloud(root: Node3D, a: EWState.AirLayer, cx: float, top_y: float, cz: float) -> void:
	var is_smoke := a.kind == EWTypes.AirKind.SMOKE
	var pcol := Color(0.26, 0.24, 0.28, 0.52) if is_smoke else Color(0.84, 0.96, 1.0, 0.46)
	var acol := Color(1.0, 0.56, 0.22, 1.0) if is_smoke else Color(0.55, 0.92, 1.0, 1.0)
	if a.spark == 1:
		acol = Color(1.0, 0.90, 0.34)
	elif a.blight == 1:
		acol = Color(0.32, 0.96, 0.46)
	var mat := _element_mat("air_%d_%d_%d" % [a.kind, a.spark, a.blight], 5, pcol, acol, 1.1 if is_smoke else 0.75)
	for layer_i in range(2):
		var disc := MeshInstance3D.new()
		disc.mesh = _get_plane(0.92 - float(layer_i) * 0.18)
		disc.material_override = mat
		disc.position = Vector3(cx + float(layer_i) * 0.07, top_y + 1.18 + float(layer_i) * 0.14, cz - float(layer_i) * 0.05)
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(disc)


func rebuild_tactical_inlays(root: Node3D, frame: EWPresentationFrame) -> void:
	clear_children(root)
	var st := frame.state
	if st == null:
		return

	# Reachable / Smart Move / Flux Shift / Valid Target tiles (crisp artisan filigree, ZERO bloom wash!)
	var move_tiles: Dictionary = frame.reachable_tiles if not frame.reachable_tiles.is_empty() else frame.smart_reachable_tiles
	var m_move := _element_mat("tac_move", 6, Color(0.14, 0.62, 0.92, 0.88), Color(0.72, 0.94, 1.0), 0.52)
	for raw_p in move_tiles.keys():
		if raw_p is Vector2i and st.in_bounds(raw_p as Vector2i):
			_add_ground_inlay(root, st, raw_p as Vector2i, m_move, 0.90, 0.044)

	var m_flux := _element_mat("tac_flux", 6, Color(0.92, 0.68, 0.16, 0.92), Color(1.0, 0.94, 0.56), 0.68)
	for fp: Vector2i in frame.smart_flux_tiles:
		if st.in_bounds(fp):
			_add_ground_inlay(root, st, fp, m_flux, 0.88, 0.048)

	var m_tgt := _element_mat("tac_tgt", 6, Color(0.94, 0.66, 0.14, 0.94), Color(1.0, 0.94, 0.62), 0.78)
	for tp: Vector2i in frame.valid_targets:
		if st.in_bounds(tp):
			_add_ground_inlay(root, st, tp, m_tgt, 0.92, 0.054)

	# Overwatch traps (Sequence 7 gilded rune tile)
	var m_ow := _element_mat("tac_ow", 6, Color(0.95, 0.74, 0.18, 0.94), Color(1.0, 0.96, 0.65), 0.88)
	for raw_op in st.overwatch_traps.keys():
		if raw_op is Vector2i and st.in_bounds(raw_op as Vector2i):
			_add_ground_inlay(root, st, raw_op as Vector2i, m_ow, 0.78, 0.058)

	# Spawn Portals (Hollow coral-magenta rift ring + crisp inlaid sigil)
	var m_sp := _element_mat("tac_spawn", 6, Color(0.88, 0.12, 0.34, 0.94), Color(1.0, 0.62, 0.76), 0.82)
	for sp: EWState.SpawnTelegraph in st.pending_spawns:
		if st.in_bounds(sp.pos):
			_add_ground_inlay(root, st, sp.pos, m_sp, 0.88, 0.058)
			var halo := MeshInstance3D.new()
			var htm := TorusMesh.new()
			htm.inner_radius = 0.28
			htm.outer_radius = 0.33
			htm.rings = 16
			halo.mesh = htm
			halo.material_override = m_sp
			var ty := unit_stand_y(st.cell_at(sp.pos))
			halo.position = coord_to_world(sp.pos, ty + 0.13)
			halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(halo)

	# Enemy Intent telegraph tiles (Crisp coral-crimson vs Emerald-cancel vs Cyan-magnet / Amber-oil)
	var m_int := _element_mat("tac_intent", 6, Color(0.92, 0.16, 0.34, 0.92), Color(1.0, 0.72, 0.80), 0.74)
	var m_cancel := _element_mat("tac_cancel", 6, Color(0.16, 0.78, 0.42, 0.92), Color(0.75, 1.0, 0.82), 0.74)
	var m_mag := _element_mat("tac_mag", 6, Color(0.18, 0.70, 0.96, 0.90), Color(0.80, 0.96, 1.0), 0.74)
	var m_oilp := _element_mat("tac_oilp", 6, Color(0.92, 0.46, 0.12, 0.90), Color(1.0, 0.86, 0.46), 0.74)
	for i in range(frame.intent_now.size()):
		var now_d: Dictionary = frame.intent_now[i]
		if not bool(now_d.get("active", false)):
			continue
		var aft_d: Dictionary = frame.intent_after[i] if i < frame.intent_after.size() else {}
		var canceled := not aft_d.is_empty() and not bool(aft_d.get("active", true))
		var use_m := m_cancel if canceled else m_int
		for t_raw in now_d.get("tiles", []):
			if t_raw is Vector2i and st.in_bounds(t_raw as Vector2i):
				_add_ground_inlay(root, st, t_raw as Vector2i, use_m, 0.86, 0.082)
		for pull_raw in now_d.get("pull_targets", []):
			if pull_raw is Dictionary and pull_raw.has("from"):
				var pf: Vector2i = pull_raw["from"]
				if st.in_bounds(pf):
					_add_ground_inlay(root, st, pf, m_mag, 0.80, 0.084)
		for ot_raw in now_d.get("oil_tiles", []):
			if ot_raw is Vector2i and st.in_bounds(ot_raw as Vector2i):
				_add_ground_inlay(root, st, ot_raw as Vector2i, m_oilp, 0.76, 0.084)

	# Hover cursor tile highlight
	if st.in_bounds(frame.hovered_tile):
		var hc := Color(0.20, 0.84, 0.98, 0.94) if frame.sandbox_edit_mode else Color(0.96, 0.76, 0.22, 0.96)
		var m_hov := _element_mat("tac_hov_%d" % int(frame.sandbox_edit_mode), 6, hc, Color(1.0, 0.98, 0.82), 0.92)
		_add_ground_inlay(root, st, frame.hovered_tile, m_hov, 0.95, 0.068)


func _add_ground_inlay(root: Node3D, st: EWState, c: Vector2i, mat: Material, sz: float, y_off: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = _get_plane(sz)
	m.material_override = mat
	var ty := tile_top_y(st.cell_at(c))
	m.position = coord_to_world(c, ty + y_off)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)


func _cardstock_mat(
	key: String, base_col: Color, edge_col: Color, rough: float, metal: float,
	albedo_tex: Texture2D = null, normal_tex: Texture2D = null,
	tex_scale: float = 0.48, normal_depth: float = 0.85
) -> ShaderMaterial:
	var full_key := "%s_%d" % [key, albedo_tex.get_instance_id() if albedo_tex != null else 0]
	if _mat_cache.has(full_key):
		return _mat_cache[full_key] as ShaderMaterial
	var m := ShaderMaterial.new()
	m.shader = SHADER_CARDSTOCK
	m.set_shader_parameter("base_color", base_col)
	m.set_shader_parameter("edge_color", edge_col)
	m.set_shader_parameter("roughness_val", rough)
	m.set_shader_parameter("metallic_val", metal)
	m.set_shader_parameter("tex_scale", tex_scale)
	m.set_shader_parameter("normal_depth", normal_depth)
	if albedo_tex != null:
		m.set_shader_parameter("use_albedo_tex", true)
		m.set_shader_parameter("albedo_tex", albedo_tex)
	if normal_tex != null:
		m.set_shader_parameter("use_normal_tex", true)
		m.set_shader_parameter("normal_tex", normal_tex)
	_mat_cache[full_key] = m
	return m


func _element_mat(
	key: String, mode_i: int, pcol: Color, acol: Color, em_str: float,
	flow: Vector2 = Vector2(1.0, 0.0), surf_tex: Texture2D = null, surf_nrm: Texture2D = null
) -> ShaderMaterial:
	var full_key := "%s_%d" % [key, surf_tex.get_instance_id() if surf_tex != null else 0]
	if _mat_cache.has(full_key):
		return _mat_cache[full_key] as ShaderMaterial
	var m := ShaderMaterial.new()
	m.shader = SHADER_ELEMENT
	m.set_shader_parameter("mode", mode_i)
	m.set_shader_parameter("primary_color", pcol)
	m.set_shader_parameter("accent_color", acol)
	m.set_shader_parameter("emission_strength", em_str)
	m.set_shader_parameter("flow_dir", flow)
	if surf_tex != null:
		m.set_shader_parameter("use_surface_tex", true)
		m.set_shader_parameter("surface_tex", surf_tex)
	if surf_nrm != null:
		m.set_shader_parameter("surface_normal_tex", surf_nrm)
	_mat_cache[full_key] = m
	return m


func _get_beveled_box(sz: Vector3, bevel: float = 0.038) -> ArrayMesh:
	## Procedural 3D top-chamfered cardstock prism catching crisp physical sunlight highlights along every edge!
	var b := minf(bevel, minf(sz.x, minf(sz.y, sz.z)) * 0.32)
	var k := "bv_%.3f_%.3f_%.3f_%.3f" % [sz.x, sz.y, sz.z, b]
	if _box_cache.has(k):
		return _box_cache[k] as ArrayMesh
	var hx := sz.x * 0.5
	var hy := sz.y * 0.5
	var hz := sz.z * 0.5
	var ix := hx - b
	var iz := hz - b
	var sy := hy - b

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Helper closure to emit one flat-shaded quad with crisp outward normal & planar UV
	var emit_quad := func(a: Vector3, b_pt: Vector3, c_pt: Vector3, d_pt: Vector3) -> void:
		var n := (c_pt - a).cross(b_pt - a).normalized()
		st.set_normal(n)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(b_pt)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(c_pt)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(c_pt)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(d_pt)

	# Inner crown top face (y = +hy)
	var t0 := Vector3(-ix, hy, -iz)
	var t1 := Vector3(ix, hy, -iz)
	var t2 := Vector3(ix, hy, iz)
	var t3 := Vector3(-ix, hy, iz)
	emit_quad.call(t0, t1, t2, t3)

	# Shoulder ring (y = +sy)
	var m0 := Vector3(-hx, sy, -hz)
	var m1 := Vector3(hx, sy, -hz)
	var m2 := Vector3(hx, sy, hz)
	var m3 := Vector3(-hx, sy, hz)

	# Bottom ring (y = -hy)
	var l0 := Vector3(-hx, -hy, -hz)
	var l1 := Vector3(hx, -hy, -hz)
	var l2 := Vector3(hx, -hy, hz)
	var l3 := Vector3(-hx, -hy, hz)

	# 4 angled 45-degree chamfer bevel strips around the top rim!
	emit_quad.call(m0, m1, t1, t0)
	emit_quad.call(m1, m2, t2, t1)
	emit_quad.call(m2, m3, t3, t2)
	emit_quad.call(m3, m0, t0, t3)

	# 4 vertical cardstock walls
	emit_quad.call(l0, l1, m1, m0)
	emit_quad.call(l1, l2, m2, m1)
	emit_quad.call(l2, l3, m3, m2)
	emit_quad.call(l3, l0, m0, m3)

	# Bottom face
	emit_quad.call(l3, l2, l1, l0)

	st.generate_tangents()
	var mesh := st.commit()
	_box_cache[k] = mesh
	return mesh


func _get_box(sz: Vector3) -> BoxMesh:
	var k := "%.3f_%.3f_%.3f" % [sz.x, sz.y, sz.z]
	if _box_cache.has(k):
		return _box_cache[k] as BoxMesh
	var b := BoxMesh.new()
	b.size = sz
	_box_cache[k] = b
	return b


func _get_plane(sz: float) -> PlaneMesh:
	var k := "p_%.3f" % sz
	if _box_cache.has(k):
		return _box_cache[k] as PlaneMesh
	var p := PlaneMesh.new()
	p.size = Vector2(sz, sz)
	_box_cache[k] = p
	return p


func _get_cyl(rad: float, h: float) -> CylinderMesh:
	var k := "c_%.3f_%.3f" % [rad, h]
	if _box_cache.has(k):
		return _box_cache[k] as CylinderMesh
	var c := CylinderMesh.new()
	c.top_radius = rad
	c.bottom_radius = rad
	c.height = h
	c.radial_segments = 12
	_box_cache[k] = c
	return c


func _get_prism(sz: Vector3) -> PrismMesh:
	var k := "pr_%.3f_%.3f_%.3f" % [sz.x, sz.y, sz.z]
	if _box_cache.has(k):
		return _box_cache[k] as PrismMesh
	var p := PrismMesh.new()
	p.size = sz
	_box_cache[k] = p
	return p
