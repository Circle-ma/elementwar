class_name EWConfig
extends RefCounted

## ELEMENT WARS v5 - Pure Data Balance & Rules Configuration
## Attached to EWState (never a global singleton!) so UI tuning, parallel tests,
## and AI Agent parameter sweeps remain 100% isolated and deterministic.

# Economy & Ranges
var max_flux: int = 3
var max_armor: int = 3
var conductive_range: int = 4
var flashover_range: int = 4
var magnet_snap_range: int = 4
var shard_wave_range: int = 2

# Damage Values
var collision_damage: int = 1
var drop_slam_damage: int = 1
var brittle_burst_damage: int = 2
var overload_damage: int = 2
var jolt_damage: int = 0
var flashover_damage: int = 2
var flashover_force: int = 2
var oil_flare_damage: int = 2
var heat_direct_damage: int = 1
var shard_wave_damage: int = 1
var pit_fall_damage: int = 3
var spawn_block_damage: int = 1
var burn_pulse_damage: int = 1
var blight_pulse_damage: int = 1
var blaze_flare_damage: int = 1

# Durations & Lifespans
var vapor_lifespan: int = 3
var smoke_lifespan: int = 2
var blaze_fuel: int = 2
var ice_decay_pulses: int = 3
var brittle_duration: int = 2
var coating_duration: int = 2
var overwatch_duration: int = 2
var boss_stagger_immunity: int = 1

const PARAM_SPECS: Array[Dictionary] = [
	{"key": "max_flux", "label": "靈能上限 (Flux)", "min": 1, "max": 6, "cat": "經濟與射程"},
	{"key": "conductive_range", "label": "導電網傳導格數", "min": 1, "max": 8, "cat": "經濟與射程"},
	{"key": "flashover_range", "label": "炭煙閃爆連通格數", "min": 1, "max": 8, "cat": "經濟與射程"},
	{"key": "magnet_snap_range", "label": "磁極相吸軸向格數", "min": 1, "max": 8, "cat": "經濟與射程"},
	{"key": "shard_wave_range", "label": "冰面碎晶波射程", "min": 1, "max": 5, "cat": "經濟與射程"},
	{"key": "overload_damage", "label": "雷網過載穿甲傷", "min": 0, "max": 6, "cat": "傷害數值"},
	{"key": "jolt_damage", "label": "導電初擊電震傷", "min": 0, "max": 4, "cat": "傷害數值"},
	{"key": "flashover_damage", "label": "炭煙閃爆穿甲傷", "min": 0, "max": 6, "cat": "傷害數值"},
	{"key": "flashover_force", "label": "炭煙閃爆衝擊推力", "min": 1, "max": 3, "cat": "傷害數值"},
	{"key": "oil_flare_damage", "label": "覆油爆燃穿甲傷", "min": 0, "max": 6, "cat": "傷害數值"},
	{"key": "brittle_burst_damage", "label": "易碎碎甲爆發傷", "min": 0, "max": 6, "cat": "傷害數值"},
	{"key": "collision_damage", "label": "撞牆／台階物理傷", "min": 0, "max": 4, "cat": "傷害數值"},
	{"key": "drop_slam_damage", "label": "高台墜落撞擊傷", "min": 0, "max": 4, "cat": "傷害數值"},
	{"key": "pit_fall_damage", "label": "英雄/王墜淵穿甲傷", "min": 1, "max": 8, "cat": "傷害數值"},
	{"key": "burn_pulse_damage", "label": "烈焰／燃燒脈衝傷", "min": 0, "max": 4, "cat": "傷害數值"},
	{"key": "blight_pulse_damage", "label": "蝕毒每脈衝穿甲傷", "min": 0, "max": 4, "cat": "傷害數值"},
	{"key": "heat_direct_damage", "label": "直接加熱燙傷", "min": 0, "max": 4, "cat": "傷害數值"},
	{"key": "vapor_lifespan", "label": "水霧壽命 (脈衝)", "min": 1, "max": 6, "cat": "環境壽命"},
	{"key": "smoke_lifespan", "label": "炭煙壽命 (脈衝)", "min": 1, "max": 6, "cat": "環境壽命"},
	{"key": "blaze_fuel", "label": "烈焰燃料 (脈衝)", "min": 1, "max": 6, "cat": "環境壽命"},
	{"key": "ice_decay_pulses", "label": "溫帶冰面壽命", "min": 1, "max": 8, "cat": "環境壽命"},
	{"key": "brittle_duration", "label": "易碎持續回合", "min": 1, "max": 5, "cat": "環境壽命"},
	{"key": "coating_duration", "label": "潮濕/覆油持續回合", "min": 1, "max": 5, "cat": "環境壽命"},
	{"key": "overwatch_duration", "label": "延時符駐留回合", "min": 1, "max": 4, "cat": "環境壽命"},
	{"key": "boss_stagger_immunity", "label": "首領抗踉蹌回合", "min": 0, "max": 3, "cat": "環境壽命"},
]

const EXTRA_SPECS: Array[Dictionary] = [
	{"key": "max_armor", "label": "護甲上限", "min": 0, "max": 6, "cat": "經濟與射程"},
	{"key": "shard_wave_damage", "label": "冰面碎晶波傷害", "min": 0, "max": 6, "cat": "傷害數值"},
	{"key": "blaze_flare_damage", "label": "烈焰重燃爆傷", "min": 0, "max": 6, "cat": "傷害數值"},
	{"key": "spawn_block_damage", "label": "堵門壓制穿甲傷", "min": 0, "max": 6, "cat": "傷害數值"},
]


