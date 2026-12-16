class_name EWState
extends RefCounted

## ELEMENT WARS v5 - Normalized Orthogonal Data Model & Declarative Derived Queries
## Strictly zero dual-source-of-truth & zero relic/prop archetype hardcoding.

class TerrainLayer extends RefCounted:
	var kind: int = EWTypes.TerrainKind.FLOOR
	var elevation: int = 1 # 0=PIT, 1=LOW, 2=HIGH
	var material: int = EWTypes.TerrainMaterial.STONE
	var durability: int = -1 # -1 = indestructible; 1..3 = destructible
	var burning_fuel: int = 0 # 0..2 for WOOD terrain burning
	var temp_brittle_rounds: int = 0
	var temp_conductive_rounds: int = 0
	var is_water_source: bool = false

	func clone() -> TerrainLayer:
		var t := TerrainLayer.new()
		t.kind = kind
		t.elevation = elevation
		t.material = material
		t.durability = durability
		t.burning_fuel = burning_fuel
		t.temp_brittle_rounds = temp_brittle_rounds
		t.temp_conductive_rounds = temp_conductive_rounds
		t.is_water_source = is_water_source
		return t


class SurfaceLayer extends RefCounted:
	var substance: int = EWTypes.Substance.WATER
	var phase: int = 0 # WATER: -1(Ice), 0(Water) | OIL: -1(Wax), 0(Oil), +1(Blaze)
	var spark: int = 0 # 0..1 (auto-sealed when WATER & phase==-1)
	var blight: int = 0 # 0..1 (auto-sealed when WATER & phase==-1)
	var fuel: int = 2
	var ice_decay_pulses: int = 3

	func clone() -> SurfaceLayer:
		var s := SurfaceLayer.new()
		s.substance = substance
		s.phase = phase
		s.spark = spark
		s.blight = blight
		s.fuel = fuel
		s.ice_decay_pulses = ice_decay_pulses
		return s


class AirLayer extends RefCounted:
	var kind: int = EWTypes.AirKind.VAPOR # VAPOR or SMOKE (volatile!)
	var spark: int = 0 # 0..1 (ONLY VAPOR)
	var blight: int = 0 # 0..1 (ONLY VAPOR)
	var lifespan: int = 3

	func clone() -> AirLayer:
		var a := AirLayer.new()
		a.kind = kind
		a.spark = spark
		a.blight = blight
		a.lifespan = lifespan
		return a


class SpawnTelegraph extends RefCounted:
	var pos: Vector2i = Vector2i.ZERO
	var archetype: String = "ARSONIST"
	var id: String = ""
	var hp_override: int = -1
	var rounds_until: int = 1 # 1 = emerges at start of next round!

	func clone() -> SpawnTelegraph:
		var sp := SpawnTelegraph.new()
		sp.pos = pos
		sp.archetype = archetype
		sp.id = id
		sp.hp_override = hp_override
		sp.rounds_until = rounds_until
		return sp


