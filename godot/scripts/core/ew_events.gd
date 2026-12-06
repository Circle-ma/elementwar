class_name EWEvents
extends RefCounted

## ELEMENT WARS v5 - Canonical Semantic Event, Domain Element & Chain Callout Catalog (Tier 1)
## Zero UI, zero audio sfx_key, zero I/O. Every event emitted through EWSimCtx.emit() carries
## a registered type from CATALOG plus pure domain semantics (element / substance / source / code).
## Presentation layers (EWTimeline, EWBoardFX, EWAudio, EWLocale) derive visuals, audio, and
## localized copy exclusively from these semantic descriptors.

# Canonical pure-domain element identifiers (replaces legacy audio sfx_key leakage inside core/)
const ELEM_FIRE: String = "FIRE"
const ELEM_FROST: String = "FROST"
const ELEM_WATER: String = "WATER"
const ELEM_OIL: String = "OIL"
const ELEM_SPARK: String = "SPARK"
const ELEM_BLIGHT: String = "BLIGHT"
const ELEM_KINETIC: String = "KINETIC"
const ELEM_ARCANE: String = "ARCANE"

# All registered core simulation event types with machine-readable schema metadata
const CATALOG: Dictionary = {
	"BEAT": {"category": "turn", "fields": ["beat", "round"]},
	"CAST": {"category": "action", "fields": ["body_id", "skill_id", "visual_key", "from", "to", "empowered"]},
	"MOVE": {"category": "kinetic", "fields": ["body_id", "from", "to"]},
	"PUSH": {"category": "kinetic", "fields": ["body_id", "from", "to", "medium"]},
	"COLLISION": {"category": "kinetic", "fields": ["pos", "body_id"]},
	"DROP_SLAM": {"category": "kinetic", "fields": ["pos", "body_id", "element"]},
	"PIT_FALL": {"category": "kinetic", "fields": ["pos", "body_id"]},
	"PIT_KILL": {"category": "combat", "fields": ["pos", "body_id", "source", "element"]},
	"BLOCKED": {"category": "kinetic", "fields": ["pos", "body_id"]},
	"DAMAGE": {"category": "combat", "fields": ["pos", "body_id", "amount", "pierce", "source"]},
	"DEATH": {"category": "combat", "fields": ["pos", "body_id", "faction", "archetype"]},
	"RESIST": {"category": "combat", "fields": ["pos", "body_id"]},
	"SHATTER": {"category": "matter", "fields": ["pos", "body_id", "faction", "archetype", "element"]},
	"SHARD_WAVE": {"category": "matter", "fields": ["from", "to", "tiles"]},
	"PHASE_SHIFT": {"category": "matter", "fields": ["pos", "element", "substance"]},
	"SURFACE": {"category": "matter", "fields": ["pos", "substance", "element"]},
	"FLOW": {"category": "matter", "fields": ["from", "to", "substance"]},
	"FIRE_SPREAD": {"category": "matter", "fields": ["from", "to"]},
	"AIR_MOVE": {"category": "matter", "fields": ["from", "to", "kind"]},
	"AIR_FADE": {"category": "matter", "fields": ["pos", "kind"]},
	"WIND_CHANGE": {"category": "matter", "fields": ["pos", "wind"]},
	"SPARK_CHARGE": {"category": "reaction", "fields": ["pos", "tiles", "edges", "element"]},
	"SPARK_FIZZLE": {"category": "reaction", "fields": ["pos"]},
	"OVERLOAD": {"category": "reaction", "fields": ["pos", "tiles", "edges", "element"]},
	"FLASHOVER": {"category": "reaction", "fields": ["pos", "tiles"]},
	"MAGNET_SNAP": {"category": "reaction", "fields": ["body_id", "from", "to"]},
	"BRITTLE_BURST": {"category": "reaction", "fields": ["pos", "body_id"]},
	"STATUS": {"category": "status", "fields": ["pos", "body_id", "element"]},
	"TERRAIN_DMG": {"category": "terrain", "fields": ["pos"]},
	"TERRAIN_BREAK": {"category": "terrain", "fields": ["pos"]},
	"TERRAIN_BUILD": {"category": "terrain", "fields": ["pos"]},
	"ENEMY_ACT": {"category": "turn", "fields": ["body_id", "pos", "order", "kind"]},
	"INTENT_CANCEL": {"category": "turn", "fields": ["body_id"]},
	"INTENT_SKIPPED": {"category": "turn", "fields": ["body_id", "pos"]},
	"OVERWATCH_SET": {"category": "sequence", "fields": ["pos", "caster_id", "verb", "ttl"]},
	"OVERWATCH_TRIGGER": {"category": "sequence", "fields": ["pos", "body_id", "verb"]},
	"LAW_REWRITE": {"category": "sequence", "fields": ["pos", "law"]},
	"SPAWN": {"category": "spawn", "fields": ["pos", "body_id", "element"]},
	"SPAWN_TELEGRAPH": {"category": "spawn", "fields": ["pos", "archetype", "rounds_until"]},
	"SPAWN_BLOCK": {"category": "spawn", "fields": ["pos", "body_id"]},
	"FLUX_GAIN": {"category": "economy", "fields": ["pos", "amount", "tag", "family", "element"]},
	"FLUX_OVERCHARGE": {"category": "economy", "fields": ["pos", "tag", "family"]},
	"RESONANCE_CHAIN": {"category": "economy", "fields": ["pos", "amount", "axes", "element"]},
}

