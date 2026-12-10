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
			"stone": Color(0.79, 0.85, 0.91),
			"stone_alt": Color(0.70, 0.78, 0.87),
			"stone_edge": Color(0.42, 0.52, 0.65),
			"wood": Color(0.48, 0.38, 0.30),
			"wood_edge": Color(0.32, 0.24, 0.19),
			"metal": Color(0.44, 0.53, 0.65),
			"metal_edge": Color(0.28, 0.35, 0.46),
			"moss": Color(0.46, 0.70, 0.72),
			"pit": Color(0.14, 0.28, 0.44),
			"gold": Color(0.80, 0.73, 0.52),
			"shadow_tint": Color(0.38, 0.49, 0.68),
		}
	# TEMPERATE (Rich warm tactile limestone + fresh moss sage + champagne brass)
	return {
		"stone": Color(0.80, 0.76, 0.67),
		"stone_alt": Color(0.72, 0.69, 0.60),
		"stone_edge": Color(0.48, 0.45, 0.39),
		"wood": Color(0.56, 0.37, 0.23),
		"wood_edge": Color(0.36, 0.22, 0.13),
		"metal": Color(0.36, 0.43, 0.52),
		"metal_edge": Color(0.22, 0.28, 0.36),
		"moss": Color(0.32, 0.56, 0.34),
		"pit": Color(0.10, 0.28, 0.39),
		"gold": Color(0.82, 0.67, 0.36),
		"shadow_tint": Color(0.36, 0.44, 0.60),
	}


func clear_children(node: Node3D) -> void:
	for ch in node.get_children():
		node.remove_child(ch)
		ch.queue_free()


func rebuild_terrain(root: Node3D, state: EWState) -> void:
	clear_children(root)
	if state == null:
		return
	var pal := biome_palette(state.ambient_temp)
	var shadow_t: Color = pal["shadow_tint"]
	var gold_mat := _cardstock_mat("gold_%d" % state.ambient_temp, pal["gold"], (pal["gold"] as Color).darkened(0.18), shadow_t, 0.28, 0.74)
	var moss_mat := _cardstock_mat("moss_%d" % state.ambient_temp, pal["moss"], (pal["moss"] as Color).darkened(0.22), shadow_t, 0.90, 0.0)
	var daisy_mat := _cardstock_mat("daisy", Color(0.99, 0.98, 0.94), Color(0.92, 0.88, 0.76), shadow_t, 0.85, 0.0)
	var pit_mat := _cardstock_mat("pit_%d" % state.ambient_temp, pal["pit"], (pal["pit"] as Color).darkened(0.25), shadow_t, 0.78, 0.0)

	# Chasm floor plane beneath the entire board
	var chasm := MeshInstance3D.new()
	chasm.mesh = _get_box(Vector3(float(state.width) + 0.36, 0.16, float(state.height) + 0.36))
	chasm.material_override = pit_mat
	chasm.position = Vector3(float(state.width) * 0.5, ELEV_PIT_Y - 0.08, float(state.height) * 0.5)
	chasm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(chasm)

	# Outer chamfered diorama board frame
	var rim_mat := _cardstock_mat("frame_%d" % state.ambient_temp, pal["stone_edge"], (pal["stone_edge"] as Color).darkened(0.25), shadow_t, 0.86, 0.0)
	var frame_box := MeshInstance3D.new()
	frame_box.mesh = _get_box(Vector3(float(state.width) + 0.52, 0.22, float(state.height) + 0.52))
	frame_box.material_override = rim_mat
	frame_box.position = Vector3(float(state.width) * 0.5, ELEV_PIT_Y - 0.18, float(state.height) * 0.5)
	root.add_child(frame_box)

	for y in range(state.height):
		for x in range(state.width):
			var c := Vector2i(x, y)
			var cell := state.cell_at(c)
			var t := cell.terrain
			if t.kind == EWTypes.TerrainKind.PIT:
				continue
			if t.kind == EWTypes.TerrainKind.BRIDGE:
				_build_bridge_tile(root, c, t, pal, shadow_t)
			elif t.kind == EWTypes.TerrainKind.WALL:
				_build_wall_tile(root, c, t, pal, shadow_t, gold_mat)
			else:
				_build_floor_tile(root, c, t, pal, shadow_t, gold_mat, moss_mat, daisy_mat)


