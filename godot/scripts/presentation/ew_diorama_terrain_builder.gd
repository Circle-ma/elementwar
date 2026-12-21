class_name EWDioramaTerrainBuilder
extends RefCounted

## ELEMENT WARS v5 - Next-Gen 3D Sculpted Miniature Terrain, Carved Waterways & Diegetic 3D Telegraphs
## Pure read-only procedural geometry & shared 3D material/mesh helper library driven by EWState. Strictly headless-safe.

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
	return ELEV_FLOOR2_Y if t.elevation >= 2 else ELEV_FLOOR1_Y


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
	return pack.get_roughness_texture(vk) if pack != null else null


static func spawn_mesh(
	parent: Node3D, m: Mesh, mat: Material, pos: Vector3,
	rot: Vector3 = Vector3.ZERO, no_shadow: bool = false, sc: Vector3 = Vector3.ONE
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	if mat != null:
		mi.material_override = mat
	mi.position = pos
	if rot != Vector3.ZERO:
		mi.rotation = rot
	if sc != Vector3.ONE:
		mi.scale = sc
	if no_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func spawn_omni_light(
	parent: Node3D, pos: Vector3, col: Color, energy: float, rng: float, atten: float = 1.0
) -> OmniLight3D:
	var lgt := OmniLight3D.new()
	lgt.light_color = col
	lgt.light_energy = energy
	lgt.omni_range = rng
	lgt.omni_attenuation = atten
	lgt.position = pos
	parent.add_child(lgt)
	return lgt


static func make_glow_mat(albedo: Color, emission: Color, energy: float = 2.4) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = albedo
	mat.emission_enabled = true
	mat.emission = emission
	mat.emission_energy_multiplier = energy
	return mat


static func make_cyl(top_r: float, bot_r: float, h: float, segs: int = 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bot_r
	c.height = h
	c.radial_segments = segs
	return c


static func make_quad(sz: Vector2, sub_d: int = 0, sub_w: int = 0) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = sz
	if sub_d > 0:
		q.subdivide_depth = sub_d
	if sub_w > 0:
		q.subdivide_width = sub_w
	return q


static func make_torus(inner_r: float, outer_r: float, rings: int = 24, ring_segs: int = 10) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner_r
	t.outer_radius = outer_r
	t.rings = rings
	t.ring_segments = ring_segs
	return t


static func make_cardstock_mat(
	base_col: Color, edge_col: Color, rough: float, metal: float = 0.0,
	albedo_tex: Texture2D = null, normal_tex: Texture2D = null, opts: Dictionary = {}
) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_CARDSTOCK
	m.set_shader_parameter("base_color", base_col)
	m.set_shader_parameter("edge_color", edge_col)
	m.set_shader_parameter("roughness_val", rough)
	m.set_shader_parameter("metallic_val", metal)
	m.set_shader_parameter("tex_scale", float(opts.get("tex_scale", 0.48)))
	m.set_shader_parameter("normal_depth", float(opts.get("normal_depth", 0.90)))
	if opts.has("tex_blend"):
		m.set_shader_parameter("tex_blend", float(opts["tex_blend"]))
	if opts.has("tile_var"):
		m.set_shader_parameter("tile_variation", float(opts["tile_var"]))
	if opts.has("mortar"):
		m.set_shader_parameter("mortar_ao", float(opts["mortar"]))
	if albedo_tex != null:
		m.set_shader_parameter("use_albedo_tex", true)
		m.set_shader_parameter("albedo_tex", albedo_tex)
	if normal_tex != null:
		m.set_shader_parameter("use_normal_tex", true)
		m.set_shader_parameter("normal_tex", normal_tex)
	var rough_tex: Texture2D = opts.get("rough_tex", null) as Texture2D
	if rough_tex != null:
		m.set_shader_parameter("use_roughness_tex", true)
		m.set_shader_parameter("roughness_tex", rough_tex)
	return m


static func make_element_mat(
	mode_i: int, pcol: Color, acol: Color, em_str: float,
	flow: Vector2 = Vector2.RIGHT, surf_tex: Texture2D = null,
	surf_nrm: Texture2D = null, r_prio: int = 0, flow_speed: float = -1.0
) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_ELEMENT
	m.render_priority = r_prio
	m.set_shader_parameter("mode", mode_i)
	m.set_shader_parameter("primary_color", pcol)
	m.set_shader_parameter("accent_color", acol)
	m.set_shader_parameter("emission_strength", em_str)
	m.set_shader_parameter("flow_dir", flow)
	if flow_speed >= 0.0:
		m.set_shader_parameter("flow_speed", flow_speed)
	if surf_tex != null:
		m.set_shader_parameter("use_surface_tex", true)
		m.set_shader_parameter("surface_tex", surf_tex)
	if surf_nrm != null:
		m.set_shader_parameter("surface_normal_tex", surf_nrm)
	return m


static func biome_palette(ambient_temp: int) -> Dictionary:
	if ambient_temp == EWTypes.AmbientTemp.ARID:
		return {
			"stone": Color(0.71, 0.53, 0.37), "stone_alt": Color(0.59, 0.42, 0.29), "stone_edge": Color(0.30, 0.19, 0.14),
			"wood": Color(0.44, 0.27, 0.16), "wood_edge": Color(0.26, 0.15, 0.09),
			"metal": Color(0.28, 0.35, 0.44), "metal_edge": Color(0.16, 0.21, 0.28),
			"moss": Color(0.50, 0.44, 0.22), "pit": Color(0.15, 0.11, 0.14),
			"gold": Color(0.88, 0.68, 0.32), "shadow_tint": Color(0.36, 0.28, 0.42),
		}
	if ambient_temp == EWTypes.AmbientTemp.FROST:
		return {
			"stone": Color(0.95, 0.97, 1.0), "stone_alt": Color(0.92, 0.95, 0.99), "stone_edge": Color(0.58, 0.70, 0.86),
			"wood": Color(0.56, 0.42, 0.31), "wood_edge": Color(0.32, 0.22, 0.16),
			"metal": Color(0.46, 0.56, 0.70), "metal_edge": Color(0.24, 0.32, 0.44),
			"moss": Color(0.36, 0.70, 0.74), "pit": Color(0.12, 0.36, 0.58),
			"gold": Color(0.86, 0.73, 0.44), "shadow_tint": Color(0.42, 0.56, 0.78),
		}
	return {
		"stone": Color(0.73, 0.68, 0.57), "stone_alt": Color(0.61, 0.56, 0.46), "stone_edge": Color(0.30, 0.27, 0.23),
		"wood": Color(0.54, 0.35, 0.21), "wood_edge": Color(0.32, 0.19, 0.11),
		"metal": Color(0.34, 0.42, 0.52), "metal_edge": Color(0.19, 0.25, 0.34),
		"moss": Color(0.24, 0.52, 0.28), "pit": Color(0.07, 0.20, 0.30),
		"gold": Color(0.88, 0.72, 0.38), "shadow_tint": Color(0.30, 0.39, 0.54),
	}


func clear_children(node: Node3D) -> void:
	for ch in node.get_children():
		node.remove_child(ch)
		ch.queue_free()


static func _has_liquid(state: EWState, c: Vector2i, sub: int, elev_match: int = -1) -> bool:
	if state == null or not state.in_bounds(c):
		return false
	var cell := state.cell_at(c)
	if sub == EWTypes.Substance.WATER and cell.terrain.kind != EWTypes.TerrainKind.FLOOR:
		return false
	if sub == EWTypes.Substance.OIL and (cell.terrain.kind == EWTypes.TerrainKind.PIT or cell.terrain.kind == EWTypes.TerrainKind.WALL):
		return false
	if elev_match >= 0 and cell.terrain.elevation != elev_match:
		return false
	return cell.surface != null and cell.surface.substance == sub and cell.surface.phase == 0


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
		"pack": pack,
	}

	var gold_mat := cardstock_mat(
		"gold_%d" % state.ambient_temp, pal["gold"], (pal["gold"] as Color).darkened(0.24),
		0.20, 0.88, mats_ctx["mt_tex"] as Texture2D, mats_ctx["mt_nrm"] as Texture2D,
		{"tex_scale": 0.85, "normal_depth": 0.65, "rough_tex": mats_ctx["mt_rgh"]}
	)
	var moss_mat := cardstock_mat("moss_%d" % state.ambient_temp, pal["moss"], (pal["moss"] as Color).darkened(0.26), 0.88, 0.0)
	var daisy_mat := cardstock_mat("daisy", Color(0.99, 0.96, 0.90), Color(0.88, 0.82, 0.70), 0.80, 0.0)
	var pit_mat := cardstock_mat("pit_%d" % state.ambient_temp, pal["pit"], (pal["pit"] as Color).darkened(0.32), 0.72, 0.0)
	var is_frost_b := state.ambient_temp == EWTypes.AmbientTemp.FROST
	var rim_mat := cardstock_mat(
		"frame_%d" % state.ambient_temp,
		Color(0.92, 0.95, 0.99) if is_frost_b else (pal["stone_edge"] as Color),
		Color(0.60, 0.72, 0.87) if is_frost_b else (pal["stone_edge"] as Color).darkened(0.28),
		0.80, 0.0, mats_ctx["wl_tex"] as Texture2D, mats_ctx["wl_nrm"] as Texture2D,
		{"tex_scale": 0.42, "normal_depth": 0.45 if is_frost_b else 0.80, "rough_tex": mats_ctx["wl_rgh"], "tex_blend": 0.48 if is_frost_b else 0.88}
	)
	if is_frost_b:
		rim_mat.set_shader_parameter("frost_continuous_mode", 1.0)

	var fw := float(state.width)
	var fh := float(state.height)
	spawn_mesh(root, get_box(Vector3(fw + 0.36, 0.18, fh + 0.36)), pit_mat, Vector3(fw * 0.5, ELEV_PIT_Y - 0.10, fh * 0.5), Vector3.ZERO, true)
	spawn_mesh(root, get_beveled_box(Vector3(fw + 0.60, 0.30, fh + 0.60), 0.055), rim_mat, Vector3(fw * 0.5, ELEV_PIT_Y - 0.20, fh * 0.5))
	if not is_frost_b:
		spawn_mesh(root, get_beveled_box(Vector3(fw + 0.70, 0.065, fh + 0.70), 0.020), gold_mat, Vector3(fw * 0.5, ELEV_PIT_Y - 0.30, fh * 0.5))

	for y in range(state.height):
		for x in range(state.width):
			var c := Vector2i(x, y)
			var t := state.cell_at(c).terrain
			if t.kind == EWTypes.TerrainKind.PIT:
				_build_pit_ledge(root, c, state, pal)
			elif t.kind == EWTypes.TerrainKind.BRIDGE:
				_build_bridge_tile(root, state, c, t, pal, mats_ctx, gold_mat)
			elif t.kind == EWTypes.TerrainKind.WALL:
				_build_wall_tile(root, c, t, pal, mats_ctx, gold_mat)
			else:
				_build_floor_tile(root, state, c, t, pal, mats_ctx, gold_mat, moss_mat, daisy_mat)
	EWDioramaMeshBatcher.batch_static_children(root)


func _build_pit_ledge(root: Node3D, c: Vector2i, state: EWState, pal: Dictionary) -> void:
	var pos := Vector3(float(c.x) + 0.5, ELEV_PIT_Y + 0.015, float(c.y) + 0.5)
	if state.ambient_temp == EWTypes.AmbientTemp.ARID:
		var m_lava := element_mat("pit_lava", 9, Color(0.96, 0.34, 0.06, 0.94), Color(1.0, 0.84, 0.34), 1.65, Vector2(0.4, 0.6))
		spawn_mesh(root, get_plane(0.96), m_lava, pos - Vector3(0.0, 0.005, 0.0), Vector3.ZERO, true)
	if state.ambient_temp == EWTypes.AmbientTemp.FROST:
		var m_frost_pit := element_mat("pit_frost", 1, Color(0.16, 0.64, 0.88, 0.92), Color(0.88, 0.98, 1.0), 0.48, Vector2(0.5, 0.3))
		spawn_mesh(root, get_plane(0.99), m_frost_pit, pos, Vector3.ZERO, true)
		return
	var glow_col := Color(0.06, 0.34, 0.48, 0.46)
	var m_mist := element_mat("pit_mist_%d" % state.ambient_temp, 0, pal["pit"], glow_col, 0.32, Vector2(0.5, 0.3))
	spawn_mesh(root, get_plane(0.96), m_mist, pos, Vector3.ZERO, true)


func _build_floor_tile(
	root: Node3D, state: EWState, c: Vector2i, t: EWState.TerrainLayer, pal: Dictionary,
	mats_ctx: Dictionary, gold_mat: Material, moss_mat: Material, daisy_mat: Material
) -> void:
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
		base_c = (pal["wood"] as Color).lerp(Color(0.28, 0.12, 0.08), 0.50) if t.burning_fuel > 0 else pal["wood"]
		edge_c = pal["wood_edge"]
		rough = 0.70
		tex = mats_ctx["wd_tex"] as Texture2D; nrm = mats_ctx["wd_nrm"] as Texture2D; rgh = mats_ctx["wd_rgh"] as Texture2D
		t_scale = 0.58; n_depth = 1.02
		key = "fl_wd_%d_%d" % [int(mats_ctx["biome"]), t.burning_fuel]
	elif t.material == EWTypes.TerrainMaterial.METAL:
		base_c = pal["metal"]; edge_c = pal["metal_edge"]
		rough = 0.30; metal = 0.68
		tex = mats_ctx["mt_tex"] as Texture2D; nrm = mats_ctx["mt_nrm"] as Texture2D; rgh = mats_ctx["mt_rgh"] as Texture2D
		t_scale = 0.92; n_depth = 1.08
		key = "fl_mt_%d" % int(mats_ctx["biome"])

	var top_y := ELEV_FLOOR2_Y if t.elevation >= 2 else ELEV_FLOOR1_Y
	var bot_y := ELEV_PIT_Y
	var cx := float(c.x) + 0.5
	var cz := float(c.y) + 0.5
	var is_frost := int(mats_ctx["biome"]) == EWTypes.AmbientTemp.FROST
	var mat := cardstock_mat(
		key, base_c, edge_c, rough, metal, tex, nrm,
		{
			"tex_scale": 0.32 if is_frost else t_scale,
			"normal_depth": (0.38 if is_frost else n_depth * 1.18),
			"tex_blend": (0.52 if is_frost else 0.88),
			"rough_tex": rgh,
			"tile_var": 0.020 if is_frost else 0.095,
			"mortar": 0.0 if is_frost else 0.38,
		}
	)
	if is_frost and t.material == EWTypes.TerrainMaterial.STONE:
		mat.set_shader_parameter("frost_continuous_mode", 1.0)
		mat.set_shader_parameter("backlight_tint", Color(0.74, 0.88, 1.0))
		mat.set_shader_parameter("backlight_strength", 0.14)
	var ashlar_mat := mat
	if t.material == EWTypes.TerrainMaterial.STONE and not is_frost:
		ashlar_mat = cardstock_mat(
			"fl_ash_%d_%d" % [int(mats_ctx["biome"]), int(checker)],
			base_c.darkened(0.08), edge_c, 0.80, 0.0,
			mats_ctx["wl_tex"] as Texture2D, mats_ctx["wl_nrm"] as Texture2D,
			{"tex_scale": 0.54, "normal_depth": 1.15, "rough_tex": mats_ctx["wl_rgh"], "tile_var": 0.06, "mortar": 0.28}
		)

	var is_recessed_water := _has_liquid(state, c, EWTypes.Substance.WATER)
	if is_recessed_water:
		var bed_h := maxf(0.16, top_y - 0.105 - bot_y)
		var bed_mat := cardstock_mat(
			"wbed_%d_%d" % [int(mats_ctx["biome"]), int(checker)],
			base_c.darkened(0.32), edge_c.darkened(0.28), 0.45, 0.0, tex, nrm,
			{"tex_scale": t_scale, "normal_depth": n_depth, "rough_tex": rgh, "tile_var": 0.04, "mortar": 0.20}
		)
		spawn_mesh(root, get_box(Vector3(0.99, bed_h, 0.99)), bed_mat, Vector3(cx, bot_y + bed_h * 0.5, cz))
		var rim_h := 0.115
		var rim_y := top_y - rim_h * 0.5
		for curb: Array in [
			[Vector2i(0, -1), Vector3(0.97, rim_h, 0.125), Vector3(cx, rim_y, cz - 0.435)],
			[Vector2i(0, 1), Vector3(0.97, rim_h, 0.125), Vector3(cx, rim_y, cz + 0.435)],
			[Vector2i(-1, 0), Vector3(0.125, rim_h, 0.97), Vector3(cx - 0.435, rim_y, cz)],
			[Vector2i(1, 0), Vector3(0.125, rim_h, 0.97), Vector3(cx + 0.435, rim_y, cz)],
		]:
			if not _has_liquid(state, c + (curb[0] as Vector2i), EWTypes.Substance.WATER, t.elevation):
				spawn_mesh(root, get_beveled_box(curb[1] as Vector3, 0.024), mat, curb[2] as Vector3)
	else:
		if is_frost and t.material == EWTypes.TerrainMaterial.STONE:
			var slab_h := maxf(0.18, top_y - bot_y)
			spawn_mesh(root, get_box(Vector3(1.002, slab_h, 1.002)), mat, Vector3(cx, bot_y + slab_h * 0.5, cz))
			if ((c.x + c.y) % 2 == 0) or t.elevation >= 2:
				var hl_mat := EWDioramaFrostKit.make_gold_hairline_decal_mat()
				spawn_mesh(root, get_plane(0.96), hl_mat, Vector3(cx, top_y + 0.006, cz), Vector3.ZERO, true)
		else:
			var lower_h := maxf(0.18, (top_y - bot_y) - 0.155)
			spawn_mesh(root, get_box(Vector3(0.986, lower_h, 0.986)), ashlar_mat, Vector3(cx, bot_y + lower_h * 0.5, cz))
			spawn_mesh(root, get_beveled_box(Vector3(0.964, 0.155, 0.964), 0.046), mat, Vector3(cx, top_y - 0.0775, cz))
			if t.material == EWTypes.TerrainMaterial.STONE and (((c.x + c.y) % 2 == 0) or t.elevation >= 2):
				var is_arid_b := int(mats_ctx["biome"]) == EWTypes.AmbientTemp.ARID
				var b_fil: Material = (
					EWDioramaBiomeKits.make_arid_filigree_mat()
					if is_arid_b else EWDioramaBiomeKits.make_temperate_filigree_mat()
				)
				spawn_mesh(root, get_plane(0.92), b_fil, Vector3(cx, top_y + 0.006, cz), Vector3.ZERO, true)

	if t.elevation >= 2:
		if is_frost:
			spawn_mesh(root, get_beveled_box(Vector3(0.992, 0.056, 0.992), 0.018), mat, Vector3(cx, top_y - 0.195, cz))
			spawn_mesh(root, get_beveled_box(Vector3(0.990, 0.022, 0.990), 0.008), gold_mat, Vector3(cx, top_y - 0.155, cz))
		else:
			spawn_mesh(root, get_beveled_box(Vector3(0.992, 0.072, 0.992), 0.020), ashlar_mat, Vector3(cx, top_y - 0.215, cz))
			spawn_mesh(root, get_beveled_box(Vector3(0.988, 0.044, 0.988), 0.014), gold_mat, Vector3(cx, top_y - 0.162, cz))

	if t.material == EWTypes.TerrainMaterial.METAL or t.temp_conductive_rounds > 0:
		var inlay_m := gold_mat if t.temp_conductive_rounds == 0 else element_mat("law_cond", 6, Color(0.28, 0.90, 1.0, 0.9), Color(1.0, 0.95, 0.55), 0.88)
		spawn_mesh(root, get_beveled_box(Vector3(0.74, 0.022, 0.072), 0.008), inlay_m, Vector3(cx, top_y + 0.008, cz))
		spawn_mesh(root, get_beveled_box(Vector3(0.072, 0.022, 0.74), 0.008), inlay_m, Vector3(cx, top_y + 0.008, cz))

	if t.is_water_source:
		var vy := top_y - 0.065 if is_recessed_water else top_y + 0.015
		spawn_mesh(root, get_torus(0.18, 0.27), gold_mat, Vector3(cx, vy + 0.04, cz))
		var src_m := element_mat("src_water", 0, Color(0.10, 0.72, 0.96, 0.95), Color(0.86, 0.98, 1.0), 0.85)
		spawn_mesh(root, get_cyl(0.15, 0.08), src_m, Vector3(cx, vy + 0.035, cz))

	var h := (c.x * 73 + c.y * 37 + t.elevation * 13) % 15
	if not is_frost and not is_recessed_water and t.material == EWTypes.TerrainMaterial.STONE and h <= 2:
		var base_p := Vector3(cx + (0.35 if (h % 2 == 0) else -0.35), top_y + 0.012, cz + (0.35 if (c.x % 2 == 0) else -0.35))
		for li in range(3):
			var ang := float(h) * 0.7 + float(li) * 2.1
			spawn_mesh(root, get_prism(Vector3(0.085, 0.135, 0.018)), moss_mat,
				base_p + Vector3(cos(ang) * 0.042, 0.02, sin(ang) * 0.042), Vector3(0.95, -ang, 0.25))
		if h == 0:
			spawn_mesh(root, get_cyl(0.036, 0.022), daisy_mat, base_p + Vector3(0.0, 0.04, 0.0))
			spawn_mesh(root, get_cyl(0.016, 0.028), gold_mat, base_p + Vector3(0.0, 0.045, 0.0))
	elif not is_frost and not is_recessed_water and t.material == EWTypes.TerrainMaterial.STONE and (h == 5 or h == 11):
		for sx: float in [-0.36, 0.36]:
			for sz: float in [-0.36, 0.36]:
				spawn_mesh(root, get_beveled_box(Vector3(0.068, 0.014, 0.068), 0.005), gold_mat, Vector3(cx + sx, top_y + 0.004, cz + sz))


func _build_wood_deck_tile(
	root: Node3D, c: Vector2i, t: EWState.TerrainLayer, pal: Dictionary, mats_ctx: Dictionary, gold_mat: Material
) -> void:
	var wc: Color = pal["wood"]
	if t.burning_fuel > 0:
		wc = wc.lerp(Color(0.28, 0.12, 0.07), 0.52)
	elif t.durability <= 1:
		wc = wc.darkened(0.20)
	var wd_mat := cardstock_mat(
		"wdeck_%d_%d_%d" % [int(mats_ctx["biome"]), t.burning_fuel, t.durability], wc, pal["wood_edge"], 0.68, 0.0,
		mats_ctx["wd_tex"] as Texture2D, mats_ctx["wd_nrm"] as Texture2D,
		{"tex_scale": 0.62, "normal_depth": 1.0, "rough_tex": mats_ctx["wd_rgh"], "tile_var": 0.05, "mortar": 0.18}
	)
	var st_mat := cardstock_mat(
		"wdeck_base_%d" % int(mats_ctx["biome"]), (pal["stone_alt"] as Color).darkened(0.10), pal["stone_edge"], 0.84, 0.0,
		mats_ctx["st_tex"] as Texture2D, mats_ctx["st_nrm"] as Texture2D,
		{"tex_scale": 0.48, "normal_depth": 0.85, "rough_tex": mats_ctx["st_rgh"], "tile_var": 0.04, "mortar": 0.18}
	)
	var cx := float(c.x) + 0.5
	var cz := float(c.y) + 0.5
	var base_h := ELEV_FLOOR1_Y - ELEV_PIT_Y
	spawn_mesh(root, get_beveled_box(Vector3(0.96, base_h, 0.96), 0.032), st_mat, Vector3(cx, ELEV_PIT_Y + base_h * 0.5, cz))

	var leg_h := ELEV_FLOOR2_Y - ELEV_FLOOR1_Y - 0.06
	for ox: float in [-0.38, 0.38]:
		for oz: float in [-0.38, 0.38]:
			spawn_mesh(root, get_beveled_box(Vector3(0.11, leg_h, 0.11), 0.016), wd_mat, Vector3(cx + ox, ELEV_FLOOR1_Y + leg_h * 0.5, cz + oz))
			spawn_mesh(root, get_beveled_box(Vector3(0.14, 0.06, 0.14), 0.012), gold_mat, Vector3(cx + ox, ELEV_FLOOR1_Y + 0.03, cz + oz))
	for oz: float in [-0.36, 0.36]:
		spawn_mesh(root, get_beveled_box(Vector3(0.92, 0.085, 0.085), 0.014), wd_mat, Vector3(cx, ELEV_FLOOR2_Y - 0.115, cz + oz))
	for pi in range(5):
		spawn_mesh(root, get_beveled_box(Vector3(0.94, 0.082, 0.165), 0.016), wd_mat, Vector3(cx, ELEV_FLOOR2_Y - 0.041, cz - 0.36 + float(pi) * 0.18))
	for ox: float in [-0.41, 0.41]:
		for oz: float in [-0.41, 0.41]:
			spawn_mesh(root, get_cyl(0.028, 0.04), gold_mat, Vector3(cx + ox, ELEV_FLOOR2_Y + 0.008, cz + oz))


func _bridge_rot_y(state: EWState, c: Vector2i) -> float:
	var ew_pits := 0
	var ns_pits := 0
	for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0)]:
		var nc := c + d
		if state.in_bounds(nc) and state.cell_at(nc).terrain.kind == EWTypes.TerrainKind.PIT:
			ew_pits += 1
	for d: Vector2i in [Vector2i(0, -1), Vector2i(0, 1)]:
		var nc := c + d
		if state.in_bounds(nc) and state.cell_at(nc).terrain.kind == EWTypes.TerrainKind.PIT:
			ns_pits += 1
	return PI * 0.5 if ew_pits > ns_pits else 0.0


