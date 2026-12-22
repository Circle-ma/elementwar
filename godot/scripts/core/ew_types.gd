class_name EWTypes
extends RefCounted

## ELEMENT WARS v5 - Declarative Types, Enums, Registries (Relics, Props, Skills, Enemies)
## Zero UI dependencies. Single source of truth for static definitions.

enum Dir {
	NONE = -1,
	N = 0,
	E = 1,
	S = 2,
	W = 3,
}

enum TerrainKind {
	PIT,
	FLOOR,
	BRIDGE,
	WALL,
}

enum TerrainMaterial {
	STONE,
	WOOD,
	METAL,
}

enum Substance {
	WATER,
	OIL,
}

enum AirKind {
	VAPOR,
	SMOKE,
}

enum Faction {
	HERO,
	ENEMY,
	PROP,
}

enum WeightClass {
	LIGHT,
	HEAVY,
	ANCHORED,
}

enum AmbientTemp {
	TEMPERATE,
	FROST,
	ARID,
}

enum Beat {
	TELEGRAPH,
	PLAYER,
	PULSE,
	ENEMY_EXEC,
}

enum ImpulseMedium {
	STRIKE,
	GUST,
	MAGNET,
}

enum Coating {
	NONE = 0,
	WET = 1,
	OILED = 2,
}

enum Verb {
	HEAT = 0,
	FROST = 1,
	SPARK = 2,
	BLIGHT = 3,
}

enum LawKind {
	CONDUCTIVE = 0,
	BRITTLE = 1,
	METALLIC = 2,
}

enum IntentKind {
	MELEE_LINE,
	CHARGE,
	RANGED_SNIPE,
	FIREBOMB,
	CHANNEL_ARC,
	BOSS_MAGNET_SLAM,
	WIND_SHIFT,
	BUILD_WALL,
	BOSS_VENT_ERUPTION,
}

const DIR_VECS: Dictionary = {
	Dir.N: Vector2i(0, -1),
	Dir.E: Vector2i(1, 0),
	Dir.S: Vector2i(0, 1),
	Dir.W: Vector2i(-1, 0),
}

const DIR_NAMES: Dictionary = {
	Dir.NONE: "無風",
	Dir.N: "北風 ↑",
	Dir.E: "東風 →",
	Dir.S: "南風 ↓",
	Dir.W: "西風 ←",
}

const DIR_ARROWS: Dictionary = {
	Dir.NONE: "◎",
	Dir.N: "↑",
	Dir.E: "→",
	Dir.S: "↓",
	Dir.W: "←",
}

const VERB_NAMES: Dictionary = {
	Verb.HEAT: "熱",
	Verb.FROST: "霜",
	Verb.SPARK: "雷",
	Verb.BLIGHT: "蝕",
}

const LAW_NAMES: Dictionary = {
	LawKind.CONDUCTIVE: "導電轉律 (牆/地臨時導電)",
	LawKind.BRITTLE: "易碎轉律 (結構/敵體賦予易碎)",
	LawKind.METALLIC: "鍍金轉律 (血肉臨時金屬化)",
}

const HERO_OVERWATCH_VERB: Dictionary = {
	"STORM_FORGER": Verb.SPARK,
	"FROST_ALCHEMIST": Verb.FROST,
	"PYRO_GALE": Verb.HEAT,
}

const BIOME_NAMES: Dictionary = {
	AmbientTemp.TEMPERATE: "溫帶",
	AmbientTemp.FROST: "凜冬·永冰",
	AmbientTemp.ARID: "燥熱·助燃",
}

const BIOME_HINTS: Dictionary = {
	AmbientTemp.TEMPERATE: "溫帶氣候：標準循環（冰維持 3 脈衝、烈焰燃料 2）",
	AmbientTemp.FROST: "凜冬氣候：冰面永不融化、烈焰燃料 -1，且每輪 Beat 3 靜止積水自然結冰！",
	AmbientTemp.ARID: "燥熱氣候：烈焰燃料 +1、冰僅維持 1 脈衝，且每輪 Beat 3 非水源積水蒸發為水霧！",
}

