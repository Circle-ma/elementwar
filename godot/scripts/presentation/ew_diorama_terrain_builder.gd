class_name EWDioramaTerrainBuilder
extends RefCounted

## ELEMENT WARS v5 - Next-Gen 3D Sculpted Miniature Terrain, Carved Waterways & Diegetic 3D Telegraphs
## Pure read-only procedural geometry generator driven by EWState. Strictly headless-safe.

const TILE_SIZE: float = 1.0
const ELEV_PIT_Y: float = -0.68
const ELEV_FLOOR1_Y: float = 0.0
const ELEV_FLOOR2_Y: float = 0.50
const WALL_HEIGHT: float = 1.04

const SHADER_CARDSTOCK := preload("res://shaders/paper_cardstock_3d.gdshader")
const SHADER_ELEMENT := preload("res://shaders/paper_element_3d.gdshader")

var _mat_cache: Dictionary = {}
var _box_cache: Dictionary = {}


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


static func get_optional_roughness(pack: EWVisualPack, vk: String) -> Texture2D:
	if pack != null and pack.has_method("get_roughness_texture"):
		return pack.call("get_roughness_texture", vk) as Texture2D
	return null


static func biome_palette(ambient_temp: int) -> Dictionary:
	if ambient_temp == EWTypes.AmbientTemp.ARID:
		return {
			"stone": Color(0.71, 0.53, 0.37),
			"stone_alt": Color(0.59, 0.42, 0.29),
			"stone_edge": Color(0.30, 0.19, 0.14),
			"wood": Color(0.44, 0.27, 0.16),
			"wood_edge": Color(0.26, 0.15, 0.09),
			"metal": Color(0.28, 0.35, 0.44),
			"metal_edge": Color(0.16, 0.21, 0.28),
			"moss": Color(0.50, 0.44, 0.22),
			"pit": Color(0.15, 0.11, 0.14),
			"gold": Color(0.88, 0.68, 0.32),
			"shadow_tint": Color(0.36, 0.28, 0.42),
		}
	if ambient_temp == EWTypes.AmbientTemp.FROST:
		return {
			"stone": Color(0.53, 0.65, 0.78),
			"stone_alt": Color(0.41, 0.53, 0.68),
			"stone_edge": Color(0.16, 0.25, 0.40),
			"wood": Color(0.40, 0.30, 0.24),
			"wood_edge": Color(0.24, 0.17, 0.13),
			"metal": Color(0.34, 0.45, 0.60),
			"metal_edge": Color(0.18, 0.26, 0.38),
			"moss": Color(0.28, 0.62, 0.68),
			"pit": Color(0.06, 0.15, 0.28),
			"gold": Color(0.84, 0.74, 0.48),
			"shadow_tint": Color(0.22, 0.36, 0.60),
		}
	return {
		"stone": Color(0.73, 0.68, 0.57),
		"stone_alt": Color(0.61, 0.56, 0.46),
		"stone_edge": Color(0.30, 0.27, 0.23),
		"wood": Color(0.54, 0.35, 0.21),
		"wood_edge": Color(0.32, 0.19, 0.11),
		"metal": Color(0.34, 0.42, 0.52),
		"metal_edge": Color(0.19, 0.25, 0.34),
		"moss": Color(0.24, 0.52, 0.28),
		"pit": Color(0.07, 0.20, 0.30),
		"gold": Color(0.88, 0.72, 0.38),
		"shadow_tint": Color(0.30, 0.39, 0.54),
	}


func clear_children(node: Node3D) -> void:
	for ch in node.get_children():
		node.remove_child(ch)
		ch.queue_free()


static func _has_liquid_water(state: EWState, c: Vector2i, elev_match: int = -1) -> bool:
	if state == null or not state.in_bounds(c):
		return false
	var cell := state.cell_at(c)
	if cell.terrain.kind != EWTypes.TerrainKind.FLOOR:
		return false
	if elev_match >= 0 and cell.terrain.elevation != elev_match:
		return false
	return cell.surface != null and cell.surface.substance == EWTypes.Substance.WATER and cell.surface.phase == 0


static func _has_liquid_oil(state: EWState, c: Vector2i, elev_match: int = -1) -> bool:
	if state == null or not state.in_bounds(c):
		return false
	var cell := state.cell_at(c)
	if cell.terrain.kind == EWTypes.TerrainKind.PIT or cell.terrain.kind == EWTypes.TerrainKind.WALL:
		return false
	if elev_match >= 0 and cell.terrain.elevation != elev_match:
		return false
	return cell.surface != null and cell.surface.substance == EWTypes.Substance.OIL and cell.surface.phase == 0


func rebuild_terrain(root: Node3D, state: EWState, pack: EWVisualPack = null) -> void:
	clear_children(root)
	if state == null:
		return
	var pal := biome_palette(state.ambient_temp)
	var stone_vk := "mat.stone_arid" if state.ambient_temp == EWTypes.AmbientTemp.ARID else (
		"mat.stone_frost" if state.ambient_temp == EWTypes.AmbientTemp.FROST else "mat.stone_temperate"
	)
	var wall_vk := "mat.stone_wall" if (pack != null and pack.get_texture("mat.stone_wall") != null) else stone_vk
	var mats_ctx := {
		"st_tex": pack.get_texture(stone_vk) if pack != null else null,
		"st_nrm": pack.get_normal_texture(stone_vk) if pack != null else null,
		"st_rgh": get_optional_roughness(pack, stone_vk),
		"wl_tex": pack.get_texture(wall_vk) if pack != null else null,
		"wl_nrm": pack.get_normal_texture(wall_vk) if pack != null else null,
		"wl_rgh": get_optional_roughness(pack, wall_vk),
		"wd_tex": pack.get_texture("mat.wood_craft") if pack != null else null,
		"wd_nrm": pack.get_normal_texture("mat.wood_craft") if pack != null else null,
		"wd_rgh": get_optional_roughness(pack, "mat.wood_craft"),
		"mt_tex": pack.get_texture("mat.metal_brass") if pack != null else null,
		"mt_nrm": pack.get_normal_texture("mat.metal_brass") if pack != null else null,
		"mt_rgh": get_optional_roughness(pack, "mat.metal_brass"),
		"biome": state.ambient_temp,
	}

	var gold_mat := _cardstock_mat(
		"gold_%d" % state.ambient_temp, pal["gold"], (pal["gold"] as Color).darkened(0.24),
		0.20, 0.88, mats_ctx["mt_tex"] as Texture2D, mats_ctx["mt_nrm"] as Texture2D,
		{"tex_scale": 0.85, "normal_depth": 0.65, "rough_tex": mats_ctx["mt_rgh"]}
	)
	var moss_mat := _cardstock_mat("moss_%d" % state.ambient_temp, pal["moss"], (pal["moss"] as Color).darkened(0.26), 0.88, 0.0)
	var daisy_mat := _cardstock_mat("daisy", Color(0.99, 0.96, 0.90), Color(0.88, 0.82, 0.70), 0.80, 0.0)
	var pit_mat := _cardstock_mat("pit_%d" % state.ambient_temp, pal["pit"], (pal["pit"] as Color).darkened(0.32), 0.72, 0.0)

	# Deep chasm under-floor with subtle elemental glow tint beneath PIT openings
	var chasm := MeshInstance3D.new()
	chasm.mesh = _get_box(Vector3(float(state.width) + 0.36, 0.18, float(state.height) + 0.36))
	chasm.material_override = pit_mat
	chasm.position = Vector3(float(state.width) * 0.5, ELEV_PIT_Y - 0.10, float(state.height) * 0.5)
	chasm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(chasm)

	# Carved beveled board coping collar + inlaid champagne-gold mitered trim fillet
	var rim_mat := _cardstock_mat(
		"frame_%d" % state.ambient_temp, pal["stone_edge"], (pal["stone_edge"] as Color).darkened(0.28),
		0.80, 0.0, mats_ctx["wl_tex"] as Texture2D, mats_ctx["wl_nrm"] as Texture2D,
		{"tex_scale": 0.42, "normal_depth": 0.80, "rough_tex": mats_ctx["wl_rgh"]}
	)
	var frame_box := MeshInstance3D.new()
	frame_box.mesh = _get_beveled_box(Vector3(float(state.width) + 0.60, 0.30, float(state.height) + 0.60), 0.055)
	frame_box.material_override = rim_mat
	frame_box.position = Vector3(float(state.width) * 0.5, ELEV_PIT_Y - 0.20, float(state.height) * 0.5)
	root.add_child(frame_box)

	var rim_gold := MeshInstance3D.new()
	rim_gold.mesh = _get_beveled_box(Vector3(float(state.width) + 0.70, 0.065, float(state.height) + 0.70), 0.020)
	rim_gold.material_override = gold_mat
	rim_gold.position = Vector3(float(state.width) * 0.5, ELEV_PIT_Y - 0.30, float(state.height) * 0.5)
	root.add_child(rim_gold)

	for y in range(state.height):
		for x in range(state.width):
			var c := Vector2i(x, y)
			var cell := state.cell_at(c)
			var t := cell.terrain
			if t.kind == EWTypes.TerrainKind.PIT:
				_build_pit_ledge(root, c, state, pal)
				continue
			if t.kind == EWTypes.TerrainKind.BRIDGE:
				_build_bridge_tile(root, c, t, pal, mats_ctx, gold_mat)
			elif t.kind == EWTypes.TerrainKind.WALL:
				_build_wall_tile(root, c, t, pal, mats_ctx, gold_mat, moss_mat)
			else:
				_build_floor_tile(root, state, c, t, pal, mats_ctx, gold_mat, moss_mat, daisy_mat)