func _build_bridge_tile(
	root: Node3D, state: EWState, c: Vector2i, t: EWState.TerrainLayer, pal: Dictionary, mats_ctx: Dictionary, gold_mat: Material
) -> void:
	var wc: Color = pal["wood"]
	if t.burning_fuel > 0:
		wc = wc.lerp(Color(0.30, 0.12, 0.06), 0.52)
	elif t.durability <= 1:
		wc = wc.darkened(0.22)
	var mat := cardstock_mat(
		"bridge_%d_%d_%d" % [int(mats_ctx["biome"]), t.burning_fuel, t.durability], wc, pal["wood_edge"], 0.68, 0.0,
		mats_ctx["wd_tex"] as Texture2D, mats_ctx["wd_nrm"] as Texture2D,
		{"tex_scale": 0.65, "normal_depth": 1.0, "rough_tex": mats_ctx["wd_rgh"], "tile_var": 0.04, "mortar": 0.16}
	)
	var beam_mat := cardstock_mat(
		"bridge_beam_%d_%d" % [int(mats_ctx["biome"]), t.burning_fuel], wc.darkened(0.32), pal["wood_edge"], 0.76, 0.0,
		mats_ctx["wd_tex"] as Texture2D, mats_ctx["wd_nrm"] as Texture2D,
		{"tex_scale": 0.65, "normal_depth": 1.0, "rough_tex": mats_ctx["wd_rgh"]}
	)
	var cx := float(c.x) + 0.5
	var cz := float(c.y) + 0.5
	var b_idx := int(mats_ctx["biome"])
	var pk := mats_ctx.get("pack", null) as EWVisualPack
	var rot_y := _bridge_rot_y(state, c)
	if b_idx == EWTypes.AmbientTemp.FROST:
		if EWDioramaFrostKit.spawn_frost_bridge(root, cx, ELEV_FLOOR1_Y, cz, EWDioramaFrostKit.make_frost_material_bank(pk)):
			return
	elif b_idx == EWTypes.AmbientTemp.ARID and t.burning_fuel == 0:
		if EWDioramaBiomeKits.spawn_arid_bridge(root, cx, ELEV_FLOOR1_Y, cz, EWDioramaBiomeKits.make_arid_bank(pk), rot_y):
			return
	elif b_idx == EWTypes.AmbientTemp.TEMPERATE and t.burning_fuel == 0:
		if EWDioramaBiomeKits.spawn_temperate_bridge(root, cx, ELEV_FLOOR1_Y, cz, EWDioramaBiomeKits.make_temperate_bank(pk), rot_y):
			return
	for gz: float in [-0.30, 0.30]:
		spawn_mesh(root, get_beveled_box(Vector3(0.96, 0.11, 0.10), 0.014), beam_mat, Vector3(cx, ELEV_FLOOR1_Y - 0.13, cz + gz))
		for gx: float in [-0.36, 0.36]:
			spawn_mesh(root, get_beveled_box(Vector3(0.08, 0.42, 0.08), 0.012), beam_mat,
				Vector3(cx + gx, ELEV_FLOOR1_Y - 0.32, cz + gz), Vector3(0.0, 0.0, -0.34 if gx < 0.0 else 0.34))
	for i in range(5):
		spawn_mesh(root, get_beveled_box(Vector3(0.155, 0.088, 0.92), 0.016), mat, Vector3(cx - 0.36 + float(i) * 0.18, ELEV_FLOOR1_Y - 0.044, cz))
	for sz: float in [-0.43, 0.43]:
		spawn_mesh(root, get_beveled_box(Vector3(0.96, 0.11, 0.072), 0.015), mat, Vector3(cx, ELEV_FLOOR1_Y + 0.025, cz + sz))
		spawn_mesh(root, get_beveled_box(Vector3(0.09, 0.13, 0.10), 0.010), gold_mat, Vector3(cx, ELEV_FLOOR1_Y + 0.025, cz + sz))
		for sx: float in [-0.40, 0.40]:
			spawn_mesh(root, get_cyl(0.036, 0.20), gold_mat, Vector3(cx + sx, ELEV_FLOOR1_Y + 0.08, cz + sz))


