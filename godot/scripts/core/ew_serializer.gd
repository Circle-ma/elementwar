class_name EWSerializer
extends RefCounted

## ELEMENT WARS v5 - Lossless Human & AI-Agent Friendly JSON Codec
## Supports Schema v5 (and backwards-compatible v3/v4 import), validation, presets, and ASCII view.

const SCHEMA_VERSION: int = 5
const RUN_SAVE_SCHEMA_VERSION: int = 5
const REPLAY_SCHEMA_VERSION: int = 5
const LEVELS_DIR: String = "res://levels"

const DIR_TO_STR := {
	EWTypes.Dir.NONE: "CALM", EWTypes.Dir.N: "N", EWTypes.Dir.E: "E", EWTypes.Dir.S: "S", EWTypes.Dir.W: "W"
}
const STR_TO_DIR := {
	"CALM": EWTypes.Dir.NONE, "NONE": EWTypes.Dir.NONE, "N": EWTypes.Dir.N, "E": EWTypes.Dir.E, "S": EWTypes.Dir.S, "W": EWTypes.Dir.W
}
const TERRAIN_TO_STR := {
	EWTypes.TerrainKind.PIT: "PIT", EWTypes.TerrainKind.FLOOR: "FLOOR", EWTypes.TerrainKind.BRIDGE: "BRIDGE", EWTypes.TerrainKind.WALL: "WALL"
}
const STR_TO_TERRAIN := {
	"PIT": EWTypes.TerrainKind.PIT, "FLOOR": EWTypes.TerrainKind.FLOOR, "BRIDGE": EWTypes.TerrainKind.BRIDGE, "WALL": EWTypes.TerrainKind.WALL
}
const MAT_TO_STR := {
	EWTypes.TerrainMaterial.STONE: "STONE",
	EWTypes.TerrainMaterial.WOOD: "WOOD",
	EWTypes.TerrainMaterial.METAL: "METAL",
}
const STR_TO_MAT := {
	"STONE": EWTypes.TerrainMaterial.STONE,
	"WOOD": EWTypes.TerrainMaterial.WOOD,
	"METAL": EWTypes.TerrainMaterial.METAL,
	"CRYSTAL": EWTypes.TerrainMaterial.STONE,
}
const SUB_TO_STR := { EWTypes.Substance.WATER: "WATER", EWTypes.Substance.OIL: "OIL" }
const STR_TO_SUB := { "WATER": EWTypes.Substance.WATER, "OIL": EWTypes.Substance.OIL }
const AIR_TO_STR := { EWTypes.AirKind.VAPOR: "VAPOR", EWTypes.AirKind.SMOKE: "SMOKE" }
const STR_TO_AIR := { "VAPOR": EWTypes.AirKind.VAPOR, "SMOKE": EWTypes.AirKind.SMOKE }
const AMB_TO_STR := { EWTypes.AmbientTemp.TEMPERATE: "TEMPERATE", EWTypes.AmbientTemp.FROST: "FROST", EWTypes.AmbientTemp.ARID: "ARID" }
const STR_TO_AMB := { "TEMPERATE": EWTypes.AmbientTemp.TEMPERATE, "FROST": EWTypes.AmbientTemp.FROST, "ARID": EWTypes.AmbientTemp.ARID }
const WEIGHT_TO_STR := { EWTypes.WeightClass.LIGHT: "LIGHT", EWTypes.WeightClass.HEAVY: "HEAVY", EWTypes.WeightClass.ANCHORED: "ANCHORED" }
const STR_TO_WEIGHT := { "LIGHT": EWTypes.WeightClass.LIGHT, "HEAVY": EWTypes.WeightClass.HEAVY, "ANCHORED": EWTypes.WeightClass.ANCHORED }
const FACTION_TO_STR := { EWTypes.Faction.HERO: "HERO", EWTypes.Faction.ENEMY: "ENEMY", EWTypes.Faction.PROP: "PROP" }
const STR_TO_FACTION := { "HERO": EWTypes.Faction.HERO, "ENEMY": EWTypes.Faction.ENEMY, "PROP": EWTypes.Faction.PROP }
const COATING_TO_STR := { EWTypes.Coating.NONE: "NONE", EWTypes.Coating.WET: "WET", EWTypes.Coating.OILED: "OILED" }
const STR_TO_COATING := { "NONE": EWTypes.Coating.NONE, "WET": EWTypes.Coating.WET, "OILED": EWTypes.Coating.OILED }
const INTENT_TO_STR := {
	EWTypes.IntentKind.MELEE_LINE: "MELEE_LINE", EWTypes.IntentKind.CHARGE: "CHARGE",
	EWTypes.IntentKind.RANGED_SNIPE: "RANGED_SNIPE", EWTypes.IntentKind.FIREBOMB: "FIREBOMB",
	EWTypes.IntentKind.CHANNEL_ARC: "CHANNEL_ARC", EWTypes.IntentKind.BOSS_MAGNET_SLAM: "BOSS_MAGNET_SLAM",
	EWTypes.IntentKind.WIND_SHIFT: "WIND_SHIFT", EWTypes.IntentKind.BUILD_WALL: "BUILD_WALL",
	EWTypes.IntentKind.BOSS_VENT_ERUPTION: "BOSS_VENT_ERUPTION",
}
const STR_TO_INTENT := {
	"MELEE_LINE": EWTypes.IntentKind.MELEE_LINE, "CHARGE": EWTypes.IntentKind.CHARGE,
	"RANGED_SNIPE": EWTypes.IntentKind.RANGED_SNIPE, "FIREBOMB": EWTypes.IntentKind.FIREBOMB,
	"CHANNEL_ARC": EWTypes.IntentKind.CHANNEL_ARC, "BOSS_MAGNET_SLAM": EWTypes.IntentKind.BOSS_MAGNET_SLAM,
	"WIND_SHIFT": EWTypes.IntentKind.WIND_SHIFT, "BUILD_WALL": EWTypes.IntentKind.BUILD_WALL,
	"BOSS_VENT_ERUPTION": EWTypes.IntentKind.BOSS_VENT_ERUPTION,
}
const LAW_TO_STR := {
	EWTypes.LawKind.CONDUCTIVE: "CONDUCTIVE",
	EWTypes.LawKind.BRITTLE: "BRITTLE",
	EWTypes.LawKind.METALLIC: "METALLIC",
}
const STR_TO_LAW := {
	"CONDUCTIVE": EWTypes.LawKind.CONDUCTIVE,
	"BRITTLE": EWTypes.LawKind.BRITTLE,
	"METALLIC": EWTypes.LawKind.METALLIC,
}
const BEAT_TO_STR := {
	EWTypes.Beat.TELEGRAPH: "TELEGRAPH",
	EWTypes.Beat.PLAYER: "PLAYER",
	EWTypes.Beat.PULSE: "PULSE",
	EWTypes.Beat.ENEMY_EXEC: "ENEMY_EXEC",
}


static func is_known_preset(preset: String) -> bool:
	if preset in ["hero_kael", "hero_vela", "hero_sol", "STORM_FORGER", "FROST_ALCHEMIST", "PYRO_GALE"]:
		return true
	return EWTypes.ENEMIES.has(preset) or EWTypes.PROPS.has(preset)


