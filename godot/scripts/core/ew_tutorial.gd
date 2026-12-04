class_name EWTutorial
extends RefCounted

## ELEMENT WARS v4 - Interactive Beginner Tutorial Academy (6 Progressive Lessons)
## 100% pure data + stateless predicate evaluation. Runs on unmodified EWSim.
## Zero UI dependencies so every lesson can be deterministically verified headlessly.

const PROGRESS_PATH: String = "user://ew_tutorial_progress.json"


static func get_lesson_list() -> Array[Dictionary]:
	return [
		{
			"id": "tut_01_basics",
			"index": 1,
			"title": "第 1 課：空間與操作基礎",
			"subtitle": "切英雄 · 移動 · 懸停預演 · 推墜深淵 · 高台上坡與墜撞",
			"est_time": "1 分鐘",
			"tags": ["[1][2] 切換", "[M] 移動", "[E] 推擊", "高台墜撞"],
			"summary": "你已學會切英雄、移動上坡成本、懸停確定性預演，以及推擊墜淵與高台墜撞！",
		},
		{
			"id": "tut_02_beats",
			"index": 2,
			"title": "第 2 課：四拍律動與敵勢劫持",
			"subtitle": "紅線預告 · [P] 脈搏預覽 · 水霧斷狙 · 借刀殺人",
			"est_time": "1 分鐘",
			"tags": ["[P] 脈搏預覽", "水霧斷視線", "借刀殺人", "[Space] 四拍"],
			"summary": "你已掌握四拍核心：Beat 3 世界脈搏永遠早於 Beat 4 敵方行動，善用水霧與推位可讓敵軍自相殘殺！",
		},
		{
			"id": "tut_03_water_spark",
			"index": 3,
			"title": "第 3 課：水冰霜與電容過載",
			"subtitle": "活體冰雕碎爆 · 導電網 0 傷斷蓄力 · 雙雷定向過載震飛",
			"est_time": "1 分鐘",
			"tags": ["活體冰雕", "0傷斷蓄力", "定向過載"],
			"summary": "你已精通水/冰/雷循環：潮濕遇霜結冰雕（可控場或一撞碎爆 +2），雙雷過載爆心暈眩且震飛周圍敵人！",
		},
		{
			"id": "tut_04_oil_wind",
			"index": 4,
			"title": "第 4 課：油煙爆破與拖曳控風",
			"subtitle": "凝脂定身斷衝鋒 · 按住拖曳控風 · [C] 速投觸媒 · 炭煙閃爆",
			"est_time": "1 分鐘",
			"tags": ["按住拖曳選向", "凝脂定身", "[C] 速投", "炭煙閃爆"],
			"summary": "你已學會按住拖曳選向與油煙鏈：覆油遇霜定身斷衝鋒、遇熱爆燃、炭煙遇熱或雷引爆 4 格閃爆震飛！",
		},
		{
			"id": "tut_05_blight_magnet",
			"index": 5,
			"title": "第 5 課：蝕毒破甲、磁軌與封印物",
			"subtitle": "蝕骨酸破甲易碎 · 雙刃封印物協同 · 無視重型磁軌對撞",
			"est_time": "1 分鐘",
			"tags": ["[W] 蝕骨酸", "雙刃封印物", "[W] 磁軌牽引"],
			"summary": "你已見識雙刃封印物的威力：銹雷聖杯打金屬免費充雷，避雷鐵鎧免傷吸收雙磁過載並反賺 +1 靈能！",
		},
		{
			"id": "tut_06_sequences",
			"index": 6,
			"title": "第 6 課：序列進階·轉律、增幅與延時符",
			"subtitle": "[L] 石牆導電 · [Shift] 隔牆增幅瞬爆 · [T] 延時攔截 · [F] 靈步",
			"est_time": "1.5 分鐘",
			"tags": ["[L] 轉律", "[Shift] 增幅", "[T] 延時符", "[F] 靈步"],
			"summary": "恭喜從新手學院畢業！你已掌握序列 9→6 全部法則權能，現在就踏上四關遠征或湧現試煉吧！",
		},
	]


static func get_lesson_meta(lesson_id: String) -> Dictionary:
	for m in get_lesson_list():
		if String(m["id"]) == lesson_id:
			return m
	return get_lesson_list()[0]


static func get_next_lesson_id(lesson_id: String) -> String:
	var list := get_lesson_list()
	for i in range(list.size()):
		if String(list[i]["id"]) == lesson_id and i + 1 < list.size():
			return String(list[i + 1]["id"])
	return ""


# ==============================================================================
# LESSON ARENA BUILDERS (Compact 5x5 / 6x5 Deterministic Arenas)
# ==============================================================================

static func build_lesson_state(lesson_id: String) -> EWState:
	var st: EWState = null
	match lesson_id:
		"tut_01_basics": st = _build_tut_01()
		"tut_02_beats": st = _build_tut_02()
		"tut_03_water_spark": st = _build_tut_03()
		"tut_04_oil_wind": st = _build_tut_04()
		"tut_05_blight_magnet": st = _build_tut_05()
		"tut_06_sequences": st = _build_tut_06()
		_: st = _build_tut_01()
	return st


static func _make_hero_kael(pos: Vector2i, with_plate: bool = false, spark: int = 0) -> EWState.BodyEntity:
	var h := EWState.BodyEntity.new()
	h.id = "hero_kael"
	h.display_name = "卡爾·雷鑄士"
	h.short_code = "雷"
	h.faction = EWTypes.Faction.HERO
	h.archetype = "STORM_FORGER"
	h.pos = pos
	h.hp = 7
	h.max_hp = 7
	h.armor = 2 if with_plate else 1
	h.weight = EWTypes.WeightClass.HEAVY
	h.move_points = 3
	h.spark = spark
	h.base_traits = {"ORGANIC": true, "METALLIC": true, "CONDUCTIVE": true}
	h.skills = ["ARC_LANCE", "RAIL_IMPULSE", "IRON_SPIKE"]
	if with_plate:
		h.relic_ids.append("LIGHTNING_PLATE")
	return h