func _build_pit_ledge(root: Node3D, c: Vector2i, state: EWState, pal: Dictionary) -> void:
	# Atmospheric recessed chasm shimmer inside pit cavities (magma ember in ARID, glacial glow in FROST, deep aqua in TEMPERATE)
	var cx := float(c.x) + 0.5
	var cz := float(c.y) + 0.5
	if state.ambient_temp == EWTypes.AmbientTemp.ARID:
		var m_lava := _element_mat("pit_lava", 9, Color(0.96, 0.34, 0.06, 0.94), Color(1.0, 0.84, 0.34), 1.65, Vector2(0.4, 0.6))
		var p := MeshInstance3D.new()
		p.mesh = _get_plane(0.96)
		p.material_override = m_lava
		p.position = Vector3(cx, ELEV_PIT_Y + 0.01, cz)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(p)
	else:
		var glow_col := Color(0.14, 0.52, 0.78, 0.42) if state.ambient_temp == EWTypes.AmbientTemp.FROST else Color(0.06, 0.34, 0.48, 0.46)
		var m_mist := _element_mat("pit_mist_%d" % state.ambient_temp, 0, pal["pit"], glow_col, 0.32, Vector2(0.5, 0.3))
		var p := MeshInstance3D.new()
		p.mesh = _get_plane(0.96)
		p.material_override = m_mist
		p.position = Vector3(cx, ELEV_PIT_Y + 0.015, cz)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(p)


func _build_floor_tile(
	root: Node3D, state: EWState, c: Vector2i, t: EWState.TerrainLayer, pal: Dictionary,
	mats_ctx: Dictionary, gold_mat: Material, moss_mat: Material, daisy_mat: Material
) -> void:
	# Elevated wooden tiles render as handcrafted timber scaffolding decks instead of plain brown cubes!
	if t.material == EWTypes.TerrainMaterial.WOOD and t.elevation >= 2:
		_build_wood_deck_tile(root, c, t, pal, mats_ctx, gold_mat)
		return

	var checker := ((c.x + c.y) % 2) == 0
	var base_c: Color = pal["stone"] if checker else pal["stone_alt"]
	var edge_c: Color = pal["stone_edge"]
	var rough := 0.82
	var metal := 0.0
	var tex: Texture2D = mats_ctx["st_tex"] as Texture2D
	var nrm: Texture2D = mats_ctx["st_nrm"] as Texture2D
	var rgh: Texture2D = mats_ctx["st_rgh"] as Texture2D
	var t_scale := 0.46
	var n_depth := 0.96
	var key := "fl_st_%d_%d_%d" % [int(mats_ctx["biome"]), int(checker), int(t.elevation)]
	if t.material == EWTypes.TerrainMaterial.WOOD:
		base_c = pal["wood"]
		edge_c = pal["wood_edge"]
		rough = 0.70
		tex = mats_ctx["wd_tex"] as Texture2D
		nrm = mats_ctx["wd_nrm"] as Texture2D
		rgh = mats_ctx["wd_rgh"] as Texture2D
		t_scale = 0.58
		n_depth = 1.02
		key = "fl_wd_%d_%d" % [int(mats_ctx["biome"]), t.burning_fuel]
		if t.burning_fuel > 0:
			base_c = base_c.lerp(Color(0.28, 0.12, 0.08), 0.50)
	elif t.material == EWTypes.TerrainMaterial.METAL:
		base_c = pal["metal"]
		edge_c = pal["metal_edge"]
		rough = 0.30
		metal = 0.68
		tex = mats_ctx["mt_tex"] as Texture2D
		nrm = mats_ctx["mt_nrm"] as Texture2D
		rgh = mats_ctx["mt_rgh"] as Texture2D
		t_scale = 0.92
		n_depth = 1.08
		key = "fl_mt_%d" % int(mats_ctx["biome"])

	var top_y := ELEV_FLOOR2_Y if t.elevation >= 2 else ELEV_FLOOR1_Y
	var bot_y := ELEV_PIT_Y
	var total_h := top_y - bot_y
	var cx := float(c.x) + 0.5
	var cz := float(c.y) + 0.5
	var mat := _cardstock_mat(
		key, base_c, edge_c, rough, metal, tex, nrm,
		{"tex_scale": t_scale, "normal_depth": n_depth * 1.18, "rough_tex": rgh, "tile_var": 0.095, "mortar": 0.38}
	)
	var ashlar_mat := mat
	if t.material == EWTypes.TerrainMaterial.STONE:
		ashlar_mat = _cardstock_mat(
			"fl_ash_%d_%d" % [int(mats_ctx["biome"]), int(checker)],
			base_c.darkened(0.08), edge_c, 0.80, 0.0,
			mats_ctx["wl_tex"] as Texture2D, mats_ctx["wl_nrm"] as Texture2D,
			{"tex_scale": 0.54, "normal_depth": 1.15, "rough_tex": mats_ctx["wl_rgh"], "tile_var": 0.06, "mortar": 0.28}
		)

	var is_recessed_water := _has_liquid_water(state, c)
	if is_recessed_water:
		# Carved recessed stone aqueduct channel: lowered stone bed + beveled coping curbs on dry edges!
		var bed_top := top_y - 0.105
		var bed_h := maxf(0.16, bed_top - bot_y)
		var bed_mat := _cardstock_mat(
			"wbed_%d_%d" % [int(mats_ctx["biome"]), int(checker)],
			base_c.darkened(0.32), edge_c.darkened(0.28), 0.45, 0.0, tex, nrm,
			{"tex_scale": t_scale, "normal_depth": n_depth, "rough_tex": rgh, "tile_var": 0.04, "mortar": 0.20}
		)
		var m_bed := MeshInstance3D.new()
		m_bed.mesh = _get_box(Vector3(0.99, bed_h, 0.99))
		m_bed.material_override = bed_mat
		m_bed.position = Vector3(cx, bot_y + bed_h * 0.5, cz)
		root.add_child(m_bed)

		var has_n := _has_liquid_water(state, c + Vector2i(0, -1), t.elevation)
		var has_s := _has_liquid_water(state, c + Vector2i(0, 1), t.elevation)
		var has_w := _has_liquid_water(state, c + Vector2i(-1, 0), t.elevation)
		var has_e := _has_liquid_water(state, c + Vector2i(1, 0), t.elevation)
		var rim_h := 0.115
		var rim_y := top_y - rim_h * 0.5
		if not has_n:
			var rn := MeshInstance3D.new()
			rn.mesh = _get_beveled_box(Vector3(0.97, rim_h, 0.125), 0.024)
			rn.material_override = mat
			rn.position = Vector3(cx, rim_y, cz - 0.435)
			root.add_child(rn)
		if not has_s:
			var rs := MeshInstance3D.new()
			rs.mesh = _get_beveled_box(Vector3(0.97, rim_h, 0.125), 0.024)
			rs.material_override = mat
			rs.position = Vector3(cx, rim_y, cz + 0.435)
			root.add_child(rs)
		if not has_w:
			var rw := MeshInstance3D.new()
			rw.mesh = _get_beveled_box(Vector3(0.125, rim_h, 0.97), 0.024)
			rw.material_override = mat
			rw.position = Vector3(cx - 0.435, rim_y, cz)
			root.add_child(rw)
		if not has_e:
			var re := MeshInstance3D.new()
			re.mesh = _get_beveled_box(Vector3(0.125, rim_h, 0.97), 0.024)
			re.material_override = mat
			re.position = Vector3(cx + 0.435, rim_y, cz)
			root.add_child(re)
	else:
		# Hand-carved masonry tile: sculpted ashlar foundation plinth + chiseled flagstone beveled crown!
		var lower_h := maxf(0.18, total_h - 0.155)
		var m_low := MeshInstance3D.new()
		m_low.mesh = _get_box(Vector3(0.986, lower_h, 0.986))
		m_low.material_override = ashlar_mat
		m_low.position = Vector3(cx, bot_y + lower_h * 0.5, cz)
		root.add_child(m_low)

		var m_top := MeshInstance3D.new()
		m_top.mesh = _get_beveled_box(Vector3(0.964, 0.155, 0.964), 0.046)
		m_top.material_override = mat
		m_top.position = Vector3(cx, top_y - 0.0775, cz)
		root.add_child(m_top)

	# Elevated high-ground gets stepped carved stone corbelled cornice + antique-brass dado moulding!
	if t.elevation >= 2:
		var corbel := MeshInstance3D.new()
		corbel.mesh = _get_beveled_box(Vector3(0.992, 0.072, 0.992), 0.020)
		corbel.material_override = ashlar_mat
		corbel.position = Vector3(cx, top_y - 0.215, cz)
		root.add_child(corbel)
		var mid_step := MeshInstance3D.new()
		mid_step.mesh = _get_beveled_box(Vector3(0.988, 0.044, 0.988), 0.014)
		mid_step.material_override = gold_mat
		mid_step.position = Vector3(cx, top_y - 0.162, cz)
		root.add_child(mid_step)

	# Metal floor conductive brass inlay strips (chamfered gleaming astrolabe rails)
	if t.material == EWTypes.TerrainMaterial.METAL or t.temp_conductive_rounds > 0:
		var inlay_m := gold_mat if t.temp_conductive_rounds == 0 else _element_mat("law_cond", 6, Color(0.28, 0.90, 1.0, 0.9), Color(1.0, 0.95, 0.55), 0.88)
		var strip := MeshInstance3D.new()
		strip.mesh = _get_beveled_box(Vector3(0.74, 0.022, 0.072), 0.008)
		strip.material_override = inlay_m
		strip.position = Vector3(cx, top_y + 0.008, cz)
		root.add_child(strip)
		var strip2 := MeshInstance3D.new()
		strip2.mesh = _get_beveled_box(Vector3(0.072, 0.022, 0.74), 0.008)
		strip2.material_override = inlay_m
		strip2.position = Vector3(cx, top_y + 0.008, cz)
		root.add_child(strip2)

	# Water source ornate sculpted brass aqueduct springhead valve & glowing aqua fountain ring
	if t.is_water_source:
		var vy := top_y - 0.065 if is_recessed_water else top_y + 0.015
		var valve := MeshInstance3D.new()
		valve.mesh = _get_torus(0.18, 0.27)
		valve.material_override = gold_mat
		valve.position = Vector3(cx, vy + 0.04, cz)
		root.add_child(valve)
		var core := MeshInstance3D.new()
		core.mesh = _get_cyl(0.15, 0.08)
		core.material_override = _element_mat("src_water", 0, Color(0.10, 0.72, 0.96, 0.95), Color(0.86, 0.98, 1.0), 0.85)
		core.position = Vector3(cx, vy + 0.035, cz)
		root.add_child(core)

	# Delicate radial paper-cut origami botanical rosette & tiny golden blossom on dry stone corners
	var h := (c.x * 73 + c.y * 37 + t.elevation * 13) % 15
	if not is_recessed_water and t.material == EWTypes.TerrainMaterial.STONE and h <= 2:
		var corner_x := 0.35 if (h % 2 == 0) else -0.35
		var corner_z := 0.35 if (c.x % 2 == 0) else -0.35
		var base_p := Vector3(cx + corner_x, top_y + 0.012, cz + corner_z)
		for li in range(3):
			var leaf := MeshInstance3D.new()
			leaf.mesh = _get_prism(Vector3(0.085, 0.135, 0.018))
			leaf.material_override = moss_mat
			var ang := float(h) * 0.7 + float(li) * 2.1
			leaf.position = base_p + Vector3(cos(ang) * 0.042, 0.02, sin(ang) * 0.042)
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
	elif not is_recessed_water and t.material == EWTypes.TerrainMaterial.STONE and (h == 5 or h == 11):
		# Flush inlaid antique-brass corner stone studs adding bespoke handcrafted sanctuary detail
		for sx in [-0.36, 0.36]:
			for sz in [-0.36, 0.36]:
				var stud := MeshInstance3D.new()
				stud.mesh = _get_beveled_box(Vector3(0.068, 0.014, 0.068), 0.005)
				stud.material_override = gold_mat
				stud.position = Vector3(cx + sx, top_y + 0.004, cz + sz)
				root.add_child(stud)