const MAX_ARMOR: int = 3
const MAX_SPARK: int = 1
const MAX_BLIGHT: int = 2
const CONDUCTIVE_RANGE: int = 4
const FLASHOVER_RANGE: int = 4
const MAX_CASCADE_DEPTH: int = 16
const MAX_QUEUE_OPS: int = 64

## Canonical 6-axis reaction mapping (shared by EWSimCtx Resonance Flux & EWBot telemetry)
const REACTION_TO_FAMILY: Dictionary = {
	"OVERLOAD": "OVERLOAD",
	"CONDENSE_SPARK": "OVERLOAD",
	"SHARD_UNSEAL_SPARK": "OVERLOAD",
	"MAGNET_SNAP": "KINETIC_SLIDE",
	"DROP_SLAM": "KINETIC_SLIDE",
	"BRITTLE_BURST": "KINETIC_SLIDE",
	"PIT_KILL": "KINETIC_SLIDE",
	"FLASHOVER": "FLASHOVER_FIRE",
	"OIL_FLARE": "FLASHOVER_FIRE",
	"WIND_FIRE_KILL": "FLASHOVER_FIRE",
	"FREEZE": "FROST_WAX",
	"WAX_ROOT": "FROST_WAX",
	"THERMAL_SHOCK": "FROST_WAX",
	"CONDENSE_BLIGHT": "BLIGHT_CORRODE",
	"CORRODE_BREAK": "BLIGHT_CORRODE",
	"BLIGHT_WEAKEN": "BLIGHT_CORRODE",
	"BLIGHT_OVERDOSE": "BLIGHT_CORRODE",
	"FRIENDLY_FIRE": "HIJACK_CONTROL",
	"OVERWATCH_HIT": "HIJACK_CONTROL",
	"SPAWN_BLOCK": "HIJACK_CONTROL",
	"CHANNEL_BREAK": "HIJACK_CONTROL",
}