static func create_preset_body(preset: String, pos: Vector2i, custom_id: String = "") -> EWState.BodyEntity:
	var b: EWState.BodyEntity = null
	var uid := custom_id if custom_id != "" else "%s_%d_%d" % [preset.to_lower(), pos.x, pos.y]
	if preset in ["hero_kael", "STORM_FORGER"]:
		b = EWMatter.create_hero_from_def("STORM_FORGER", pos)
		if custom_id != "":
			b.id = custom_id
	elif preset in ["hero_vela", "FROST_ALCHEMIST"]:
		b = EWMatter.create_hero_from_def("FROST_ALCHEMIST", pos)
		if custom_id != "":
			b.id = custom_id
	elif preset in ["hero_sol", "PYRO_GALE"]:
		b = EWMatter.create_hero_from_def("PYRO_GALE", pos)
		if custom_id != "":
			b.id = custom_id
	elif EWTypes.ENEMIES.has(preset):
		var eid := custom_id if (custom_id != "" or preset != "BOSS_FURNACE") else "boss_furnace"
		b = EWMatter.create_enemy_from_def(preset, eid if custom_id != "" or preset == "BOSS_FURNACE" else uid, pos)
	elif EWTypes.PROPS.has(preset):
		var pid := custom_id if custom_id != "" else ("conduit" if preset == "CONDUIT" else uid)
		b = EWMatter.create_prop_from_def(preset, pid, pos)
	return b


static func to_dict(st: EWState, include_runtime_state: bool = true) -> Dictionary:
	var terrain_list: Array = []
	var surface_list: Array = []
	var air_list: Array = []

	for y in range(st.height):
		for x in range(st.width):
			var c := st.cell_at(Vector2i(x, y))
			var t := c.terrain
			var is_default_floor := (
				t.kind == EWTypes.TerrainKind.FLOOR and t.elevation == 1 and
				t.material == EWTypes.TerrainMaterial.STONE and t.durability == -1 and
				t.burning_fuel == 0 and t.temp_brittle_rounds == 0 and
				t.temp_conductive_rounds == 0 and not t.is_water_source
			)
			if not is_default_floor:
				var td: Dictionary = {
					"pos": [x, y],
					"kind": TERRAIN_TO_STR[t.kind],
					"elevation": t.elevation,
					"material": MAT_TO_STR[t.material],
				}
				if t.durability != -1: td["durability"] = t.durability
				if t.burning_fuel > 0: td["burning_fuel"] = t.burning_fuel
				if t.temp_brittle_rounds > 0: td["temp_brittle_rounds"] = t.temp_brittle_rounds
				if t.temp_conductive_rounds > 0: td["temp_conductive_rounds"] = t.temp_conductive_rounds
				if t.is_water_source: td["is_water_source"] = true
				terrain_list.append(td)

			if c.surface != null:
				var s := c.surface
				var sd: Dictionary = {
					"pos": [x, y],
					"substance": SUB_TO_STR[s.substance],
					"phase": s.phase,
				}
				if s.spark != 0: sd["spark"] = s.spark
				if s.blight != 0: sd["blight"] = s.blight
				if s.substance == EWTypes.Substance.OIL and s.phase == 1: sd["fuel"] = s.fuel
				if s.substance == EWTypes.Substance.WATER and s.phase == -1: sd["ice_decay_pulses"] = s.ice_decay_pulses
				surface_list.append(sd)

			if c.air != null:
				var a := c.air
				var ad: Dictionary = {
					"pos": [x, y],
					"kind": AIR_TO_STR[a.kind],
					"lifespan": a.lifespan,
				}
				if a.spark != 0: ad["spark"] = a.spark
				if a.blight != 0: ad["blight"] = a.blight
				air_list.append(ad)

	var body_list: Array = []
	var bkeys := st.bodies.keys()
	bkeys.sort()
	for k in bkeys:
		var b: EWState.BodyEntity = st.bodies[k]
		var bd: Dictionary = {
			"id": b.id,
			"preset": b.archetype,
			"display_name": b.display_name,
			"short_code": b.short_code,
			"faction": FACTION_TO_STR[b.faction],
			"pos": [b.pos.x, b.pos.y],
			"hp": b.hp,
			"max_hp": b.max_hp,
			"armor": b.armor,
			"weight": WEIGHT_TO_STR[b.weight],
			"move_points": b.move_points,
			"traits": b.base_traits.keys(),
		}
		if not b.relic_ids.is_empty(): bd["relics"] = b.relic_ids.duplicate()
		if not b.skills.is_empty(): bd["skills"] = b.skills.duplicate()
		if b.is_objective: bd["is_objective"] = true
		if b.shatter_payload != "": bd["shatter_payload"] = b.shatter_payload
		if b.shatter_radius > 0: bd["shatter_radius"] = b.shatter_radius
		if b.death_payload != "": bd["death_payload"] = b.death_payload
		if b.solidifies_to_ice: bd["solidifies_to_ice"] = true
		if b.melts_to_water: bd["melts_to_water"] = true
		if include_runtime_state:
			if b.temp != 0: bd["temp"] = b.temp
			if b.chilled_rounds > 0: bd["chilled_rounds"] = b.chilled_rounds
			if b.burning_rounds > 0: bd["burning_rounds"] = b.burning_rounds
			if b.coating != EWTypes.Coating.NONE: bd["coating"] = COATING_TO_STR[b.coating]
			if b.coating_rounds > 0: bd["coating_rounds"] = b.coating_rounds
			if b.frozen: bd["frozen"] = true
			if b.rooted: bd["rooted"] = true
			if b.stunned: bd["stunned"] = true
			if b.staggered: bd["staggered"] = true
			if b.stagger_immune_rounds > 0: bd["stagger_immune_rounds"] = b.stagger_immune_rounds
			if b.brittle_rounds > 0: bd["brittle_rounds"] = b.brittle_rounds
			if b.temp_metallic_rounds > 0: bd["temp_metallic_rounds"] = b.temp_metallic_rounds
			if b.spark != 0: bd["spark"] = b.spark
			if b.blight != 0: bd["blight"] = b.blight
			if b.moved_this_turn: bd["moved_this_turn"] = true
			if b.acted_this_turn: bd["acted_this_turn"] = true
			if b.catalyst_used_this_turn: bd["catalyst_used_this_turn"] = true
			if b.free_wind_used: bd["free_wind_used"] = true
			if b.faction == EWTypes.Faction.HERO: bd["catalysts_left"] = b.catalysts_left
		body_list.append(bd)

	var intent_list: Array = []
	for it in st.intents:
		var idict: Dictionary = {
			"order": it.order,
			"enemy_id": it.enemy_id,
			"kind": INTENT_TO_STR[it.kind],
			"dir": DIR_TO_STR[it.dir],
			"damage": it.damage,
			"force": it.force,
			"range_tiles": it.range_tiles,
			"target_pos": [it.target_pos.x, it.target_pos.y],
			"rel_offset": [it.rel_offset.x, it.rel_offset.y],
			"desc": it.desc,
		}
		if it.cancelled:
			idict["cancelled"] = true
			idict["cancel_reason"] = it.cancel_reason
		intent_list.append(idict)

	var ow_list: Array = []
	for tp: Vector2i in st.overwatch_traps.keys():
		var td: Dictionary = st.overwatch_traps[tp]
		ow_list.append({
			"pos": [tp.x, tp.y], "caster_id": td.get("caster_id", ""),
			"verb": int(td.get("verb", 0)), "ttl": int(td.get("ttl", 1))
		})

	var sp_list: Array = []
	for sp in st.pending_spawns:
		var spd: Dictionary = {
			"pos": [sp.pos.x, sp.pos.y], "archetype": sp.archetype,
			"id": sp.id, "rounds_until": sp.rounds_until
		}
		if sp.hp_override > 0:
			spd["hp"] = sp.hp_override
		sp_list.append(spd)

	var wave_list: Array = []
	for w in st.wave_schedule:
		var ws_spawns: Array = []
		for raw_s in w.get("spawns", []):
			var spos: Vector2i = raw_s["pos"]
			var wd: Dictionary = {"pos": [spos.x, spos.y], "archetype": String(raw_s.get("archetype", "ARSONIST")), "id": String(raw_s.get("id", ""))}
			if int(raw_s.get("hp", -1)) > 0:
				wd["hp"] = int(raw_s["hp"])
			ws_spawns.append(wd)
		wave_list.append({"round": int(w.get("round", 2)), "spawns": ws_spawns})

	var out: Dictionary = {
		"schema_version": SCHEMA_VERSION,
		"meta": {
			"id": st.scenario_id if st.scenario_id != "" else "custom_level",
			"title": st.scenario_title if st.scenario_title != "" else "自訂沙盒關卡",
			"objective": st.objective_text if st.objective_text != "" else "殲滅全部敵人",
			"hint": st.hint_text,
			"max_rounds": st.max_rounds,
			"require_objective_alive": st.require_objective_alive,
		},
		"board": {
			"width": st.width,
			"height": st.height,
			"wind": DIR_TO_STR[st.wind],
			"flux": st.flux,
			"sequence_rank": st.sequence_rank,
			"law_rewrite_used": st.law_rewrite_used if include_runtime_state else false,
			"overwatch_used_this_turn": st.overwatch_used_this_turn if include_runtime_state else false,
			"ambient_temp": AMB_TO_STR[st.ambient_temp],
			"round": st.round if include_runtime_state else 1,
			"beat": st.beat if include_runtime_state else EWTypes.Beat.PLAYER,
			"game_status": st.game_status if include_runtime_state else "PLAYING",
			"status_reason": st.status_reason if include_runtime_state else "",
		},
		"config": st.config.to_dict(not include_runtime_state),
		"terrain": terrain_list,
		"surfaces": surface_list,
		"air": air_list,
		"bodies": body_list,
	}
	if not intent_list.is_empty():
		out["intents"] = intent_list
	if include_runtime_state and not ow_list.is_empty():
		out["overwatch_traps"] = ow_list
	if not sp_list.is_empty():
		out["pending_spawns"] = sp_list
	if not wave_list.is_empty():
		out["wave_schedule"] = wave_list
	return out