func _build_wood_deck_tile(
	root: Node3D, c: Vector2i, t: EWState.TerrainLayer, pal: Dictionary,
	mats_ctx: Dictionary, gold_mat: Material
) -> void:
	## Handcrafted elevated timber watch-deck with chamfered planks, timber support posts & brass brackets!
	var wc: Color = pal["wood"]
	if t.burning_fuel > 0:
		wc = wc.lerp(Color(0.28, 0.12, 0.07), 0.52)
	elif t.durability <= 1:
		wc = wc.darkened(0.20)
	var wd_mat := _cardstock_mat(
		"wdeck_%d_%d_%d" % [int(mats_ctx["biome"]), t.burning_fuel, t.durability],
		wc, pal["wood_edge"], 0.68, 0.0,
		mats_ctx["wd_tex"] as Texture2D, mats_ctx["wd_nrm"] as Texture2D,
		{"tex_scale": 0.62, "normal_depth": 1.0, "rough_tex": mats_ctx["wd_rgh"], "tile_var": 0.05, "mortar": 0.18}
	)
	var st_mat := _cardstock_mat(
		"wdeck_base_%d" % int(mats_ctx["biome"]),
		(pal["stone_alt"] as Color).darkened(0.10), pal["stone_edge"], 0.84, 0.0,
		mats_ctx["st_tex"] as Texture2D, mats_ctx["st_nrm"] as Texture2D,
		{"tex_scale": 0.48, "normal_depth": 0.85, "rough_tex": mats_ctx["st_rgh"], "tile_var": 0.04, "mortar": 0.18}
	)
	var cx := float(c.x) + 0.5
	var cz := float(c.y) + 0.5

	# Stone lower footing beneath the timber deck (y = ELEV_PIT_Y .. ELEV_FLOOR1_Y)
	var base_h := ELEV_FLOOR1_Y - ELEV_PIT_Y
	var footing := MeshInstance3D.new()
	footing.mesh = _get_beveled_box(Vector3(0.96, base_h, 0.96), 0.032)
	footing.material_override = st_mat
	footing.position = Vector3(cx, ELEV_PIT_Y + base_h * 0.5, cz)
	root.add_child(footing)

	# 4 heavy corner timber legs + brass base shoes supporting the deck at ELEV_FLOOR2_Y
	var leg_h := ELEV_FLOOR2_Y - ELEV_FLOOR1_Y - 0.06
	for ox in [-0.38, 0.38]:
		for oz in [-0.38, 0.38]:
			var leg := MeshInstance3D.new()
			leg.mesh = _get_beveled_box(Vector3(0.11, leg_h, 0.11), 0.016)
			leg.material_override = wd_mat
			leg.position = Vector3(cx + ox, ELEV_FLOOR1_Y + leg_h * 0.5, cz + oz)
			root.add_child(leg)
			var shoe := MeshInstance3D.new()
			shoe.mesh = _get_beveled_box(Vector3(0.14, 0.06, 0.14), 0.012)
			shoe.material_override = gold_mat
			shoe.position = Vector3(cx + ox, ELEV_FLOOR1_Y + 0.03, cz + oz)
			root.add_child(shoe)

	# Cross-joist girders below deck planks
	for oz in [-0.36, 0.36]:
		var beam := MeshInstance3D.new()
		beam.mesh = _get_beveled_box(Vector3(0.92, 0.085, 0.085), 0.014)
		beam.material_override = wd_mat
		beam.position = Vector3(cx, ELEV_FLOOR2_Y - 0.115, cz + oz)
		root.add_child(beam)

	# 5 laser-cut chamfered deck planks on top + corner brass rivets
	for pi in range(5):
		var plank := MeshInstance3D.new()
		plank.mesh = _get_beveled_box(Vector3(0.94, 0.082, 0.165), 0.016)
		plank.material_override = wd_mat
		plank.position = Vector3(cx, ELEV_FLOOR2_Y - 0.041, cz - 0.36 + float(pi) * 0.18)
		root.add_child(plank)
	for ox in [-0.41, 0.41]:
		for oz in [-0.41, 0.41]:
			var bolt := MeshInstance3D.new()
			bolt.mesh = _get_cyl(0.028, 0.04)
			bolt.material_override = gold_mat
			bolt.position = Vector3(cx + ox, ELEV_FLOOR2_Y + 0.008, cz + oz)
			root.add_child(bolt)


func _build_bridge_tile(
	root: Node3D, c: Vector2i, t: EWState.TerrainLayer, pal: Dictionary,
	mats_ctx: Dictionary, gold_mat: Material
) -> void:
	var wc: Color = pal["wood"]
	if t.burning_fuel > 0:
		wc = wc.lerp(Color(0.30, 0.12, 0.06), 0.52)
	elif t.durability <= 1:
		wc = wc.darkened(0.22)
	var mat := _cardstock_mat(
		"bridge_%d_%d_%d" % [int(mats_ctx["biome"]), t.burning_fuel, t.durability],
		wc, pal["wood_edge"], 0.68, 0.0,
		mats_ctx["wd_tex"] as Texture2D, mats_ctx["wd_nrm"] as Texture2D,
		{"tex_scale": 0.65, "normal_depth": 1.0, "rough_tex": mats_ctx["wd_rgh"], "tile_var": 0.04, "mortar": 0.16}
	)
	var cx := float(c.x) + 0.5
	var cz := float(c.y) + 0.5
	# Twin heavy dark under-deck stringer beams + angled timber truss bracing!
	var beam_mat := _cardstock_mat(
		"bridge_beam_%d_%d" % [int(mats_ctx["biome"]), t.burning_fuel],
		wc.darkened(0.32), pal["wood_edge"], 0.76, 0.0,
		mats_ctx["wd_tex"] as Texture2D, mats_ctx["wd_nrm"] as Texture2D,
		{"tex_scale": 0.65, "normal_depth": 1.0, "rough_tex": mats_ctx["wd_rgh"]}
	)
	for gz in [-0.30, 0.30]:
		var girder := MeshInstance3D.new()
		girder.mesh = _get_beveled_box(Vector3(0.96, 0.11, 0.10), 0.014)
		girder.material_override = beam_mat
		girder.position = Vector3(cx, ELEV_FLOOR1_Y - 0.13, cz + gz)
		root.add_child(girder)
		for gx in [-0.36, 0.36]:
			var strut := MeshInstance3D.new()
			strut.mesh = _get_beveled_box(Vector3(0.08, 0.42, 0.08), 0.012)
			strut.material_override = beam_mat
			strut.position = Vector3(cx + gx, ELEV_FLOOR1_Y - 0.32, cz + gz)
			strut.rotation.z = -0.34 if gx < 0.0 else 0.34
			root.add_child(strut)

	# 5 chamfered slatted wooden bridge planks spanning the chasm
	for i in range(5):
		var plank := MeshInstance3D.new()
		plank.mesh = _get_beveled_box(Vector3(0.155, 0.088, 0.92), 0.016)
		plank.material_override = mat
		plank.position = Vector3(cx - 0.36 + float(i) * 0.18, ELEV_FLOOR1_Y - 0.044, cz)
		root.add_child(plank)
	# Twin chamfered side guard rails + iron tie-straps + decorative brass bollard posts
	for sz in [-0.43, 0.43]:
		var rail := MeshInstance3D.new()
		rail.mesh = _get_beveled_box(Vector3(0.96, 0.11, 0.072), 0.015)
		rail.material_override = mat
		rail.position = Vector3(cx, ELEV_FLOOR1_Y + 0.025, cz + sz)
		root.add_child(rail)
		var tie := MeshInstance3D.new()
		tie.mesh = _get_beveled_box(Vector3(0.09, 0.13, 0.10), 0.010)
		tie.material_override = gold_mat
		tie.position = Vector3(cx, ELEV_FLOOR1_Y + 0.025, cz + sz)
		root.add_child(tie)
		for sx in [-0.40, 0.40]:
			var post := MeshInstance3D.new()
			post.mesh = _get_cyl(0.036, 0.20)
			post.material_override = gold_mat
			post.position = Vector3(cx + sx, ELEV_FLOOR1_Y + 0.08, cz + sz)
			root.add_child(post)