class BodyEntity extends RefCounted:
	var id: String = ""
	var display_name: String = ""
	var short_code: String = ""
	var faction: int = EWTypes.Faction.HERO
	var archetype: String = ""
	var pos: Vector2i = Vector2i.ZERO
	var hp: int = 5
	var max_hp: int = 5
	var armor: int = 0 # 0..3
	var weight: int = EWTypes.WeightClass.LIGHT
	var base_traits: Dictionary = {}
	var relic_ids: Array[String] = []
	var skills: Array[String] = []

	# Dynamic state (single-slot Coating replaces wet_rounds; chilled_rounds persists into Beat 1!)
	var temp: int = 0 # -1, 0, +1
	var chilled_rounds: int = 0
	var burning_rounds: int = 0
	var coating: int = EWTypes.Coating.NONE
	var coating_rounds: int = 0
	var frozen: bool = false
	var rooted: bool = false
	var stunned: bool = false
	var staggered: bool = false
	var stagger_immune_rounds: int = 0
	var brittle_rounds: int = 0
	var temp_metallic_rounds: int = 0
	var spark: int = 0 # 0..1
	var blight: int = 0 # 0..2

	# Declarative physical payloads (loaded from EWTypes.PROPS / ENEMIES)
	var shatter_payload: String = ""
	var shatter_radius: int = 0
	var death_payload: String = ""
	var solidifies_to_ice: bool = false
	var melts_to_water: bool = false

	# Turn economy
	var move_points: int = 3
	var moved_this_turn: bool = false
	var acted_this_turn: bool = false
	var catalyst_used_this_turn: bool = false
	var catalysts_left: int = 2
	var free_wind_used: bool = false
	var is_objective: bool = false

	func clone() -> BodyEntity:
		var b := BodyEntity.new()
		b.id = id
		b.display_name = display_name
		b.short_code = short_code
		b.faction = faction
		b.archetype = archetype
		b.pos = pos
		b.hp = hp
		b.max_hp = max_hp
		b.armor = armor
		b.weight = weight
		b.base_traits = base_traits.duplicate()
		b.relic_ids = relic_ids.duplicate()
		b.skills = skills.duplicate()
		b.temp = temp
		b.chilled_rounds = chilled_rounds
		b.burning_rounds = burning_rounds
		b.coating = coating
		b.coating_rounds = coating_rounds
		b.frozen = frozen
		b.rooted = rooted
		b.stunned = stunned
		b.staggered = staggered
		b.stagger_immune_rounds = stagger_immune_rounds
		b.brittle_rounds = brittle_rounds
		b.temp_metallic_rounds = temp_metallic_rounds
		b.spark = spark
		b.blight = blight
		b.shatter_payload = shatter_payload
		b.shatter_radius = shatter_radius
		b.death_payload = death_payload
		b.solidifies_to_ice = solidifies_to_ice
		b.melts_to_water = melts_to_water
		b.move_points = move_points
		b.moved_this_turn = moved_this_turn
		b.acted_this_turn = acted_this_turn
		b.catalyst_used_this_turn = catalyst_used_this_turn
		b.catalysts_left = catalysts_left
		b.free_wind_used = free_wind_used
		b.is_objective = is_objective
		return b


class EnemyIntent extends RefCounted:
	var order: int = 1
	var enemy_id: String = ""
	var kind: int = EWTypes.IntentKind.MELEE_LINE
	var dir: int = EWTypes.Dir.N
	var target_pos: Vector2i = Vector2i.ZERO
	var rel_offset: Vector2i = Vector2i.ZERO
	var damage: int = 2
	var force: int = 0
	var range_tiles: int = 1
	var cancelled: bool = false
	var cancel_reason: String = ""
	var desc: String = ""

	func clone() -> EnemyIntent:
		var it := EnemyIntent.new()
		it.order = order
		it.enemy_id = enemy_id
		it.kind = kind
		it.dir = dir
		it.target_pos = target_pos
		it.rel_offset = rel_offset
		it.damage = damage
		it.force = force
		it.range_tiles = range_tiles
		it.cancelled = cancelled
		it.cancel_reason = cancel_reason
		it.desc = desc
		return it


class Cell extends RefCounted:
	var terrain: TerrainLayer
	var surface: SurfaceLayer = null
	var air: AirLayer = null
	var body_id: String = ""

	func _init() -> void:
		terrain = TerrainLayer.new()

	func clone() -> Cell:
		var c := Cell.new()
		c.terrain = terrain.clone()
		c.surface = surface.clone() if surface != null else null
		c.air = air.clone() if air != null else null
		c.body_id = body_id
		return c