func _build_wall_tile(
	root: Node3D, c: Vector2i, t: EWState.TerrainLayer, pal: Dictionary, mats_ctx: Dictionary, gold_mat: Material
) -> void:
	var base_c: Color = (pal["stone"] as Color).darkened(0.08)
	var edge_c: Color = (pal["stone_edge"] as Color).darkened(0.12)
	var rough := 0.80; var metal := 0.0; var t_scale := 0.52
	var tex: Texture2D = mats_ctx["wl_tex"] as Texture2D
	var nrm: Texture2D = mats_ctx["wl_nrm"] as Texture2D
	var rgh: Texture2D = mats_ctx["wl_rgh"] as Texture2D
	if t.material == EWTypes.TerrainMaterial.WOOD:
		base_c = pal["wood"]; edge_c = pal["wood_edge"]; rough = 0.70; t_scale = 0.62
		tex = mats_ctx["wd_tex"] as Texture2D; nrm = mats_ctx["wd_nrm"] as Texture2D; rgh = mats_ctx["wd_rgh"] as Texture2D
	elif t.material == EWTypes.TerrainMaterial.METAL:
		base_c = pal["metal"]; edge_c = pal["metal_edge"]; rough = 0.28; metal = 0.70; t_scale = 0.90
		tex = mats_ctx["mt_tex"] as Texture2D; nrm = mats_ctx["mt_nrm"] as Texture2D; rgh = mats_ctx["mt_rgh"] as Texture2D

	var mat := cardstock_mat(
		"wall_%d_%d_%d" % [int(mats_ctx["biome"]), t.material, t.burning_fuel], base_c, edge_c, rough, metal, tex, nrm,
		{"tex_scale": t_scale, "normal_depth": 1.05, "rough_tex": rgh, "tile_var": 0.05, "mortar": 0.22}
	)
	var cx := float(c.x) + 0.5; var cz := float(c.y) + 0.5
	var top_y := ELEV_FLOOR2_Y + WALL_HEIGHT * 0.55
	var h := top_y - ELEV_PIT_Y
	var wb_idx := int(mats_ctx["biome"])
	var wpk := mats_ctx.get("pack", null) as EWVisualPack
	if t.material == EWTypes.TerrainMaterial.STONE and t.temp_conductive_rounds == 0 and t.temp_brittle_rounds == 0:
		if wb_idx == EWTypes.AmbientTemp.FROST:
			if EWDioramaFrostKit.spawn_frost_wall(root, cx, ELEV_FLOOR1_Y - 0.12, cz, EWDioramaFrostKit.make_frost_material_bank(wpk)):
				return
		elif wb_idx == EWTypes.AmbientTemp.ARID:
			if EWDioramaBiomeKits.spawn_arid_wall(root, cx, ELEV_FLOOR1_Y - 0.12, cz, EWDioramaBiomeKits.make_arid_bank(wpk)):
				return
		elif wb_idx == EWTypes.AmbientTemp.TEMPERATE:
			if EWDioramaBiomeKits.spawn_temperate_wall(root, cx, ELEV_FLOOR1_Y - 0.12, cz, EWDioramaBiomeKits.make_temperate_bank(wpk)):
				return
	spawn_mesh(root, get_beveled_box(Vector3(0.98, 0.30, 0.98), 0.038), mat, Vector3(cx, ELEV_FLOOR1_Y + 0.06, cz))
	spawn_mesh(root, get_beveled_box(Vector3(0.86, h, 0.86), 0.036), mat, Vector3(cx, ELEV_PIT_Y + h * 0.5, cz))
	spawn_mesh(root, get_beveled_box(Vector3(0.92, 0.09, 0.92), 0.020), mat, Vector3(cx, ELEV_FLOOR2_Y + 0.04, cz))
	spawn_mesh(root, get_beveled_box(Vector3(0.95, 0.068, 0.95), 0.018), gold_mat, Vector3(cx, top_y - 0.165, cz))
	spawn_mesh(root, get_beveled_box(Vector3(0.99, 0.13, 0.99), 0.038),
		gold_mat if t.material == EWTypes.TerrainMaterial.METAL else mat, Vector3(cx, top_y - 0.065, cz))
	for ox: float in [-0.34, 0.34]:
		for oz: float in [-0.34, 0.34]:
			spawn_mesh(root, get_beveled_box(Vector3(0.23, 0.095, 0.23), 0.024), mat, Vector3(cx + ox, top_y + 0.042, cz + oz))
	if t.temp_conductive_rounds > 0:
		var cm := element_mat("wall_cond", 6, Color(0.28, 0.92, 1.0, 0.92), Color(1.0, 0.94, 0.45), 0.90)
		spawn_mesh(root, get_box(Vector3(0.99, 0.10, 0.99)), cm, Vector3(cx, top_y - 0.34, cz))
	if t.temp_brittle_rounds > 0:
		var bm := element_mat("wall_brit", 6, Color(1.0, 0.42, 0.72, 0.92), Color(1.0, 0.92, 0.96), 0.90)
		spawn_mesh(root, get_box(Vector3(1.00, 0.09, 1.00)), bm, Vector3(cx, top_y - 0.52, cz))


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
			var wpos := Vector3(float(x) + 0.5, top_y, float(y) + 0.5)
			if cell.surface != null:
				_build_surface_tile(surf_root, state, c, cell, cell.surface, wpos, wind_v, allow_gpu_lights and blaze_lights < 6, surf_texs)
				if cell.surface.substance == EWTypes.Substance.OIL and cell.surface.phase == 1:
					blaze_lights += 1
			if cell.air != null:
				_build_air_cloud(air_root, cell.air, wpos, wind_v)