const RELICS: Dictionary = {
	"LIGHTNING_PLATE": {
		"name": "《0-41 避雷鐵鎧》",
		"short": "避雷鐵鎧",
		"blessing": "護甲+1、重型；吸收雷過載免傷免暈並+1靈能",
		"curse": "移動-1；恆為金屬導電，易受磁力拉扯",
		"desc": "護甲+1、重型；吸收雷過載免傷免暈並+1靈能；代價：移動-1且恆為金屬導電",
		"add_traits": ["METALLIC", "CONDUCTIVE"],
		"armor_bonus": 1,
		"move_delta": -1,
		"weight_override": WeightClass.HEAVY,
		"immunities": [],
		"immunities_require_not_burning": false,
		"extra_push_taken": 0,
		"force_coating": Coating.NONE,
		"hooks": ["ABSORB_OVERLOAD_TO_FLUX"],
	},
	"RESIN_MANTLE": {
		"name": "《1-19 凝脂斗篷》",
		"short": "凝脂斗篷",
		"blessing": "免疫雷、蝕與潮濕",
		"curse": "恆為可燃，受熱立刻燃燒且護佑失效",
		"desc": "免疫雷/蝕/潮濕；代價：恆為可燃，受熱即燃燒且護佑失效",
		"add_traits": ["FLAMMABLE"],
		"armor_bonus": 0,
		"move_delta": 0,
		"weight_override": -1,
		"immunities": ["SPARK", "BLIGHT", "WET"],
		"immunities_require_not_burning": true,
		"extra_push_taken": 0,
		"force_coating": Coating.NONE,
		"hooks": [],
	},
	"GLACIER_GREAVES": {
		"name": "《2-07 晶霜之靴》",
		"short": "晶霜之靴",
		"blessing": "移動+1、免疫滑面；離水身後結冰",
		"curse": "受撞擊或墜撞視為易碎（+2穿甲傷）",
		"desc": "移動+1、免疫滑面、踩水身後免費結冰；代價：受撞擊或墜落視為易碎(+2穿甲傷)",
		"add_traits": [],
		"armor_bonus": 0,
		"move_delta": 1,
		"weight_override": -1,
		"immunities": ["SLIP"],
		"immunities_require_not_burning": false,
		"extra_push_taken": 0,
		"force_coating": Coating.NONE,
		"hooks": ["FREEZE_VACATED_WATER", "COLLISION_BRITTLE"],
	},
	"GALVANIC_CHALICE": {
		"name": "《1-88 銹雷聖杯》",
		"short": "銹雷聖杯",
		"blessing": "對金屬施蝕或推擊：剝甲並充雷印1",
		"curse": "脈衝末若處於潮濕，自蝕 1 穿甲傷",
		"desc": "對金屬施蝕或推擊時免費注入雷印1(推擊再剝1甲)；代價：脈衝末潮濕自蝕1傷",
		"add_traits": [],
		"armor_bonus": 0,
		"move_delta": 0,
		"weight_override": -1,
		"immunities": [],
		"immunities_require_not_burning": false,
		"extra_push_taken": 0,
		"force_coating": Coating.NONE,
		"hooks": ["GALVANIC_CORROSION", "WET_SELF_CORRODE"],
	},
	"CONTRA_CHIME": {
		"name": "《2-54 逆風風鈴》",
		"short": "逆風風鈴",
		"blessing": "每輪免費反轉戰場風向",
		"curse": "強制輕型，承受一切推撞與震飛距離+1",
		"desc": "每輪免費反轉戰場風向；代價：強制輕型且受力位移+1",
		"add_traits": [],
		"armor_bonus": 0,
		"move_delta": 0,
		"weight_override": WeightClass.LIGHT,
		"immunities": [],
		"immunities_require_not_burning": false,
		"extra_push_taken": 1,
		"force_coating": Coating.NONE,
		"hooks": ["FREE_FLIP_WIND"],
	},
	"CINDER_WICK": {
		"name": "《0-73 煤油燈心》",
		"short": "煤油燈心",
		"blessing": "免疫閃爆與燃燒；施熱時鄰格生煙",
		"curse": "恆處覆油：被推滑行+1格、遇霜定身",
		"desc": "免疫閃爆與燃燒傷；施放熱額外擴散炭煙；代價：恆處覆油狀態(被推額外滑1格/遇霜定身)",
		"add_traits": ["FLAMMABLE"],
		"armor_bonus": 0,
		"move_delta": 0,
		"weight_override": -1,
		"immunities": ["FLASHOVER", "BURN"],
		"immunities_require_not_burning": false,
		"extra_push_taken": 0,
		"force_coating": Coating.OILED,
		"hooks": ["HEAT_EMITS_SMOKE"],
	},
}

const HEROES: Dictionary = {
	"STORM_FORGER": {
		"id": "hero_kael",
		"visual_key": "hero.storm_forger",
		"display_name": "卡爾·雷鑄士",
		"short_code": "雷",
		"hp": 7,
		"armor": 1,
		"weight": WeightClass.HEAVY,
		"move_points": 3,
		"traits": {"ORGANIC": true, "METALLIC": true, "CONDUCTIVE": true},
		"skills": ["ARC_LANCE", "RAIL_IMPULSE", "IRON_SPIKE"],
	},
	"FROST_ALCHEMIST": {
		"id": "hero_vela",
		"visual_key": "hero.frost_alchemist",
		"display_name": "維拉·霜蝕師",
		"short_code": "霜",
		"hp": 5,
		"armor": 0,
		"weight": WeightClass.LIGHT,
		"move_points": 4,
		"traits": {"ORGANIC": true},
		"skills": ["RIME_SNAP", "VITRIOL_VIAL", "WATER_FLASK"],
	},
	"PYRO_GALE": {
		"id": "hero_sol",
		"visual_key": "hero.pyro_gale",
		"display_name": "索爾·焚風者",
		"short_code": "焚",
		"hp": 6,
		"armor": 0,
		"weight": WeightClass.LIGHT,
		"move_points": 4,
		"traits": {"ORGANIC": true},
		"skills": ["CINDER_SURGE", "GALE_SHIFT", "OIL_CASK"],
	},
}