func _build_wall_tile(
	root: Node3D, c: Vector2i, t: EWState.TerrainLayer, pal: Dictionary,
	mats_ctx: Dictionary, gold_mat: Material, _moss_mat: Material
) -> void:
	var base_c: Color = (pal["stone"] as Color).darkened(0.08)
	var edge_c: Color = (pal["stone_edge"] as Color).darkened(0.12)
	var rough := 0.80
	var metal := 0.0
	var tex: Texture2D = mats_ctx["wl_tex"] as Texture2D
	var nrm: Texture2D = mats_ctx["wl_nrm"] as Texture2D
	var rgh: Texture2D = mats_ctx["wl_rgh"] as Texture2D
	var t_scale := 0.52
	if t.material == EWTypes.TerrainMaterial.WOOD:
		base_c = pal["wood"]
		edge_c = pal["wood_edge"]
		rough = 0.70
		tex = mats_ctx["wd_tex"] as Texture2D
		nrm = mats_ctx["wd_nrm"] as Texture2D
		rgh = mats_ctx["wd_rgh"] as Texture2D
		t_scale = 0.62
	elif t.material == EWTypes.TerrainMaterial.METAL:
		base_c = pal["metal"]
		edge_c = pal["metal_edge"]
		rough = 0.28
		metal = 0.70
		tex = mats_ctx["mt_tex"] as Texture2D
		nrm = mats_ctx["mt_nrm"] as Texture2D
		rgh = mats_ctx["mt_rgh"] as Texture2D
		t_scale = 0.90

	var mat := _cardstock_mat(
		"wall_%d_%d_%d" % [int(mats_ctx["biome"]), t.material, t.burning_fuel],
		base_c, edge_c, rough, metal, tex, nrm,
		{"tex_scale": t_scale, "normal_depth": 1.05, "rough_tex": rgh, "tile_var": 0.05, "mortar": 0.22}
	)
	var cx := float(c.x) + 0.5
	var cz := float(c.y) + 0.5
	var top_y := ELEV_FLOOR2_Y + WALL_HEIGHT * 0.55
	var h := top_y - ELEV_PIT_Y

	# Sculpted multi-tiered fortress bastion parapet (battered plinth + ashlar shaft + brass frieze + overhanging crown)
	var base_plinth := MeshInstance3D.new()
	base_plinth.mesh = _get_beveled_box(Vector3(0.98, 0.30, 0.98), 0.038)
	base_plinth.material_override = mat
	base_plinth.position = Vector3(cx, ELEV_FLOOR1_Y + 0.06, cz)
	root.add_child(base_plinth)

	var body := MeshInstance3D.new()
	body.mesh = _get_beveled_box(Vector3(0.86, h, 0.86), 0.036)
	body.material_override = mat
	body.position = Vector3(cx, ELEV_PIT_Y + h * 0.5, cz)
	root.add_child(body)

	# Carved mid-course stone belt
	var belt := MeshInstance3D.new()
	belt.mesh = _get_beveled_box(Vector3(0.92, 0.09, 0.92), 0.020)
	belt.material_override = mat
	belt.position = Vector3(cx, ELEV_FLOOR2_Y + 0.04, cz)
	root.add_child(belt)

	# Champagne-gold architectural frieze molding below overhanging crown
	var frieze := MeshInstance3D.new()
	frieze.mesh = _get_beveled_box(Vector3(0.95, 0.068, 0.95), 0.018)
	frieze.material_override = gold_mat
	frieze.position = Vector3(cx, top_y - 0.165, cz)
	root.add_child(frieze)

	var cap := MeshInstance3D.new()
	cap.mesh = _get_beveled_box(Vector3(0.99, 0.13, 0.99), 0.038)
	cap.material_override = gold_mat if t.material == EWTypes.TerrainMaterial.METAL else mat
	cap.position = Vector3(cx, top_y - 0.065, cz)
	root.add_child(cap)

	# 4 sculpted corner merlons crowning the fortress parapet (clean carved ashlar, zero stray green blocks!)
	for ox in [-0.34, 0.34]:
		for oz in [-0.34, 0.34]:
			var merlon := MeshInstance3D.new()
			merlon.mesh = _get_beveled_box(Vector3(0.23, 0.095, 0.23), 0.024)
			merlon.material_override = mat
			merlon.position = Vector3(cx + ox, top_y + 0.042, cz + oz)
			root.add_child(merlon)

	if t.temp_conductive_rounds > 0:
		var band := MeshInstance3D.new()
		band.mesh = _get_box(Vector3(0.99, 0.10, 0.99))
		band.material_override = _element_mat("wall_cond", 6, Color(0.28, 0.92, 1.0, 0.92), Color(1.0, 0.94, 0.45), 0.90)
		band.position = Vector3(cx, top_y - 0.34, cz)
		root.add_child(band)
	if t.temp_brittle_rounds > 0:
		var b_band := MeshInstance3D.new()
		b_band.mesh = _get_box(Vector3(1.00, 0.09, 1.00))
		b_band.material_override = _element_mat("wall_brit", 6, Color(1.0, 0.42, 0.72, 0.92), Color(1.0, 0.92, 0.96), 0.90)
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
	var surf_texs := {
		"w_tex": pack.get_texture("mat.water_vellum") if pack != null else null,
		"w_nrm": pack.get_normal_texture("mat.water_vellum") if pack != null else null,
		"o_tex": pack.get_texture("mat.oil_lacquer") if pack != null else null,
		"o_nrm": pack.get_normal_texture("mat.oil_lacquer") if pack != null else null,
	}
	var allow_gpu_lights := DisplayServer.get_name() != "headless"
	var blaze_lights := 0

	for y in range(state.height):
		for x in range(state.width):
			var c := Vector2i(x, y)
			var cell := state.cell_at(c)
			var top_y := unit_stand_y(cell)
			var cx := float(x) + 0.5
			var cz := float(y) + 0.5

			if cell.surface != null:
				_build_surface_tile(
					surf_root, state, c, cell, cell.surface, Vector3(cx, top_y, cz),
					wind_v, allow_gpu_lights and blaze_lights < 6, surf_texs
				)
				if cell.surface.substance == EWTypes.Substance.OIL and cell.surface.phase == 1:
					blaze_lights += 1
			if cell.air != null:
				_build_air_cloud(air_root, cell.air, cx, top_y, cz, wind_v)