func _build_surface_tile(
	root: Node3D, state: EWState, c: Vector2i, cell: EWState.Cell, s: EWState.SurfaceLayer,
	wpos: Vector3, wind_v: Vector2, allow_light: bool, surf_texs: Dictionary
) -> void:
	var cx := wpos.x; var top_y := wpos.y; var cz := wpos.z
	if s.substance == EWTypes.Substance.WATER and s.phase == 0:
		var elev := cell.terrain.elevation
		var min_x := -0.50 if _has_liquid(state, c + Vector2i(-1, 0), EWTypes.Substance.WATER, elev) else -0.39
		var max_x := 0.50 if _has_liquid(state, c + Vector2i(1, 0), EWTypes.Substance.WATER, elev) else 0.39
		var min_z := -0.50 if _has_liquid(state, c + Vector2i(0, -1), EWTypes.Substance.WATER, elev) else -0.39
		var max_z := 0.50 if _has_liquid(state, c + Vector2i(0, 1), EWTypes.Substance.WATER, elev) else 0.39
		var sx := max_x - min_x; var sz := max_z - min_z
		var off := Vector3((min_x + max_x) * 0.5, 0.0, (min_z + max_z) * 0.5)
		var water_y := top_y - 0.032 if cell.terrain.kind == EWTypes.TerrainKind.FLOOR else top_y + 0.018
		var w_tex: Texture2D = surf_texs["w_tex"] as Texture2D
		var w_nrm: Texture2D = surf_texs["w_nrm"] as Texture2D
		var pm := PlaneMesh.new()
		pm.size = Vector2(sx, sz); pm.subdivide_width = 2; pm.subdivide_depth = 2
		var is_frost_w := state.ambient_temp == EWTypes.AmbientTemp.FROST
		var m_water := element_mat(
			"water_canal_frost" if is_frost_w else "water_canal", 0,
			Color(0.10, 0.62, 0.82, 0.96) if is_frost_w else Color(0.04, 0.42, 0.68, 0.90),
			Color(0.86, 0.98, 1.0) if is_frost_w else Color(0.68, 0.94, 1.0),
			0.55 if is_frost_w else 0.34, wind_v, w_tex, w_nrm, -2
		)
		spawn_mesh(root, pm, m_water, Vector3(cx + off.x, water_y, cz + off.z), Vector3.ZERO, true)
		var m_caust := element_mat("water_caust", 0, Color(0.14, 0.66, 0.88, 0.42), Color(0.88, 0.98, 1.0), 0.45, -wind_v * 0.6, w_tex, w_nrm, -3)
		spawn_mesh(root, get_plane(minf(sx, sz) * 0.90), m_caust, Vector3(cx + off.x, water_y - 0.038, cz + off.z), Vector3.ZERO, true)
	elif s.substance == EWTypes.Substance.WATER and s.phase == -1:
		var is_frost_i := state.ambient_temp == EWTypes.AmbientTemp.FROST
		var m_ice := element_mat(
			"ice_surf_frost" if is_frost_i else "ice_surf", 1,
			Color(0.10, 0.62, 0.82, 0.96) if is_frost_i else Color(0.24, 0.84, 0.98, 0.86),
			Color(0.86, 0.98, 1.0) if is_frost_i else Color(0.95, 0.99, 1.0),
			0.55 if is_frost_i else 0.92, wind_v, null, null, -1
		)
		var thick := 0.058 if s.ice_decay_pulses != 1 else 0.032
		spawn_mesh(root, get_beveled_box(Vector3(0.90, thick, 0.90), 0.020), m_ice, Vector3(cx, top_y + thick * 0.5, cz))
		if is_frost_i:
			var snow_lip_m := cardstock_mat("ice_snow_lip", Color(0.95, 0.97, 1.0), Color(0.68, 0.78, 0.92), 0.84, 0.0)
			for lip: Array in [
				[Vector3(0.94, 0.038, 0.06), Vector3(cx, top_y + 0.019, cz - 0.44)],
				[Vector3(0.94, 0.038, 0.06), Vector3(cx, top_y + 0.019, cz + 0.44)],
				[Vector3(0.06, 0.038, 0.84), Vector3(cx - 0.44, top_y + 0.019, cz)],
				[Vector3(0.06, 0.038, 0.84), Vector3(cx + 0.44, top_y + 0.019, cz)],
			]:
				spawn_mesh(root, get_beveled_box(lip[0] as Vector3, 0.012), snow_lip_m, lip[1] as Vector3)
		for sp: Array in [
			[Vector3(-0.31, 0.11, -0.29), Vector3(0.18, 0.24, 0.18), Vector3(0.16, 0.55, -0.18)],
			[Vector3(0.29, 0.09, -0.27), Vector3(0.14, 0.19, 0.14), Vector3(-0.14, 1.45, 0.20)],
			[Vector3(-0.26, 0.08, 0.30), Vector3(0.13, 0.16, 0.13), Vector3(0.22, 2.20, 0.12)],
		]:
			spawn_mesh(root, get_prism(sp[1] as Vector3), m_ice, wpos + (sp[0] as Vector3), sp[2] as Vector3)
	elif s.substance == EWTypes.Substance.OIL and s.phase == 0:
		var is_frost_o := state.ambient_temp == EWTypes.AmbientTemp.FROST
		var m_oil := element_mat(
			"oil_lacq_frost" if is_frost_o else "oil_lacq", 2,
			Color(0.14, 0.16, 0.24, 0.92) if is_frost_o else Color(0.025, 0.020, 0.022, 0.98),
			Color(0.68, 0.54, 0.28) if is_frost_o else Color(0.54, 0.32, 0.12),
			0.22 if is_frost_o else 0.18, wind_v, surf_texs["o_tex"] as Texture2D, surf_texs["o_nrm"] as Texture2D, -2
		)
		spawn_mesh(root, get_plane(0.96), m_oil, Vector3(cx, top_y + 0.022, cz), Vector3(0.0, float((c.x * 19 + c.y * 31) % 7) * 0.45, 0.0), true)
		for od: Array in [[Vector2i(1, 0), Vector3(0.36, 0.021, 0.0)], [Vector2i(0, 1), Vector3(0.0, 0.021, 0.36)]]:
			if _has_liquid(state, c + (od[0] as Vector2i), EWTypes.Substance.OIL, cell.terrain.elevation):
				spawn_mesh(root, get_plane(0.62), m_oil, wpos + (od[1] as Vector3), Vector3.ZERO, true)
	elif s.substance == EWTypes.Substance.OIL and s.phase == -1:
		var m_wax := element_mat("wax_surf", 3, Color(0.68, 0.44, 0.18, 0.95), Color(0.92, 0.72, 0.38), 0.18, wind_v, null, null, -2)
		spawn_mesh(root, get_beveled_box(Vector3(0.82, 0.072, 0.82), 0.028), m_wax, Vector3(cx, top_y + 0.036, cz), Vector3(0.0, 0.25, 0.0))
	elif s.substance == EWTypes.Substance.OIL and s.phase == 1:
		var m_bed := element_mat("blaze_bed", 9, Color(0.95, 0.34, 0.06, 0.92), Color(1.0, 0.86, 0.32), 1.85, wind_v, null, null, -2)
		spawn_mesh(root, get_plane(0.84), m_bed, Vector3(cx, top_y + 0.014, cz), Vector3.ZERO, true)
		var m_fire := element_mat("blaze_surf", 4, Color(1.0, 0.32, 0.06, 0.92), Color(1.0, 0.94, 0.52), 2.35, wind_v, null, null, 0)
		for fl: Array in [
			[Vector2(-0.24, -0.16), 0.44, 0.32, 0.2], [Vector2(0.22, -0.18), 0.52, 0.30, 1.3],
			[Vector2(0.0, 0.22), 0.48, 0.34, 2.4], [Vector2(-0.14, 0.08), 0.62, 0.28, 3.6], [Vector2(0.14, 0.06), 0.38, 0.26, 4.9],
		]:
			var o: Vector2 = fl[0] as Vector2
			spawn_mesh(root, make_quad(Vector2(float(fl[2]), float(fl[1])), 3), m_fire,
				Vector3(cx + o.x, top_y + float(fl[1]) * 0.46, cz + o.y), Vector3(0.0, float(fl[3]), 0.0), true)
		if allow_light:
			spawn_omni_light(root, Vector3(cx, top_y + 0.54, cz), Color(1.0, 0.52, 0.16), 2.1, 3.2, 1.4)

	if s.spark == 1:
		var sm := element_mat("imp_spark", 8, Color(1.0, 0.88, 0.24, 0.92), Color(0.76, 0.56, 1.0), 1.85, wind_v)
		spawn_mesh(root, get_torus(0.29, 0.34), sm, Vector3(cx, top_y + 0.055, cz), Vector3.ZERO, true)
	if s.blight == 1:
		var bm := element_mat("imp_blight", 8, Color(0.22, 0.92, 0.40, 0.90), Color(0.76, 1.0, 0.72), 1.60, wind_v)
		spawn_mesh(root, get_torus(0.20, 0.25), bm, Vector3(cx, top_y + 0.052, cz), Vector3.ZERO, true)