const PROPS: Dictionary = {
	"CONDUIT": {
		"visual_key": "prop.conduit",
		"display_name": "水晶導管",
		"short_code": "晶",
		"hp": 6,
		"armor": 1,
		"weight": WeightClass.ANCHORED,
		"traits": {},
		"shatter_payload": "",
		"shatter_radius": 0,
		"solidifies_to_ice": false,
		"melts_to_water": false,
		"is_objective": true,
	},
	"IRON_PILLAR": {
		"visual_key": "prop.iron_pillar",
		"display_name": "鑄鐵柱",
		"short_code": "柱",
		"hp": 3,
		"armor": 0,
		"weight": WeightClass.ANCHORED,
		"traits": {"METALLIC": true, "CONDUCTIVE": true},
		"shatter_payload": "",
		"shatter_radius": 0,
		"solidifies_to_ice": false,
		"melts_to_water": false,
		"is_objective": false,
	},
	"OIL_BARREL": {
		"visual_key": "prop.oil_barrel",
		"display_name": "火油桶",
		"short_code": "油",
		"hp": 1,
		"armor": 0,
		"weight": WeightClass.LIGHT,
		"traits": {"FLAMMABLE": true, "BRITTLE": true},
		"shatter_payload": "OIL",
		"shatter_radius": 1,
		"solidifies_to_ice": false,
		"melts_to_water": false,
		"is_objective": false,
	},
	"WATER_TANK": {
		"visual_key": "prop.water_tank",
		"display_name": "蓄水缸",
		"short_code": "缸",
		"hp": 2,
		"armor": 0,
		"weight": WeightClass.HEAVY,
		"traits": {"CONDUCTIVE": true, "BRITTLE": true},
		"shatter_payload": "WATER",
		"shatter_radius": 1,
		"solidifies_to_ice": true,
		"melts_to_water": false,
		"is_objective": false,
	},
	"ICE_BLOCK": {
		"visual_key": "prop.ice_block",
		"display_name": "封存冰塊",
		"short_code": "冰",
		"hp": 1,
		"armor": 0,
		"weight": WeightClass.LIGHT,
		"traits": {"BRITTLE": true},
		"shatter_payload": "ICE_UNSEAL",
		"shatter_radius": 0,
		"solidifies_to_ice": false,
		"melts_to_water": true,
		"is_objective": false,
	},
	"IRON_SPIKE": {
		"visual_key": "prop.iron_spike",
		"display_name": "鐵楔",
		"short_code": "楔",
		"hp": 1,
		"armor": 0,
		"weight": WeightClass.ANCHORED,
		"traits": {"METALLIC": true, "CONDUCTIVE": true},
		"shatter_payload": "",
		"shatter_radius": 0,
		"solidifies_to_ice": false,
		"melts_to_water": false,
		"is_objective": false,
	},
	"METAL_HUSK": {
		"visual_key": "prop.metal_husk",
		"display_name": "金屬殘骸",
		"short_code": "骸",
		"hp": 1,
		"armor": 0,
		"weight": WeightClass.LIGHT,
		"traits": {"METALLIC": true, "CONDUCTIVE": true, "BRITTLE": true},
		"shatter_payload": "",
		"shatter_radius": 0,
		"solidifies_to_ice": false,
		"melts_to_water": false,
		"is_objective": false,
	},
}

const AI_ROLES: Array[String] = ["BRUISER", "SNIPER", "SUPPORT_RANGED"]