func _build_surface_tile(
	root: Node3D, state: EWState, c: Vector2i, cell: EWState.Cell, s: EWState.SurfaceLayer,
	wpos: Vector3, wind_v: Vector2, allow_light: bool, surf_texs: Dictionary
) -> void:
	var cx := wpos.x
	var top_y := wpos.y
	var cz := wpos.z
	var w_tex: Texture2D = surf_texs["w_tex"] as Texture2D
	var w_nrm: Texture2D = surf_texs["w_nrm"] as Texture2D
	var o_tex: Texture2D = surf_texs["o_tex"] as Texture2D
	var o_nrm: Texture2D = surf_texs["o_nrm"] as Texture2D

	if s.substance == EWTypes.Substance.WATER and s.phase == 0:
		# Shimmering animated Washi-caustic water seated INSIDE the carved recessed stone canal!
		var elev := cell.terrain.elevation
		var has_n := _has_liquid_water(state, c + Vector2i(0, -1), elev)
		var has_s := _has_liquid_water(state, c + Vector2i(0, 1), elev)
		var has_w := _has_liquid_water(state, c + Vector2i(-1, 0), elev)
		var has_e := _has_liquid_water(state, c + Vector2i(1, 0), elev)
		var min_x := -0.50 if has_w else -0.39
		var max_x := 0.50 if has_e else 0.39
		var min_z := -0.50 if has_n else -0.39
		var max_z := 0.50 if has_s else 0.39
		var sx := max_x - min_x
		var sz := max_z - min_z
		var off_x := (min_x + max_x) * 0.5
		var off_z := (min_z + max_z) * 0.5
		var is_recessed := cell.terrain.kind == EWTypes.TerrainKind.FLOOR
		var water_y := top_y - 0.032 if is_recessed else top_y + 0.018

		var m_water := _element_mat(
			"water_canal", 0, Color(0.04, 0.42, 0.68, 0.90), Color(0.68, 0.94, 1.0),
			0.34, wind_v, w_tex, w_nrm, -2
		)
		var sheet := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(sx, sz)
		pm.subdivide_width = 2
		pm.subdivide_depth = 2
		sheet.mesh = pm
		sheet.material_override = m_water
		sheet.position = Vector3(cx + off_x, water_y, cz + off_z)
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(sheet)

		# Subtle bright caustic shimmer plane right beneath surface for genuine optical depth!
		var m_caust := _element_mat(
			"water_caust", 0, Color(0.14, 0.66, 0.88, 0.42), Color(0.88, 0.98, 1.0),
			0.45, -wind_v * 0.6, w_tex, w_nrm, -3
		)
		var sub := MeshInstance3D.new()
		sub.mesh = _get_plane(minf(sx, sz) * 0.90)
		sub.material_override = m_caust
		sub.position = Vector3(cx + off_x, water_y - 0.038, cz + off_z)
		sub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(sub)
	elif s.substance == EWTypes.Substance.WATER and s.phase == -1:
		# Multi-faceted refractive crystalline ice plate with glinting bevel crystal spikes!
		var m_ice := _element_mat("ice_surf", 1, Color(0.24, 0.84, 0.98, 0.86), Color(0.95, 0.99, 1.0), 0.92, wind_v, null, null, -1)
		var slab := MeshInstance3D.new()
		var thick := 0.058 if s.ice_decay_pulses != 1 else 0.032
		slab.mesh = _get_beveled_box(Vector3(0.90, thick, 0.90), 0.020)
		slab.material_override = m_ice
		slab.position = Vector3(cx, top_y + thick * 0.5, cz)
		root.add_child(slab)
		var shard_specs := [
			[Vector3(-0.31, 0.11, -0.29), Vector3(0.18, 0.24, 0.18), Vector3(0.16, 0.55, -0.18)],
			[Vector3(0.29, 0.09, -0.27), Vector3(0.14, 0.19, 0.14), Vector3(-0.14, 1.45, 0.20)],
			[Vector3(-0.26, 0.08, 0.30), Vector3(0.13, 0.16, 0.13), Vector3(0.22, 2.20, 0.12)],
		]
		for sp: Array in shard_specs:
			var shard := MeshInstance3D.new()
			shard.mesh = _get_prism(sp[1] as Vector3)
			shard.material_override = m_ice
			shard.position = Vector3(cx, top_y, cz) + (sp[0] as Vector3)
			shard.rotation = sp[2] as Vector3
			root.add_child(shard)
	elif s.substance == EWTypes.Substance.OIL and s.phase == 0:
		# Glossy organic obsidian-amber lacquer oil slick (ZERO flat circular hockey pucks!)
		var m_oil := _element_mat(
			"oil_lacq", 2, Color(0.025, 0.020, 0.022, 0.98), Color(0.54, 0.32, 0.12),
			0.18, wind_v, o_tex, o_nrm, -2
		)
		var elev := cell.terrain.elevation
		var main_slick := MeshInstance3D.new()
		main_slick.mesh = _get_plane(0.96)
		main_slick.material_override = m_oil
		main_slick.position = Vector3(cx, top_y + 0.022, cz)
		main_slick.rotation.y = float((c.x * 19 + c.y * 31) % 7) * 0.45
		main_slick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(main_slick)
		# Organic bridging puddles toward neighboring oil tiles so oil pools merge fluidly!
		var oil_dirs := [
			[Vector2i(1, 0), Vector3(0.36, 0.021, 0.0)],
			[Vector2i(0, 1), Vector3(0.0, 0.021, 0.36)],
		]
		for od: Array in oil_dirs:
			if _has_liquid_oil(state, c + (od[0] as Vector2i), elev):
				var br := MeshInstance3D.new()
				br.mesh = _get_plane(0.62)
				br.material_override = m_oil
				br.position = Vector3(cx, top_y, cz) + (od[1] as Vector3)
				br.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(br)
	elif s.substance == EWTypes.Substance.OIL and s.phase == -1:
		var m_wax := _element_mat("wax_surf", 3, Color(0.68, 0.44, 0.18, 0.95), Color(0.92, 0.72, 0.38), 0.18, wind_v, null, null, -2)
		var p := MeshInstance3D.new()
		p.mesh = _get_beveled_box(Vector3(0.82, 0.072, 0.82), 0.028)
		p.material_override = m_wax
		p.position = Vector3(cx, top_y + 0.036, cz)
		p.rotation.y = 0.25
		root.add_child(p)
	elif s.substance == EWTypes.Substance.OIL and s.phase == 1:
		# Glowing charred ember bed + 5 layered curling 3D flame tongues + warm OmniLight3D!
		var m_bed := _element_mat("blaze_bed", 9, Color(0.95, 0.34, 0.06, 0.92), Color(1.0, 0.86, 0.32), 1.85, wind_v, null, null, -2)
		var bed := MeshInstance3D.new()
		bed.mesh = _get_plane(0.84)
		bed.material_override = m_bed
		bed.position = Vector3(cx, top_y + 0.014, cz)
		bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bed)

		var m_fire := _element_mat("blaze_surf", 4, Color(1.0, 0.32, 0.06, 0.92), Color(1.0, 0.94, 0.52), 2.35, wind_v, null, null, 0)
		var offsets := [
			[Vector2(-0.24, -0.16), 0.44, 0.32, 0.2],
			[Vector2(0.22, -0.18), 0.52, 0.30, 1.3],
			[Vector2(0.0, 0.22), 0.48, 0.34, 2.4],
			[Vector2(-0.14, 0.08), 0.62, 0.28, 3.6],
			[Vector2(0.14, 0.06), 0.38, 0.26, 4.9],
		]
		for fl: Array in offsets:
			var o: Vector2 = fl[0] as Vector2
			var fin := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(float(fl[2]), float(fl[1]))
			qm.subdivide_depth = 3
			fin.mesh = qm
			fin.material_override = m_fire
			fin.position = Vector3(cx + o.x, top_y + float(fl[1]) * 0.46, cz + o.y)
			fin.rotation.y = float(fl[3])
			fin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(fin)
		if allow_light:
			var lgt := OmniLight3D.new()
			lgt.light_color = Color(1.0, 0.52, 0.16)
			lgt.light_energy = 2.1
			lgt.omni_range = 3.2
			lgt.omni_attenuation = 1.4
			lgt.position = Vector3(cx, top_y + 0.54, cz)
			root.add_child(lgt)

	# Crisp runic imprint rings (Spark gold-violet / Blight emerald — visible even sealed in ice!)
	if s.spark == 1:
		var sm := _element_mat("imp_spark", 8, Color(1.0, 0.88, 0.24, 0.92), Color(0.76, 0.56, 1.0), 1.85, wind_v, null, null, 0)
		var ring := MeshInstance3D.new()
		ring.mesh = _get_torus(0.29, 0.34)
		ring.material_override = sm
		ring.position = Vector3(cx, top_y + 0.055, cz)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)
	if s.blight == 1:
		var bm := _element_mat("imp_blight", 8, Color(0.22, 0.92, 0.40, 0.90), Color(0.76, 1.0, 0.72), 1.60, wind_v, null, null, 0)
		var ring_b := MeshInstance3D.new()
		ring_b.mesh = _get_torus(0.20, 0.25)
		ring_b.material_override = bm
		ring_b.position = Vector3(cx, top_y + 0.052, cz)
		ring_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring_b)


func _build_air_cloud(root: Node3D, a: EWState.AirLayer, cx: float, top_y: float, cz: float, wind_v: Vector2) -> void:
	## Airy layered translucent volumetric plume (sunlit top scatter + cool slate belly, ZERO muddy blobs!)
	var is_smoke := a.kind == EWTypes.AirKind.SMOKE
	var pcol := Color(0.32, 0.35, 0.42, 0.44) if is_smoke else Color(0.76, 0.90, 1.0, 0.38)
	var acol := Color(1.0, 0.72, 0.42, 1.0) if is_smoke else Color(0.94, 0.99, 1.0, 1.0)
	if a.spark == 1:
		acol = Color(1.0, 0.92, 0.38)
	elif a.blight == 1:
		acol = Color(0.32, 0.95, 0.46)
	var em_s := 1.05 if (a.spark == 1 or a.blight == 1) else (0.52 if is_smoke else 0.48)
	var mat := _element_mat("air3d_%d_%d_%d" % [a.kind, a.spark, a.blight], 5, pcol, acol, em_s, wind_v, null, null, 1)

	var puffs := [
		[Vector3(0.0, 0.92, 0.0), Vector3(0.42, 0.26, 0.40)],
		[Vector3(-0.24, 0.84, -0.15), Vector3(0.32, 0.20, 0.30)],
		[Vector3(0.25, 0.88, -0.12), Vector3(0.30, 0.22, 0.28)],
		[Vector3(-0.16, 0.86, 0.22), Vector3(0.28, 0.19, 0.30)],
		[Vector3(0.20, 0.82, 0.19), Vector3(0.26, 0.18, 0.27)],
		[Vector3(0.04, 1.14, -0.04), Vector3(0.32, 0.23, 0.31)],
		[Vector3(-0.10, 1.24, 0.08), Vector3(0.24, 0.20, 0.25)],
		[Vector3(0.12, 1.34, -0.06), Vector3(0.18, 0.17, 0.18)],
	]
	for pf: Array in puffs:
		var sp := MeshInstance3D.new()
		sp.mesh = _get_sphere(1.0)
		sp.material_override = mat
		sp.position = Vector3(cx, top_y, cz) + (pf[0] as Vector3)
		sp.scale = pf[1] as Vector3
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(sp)


