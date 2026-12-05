class_name EWScenarios
extends RefCounted

## ELEMENT WARS v5 - Data-Driven Built-In Scenario Loader & Declarative Factory Helpers
## All 10 official Expedition stages & Emergent Puzzles are canonical Schema v5 JSON files
## under res://levels/builtin/*.json (zero hardcoded level scripts).

const BUILTIN_DIR: String = "res://levels/builtin"

const SCENARIO_LIST: Array[Dictionary] = [
	{"id": "aqueduct_trial", "title": "戰役 1：蓄水迴廊 (溫帶·守護)", "tag": "遠征·序9"},
	{"id": "oil_bridge_ambush", "title": "戰役 2：煉油斷橋 (燥熱·焚煙)", "tag": "遠征·序8"},
	{"id": "gale_altar", "title": "戰役 3：風嘯祭壇 (凜冬·永冰)", "tag": "遠征·序7"},
	{"id": "boss_furnace", "title": "戰役 4：深淵磁爐 (燥熱·雙態王)", "tag": "遠征·序6"},
	{"id": "puzzle_thunder_ice", "title": "試煉 1：封雷碎晶震淵", "tag": "湧現試煉"},
	{"id": "puzzle_railgun", "title": "試煉 2：人形磁軌砲", "tag": "湧現試煉"},
	{"id": "puzzle_east_wind", "title": "試煉 3：借東風燒狙擊手", "tag": "湧現試煉"},
	{"id": "puzzle_miasma_rain", "title": "試煉 4：天降瘴雨", "tag": "湧現試煉"},
	{"id": "puzzle_ice_domino", "title": "試煉 5：滑冰骨牌借刀殺", "tag": "湧現試煉"},
	{"id": "puzzle_flashover", "title": "試煉 6：炭煙閃爆墜淵", "tag": "湧現試煉"},
]


static func get_scenario_list() -> Array[Dictionary]:
	return SCENARIO_LIST.duplicate(true)


static func has_scenario(scenario_id: String) -> bool:
	for sc in SCENARIO_LIST:
		if String(sc["id"]) == scenario_id:
			return true
	return false


static func get_builtin_path(scenario_id: String) -> String:
	return BUILTIN_DIR.path_join(scenario_id + ".json")


static func build(scenario_id: String) -> EWState:
	var target_id := scenario_id if has_scenario(scenario_id) else "aqueduct_trial"
	var path := get_builtin_path(target_id)
	var loaded := EWSerializer.load_json(path, true)
	assert(bool(loaded.get("valid", false)), "Failed to load built-in scenario %s: %s" % [path, str(loaded.get("errors", []))])
	var st: EWState = loaded["state"]
	st.beat = EWTypes.Beat.PLAYER
	return st


# ==============================================================================
# DECLARATIVE FACTORIES (Shared by EWTutorial & Unit Tests)
# ==============================================================================

static func _make_kael(pos: Vector2i, with_plate: bool = false, spark: int = 0) -> EWState.BodyEntity:
	var relics: Array[String] = []
	if with_plate:
		relics.append("LIGHTNING_PLATE")
	return EWMatter.create_hero_from_def("STORM_FORGER", pos, relics, spark)


static func _make_vela(pos: Vector2i, with_chalice: bool = false, with_greaves: bool = false) -> EWState.BodyEntity:
	var relics: Array[String] = []
	if with_chalice:
		relics.append("GALVANIC_CHALICE")
	if with_greaves:
		relics.append("GLACIER_GREAVES")
	return EWMatter.create_hero_from_def("FROST_ALCHEMIST", pos, relics)


static func _make_sol(pos: Vector2i, with_chime: bool = false, with_wick: bool = false) -> EWState.BodyEntity:
	var relics: Array[String] = []
	if with_chime:
		relics.append("CONTRA_CHIME")
	if with_wick:
		relics.append("CINDER_WICK")
	return EWMatter.create_hero_from_def("PYRO_GALE", pos, relics)


static func make_enemy(arch: String, id: String, pos: Vector2i, hp_override: int = -1) -> EWState.BodyEntity:
	return EWMatter.create_enemy_from_def(arch, id, pos, hp_override)