# Ordered chain callout table: semantic chain_id -> default zh_TW label (en mapped in EWLocale)
const CHAIN_LABELS: Dictionary = {
	"SHARD_UNSEAL_SPARK": "封雷碎晶！",
	"MAGNET_RAILGUN": "磁軌轟鳴！",
	"MAGNET_SNAP": "磁極轟撞！",
	"FLASHOVER_PIT": "閃爆墜淵！",
	"SPAWN_CRUSH": "裂隙鎮殺！",
	"REVERSE_ARC": "逆電反噬！",
	"FLASHOVER": "炭煙閃爆！",
	"DROP_SHATTER": "高台墜碎！",
	"CONDENSE_BLIGHT": "天降瘴雨！",
	"CONDENSE_SPARK": "落雷驟雨！",
	"ICE_DOMINO_FF": "冰滑借刀斬！",
	"FRIENDLY_FIRE": "借刀殺人！",
	"WIND_FIRE_KILL": "借風焚城！",
	"OVERWATCH_HIT": "延時斷陣！",
	"SPAWN_BLOCK": "堵門鎮壓！",
	"WAX_ROOT": "凝脂鎖敵！",
	"OIL_FLARE": "油火爆燃！",
	"SLIDE_PIT": "冰滑墜淵！",
	"THERMAL_SHATTER": "熱震碎甲！",
	"OVERLOAD": "電網震爆！",
	"BRITTLE_BURST": "碎甲爆發！",
	"THERMAL_SHOCK": "急冷熱震！",
	"BLIGHT_OVERDOSE": "劇毒蝕衰！",
	"DROP_SLAM": "高台墜撞！",
}

const TAG_PART_ORDER: Array = [
	["SHARD_UNSEAL_SPARK", "封雷碎晶"],
	["MAGNET_SNAP", "磁極相吸"],
	["FLASHOVER", "炭煙閃爆"],
	["OVERLOAD", "雷網過載"],
	["DROP_SLAM", "高台墜撞"],
	["BRITTLE_BURST", "碎甲爆發"],
	["PIT_KILL", "墜淵秒殺"],
	["FRIENDLY_FIRE", "借刀殺人"],
	["CHANNEL_BREAK", "逆電斷招"],
	["OVERWATCH_HIT", "延時斷陣"],
	["SPAWN_BLOCK", "堵門鎮壓"],
	["CONDENSE_SPARK", "落雷驟雨"],
	["CONDENSE_BLIGHT", "天降瘴雨"],
	["WAX_ROOT", "凝脂鎖敵"],
	["OIL_FLARE", "油火爆燃"],
	["THERMAL_SHOCK", "急冷熱震"],
	["BLIGHT_OVERDOSE", "劇毒蝕衰"],
	["FREEZE", "活體冰雕"],
]