func rebuild_tactical_inlays(root: Node3D, frame: EWPresentationFrame) -> void:
	clear_children(root)
	var st := frame.state
	if st == null:
		return

	# 1. Subtle recessed floor sigils & corner chevrons (ZERO neon bloom!)
	var move_tiles: Dictionary = frame.reachable_tiles if not frame.reachable_tiles.is_empty() else frame.smart_reachable_tiles
	var m_move := _element_mat("tac_move", 6, Color(0.14, 0.62, 0.92, 0.84), Color(0.76, 0.96, 1.0), 0.48, Vector2.RIGHT, null, null, -1)
	for raw_p in move_tiles.keys():
		if raw_p is Vector2i and st.in_bounds(raw_p as Vector2i):
			_add_ground_inlay(root, st, raw_p as Vector2i, m_move, 0.88, 0.036)

	var m_flux := _element_mat("tac_flux", 6, Color(0.92, 0.68, 0.16, 0.88), Color(1.0, 0.94, 0.58), 0.62, Vector2.RIGHT, null, null, -1)
	for fp: Vector2i in frame.smart_flux_tiles:
		if st.in_bounds(fp):
			_add_ground_inlay(root, st, fp, m_flux, 0.86, 0.040)

	var m_tgt := _element_mat("tac_tgt", 6, Color(0.94, 0.66, 0.14, 0.92), Color(1.0, 0.95, 0.66), 0.72, Vector2.RIGHT, null, null, -1)
	for tp: Vector2i in frame.valid_targets:
		if st.in_bounds(tp):
			_add_ground_inlay(root, st, tp, m_tgt, 0.90, 0.046)

	# 2. Overwatch Traps (Sequence 7 gilded rune sigil + filigree ring)
	var m_ow := _element_mat("tac_ow", 6, Color(0.96, 0.74, 0.18, 0.92), Color(1.0, 0.96, 0.68), 0.82, Vector2.RIGHT, null, null, -1)
	for raw_op in st.overwatch_traps.keys():
		if raw_op is Vector2i and st.in_bounds(raw_op as Vector2i):
			_add_ground_inlay(root, st, raw_op as Vector2i, m_ow, 0.78, 0.048)

	# 3. Spawn Portals (Refined concentric crimson-rose rift rings + soft ground rune)
	var m_sp := _element_mat("tac_spawn", 6, Color(0.90, 0.14, 0.36, 0.90), Color(1.0, 0.68, 0.80), 0.76, Vector2.RIGHT, null, null, -1)
	var m_sp_ring := _element_mat("tac_sp_ring", 8, Color(0.96, 0.18, 0.42, 0.86), Color(1.0, 0.78, 0.86), 1.35, Vector2.RIGHT, null, null, 1)
	for sp: EWState.SpawnTelegraph in st.pending_spawns:
		if st.in_bounds(sp.pos):
			_add_ground_inlay(root, st, sp.pos, m_sp, 0.86, 0.048)
			var ty := unit_stand_y(st.cell_at(sp.pos))
			var halo := MeshInstance3D.new()
			halo.mesh = _get_torus(0.28, 0.33)
			halo.material_override = m_sp_ring
			halo.position = coord_to_world(sp.pos, ty + 0.10)
			halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(halo)
			var inner_r := MeshInstance3D.new()
			inner_r.mesh = _get_torus(0.16, 0.19)
			inner_r.material_override = m_sp_ring
			inner_r.position = coord_to_world(sp.pos, ty + 0.19)
			inner_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(inner_r)

	# 4. Enemy Intent 3D Diegetic Telegraphs: Etched Floor Rune Rings + Gossamer Elevated Silk Threads!
	var m_int := _element_mat("tac_intent", 6, Color(0.88, 0.18, 0.34, 0.72), Color(1.0, 0.80, 0.62), 0.56, Vector2.RIGHT, null, null, -1)
	var m_cancel := _element_mat("tac_cancel", 6, Color(0.16, 0.80, 0.44, 0.80), Color(0.78, 1.0, 0.84), 0.62, Vector2.RIGHT, null, null, -1)
	var m_mag := _element_mat("tac_mag", 6, Color(0.18, 0.72, 0.96, 0.78), Color(0.82, 0.97, 1.0), 0.60, Vector2.RIGHT, null, null, -1)
	var m_oilp := _element_mat("tac_oilp", 6, Color(0.92, 0.48, 0.14, 0.78), Color(1.0, 0.86, 0.48), 0.60, Vector2.RIGHT, null, null, -1)

	var m_arc_red := _element_mat("arc_silk_red", 8, Color(0.90, 0.22, 0.34, 0.40), Color(1.0, 0.82, 0.48), 0.76, Vector2.RIGHT, null, null, 2)
	var m_arc_red_hi := _element_mat("arc_silk_red_hi", 8, Color(0.96, 0.20, 0.36, 0.82), Color(1.0, 0.88, 0.58), 1.15, Vector2.RIGHT, null, null, 2)
	var m_arc_grn := _element_mat("arc_silk_grn", 8, Color(0.16, 0.80, 0.44, 0.68), Color(0.78, 1.0, 0.84), 0.96, Vector2.RIGHT, null, null, 2)
	var m_arc_mag := _element_mat("arc_silk_mag", 8, Color(0.18, 0.76, 0.98, 0.56), Color(0.84, 0.98, 1.0), 0.92, Vector2.RIGHT, null, null, 2)
	var m_arc_oil := _element_mat("arc_silk_oil", 8, Color(0.94, 0.52, 0.16, 0.56), Color(1.0, 0.88, 0.52), 0.88, Vector2.RIGHT, null, null, 2)

	var count := mini(st.intents.size(), frame.intent_now.size())
	for i in range(count):
		var it := st.intents[i]
		var now_d: Dictionary = frame.intent_now[i]
		if not bool(now_d.get("active", false)):
			continue
		var aft_d: Dictionary = frame.intent_after[i] if i < frame.intent_after.size() else {}
		var canceled := not aft_d.is_empty() and not bool(aft_d.get("active", true))
		var tiles: Array = now_d.get("tiles", [])
		var is_focused := frame.preview_valid or tiles.has(frame.hovered_tile)
		if st.bodies.has(it.enemy_id) and (st.bodies[it.enemy_id] as EWState.BodyEntity).pos == frame.hovered_tile:
			is_focused = true
		var use_m := m_cancel if canceled else m_int
		var use_arc := m_arc_grn if canceled else (m_arc_red_hi if is_focused else m_arc_red)
		var arc_w := 0.034 if (is_focused or canceled) else 0.022

		for t_raw in tiles:
			if t_raw is Vector2i and st.in_bounds(t_raw as Vector2i):
				var tc := t_raw as Vector2i
				_add_ground_inlay(root, st, tc, use_m, 0.84, 0.048)
				_add_target_rune_ring(root, st, tc, use_arc, 0.34, 0.365, 0.058)

		# Slender gossamer 3D silk trajectory arcing cleanly HIGH ABOVE figurine heads!
		if st.bodies.has(it.enemy_id) and not tiles.is_empty():
			var eb: EWState.BodyEntity = st.bodies[it.enemy_id]
			var last_t: Vector2i = tiles[tiles.size() - 1]
			if st.in_bounds(eb.pos) and st.in_bounds(last_t) and last_t != eb.pos:
				var p0 := coord_to_world(eb.pos, unit_stand_y(st.cell_at(eb.pos)) + 1.18)
				var p1 := coord_to_world(last_t, unit_stand_y(st.cell_at(last_t)) + 0.10)
				var span := p0.distance_to(p1)
				var apex := maxf(p0.y, p1.y) + clampf(1.05 + span * 0.22, 1.16, 1.96)
				_add_parabolic_arc(root, p0, p1, apex, arc_w, use_arc)

		for pull_raw in now_d.get("pull_targets", []):
			if pull_raw is Dictionary and pull_raw.has("from"):
				var pf: Vector2i = pull_raw["from"]
				if st.in_bounds(pf):
					_add_ground_inlay(root, st, pf, m_mag, 0.78, 0.052)
					_add_target_rune_ring(root, st, pf, m_arc_mag, 0.31, 0.335, 0.062)
					if pull_raw.has("to"):
						var pt: Vector2i = pull_raw["to"]
						if st.in_bounds(pt) and pt != pf:
							var mp0 := coord_to_world(pf, unit_stand_y(st.cell_at(pf)) + 1.02)
							var mp1 := coord_to_world(pt, unit_stand_y(st.cell_at(pt)) + 0.30)
							_add_parabolic_arc(root, mp0, mp1, maxf(mp0.y, mp1.y) + 0.92, 0.026, m_arc_mag)

		for ot_raw in now_d.get("oil_tiles", []):
			if ot_raw is Vector2i and st.in_bounds(ot_raw as Vector2i):
				var oc := ot_raw as Vector2i
				_add_ground_inlay(root, st, oc, m_oilp, 0.74, 0.052)
				_add_target_rune_ring(root, st, oc, m_arc_oil, 0.29, 0.315, 0.058)

	# 5. Hover cursor tile highlight (crisp gilded corner reticle)
	if st.in_bounds(frame.hovered_tile):
		var hc := Color(0.20, 0.84, 0.98, 0.94) if frame.sandbox_edit_mode else Color(0.98, 0.78, 0.24, 0.94)
		var m_hov := _element_mat("tac_hov_%d" % int(frame.sandbox_edit_mode), 6, hc, Color(1.0, 0.98, 0.84), 0.88, Vector2.RIGHT, null, null, 0)
		_add_ground_inlay(root, st, frame.hovered_tile, m_hov, 0.93, 0.064)


func _add_ground_inlay(root: Node3D, st: EWState, c: Vector2i, mat: Material, sz: float, y_off: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = _get_plane(sz)
	m.material_override = mat
	var ty := tile_top_y(st.cell_at(c))
	m.position = coord_to_world(c, ty + y_off)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)


func _add_target_rune_ring(root: Node3D, st: EWState, c: Vector2i, mat: Material, ir: float, orad: float, y_off: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = _get_torus(ir, orad)
	m.material_override = mat
	var ty := unit_stand_y(st.cell_at(c))
	m.position = coord_to_world(c, ty + y_off)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)


func _add_parabolic_arc(root: Node3D, p0: Vector3, p1: Vector3, apex_y: float, half_w: float, mat: Material) -> void:
	## Builds a smooth elevated 3D parabolic trajectory ribbon with crossed fin + landing chevron!
	var ctrl := (p0 + p1) * 0.5
	ctrl.y = apex_y * 2.0 - (p0.y + p1.y) * 0.5
	var segs := 18
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var horiz := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
	var side := Vector3(-horiz.z, 0.0, horiz.x).normalized() if horiz.length_squared() > 0.001 else Vector3.RIGHT
	var pts: Array[Vector3] = []
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var omt := 1.0 - t
		var pt := p0 * (omt * omt) + ctrl * (2.0 * omt * t) + p1 * (t * t)
		pts.append(pt)

	# Emit crossed horizontal + vertical tapered ribbons so the arc looks plush from ANY orbit angle!
	for pass_i in range(2):
		for i in range(segs):
			var t0 := float(i) / float(segs)
			var t1 := float(i + 1) / float(segs)
			var a := pts[i]
			var b := pts[i + 1]
			var tang := (b - a).normalized()
			var perp := side if pass_i == 0 else tang.cross(side).normalized()
			var w0 := half_w * (0.65 + 0.55 * sin(t0 * PI))
			var w1 := half_w * (0.65 + 0.55 * sin(t1 * PI))
			var n := tang.cross(perp).normalized()

			st.set_normal(n)
			st.set_uv(Vector2(t0, 0.0)); st.add_vertex(a - perp * w0)
			st.set_uv(Vector2(t1, 0.0)); st.add_vertex(b - perp * w1)
			st.set_uv(Vector2(t1, 1.0)); st.add_vertex(b + perp * w1)
			st.set_uv(Vector2(t0, 0.0)); st.add_vertex(a - perp * w0)
			st.set_uv(Vector2(t1, 1.0)); st.add_vertex(b + perp * w1)
			st.set_uv(Vector2(t0, 1.0)); st.add_vertex(a + perp * w0)

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

	# Delicate concentric inner etched landing rune halo (ZERO chunky opaque spikes near feet!)
	var inner_halo := MeshInstance3D.new()
	inner_halo.mesh = _get_torus(0.16, 0.185)
	inner_halo.material_override = mat
	inner_halo.position = Vector3(p1.x, p1.y - 0.02, p1.z)
	inner_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(inner_halo)