static func _make_hero_vela(pos: Vector2i, with_chalice: bool = false) -> EWState.BodyEntity:
	var h := EWState.BodyEntity.new()
	h.id = "hero_vela"
	h.display_name = "維拉·霜蝕師"
	h.short_code = "霜"
	h.faction = EWTypes.Faction.HERO
	h.archetype = "FROST_ALCHEMIST"
	h.pos = pos
	h.hp = 5
	h.max_hp = 5
	h.armor = 0
	h.weight = EWTypes.WeightClass.LIGHT
	h.move_points = 4
	h.base_traits = {"ORGANIC": true}
	h.skills = ["RIME_SNAP", "VITRIOL_VIAL", "WATER_FLASK"]
	if with_chalice:
		h.relic_ids.append("GALVANIC_CHALICE")
	return h


static func _make_hero_sol(pos: Vector2i) -> EWState.BodyEntity:
	var h := EWState.BodyEntity.new()
	h.id = "hero_sol"
	h.display_name = "索爾·焚風者"
	h.short_code = "焚"
	h.faction = EWTypes.Faction.HERO
	h.archetype = "PYRO_GALE"
	h.pos = pos
	h.hp = 6
	h.max_hp = 6
	h.armor = 0
	h.weight = EWTypes.WeightClass.LIGHT
	h.move_points = 4
	h.base_traits = {"ORGANIC": true}
	h.skills = ["CINDER_SURGE", "GALE_SHIFT", "OIL_CASK"]
	return h


static func _set_pit(st: EWState, p: Vector2i) -> void:
	var t := st.cell_at(p).terrain
	t.kind = EWTypes.TerrainKind.PIT
	t.elevation = 0


static func _set_wall(st: EWState, p: Vector2i) -> void:
	var t := st.cell_at(p).terrain
	t.kind = EWTypes.TerrainKind.WALL
	t.elevation = 2
	t.material = EWTypes.TerrainMaterial.STONE
	t.durability = -1


static func _set_high(st: EWState, p: Vector2i) -> void:
	var t := st.cell_at(p).terrain
	t.kind = EWTypes.TerrainKind.FLOOR
	t.elevation = 2


static func _put_water(st: EWState, p: Vector2i, spark: int = 0) -> void:
	var s := EWState.SurfaceLayer.new()
	s.substance = EWTypes.Substance.WATER
	s.phase = 0
	s.spark = spark
	st.cell_at(p).surface = s


static func _put_oil(st: EWState, p: Vector2i) -> void:
	var s := EWState.SurfaceLayer.new()
	s.substance = EWTypes.Substance.OIL
	s.phase = 0
	st.cell_at(p).surface = s


static func _put_smoke(st: EWState, p: Vector2i, life: int = 3) -> void:
	var a := EWState.AirLayer.new()
	a.kind = EWTypes.AirKind.SMOKE
	a.lifespan = life
	st.cell_at(p).air = a


static func _add_intent(
	st: EWState, enemy_id: String, order: int, kind: int, dir: int,
	target_pos: Vector2i, dmg: int, force: int, rng: int, desc: String
) -> void:
	var it := EWState.EnemyIntent.new()
	it.enemy_id = enemy_id
	it.order = order
	it.kind = kind
	it.dir = dir
	it.target_pos = target_pos
	it.damage = dmg
	it.force = force
	it.range_tiles = rng
	it.desc = desc
	st.intents.append(it)


# --- Lesson 1: Movement, Hover Preview, Shove Pit Kill, Uphill & Drop Slam ---
static func _build_tut_01() -> EWState:
	var st := EWState.new()
	st.init_empty(5, 5)
	st.scenario_id = "tut_01_basics"
	st.scenario_title = "新手學院 第 1 課：空間與操作基礎"
	st.objective_text = "推落深淵與高台墜撞，擊破全部敵人"
	st.hint_text = "跟著上方金色指引與棋盤聚光燈操作；走錯可隨時按 [Z] 免費悔棋！"
	st.sequence_rank = 9
	st.wind = EWTypes.Dir.NONE
	st.flux = 0

	_set_pit(st, Vector2i(4, 2))
	_set_high(st, Vector2i(1, 1))
	_set_high(st, Vector2i(2, 1))

	st.add_body(_make_hero_kael(Vector2i(0, 2)))
	st.add_body(_make_hero_sol(Vector2i(0, 1)))

	var e_arson := EWScenarios.make_enemy("ARSONIST", "e_arson", Vector2i(3, 2), 4)
	var e_sniper := EWScenarios.make_enemy("SNIPER", "e_sniper", Vector2i(2, 1), 1)
	st.add_body(e_arson)
	st.add_body(e_sniper)

	_add_intent(st, "e_arson", 1, EWTypes.IntentKind.FIREBOMB, EWTypes.Dir.W, Vector2i(2, 2), 1, 0, 1, "蓄勢投擲火彈 (2,2)")
	_add_intent(st, "e_sniper", 2, EWTypes.IntentKind.RANGED_SNIPE, EWTypes.Dir.W, Vector2i(0, 1), 2, 0, 5, "高台鎖定狙擊索爾")
	st.beat = EWTypes.Beat.PLAYER
	return st


# --- Lesson 2: 4-Beat Rhythm, World Pulse [P], Steam Veil LOS Block & Friendly Fire ---
static func _build_tut_02() -> EWState:
	var st := EWState.new()
	st.init_empty(6, 5)
	st.scenario_id = "tut_02_beats"
	st.scenario_title = "新手學院 第 2 課：四拍律動與敵勢劫持"
	st.objective_text = "煮水斷狙、推敵借刀殺人，按 [Space] 見證四拍結算"
	st.hint_text = "Beat 3 世界脈搏早於 Beat 4 敵方出手！按 [P] 可預先看穿脈搏變化。"
	st.sequence_rank = 9
	st.wind = EWTypes.Dir.E
	st.flux = 0

	# Burning bridge under e_bridge collapses in Beat 3 BEFORE Beat 4!
	var br := st.cell_at(Vector2i(5, 4)).terrain
	br.kind = EWTypes.TerrainKind.BRIDGE
	br.elevation = 1
	br.material = EWTypes.TerrainMaterial.WOOD
	br.durability = 1
	br.burning_fuel = 1

	_put_water(st, Vector2i(2, 1))

	st.add_body(_make_hero_sol(Vector2i(1, 1)))
	st.add_body(_make_hero_vela(Vector2i(3, 3)))

	var e_sniper := EWScenarios.make_enemy("SNIPER", "e_sniper", Vector2i(5, 1), 4)
	var e_knight := EWScenarios.make_enemy("IRON_KNIGHT", "e_knight", Vector2i(4, 3), 7)
	var e_arson := EWScenarios.make_enemy("ARSONIST", "e_arson", Vector2i(3, 2), 3)
	var e_bridge := EWScenarios.make_enemy("SNIPER", "e_bridge", Vector2i(5, 4), 4)
	st.add_body(e_sniper)
	st.add_body(e_knight)
	st.add_body(e_arson)
	st.add_body(e_bridge)

	_add_intent(st, "e_sniper", 1, EWTypes.IntentKind.RANGED_SNIPE, EWTypes.Dir.W, Vector2i(1, 1), 2, 0, 5, "直線狙擊索爾 (2傷)")
	_add_intent(st, "e_knight", 2, EWTypes.IntentKind.MELEE_LINE, EWTypes.Dir.W, Vector2i(3, 3), 3, 1, 1, "重斬 (3,3) 格 (3傷+擊退)")
	_add_intent(st, "e_arson", 3, EWTypes.IntentKind.FIREBOMB, EWTypes.Dir.W, Vector2i(2, 2), 1, 0, 1, "投擲火彈 (2,2)")
	_add_intent(st, "e_bridge", 4, EWTypes.IntentKind.RANGED_SNIPE, EWTypes.Dir.W, Vector2i(3, 4), 2, 0, 5, "橋上瞄準 (將先因Beat 3墜淵!)")
	st.beat = EWTypes.Beat.PLAYER
	return st