func _build_air_cloud(root: Node3D, a: EWState.AirLayer, wpos: Vector3, wind_v: Vector2) -> void:
	var is_smoke := a.kind == EWTypes.AirKind.SMOKE
	var pcol := Color(0.32, 0.35, 0.42, 0.44) if is_smoke else Color(0.76, 0.90, 1.0, 0.38)
	var acol := Color(1.0, 0.72, 0.42, 1.0) if is_smoke else Color(0.94, 0.99, 1.0, 1.0)
	if a.spark == 1:
		acol = Color(1.0, 0.92, 0.38)
	elif a.blight == 1:
		acol = Color(0.32, 0.95, 0.46)
	var em_s := 1.05 if (a.spark == 1 or a.blight == 1) else (0.52 if is_smoke else 0.48)
	var mat := element_mat("air3d_%d_%d_%d" % [a.kind, a.spark, a.blight], 5, pcol, acol, em_s, wind_v, null, null, 1)
	for pf: Array in [
		[Vector3(0.0, 0.92, 0.0), Vector3(0.42, 0.26, 0.40)], [Vector3(-0.24, 0.84, -0.15), Vector3(0.32, 0.20, 0.30)],
		[Vector3(0.25, 0.88, -0.12), Vector3(0.30, 0.22, 0.28)], [Vector3(-0.16, 0.86, 0.22), Vector3(0.28, 0.19, 0.30)],
		[Vector3(0.20, 0.82, 0.19), Vector3(0.26, 0.18, 0.27)], [Vector3(0.04, 1.14, -0.04), Vector3(0.32, 0.23, 0.31)],
		[Vector3(-0.10, 1.24, 0.08), Vector3(0.24, 0.20, 0.25)], [Vector3(0.12, 1.34, -0.06), Vector3(0.18, 0.17, 0.18)],
	]:
		spawn_mesh(root, get_sphere(1.0), mat, wpos + (pf[0] as Vector3), Vector3.ZERO, true, pf[1] as Vector3)


