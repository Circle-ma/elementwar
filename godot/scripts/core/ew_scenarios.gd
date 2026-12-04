class_name EWScenarios
extends RefCounted

## ELEMENT WARS v5 - 4-Stage Expedition Maps (Biomes + Telegraphed Waves) & 6 Signature Emergent Puzzles
## Declaratively built from EWTypes registries. Zero custom scripted triggers.


static func get_scenario_list() -> Array[Dictionary]:
	return [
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


static func has_scenario(scenario_id: String) -> bool:
	for sc in get_scenario_list():
		if String(sc["id"]) == scenario_id:
			return true
	return false


static func build(scenario_id: String) -> EWState:
	match scenario_id:
		"aqueduct_trial": return _build_aqueduct_trial()
		"oil_bridge_ambush": return _build_oil_bridge_ambush()
		"gale_altar": return _build_gale_altar()
		"boss_furnace": return _build_boss_furnace()
		"puzzle_thunder_ice": return _build_puzzle_thunder_ice()
		"puzzle_railgun": return _build_puzzle_railgun()
		"puzzle_east_wind": return _build_puzzle_east_wind()
		"puzzle_miasma_rain": return _build_puzzle_miasma_rain()
		"puzzle_ice_domino": return _build_puzzle_ice_domino()
		"puzzle_flashover": return _build_puzzle_flashover()
	return _build_aqueduct_trial()


# ==============================================================================
# DECLARATIVE FACTORIES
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
	var edef: Dictionary = EWTypes.ENEMIES[arch]
	var e := EWState.BodyEntity.new()
	e.id = id
	e.display_name = edef["display_name"]
	e.short_code = edef["short_code"]
	e.faction = EWTypes.Faction.ENEMY
	e.archetype = arch
	e.pos = pos
	e.hp = hp_override if hp_override > 0 else int(edef["hp"])
	e.max_hp = e.hp
	e.armor = int(edef["armor"])
	e.weight = int(edef["weight"])
	e.move_points = int(edef["move_points"])
	e.base_traits = (edef["traits"] as Dictionary).duplicate()
	e.death_payload = String(edef["death_payload"])
	return e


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


# ==============================================================================
# CAMPAIGN STAGE 1: AQUEDUCT TRIAL (TEMPERATE Biome + Telegraphed Wave Portals)
# ==============================================================================

static func _build_aqueduct_trial() -> EWState:
	var st := EWState.new()
	st.init_empty(8, 8)
	st.scenario_id = "aqueduct_trial"
	st.scenario_title = "戰役 1：蓄水迴廊"
	st.objective_text = "殲滅全波次敵軍（或堅守 5 回合），並保護水晶導管不被摧毀"
	st.hint_text = "提示：速投觸媒 [C] 耗 1 靈能免主行動！先借地形或逆電反噬蓄電獵犬賺取靈能，肉身/推敵堵門更可延遲增援並回饋靈能！"
	st.max_rounds = 5
	st.require_objective_alive = true
	st.sequence_rank = 8
	st.ambient_temp = EWTypes.AmbientTemp.TEMPERATE
	st.wind = EWTypes.Dir.E
	st.flux = 1

	for y in range(2, 6):
		_set_high(st, Vector2i(1, y))
	st.cell_at(Vector2i(1, 3)).terrain.is_water_source = true
	_put_water(st, Vector2i(1, 3))
	_put_water(st, Vector2i(2, 3))
	_put_water(st, Vector2i(2, 4))
	_put_water(st, Vector2i(3, 4))

	_set_pit(st, Vector2i(4, 1))
	_set_pit(st, Vector2i(5, 1))
	_set_wood_bridge(st, Vector2i(4, 2))
	_set_high(st, Vector2i(6, 1), EWTypes.TerrainMaterial.WOOD)
	_set_high(st, Vector2i(6, 2), EWTypes.TerrainMaterial.WOOD)
	_set_high(st, Vector2i(6, 3), EWTypes.TerrainMaterial.WOOD)

	_set_wall(st, Vector2i(3, 2))
	_set_wall(st, Vector2i(5, 5))

	_put_oil(st, Vector2i(5, 2))
	_put_oil(st, Vector2i(5, 3))

	st.add_body(make_prop("CONDUIT", "conduit", Vector2i(2, 6)))
	st.add_body(make_prop("IRON_PILLAR", "pillar_1", Vector2i(4, 4)))
	st.add_body(make_prop("OIL_BARREL", "oil_barrel", Vector2i(4, 5)))

	st.add_body(_make_kael(Vector2i(2, 5), true))
	st.add_body(_make_vela(Vector2i(1, 6), false, true))
	st.add_body(_make_sol(Vector2i(3, 6), false))

	# Clean 3-enemy Turn 1 + Telegraphed Wave 2 (including Bridge Portal!) & Wave 3!
	st.add_body(_make_knight("e_knight", Vector2i(4, 3), 7))
	st.add_body(_make_sniper("e_sniper", Vector2i(6, 3), 4))
	st.add_body(_make_hound("e_hound", Vector2i(3, 3), 5))
	_add_spawn_portal(st, Vector2i(5, 4), "ARSONIST", "w2_arson", 1, 4)
	_add_spawn_portal(st, Vector2i(4, 2), "STORM_HOUND", "w2_hound", 1, 5)
	st.wave_schedule = [
		{
			"round": 2,
			"spawns": [
				{"pos": Vector2i(5, 3), "archetype": "ARSONIST", "id": "w3_arson", "hp": 4},
			]
		}
	]

	EWAI.generate_telegraphs(st)
	st.beat = EWTypes.Beat.PLAYER
	return st


# ==============================================================================
# CAMPAIGN STAGE 2: OIL BRIDGE AMBUSH (ARID Biome: Fuel +1, Fast Melt + Flashover!)
# ==============================================================================

static func _build_oil_bridge_ambush() -> EWState:
	var st := EWState.new()
	st.init_empty(8, 8)
	st.scenario_id = "oil_bridge_ambush"
	st.scenario_title = "戰役 2：煉油斷橋"
	st.objective_text = "殲滅全部波次！善用【燥熱氣候(水蒸成霧·火燃更久)】、炭煙閃爆(力2震飛重甲)與燒橋墜敵"
	st.hint_text = "提示：燥熱氣候會於 Beat 3 將非水源積水蒸發為水霧！[C] 火油瓶(1靈免動)＋熾熱湧可單輪鋪場，對炭煙施熱/雷觸發力2閃爆！"
	st.sequence_rank = 8
	st.ambient_temp = EWTypes.AmbientTemp.ARID
	st.wind = EWTypes.Dir.N
	st.flux = 1

	for x in [1, 3, 4, 6]:
		_set_pit(st, Vector2i(x, 2))
	_set_wood_bridge(st, Vector2i(2, 2))
	_set_wood_bridge(st, Vector2i(5, 2))

	_set_high(st, Vector2i(6, 1), EWTypes.TerrainMaterial.WOOD)
	_set_high(st, Vector2i(5, 1), EWTypes.TerrainMaterial.STONE)
	_set_high(st, Vector2i(2, 1), EWTypes.TerrainMaterial.STONE)
	_set_wall(st, Vector2i(4, 4))

	_put_oil(st, Vector2i(5, 3))
	_put_oil(st, Vector2i(4, 3))
	_put_oil(st, Vector2i(3, 4))
	_put_smoke(st, Vector2i(4, 3), 3)
	_put_smoke(st, Vector2i(5, 3), 3)
	_put_water(st, Vector2i(2, 4))

	st.add_body(make_prop("WATER_TANK", "tank_curl", Vector2i(2, 5)))
	st.add_body(make_prop("IRON_PILLAR", "pillar_n", Vector2i(2, 0)))
	st.add_body(make_prop("OIL_BARREL", "barrel_e", Vector2i(5, 1)))

	st.add_body(_make_kael(Vector2i(1, 5), true))
	st.add_body(_make_vela(Vector2i(3, 6), false, false))
	st.add_body(_make_sol(Vector2i(5, 6), false, true))

	st.add_body(_make_knight("k_bridge", Vector2i(2, 1), 7))
	st.add_body(_make_sniper("sn_deck", Vector2i(6, 1), 4))
	st.add_body(_make_timber_warden("tw_mid", Vector2i(3, 3), 6))
	_add_spawn_portal(st, Vector2i(5, 3), "ARSONIST", "w2_arson", 1, 4)
	st.wave_schedule = [
		{
			"round": 2,
			"spawns": [
				{"pos": Vector2i(2, 2), "archetype": "IRON_KNIGHT", "id": "w3_knight", "hp": 7},
				{"pos": Vector2i(5, 2), "archetype": "ARSONIST", "id": "w3_arson", "hp": 4},
			]
		}
	]

	EWAI.generate_telegraphs(st)
	st.beat = EWTypes.Beat.PLAYER
	return st


# ==============================================================================
# CAMPAIGN STAGE 3: GALE ALTAR (FROST Biome: Eternal Ice + Sequence 7 Free Overwatch!)
# ==============================================================================

static func _build_gale_altar() -> EWState:
	var st := EWState.new()
	st.init_empty(8, 8)
	st.scenario_id = "gale_altar"
	st.scenario_title = "戰役 3：風嘯祭壇"
	st.objective_text = "守護祭壇水晶 5 回合（或殲滅全波守軍）！【凜冬永冰】善用 [T] 延時符與凝脂定身控場！"
	st.hint_text = "提示：凜冬氣候會於 Beat 3 將靜止積水自動凍成永冰！守護 (3,6) 水晶導管，並用 [T] 延時符封鎖空地與裂隙！"
	st.max_rounds = 5
	st.require_objective_alive = true
	st.sequence_rank = 7
	st.ambient_temp = EWTypes.AmbientTemp.FROST
	st.wind = EWTypes.Dir.W
	st.flux = 2

	for y in range(2, 5):
		for x in range(3, 6):
			_set_high(st, Vector2i(x, y))
	_set_high(st, Vector2i(6, 3))
	_set_pit(st, Vector2i(2, 1))
	_set_pit(st, Vector2i(5, 1))
	_set_wall(st, Vector2i(2, 3))
	_set_wall(st, Vector2i(6, 2))

	_put_ice(st, Vector2i(3, 5))
	_put_water(st, Vector2i(4, 5))
	_put_oil(st, Vector2i(4, 3))
	_put_oil(st, Vector2i(5, 3))
	_put_oil(st, Vector2i(5, 5))

	st.add_body(make_prop("CONDUIT", "altar_conduit", Vector2i(3, 6)))
	st.add_body(make_prop("IRON_PILLAR", "pillar_w", Vector2i(3, 2)))
	st.add_body(make_prop("OIL_BARREL", "barrel_altar", Vector2i(4, 2)))

	st.add_body(_make_kael(Vector2i(1, 4), true))
	st.add_body(_make_vela(Vector2i(2, 6), true, false))
	st.add_body(_make_sol(Vector2i(4, 6), true, false))

	st.add_body(_make_gale_priest("gp_1", Vector2i(6, 3), 5))
	st.add_body(_make_timber_warden("tw_1", Vector2i(4, 4), 6))
	st.add_body(_make_knight("ek_1", Vector2i(3, 3), 7))
	_add_spawn_portal(st, Vector2i(5, 4), "STORM_HOUND", "w2_hound", 1, 5)
	st.wave_schedule = [
		{
			"round": 2,
			"spawns": [
				{"pos": Vector2i(6, 4), "archetype": "SNIPER", "id": "w3_sniper", "hp": 4},
				{"pos": Vector2i(3, 4), "archetype": "ARSONIST", "id": "w3_arson", "hp": 4},
			]
		}
	]

	EWAI.generate_telegraphs(st)
	st.beat = EWTypes.Beat.PLAYER
	return st


# ==============================================================================
# CAMPAIGN STAGE 4: BOSS - ABYSSAL MAGNET-FURNACE (ARID + 2-Phase Boss + Waves!)
# ==============================================================================

static func _build_boss_furnace() -> EWState:
	var st := EWState.new()
	st.init_empty(8, 8)
	st.scenario_id = "boss_furnace"
	st.scenario_title = "戰役 4：深淵磁爐守望者"
	st.objective_text = "擊破雙態首領深淵磁爐守望者（HP 16, 甲 2, 霸體）與護衛波次！"
	st.hint_text = "提示：燥熱氣候會蒸發積水成霧並延長烈焰！首領奇數輪【磁吸重錘】、偶數輪【噴油烈焰】；善用 [L] 轉律、[T] 伏擊與肉身堵門！"
	st.sequence_rank = 6
	st.ambient_temp = EWTypes.AmbientTemp.ARID
	st.wind = EWTypes.Dir.N
	st.flux = 2

	for p in [Vector2i(0, 0), Vector2i(7, 0), Vector2i(0, 7), Vector2i(7, 7)]:
		_set_pit(st, p)
	_set_wall(st, Vector2i(3, 1))
	_set_wall(st, Vector2i(4, 1))
	_set_high(st, Vector2i(6, 5))

	for x in range(2, 6):
		_put_water(st, Vector2i(x, 5))
	_put_oil(st, Vector2i(5, 3))
	_put_oil(st, Vector2i(6, 3))

	st.add_body(make_prop("IRON_PILLAR", "pillar_w", Vector2i(1, 3)))
	st.add_body(make_prop("IRON_PILLAR", "pillar_e", Vector2i(6, 4)))
	st.add_body(make_prop("OIL_BARREL", "barrel_b", Vector2i(4, 3)))

	st.add_body(_make_kael(Vector2i(1, 4), true))
	st.add_body(_make_vela(Vector2i(2, 6), true, false))
	st.add_body(_make_sol(Vector2i(4, 6), true, true))

	st.add_body(_make_boss_furnace(Vector2i(5, 4)))
	st.add_body(_make_hound("e_hound1", Vector2i(3, 4), 5))
	st.add_body(_make_gale_priest("e_priest", Vector2i(6, 5), 5))
	_add_spawn_portal(st, Vector2i(6, 2), "ARSONIST", "w2_arson", 1, 4)
	st.wave_schedule = [
		{
			"round": 2,
			"spawns": [
				{"pos": Vector2i(4, 2), "archetype": "TIMBER_WARDEN", "id": "w3_warden", "hp": 6},
				{"pos": Vector2i(7, 4), "archetype": "SNIPER", "id": "w3_sniper", "hp": 4},
			]
		}
	]

	EWAI.generate_telegraphs(st)
	st.beat = EWTypes.Beat.PLAYER
	return st


# ==============================================================================
# 6 SIGNATURE EMERGENT PUZZLES
# ==============================================================================

static func _build_puzzle_thunder_ice() -> EWState:
	var st := EWState.new()
	st.init_empty(8, 8)
	st.scenario_id = "puzzle_thunder_ice"
	st.scenario_title = "試煉 1：封雷碎晶震淵"
	st.objective_text = "演示：積水充雷→結冰封印→索爾往南推擊碎冰，於(3,5)過載暈眩重騎1，同時將(4,5)重騎2向東震入深淵！"
	st.hint_text = "步驟：① 卡爾『弧槍』打(3,3)積水 → ② 維拉『凝霜印』凍(3,3) → ③ 索爾走到(3,2)『近身推擊』(3,3)向南擊碎！"
	st.sequence_rank = 8
	st.wind = EWTypes.Dir.NONE
	st.flux = 1

	_put_water(st, Vector2i(3, 3))
	_set_pit(st, Vector2i(5, 5))

	st.add_body(_make_kael(Vector2i(1, 3)))
	st.add_body(_make_vela(Vector2i(5, 3)))
	st.add_body(_make_sol(Vector2i(3, 1)))

	var k1 := _make_knight("k1", Vector2i(3, 5), 7)
	k1.coating = EWTypes.Coating.WET
	k1.coating_rounds = 2
	var k2 := _make_knight("k2", Vector2i(4, 5), 7)
	st.add_body(k1)
	st.add_body(k2)

	var it1 := EWState.EnemyIntent.new()
	it1.order = 1; it1.enemy_id = "k1"; it1.kind = EWTypes.IntentKind.MELEE_LINE
	it1.dir = EWTypes.Dir.S; it1.damage = 3; it1.force = 1; it1.range_tiles = 1; it1.desc = "重盾斬擊 (↓ 3傷)"
	var it2 := EWState.EnemyIntent.new()
	it2.order = 2; it2.enemy_id = "k2"; it2.kind = EWTypes.IntentKind.MELEE_LINE
	it2.dir = EWTypes.Dir.S; it2.damage = 3; it2.force = 1; it2.range_tiles = 1; it2.desc = "重盾斬擊 (↓ 3傷)"
	st.intents.append(it1)
	st.intents.append(it2)
	st.beat = EWTypes.Beat.PLAYER
	return st


static func _build_puzzle_railgun() -> EWState:
	var st := EWState.new()
	st.init_empty(8, 8)
	st.scenario_id = "puzzle_railgun"
	st.scenario_title = "試煉 2：人形磁軌砲"
	st.objective_text = "演示：利用雙封印物（避雷鐵鎧＋銹雷聖杯），2 行動把卡爾當砲彈磁射砸穿 Boss 並破招！"
	st.hint_text = "步驟：① 維拉『蝕骨酸』打(6,4)首領(剝甲+易碎+聖杯自動磁化!) → ② 卡爾『弧槍』打自己(2,4)觸發磁極相吸！"
	st.sequence_rank = 8
	st.wind = EWTypes.Dir.NONE
	st.flux = 1

	st.add_body(_make_kael(Vector2i(2, 4), true))
	st.add_body(_make_vela(Vector2i(4, 5), true))
	st.add_body(_make_sol(Vector2i(2, 6)))
	st.add_body(_make_boss_furnace(Vector2i(6, 4)))

	var it := EWState.EnemyIntent.new()
	it.order = 1; it.enemy_id = "boss_furnace"; it.kind = EWTypes.IntentKind.BOSS_MAGNET_SLAM
	it.damage = 3; it.force = 1; it.desc = "磁爐吸聚＋3×3重錘 (3傷)"
	st.intents.append(it)
	st.beat = EWTypes.Beat.PLAYER
	return st


static func _build_puzzle_east_wind() -> EWState:
	var st := EWState.new()
	st.init_empty(8, 8)
	st.scenario_id = "puzzle_east_wind"
	st.scenario_title = "試煉 3：借東風燒狙擊手"
	st.objective_text = "演示：只花 1 行動點燃(5,2)油面，讓 Beat 3 世界脈搏借東風在狙擊手 Beat 4 開槍前燒死牠！"
	st.hint_text = "步驟：① 索爾對(5,2)油面放『熾熱湧』 → ② 直接按『結束回合』看 Beat 3 東風蔓延燒殺狙擊手！"
	st.sequence_rank = 8
	st.wind = EWTypes.Dir.E
	st.flux = 1

	_set_high(st, Vector2i(6, 2), EWTypes.TerrainMaterial.WOOD)
	_put_oil(st, Vector2i(5, 2))

	st.add_body(_make_sol(Vector2i(3, 2)))
	var vela := _make_vela(Vector2i(2, 2))
	vela.hp = 2
	st.add_body(vela)
	st.add_body(_make_kael(Vector2i(2, 5)))
	st.add_body(_make_sniper("sniper_1", Vector2i(6, 2), 1))

	var it := EWState.EnemyIntent.new()
	it.order = 1; it.enemy_id = "sniper_1"; it.kind = EWTypes.IntentKind.RANGED_SNIPE
	it.target_pos = Vector2i(2, 2); it.dir = EWTypes.Dir.W; it.damage = 3; it.desc = "致命狙擊維拉 (3傷)"
	st.intents.append(it)
	st.beat = EWTypes.Beat.PLAYER
	return st


static func _build_puzzle_miasma_rain() -> EWState:
	var st := EWState.new()
	st.init_empty(8, 8)
	st.scenario_id = "puzzle_miasma_rain"
	st.scenario_title = "試煉 4：天降瘴雨"
	st.objective_text = "演示：隔牆染毒→煮水成霧→借東風穿過牆垣缺口→次輪凝霜降下毒雨！"
	st.hint_text = "步驟：R1 維拉『蝕骨酸』染(3,3)積水 → 索爾『熾熱湧』煮沸成帶蝕水霧 → 結束回合吹穿缺口 → R2 維拉『凝霜印』降毒雨！"
	st.sequence_rank = 8
	st.wind = EWTypes.Dir.E
	st.flux = 1

	for y in range(1, 7):
		if y == 3:
			_set_pit(st, Vector2i(4, y))
		else:
			_set_wall(st, Vector2i(4, y))
	_put_water(st, Vector2i(3, 3))

	st.add_body(_make_vela(Vector2i(2, 3)))
	st.add_body(_make_sol(Vector2i(2, 4)))
	st.add_body(_make_kael(Vector2i(1, 3)))

	st.add_body(_make_sniper("e_back1", Vector2i(5, 3), 4))
	st.add_body(_make_arsonist("e_back2", Vector2i(6, 3), 4))

	var it := EWState.EnemyIntent.new()
	it.order = 1; it.enemy_id = "e_back1"; it.kind = EWTypes.IntentKind.RANGED_SNIPE
	it.target_pos = Vector2i(2, 3); it.dir = EWTypes.Dir.W; it.damage = 3; it.desc = "穿隙狙擊維拉 (3傷)"
	st.intents.append(it)
	st.beat = EWTypes.Beat.PLAYER
	return st


static func _build_puzzle_ice_domino() -> EWState:
	var st := EWState.new()
	st.init_empty(8, 8)
	st.scenario_id = "puzzle_ice_domino"
	st.scenario_title = "試煉 5：滑冰骨牌借刀殺"
	st.objective_text = "演示：結冰鋪滑道＋推動重騎 1 格改道，讓重騎在 Beat 4 把自己友軍拍上冰面滑進深淵！"
	st.hint_text = "步驟：① 維拉『凝霜印』凍(3,3)成冰面 → ② 索爾走到(5,5)開啟『+1靈能增幅』用『近身推擊』向西推(4,5)騎士 → ③ 按結束回合！"
	st.sequence_rank = 8
	st.wind = EWTypes.Dir.NONE
	st.flux = 1

	_put_water(st, Vector2i(3, 3))
	_set_pit(st, Vector2i(3, 2))
	_set_pit(st, Vector2i(2, 2))
	_set_pit(st, Vector2i(4, 2))

	st.add_body(_make_vela(Vector2i(1, 4)))
	st.add_body(_make_sol(Vector2i(4, 4)))
	st.add_body(_make_kael(Vector2i(5, 6)))

	st.add_body(_make_knight("k_bully", Vector2i(4, 5), 7))
	st.add_body(_make_arsonist("a_victim", Vector2i(3, 4), 4))

	var it1 := EWState.EnemyIntent.new()
	it1.order = 1; it1.enemy_id = "k_bully"; it1.kind = EWTypes.IntentKind.MELEE_LINE
	it1.dir = EWTypes.Dir.N; it1.damage = 3; it1.force = 2; it1.range_tiles = 1; it1.desc = "重盾北擊 (↑ 3傷+力2擊退)"
	var it2 := EWState.EnemyIntent.new()
	it2.order = 2; it2.enemy_id = "a_victim"; it2.kind = EWTypes.IntentKind.FIREBOMB
	it2.rel_offset = Vector2i(-2, 0); it2.damage = 2; it2.desc = "投擲火球 (← 2傷)"
	st.intents.append(it1)
	st.intents.append(it2)
	st.beat = EWTypes.Beat.PLAYER
	return st


static func _build_puzzle_flashover() -> EWState:
	var st := EWState.new()
	st.init_empty(8, 8)
	st.scenario_id = "puzzle_flashover"
	st.scenario_title = "試煉 6：炭煙閃爆墜淵"
	st.objective_text = "演示：對(5,3)揮發炭煙主動施放熱/雷，引爆4格炭煙閃爆將高台上的2甲重騎士炸飛墜淵秒殺！"
	st.hint_text = "步驟：① 索爾對(5,3)炭煙施放『熾熱湧』(或卡爾用『弧槍』引爆) → 閃爆衝擊波將(5,4)重騎士向南炸進深淵！"
	st.sequence_rank = 8
	st.wind = EWTypes.Dir.NONE
	st.flux = 1

	_set_high(st, Vector2i(4, 3))
	_set_high(st, Vector2i(5, 3))
	_set_high(st, Vector2i(5, 4))
	_set_pit(st, Vector2i(5, 5))
	_put_oil(st, Vector2i(4, 3))
	_put_smoke(st, Vector2i(5, 3), 3)
	_put_smoke(st, Vector2i(5, 4), 3)

	st.add_body(_make_sol(Vector2i(3, 3)))
	st.add_body(_make_kael(Vector2i(2, 4)))
	st.add_body(_make_vela(Vector2i(2, 5)))
	var k_sm := _make_knight("k_smoke", Vector2i(5, 4), 7)
	st.add_body(k_sm)

	var it := EWState.EnemyIntent.new()
	it.order = 1; it.enemy_id = "k_smoke"; it.kind = EWTypes.IntentKind.MELEE_LINE
	it.dir = EWTypes.Dir.W; it.damage = 3; it.force = 1; it.range_tiles = 1; it.desc = "重盾威嚇 (← 3傷)"
	st.intents.append(it)
	st.beat = EWTypes.Beat.PLAYER
	return st