func _cardstock_mat(
	key: String, base_col: Color, edge_col: Color, rough: float, metal: float,
	albedo_tex: Texture2D = null, normal_tex: Texture2D = null, opts: Dictionary = {}
) -> ShaderMaterial:
	var rough_tex: Texture2D = opts.get("rough_tex", null) as Texture2D
	var tex_scale := float(opts.get("tex_scale", 0.48))
	var normal_depth := float(opts.get("normal_depth", 0.90))
	var tile_var := float(opts.get("tile_var", 0.0))
	var mortar := float(opts.get("mortar", 0.0))
	var aid := albedo_tex.get_instance_id() if albedo_tex != null else 0
	var rid := rough_tex.get_instance_id() if rough_tex != null else 0
	var full_key := "%s_%d_%d" % [key, aid, rid]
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
	m.set_shader_parameter("tile_variation", tile_var)
	m.set_shader_parameter("mortar_ao", mortar)
	if albedo_tex != null:
		m.set_shader_parameter("use_albedo_tex", true)
		m.set_shader_parameter("albedo_tex", albedo_tex)
	if normal_tex != null:
		m.set_shader_parameter("use_normal_tex", true)
		m.set_shader_parameter("normal_tex", normal_tex)
	if rough_tex != null:
		m.set_shader_parameter("use_roughness_tex", true)
		m.set_shader_parameter("roughness_tex", rough_tex)
	_mat_cache[full_key] = m
	return m


func _element_mat(
	key: String, mode_i: int, pcol: Color, acol: Color, em_str: float,
	flow: Vector2 = Vector2(1.0, 0.0), surf_tex: Texture2D = null,
	surf_nrm: Texture2D = null, r_prio: int = 0
) -> ShaderMaterial:
	var full_key := "%s_%d_%d" % [key, surf_tex.get_instance_id() if surf_tex != null else 0, r_prio]
	if _mat_cache.has(full_key):
		return _mat_cache[full_key] as ShaderMaterial
	var m := ShaderMaterial.new()
	m.shader = SHADER_ELEMENT
	m.render_priority = r_prio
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
	## Procedural 3D top-chamfered prism catching crisp physical sunlight highlights along every edge!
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

	var emit_quad := func(a: Vector3, b_pt: Vector3, c_pt: Vector3, d_pt: Vector3) -> void:
		var n := (c_pt - a).cross(b_pt - a).normalized()
		st.set_normal(n)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(b_pt)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(c_pt)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(c_pt)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(d_pt)

	var t0 := Vector3(-ix, hy, -iz)
	var t1 := Vector3(ix, hy, -iz)
	var t2 := Vector3(ix, hy, iz)
	var t3 := Vector3(-ix, hy, iz)
	emit_quad.call(t0, t1, t2, t3)

	var m0 := Vector3(-hx, sy, -hz)
	var m1 := Vector3(hx, sy, -hz)
	var m2 := Vector3(hx, sy, hz)
	var m3 := Vector3(-hx, sy, hz)

	var l0 := Vector3(-hx, -hy, -hz)
	var l1 := Vector3(hx, -hy, -hz)
	var l2 := Vector3(hx, -hy, hz)
	var l3 := Vector3(-hx, -hy, hz)

	emit_quad.call(m0, m1, t1, t0)
	emit_quad.call(m1, m2, t2, t1)
	emit_quad.call(m2, m3, t3, t2)
	emit_quad.call(m3, m0, t0, t3)

	emit_quad.call(l0, l1, m1, m0)
	emit_quad.call(l1, l2, m2, m1)
	emit_quad.call(l2, l3, m3, m2)
	emit_quad.call(l3, l0, m0, m3)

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
	c.radial_segments = 14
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


func _get_sphere(rad: float) -> SphereMesh:
	var k := "sp_%.3f" % rad
	if _box_cache.has(k):
		return _box_cache[k] as SphereMesh
	var s := SphereMesh.new()
	s.radius = rad
	s.height = rad * 2.0
	s.radial_segments = 14
	s.rings = 8
	_box_cache[k] = s
	return s


func _get_torus(inner_r: float, outer_r: float) -> TorusMesh:
	var k := "tor_%.3f_%.3f" % [inner_r, outer_r]
	if _box_cache.has(k):
		return _box_cache[k] as TorusMesh
	var t := TorusMesh.new()
	t.inner_radius = inner_r
	t.outer_radius = outer_r
	t.rings = 24
	t.ring_segments = 10
	_box_cache[k] = t
	return t