func _build_floor_tile(
	root: Node3D, c: Vector2i, t: EWState.TerrainLayer, pal: Dictionary,
	shadow_t: Color, gold_mat: Material, moss_mat: Material, daisy_mat: Material
) -> void:
	var checker := ((c.x + c.y) % 2) == 0
	var base_c: Color = pal["stone"] if checker else pal["stone_alt"]
	var edge_c: Color = pal["stone_edge"]
	var rough := 0.88
	var metal := 0.0
	var key := "fl_st_%d_%d" % [c.x % 2 + c.y % 2, int(t.elevation)]
	if t.material == EWTypes.TerrainMaterial.WOOD:
		base_c = pal["wood"]
		edge_c = pal["wood_edge"]
		key = "fl_wd_%d" % t.burning_fuel
		if t.burning_fuel > 0:
			base_c = base_c.lerp(Color(0.32, 0.16, 0.10), 0.45)
	elif t.material == EWTypes.TerrainMaterial.METAL:
		base_c = pal["metal"]
		edge_c = pal["metal_edge"]
		rough = 0.38
		metal = 0.58
		key = "fl_mt"

	var top_y := ELEV_FLOOR2_Y if t.elevation >= 2 else ELEV_FLOOR1_Y
	var bot_y := ELEV_PIT_Y
	var total_h := top_y - bot_y
	var mat := _cardstock_mat(key + "_" + str(base_c.to_rgba32()), base_c, edge_c, shadow_t, rough, metal)

	# Multi-layered cardstock stack: base plinth + crisp slightly inset upper sheet
	var lower_h := maxf(0.18, total_h - 0.14)
	var m_low := MeshInstance3D.new()
	m_low.mesh = _get_box(Vector3(0.985, lower_h, 0.985))
	m_low.material_override = mat
	m_low.position = Vector3(float(c.x) + 0.5, bot_y + lower_h * 0.5, float(c.y) + 0.5)
	root.add_child(m_low)

	var m_top := MeshInstance3D.new()
	m_top.mesh = _get_box(Vector3(0.96, 0.14, 0.96))
	m_top.material_override = mat
	m_top.position = Vector3(float(c.x) + 0.5, top_y - 0.07, float(c.y) + 0.5)
	root.add_child(m_top)

	# Elevated high-ground gets champagne-gold corner trim accents & mid-step cardboard layer!
	if t.elevation >= 2:
		var mid_step := MeshInstance3D.new()
		mid_step.mesh = _get_box(Vector3(0.975, 0.06, 0.975))
		mid_step.material_override = gold_mat
		mid_step.position = Vector3(float(c.x) + 0.5, top_y - 0.16, float(c.y) + 0.5)
		root.add_child(mid_step)

	# Metal floor conductive brass inlay strips
	if t.material == EWTypes.TerrainMaterial.METAL or t.temp_conductive_rounds > 0:
		var inlay_m := gold_mat if t.temp_conductive_rounds == 0 else _element_mat("law_cond", 6, Color(0.28, 0.90, 1.0, 0.9), Color(1.0, 0.95, 0.55), 1.8)
		var strip := MeshInstance3D.new()
		strip.mesh = _get_box(Vector3(0.76, 0.025, 0.10))
		strip.material_override = inlay_m
		strip.position = Vector3(float(c.x) + 0.5, top_y + 0.008, float(c.y) + 0.5)
		root.add_child(strip)
		var strip2 := MeshInstance3D.new()
		strip2.mesh = _get_box(Vector3(0.10, 0.025, 0.76))
		strip2.material_override = inlay_m
		strip2.position = Vector3(float(c.x) + 0.5, top_y + 0.008, float(c.y) + 0.5)
		root.add_child(strip2)

	# Water source brass-and-aqua valve badge
	if t.is_water_source:
		var valve := MeshInstance3D.new()
		valve.mesh = _get_cyl(0.22, 0.06)
		valve.material_override = gold_mat
		valve.position = Vector3(float(c.x) + 0.5, top_y + 0.03, float(c.y) + 0.5)
		root.add_child(valve)
		var core := MeshInstance3D.new()
		core.mesh = _get_cyl(0.14, 0.075)
		core.material_override = _element_mat("src_water", 0, Color(0.15, 0.76, 0.96, 0.95), Color(0.84, 0.98, 1.0), 1.3)
		core.position = Vector3(float(c.x) + 0.5, top_y + 0.038, float(c.y) + 0.5)
		root.add_child(core)

	# Deterministic delicate papercraft moss tuft & wildflowers on stone tile corners (zero flicker!)
	var h := (c.x * 73 + c.y * 37 + t.elevation * 13) % 13
	if t.material == EWTypes.TerrainMaterial.STONE and h <= 2:
		var corner_x := 0.34 if (h % 2 == 0) else -0.34
		var corner_z := 0.34 if (c.x % 2 == 0) else -0.34
		var tuft := MeshInstance3D.new()
		tuft.mesh = _get_box(Vector3(0.18, 0.045, 0.15))
		tuft.material_override = moss_mat
		tuft.position = Vector3(float(c.x) + 0.5 + corner_x, top_y + 0.022, float(c.y) + 0.5 + corner_z)
		tuft.rotation.y = float(h) * 0.6
		root.add_child(tuft)
		if h == 0:
			var flw := MeshInstance3D.new()
			flw.mesh = _get_cyl(0.045, 0.03)
			flw.material_override = daisy_mat
			flw.position = tuft.position + Vector3(0.02, 0.035, -0.02)
			root.add_child(flw)