static func to_json_string(st: EWState, include_runtime_state: bool = true) -> String:
	return JSON.stringify(to_dict(st, include_runtime_state), "  ")


static func validate_dict(d: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var board: Dictionary = d.get("board", {})
	var w := int(board.get("width", 8))
	var h := int(board.get("height", 8))
	if w < 4 or w > 12 or h < 4 or h > 12:
		errors.append("board width/height must be in 4..12 (got %dx%d)" % [w, h])
	var wind_s := String(board.get("wind", "CALM")).to_upper()
	if not STR_TO_DIR.has(wind_s):
		errors.append("unknown wind direction: " + wind_s)
	var amb_s := String(board.get("ambient_temp", "TEMPERATE")).to_upper()
	if not STR_TO_AMB.has(amb_s):
		errors.append("unknown ambient_temp: " + amb_s)
	if board.has("sequence_rank"):
		var sr := int(board["sequence_rank"])
		if sr < 5 or sr > 9:
			errors.append("sequence_rank out of range 5..9: %d" % sr)

	var wall_set: Dictionary = {}
	var pit_set: Dictionary = {}
	for td in d.get("terrain", []):
		if not (td is Dictionary) or not td.has("pos"):
			errors.append("terrain entry missing pos")
			continue
		var p := _arr_to_vec2i(td["pos"])
		if p.x < 0 or p.x >= w or p.y < 0 or p.y >= h:
			errors.append("terrain pos out of bounds: %s" % p)
		var ks := String(td.get("kind", "FLOOR")).to_upper()
		if not STR_TO_TERRAIN.has(ks):
			errors.append("unknown terrain kind: " + ks)
		elif ks == "WALL":
			wall_set[p] = true
		elif ks == "PIT":
			pit_set[p] = true
		if td.has("material"):
			var ms := String(td["material"]).to_upper()
			if not STR_TO_MAT.has(ms):
				errors.append("unknown terrain material: " + ms)

	for sd in d.get("surfaces", []):
		if not (sd is Dictionary) or not sd.has("pos"):
			errors.append("surface entry missing pos")
			continue
		var p := _arr_to_vec2i(sd["pos"])
		if p.x < 0 or p.x >= w or p.y < 0 or p.y >= h:
			errors.append("surface pos out of bounds: %s" % p)
		elif wall_set.has(p) or pit_set.has(p):
			errors.append("surface placed inside WALL/PIT at %s" % p)
		var subs := String(sd.get("substance", "WATER")).to_upper()
		if not STR_TO_SUB.has(subs):
			errors.append("unknown surface substance: " + subs)
		else:
			var ph := int(sd.get("phase", 0))
			if subs == "WATER" and (ph < -1 or ph > 0):
				errors.append("invalid WATER phase %d at %s (expected -1..0)" % [ph, p])
			elif subs == "OIL" and (ph < -1 or ph > 1):
				errors.append("invalid OIL phase %d at %s (expected -1..1)" % [ph, p])

	for ad in d.get("air", []):
		if not (ad is Dictionary) or not ad.has("pos"):
			errors.append("air entry missing pos")
			continue
		var p := _arr_to_vec2i(ad["pos"])
		if p.x < 0 or p.x >= w or p.y < 0 or p.y >= h:
			errors.append("air pos out of bounds: %s" % p)
		elif wall_set.has(p):
			errors.append("air placed inside WALL at %s" % p)
		var aks := String(ad.get("kind", "VAPOR")).to_upper()
		if not STR_TO_AIR.has(aks):
			errors.append("unknown air kind: " + aks)

	for sp in d.get("pending_spawns", []):
		if not (sp is Dictionary) or not sp.has("pos"):
			errors.append("pending_spawn missing pos")
			continue
		var p := _arr_to_vec2i(sp["pos"])
		if p.x < 0 or p.x >= w or p.y < 0 or p.y >= h:
			errors.append("pending_spawn pos out of bounds: %s" % p)
		var arch := String(sp.get("archetype", "ARSONIST"))
		if not EWTypes.ENEMIES.has(arch):
			errors.append("unknown pending_spawn archetype: " + arch)

	for raw_w in d.get("wave_schedule", []):
		if not (raw_w is Dictionary):
			errors.append("wave_schedule entry must be object")
			continue
		for rs in raw_w.get("spawns", []):
			if not (rs is Dictionary) or not rs.has("pos"):
				errors.append("wave_schedule spawn missing pos")
				continue
			var wp := _arr_to_vec2i(rs["pos"])
			if wp.x < 0 or wp.x >= w or wp.y < 0 or wp.y >= h:
				errors.append("wave_schedule spawn pos out of bounds: %s" % wp)
			var warch := String(rs.get("archetype", "ARSONIST"))
			if not EWTypes.ENEMIES.has(warch):
				errors.append("unknown wave_schedule archetype: " + warch)

	for ow in d.get("overwatch_traps", []):
		if not (ow is Dictionary) or not ow.has("pos"):
			errors.append("overwatch_trap missing pos")
			continue
		var op := _arr_to_vec2i(ow["pos"])
		if op.x < 0 or op.x >= w or op.y < 0 or op.y >= h:
			errors.append("overwatch_trap pos out of bounds: %s" % op)
		elif wall_set.has(op) or pit_set.has(op):
			errors.append("overwatch_trap placed inside WALL/PIT at %s" % op)

	for idict in d.get("intents", []):
		if not (idict is Dictionary):
			errors.append("intent entry must be object")
			continue
		var iks := String(idict.get("kind", "MELEE_LINE")).to_upper()
		if not STR_TO_INTENT.has(iks):
			errors.append("unknown intent kind: " + iks)
		var ids := String(idict.get("dir", "N")).to_upper()
		if not STR_TO_DIR.has(ids):
			errors.append("unknown intent dir: " + ids)

	if d.has("config"):
		if not (d["config"] is Dictionary):
			errors.append("config must be a JSON object")
		else:
			var cfg_d: Dictionary = d["config"]
			for ck in cfg_d.keys():
				if not EWConfig.has_key(String(ck)):
					errors.append("unknown config key: " + String(ck))

	var body_pos_set: Dictionary = {}
	var body_id_set: Dictionary = {}
	for bd in d.get("bodies", []):
		if not (bd is Dictionary) or not bd.has("pos"):
			errors.append("body entry missing pos")
			continue
		var p := _arr_to_vec2i(bd["pos"])
		if p.x < 0 or p.x >= w or p.y < 0 or p.y >= h:
			errors.append("body pos out of bounds: %s" % p)
		if wall_set.has(p) or pit_set.has(p):
			errors.append("body placed inside WALL/PIT at %s" % p)
		if body_pos_set.has(p):
			errors.append("duplicate body coordinate at %s" % p)
		body_pos_set[p] = true
		var cid := String(bd.get("id", ""))
		if cid != "":
			if body_id_set.has(cid):
				errors.append("duplicate body id: " + cid)
			body_id_set[cid] = true
		var preset := String(bd.get("preset", ""))
		if preset != "" and preset != "CUSTOM" and not is_known_preset(preset) and not bd.has("faction") and not bd.has("hp"):
			errors.append("unknown body preset: " + preset)
		if bd.has("faction") and not STR_TO_FACTION.has(String(bd["faction"]).to_upper()):
			errors.append("unknown body faction: " + String(bd["faction"]))
		if bd.has("weight") and not STR_TO_WEIGHT.has(String(bd["weight"]).to_upper()):
			errors.append("unknown body weight: " + String(bd["weight"]))
		if bd.has("coating") and not STR_TO_COATING.has(String(bd["coating"]).to_upper()):
			errors.append("unknown body coating: " + String(bd["coating"]))
		for sk in bd.get("skills", []):
			if not EWTypes.SKILLS.has(String(sk)):
				errors.append("unknown skill id: " + String(sk))
		for rid in bd.get("relics", []):
			if not EWTypes.RELICS.has(String(rid)):
				errors.append("unknown relic id: " + String(rid))

	return {"valid": errors.is_empty(), "errors": errors}


static func from_dict(d: Dictionary, auto_telegraph_if_missing: bool = true) -> Dictionary:
	var val := validate_dict(d)
	if not val["valid"]:
		return {"valid": false, "state": null, "errors": val["errors"]}

	var st := EWState.new()
	var meta: Dictionary = d.get("meta", {})
	var board: Dictionary = d.get("board", {})
	var w := int(board.get("width", 8))
	var h := int(board.get("height", 8))
	st.init_empty(w, h)

	st.scenario_id = String(meta.get("id", "custom_level"))
	st.scenario_title = String(meta.get("title", "自訂關卡"))
	st.objective_text = String(meta.get("objective", "殲滅全部敵人"))
	st.hint_text = String(meta.get("hint", ""))
	st.max_rounds = int(meta.get("max_rounds", 0))
	st.require_objective_alive = bool(meta.get("require_objective_alive", false))

	st.wind = STR_TO_DIR.get(String(board.get("wind", "CALM")).to_upper(), EWTypes.Dir.NONE)
	st.ambient_temp = STR_TO_AMB.get(String(board.get("ambient_temp", "TEMPERATE")).to_upper(), EWTypes.AmbientTemp.TEMPERATE)
	st.config = EWConfig.from_dict(d.get("config", {}))
	st.flux = clampi(int(board.get("flux", 1)), 0, st.config.max_flux)
	st.sequence_rank = clampi(int(board.get("sequence_rank", 8)), 5, 9)
	st.law_rewrite_used = bool(board.get("law_rewrite_used", false))
	st.overwatch_used_this_turn = bool(board.get("overwatch_used_this_turn", false))
	st.round = maxi(1, int(board.get("round", 1)))
	st.beat = int(board.get("beat", EWTypes.Beat.PLAYER))
	st.game_status = String(board.get("game_status", "PLAYING"))
	st.status_reason = String(board.get("status_reason", ""))

	for td in d.get("terrain", []):
		var p := _arr_to_vec2i(td["pos"])
		var t := st.cell_at(p).terrain
		t.kind = STR_TO_TERRAIN.get(String(td.get("kind", "FLOOR")).to_upper(), EWTypes.TerrainKind.FLOOR)
		if td.has("elevation"):
			t.elevation = int(td["elevation"])
		else:
			t.elevation = 0 if t.kind == EWTypes.TerrainKind.PIT else (2 if t.kind == EWTypes.TerrainKind.WALL else 1)
		t.material = STR_TO_MAT.get(String(td.get("material", "STONE")).to_upper(), EWTypes.TerrainMaterial.STONE)
		t.durability = int(td.get("durability", -1))
		t.burning_fuel = int(td.get("burning_fuel", 0))
		t.temp_brittle_rounds = int(td.get("temp_brittle_rounds", 0))
		t.temp_conductive_rounds = int(td.get("temp_conductive_rounds", 0))
		t.is_water_source = bool(td.get("is_water_source", false))

	for sd in d.get("surfaces", []):
		var p := _arr_to_vec2i(sd["pos"])
		var s := EWState.SurfaceLayer.new()
		s.substance = STR_TO_SUB.get(String(sd.get("substance", "WATER")).to_upper(), EWTypes.Substance.WATER)
		s.phase = int(sd.get("phase", 0))
		s.spark = clampi(int(sd.get("spark", 0)), 0, 1)
		s.blight = clampi(int(sd.get("blight", 0)), 0, 1)
		s.fuel = int(sd.get("fuel", st.config.blaze_fuel))
		s.ice_decay_pulses = int(sd.get("ice_decay_pulses", st.config.ice_decay_pulses))
		st.cell_at(p).surface = s

	for ad in d.get("air", []):
		var p := _arr_to_vec2i(ad["pos"])
		var a := EWState.AirLayer.new()
		a.kind = STR_TO_AIR.get(String(ad.get("kind", "VAPOR")).to_upper(), EWTypes.AirKind.VAPOR)
		a.spark = clampi(int(ad.get("spark", 0)), 0, 1) if a.kind == EWTypes.AirKind.VAPOR else 0
		a.blight = clampi(int(ad.get("blight", 0)), 0, 1) if a.kind == EWTypes.AirKind.VAPOR else 0
		a.lifespan = int(ad.get("lifespan", st.config.vapor_lifespan if a.kind == EWTypes.AirKind.VAPOR else st.config.smoke_lifespan))
		st.cell_at(p).air = a

	for bd in d.get("bodies", []):
		var p := _arr_to_vec2i(bd["pos"])
		var preset := String(bd.get("preset", ""))
		var cid := String(bd.get("id", ""))
		var b: EWState.BodyEntity = create_preset_body(preset, p, cid) if preset != "" else null
		if b == null:
			b = EWState.BodyEntity.new()
			b.id = cid if cid != "" else "body_%d_%d" % [p.x, p.y]
			b.archetype = preset if preset != "" else "CUSTOM"
			b.pos = p
		if bd.has("display_name"): b.display_name = String(bd["display_name"])
		if bd.has("short_code"): b.short_code = String(bd["short_code"])
		if bd.has("faction"): b.faction = STR_TO_FACTION.get(String(bd["faction"]).to_upper(), b.faction)
		if bd.has("max_hp"): b.max_hp = int(bd["max_hp"])
		if bd.has("hp"):
			b.hp = int(bd["hp"])
			if not bd.has("max_hp"): b.max_hp = maxi(b.max_hp, b.hp)
		if bd.has("armor"): b.armor = clampi(int(bd["armor"]), 0, st.config.max_armor)
		if bd.has("weight"): b.weight = STR_TO_WEIGHT.get(String(bd["weight"]).to_upper(), b.weight)
		if bd.has("move_points"): b.move_points = int(bd["move_points"])
		if bd.has("traits"):
			b.base_traits.clear()
			for tk in bd["traits"]:
				b.base_traits[String(tk)] = true
		if bd.has("relics"):
			b.relic_ids.clear()
			for rk in bd["relics"]:
				var rks := String(rk)
				b.relic_ids.append(rks)
				if not bd.has("armor") and EWTypes.RELICS.has(rks):
					b.armor = mini(st.config.max_armor, b.armor + int(EWTypes.RELICS[rks].get("armor_bonus", 0)))
		if bd.has("skills"):
			b.skills.clear()
			for sk in bd["skills"]:
				b.skills.append(String(sk))
		if bd.has("is_objective"): b.is_objective = bool(bd["is_objective"])
		if bd.has("shatter_payload"): b.shatter_payload = String(bd["shatter_payload"])
		if bd.has("shatter_radius"): b.shatter_radius = int(bd["shatter_radius"])
		if bd.has("death_payload"): b.death_payload = String(bd["death_payload"])
		if bd.has("solidifies_to_ice"): b.solidifies_to_ice = bool(bd["solidifies_to_ice"])
		if bd.has("melts_to_water"): b.melts_to_water = bool(bd["melts_to_water"])
		if bd.has("temp"): b.temp = int(bd["temp"])
		if bd.has("chilled_rounds"): b.chilled_rounds = int(bd["chilled_rounds"])
		if bd.has("burning_rounds"): b.burning_rounds = int(bd["burning_rounds"])
		if bd.has("coating"):
			b.coating = STR_TO_COATING.get(String(bd["coating"]).to_upper(), EWTypes.Coating.NONE)
			b.coating_rounds = int(bd.get("coating_rounds", st.config.coating_duration))
		elif bd.has("wet_rounds") and int(bd["wet_rounds"]) > 0:
			b.coating = EWTypes.Coating.WET
			b.coating_rounds = int(bd["wet_rounds"])
		if bd.has("frozen"): b.frozen = bool(bd["frozen"])
		if bd.has("rooted"): b.rooted = bool(bd["rooted"])
		if bd.has("stunned"): b.stunned = bool(bd["stunned"])
		if bd.has("staggered"): b.staggered = bool(bd["staggered"])
		if bd.has("stagger_immune_rounds"): b.stagger_immune_rounds = int(bd["stagger_immune_rounds"])
		if bd.has("brittle_rounds"): b.brittle_rounds = int(bd["brittle_rounds"])
		if bd.has("temp_metallic_rounds"): b.temp_metallic_rounds = int(bd["temp_metallic_rounds"])
		if bd.has("spark"): b.spark = clampi(int(bd["spark"]), 0, 1)
		if bd.has("blight"): b.blight = clampi(int(bd["blight"]), 0, 2)
		if bd.has("moved_this_turn"): b.moved_this_turn = bool(bd["moved_this_turn"])
		if bd.has("acted_this_turn"): b.acted_this_turn = bool(bd["acted_this_turn"])
		if bd.has("catalyst_used_this_turn"): b.catalyst_used_this_turn = bool(bd["catalyst_used_this_turn"])
		if bd.has("free_wind_used"): b.free_wind_used = bool(bd["free_wind_used"])
		if bd.has("catalysts_left"): b.catalysts_left = int(bd["catalysts_left"])
		st.add_body(b)

	for ow in d.get("overwatch_traps", []):
		var tp := _arr_to_vec2i(ow["pos"])
		if st.in_bounds(tp):
			st.overwatch_traps[tp] = {
				"caster_id": String(ow.get("caster_id", "")),
				"verb": int(ow.get("verb", 0)),
				"ttl": int(ow.get("ttl", st.config.overwatch_duration))
			}

	for raw_sp in d.get("pending_spawns", []):
		var sp := EWState.SpawnTelegraph.new()
		sp.pos = _arr_to_vec2i(raw_sp["pos"])
		sp.archetype = String(raw_sp.get("archetype", "ARSONIST"))
		sp.id = String(raw_sp.get("id", ""))
		sp.hp_override = int(raw_sp.get("hp", -1))
		sp.rounds_until = maxi(1, int(raw_sp.get("rounds_until", 1)))
		if st.in_bounds(sp.pos):
			st.pending_spawns.append(sp)

	for raw_w in d.get("wave_schedule", []):
		var sp_arr: Array = []
		for rs in raw_w.get("spawns", []):
			sp_arr.append({
				"pos": _arr_to_vec2i(rs["pos"]),
				"archetype": String(rs.get("archetype", "ARSONIST")),
				"id": String(rs.get("id", "")),
				"hp": int(rs.get("hp", -1)),
			})
		st.wave_schedule.append({"round": int(raw_w.get("round", 2)), "spawns": sp_arr})

	if d.has("intents"):
		for idict in d["intents"]:
			var it := EWState.EnemyIntent.new()
			it.order = int(idict.get("order", st.intents.size() + 1))
			it.enemy_id = String(idict.get("enemy_id", ""))
			it.kind = STR_TO_INTENT.get(String(idict.get("kind", "MELEE_LINE")).to_upper(), EWTypes.IntentKind.MELEE_LINE)
			it.dir = STR_TO_DIR.get(String(idict.get("dir", "N")).to_upper(), EWTypes.Dir.N)
			it.damage = int(idict.get("damage", 2))
			it.force = int(idict.get("force", 0))
			it.range_tiles = int(idict.get("range_tiles", 1))
			if idict.has("target_pos"): it.target_pos = _arr_to_vec2i(idict["target_pos"])
			if idict.has("rel_offset"): it.rel_offset = _arr_to_vec2i(idict["rel_offset"])
			it.desc = String(idict.get("desc", ""))
			it.cancelled = bool(idict.get("cancelled", false))
			it.cancel_reason = String(idict.get("cancel_reason", ""))
			st.intents.append(it)
	elif auto_telegraph_if_missing and not st.get_enemies().is_empty():
		EWAI.generate_telegraphs(st)

	return {"valid": true, "state": st, "errors": []}


static func from_json_string(json_text: String, auto_telegraph_if_missing: bool = true) -> Dictionary:
	var parsed = JSON.parse_string(json_text)
	if not (parsed is Dictionary):
		return {"valid": false, "state": null, "errors": ["Invalid JSON object"]}
	return from_dict(parsed, auto_telegraph_if_missing)


# ==============================================================================
# PURE VERSIONED RUN SAVE & DETERMINISTIC COMMAND REPLAY CODECS (ZERO I/O)
# ==============================================================================

static func deserialize_cmd(raw_cmd: Dictionary) -> Dictionary:
	var out: Dictionary = raw_cmd.duplicate(true)
	if out.has("type"):
		out["type"] = String(out["type"]).strip_edges().to_upper()
	if out.has("skill_id") and out["skill_id"] is String:
		out["skill_id"] = String(out["skill_id"]).strip_edges().to_upper()
	if out.has("target"):
		var tv: Variant = out["target"]
		if tv is Array:
			var ta: Array = tv
			out["target"] = Vector2i(int(ta[0]), int(ta[1])) if ta.size() >= 2 else Vector2i(-1, -1)
		elif tv is Dictionary:
			var td: Dictionary = tv
			out["target"] = Vector2i(int(td.get("x", -1)), int(td.get("y", -1)))
	if out.has("dir"):
		var dv: Variant = out["dir"]
		if dv is String:
			out["dir"] = int(STR_TO_DIR.get(String(dv).strip_edges().to_upper(), EWTypes.Dir.NONE))
		else:
			out["dir"] = int(dv)
	if out.has("law_kind"):
		var lv: Variant = out["law_kind"]
		if lv is String:
			var lk_s := String(lv).strip_edges().to_upper()
			if STR_TO_LAW.has(lk_s):
				out["law_kind"] = int(STR_TO_LAW[lk_s])
			elif lk_s.is_valid_int():
				out["law_kind"] = lk_s.to_int()
			else:
				out["law_kind"] = EWTypes.LawKind.CONDUCTIVE
		else:
			out["law_kind"] = int(lv)
	return out


static func run_save_to_dict(
	campaign_dict: Dictionary,
	current_state: EWState,
	stage_initial_dict: Dictionary = {},
	command_log: Array = []
) -> Dictionary:
	var norm_cmds: Array = []
	for raw_c in command_log:
		if raw_c is Dictionary:
			norm_cmds.append(serialize_cmd(raw_c as Dictionary))
	return {
		"schema_version": RUN_SAVE_SCHEMA_VERSION,
		"kind": "ew_run_save",
		"campaign": campaign_dict.duplicate(true),
		"state": to_dict(current_state, true),
		"state_hash_hex": current_state.compute_hash_hex(),
		"stage_initial": stage_initial_dict.duplicate(true) if not stage_initial_dict.is_empty() else to_dict(current_state, true),
		"command_log": norm_cmds,
	}


static func run_save_from_dict(data: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	if String(data.get("kind", "ew_run_save")) != "ew_run_save":
		errors.append("Unexpected run save kind: " + String(data.get("kind", "")))
	var sv := int(data.get("schema_version", 0))
	if sv != RUN_SAVE_SCHEMA_VERSION:
		errors.append("Unsupported run save schema_version: %d (expected %d)" % [sv, RUN_SAVE_SCHEMA_VERSION])
	if not (data.get("campaign") is Dictionary):
		errors.append("Missing campaign object in run save")
	if not (data.get("state") is Dictionary):
		errors.append("Missing state object in run save")
	if not errors.is_empty():
		return {"valid": false, "errors": errors}
	var st_res := from_dict(data["state"] as Dictionary, false)
	if not bool(st_res.get("valid", false)):
		return {"valid": false, "errors": st_res.get("errors", ["Invalid battle state in run save"])}
	var st: EWState = st_res["state"]
	var actual_hex := st.compute_hash_hex()
	var expected_hex := String(data.get("state_hash_hex", ""))
	var hash_ok := expected_hex == "" or expected_hex == actual_hex
	if not hash_ok:
		errors.append("Run save state_hash_hex mismatch: expected %s got %s" % [expected_hex, actual_hex])
		return {"valid": false, "errors": errors, "hash_match": false, "state_hash_hex": actual_hex}
	var cmds_raw: Variant = data.get("command_log", [])
	var cmds: Array = cmds_raw.duplicate(true) if cmds_raw is Array else []
	var init_raw: Variant = data.get("stage_initial", {})
	var stage_init: Dictionary = init_raw.duplicate(true) if init_raw is Dictionary else {}
	return {
		"valid": true,
		"errors": [],
		"hash_match": hash_ok,
		"state_hash_hex": actual_hex,
		"campaign_dict": (data["campaign"] as Dictionary).duplicate(true),
		"state": st,
		"stage_initial": stage_init,
		"command_log": cmds,
	}


static func replay_to_dict(
	initial_state_or_dict: Variant,
	commands: Array,
	final_state: EWState = null,
	meta: Dictionary = {}
) -> Dictionary:
	var init_dict: Dictionary = {}
	var init_hex := ""
	if initial_state_or_dict is EWState:
		var ist: EWState = initial_state_or_dict
		init_dict = to_dict(ist, true)
		init_hex = ist.compute_hash_hex()
	elif initial_state_or_dict is Dictionary:
		init_dict = (initial_state_or_dict as Dictionary).duplicate(true)
		var parsed := from_dict(init_dict, false)
		if bool(parsed.get("valid", false)):
			init_hex = (parsed["state"] as EWState).compute_hash_hex()
	var norm_cmds: Array = []
	for raw_c in commands:
		if raw_c is Dictionary:
			norm_cmds.append(serialize_cmd(raw_c as Dictionary))
	var out: Dictionary = {
		"schema_version": REPLAY_SCHEMA_VERSION,
		"kind": "ew_replay",
		"meta": meta.duplicate(true),
		"initial_state": init_dict,
		"initial_hash_hex": init_hex,
		"commands": norm_cmds,
	}
	if final_state != null:
		out["expected_final_hash_hex"] = final_state.compute_hash_hex()
		out["expected_status"] = final_state.game_status
		out["expected_round"] = final_state.round
	return out


static func verify_replay_dict(replay_data: Dictionary) -> Dictionary:
	## Pure deterministic verifier for both ew_replay and ew_run_save envelopes.
	var kind := String(replay_data.get("kind", "ew_replay"))
	var init_raw: Variant = replay_data.get("stage_initial") if kind == "ew_run_save" else replay_data.get("initial_state")
	var cmds_raw: Variant = replay_data.get("command_log") if kind == "ew_run_save" else replay_data.get("commands")
	var expected_hex := String(
		replay_data.get("state_hash_hex", "") if kind == "ew_run_save" else replay_data.get("expected_final_hash_hex", "")
	)
	if not (init_raw is Dictionary):
		return {"ok": false, "valid": false, "hash_match": false, "errors": ["Missing initial_state/stage_initial object"]}
	if not (cmds_raw is Array):
		return {"ok": false, "valid": false, "hash_match": false, "errors": ["Missing commands/command_log array"]}
	var loaded := from_dict(init_raw as Dictionary, true)
	if not bool(loaded.get("valid", false)):
		return {"ok": false, "valid": false, "hash_match": false, "errors": loaded.get("errors", ["Invalid initial state"])}
	var st: EWState = loaded["state"]
	var init_hex := st.compute_hash_hex()
	var exp_init := String(replay_data.get("initial_hash_hex", ""))
	var errors: Array[String] = []
	if exp_init != "" and exp_init != init_hex:
		errors.append("initial_hash_hex mismatch: expected %s got %s" % [exp_init, init_hex])
	var steps_run := 0
	for i in range((cmds_raw as Array).size()):
		var raw_c: Variant = (cmds_raw as Array)[i]
		if not (raw_c is Dictionary):
			errors.append("Command #%d is not an object" % i)
			break
		var cmd := deserialize_cmd(raw_c as Dictionary)
		var res := EWSim.simulate(st, cmd)
		if not bool(res.get("valid", false)):
			errors.append("Command #%d (%s) rejected [%s]: %s" % [
				i, String(cmd.get("type", "")), String(res.get("error_code", "")), String(res.get("error", ""))
			])
			break
		st = res["state"]
		steps_run += 1
	var final_hex := st.compute_hash_hex()
	var hash_match := expected_hex == "" or expected_hex == final_hex
	if not hash_match:
		errors.append("final_hash_hex mismatch: expected %s got %s" % [expected_hex, final_hex])
	var ok := errors.is_empty() and hash_match
	return {
		"ok": ok,
		"valid": ok,
		"kind": kind,
		"steps_run": steps_run,
		"command_count": (cmds_raw as Array).size(),
		"initial_hash_hex": init_hex,
		"final_hash_hex": final_hex,
		"expected_final_hash_hex": expected_hex,
		"hash_match": hash_match,
		"final_status": st.game_status,
		"final_round": st.round,
		"errors": errors,
		"final_state": st,
	}


static func to_ascii(st: EWState) -> String:
	var lines: PackedStringArray = []
	lines.append("=== %s | R%d | Seq%d | %s | Wind:%s | Flux:%d/%d | Status:%s ===" % [
		st.scenario_title, st.round, st.sequence_rank, AMB_TO_STR.get(st.ambient_temp, "TEMPERATE"),
		DIR_TO_STR[st.wind], st.flux, st.config.max_flux, st.game_status
	])
	var hdr := "   "
	for x in range(st.width):
		hdr += " %d  " % x
	lines.append(hdr)
	for y in range(st.height):
		var row := "%d: " % y
		for x in range(st.width):
			var p := Vector2i(x, y)
			var c := st.cell_at(p)
			var b := st.body_at(p)
			var tok := "..."
			if b != null:
				var pfx := "H" if b.faction == EWTypes.Faction.HERO else ("E" if b.faction == EWTypes.Faction.ENEMY else "P")
				tok = pfx + b.short_code
			elif c.terrain.kind == EWTypes.TerrainKind.WALL:
				tok = "###"
			elif c.terrain.kind == EWTypes.TerrainKind.PIT:
				tok = "XXX"
			elif st.find_pending_spawn_at(p) != null:
				tok = "!SP"
			elif st.overwatch_traps.has(p):
				tok = "+OW"
			elif c.surface != null:
				if c.surface.substance == EWTypes.Substance.WATER:
					if c.surface.phase == -1:
						tok = "I*" if c.surface.spark == 1 else "ICE"
					else:
						tok = "W*" if c.surface.spark == 1 else ("W!" if c.surface.blight == 1 else "~~~")
				else:
					tok = "FIR" if c.surface.phase == 1 else ("WAX" if c.surface.phase == -1 else "OIL")
			elif c.terrain.kind == EWTypes.TerrainKind.BRIDGE:
				tok = "==="
			elif c.terrain.elevation >= 2:
				tok = "^2^"
			if c.air != null and b == null:
				tok = tok.substr(0, 2) + ("v" if c.air.kind == EWTypes.AirKind.VAPOR else "s")
			row += "%-3s " % tok
		lines.append(row)

	lines.append("-- Bodies --")
	var bkeys := st.bodies.keys()
	bkeys.sort()
	for k in bkeys:
		var b: EWState.BodyEntity = st.bodies[k]
		var rel_txt := (" Relics:%s" % ",".join(b.relic_ids)) if not b.relic_ids.is_empty() else ""
		var turn_txt := (" [M:%d A:%d C:%d/%d]" % [
			int(not b.moved_this_turn), int(not b.acted_this_turn), int(not b.catalyst_used_this_turn), b.catalysts_left
		]) if b.faction == EWTypes.Faction.HERO else ""
		lines.append("  %s (%s) @(%d,%d) HP:%d/%d Arm:%d Coat:%s Sp:%d Bl:%d Ch:%d Br:%d Stun:%s Frz:%s Rt:%s%s%s" % [
			b.id, b.display_name, b.pos.x, b.pos.y, b.hp, b.max_hp, b.armor,
			COATING_TO_STR[EWState.get_effective_coating(b)], b.spark, b.blight,
			b.chilled_rounds, b.brittle_rounds, str(b.stunned), str(b.frozen), str(b.rooted), rel_txt, turn_txt
		])
	if not st.intents.is_empty():
		lines.append("-- Intents --")
		for it in st.intents:
			var pv := EWQueries.compute_intent_preview(st, it)
			lines.append("  #%d %s: %s [active=%s tiles=%s]" % [it.order, it.enemy_id, it.desc, str(pv["active"]), str(pv["tiles"])])
	if not st.pending_spawns.is_empty():
		lines.append("-- Pending Spawns --")
		for sp in st.pending_spawns:
			lines.append("  @(%d,%d) %s in %dR (blocked=%s)" % [
				sp.pos.x, sp.pos.y, sp.archetype, sp.rounds_until, str(st.body_at(sp.pos) != null)
			])
	if not st.overwatch_traps.is_empty():
		lines.append("-- Overwatch Traps --")
		for tp: Vector2i in st.overwatch_traps.keys():
			var td: Dictionary = st.overwatch_traps[tp]
			lines.append("  @(%d,%d) verb=%s ttl=%d caster=%s" % [
				tp.x, tp.y, EWTypes.VERB_NAMES.get(int(td.get("verb", 0)), "?"), int(td.get("ttl", 1)), String(td.get("caster_id", ""))
			])
	return "\n".join(lines)


static func serialize_value(val: Variant) -> Variant:
	if val is Vector2i:
		var v: Vector2i = val
		return [v.x, v.y]
	if val is Vector2:
		var vf: Vector2 = val
		return [vf.x, vf.y]
	if val is Array:
		var out_a: Array = []
		for item in val:
			out_a.append(serialize_value(item))
		return out_a
	if val is Dictionary:
		var out_d: Dictionary = {}
		for k in val.keys():
			out_d[String(k)] = serialize_value(val[k])
		return out_d
	return val


static func serialize_events(events: Array) -> Array:
	var out: Array = []
	for ev in events:
		out.append(serialize_value(ev))
	return out


static func serialize_cmd(cmd: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k in cmd.keys():
		var ks := String(k)
		var v: Variant = cmd[k]
		if ks == "target" and v is Vector2i:
			var tv: Vector2i = v
			out["target"] = [tv.x, tv.y]
		elif ks == "dir" and v is int:
			out["dir"] = String(DIR_TO_STR.get(int(v), "CALM"))
		elif ks == "law_kind" and v is int:
			out["law_kind"] = String(LAW_TO_STR.get(int(v), "CONDUCTIVE"))
		else:
			out[ks] = serialize_value(v)
	return out


static func _surface_sig(s: EWState.SurfaceLayer) -> String:
	if s == null:
		return "NONE"
	return "%s(p=%d,sp=%d,bl=%d)" % [SUB_TO_STR[s.substance], s.phase, s.spark, s.blight]


static func _air_sig(a: EWState.AirLayer) -> String:
	if a == null:
		return "NONE"
	return "%s(sp=%d,bl=%d,life=%d)" % [AIR_TO_STR[a.kind], a.spark, a.blight, a.lifespan]


static func _terrain_sig(t: EWState.TerrainLayer) -> String:
	return "%s(e=%d,m=%s,d=%d,bf=%d,tc=%d,tb=%d)" % [
		TERRAIN_TO_STR[t.kind], t.elevation, MAT_TO_STR[t.material],
		t.durability, t.burning_fuel, t.temp_conductive_rounds, t.temp_brittle_rounds
	]


static func compute_state_diff(before: EWState, after: EWState) -> Dictionary:
	var bodies_damaged: Array = []
	var bodies_healed: Array = []
	var bodies_moved: Array = []
	var bodies_killed: Array = []
	var bodies_spawned: Array = []
	var body_status_changes: Array = []

	var old_keys := before.bodies.keys()
	old_keys.sort()
	for bid in old_keys:
		var ob: EWState.BodyEntity = before.bodies[bid]
		if not after.bodies.has(bid):
			bodies_killed.append({
				"id": ob.id, "faction": FACTION_TO_STR[ob.faction],
				"archetype": ob.archetype, "pos": [ob.pos.x, ob.pos.y], "hp_before": ob.hp
			})
			continue
		var nb: EWState.BodyEntity = after.bodies[bid]
		if nb.hp < ob.hp:
			bodies_damaged.append({
				"id": ob.id, "faction": FACTION_TO_STR[ob.faction],
				"hp_before": ob.hp, "hp_after": nb.hp, "delta": nb.hp - ob.hp
			})
		elif nb.hp > ob.hp:
			bodies_healed.append({
				"id": ob.id, "faction": FACTION_TO_STR[ob.faction],
				"hp_before": ob.hp, "hp_after": nb.hp, "delta": nb.hp - ob.hp
			})
		if nb.pos != ob.pos:
			bodies_moved.append({
				"id": ob.id, "from": [ob.pos.x, ob.pos.y], "to": [nb.pos.x, nb.pos.y]
			})
		var changes: Dictionary = {}
		if nb.armor != ob.armor: changes["armor"] = [ob.armor, nb.armor]
		if nb.spark != ob.spark: changes["spark"] = [ob.spark, nb.spark]
		if nb.blight != ob.blight: changes["blight"] = [ob.blight, nb.blight]
		if nb.frozen != ob.frozen: changes["frozen"] = [ob.frozen, nb.frozen]
		if nb.stunned != ob.stunned: changes["stunned"] = [ob.stunned, nb.stunned]
		if nb.rooted != ob.rooted: changes["rooted"] = [ob.rooted, nb.rooted]
		if nb.staggered != ob.staggered: changes["staggered"] = [ob.staggered, nb.staggered]
		if nb.brittle_rounds != ob.brittle_rounds: changes["brittle_rounds"] = [ob.brittle_rounds, nb.brittle_rounds]
		if nb.burning_rounds != ob.burning_rounds: changes["burning_rounds"] = [ob.burning_rounds, nb.burning_rounds]
		if nb.chilled_rounds != ob.chilled_rounds: changes["chilled_rounds"] = [ob.chilled_rounds, nb.chilled_rounds]
		if nb.temp_metallic_rounds != ob.temp_metallic_rounds:
			changes["temp_metallic_rounds"] = [ob.temp_metallic_rounds, nb.temp_metallic_rounds]
		var oc := EWState.get_effective_coating(ob)
		var nc := EWState.get_effective_coating(nb)
		if oc != nc:
			changes["coating"] = [COATING_TO_STR[oc], COATING_TO_STR[nc]]
		if not changes.is_empty():
			body_status_changes.append({"id": ob.id, "changes": changes})

	var new_keys := after.bodies.keys()
	new_keys.sort()
	for bid in new_keys:
		if not before.bodies.has(bid):
			var nb: EWState.BodyEntity = after.bodies[bid]
			bodies_spawned.append({
				"id": nb.id, "faction": FACTION_TO_STR[nb.faction],
				"archetype": nb.archetype, "pos": [nb.pos.x, nb.pos.y], "hp": nb.hp
			})

	var surface_changes: Array = []
	var air_changes: Array = []
	var terrain_changes: Array = []
	for y in range(mini(before.height, after.height)):
		for x in range(mini(before.width, after.width)):
			var p := Vector2i(x, y)
			var bc := before.cell_at(p)
			var ac := after.cell_at(p)
			var bs := _surface_sig(bc.surface)
			var asig := _surface_sig(ac.surface)
			if bs != asig:
				surface_changes.append({"pos": [x, y], "before": bs, "after": asig})
			var ba := _air_sig(bc.air)
			var aa := _air_sig(ac.air)
			if ba != aa:
				air_changes.append({"pos": [x, y], "before": ba, "after": aa})
			var bt := _terrain_sig(bc.terrain)
			var at := _terrain_sig(ac.terrain)
			if bt != at:
				terrain_changes.append({"pos": [x, y], "before": bt, "after": at})

	var cancelled_intents: Array[String] = []
	for it in before.intents:
		var pb := EWQueries.compute_intent_preview(before, it)
		var pa := EWQueries.compute_intent_preview(after, it)
		if pb["active"] and not pa["active"]:
			cancelled_intents.append(it.enemy_id)

	return {
		"round_delta": after.round - before.round,
		"beat_before": String(BEAT_TO_STR.get(before.beat, str(before.beat))),
		"beat_after": String(BEAT_TO_STR.get(after.beat, str(after.beat))),
		"flux_delta": after.flux - before.flux,
		"wind_before": String(DIR_TO_STR.get(before.wind, "CALM")),
		"wind_after": String(DIR_TO_STR.get(after.wind, "CALM")),
		"status_before": before.game_status,
		"status_after": after.game_status,
		"bodies_damaged": bodies_damaged,
		"bodies_healed": bodies_healed,
		"bodies_moved": bodies_moved,
		"bodies_killed": bodies_killed,
		"bodies_spawned": bodies_spawned,
		"body_status_changes": body_status_changes,
		"surface_changes": surface_changes,
		"air_changes": air_changes,
		"terrain_changes": terrain_changes,
		"intents_cancelled": cancelled_intents,
		"overwatch_count_delta": after.overwatch_traps.size() - before.overwatch_traps.size(),
		"pending_spawns_delta": after.pending_spawns.size() - before.pending_spawns.size(),
	}


static func _arr_to_vec2i(a) -> Vector2i:
	if a is Vector2i:
		return a
	if a is Array and a.size() >= 2:
		return Vector2i(int(a[0]), int(a[1]))
	return Vector2i(-1, -1)