func _spawn_m(root: Node3D, m: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	root.add_child(mi)


func build_outer_periphery(
	root: Node3D, fw: float, fh: float, ambient_temp: int, is_boss: bool, mats: Dictionary, has_gpu: bool
) -> void:
	## Dense handcrafted outer embankments, viaduct cliffs, stone lanterns, foundry gears & Nordic runestones!
	var arch_m: Material = mats["arch"] as Material
	var terr_m: Material = mats["terrace"] as Material
	var brass_m: Material = mats["brass"] as Material
	var iron_m: Material = mats["iron"] as Material
	var is_arid := ambient_temp == EWTypes.AmbientTemp.ARID
	var is_frost := ambient_temp == EWTypes.AmbientTemp.FROST

	# 1. Outer stepped terraced cliff embankments framing the barren upper-left & upper-right margins!
	var cliff_specs := [
		[Vector3(-4.1, -1.55, -2.5), Vector3(3.4, 1.55, 5.2), 0.10],
		[Vector3(-3.8, -1.72, 2.2), Vector3(2.8, 1.25, 4.4), -0.08],
		[Vector3(1.2, -1.58, -4.3), Vector3(6.4, 1.50, 3.0), 0.04],
		[Vector3(fw - 0.5, -1.52, -4.2), Vector3(5.6, 1.62, 3.2), -0.06],
		[Vector3(fw + 4.1, -1.55, -1.2), Vector3(3.4, 1.58, 5.6), -0.10],
		[Vector3(fw + 3.9, -1.68, 4.2), Vector3(3.0, 1.32, 5.4), 0.08],
		[Vector3(fw + 3.6, -1.78, fh + 1.8), Vector3(3.2, 1.12, 3.2), 0.14],
		[Vector3(-3.6, -1.78, fh + 1.2), Vector3(2.8, 1.10, 3.0), -0.14],
	]
	for cf: Array in cliff_specs:
		var cp: Vector3 = cf[0] as Vector3
		var csz: Vector3 = cf[1] as Vector3
		_spawn_m(root, _get_beveled_box(csz, 0.14), terr_m, cp, Vector3(0.0, float(cf[2]), 0.0))
		var ledge_sz := Vector3(csz.x * 0.82, 0.24, csz.z * 0.82)
		_spawn_m(root, _get_beveled_box(ledge_sz, 0.06), arch_m, cp + Vector3(0.0, csz.y * 0.5 + 0.08, 0.0), Vector3(0.0, float(cf[2]), 0.0))

	if is_arid:
		_build_periph_arid(root, fw, fh, is_boss, terr_m, brass_m, iron_m, has_gpu)
	elif is_frost:
		_build_periph_frost(root, fw, fh, arch_m, terr_m, brass_m, has_gpu)
	else:
		_build_periph_temperate(root, fw, fh, arch_m, terr_m, brass_m, has_gpu)


func _build_periph_temperate(
	root: Node3D, fw: float, fh: float, arch_m: Material, terr_m: Material, brass_m: Material, has_gpu: bool
) -> void:
	# Japanese Stone Toro Garden Lanterns glowing along outer mossy embankments!
	var glow_m := StandardMaterial3D.new()
	glow_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_m.albedo_color = Color(1.0, 0.92, 0.65)
	glow_m.emission_enabled = true
	glow_m.emission = Color(1.0, 0.72, 0.26)
	glow_m.emission_energy_multiplier = 2.4
	for tp: Vector3 in [
		Vector3(-3.0, -0.58, -1.8), Vector3(fw + 3.0, -0.56, -0.6),
		Vector3(fw + 2.9, -0.82, 5.2), Vector3(-2.7, -0.86, 4.2),
	]:
		_spawn_m(root, _get_beveled_box(Vector3(0.56, 0.16, 0.56), 0.03), terr_m, tp)
		_spawn_m(root, _get_cyl(0.14, 0.62), arch_m, tp + Vector3(0.0, 0.38, 0.0))
		_spawn_m(root, _get_beveled_box(Vector3(0.42, 0.10, 0.42), 0.02), terr_m, tp + Vector3(0.0, 0.72, 0.0))
		_spawn_m(root, _get_box(Vector3(0.24, 0.26, 0.24)), glow_m, tp + Vector3(0.0, 0.90, 0.0))
		_spawn_m(root, _get_beveled_box(Vector3(0.66, 0.14, 0.66), 0.04), terr_m, tp + Vector3(0.0, 1.08, 0.0))
		_spawn_m(root, _get_cyl(0.06, 0.16), brass_m, tp + Vector3(0.0, 1.22, 0.0))
		if has_gpu:
			var lgt := OmniLight3D.new()
			lgt.light_color = Color(1.0, 0.76, 0.34)
			lgt.light_energy = 1.25
			lgt.omni_range = 4.8
			lgt.position = tp + Vector3(0.0, 0.95, 0.0)
			root.add_child(lgt)

	# Sculpted Spoked Brass-Rimmed Wooden Aqueduct Waterwheel beside the West waterfall sluice!
	var wd_m := _cardstock_mat("wwheel_wd", Color(0.42, 0.26, 0.15), Color(0.22, 0.13, 0.08), 0.74, 0.0)
	var wc := Vector3(-2.15, -0.92, 2.35)
	_spawn_m(root, _get_torus(0.76, 0.88), wd_m, wc, Vector3(0.0, 0.0, PI * 0.5))
	_spawn_m(root, _get_torus(0.72, 0.77), brass_m, wc, Vector3(0.0, 0.0, PI * 0.5))
	for si in range(6):
		var a := float(si) * PI / 6.0
		_spawn_m(root, _get_beveled_box(Vector3(0.10, 1.62, 0.07), 0.01), wd_m, wc, Vector3(a, 0.0, 0.0))
		_spawn_m(root, _get_beveled_box(Vector3(0.32, 0.08, 0.16), 0.01), wd_m, wc + Vector3(0.0, cos(a * 2.0) * 0.82, sin(a * 2.0) * 0.82))

	# Sculpted Lily-Pad Clusters & Mossy Stepping Stones in the shimmering outer moat!
	var lily_m := _cardstock_mat("lily_pad", Color(0.22, 0.54, 0.30), Color(0.10, 0.30, 0.16), 0.66, 0.0)
	var blos_m := _cardstock_mat("lotus_pk", Color(0.98, 0.76, 0.82), Color(0.78, 0.48, 0.56), 0.72, 0.0)
	for lp: Vector3 in [
		Vector3(-2.2, -1.58, 4.9), Vector3(-1.9, -1.58, 6.4), Vector3(1.8, -1.58, fh + 2.2),
		Vector3(5.6, -1.58, fh + 2.1), Vector3(fw + 2.2, -1.58, 4.6), Vector3(fw + 2.1, -1.58, 6.2),
	]:
		_spawn_m(root, _get_cyl(0.34, 0.04), lily_m, lp)
		_spawn_m(root, _get_cyl(0.22, 0.04), lily_m, lp + Vector3(0.36, 0.0, -0.22))
		_spawn_m(root, _get_prism(Vector3(0.18, 0.14, 0.18)), blos_m, lp + Vector3(0.04, 0.08, 0.02))

	# Outer Distant Origami Cedar Trees & Garden Shrine Parapet filling upper-left & upper-right skyline!
	var pine_m := _cardstock_mat("outer_pine", Color(0.16, 0.38, 0.22), Color(0.08, 0.22, 0.12), 0.86, 0.0)
	for op: Vector3 in [
		Vector3(-3.8, -0.70, -3.2), Vector3(-4.1, -0.75, 0.2), Vector3(3.4, -0.72, -4.1),
		Vector3(fw + 3.6, -0.68, -2.2), Vector3(fw + 3.8, -0.76, 3.0), Vector3(fw + 3.4, -0.88, 6.8),
	]:
		_spawn_m(root, _get_cyl(0.10, 0.8), wd_m, op + Vector3(0.0, 0.4, 0.0))
		for ti in range(4):
			var cm := CylinderMesh.new()
			cm.top_radius = 0.05 if ti == 3 else 0.16
			cm.bottom_radius = 0.64 - float(ti) * 0.12
			cm.height = 0.36
			cm.radial_segments = 6
			_spawn_m(root, cm, pine_m, op + Vector3(0.0, 0.88 + float(ti) * 0.34, 0.0), Vector3(0.0, float(ti) * 0.5, 0.0))


func _build_periph_arid(
	root: Node3D, fw: float, fh: float, is_boss: bool, terr_m: Material, brass_m: Material, iron_m: Material, has_gpu: bool
) -> void:
	# Giant Half-Submerged Ancient Bronze Cogwheels jutting from the molten slag moat!
	var gears := [
		[Vector3(-2.35, -1.42, 5.8), Vector3(0.38, 0.52, 0.24), 1.05],
		[Vector3(fw + 2.35, -1.40, 4.8), Vector3(-0.32, -0.65, 0.28), 1.15],
		[Vector3(3.2, -1.45, fh + 2.35), Vector3(0.45, 0.20, -0.18), 0.92],
	]
	for gr: Array in gears:
		var gp: Vector3 = gr[0] as Vector3
		var grot: Vector3 = gr[1] as Vector3
		var rad := float(gr[2])
		var g_node := Node3D.new()
		g_node.position = gp
		g_node.rotation = grot
		_spawn_m(g_node, _get_torus(rad * 0.74, rad), brass_m, Vector3.ZERO)
		_spawn_m(g_node, _get_cyl(rad * 0.24, 0.26), iron_m, Vector3.ZERO)
		for ti in range(10):
			var a := float(ti) * TAU / 10.0
			_spawn_m(g_node, _get_beveled_box(Vector3(0.24, 0.20, 0.24), 0.02), brass_m, Vector3(cos(a) * rad * 1.06, 0.0, sin(a) * rad * 1.06), Vector3(0.0, -a, 0.0))
		for si in range(3):
			_spawn_m(g_node, _get_beveled_box(Vector3(rad * 1.7, 0.14, 0.14), 0.02), iron_m, Vector3.ZERO, Vector3(0.0, float(si) * PI / 3.0, 0.0))
		root.add_child(g_node)

	# Tall Industrial Foundry Buttress Towers & Glowing Vent Grates framing upper-left & upper-right skyline!
	var vent_m := _element_mat("forge_vent", 9, Color(1.0, 0.34, 0.05, 0.96), Color(1.0, 0.80, 0.28), 1.55, Vector2.UP, null, null, 0)
	for fp: Vector3 in [
		Vector3(-3.4, -0.75, -2.8), Vector3(-3.3, -0.90, 1.4),
		Vector3(fw + 3.4, -0.75, -2.0), Vector3(fw + 3.4, -0.86, 3.2), Vector3(2.4, -0.78, -3.9),
	]:
		_spawn_m(root, _get_beveled_box(Vector3(1.12, 2.8, 1.12), 0.08), terr_m, fp + Vector3(0.0, 1.1, 0.0))
		_spawn_m(root, _get_beveled_box(Vector3(1.24, 0.18, 1.24), 0.03), iron_m, fp + Vector3(0.0, 2.45, 0.0))
		_spawn_m(root, _get_beveled_box(Vector3(0.68, 0.68, 1.16), 0.02), vent_m, fp + Vector3(0.0, 1.55, 0.0))
		_spawn_m(root, _get_beveled_box(Vector3(1.16, 0.68, 0.68), 0.02), vent_m, fp + Vector3(0.0, 1.55, 0.0))
		_spawn_m(root, _get_torus(0.32, 0.42), brass_m, fp + Vector3(0.0, 2.60, 0.0))
		if has_gpu and is_boss:
			var lgt := OmniLight3D.new()
			lgt.light_color = Color(1.0, 0.46, 0.14)
			lgt.light_energy = 1.4
			lgt.omni_range = 5.4
			lgt.position = fp + Vector3(0.0, 2.7, 0.0)
			root.add_child(lgt)


func _build_periph_frost(
	root: Node3D, fw: float, fh: float, arch_m: Material, terr_m: Material, brass_m: Material, has_gpu: bool
) -> void:
	# Carved Nordic Runestone Monoliths with Glowing Cyan Arcane Sigil Bands + Outer Glacier Crags!
	var rune_m := StandardMaterial3D.new()
	rune_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rune_m.albedo_color = Color(0.68, 0.96, 1.0)
	rune_m.emission_enabled = true
	rune_m.emission = Color(0.24, 0.86, 1.0)
	rune_m.emission_energy_multiplier = 2.4
	var crys_m := _element_mat("outer_crys", 1, Color(0.10, 0.46, 0.84, 0.88), Color(0.84, 0.98, 1.0), 0.78, Vector2.RIGHT, null, null, 0)

	for rp: Array in [
		[Vector3(-3.3, -0.75, -2.2), 0.25, 2.65], [Vector3(-3.2, -0.92, 2.6), -0.30, 2.20],
		[Vector3(2.0, -0.78, -3.8), 0.12, 2.45], [Vector3(fw + 3.2, -0.75, -1.6), -0.24, 2.75],
		[Vector3(fw + 3.3, -0.88, 3.8), 0.35, 2.30], [Vector3(fw + 2.8, -0.98, fh + 1.4), -0.40, 1.95],
	]:
		var pos: Vector3 = rp[0] as Vector3
		var yaw := float(rp[1])
		var rh := float(rp[2])
		_spawn_m(root, _get_beveled_box(Vector3(0.68, rh, 0.38), 0.06), terr_m, pos + Vector3(0.0, rh * 0.45, 0.0), Vector3(0.0, yaw, 0.0))
		_spawn_m(root, _get_beveled_box(Vector3(0.74, 0.12, 0.44), 0.02), rune_m, pos + Vector3(0.0, rh * 0.52, 0.0), Vector3(0.0, yaw, 0.0))
		_spawn_m(root, _get_beveled_box(Vector3(0.72, 0.08, 0.42), 0.02), brass_m, pos + Vector3(0.0, rh * 0.72, 0.0), Vector3(0.0, yaw, 0.0))
		# Companion sapphire crystal spire flanking each runestone
		var cm := CylinderMesh.new()
		cm.top_radius = 0.03
		cm.bottom_radius = 0.26
		cm.height = rh * 0.78
		cm.radial_segments = 6
		_spawn_m(root, cm, crys_m, pos + Vector3(0.45, rh * 0.32, 0.22), Vector3(0.16, yaw, -0.22))
		if has_gpu:
			var lgt := OmniLight3D.new()
			lgt.light_color = Color(0.32, 0.84, 1.0)
			lgt.light_energy = 1.15
			lgt.omni_range = 4.6
			lgt.position = pos + Vector3(0.0, rh * 0.6, 0.0)
			root.add_child(lgt)

	# Ruined Frosted Stone Shrine Archways standing on the outer NW & East glacial shelves
	for ap: Array in [[Vector3(-3.8, -0.78, -0.1), 0.28], [Vector3(fw + 3.6, -0.82, 1.2), -0.35]]:
		var p: Vector3 = ap[0] as Vector3
		var rot_y := float(ap[1])
		var n := Node3D.new()
		n.position = p
		n.rotation.y = rot_y
		_spawn_m(n, _get_beveled_box(Vector3(0.36, 2.2, 0.36), 0.04), arch_m, Vector3(-0.75, 1.1, 0.0))
		_spawn_m(n, _get_beveled_box(Vector3(0.36, 2.2, 0.36), 0.04), arch_m, Vector3(0.75, 1.1, 0.0))
		_spawn_m(n, _get_beveled_box(Vector3(2.2, 0.28, 0.46), 0.04), arch_m, Vector3(0.0, 2.22, 0.0))
		_spawn_m(n, _get_beveled_box(Vector3(2.4, 0.10, 0.54), 0.02), brass_m, Vector3(0.0, 2.40, 0.0))
		root.add_child(n)