static func _make_knight(id: String, pos: Vector2i, hp: int = 7) -> EWState.BodyEntity:
	return make_enemy("IRON_KNIGHT", id, pos, hp)


static func _make_arsonist(id: String, pos: Vector2i, hp: int = 4) -> EWState.BodyEntity:
	return make_enemy("ARSONIST", id, pos, hp)


static func _make_sniper(id: String, pos: Vector2i, hp: int = 4) -> EWState.BodyEntity:
	return make_enemy("SNIPER", id, pos, hp)


static func _make_hound(id: String, pos: Vector2i, hp: int = 5) -> EWState.BodyEntity:
	return make_enemy("STORM_HOUND", id, pos, hp)


static func _make_gale_priest(id: String, pos: Vector2i, hp: int = 5) -> EWState.BodyEntity:
	return make_enemy("GALE_PRIEST", id, pos, hp)


static func _make_timber_warden(id: String, pos: Vector2i, hp: int = 6) -> EWState.BodyEntity:
	return make_enemy("TIMBER_WARDEN", id, pos, hp)


static func _make_boss_furnace(pos: Vector2i) -> EWState.BodyEntity:
	return make_enemy("BOSS_FURNACE", "boss_furnace", pos)


static func make_prop(prop_key: String, id: String, pos: Vector2i) -> EWState.BodyEntity:
	return EWMatter.create_prop_from_def(prop_key, id, pos)


static func _put_water(st: EWState, pos: Vector2i, spark: int = 0, blight: int = 0) -> void:
	var s := EWState.SurfaceLayer.new()
	s.substance = EWTypes.Substance.WATER
	s.phase = 0
	s.spark = spark
	s.blight = blight
	st.cell_at(pos).surface = s


static func _put_oil(st: EWState, pos: Vector2i) -> void:
	var s := EWState.SurfaceLayer.new()
	s.substance = EWTypes.Substance.OIL
	s.phase = 0
	st.cell_at(pos).surface = s


static func _put_ice(st: EWState, pos: Vector2i, spark: int = 0) -> void:
	var s := EWState.SurfaceLayer.new()
	s.substance = EWTypes.Substance.WATER
	s.phase = -1
	s.spark = spark
	s.ice_decay_pulses = EWState.get_effective_ice_decay(st)
	st.cell_at(pos).surface = s


static func _add_spawn_portal(st: EWState, pos: Vector2i, arch: String, id: String, rounds_until: int = 1, hp: int = -1) -> void:
	var sp := EWState.SpawnTelegraph.new()
	sp.pos = pos
	sp.archetype = arch
	sp.id = id
	sp.hp_override = hp
	sp.rounds_until = rounds_until
	st.pending_spawns.append(sp)


static func _put_smoke(st: EWState, pos: Vector2i, life: int = 3) -> void:
	var a := EWState.AirLayer.new()
	a.kind = EWTypes.AirKind.SMOKE
	a.lifespan = life
	st.cell_at(pos).air = a


static func _set_wall(st: EWState, pos: Vector2i, mat: int = EWTypes.TerrainMaterial.STONE, dur: int = -1) -> void:
	var t := st.cell_at(pos).terrain
	t.kind = EWTypes.TerrainKind.WALL
	t.elevation = 2
	t.material = mat
	t.durability = dur


static func _set_pit(st: EWState, pos: Vector2i) -> void:
	var t := st.cell_at(pos).terrain
	t.kind = EWTypes.TerrainKind.PIT
	t.elevation = 0


static func _set_high(st: EWState, pos: Vector2i, mat: int = EWTypes.TerrainMaterial.STONE) -> void:
	var t := st.cell_at(pos).terrain
	t.kind = EWTypes.TerrainKind.FLOOR
	t.elevation = 2
	t.material = mat
	if mat == EWTypes.TerrainMaterial.WOOD:
		t.durability = 2


static func _set_wood_bridge(st: EWState, pos: Vector2i) -> void:
	var t := st.cell_at(pos).terrain
	t.kind = EWTypes.TerrainKind.BRIDGE
	t.elevation = 1
	t.material = EWTypes.TerrainMaterial.WOOD
	t.durability = 2