# --- Lesson 3: Water, Living Ice Sculpture Shatter, 0-dmg Spark Priming & Directional Overload ---
static func _build_tut_03() -> EWState:
	var st := EWState.new()
	st.init_empty(6, 5)
	st.scenario_id = "tut_03_water_spark"
	st.scenario_title = "新手學院 第 3 課：水冰霜與電容過載"
	st.objective_text = "凍碎活體冰雕，並以雙雷定向過載全殲導電水渠敵軍"
	st.hint_text = "雷印首擊 0 傷但能打斷蓄力並蓄能；次擊引爆過載並將外圍敵人震飛 1 格！"
	st.sequence_rank = 9
	st.wind = EWTypes.Dir.NONE
	st.flux = 0

	# Top electrified aqueduct island (locked by PITs + Iron Pillar so enemies stay put for Round 2)
	for p: Vector2i in [
		Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0),
		Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2),
		Vector2i(5, 1),
	]:
		_set_pit(st, p)
	_put_water(st, Vector2i(3, 1))
	_put_water(st, Vector2i(4, 1))
	st.add_body(EWScenarios.make_prop("IRON_PILLAR", "p_pillar", Vector2i(2, 1)))

	# Bottom wet sniper corner with stone backstop wall
	_put_water(st, Vector2i(2, 4))
	_set_wall(st, Vector2i(3, 4))

	st.add_body(_make_hero_kael(Vector2i(1, 1)))
	st.add_body(_make_hero_vela(Vector2i(2, 3)))
	st.add_body(_make_hero_sol(Vector2i(1, 4)))

	var e_hound := EWScenarios.make_enemy("STORM_HOUND", "e_hound", Vector2i(3, 1), 2)
	e_hound.coating = EWTypes.Coating.WET
	e_hound.coating_rounds = 2
	var e_arson := EWScenarios.make_enemy("ARSONIST", "e_arson", Vector2i(4, 1), 4)
	e_arson.coating = EWTypes.Coating.WET
	e_arson.coating_rounds = 2
	var e_sniper := EWScenarios.make_enemy("SNIPER", "e_sniper", Vector2i(2, 4), 3)
	e_sniper.coating = EWTypes.Coating.WET
	e_sniper.coating_rounds = 2
	st.add_body(e_hound)
	st.add_body(e_arson)
	st.add_body(e_sniper)

	_add_intent(st, "e_hound", 1, EWTypes.IntentKind.CHANNEL_ARC, EWTypes.Dir.W, Vector2i(3, 1), 2, 0, 2, "蓄力引爆導電水網 (雷擊可打斷!)")
	_add_intent(st, "e_arson", 2, EWTypes.IntentKind.FIREBOMB, EWTypes.Dir.W, Vector2i(4, 1), 1, 0, 1, "盤踞水渠邊緣")
	_add_intent(st, "e_sniper", 3, EWTypes.IntentKind.RANGED_SNIPE, EWTypes.Dir.W, Vector2i(1, 4), 2, 0, 4, "瞄準索爾 (已潮濕，可凍成冰雕!)")
	st.beat = EWTypes.Beat.PLAYER
	return st


# --- Lesson 4: Oil Wax Root, Drag-to-Aim Wind, Quick Catalyst [C] & Smoke Flashover ---
static func _build_tut_04() -> EWState:
	var st := EWState.new()
	st.init_empty(6, 5)
	st.scenario_id = "tut_04_oil_wind"
	st.scenario_title = "新手學院 第 4 課：油煙爆破與拖曳控風"
	st.objective_text = "定身衝鋒騎士、拖曳吹煙、速投火油並引爆 4 格炭煙閃爆"
	st.hint_text = "方向技能可於目標格「按住滑鼠左鍵拖曳」指定方向，或按右鍵旋轉方向！"
	st.sequence_rank = 9
	st.wind = EWTypes.Dir.W
	st.flux = 0

	_put_oil(st, Vector2i(3, 1))
	_put_smoke(st, Vector2i(1, 3), 3)
	_put_smoke(st, Vector2i(2, 3), 3)
	_set_pit(st, Vector2i(5, 3))

	st.add_body(_make_hero_sol(Vector2i(1, 2)))
	st.add_body(_make_hero_vela(Vector2i(1, 1)))
	st.add_body(_make_hero_kael(Vector2i(1, 4)))

	var e_knight := EWScenarios.make_enemy("IRON_KNIGHT", "e_knight", Vector2i(3, 1), 7)
	e_knight.coating = EWTypes.Coating.OILED
	e_knight.coating_rounds = 2
	var e_arson := EWScenarios.make_enemy("ARSONIST", "e_arson", Vector2i(3, 3), 2)
	var e_sniper := EWScenarios.make_enemy("SNIPER", "e_sniper", Vector2i(4, 3), 4)
	st.add_body(e_knight)
	st.add_body(e_arson)
	st.add_body(e_sniper)

	_add_intent(st, "e_knight", 1, EWTypes.IntentKind.CHARGE, EWTypes.Dir.W, Vector2i(1, 1), 3, 2, 2, "向西重甲衝鋒 (覆油中，遇霜即定身!)")
	_add_intent(st, "e_arson", 2, EWTypes.IntentKind.FIREBOMB, EWTypes.Dir.W, Vector2i(2, 3), 1, 0, 1, "準備縱火")
	_add_intent(st, "e_sniper", 3, EWTypes.IntentKind.RANGED_SNIPE, EWTypes.Dir.W, Vector2i(1, 3), 2, 0, 4, "緊鄰深淵待命")
	st.beat = EWTypes.Beat.PLAYER
	return st