func _build_bridge_tile(root: Node3D, c: Vector2i, t: EWState.TerrainLayer, pal: Dictionary, shadow_t: Color) -> void:
	var wc: Color = pal["wood"]
	if t.burning_fuel > 0:
		wc = wc.lerp(Color(0.32, 0.14, 0.08), 0.5)
	elif t.durability <= 1:
		wc = wc.darkened(0.22)
	var mat := _cardstock_mat("bridge_%d_%d" % [t.burning_fuel, t.durability], wc, pal["wood_edge"], shadow_t, 0.82, 0.0)
	var cx := float(c.x) + 0.5
	var cz := float(c.y) + 0.5
	# 5 crisp slotted laser-cut wooden planks spanning the chasm
	for i in range(5):
		var plank := MeshInstance3D.new()
		plank.mesh = _get_box(Vector3(0.15, 0.09, 0.90))
		plank.material_override = mat
		plank.position = Vector3(cx - 0.36 + float(i) * 0.18, ELEV_FLOOR1_Y - 0.045, cz)
		root.add_child(plank)
	# Twin longitudinal side rails + tiny carved rail posts
	for sz in [-0.43, 0.43]:
		var rail := MeshInstance3D.new()
		rail.mesh = _get_box(Vector3(0.96, 0.12, 0.07))
		rail.material_override = mat
		rail.position = Vector3(cx, ELEV_FLOOR1_Y + 0.03, cz + sz)
		root.add_child(rail)


func _build_wall_tile(
	root: Node3D, c: Vector2i, t: EWState.TerrainLayer, pal: Dictionary,
	shadow_t: Color, gold_mat: Material
) -> void:
	var base_c: Color = (pal["stone"] as Color).darkened(0.08)
	var edge_c: Color = (pal["stone_edge"] as Color).darkened(0.12)
	var rough := 0.86
	var metal := 0.0
	if t.material == EWTypes.TerrainMaterial.WOOD:
		base_c = pal["wood"]
		edge_c = pal["wood_edge"]
	elif t.material == EWTypes.TerrainMaterial.METAL:
		base_c = pal["metal"]
		edge_c = pal["metal_edge"]
		rough = 0.34
		metal = 0.62

	var mat := _cardstock_mat("wall_%d_%d" % [t.material, t.burning_fuel], base_c, edge_c, shadow_t, rough, metal)
	var cx := float(c.x) + 0.5
	var cz := float(c.y) + 0.5
	var top_y := ELEV_FLOOR2_Y + WALL_HEIGHT * 0.55
	var h := top_y - ELEV_PIT_Y

	var body := MeshInstance3D.new()
	body.mesh = _get_box(Vector3(0.92, h, 0.92))
	body.material_override = mat
	body.position = Vector3(cx, ELEV_PIT_Y + h * 0.5, cz)
	root.add_child(body)

	var cap := MeshInstance3D.new()
	cap.mesh = _get_box(Vector3(0.98, 0.11, 0.98))
	cap.material_override = gold_mat if t.material == EWTypes.TerrainMaterial.METAL else mat
	cap.position = Vector3(cx, top_y - 0.05, cz)
	root.add_child(cap)

	if t.temp_conductive_rounds > 0:
		var band := MeshInstance3D.new()
		band.mesh = _get_box(Vector3(0.99, 0.10, 0.99))
		band.material_override = _element_mat("wall_cond", 6, Color(0.28, 0.92, 1.0, 0.92), Color(1.0, 0.94, 0.45), 2.1)
		band.position = Vector3(cx, top_y - 0.34, cz)
		root.add_child(band)
	if t.temp_brittle_rounds > 0:
		var b_band := MeshInstance3D.new()
		b_band.mesh = _get_box(Vector3(1.00, 0.09, 1.00))
		b_band.material_override = _element_mat("wall_brit", 6, Color(1.0, 0.42, 0.72, 0.92), Color(1.0, 0.92, 0.96), 2.0)
		b_band.position = Vector3(cx, top_y - 0.52, cz)
		root.add_child(b_band)