# --- GameState Fields ---
var scenario_id: String = ""
var scenario_title: String = ""
var objective_text: String = ""
var hint_text: String = ""
var max_rounds: int = 0 # 0 = defeat all enemies; >0 = survive N rounds
var require_objective_alive: bool = false
var round: int = 1
var beat: int = EWTypes.Beat.PLAYER
var width: int = 8
var height: int = 8
var wind: int = EWTypes.Dir.NONE
var flux: int = 1
var sequence_rank: int = 8 # 9=Base, 8=Empower, 7=Overwatch, 6=Law Rewrite
var law_rewrite_used: bool = false
var overwatch_used_this_turn: bool = false
var overwatch_traps: Dictionary = {} # Vector2i -> { "caster_id": String, "verb": int, "ttl": int }
var pending_spawns: Array[SpawnTelegraph] = []
var wave_schedule: Array[Dictionary] = [] # [{ "round": int, "spawns": [{ "pos": Vector2i, "archetype": String, "id": String, "hp": int }] }]
var ambient_temp: int = EWTypes.AmbientTemp.TEMPERATE
var config: EWConfig = EWConfig.new()
var grid: Array = []
var bodies: Dictionary = {}
var intents: Array[EnemyIntent] = []
var game_status: String = "PLAYING" # PLAYING, VICTORY, DEFEAT
var status_reason: String = ""


func init_empty(w: int = 8, h: int = 8) -> void:
	width = w
	height = h
	grid.clear()
	for y in range(height):
		var row: Array = []
		for x in range(width):
			row.append(Cell.new())
		grid.append(row)
	bodies.clear()
	intents.clear()
	overwatch_traps.clear()
	pending_spawns.clear()
	wave_schedule.clear()
	round = 1
	beat = EWTypes.Beat.PLAYER
	game_status = "PLAYING"
	status_reason = ""


func clone() -> EWState:
	var st := EWState.new()
	st.scenario_id = scenario_id
	st.scenario_title = scenario_title
	st.objective_text = objective_text
	st.hint_text = hint_text
	st.max_rounds = max_rounds
	st.require_objective_alive = require_objective_alive
	st.round = round
	st.beat = beat
	st.width = width
	st.height = height
	st.wind = wind
	st.flux = flux
	st.sequence_rank = sequence_rank
	st.law_rewrite_used = law_rewrite_used
	st.overwatch_used_this_turn = overwatch_used_this_turn
	st.ambient_temp = ambient_temp
	st.config = config.clone() if config != null else EWConfig.new()
	st.game_status = game_status
	st.status_reason = status_reason

	st.overwatch_traps = {}
	for tp: Vector2i in overwatch_traps.keys():
		var td: Dictionary = overwatch_traps[tp]
		st.overwatch_traps[tp] = td.duplicate()

	st.pending_spawns = []
	for sp in pending_spawns:
		st.pending_spawns.append(sp.clone())

	st.wave_schedule = []
	for w in wave_schedule:
		st.wave_schedule.append(w.duplicate(true))

	st.grid = []
	for y in range(height):
		var row: Array = []
		for x in range(width):
			row.append(grid[y][x].clone())
		st.grid.append(row)

	st.bodies = {}
	for k in bodies.keys():
		st.bodies[k] = bodies[k].clone()

	st.intents = []
	for it in intents:
		st.intents.append(it.clone())

	return st