# --- Lesson 5: Blight Armor-Strip, Double-Edged Relics & Magnet Rail Collision ---
static func _build_tut_05() -> EWState:
	var st := EWState.new()
	st.init_empty(6, 5)
	st.scenario_id = "tut_05_blight_magnet"
	st.scenario_title = "新手學院 第 5 課：蝕毒破甲、磁軌與封印物"
	st.objective_text = "運用《銹雷聖杯》與《避雷鐵鎧》聯動，磁軌拉撞斬殺重騎士"
	st.hint_text = "雙刃封印物兼具強力權能與代價；將滑鼠移至英雄可檢視封印物效果！"
	st.sequence_rank = 9
	st.wind = EWTypes.Dir.NONE
	st.flux = 0

	# Kael starts off-row at (1,1) with spark=1 so Vela's Chalice spark won't premature-snap!
	st.add_body(_make_hero_kael(Vector2i(1, 1), true, 1))
	st.add_body(_make_hero_vela(Vector2i(3, 3), true))

	var e_knight := EWScenarios.make_enemy("IRON_KNIGHT", "e_knight", Vector2i(4, 2), 4)
	st.add_body(e_knight)

	_add_intent(st, "e_knight", 1, EWTypes.IntentKind.MELEE_LINE, EWTypes.Dir.W, Vector2i(3, 2), 3, 1, 1, "重甲架勢 (護甲2，普攻難以撼動)")
	st.beat = EWTypes.Beat.PLAYER
	return st


# --- Lesson 6: Sequence 6 Law Rewrite [L], Sequence 8 Empower [Shift], Sequence 7 Overwatch [T] & Flux Shift [F] ---
static func _build_tut_06() -> EWState:
	var st := EWState.new()
	st.init_empty(6, 5)
	st.scenario_id = "tut_06_sequences"
	st.scenario_title = "新手學院 第 6 課：序列進階·轉律、增幅與延時符"
	st.objective_text = "施展序列 6 轉律、序列 8 增幅與序列 7 延時符，化解雙線危機"
	st.hint_text = "序列晉升會逐步解鎖三大權能：序8 [Shift] 增幅、序7 [T] 延時符、序6 [L] 物質轉律！"
	st.sequence_rank = 6
	st.wind = EWTypes.Dir.NONE
	st.flux = 3

	_set_wall(st, Vector2i(2, 1))
	_put_water(st, Vector2i(3, 1))
	_put_water(st, Vector2i(2, 3))
	_put_water(st, Vector2i(3, 3))

	st.add_body(_make_hero_kael(Vector2i(1, 1)))
	st.add_body(_make_hero_vela(Vector2i(1, 3)))

	var e_hound := EWScenarios.make_enemy("STORM_HOUND", "e_hound", Vector2i(3, 1), 2)
	e_hound.coating = EWTypes.Coating.WET
	e_hound.coating_rounds = 2
	var e_knight := EWScenarios.make_enemy("IRON_KNIGHT", "e_knight", Vector2i(3, 3), 4)
	e_knight.coating = EWTypes.Coating.WET
	e_knight.coating_rounds = 2
	st.add_body(e_hound)
	st.add_body(e_knight)

	_add_intent(st, "e_hound", 1, EWTypes.IntentKind.CHANNEL_ARC, EWTypes.Dir.W, Vector2i(3, 1), 2, 0, 2, "隔牆蓄電 (石牆絕緣，需轉律導電!)")
	_add_intent(st, "e_knight", 2, EWTypes.IntentKind.CHARGE, EWTypes.Dir.W, Vector2i(1, 3), 3, 2, 2, "涉水衝鋒 (沿 (2,3) 衝向維拉!)")
	st.beat = EWTypes.Beat.PLAYER
	return st


# ==============================================================================
# DECLARATIVE STEP CURRICULA
# ==============================================================================

static func get_lesson_steps(lesson_id: String) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	match lesson_id:
		"tut_01_basics": steps = _steps_tut_01()
		"tut_02_beats": steps = _steps_tut_02()
		"tut_03_water_spark": steps = _steps_tut_03()
		"tut_04_oil_wind": steps = _steps_tut_04()
		"tut_05_blight_magnet": steps = _steps_tut_05()
		"tut_06_sequences": steps = _steps_tut_06()
	return steps


static func _steps_tut_01() -> Array[Dictionary]:
	return [
		{
			"check_id": "t1_move_kael",
			"instruction": "點 [M] 移動，滑鼠移至 (2,2) 查看可達範圍，再左鍵移動貼近縱火徒！",
			"why": "每位英雄每輪有 1 次移動與 1 次行動；任何操作前都可懸停預演，走錯隨時按 [Z] 免費悔棋。",
			"hint_hero": "hero_kael",
			"hint_action": "MOVE",
			"focus_tiles": [Vector2i(2, 2)],
			"focus_label": "點此移動",
			"arrow_from": Vector2i(0, 2),
			"arrow_to": Vector2i(2, 2),
		},
		{
			"check_id": "t1_pit_kill",
			"instruction": "點 [E] 近身推擊，先懸停在 (3,2) 縱火徒上看看右側「確定性未來預演」，再點擊推他墜入深淵！",
			"why": "本遊戲零隨機！推擊本身 0 傷害，但將敵人推落深淵會直接觸發「墜淵秒殺」。",
			"hint_hero": "hero_kael",
			"hint_action": "SKILL:SHOVE",
			"focus_tiles": [Vector2i(3, 2)],
			"focus_label": "推入深淵！",
			"arrow_from": Vector2i(3, 2),
			"arrow_to": Vector2i(4, 2),
		},
		{
			"check_id": "t1_climb_sol",
			"instruction": "按 [2]（或點左側英雄卡）切換至索爾，再點 [M] 爬上 ▲2 高台 (1,1)！",
			"why": "從高度 1 爬上 ▲2 高台需額外消耗 +1 移動力（共 2 點）；站在高台可獲 +1 射程並俯衝推敵。",
			"hint_hero": "hero_sol",
			"hint_action": "MOVE",
			"focus_tiles": [Vector2i(1, 1)],
			"focus_label": "爬上高台",
			"arrow_from": Vector2i(0, 1),
			"arrow_to": Vector2i(1, 1),
		},
		{
			"check_id": "t1_drop_slam",
			"instruction": "點 [E] 近身推擊，將高台上的 (2,1) 狙擊手推落低地 (3,1) 觸發「高台墜撞」！",
			"why": "從 ▲2 高台被推落高度 1 會受額外高台墜撞傷（撞向高台側面亦會觸發撞牆傷）。",
			"hint_hero": "hero_sol",
			"hint_action": "SKILL:SHOVE",
			"focus_tiles": [Vector2i(2, 1)],
			"focus_label": "推落墜撞！",
			"arrow_from": Vector2i(2, 1),
			"arrow_to": Vector2i(3, 1),
		},
	]