static func is_known_type(ev_type: String) -> bool:
	return CATALOG.has(ev_type)


static func detect_chain_id(tags: Dictionary) -> String:
	if tags.has("SHARD_UNSEAL_SPARK") or (tags.has("SHATTER") and tags.has("OVERLOAD")):
		return "SHARD_UNSEAL_SPARK"
	if tags.has("MAGNET_SNAP") and (tags.has("BRITTLE_BURST") or tags.has("OVERLOAD")):
		return "MAGNET_RAILGUN"
	if tags.has("MAGNET_SNAP"):
		return "MAGNET_SNAP"
	if tags.has("FLASHOVER") and tags.has("PIT_KILL"):
		return "FLASHOVER_PIT"
	if tags.has("SPAWN_BLOCK") and (tags.has("BRITTLE_BURST") or tags.has("PIT_KILL")):
		return "SPAWN_CRUSH"
	if tags.has("OVERLOAD") and tags.has("CHANNEL_BREAK"):
		return "REVERSE_ARC"
	if tags.has("FLASHOVER"):
		return "FLASHOVER"
	if tags.has("DROP_SLAM") and tags.has("BRITTLE_BURST"):
		return "DROP_SHATTER"
	if tags.has("CONDENSE_BLIGHT"):
		return "CONDENSE_BLIGHT"
	if tags.has("CONDENSE_SPARK"):
		return "CONDENSE_SPARK"
	if tags.has("FRIENDLY_FIRE") and tags.has("PIT_KILL"):
		return "ICE_DOMINO_FF"
	if tags.has("FRIENDLY_FIRE"):
		return "FRIENDLY_FIRE"
	if tags.has("WIND_FIRE_KILL"):
		return "WIND_FIRE_KILL"
	if tags.has("OVERWATCH_HIT"):
		return "OVERWATCH_HIT"
	if tags.has("SPAWN_BLOCK"):
		return "SPAWN_BLOCK"
	if tags.has("WAX_ROOT"):
		return "WAX_ROOT"
	if tags.has("OIL_FLARE"):
		return "OIL_FLARE"
	if tags.has("PIT_KILL") and tags.has("SLIDE"):
		return "SLIDE_PIT"
	if tags.has("THERMAL_SHOCK") and tags.has("BRITTLE_BURST"):
		return "THERMAL_SHATTER"
	if tags.has("OVERLOAD"):
		return "OVERLOAD"
	if tags.has("BRITTLE_BURST"):
		return "BRITTLE_BURST"
	if tags.has("THERMAL_SHOCK"):
		return "THERMAL_SHOCK"
	if tags.has("BLIGHT_OVERDOSE"):
		return "BLIGHT_OVERDOSE"
	if tags.has("DROP_SLAM"):
		return "DROP_SLAM"
	return ""


static func get_chain_label(chain_id: String) -> String:
	return String(CHAIN_LABELS.get(chain_id, ""))


static func collect_chain_part_ids(tags: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for pair: Array in TAG_PART_ORDER:
		if tags.has(pair[0]):
			out.append(String(pair[0]))
	return out


static func collect_chain_parts(tags: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for pair: Array in TAG_PART_ORDER:
		if tags.has(pair[0]):
			out.append(String(pair[1]))
	return out


static func validate_events(events: Array) -> Array[String]:
	var errors: Array[String] = []
	for i in range(events.size()):
		var raw: Variant = events[i]
		if not (raw is Dictionary):
			errors.append("Event #%d is not a Dictionary" % i)
			continue
		var ev: Dictionary = raw
		var et := String(ev.get("type", ""))
		if not is_known_type(et):
			errors.append("Event #%d has unregistered type '%s'" % [i, et])
		if ev.has("sfx_key"):
			errors.append("Event #%d (%s) leaked presentation key 'sfx_key' in core" % [i, et])
	return errors