const ENEMY_INTENT_MODES: Array[String] = [
	"CARDINAL_CHARGE",
	"CARDINAL_SNIPE",
	"TARGET_FIREBOMB",
	"SELF_CHANNEL_ARC",
	"CARDINAL_WIND_SHIFT",
	"CARDINAL_BUILD_OR_MELEE",
	"CARDINAL_MELEE",
	"ALTERNATING_PHASES",
]

const ENEMIES: Dictionary = {
	"IRON_KNIGHT": {
		"visual_key": "enemy.iron_knight",
		"display_name": "鐵衛重騎士",
		"short_code": "騎",
		"hp": 7,
		"armor": 2,
		"weight": WeightClass.HEAVY,
		"move_points": 2,
		"ai_priority": 4,
		"ai_role": "BRUISER",
		"intent_mode": "CARDINAL_CHARGE",
		"intent_damage": 3,
		"intent_force": 2,
		"intent_range": 2,
		"traits": {"ORGANIC": true, "METALLIC": true, "CONDUCTIVE": true},
		"death_payload": "METAL_HUSK",
	},
	"ARSONIST": {
		"visual_key": "enemy.arsonist",
		"display_name": "煉油縱火徒",
		"short_code": "火",
		"hp": 4,
		"armor": 0,
		"weight": WeightClass.LIGHT,
		"move_points": 3,
		"ai_priority": 2,
		"ai_role": "BRUISER",
		"intent_mode": "TARGET_FIREBOMB",
		"intent_damage": 2,
		"intent_force": 0,
		"intent_range": 3,
		"traits": {"ORGANIC": true, "FLAMMABLE": true},
		"death_payload": "OIL",
	},
	"SNIPER": {
		"visual_key": "enemy.sniper",
		"display_name": "霧隱狙擊手",
		"short_code": "狙",
		"hp": 4,
		"armor": 0,
		"weight": WeightClass.LIGHT,
		"move_points": 3,
		"ai_priority": 1,
		"ai_role": "SNIPER",
		"intent_mode": "CARDINAL_SNIPE",
		"intent_damage": 3,
		"intent_force": 0,
		"intent_range": 6,
		"intent_high_ground_range": 7,
		"traits": {"ORGANIC": true},
		"death_payload": "",
	},
	"STORM_HOUND": {
		"visual_key": "enemy.storm_hound",
		"display_name": "蓄雷獵犬",
		"short_code": "犬",
		"hp": 5,
		"armor": 0,
		"weight": WeightClass.LIGHT,
		"move_points": 4,
		"ai_priority": 3,
		"ai_role": "BRUISER",
		"intent_mode": "SELF_CHANNEL_ARC",
		"intent_damage": 2,
		"intent_force": 0,
		"intent_range": 4,
		"traits": {"ORGANIC": true, "CONDUCTIVE": true},
		"death_payload": "",
	},
	"GALE_PRIEST": {
		"visual_key": "enemy.gale_priest",
		"display_name": "馭風祭司",
		"short_code": "風",
		"hp": 5,
		"armor": 0,
		"weight": WeightClass.LIGHT,
		"move_points": 3,
		"ai_priority": 2,
		"ai_role": "SUPPORT_RANGED",
		"intent_mode": "CARDINAL_WIND_SHIFT",
		"intent_damage": 0,
		"intent_force": 1,
		"intent_range": 8,
		"traits": {"ORGANIC": true},
		"death_payload": "",
	},
	"TIMBER_WARDEN": {
		"visual_key": "enemy.timber_warden",
		"display_name": "木偶築牆者",
		"short_code": "木",
		"hp": 6,
		"armor": 1,
		"weight": WeightClass.HEAVY,
		"move_points": 2,
		"ai_priority": 4,
		"ai_role": "BRUISER",
		"intent_mode": "CARDINAL_BUILD_OR_MELEE",
		"intent_damage": 2,
		"intent_force": 1,
		"intent_range": 1,
		"traits": {"FLAMMABLE": true},
		"death_payload": "",
	},
	"BOSS_FURNACE": {
		"visual_key": "enemy.boss_furnace",
		"display_name": "深淵磁爐守望者",
		"short_code": "王",
		"hp": 16,
		"armor": 2,
		"weight": WeightClass.HEAVY,
		"move_points": 2,
		"ai_priority": 5,
		"ai_role": "BRUISER",
		"intent_mode": "ALTERNATING_PHASES",
		"intent_damage": 3,
		"intent_force": 1,
		"intent_range": 1,
		"vent_damage": 2,
		"vent_range": 2,
		"phases": [
			{"kind": IntentKind.BOSS_MAGNET_SLAM, "damage": 3, "force": 1, "range": 1},
			{"kind": IntentKind.BOSS_VENT_ERUPTION, "damage": 2, "force": 0, "range": 2},
		],
		"traits": {"METALLIC": true, "CONDUCTIVE": true, "UNSTOPPABLE": true},
		"death_payload": "METAL_HUSK",
	},
}