static func _steps_tut_02() -> Array[Dictionary]:
	return [
		{
			"check_id": "t2_pulse_preview",
			"instruction": "先按 [P]（或點頂部「[P] 預覽脈搏」）查看 Beat 3 世界脈搏的風向與燃燒木橋預演！",
			"why": "每回合依序為：Beat 1 敵方紅線預告 → Beat 2 我方行動 → Beat 3 世界脈搏 → Beat 4 敵勢出手！",
			"hint_hero": "hero_sol",
			"hint_action": "PULSE_PREVIEW",
			"focus_tiles": [Vector2i(5, 4)],
			"focus_label": "此橋將於Beat 3先坍塌",
			"arrow_from": Vector2i(-1, -1),
			"arrow_to": Vector2i(-1, -1),
		},
		{
			"check_id": "t2_vapor_block",
			"instruction": "用 [1] 索爾按 [Q] 熾熱湧，點擊 (2,1) 積水煮出水霧，立即切斷狙擊手紅線！",
			"why": "積水遇熱蒸發為水霧（遮蔽遠程視線）；觀察左側意圖欄，#1 狙擊手已變綠顯示「視野受阻」！",
			"hint_hero": "hero_sol",
			"hint_action": "SKILL:CINDER_SURGE",
			"focus_tiles": [Vector2i(2, 1)],
			"focus_label": "煮水成霧！",
			"arrow_from": Vector2i(-1, -1),
			"arrow_to": Vector2i(-1, -1),
		},
		{
			"check_id": "t2_vela_dodge",
			"instruction": "按 [2] 切換維拉，點 [M] 逃離重騎士刀口 (3,3)，移動到 (3,1) 繞到縱火徒背後！",
			"why": "敵方 Beat 1 鎖定的是「座標」而非追蹤目標，走位閃避就能白賺防禦！",
			"hint_hero": "hero_vela",
			"hint_action": "MOVE",
			"focus_tiles": [Vector2i(3, 1)],
			"focus_label": "繞背閃避",
			"arrow_from": Vector2i(3, 3),
			"arrow_to": Vector2i(3, 1),
		},
		{
			"check_id": "t2_friendly_fire",
			"instruction": "維拉按 [E] 近身推擊，將 (3,2) 縱火徒向南推進 (3,3)——送進重騎士刀下「借刀殺人」！",
			"why": "敵人攻擊不分敵我，將輕型敵人推入友軍斬擊點還可賺取 +1 共鳴靈能！",
			"hint_hero": "hero_vela",
			"hint_action": "SKILL:SHOVE",
			"focus_tiles": [Vector2i(3, 2)],
			"focus_label": "推入刀口！",
			"arrow_from": Vector2i(3, 2),
			"arrow_to": Vector2i(3, 3),
		},
		{
			"check_id": "t2_end_turn",
			"instruction": "按 [Space] 結束回合，親眼見證 Beat 3 燒橋先墜敵 → Beat 4 水霧擋狙＆借刀殺人！",
			"why": "因為 Beat 3 早於 Beat 4，右下燃燒木橋會先崩塌讓敵人來不及開槍；水霧順東風飄 1 格仍穩穩擋狙！",
			"hint_hero": "hero_vela",
			"hint_action": "END_TURN",
			"focus_tiles": [],
			"focus_label": "",
			"arrow_from": Vector2i(-1, -1),
			"arrow_to": Vector2i(-1, -1),
		},
	]


static func _steps_tut_03() -> Array[Dictionary]:
	return [
		{
			"check_id": "t3_freeze_sniper",
			"instruction": "切 [2] 維拉按 [Q] 凝霜印，點擊 (2,4) 潮濕狙擊手，將他凍成「活體冰雕」！",
			"why": "WET 潮濕目標遇霜直接凍結 (FROZEN)：不打破可令其跳過本輪；打破則觸發 +2 穿甲碎甲爆發！",
			"hint_hero": "hero_vela",
			"hint_action": "SKILL:RIME_SNAP",
			"focus_tiles": [Vector2i(2, 4)],
			"focus_label": "凍成冰雕！",
			"arrow_from": Vector2i(-1, -1),
			"arrow_to": Vector2i(-1, -1),
		},
		{
			"check_id": "t3_shatter_sniper",
			"instruction": "切 [3] 索爾按 [E] 近身推擊，將 (2,4) 活體冰雕撞向石牆，一擊碎爆秒殺！",
			"why": "活體冰雕附帶 BRITTLE 易碎，受到撞牆或傷害時立刻引爆 +2 穿甲碎甲爆發（並回饋 +1 靈能）！",
			"hint_hero": "hero_sol",
			"hint_action": "SKILL:SHOVE",
			"focus_tiles": [Vector2i(2, 4)],
			"focus_label": "撞牆碎爆！",
			"arrow_from": Vector2i(2, 4),
			"arrow_to": Vector2i(3, 4),
		},
		{
			"check_id": "t3_spark_prime",
			"instruction": "切 [1] 卡爾按 [Q] 弧槍，點擊 (2,1) 鑄鐵柱，透過導電網對水渠蓄能並打斷獵犬蓄力！",
			"why": "單次雷印 0 直傷，但會沿 4 格金屬／積水網傳導、瞬間打斷敵方蓄力並將全網充滿 ⚡雷印 1！",
			"hint_hero": "hero_kael",
			"hint_action": "SKILL:ARC_LANCE",
			"focus_tiles": [Vector2i(2, 1)],
			"focus_label": "導通蓄能！",
			"arrow_from": Vector2i(2, 1),
			"arrow_to": Vector2i(4, 1),
		},
		{
			"check_id": "t3_next_round",
			"instruction": "敵方威脅已全數化解！按 [Space] 結束回合進入第 2 回合準備引爆過載！",
			"why": "水面與敵體上的 ⚡雷印 1 會留存至下輪，等下一發雷擊即可觸發劇烈過載！",
			"hint_hero": "hero_kael",
			"hint_action": "END_TURN",
			"focus_tiles": [],
			"focus_label": "",
			"arrow_from": Vector2i(-1, -1),
			"arrow_to": Vector2i(-1, -1),
		},
		{
			"check_id": "t3_overload_blast",
			"instruction": "卡爾再次按 [Q] 弧槍點擊帶電的 (3,1) 獵犬，觸發「定向過載」斬殺並震飛鄰格縱火徒墜淵！",
			"why": "雙雷過載造成 2 穿甲傷：爆心目標暈眩，外圍目標全數向外震飛 1 格——剛好把縱火徒震入深淵！",
			"hint_hero": "hero_kael",
			"hint_action": "SKILL:ARC_LANCE",
			"focus_tiles": [Vector2i(3, 1)],
			"focus_label": "引爆過載！",
			"arrow_from": Vector2i(3, 1),
			"arrow_to": Vector2i(5, 1),
		},
	]