func rebuild_tactical_inlays(root: Node3D, frame: EWPresentationFrame) -> void:
	clear_children(root)
	var st := frame.state
	if st == null:
		return

	var is_explicit_move := not frame.reachable_tiles.is_empty()
	var move_tiles: Dictionary = frame.reachable_tiles if is_explicit_move else frame.smart_reachable_tiles
	var m_move := element_mat(
		"tac_move" if is_explicit_move else "tac_move_idle", 6,
		Color(0.14, 0.62, 0.92, 0.84) if is_explicit_move else Color(0.42, 0.68, 0.86, 0.28),
		Color(0.76, 0.96, 1.0) if is_explicit_move else Color(0.84, 0.76, 0.56),
		0.48 if is_explicit_move else 0.14, Vector2.RIGHT, null, null, -1
	)
	for raw_p in move_tiles.keys():
		if raw_p is Vector2i and st.in_bounds(raw_p as Vector2i):
			_add_ground_inlay(root, st, raw_p as Vector2i, m_move, 0.88, 0.036)

	var m_flux := element_mat("tac_flux", 6, Color(0.92, 0.68, 0.16, 0.88), Color(1.0, 0.94, 0.58), 0.62, Vector2.RIGHT, null, null, -1)
	for fp: Vector2i in frame.smart_flux_tiles:
		if st.in_bounds(fp):
			_add_ground_inlay(root, st, fp, m_flux, 0.86, 0.040)

	var m_tgt := element_mat("tac_tgt", 6, Color(0.94, 0.66, 0.14, 0.92), Color(1.0, 0.95, 0.66), 0.72, Vector2.RIGHT, null, null, -1)
	for tp: Vector2i in frame.valid_targets:
		if st.in_bounds(tp):
			_add_ground_inlay(root, st, tp, m_tgt, 0.90, 0.046)

	var m_ow := element_mat("tac_ow", 6, Color(0.96, 0.74, 0.18, 0.92), Color(1.0, 0.96, 0.68), 0.82, Vector2.RIGHT, null, null, -1)
	for raw_op in st.overwatch_traps.keys():
		if raw_op is Vector2i and st.in_bounds(raw_op as Vector2i):
			_add_ground_inlay(root, st, raw_op as Vector2i, m_ow, 0.78, 0.048)

	var m_sp := element_mat("tac_spawn", 6, Color(0.90, 0.14, 0.36, 0.90), Color(1.0, 0.68, 0.80), 0.76, Vector2.RIGHT, null, null, -1)
	var m_sp_ring := element_mat("tac_sp_ring", 8, Color(0.96, 0.18, 0.42, 0.86), Color(1.0, 0.78, 0.86), 1.35, Vector2.RIGHT, null, null, 1)
	for sp: EWState.SpawnTelegraph in st.pending_spawns:
		if st.in_bounds(sp.pos):
			var sp_cell := st.cell_at(sp.pos)
			var is_br := sp_cell.terrain.kind == EWTypes.TerrainKind.BRIDGE
			_add_ground_inlay(root, st, sp.pos, m_sp, 0.86, 0.115 if is_br else 0.048)
			var ty := unit_stand_y(sp_cell) + (0.06 if is_br else 0.0)
			spawn_mesh(root, get_torus(0.28, 0.33), m_sp_ring, coord_to_world(sp.pos, ty + 0.10), Vector3.ZERO, true)
			spawn_mesh(root, get_torus(0.16, 0.19), m_sp_ring, coord_to_world(sp.pos, ty + 0.19), Vector3.ZERO, true)

	var m_int := element_mat("tac_intent", 6, Color(0.86, 0.22, 0.34, 0.30), Color(1.0, 0.80, 0.62), 0.24, Vector2.RIGHT, null, null, -1)
	var m_cancel := element_mat("tac_cancel", 6, Color(0.16, 0.80, 0.44, 0.80), Color(0.78, 1.0, 0.84), 0.62, Vector2.RIGHT, null, null, -1)
	var m_mag := element_mat("tac_mag", 6, Color(0.18, 0.72, 0.96, 0.78), Color(0.82, 0.97, 1.0), 0.60, Vector2.RIGHT, null, null, -1)
	var m_oilp := element_mat("tac_oilp", 6, Color(0.92, 0.48, 0.14, 0.78), Color(1.0, 0.86, 0.48), 0.60, Vector2.RIGHT, null, null, -1)
	var m_arc_red := element_mat("arc_silk_red", 8, Color(0.86, 0.20, 0.32, 0.24), Color(1.0, 0.74, 0.56), 0.36, Vector2.RIGHT, null, null, 2)
	var m_arc_red_hi := element_mat("arc_silk_red_hi", 8, Color(0.94, 0.16, 0.32, 0.94), Color(1.0, 0.88, 0.58), 1.35, Vector2.RIGHT, null, null, 2)
	var m_arc_grn := element_mat("arc_silk_grn", 8, Color(0.14, 0.78, 0.42, 0.84), Color(0.78, 1.0, 0.84), 1.05, Vector2.RIGHT, null, null, 2)
	var m_arc_mag := element_mat("arc_silk_mag", 8, Color(0.14, 0.68, 0.96, 0.78), Color(0.84, 0.98, 1.0), 1.05, Vector2.RIGHT, null, null, 2)
	var m_arc_oil := element_mat("arc_silk_oil", 8, Color(0.90, 0.46, 0.12, 0.78), Color(1.0, 0.86, 0.48), 0.98, Vector2.RIGHT, null, null, 2)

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
		var arc_w := 0.044 if (is_focused or canceled) else 0.013

		for t_raw in tiles:
			if t_raw is Vector2i and st.in_bounds(t_raw as Vector2i):
				var tc := t_raw as Vector2i
				_add_ground_inlay(root, st, tc, use_m, 0.84, 0.048)
				_add_target_rune_ring(root, st, tc, use_arc, 0.34, 0.365, 0.058)

		if st.bodies.has(it.enemy_id) and not tiles.is_empty():
			var eb: EWState.BodyEntity = st.bodies[it.enemy_id]
			var last_t: Vector2i = tiles[tiles.size() - 1]
			if st.in_bounds(eb.pos) and st.in_bounds(last_t) and last_t != eb.pos:
				var p0 := coord_to_world(eb.pos, unit_stand_y(st.cell_at(eb.pos)) + 1.18)
				var p1 := coord_to_world(last_t, unit_stand_y(st.cell_at(last_t)) + 0.10)
				_add_parabolic_arc(root, p0, p1, maxf(p0.y, p1.y) + clampf(1.05 + p0.distance_to(p1) * 0.22, 1.16, 1.96), arc_w, use_arc)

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


func _add_ground_inlay(root: Node3D, st: EWState, c: Vector2i, mat: Material, sz: float, y_off: float) -> void:
	spawn_mesh(root, get_plane(sz), mat, coord_to_world(c, tile_top_y(st.cell_at(c)) + y_off), Vector3.ZERO, true)


func _add_target_rune_ring(root: Node3D, st: EWState, c: Vector2i, mat: Material, ir: float, orad: float, y_off: float) -> void:
	spawn_mesh(root, get_torus(ir, orad), mat, coord_to_world(c, unit_stand_y(st.cell_at(c)) + y_off), Vector3.ZERO, true)


func _add_parabolic_arc(root: Node3D, p0: Vector3, p1: Vector3, apex_y: float, half_w: float, mat: Material) -> void:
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
		pts.append(p0 * (omt * omt) + ctrl * (2.0 * omt * t) + p1 * (t * t))
	for pass_i in range(2):
		for i in range(segs):
			var t0 := float(i) / float(segs)
			var t1 := float(i + 1) / float(segs)
			var a := pts[i]; var b := pts[i + 1]
			var tang := (b - a).normalized()
			var perp := side if pass_i == 0 else tang.cross(side).normalized()
			var w0 := half_w * (0.65 + 0.55 * sin(t0 * PI))
			var w1 := half_w * (0.65 + 0.55 * sin(t1 * PI))
			st.set_normal(tang.cross(perp).normalized())
			st.set_uv(Vector2(t0, 0.0)); st.add_vertex(a - perp * w0)
			st.set_uv(Vector2(t1, 0.0)); st.add_vertex(b - perp * w1)
			st.set_uv(Vector2(t1, 1.0)); st.add_vertex(b + perp * w1)
			st.set_uv(Vector2(t0, 0.0)); st.add_vertex(a - perp * w0)
			st.set_uv(Vector2(t1, 1.0)); st.add_vertex(b + perp * w1)
			st.set_uv(Vector2(t0, 1.0)); st.add_vertex(a + perp * w0)
	spawn_mesh(root, st.commit(), mat, Vector3.ZERO, Vector3.ZERO, true)
	spawn_mesh(root, get_torus(0.16, 0.185), mat, Vector3(p1.x, p1.y - 0.02, p1.z), Vector3.ZERO, true)