static func has_key(raw_key: String) -> bool:
	var k := "coating_duration" if raw_key == "wet_duration" else raw_key
	return _all_keys().has(k)


static func get_all_keys() -> Array[String]:
	return _all_keys()


static func get_param_specs_with_defaults() -> Array[Dictionary]:
	var def := EWConfig.new()
	var out: Array[Dictionary] = []
	for spec in PARAM_SPECS:
		var item := spec.duplicate()
		item["default"] = int(def.get(String(spec["key"])))
		out.append(item)
	for spec in EXTRA_SPECS:
		var item := spec.duplicate()
		item["default"] = int(def.get(String(spec["key"])))
		out.append(item)
	return out


func clone() -> EWConfig:
	var c := EWConfig.new()
	for k in _all_keys():
		c.set(k, get(k))
	return c


func to_dict(only_diff_from_default: bool = false) -> Dictionary:
	var def := EWConfig.new()
	var out: Dictionary = {}
	for k in _all_keys():
		var v: int = int(get(k))
		if not only_diff_from_default or v != int(def.get(k)):
			out[k] = v
	return out


func apply_dict(d: Dictionary) -> void:
	apply_dict_checked(d)


func apply_dict_checked(d: Dictionary) -> Dictionary:
	var valid := {}
	for k in _all_keys():
		valid[k] = true
	var specs_by_key := {}
	for spec in PARAM_SPECS:
		specs_by_key[String(spec["key"])] = spec
	for spec in EXTRA_SPECS:
		specs_by_key[String(spec["key"])] = spec

	var unknown_keys: Array[String] = []
	var clamped: Array[Dictionary] = []
	for raw_k in d.keys():
		var k: String = String(raw_k)
		if k == "wet_duration" and not d.has("coating_duration"):
			k = "coating_duration"
		if not valid.has(k):
			unknown_keys.append(String(raw_k))
			continue
		var raw_val := int(d[raw_k])
		var val := raw_val
		if specs_by_key.has(k):
			var sp: Dictionary = specs_by_key[k]
			val = clampi(raw_val, int(sp["min"]), int(sp["max"]))
			if val != raw_val:
				clamped.append({"key": k, "requested": raw_val, "applied": val, "min": int(sp["min"]), "max": int(sp["max"])})
		set(k, val)
	return {"ok": unknown_keys.is_empty(), "unknown_keys": unknown_keys, "clamped": clamped}


static func from_dict(d: Dictionary) -> EWConfig:
	var c := EWConfig.new()
	c.apply_dict(d)
	return c


func compute_hash_str() -> String:
	var parts: PackedStringArray = []
	for k in _all_keys():
		parts.append("%s=%d" % [k, int(get(k))])
	return ",".join(parts)


func mix_hash64(seed_h: int) -> int:
	## Allocation-free 64-bit FNV-1a mix of every balance parameter in canonical order.
	const FNV_PRIME: int = 1099511628211
	var h: int = seed_h
	h = (h ^ max_flux) * FNV_PRIME
	h = (h ^ max_armor) * FNV_PRIME
	h = (h ^ conductive_range) * FNV_PRIME
	h = (h ^ flashover_range) * FNV_PRIME
	h = (h ^ magnet_snap_range) * FNV_PRIME
	h = (h ^ shard_wave_range) * FNV_PRIME
	h = (h ^ collision_damage) * FNV_PRIME
	h = (h ^ drop_slam_damage) * FNV_PRIME
	h = (h ^ brittle_burst_damage) * FNV_PRIME
	h = (h ^ overload_damage) * FNV_PRIME
	h = (h ^ jolt_damage) * FNV_PRIME
	h = (h ^ flashover_damage) * FNV_PRIME
	h = (h ^ flashover_force) * FNV_PRIME
	h = (h ^ oil_flare_damage) * FNV_PRIME
	h = (h ^ heat_direct_damage) * FNV_PRIME
	h = (h ^ shard_wave_damage) * FNV_PRIME
	h = (h ^ pit_fall_damage) * FNV_PRIME
	h = (h ^ spawn_block_damage) * FNV_PRIME
	h = (h ^ burn_pulse_damage) * FNV_PRIME
	h = (h ^ blight_pulse_damage) * FNV_PRIME
	h = (h ^ blaze_flare_damage) * FNV_PRIME
	h = (h ^ vapor_lifespan) * FNV_PRIME
	h = (h ^ smoke_lifespan) * FNV_PRIME
	h = (h ^ blaze_fuel) * FNV_PRIME
	h = (h ^ ice_decay_pulses) * FNV_PRIME
	h = (h ^ brittle_duration) * FNV_PRIME
	h = (h ^ coating_duration) * FNV_PRIME
	h = (h ^ overwatch_duration) * FNV_PRIME
	h = (h ^ boss_stagger_immunity) * FNV_PRIME
	return h


static func _all_keys() -> Array[String]:
	var keys: Array[String] = []
	for spec in PARAM_SPECS:
		keys.append(String(spec["key"]))
	for spec in EXTRA_SPECS:
		var k: String = String(spec["key"])
		if not keys.has(k):
			keys.append(k)
	return keys