static func _steps_tut_04() -> Array[Dictionary]:
	return [
		{
			"check_id": "t4_wax_root",
			"instruction": "切 [2] 維拉按 [Q] 凝霜印，點擊 (3,1) 覆油重騎士，將油面凍成凝脂直接定身斷衝鋒！",
			"why": "OILED 覆油遇霜會凝結為黏滯凝脂並觸發 ROOTED 定身，立即取消衝鋒意圖並回饋 +1 靈能！",
			"hint_hero": "hero_vela",
			"hint_action": "SKILL:RIME_SNAP",
			"focus_tiles": [Vector2i(3, 1)],
			"focus_label": "凝脂定身！",
			"arrow_from": Vector2i(-1, -1),
			"arrow_to": Vector2i(-1, -1),
		},
		{
			"check_id": "t4_drag_gale",
			"instruction": "切 [1] 索爾按 [W] 御風推，在 (1,3) 炭煙格「按住左鍵向右 (→) 拖曳並放開」（或右鍵轉 → 再點）！",
			"why": "所有帶箭頭的方向技都支援按住拖曳選向！御風推會把兩格炭煙向東吹 2 格並改寫全場為東風。",
			"hint_hero": "hero_sol",
			"hint_action": "SKILL:GALE_SHIFT",
			"focus_tiles": [Vector2i(1, 3)],
			"focus_label": "按住向右拖曳 →",
			"arrow_from": Vector2i(1, 3),
			"arrow_to": Vector2i(4, 3),
		},
		{
			"check_id": "t4_quick_oil",
			"instruction": "索爾本輪已行動，但剛賺了 1 靈能！按 [C] 火油瓶 [速投]，對 (3,3) 向右 (→) 潑油覆蓋兩名敵人！",
			"why": "已行動英雄仍可消耗 1 靈能額外「速投觸媒瓶」；覆油 (OILED) 敵人遇熱爆燃、被推還會無視重型滑行！",
			"hint_hero": "hero_sol",
			"hint_action": "SKILL:OIL_CASK",
			"focus_tiles": [Vector2i(3, 3)],
			"focus_label": "速投潑油 →",
			"arrow_from": Vector2i(3, 3),
			"arrow_to": Vector2i(4, 3),
		},
		{
			"check_id": "t4_flashover",
			"instruction": "切 [3] 卡爾按 [Q] 弧槍點擊 (3,3) 炭煙，引爆 4 格「炭煙閃爆」斬縱火徒並震飛狙擊手墜淵！",
			"why": "主動的「熱」或「雷」都能引爆連通炭煙：全網 2 穿甲並將爆心以外目標向外震飛 1 格！（水霧則可壓制炭煙）",
			"hint_hero": "hero_kael",
			"hint_action": "SKILL:ARC_LANCE",
			"focus_tiles": [Vector2i(3, 3)],
			"focus_label": "引爆炭煙閃爆！",
			"arrow_from": Vector2i(3, 3),
			"arrow_to": Vector2i(5, 3),
		},
	]


static func _steps_tut_05() -> Array[Dictionary]:
	return [
		{
			"check_id": "t5_vitriol_chalice",
			"instruction": "切 [2] 維拉（配戴《銹雷聖杯》）按 [W] 蝕骨酸，命中 (4,2) 鐵衛重騎士！",
			"why": "蝕骨酸剝甲 -1、賦予易碎並削弱敵人下拍傷害 -1；《銹雷聖杯》更會在侵蝕金屬時免費注入 ⚡雷印 1 磁化！",
			"hint_hero": "hero_vela",
			"hint_action": "SKILL:VITRIOL_VIAL",
			"focus_tiles": [Vector2i(4, 2)],
			"focus_label": "破甲＋聖杯充雷！",
			"arrow_from": Vector2i(-1, -1),
			"arrow_to": Vector2i(-1, -1),
		},
		{
			"check_id": "t5_align_kael",
			"instruction": "切 [1] 卡爾（配戴《避雷鐵鎧》且已帶雷）按 [M]，向下移動 1 格至 (1,2) 與重騎士排成同軸！",
			"why": "磁軌牽引可對 4 格內同軸的「磁化金屬」施力，完全無視重型抗推！",
			"hint_hero": "hero_kael",
			"hint_action": "MOVE",
			"focus_tiles": [Vector2i(1, 2)],
			"focus_label": "對齊磁軌軸線",
			"arrow_from": Vector2i(1, 1),
			"arrow_to": Vector2i(1, 2),
		},
		{
			"check_id": "t5_rail_pull",
			"instruction": "卡爾按 [W] 磁軌牽引（預設拉近 ←），點擊 (4,2) 磁化重騎士，隔空猛撞鐵鎧完成雙爆斬殺！",
			"why": "對撞觸發碎甲爆發 (-2)＋雙磁過載 (-2) 秒殺重騎士；《避雷鐵鎧》靠 2 甲與吸收過載完全無傷並反賺 +1 靈能！",
			"hint_hero": "hero_kael",
			"hint_action": "SKILL:RAIL_IMPULSE",
			"focus_tiles": [Vector2i(4, 2)],
			"focus_label": "磁軌拉撞！",
			"arrow_from": Vector2i(4, 2),
			"arrow_to": Vector2i(1, 2),
		},
	]