func cardstock_mat(
	key: String, base_col: Color, edge_col: Color, rough: float, metal: float,
	albedo_tex: Texture2D = null, normal_tex: Texture2D = null, opts: Dictionary = {}
) -> ShaderMaterial:
	var rough_tex: Texture2D = opts.get("rough_tex", null) as Texture2D
	var full_key := "%s_%d_%d" % [key, albedo_tex.get_instance_id() if albedo_tex != null else 0, rough_tex.get_instance_id() if rough_tex != null else 0]
	if _mat_cache.has(full_key):
		return _mat_cache[full_key] as ShaderMaterial
	var m := make_cardstock_mat(base_col, edge_col, rough, metal, albedo_tex, normal_tex, opts)
	_mat_cache[full_key] = m
	return m


func element_mat(
	key: String, mode_i: int, pcol: Color, acol: Color, em_str: float,
	flow: Vector2 = Vector2.RIGHT, surf_tex: Texture2D = null,
	surf_nrm: Texture2D = null, r_prio: int = 0
) -> ShaderMaterial:
	var full_key := "%s_%d_%d" % [key, surf_tex.get_instance_id() if surf_tex != null else 0, r_prio]
	if _mat_cache.has(full_key):
		return _mat_cache[full_key] as ShaderMaterial
	var m := make_element_mat(mode_i, pcol, acol, em_str, flow, surf_tex, surf_nrm, r_prio)
	_mat_cache[full_key] = m
	return m


func get_beveled_box(sz: Vector3, bevel: float = 0.038) -> ArrayMesh:
	var b := minf(bevel, minf(sz.x, minf(sz.y, sz.z)) * 0.32)
	var k := "bv_%.3f_%.3f_%.3f_%.3f" % [sz.x, sz.y, sz.z, b]
	if _box_cache.has(k):
		return _box_cache[k] as ArrayMesh
	var hx := sz.x * 0.5; var hy := sz.y * 0.5; var hz := sz.z * 0.5
	var ix := hx - b; var iz := hz - b; var sy := hy - b
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var emit_quad := func(a: Vector3, b_pt: Vector3, c_pt: Vector3, d_pt: Vector3) -> void:
		st.set_normal((c_pt - a).cross(b_pt - a).normalized())
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(b_pt)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(c_pt)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(c_pt)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(d_pt)
	var t0 := Vector3(-ix, hy, -iz); var t1 := Vector3(ix, hy, -iz); var t2 := Vector3(ix, hy, iz); var t3 := Vector3(-ix, hy, iz)
	var m0 := Vector3(-hx, sy, -hz); var m1 := Vector3(hx, sy, -hz); var m2 := Vector3(hx, sy, hz); var m3 := Vector3(-hx, sy, hz)
	var l0 := Vector3(-hx, -hy, -hz); var l1 := Vector3(hx, -hy, -hz); var l2 := Vector3(hx, -hy, hz); var l3 := Vector3(-hx, -hy, hz)
	emit_quad.call(t0, t1, t2, t3)
	emit_quad.call(m0, m1, t1, t0); emit_quad.call(m1, m2, t2, t1); emit_quad.call(m2, m3, t3, t2); emit_quad.call(m3, m0, t0, t3)
	emit_quad.call(l0, l1, m1, m0); emit_quad.call(l1, l2, m2, m1); emit_quad.call(l2, l3, m3, m2); emit_quad.call(l3, l0, m0, m3)
	emit_quad.call(l3, l2, l1, l0)
	st.generate_tangents()
	var mesh := st.commit()
	_box_cache[k] = mesh
	return mesh


func get_box(sz: Vector3) -> BoxMesh:
	var k := "%.3f_%.3f_%.3f" % [sz.x, sz.y, sz.z]
	if not _box_cache.has(k):
		var b := BoxMesh.new()
		b.size = sz
		_box_cache[k] = b
	return _box_cache[k] as BoxMesh


func get_plane(sz: float) -> PlaneMesh:
	var k := "p_%.3f" % sz
	if not _box_cache.has(k):
		var p := PlaneMesh.new()
		p.size = Vector2(sz, sz)
		_box_cache[k] = p
	return _box_cache[k] as PlaneMesh


func get_cyl(rad: float, h: float) -> CylinderMesh:
	var k := "c_%.3f_%.3f" % [rad, h]
	if not _box_cache.has(k):
		_box_cache[k] = make_cyl(rad, rad, h, 14)
	return _box_cache[k] as CylinderMesh


func get_prism(sz: Vector3) -> PrismMesh:
	var k := "pr_%.3f_%.3f_%.3f" % [sz.x, sz.y, sz.z]
	if not _box_cache.has(k):
		var p := PrismMesh.new()
		p.size = sz
		_box_cache[k] = p
	return _box_cache[k] as PrismMesh


func get_sphere(rad: float) -> SphereMesh:
	var k := "sp_%.3f" % rad
	if not _box_cache.has(k):
		var s := SphereMesh.new()
		s.radius = rad; s.height = rad * 2.0; s.radial_segments = 14; s.rings = 8
		_box_cache[k] = s
	return _box_cache[k] as SphereMesh


func get_torus(inner_r: float, outer_r: float) -> TorusMesh:
	var k := "tor_%.3f_%.3f" % [inner_r, outer_r]
	if not _box_cache.has(k):
		_box_cache[k] = make_torus(inner_r, outer_r, 24, 10)
	return _box_cache[k] as TorusMesh


func build_outer_periphery(
	root: Node3D, fw: float, fh: float, ambient_temp: int, is_boss: bool, mats: Dictionary, has_gpu: bool
) -> void:
	var arch_m: Material = mats["arch"] as Material
	var terr_m: Material = mats["terrace"] as Material
	var brass_m: Material = mats["brass"] as Material
	var iron_m: Material = mats["iron"] as Material
	for cf: Array in [
		[Vector3(-4.1, -1.55, -2.5), Vector3(3.4, 1.55, 5.2), 0.10],
		[Vector3(-3.8, -1.72, 2.2), Vector3(2.8, 1.25, 4.4), -0.08],
		[Vector3(1.2, -1.58, -4.3), Vector3(6.4, 1.50, 3.0), 0.04],
		[Vector3(fw - 0.5, -1.52, -4.2), Vector3(5.6, 1.62, 3.2), -0.06],
		[Vector3(fw + 4.1, -1.55, -1.2), Vector3(3.4, 1.58, 5.6), -0.10],
		[Vector3(fw + 3.9, -1.68, 4.2), Vector3(3.0, 1.32, 5.4), 0.08],
		[Vector3(fw + 3.6, -1.78, fh + 1.8), Vector3(3.2, 1.12, 3.2), 0.14],
		[Vector3(-3.6, -1.78, fh + 1.2), Vector3(2.8, 1.10, 3.0), -0.14],
	]:
		var cp: Vector3 = cf[0] as Vector3
		var csz: Vector3 = cf[1] as Vector3
		var r := Vector3(0.0, float(cf[2]), 0.0)
		spawn_mesh(root, get_beveled_box(csz, 0.14), terr_m, cp, r)
		spawn_mesh(root, get_beveled_box(Vector3(csz.x * 0.82, 0.24, csz.z * 0.82), 0.06), arch_m, cp + Vector3(0.0, csz.y * 0.5 + 0.08, 0.0), r)

	if ambient_temp == EWTypes.AmbientTemp.ARID:
		_build_periph_arid(root, fw, fh, is_boss, terr_m, brass_m, iron_m, has_gpu)
	elif ambient_temp == EWTypes.AmbientTemp.FROST:
		_build_periph_frost(root, fw, fh, arch_m, terr_m, brass_m, has_gpu)
	else:
		_build_periph_temperate(root, fw, fh, arch_m, terr_m, brass_m, has_gpu)