func rebuild_surfaces_and_air(surf_root: Node3D, air_root: Node3D, state: EWState) -> void:
	clear_children(surf_root)
	clear_children(air_root)
	if state == null:
		return
	var wind_v := Vector2(EWTypes.dir_vec(state.wind))
	if wind_v.length_squared() < 0.01:
		wind_v = Vector2(0.7, 0.3)
	var blaze_lights := 0

	for y in range(state.height):
		for x in range(state.width):
			var c := Vector2i(x, y)
			var cell := state.cell_at(c)
			var top_y := unit_stand_y(cell)
			var cx := float(x) + 0.5
			var cz := float(y) + 0.5

			if cell.surface != null:
				_build_surface_tile(surf_root, cell.surface, cx, top_y, cz, wind_v, blaze_lights < 6)
				if cell.surface.substance == EWTypes.Substance.OIL and cell.surface.phase == 1:
					blaze_lights += 1
			if cell.air != null:
				_build_air_cloud(air_root, cell.air, cx, top_y, cz)


func _build_surface_tile(
	root: Node3D, s: EWState.SurfaceLayer, cx: float, top_y: float, cz: float,
	wind_v: Vector2, allow_light: bool
) -> void:
	if s.substance == EWTypes.Substance.WATER and s.phase == 0:
		# Contour-stacked layered deep cerulean-turquoise paper water (2 crisp jewel depth plates)
		var m_deep := _element_mat("water_deep", 0, Color(0.05, 0.44, 0.74, 0.94), Color(0.48, 0.88, 0.98), 0.35, wind_v)
		var p1 := MeshInstance3D.new()
		p1.mesh = _get_box(Vector3(0.94, 0.044, 0.94))
		p1.material_override = m_deep
		p1.position = Vector3(cx, top_y + 0.022, cz)
		root.add_child(p1)
		var m_top := _element_mat("water_top", 0, Color(0.12, 0.66, 0.88, 0.88), Color(0.76, 0.96, 1.0), 0.48, wind_v)
		var p2 := MeshInstance3D.new()
		p2.mesh = _get_box(Vector3(0.76, 0.024, 0.76))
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
		var m_oil := _element_mat("oil_surf", 2, Color(0.26, 0.17, 0.12, 0.92), Color(0.70, 0.42, 0.22), 0.25)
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

	# Reachable / Smart Move / Flux Shift / Valid Target tiles
	var move_tiles: Dictionary = frame.reachable_tiles if not frame.reachable_tiles.is_empty() else frame.smart_reachable_tiles
	var m_move := _element_mat("tac_move", 6, Color(0.22, 0.74, 0.98, 0.56), Color(0.68, 0.94, 1.0), 1.25)
	for raw_p in move_tiles.keys():
		if raw_p is Vector2i and st.in_bounds(raw_p as Vector2i):
			_add_ground_inlay(root, st, raw_p as Vector2i, m_move, 0.90, 0.058)

	var m_flux := _element_mat("tac_flux", 6, Color(0.98, 0.78, 0.24, 0.64), Color(1.0, 0.95, 0.56), 1.55)
	for fp: Vector2i in frame.smart_flux_tiles:
		if st.in_bounds(fp):
			_add_ground_inlay(root, st, fp, m_flux, 0.88, 0.062)

	var m_tgt := _element_mat("tac_tgt", 6, Color(0.96, 0.72, 0.24, 0.72), Color(1.0, 0.94, 0.62), 1.75)
	for tp: Vector2i in frame.valid_targets:
		if st.in_bounds(tp):
			_add_ground_inlay(root, st, tp, m_tgt, 0.92, 0.068)

	# Overwatch traps (Sequence 7 glowing golden rune tile)
	var m_ow := _element_mat("tac_ow", 6, Color(0.98, 0.82, 0.26, 0.85), Color(1.0, 0.96, 0.65), 2.1)
	for raw_op in st.overwatch_traps.keys():
		if raw_op is Vector2i and st.in_bounds(raw_op as Vector2i):
			_add_ground_inlay(root, st, raw_op as Vector2i, m_ow, 0.78, 0.074)

	# Spawn Portals (Hollow glowing coral-magenta rift ring + crisp inlaid sigil, no solid candle!)
	var m_sp := _element_mat("tac_spawn", 6, Color(0.92, 0.14, 0.36, 0.90), Color(1.0, 0.62, 0.76), 1.45)
	for sp: EWState.SpawnTelegraph in st.pending_spawns:
		if st.in_bounds(sp.pos):
			_add_ground_inlay(root, st, sp.pos, m_sp, 0.88, 0.074)
			var halo := MeshInstance3D.new()
			var htm := TorusMesh.new()
			htm.inner_radius = 0.28
			htm.outer_radius = 0.34
			htm.rings = 6
			halo.mesh = htm
			halo.material_override = m_sp
			var ty := unit_stand_y(st.cell_at(sp.pos))
			halo.position = coord_to_world(sp.pos, ty + 0.14)
			halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(halo)

	# Enemy Intent telegraph tiles (Coral-magenta vs Cancel-green vs Boss-cyan magnet / orange vent)
	var m_int := _element_mat("tac_intent", 6, Color(0.96, 0.18, 0.40, 0.78), Color(1.0, 0.72, 0.80), 2.0)
	var m_cancel := _element_mat("tac_cancel", 6, Color(0.22, 0.88, 0.48, 0.76), Color(0.75, 1.0, 0.82), 1.8)
	var m_mag := _element_mat("tac_mag", 6, Color(0.26, 0.78, 1.0, 0.76), Color(0.80, 0.96, 1.0), 1.8)
	var m_oilp := _element_mat("tac_oilp", 6, Color(0.96, 0.54, 0.16, 0.74), Color(1.0, 0.86, 0.46), 1.7)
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
		var hc := Color(0.28, 0.92, 1.0, 0.92) if frame.sandbox_edit_mode else Color(1.0, 0.88, 0.44, 0.94)
		var m_hov := _element_mat("tac_hov_%d" % int(frame.sandbox_edit_mode), 6, hc, Color(1.0, 0.98, 0.86), 2.3)
		_add_ground_inlay(root, st, frame.hovered_tile, m_hov, 0.96, 0.092)