const SKILLS: Dictionary = {
	"SHOVE": {
		"name": "近身推擊",
		"verb": "勢·衝擊",
		"visual_key": "skill.shove",
		"style_key": "STRIKE",
		"op_kind": "SHOVE",
		"range": 1,
		"target_mode": "ADJACENT",
		"dir_mode": "NONE",
		"allow_wall": true,
		"allow_pit": true,
		"allow_self": false,
		"require_empty": false,
		"is_catalyst": false,
		"needs_dir": false,
		"can_empower": true,
		"empower_desc": "+1 Flux：衝擊力 1 → 2（可推動重型目標）",
		"short_desc": "推1格 · 撞牆/台階/碎冰2格射晶",
		"desc": "空推0傷；撞牆/台階/墜落皆觸發撞傷；擊碎冰面射2格碎晶；推移水窪1格(不複製)",
	},
	"ARC_LANCE": {
		"name": "弧槍",
		"verb": "雷",
		"visual_key": "skill.arc_lance",
		"style_key": "SPARK",
		"op_kind": "SPARK",
		"range": 3,
		"target_mode": "LOS",
		"dir_mode": "NONE",
		"allow_wall": true,
		"allow_pit": true,
		"allow_self": true,
		"require_empty": false,
		"is_catalyst": false,
		"needs_dir": false,
		"can_empower": true,
		"empower_desc": "+1 Flux：導電傳導 +2 格（6格）且穿透第2格（不自爆新充能網）",
		"short_desc": "4格蓄雷/過載 · 可引爆炭煙",
		"desc": "0直傷蓄能4格網(斷蓄力+磁化)；已帶電網(含蓄電獵犬)過載爆心暈眩+外圍震飛1格；亦可引爆炭煙！",
	},
	"RAIL_IMPULSE": {
		"name": "磁軌牽引",
		"verb": "勢·磁引/雷擊",
		"visual_key": "skill.rail_impulse",
		"style_key": "MAGNET",
		"op_kind": "RAIL_IMPULSE",
		"range": 4,
		"target_mode": "MELEE_OR_AXIAL_MAGNET",
		"dir_mode": "AXIS_SIGN",
		"allow_wall": true,
		"allow_pit": true,
		"allow_self": false,
		"require_empty": false,
		"is_catalyst": false,
		"needs_dir": true,
		"can_empower": true,
		"empower_desc": "+1 Flux：近戰衝擊力+1 或 磁引距離+1",
		"short_desc": "同軸推拉磁體 · 近戰充雷擊退",
		"desc": "對4格內同軸磁化金屬隔空推/拉3格(無視重型)；近戰1格對未磁化目標充雷＋力2猛擊",
	},
	"IRON_SPIKE": {
		"name": "鐵楔 [速投·1靈]",
		"verb": "速投·金屬",
		"visual_key": "skill.iron_spike",
		"style_key": "METAL",
		"op_kind": "SPAWN_PROP",
		"prop_key": "IRON_SPIKE",
		"spawn_text": "釘入鐵楔",
		"range": 3,
		"target_mode": "LOS",
		"dir_mode": "NONE",
		"allow_wall": false,
		"allow_pit": false,
		"allow_self": false,
		"require_empty": true,
		"is_catalyst": true,
		"needs_dir": false,
		"can_empower": false,
		"empower_desc": "速投準備技（不佔主行動、耗 1 靈能、每英雄每輪限 1 次）",
		"short_desc": "免動釘入鐵楔 · 導電/擋槍/堵門",
		"desc": "耗 1 靈能免主行動釘入錨定金屬鐵楔(1 HP)，橋接電路、擋狙擊線、封堵裂隙(無靈能返還)或作磁錨",
	},
	"RIME_SNAP": {
		"name": "凝霜印",
		"verb": "霜",
		"visual_key": "skill.rime_snap",
		"style_key": "FROST",
		"op_kind": "THERMAL",
		"thermal_delta": -1,
		"empower_shape": "LINE_3",
		"range": 3,
		"target_mode": "LOS",
		"dir_mode": "CARDINAL_EMP",
		"allow_wall": true,
		"allow_pit": true,
		"allow_self": false,
		"require_empty": false,
		"is_catalyst": false,
		"needs_dir": false,
		"needs_dir_empowered": true,
		"can_empower": true,
		"empower_desc": "+1 Flux：依拖曳方向展開為3格橫/縱冰霜線",
		"short_desc": "結冰/凝脂 · 凍潮濕或站冰為冰雕",
		"desc": "凍水成冰、乾地凝薄冰(1脈衝滑道!)、降雷毒雨、凍潮濕/站冰為活體冰雕、凝覆油定身、留霜寒(-2移)",
	},
	"VITRIOL_VIAL": {
		"name": "蝕骨酸",
		"verb": "蝕",
		"visual_key": "skill.vitriol_vial",
		"style_key": "BLIGHT",
		"op_kind": "BLIGHT",
		"range": 3,
		"target_mode": "LOS",
		"dir_mode": "CARDINAL_EMP",
		"allow_wall": true,
		"allow_pit": true,
		"allow_self": false,
		"require_empty": false,
		"is_catalyst": false,
		"needs_dir": false,
		"needs_dir_empowered": true,
		"can_empower": true,
		"empower_desc": "+1 Flux：依拖曳方向額外濺射相鄰第 2 格",
		"short_desc": "剝甲易碎 · 疊1-2層蝕毒虛弱",
		"desc": "剝甲-1＋易碎＋疊加蝕毒(1~2層：每層 Beat 3 扣 1 穿甲、Beat 4 攻推各 -1；疊滿 2 層回饋+1靈能)",
	},
	"WATER_FLASK": {
		"name": "淨水瓶 [速投·1靈]",
		"verb": "速投·水",
		"visual_key": "skill.water_flask",
		"style_key": "WATER",
		"op_kind": "SPLASH_LIQUID",
		"substance": Substance.WATER,
		"substance_name": "WATER",
		"splash_text": "潑水",
		"range": 3,
		"target_mode": "LOS",
		"dir_mode": "CARDINAL",
		"allow_wall": false,
		"allow_pit": false,
		"allow_self": false,
		"require_empty": false,
		"is_catalyst": true,
		"needs_dir": true,
		"can_empower": false,
		"empower_desc": "速投準備技（不佔主行動、耗 1 靈能、每英雄每輪限 1 次）",
		"short_desc": "免動潑2格積水 · 潮濕導電滅火",
		"desc": "耗 1 靈能免主行動潑出 2 格積水(潮濕/導電/滅火轉霧/洗蝕)，當回合立刻可接主技能連招！",
	},
	"CINDER_SURGE": {
		"name": "熾熱湧",
		"verb": "熱",
		"visual_key": "skill.cinder_surge",
		"style_key": "HEAT",
		"op_kind": "THERMAL",
		"thermal_delta": +1,
		"empower_shape": "PAIR",
		"range": 3,
		"target_mode": "LOS",
		"dir_mode": "CARDINAL_EMP",
		"allow_wall": true,
		"allow_pit": true,
		"allow_self": false,
		"require_empty": false,
		"is_catalyst": false,
		"needs_dir": false,
		"needs_dir_empowered": true,
		"can_empower": true,
		"empower_desc": "+1 Flux：依拖曳方向同時加熱相鄰第 2 格",
		"short_desc": "點火/蒸霧 · 引爆覆油與炭煙",
		"desc": "點燃油/木、引爆覆油(2穿甲)、引爆炭煙閃爆(4格2穿甲+爆心易碎+力2震飛)、煮潮濕瞬成水霧、破冰解封",
	},
	"GALE_SHIFT": {
		"name": "御風推",
		"verb": "勢·疾風",
		"visual_key": "skill.gale_shift",
		"style_key": "GUST",
		"op_kind": "GALE_SHIFT",
		"range": 3,
		"target_mode": "LOS",
		"dir_mode": "CARDINAL",
		"allow_wall": false,
		"allow_pit": true,
		"allow_self": false,
		"require_empty": false,
		"is_catalyst": false,
		"needs_dir": true,
		"can_empower": true,
		"empower_desc": "+1 Flux：範圍擴大為十字5格並將輕型/覆油目標吹動2格",
		"short_desc": "吹雲2格/推輕型 · 改寫風向",
		"desc": "依選定方向吹動雲霧2格、推輕型/覆油單位1格、順風助燃烈焰，並改寫全場戰場風向",
	},
	"OIL_CASK": {
		"name": "火油瓶 [速投·1靈]",
		"verb": "速投·油",
		"visual_key": "skill.oil_cask",
		"style_key": "OIL",
		"op_kind": "SPLASH_LIQUID",
		"substance": Substance.OIL,
		"substance_name": "OIL",
		"splash_text": "覆油",
		"range": 3,
		"target_mode": "LOS",
		"dir_mode": "CARDINAL",
		"allow_wall": false,
		"allow_pit": false,
		"allow_self": false,
		"require_empty": false,
		"is_catalyst": true,
		"needs_dir": true,
		"can_empower": false,
		"empower_desc": "速投準備技（不佔主行動、耗 1 靈能、每英雄每輪限 1 次）",
		"short_desc": "免動潑2格油面 · 覆油滑行引燃",
		"desc": "耗 1 靈能免主行動潑出 2 格油面並沾染覆油(遇火爆燃/遇霜定身/被推無視重型滑+1格)，當回合即接連招！",
	},
}


static func dir_vec(d: int) -> Vector2i:
	return DIR_VECS.get(d, Vector2i.ZERO)


static func opposite_dir(d: int) -> int:
	match d:
		Dir.N: return Dir.S
		Dir.S: return Dir.N
		Dir.E: return Dir.W
		Dir.W: return Dir.E
	return Dir.NONE


static func vec_to_dir(v: Vector2i) -> int:
	if v == Vector2i.ZERO:
		return Dir.NONE
	if abs(v.x) >= abs(v.y):
		return Dir.E if v.x > 0 else Dir.W
	return Dir.S if v.y > 0 else Dir.N


static func get_enemy_ai_role(archetype: String) -> String:
	if ENEMIES.has(archetype):
		return String(ENEMIES[archetype].get("ai_role", "BRUISER"))
	return "BRUISER"


static func get_enemy_intent_mode(archetype: String) -> String:
	if ENEMIES.has(archetype):
		return String(ENEMIES[archetype].get("intent_mode", "CARDINAL_MELEE"))
	return "CARDINAL_MELEE"


static func manhattan(a: Vector2i, b: Vector2i) -> int:
	return abs(a.x - b.x) + abs(a.y - b.y)