func _build_periph_temperate(
	root: Node3D, fw: float, fh: float, arch_m: Material, terr_m: Material, brass_m: Material, has_gpu: bool
) -> void:
	var glow_m := make_glow_mat(Color(1.0, 0.92, 0.65), Color(1.0, 0.72, 0.26), 2.4)
	for tp: Vector3 in [
		Vector3(-3.0, -0.58, -1.8), Vector3(fw + 3.0, -0.56, -0.6),
		Vector3(fw + 2.9, -0.82, 5.2), Vector3(-2.7, -0.86, 4.2),
	]:
		spawn_mesh(root, get_beveled_box(Vector3(0.56, 0.16, 0.56), 0.03), terr_m, tp)
		spawn_mesh(root, get_cyl(0.14, 0.62), arch_m, tp + Vector3(0.0, 0.38, 0.0))
		spawn_mesh(root, get_beveled_box(Vector3(0.42, 0.10, 0.42), 0.02), terr_m, tp + Vector3(0.0, 0.72, 0.0))
		spawn_mesh(root, get_box(Vector3(0.24, 0.26, 0.24)), glow_m, tp + Vector3(0.0, 0.90, 0.0))
		spawn_mesh(root, get_beveled_box(Vector3(0.66, 0.14, 0.66), 0.04), terr_m, tp + Vector3(0.0, 1.08, 0.0))
		spawn_mesh(root, get_cyl(0.06, 0.16), brass_m, tp + Vector3(0.0, 1.22, 0.0))
		if has_gpu:
			spawn_omni_light(root, tp + Vector3(0.0, 0.95, 0.0), Color(1.0, 0.76, 0.34), 1.25, 4.8)

	var wd_m := cardstock_mat("wwheel_wd", Color(0.42, 0.26, 0.15), Color(0.22, 0.13, 0.08), 0.74, 0.0)
	var wc := Vector3(-2.15, -0.92, 2.35)
	spawn_mesh(root, get_torus(0.76, 0.88), wd_m, wc, Vector3(0.0, 0.0, PI * 0.5))
	spawn_mesh(root, get_torus(0.72, 0.77), brass_m, wc, Vector3(0.0, 0.0, PI * 0.5))
	for si in range(6):
		var a := float(si) * PI / 6.0
		spawn_mesh(root, get_beveled_box(Vector3(0.10, 1.62, 0.07), 0.01), wd_m, wc, Vector3(a, 0.0, 0.0))
		spawn_mesh(root, get_beveled_box(Vector3(0.32, 0.08, 0.16), 0.01), wd_m, wc + Vector3(0.0, cos(a * 2.0) * 0.82, sin(a * 2.0) * 0.82))

	var lily_m := cardstock_mat("lily_pad", Color(0.22, 0.54, 0.30), Color(0.10, 0.30, 0.16), 0.66, 0.0)
	var blos_m := cardstock_mat("lotus_pk", Color(0.98, 0.76, 0.82), Color(0.78, 0.48, 0.56), 0.72, 0.0)
	for lp: Vector3 in [
		Vector3(-2.2, -1.58, 4.9), Vector3(-1.9, -1.58, 6.4), Vector3(1.8, -1.58, fh + 2.2),
		Vector3(5.6, -1.58, fh + 2.1), Vector3(fw + 2.2, -1.58, 4.6), Vector3(fw + 2.1, -1.58, 6.2),
	]:
		spawn_mesh(root, get_cyl(0.34, 0.04), lily_m, lp)
		spawn_mesh(root, get_cyl(0.22, 0.04), lily_m, lp + Vector3(0.36, 0.0, -0.22))
		spawn_mesh(root, get_prism(Vector3(0.18, 0.14, 0.18)), blos_m, lp + Vector3(0.04, 0.08, 0.02))

	var pine_m := cardstock_mat("outer_pine", Color(0.16, 0.38, 0.22), Color(0.08, 0.22, 0.12), 0.86, 0.0)
	for op: Vector3 in [
		Vector3(-3.8, -0.70, -3.2), Vector3(-4.1, -0.75, 0.2), Vector3(3.4, -0.72, -4.1),
		Vector3(fw + 3.6, -0.68, -2.2), Vector3(fw + 3.8, -0.76, 3.0), Vector3(fw + 3.4, -0.88, 6.8),
	]:
		spawn_mesh(root, get_cyl(0.10, 0.8), wd_m, op + Vector3(0.0, 0.4, 0.0))
		for ti in range(4):
			spawn_mesh(root, make_cyl(0.05 if ti == 3 else 0.16, 0.64 - float(ti) * 0.12, 0.36, 6),
				pine_m, op + Vector3(0.0, 0.88 + float(ti) * 0.34, 0.0), Vector3(0.0, float(ti) * 0.5, 0.0))


func _build_periph_arid(
	root: Node3D, fw: float, fh: float, is_boss: bool, terr_m: Material, brass_m: Material, iron_m: Material, has_gpu: bool
) -> void:
	for gr: Array in [
		[Vector3(-2.35, -1.42, 5.8), Vector3(0.38, 0.52, 0.24), 1.05],
		[Vector3(fw + 2.35, -1.40, 4.8), Vector3(-0.32, -0.65, 0.28), 1.15],
		[Vector3(3.2, -1.45, fh + 2.35), Vector3(0.45, 0.20, -0.18), 0.92],
	]:
		var rad := float(gr[2])
		var g_node := Node3D.new()
		g_node.position = gr[0] as Vector3
		g_node.rotation = gr[1] as Vector3
		spawn_mesh(g_node, get_torus(rad * 0.74, rad), brass_m, Vector3.ZERO)
		spawn_mesh(g_node, get_cyl(rad * 0.24, 0.26), iron_m, Vector3.ZERO)
		for ti in range(10):
			var a := float(ti) * TAU / 10.0
			spawn_mesh(g_node, get_beveled_box(Vector3(0.24, 0.20, 0.24), 0.02), brass_m,
				Vector3(cos(a) * rad * 1.06, 0.0, sin(a) * rad * 1.06), Vector3(0.0, -a, 0.0))
		for si in range(3):
			spawn_mesh(g_node, get_beveled_box(Vector3(rad * 1.7, 0.14, 0.14), 0.02), iron_m, Vector3.ZERO, Vector3(0.0, float(si) * PI / 3.0, 0.0))
		root.add_child(g_node)

	var vent_m := element_mat("forge_vent", 9, Color(1.0, 0.34, 0.05, 0.96), Color(1.0, 0.80, 0.28), 1.55, Vector2.UP)
	for fp: Vector3 in [
		Vector3(-3.4, -0.75, -2.8), Vector3(-3.3, -0.90, 1.4),
		Vector3(fw + 3.4, -0.75, -2.0), Vector3(fw + 3.4, -0.86, 3.2), Vector3(2.4, -0.78, -3.9),
	]:
		spawn_mesh(root, get_beveled_box(Vector3(1.12, 2.8, 1.12), 0.08), terr_m, fp + Vector3(0.0, 1.1, 0.0))
		spawn_mesh(root, get_beveled_box(Vector3(1.24, 0.18, 1.24), 0.03), iron_m, fp + Vector3(0.0, 2.45, 0.0))
		spawn_mesh(root, get_beveled_box(Vector3(0.68, 0.68, 1.16), 0.02), vent_m, fp + Vector3(0.0, 1.55, 0.0))
		spawn_mesh(root, get_beveled_box(Vector3(1.16, 0.68, 0.68), 0.02), vent_m, fp + Vector3(0.0, 1.55, 0.0))
		spawn_mesh(root, get_torus(0.32, 0.42), brass_m, fp + Vector3(0.0, 2.60, 0.0))
		if has_gpu and is_boss:
			spawn_omni_light(root, fp + Vector3(0.0, 2.7, 0.0), Color(1.0, 0.46, 0.14), 1.4, 5.4)


func _build_periph_frost(
	root: Node3D, fw: float, fh: float, arch_m: Material, terr_m: Material, brass_m: Material, has_gpu: bool
) -> void:
	var rune_m := make_glow_mat(Color(0.68, 0.96, 1.0), Color(0.24, 0.86, 1.0), 2.4)
	var crys_m := element_mat("outer_crys", 1, Color(0.10, 0.46, 0.84, 0.88), Color(0.84, 0.98, 1.0), 0.78)
	for rp: Array in [
		[Vector3(-3.3, -0.75, -2.2), 0.25, 2.65], [Vector3(-3.2, -0.92, 2.6), -0.30, 2.20],
		[Vector3(2.0, -0.78, -3.8), 0.12, 2.45], [Vector3(fw + 3.2, -0.75, -1.6), -0.24, 2.75],
		[Vector3(fw + 3.3, -0.88, 3.8), 0.35, 2.30], [Vector3(fw + 2.8, -0.98, fh + 1.4), -0.40, 1.95],
	]:
		var pos: Vector3 = rp[0] as Vector3; var yaw := float(rp[1]); var rh := float(rp[2])
		var yr := Vector3(0.0, yaw, 0.0)
		spawn_mesh(root, get_beveled_box(Vector3(0.68, rh, 0.38), 0.06), terr_m, pos + Vector3(0.0, rh * 0.45, 0.0), yr)
		spawn_mesh(root, get_beveled_box(Vector3(0.74, 0.12, 0.44), 0.02), rune_m, pos + Vector3(0.0, rh * 0.52, 0.0), yr)
		spawn_mesh(root, get_beveled_box(Vector3(0.72, 0.08, 0.42), 0.02), brass_m, pos + Vector3(0.0, rh * 0.72, 0.0), yr)
		spawn_mesh(root, make_cyl(0.03, 0.26, rh * 0.78, 6), crys_m, pos + Vector3(0.45, rh * 0.32, 0.22), Vector3(0.16, yaw, -0.22))
		if has_gpu:
			spawn_omni_light(root, pos + Vector3(0.0, rh * 0.6, 0.0), Color(0.32, 0.84, 1.0), 1.15, 4.6)

	for ap: Array in [[Vector3(-3.8, -0.78, -0.1), 0.28], [Vector3(fw + 3.6, -0.82, 1.2), -0.35]]:
		var n := Node3D.new()
		n.position = ap[0] as Vector3; n.rotation.y = float(ap[1])
		spawn_mesh(n, get_beveled_box(Vector3(0.36, 2.2, 0.36), 0.04), arch_m, Vector3(-0.75, 1.1, 0.0))
		spawn_mesh(n, get_beveled_box(Vector3(0.36, 2.2, 0.36), 0.04), arch_m, Vector3(0.75, 1.1, 0.0))
		spawn_mesh(n, get_beveled_box(Vector3(2.2, 0.28, 0.46), 0.04), arch_m, Vector3(0.0, 2.22, 0.0))
		spawn_mesh(n, get_beveled_box(Vector3(2.4, 0.10, 0.54), 0.02), brass_m, Vector3(0.0, 2.40, 0.0))
		root.add_child(n)