func in_bounds(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < width and pos.y >= 0 and pos.y < height


func cell_at(pos: Vector2i) -> Cell:
	return grid[pos.y][pos.x]


func body_at(pos: Vector2i) -> BodyEntity:
	if not in_bounds(pos):
		return null
	var bid: String = grid[pos.y][pos.x].body_id
	if bid == "" or not bodies.has(bid):
		return null
	return bodies[bid]


func add_body(b: BodyEntity) -> void:
	bodies[b.id] = b
	grid[b.pos.y][b.pos.x].body_id = b.id


func remove_body(bid: String) -> void:
	if not bodies.has(bid):
		return
	var b: BodyEntity = bodies[bid]
	b.hp = 0
	if in_bounds(b.pos) and grid[b.pos.y][b.pos.x].body_id == bid:
		grid[b.pos.y][b.pos.x].body_id = ""
	bodies.erase(bid)


func move_body_coord(b: BodyEntity, new_pos: Vector2i) -> void:
	if not bodies.has(b.id):
		return
	if in_bounds(b.pos) and grid[b.pos.y][b.pos.x].body_id == b.id:
		grid[b.pos.y][b.pos.x].body_id = ""
	b.pos = new_pos
	if in_bounds(new_pos):
		grid[new_pos.y][new_pos.x].body_id = b.id


# ==============================================================================
# SINGLE SOURCE OF TRUTH: DECLARATIVE TRAIT & RELIC QUERIES
# ==============================================================================

static func get_surface_traits(s: SurfaceLayer) -> Dictionary:
	var t: Dictionary = {}
	if s == null:
		return t
	if s.substance == EWTypes.Substance.WATER:
		if s.phase == -1:
			t["BRITTLE"] = true
			t["SLIPPERY"] = true
		elif s.phase == 0:
			t["CONDUCTIVE"] = true
			t["EXTINGUISH"] = true
	else:
		t["FLAMMABLE"] = true
		if s.phase == -1:
			t["STICKY"] = true
		elif s.phase == 0:
			t["SLIPPERY"] = true
		elif s.phase == 1:
			t["BURNING"] = true
	return t


static func get_air_traits(a: AirLayer) -> Dictionary:
	var t: Dictionary = {}
	if a == null:
		return t
	t["OBSCURE"] = true
	if a.kind == EWTypes.AirKind.VAPOR:
		t["CONDUCTIVE"] = true
	elif a.kind == EWTypes.AirKind.SMOKE:
		t["VOLATILE"] = true
	return t


static func get_terrain_traits(ter: TerrainLayer) -> Dictionary:
	var t: Dictionary = {}
	if ter.material == EWTypes.TerrainMaterial.METAL:
		t["METALLIC"] = true
		t["CONDUCTIVE"] = true
	elif ter.material == EWTypes.TerrainMaterial.WOOD:
		t["FLAMMABLE"] = true
	if ter.temp_brittle_rounds > 0:
		t["BRITTLE"] = true
	if ter.temp_conductive_rounds > 0:
		t["CONDUCTIVE"] = true
	return t


static func has_relic_hook(b: BodyEntity, hook_name: String) -> bool:
	if b == null:
		return false
	for rid in b.relic_ids:
		if EWTypes.RELICS.has(rid):
			var hooks: Array = EWTypes.RELICS[rid]["hooks"]
			if hooks.has(hook_name):
				return true
	return false


static func has_relic_immunity(b: BodyEntity, imm_name: String) -> bool:
	if b == null:
		return false
	for rid in b.relic_ids:
		if EWTypes.RELICS.has(rid):
			var rdef: Dictionary = EWTypes.RELICS[rid]
			var imms: Array = rdef["immunities"]
			if imms.has(imm_name):
				if bool(rdef.get("immunities_require_not_burning", false)) and (b.burning_rounds > 0 or b.temp > 0):
					continue
				return true
	return false


static func get_effective_coating(b: BodyEntity) -> int:
	if b == null:
		return EWTypes.Coating.NONE
	for rid in b.relic_ids:
		if EWTypes.RELICS.has(rid):
			var fc: int = int(EWTypes.RELICS[rid].get("force_coating", EWTypes.Coating.NONE))
			if fc != EWTypes.Coating.NONE:
				return fc
	if b.coating_rounds > 0:
		return b.coating
	return EWTypes.Coating.NONE


static func get_body_traits(b: BodyEntity) -> Dictionary:
	var t: Dictionary = b.base_traits.duplicate()
	for rid in b.relic_ids:
		if EWTypes.RELICS.has(rid):
			var adds: Array = EWTypes.RELICS[rid]["add_traits"]
			for tr in adds:
				t[String(tr)] = true
	if b.temp_metallic_rounds > 0:
		t["METALLIC"] = true
	if t.has("METALLIC"):
		t["CONDUCTIVE"] = true
	var eff_coat := get_effective_coating(b)
	if eff_coat == EWTypes.Coating.WET and not b.frozen:
		t["CONDUCTIVE"] = true
	elif eff_coat == EWTypes.Coating.OILED:
		t["FLAMMABLE"] = true
	if b.brittle_rounds > 0 or b.frozen:
		t["BRITTLE"] = true
	return t


static func get_effective_weight(b: BodyEntity) -> int:
	if b.weight == EWTypes.WeightClass.ANCHORED:
		return EWTypes.WeightClass.ANCHORED
	var w: int = b.weight
	for rid in b.relic_ids:
		if EWTypes.RELICS.has(rid):
			var ov: int = int(EWTypes.RELICS[rid].get("weight_override", -1))
			if ov == EWTypes.WeightClass.LIGHT:
				return EWTypes.WeightClass.LIGHT
			if ov == EWTypes.WeightClass.HEAVY and w == EWTypes.WeightClass.LIGHT:
				w = EWTypes.WeightClass.HEAVY
	return w


static func extra_push_distance(b: BodyEntity) -> int:
	var extra := 0
	for rid in b.relic_ids:
		if EWTypes.RELICS.has(rid):
			extra += int(EWTypes.RELICS[rid].get("extra_push_taken", 0))
	return extra


static func get_relic_move_delta(b: BodyEntity) -> int:
	if b == null:
		return 0
	var delta := 0
	for rid in b.relic_ids:
		if EWTypes.RELICS.has(rid):
			delta += int(EWTypes.RELICS[rid].get("move_delta", 0))
	return delta


static func get_effective_blaze_fuel(st: EWState) -> int:
	var base := st.config.blaze_fuel if st.config != null else 2
	if st.ambient_temp == EWTypes.AmbientTemp.ARID:
		return base + 1
	if st.ambient_temp == EWTypes.AmbientTemp.FROST:
		return maxi(1, base - 1)
	return base


static func get_effective_ice_decay(st: EWState) -> int:
	var base := st.config.ice_decay_pulses if st.config != null else 3
	if st.ambient_temp == EWTypes.AmbientTemp.ARID:
		return 1
	return base


func find_pending_spawn_at(pos: Vector2i) -> SpawnTelegraph:
	for sp in pending_spawns:
		if sp.pos == pos:
			return sp
	return null


static func is_sealed_surface(s: SurfaceLayer) -> bool:
	return s != null and s.substance == EWTypes.Substance.WATER and s.phase == -1


static func is_magnetized(b: BodyEntity) -> bool:
	if b == null:
		return false
	return get_body_traits(b).has("METALLIC") and b.spark == 1


static func is_immune_spark(b: BodyEntity) -> bool:
	return has_relic_immunity(b, "SPARK")


static func is_immune_blight(b: BodyEntity) -> bool:
	return has_relic_immunity(b, "BLIGHT")


static func is_immune_wet(b: BodyEntity) -> bool:
	return has_relic_immunity(b, "WET")


static func is_immune_slip(b: BodyEntity) -> bool:
	return has_relic_immunity(b, "SLIP")


static func is_collision_brittle(b: BodyEntity) -> bool:
	return get_body_traits(b).has("BRITTLE") or has_relic_hook(b, "COLLISION_BRITTLE")


static func is_shatterable_prop(b: BodyEntity) -> bool:
	return b.faction == EWTypes.Faction.PROP and not b.is_objective and b.max_hp <= 2 and get_body_traits(b).has("BRITTLE")


func is_tile_conductive(pos: Vector2i) -> bool:
	if not in_bounds(pos):
		return false
	var c: Cell = cell_at(pos)
	if get_terrain_traits(c.terrain).has("CONDUCTIVE"):
		return true
	if get_surface_traits(c.surface).has("CONDUCTIVE"):
		return true
	if get_air_traits(c.air).has("CONDUCTIVE"):
		return true
	var b: BodyEntity = body_at(pos)
	if b != null and get_body_traits(b).has("CONDUCTIVE"):
		return true
	return false


func tile_has_active_spark(pos: Vector2i) -> bool:
	if not in_bounds(pos):
		return false
	var c: Cell = cell_at(pos)
	if c.surface != null and not is_sealed_surface(c.surface) and c.surface.spark == 1:
		return true
	if c.air != null and c.air.kind == EWTypes.AirKind.VAPOR and c.air.spark == 1:
		return true
	var b: BodyEntity = body_at(pos)
	if b != null and get_body_traits(b).has("CONDUCTIVE") and b.spark == 1:
		return true
	return false


func tile_is_obscured(pos: Vector2i) -> bool:
	if not in_bounds(pos):
		return false
	return cell_at(pos).air != null


func get_heroes() -> Array[BodyEntity]:
	var res: Array[BodyEntity] = []
	var keys := bodies.keys()
	keys.sort()
	for k in keys:
		var b: BodyEntity = bodies[k]
		if b.faction == EWTypes.Faction.HERO:
			res.append(b)
	return res


func get_enemies() -> Array[BodyEntity]:
	var res: Array[BodyEntity] = []
	var keys := bodies.keys()
	keys.sort()
	for k in keys:
		var b: BodyEntity = bodies[k]
		if b.faction == EWTypes.Faction.ENEMY:
			res.append(b)
	return res


const _FNV64_OFFSET: int = -3750763034362895579 # 0xcbf29ce484222325
const _FNV64_PRIME: int = 1099511628211 # 0x100000001b3


static func _hmix_int(h: int, v: int) -> int:
	return (h ^ v) * _FNV64_PRIME


static func _hmix_str(h: int, s: String) -> int:
	var out: int = (h ^ s.length()) * _FNV64_PRIME
	for i in range(s.length()):
		out = (out ^ s.unicode_at(i)) * _FNV64_PRIME
	return out


static func format_hash_hex(h: int) -> String:
	## Formats a signed 64-bit GDScript int as a fixed 16-char unsigned lowercase hex string
	## (100% lossless across JSON / JS / Python where IEEE-754 float64 truncates >53-bit ints).
	var hi: int = (h >> 32) & 0xffffffff
	var lo: int = h & 0xffffffff
	return "%08x%08x" % [hi, lo]


func compute_hash_hex() -> String:
	return format_hash_hex(compute_hash())


func compute_hash() -> int:
	## Allocation-free deterministic 64-bit FNV-1a digest covering full board, config,
	## dynamic statuses, overwatch traps, spawn portals, wave schedule, bodies, and intents.
	var h: int = _FNV64_OFFSET
	h = _hmix_int(h, width)
	h = _hmix_int(h, height)
	h = _hmix_int(h, max_rounds)
	h = _hmix_int(h, int(require_objective_alive))
	h = _hmix_int(h, round)
	h = _hmix_int(h, beat)
	h = _hmix_int(h, wind)
	h = _hmix_int(h, flux)
	h = _hmix_int(h, sequence_rank)
	h = _hmix_int(h, int(law_rewrite_used))
	h = _hmix_int(h, int(overwatch_used_this_turn))
	h = _hmix_int(h, ambient_temp)
	h = _hmix_str(h, game_status)
	if config != null:
		h = config.mix_hash64(h)

	var tkeys := overwatch_traps.keys()
	tkeys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y or (a.y == b.y and a.x < b.x)
	)
	h = _hmix_int(h, tkeys.size())
	for tp: Vector2i in tkeys:
		var td: Dictionary = overwatch_traps[tp]
		h = _hmix_int(h, tp.x)
		h = _hmix_int(h, tp.y)
		h = _hmix_str(h, String(td.get("caster_id", "")))
		h = _hmix_int(h, int(td.get("verb", 0)))
		h = _hmix_int(h, int(td.get("ttl", 1)))

	h = _hmix_int(h, pending_spawns.size())
	for sp in pending_spawns:
		h = _hmix_int(h, sp.pos.x)
		h = _hmix_int(h, sp.pos.y)
		h = _hmix_str(h, sp.id)
		h = _hmix_str(h, sp.archetype)
		h = _hmix_int(h, sp.rounds_until)
		h = _hmix_int(h, sp.hp_override)

	h = _hmix_int(h, wave_schedule.size())
	for w: Dictionary in wave_schedule:
		h = _hmix_int(h, int(w.get("round", 0)))
		var w_spawns: Array = w.get("spawns", [])
		h = _hmix_int(h, w_spawns.size())
		for raw_s in w_spawns:
			if raw_s is Dictionary:
				var sd: Dictionary = raw_s
				var wp: Vector2i = sd.get("pos", Vector2i(-1, -1))
				h = _hmix_int(h, wp.x)
				h = _hmix_int(h, wp.y)
				h = _hmix_str(h, String(sd.get("archetype", "")))
				h = _hmix_str(h, String(sd.get("id", "")))
				h = _hmix_int(h, int(sd.get("hp", -1)))

	for y in range(height):
		var row: Array = grid[y]
		for x in range(width):
			var c: Cell = row[x]
			var t := c.terrain
			h = _hmix_int(h, t.kind)
			h = _hmix_int(h, t.elevation)
			h = _hmix_int(h, t.material)
			h = _hmix_int(h, int(t.is_water_source))
			h = _hmix_int(h, t.durability)
			h = _hmix_int(h, t.burning_fuel)
			h = _hmix_int(h, t.temp_conductive_rounds)
			h = _hmix_int(h, t.temp_brittle_rounds)
			var s := c.surface
			if s == null:
				h = _hmix_int(h, -17)
			else:
				h = _hmix_int(h, 17)
				h = _hmix_int(h, s.substance)
				h = _hmix_int(h, s.phase)
				h = _hmix_int(h, s.spark)
				h = _hmix_int(h, s.blight)
				h = _hmix_int(h, s.fuel)
				h = _hmix_int(h, s.ice_decay_pulses)
			var a := c.air
			if a == null:
				h = _hmix_int(h, -31)
			else:
				h = _hmix_int(h, 31)
				h = _hmix_int(h, a.kind)
				h = _hmix_int(h, a.spark)
				h = _hmix_int(h, a.blight)
				h = _hmix_int(h, a.lifespan)
			h = _hmix_str(h, c.body_id)

	var bkeys := bodies.keys()
	bkeys.sort()
	h = _hmix_int(h, bkeys.size())
	for k in bkeys:
		var b: BodyEntity = bodies[k]
		h = _hmix_str(h, b.id)
		h = _hmix_str(h, b.archetype)
		h = _hmix_int(h, b.faction)
		h = _hmix_int(h, int(b.is_objective))
		h = _hmix_int(h, b.pos.x)
		h = _hmix_int(h, b.pos.y)
		h = _hmix_int(h, b.hp)
		h = _hmix_int(h, b.max_hp)
		h = _hmix_int(h, b.armor)
		h = _hmix_int(h, b.temp)
		h = _hmix_int(h, b.chilled_rounds)
		h = _hmix_int(h, b.burning_rounds)
		h = _hmix_int(h, b.coating)
		h = _hmix_int(h, b.coating_rounds)
		h = _hmix_int(h, int(b.frozen))
		h = _hmix_int(h, int(b.rooted))
		h = _hmix_int(h, int(b.stunned))
		h = _hmix_int(h, int(b.staggered))
		h = _hmix_int(h, b.stagger_immune_rounds)
		h = _hmix_int(h, b.brittle_rounds)
		h = _hmix_int(h, b.temp_metallic_rounds)
		h = _hmix_int(h, b.spark)
		h = _hmix_int(h, b.blight)
		h = _hmix_int(h, int(b.moved_this_turn))
		h = _hmix_int(h, int(b.acted_this_turn))
		h = _hmix_int(h, int(b.catalyst_used_this_turn))
		h = _hmix_int(h, int(b.free_wind_used))
		h = _hmix_int(h, b.catalysts_left)
		h = _hmix_int(h, b.relic_ids.size())
		for rid in b.relic_ids:
			h = _hmix_str(h, rid)

	h = _hmix_int(h, intents.size())
	for it in intents:
		h = _hmix_int(h, it.order)
		h = _hmix_str(h, it.enemy_id)
		h = _hmix_int(h, it.kind)
		h = _hmix_int(h, it.dir)
		h = _hmix_int(h, it.target_pos.x)
		h = _hmix_int(h, it.target_pos.y)
		h = _hmix_int(h, it.rel_offset.x)
		h = _hmix_int(h, it.rel_offset.y)
		h = _hmix_int(h, it.damage)
		h = _hmix_int(h, it.force)
		h = _hmix_int(h, it.range_tiles)
		h = _hmix_int(h, int(it.cancelled))
	return h