static func _steps_tut_06() -> Array[Dictionary]:
	return [
		{
			"check_id": "t6_law_rewrite",
			"instruction": "按 [L] 轉律（預設：導電轉律，不佔主行動！），點擊 (2,1) 絕緣石牆將其臨時轉為導電橋！",
			"why": "序列 6 解鎖 [L] 轉律：每輪 1 次耗 1 靈能改寫法則（導電牆／易碎破壁／血肉鍍金磁吸），零行動消耗！",
			"hint_hero": "hero_kael",
			"hint_action": "REWRITE_LAW",
			"focus_tiles": [Vector2i(2, 1)],
			"focus_label": "轉律：石牆導電",
			"arrow_from": Vector2i(-1, -1),
			"arrow_to": Vector2i(-1, -1),
		},
		{
			"check_id": "t6_empower_arc",
			"instruction": "卡爾按 [Q] 弧槍 → 按 [Shift] 開啟「靈能增幅 (+1靈)」→ 點擊 (2,1) 導電石牆隔牆雙雷瞬爆！",
			"why": "序列 8 解鎖 [Shift] 增幅！增幅弧槍連打目標與後方第 2 格，一招完成「隔牆蓄能 → 當場過載斬殺」並賺回 +1 靈！",
			"hint_hero": "hero_kael",
			"hint_action": "SKILL_EMP:ARC_LANCE",
			"focus_tiles": [Vector2i(2, 1)],
			"focus_label": "開[Shift]增幅隔牆打！",
			"arrow_from": Vector2i(1, 1),
			"arrow_to": Vector2i(3, 1),
		},
		{
			"check_id": "t6_overwatch",
			"instruction": "切 [2] 維拉按 [T] 延時符·霜（序列 7 權能），在重騎士衝鋒必經的 (2,3) 埋設陷阱！",
			"why": "序列 7 解鎖 [T] 延時符：在敵方 Beat 4 踏入或行動時即時觸發元素攔截；衝鋒中的潮濕重騎士踩霜會立刻被凍停！",
			"hint_hero": "hero_vela",
			"hint_action": "OVERWATCH",
			"focus_tiles": [Vector2i(2, 3)],
			"focus_label": "埋設延時霜符",
			"arrow_from": Vector2i(-1, -1),
			"arrow_to": Vector2i(-1, -1),
		},
		{
			"check_id": "t6_flux_shift",
			"instruction": "順便體驗 [F] 靈步：維拉耗最後 1 靈能按 [F]，向南靈巧退開 1 格至 (1,4) 確保萬無一失！",
			"why": "[F] 靈步花費 1 靈能額外微調 1 格，即使該英雄已移動過也能用來脫險或搶位！",
			"hint_hero": "hero_vela",
			"hint_action": "FLUX_SHIFT",
			"focus_tiles": [Vector2i(1, 4)],
			"focus_label": "靈步微調",
			"arrow_from": Vector2i(1, 3),
			"arrow_to": Vector2i(1, 4),
		},
		{
			"check_id": "t6_end_watch",
			"instruction": "按 [Space] 結束回合，見證衝鋒重騎士一頭撞進延時霜符被半途冰封！",
			"why": "隨時可按 [H] 開啟「規則圖鑑」查詢所有物質反應與六封印物——恭喜你已掌握全部核心機制！",
			"hint_hero": "hero_vela",
			"hint_action": "END_TURN",
			"focus_tiles": [Vector2i(2, 3)],
			"focus_label": "等待攔截！",
			"arrow_from": Vector2i(-1, -1),
			"arrow_to": Vector2i(-1, -1),
		},
	]


# ==============================================================================
# STATELESS PROGRESS & STUCK EVALUATOR
# ==============================================================================

static func evaluate_progress(
	lesson_id: String, state: EWState, ui_flags: Dictionary, prev_step: int
) -> Dictionary:
	var steps := get_lesson_steps(lesson_id)
	if steps.is_empty():
		return {"step_idx": 0, "completed": true, "stuck": false, "stuck_hint": ""}

	if state.game_status == "VICTORY":
		return {"step_idx": steps.size(), "completed": true, "stuck": false, "stuck_hint": ""}

	if state.game_status == "DEFEAT":
		return {
			"step_idx": clampi(prev_step, 0, steps.size() - 1),
			"completed": false,
			"stuck": true,
			"stuck_hint": "小隊陣亡了！按 [Z] 悔棋 或點 [↺ 重置本課] 再試一次，完全免費！",
		}

	var idx := clampi(prev_step, 0, steps.size())
	while idx < steps.size():
		var cid: String = String(steps[idx]["check_id"])
		if _check_predicate(cid, state, ui_flags):
			idx += 1
		else:
			break

	if idx >= steps.size():
		return {"step_idx": steps.size(), "completed": true, "stuck": false, "stuck_hint": ""}

	var stuck_info := _check_stuck(steps[idx], state)
	return {
		"step_idx": idx,
		"completed": false,
		"stuck": bool(stuck_info["stuck"]),
		"stuck_hint": String(stuck_info["hint"]),
	}