func _add_ground_inlay(root: Node3D, st: EWState, c: Vector2i, mat: Material, sz: float, y_off: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = _get_plane(sz)
	m.material_override = mat
	var ty := tile_top_y(st.cell_at(c))
	m.position = coord_to_world(c, ty + y_off)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)


func _cardstock_mat(
	key: String, base_col: Color, edge_col: Color, shadow_tint: Color, rough: float, metal: float
) -> ShaderMaterial:
	if _mat_cache.has(key):
		return _mat_cache[key] as ShaderMaterial
	var m := ShaderMaterial.new()
	m.shader = SHADER_CARDSTOCK
	m.set_shader_parameter("base_color", base_col)
	m.set_shader_parameter("edge_color", edge_col)
	m.set_shader_parameter("shadow_tint", shadow_tint)
	m.set_shader_parameter("roughness_val", rough)
	m.set_shader_parameter("metallic_val", metal)
	_mat_cache[key] = m
	return m


func _element_mat(
	key: String, mode_i: int, pcol: Color, acol: Color, em_str: float, flow: Vector2 = Vector2(1.0, 0.0)
) -> ShaderMaterial:
	if _mat_cache.has(key):
		return _mat_cache[key] as ShaderMaterial
	var m := ShaderMaterial.new()
	m.shader = SHADER_ELEMENT
	m.set_shader_parameter("mode", mode_i)
	m.set_shader_parameter("primary_color", pcol)
	m.set_shader_parameter("accent_color", acol)
	m.set_shader_parameter("emission_strength", em_str)
	m.set_shader_parameter("flow_dir", flow)
	_mat_cache[key] = m
	return m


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