static func _check_predicate(check_id: String, state: EWState, ui_flags: Dictionary) -> bool:
	var ok := false
	match check_id:
		"t1_move_kael":
			ok = (not state.bodies.has("e_arson")) or (
				state.bodies.has("hero_kael") and state.bodies["hero_kael"].pos == Vector2i(2, 2)
			)
		"t1_pit_kill":
			ok = not state.bodies.has("e_arson")
		"t1_climb_sol":
			ok = (not state.bodies.has("e_sniper")) or (
				state.bodies.has("hero_sol") and state.cell_at(state.bodies["hero_sol"].pos).terrain.elevation >= 2
			)
		"t1_drop_slam":
			ok = not state.bodies.has("e_sniper")
		"t2_pulse_preview":
			ok = bool(ui_flags.get("pulse_previewed", false)) or state.cell_at(Vector2i(2, 1)).air != null
		"t2_vapor_block":
			var c21 := state.cell_at(Vector2i(2, 1))
			ok = state.round >= 2 or (c21.air != null and c21.air.kind == EWTypes.AirKind.VAPOR)
		"t2_vela_dodge":
			ok = state.round >= 2 or (not state.bodies.has("e_arson")) or (
				state.bodies.has("hero_vela") and state.bodies["hero_vela"].pos != Vector2i(3, 3) and
				EWTypes.manhattan(state.bodies["hero_vela"].pos, Vector2i(3, 2)) == 1
			)
		"t2_friendly_fire":
			ok = state.round >= 2 or (not state.bodies.has("e_arson")) or (
				state.bodies.has("e_arson") and state.bodies["e_arson"].pos == Vector2i(3, 3)
			)
		"t2_end_turn":
			ok = state.round >= 2 and (not state.bodies.has("e_arson")) and (not state.bodies.has("e_bridge"))
		"t3_freeze_sniper":
			ok = (not state.bodies.has("e_sniper")) or state.bodies["e_sniper"].frozen
		"t3_shatter_sniper":
			ok = not state.bodies.has("e_sniper")
		"t3_spark_prime":
			ok = state.round >= 2 or (not state.bodies.has("e_hound")) or state.tile_has_active_spark(Vector2i(3, 1))
		"t3_next_round":
			ok = state.round >= 2 or ((not state.bodies.has("e_hound")) and (not state.bodies.has("e_arson")))
		"t3_overload_blast":
			ok = (not state.bodies.has("e_hound")) and (not state.bodies.has("e_arson"))
		"t4_wax_root":
			ok = (not state.bodies.has("e_knight")) or state.bodies["e_knight"].rooted
		"t4_drag_gale":
			var a33 := state.cell_at(Vector2i(3, 3)).air
			var a43 := state.cell_at(Vector2i(4, 3)).air
			var has_smoke := (a33 != null and a33.kind == EWTypes.AirKind.SMOKE) or (a43 != null and a43.kind == EWTypes.AirKind.SMOKE)
			ok = (not state.bodies.has("e_arson")) or (state.wind == EWTypes.Dir.E and has_smoke)
		"t4_quick_oil":
			var s33 := state.cell_at(Vector2i(3, 3)).surface
			var s43 := state.cell_at(Vector2i(4, 3)).surface
			var oiled := (s33 != null and s33.substance == EWTypes.Substance.OIL) or (s43 != null and s43.substance == EWTypes.Substance.OIL)
			ok = (not state.bodies.has("e_arson")) or oiled
		"t4_flashover":
			ok = (not state.bodies.has("e_arson")) and (not state.bodies.has("e_sniper"))
		"t5_vitriol_chalice":
			ok = (not state.bodies.has("e_knight")) or (
				state.bodies["e_knight"].spark == 1 and state.bodies["e_knight"].brittle_rounds > 0
			)
		"t5_align_kael":
			ok = (not state.bodies.has("e_knight")) or (
				state.bodies.has("hero_kael") and state.bodies["hero_kael"].pos.y == 2
			)
		"t5_rail_pull":
			ok = not state.bodies.has("e_knight")
		"t6_law_rewrite":
			ok = (not state.bodies.has("e_hound")) or state.cell_at(Vector2i(2, 1)).terrain.temp_conductive_rounds > 0
		"t6_empower_arc":
			ok = not state.bodies.has("e_hound")
		"t6_overwatch":
			ok = state.round >= 2 or state.overwatch_traps.has(Vector2i(2, 3))
		"t6_flux_shift":
			ok = state.round >= 2 or (state.bodies.has("hero_vela") and state.bodies["hero_vela"].pos != Vector2i(1, 3))
		"t6_end_watch":
			ok = state.round >= 2 and state.bodies.has("hero_vela") and state.bodies["hero_vela"].hp == state.bodies["hero_vela"].max_hp
	return ok


static func _check_stuck(step: Dictionary, state: EWState) -> Dictionary:
	var hid: String = String(step.get("hint_hero", ""))
	var act: String = String(step.get("hint_action", ""))
	if hid == "" or not state.bodies.has(hid):
		return {"stuck": false, "hint": ""}
	var h: EWState.BodyEntity = state.bodies[hid]
	var hint := ""

	if act == "MOVE" and h.moved_this_turn:
		hint = "💡 這位英雄本輪移動已用完！按 [Z] 悔棋 或點 [↺ 重置本課] 再試一次！"
	elif act == "FLUX_SHIFT" and state.flux < 1:
		hint = "💡 靈能不足以施放靈步！按 [Z] 悔棋 或點 [↺ 重置本課] 再試一次！"
	elif act == "REWRITE_LAW" and (state.law_rewrite_used or state.flux < 1):
		hint = "💡 本輪轉律或靈能已用完！按 [Z] 悔棋 或點 [↺ 重置本課] 再試一次！"
	elif act == "OVERWATCH" and (h.acted_this_turn or state.flux < 1):
		hint = "💡 行動或靈能不足以埋設延時符！按 [Z] 悔棋 或點 [↺ 重置本課] 再試一次！"
	elif act.begins_with("SKILL_EMP:") and (h.acted_this_turn or state.flux < 1):
		hint = "💡 行動或靈能已耗盡！按 [Z] 悔棋 回到上一步（記得先開 [Shift] 增幅）！"
	elif act.begins_with("SKILL:"):
		var sid := act.substr(6)
		var is_cat: bool = EWTypes.SKILLS.has(sid) and bool(EWTypes.SKILLS[sid]["is_catalyst"])
		if is_cat:
			if h.catalysts_left <= 0 or (h.acted_this_turn and state.flux < 1):
				hint = "💡 觸媒瓶或速投靈能不足！按 [Z] 悔棋 或點 [↺ 重置本課] 再試一次！"
		elif h.acted_this_turn:
			hint = "💡 這位英雄本輪行動已用完！按 [Z] 悔棋 回到上一步再試！"
	return {"stuck": hint != "", "hint": hint}


# ==============================================================================
# LOCAL PROGRESS PERSISTENCE (Safe Fallback in Headless/Sandboxed Mode)
# ==============================================================================

static func load_completed_lessons() -> Dictionary:
	if DisplayServer.get_name() == "headless" or not FileAccess.file_exists(PROGRESS_PATH):
		return {}
	var txt := FileAccess.get_file_as_string(PROGRESS_PATH)
	if txt == "":
		return {}
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


static func save_completed_lessons(done: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var f := FileAccess.open(PROGRESS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(done))
		f.close()
