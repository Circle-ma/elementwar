class_name EWCampaign
extends RefCounted

## ELEMENT WARS v5 - 4-Stage Expedition Campaign Manager
## Handles Sequence 9 -> 8 -> 7 -> 6 promotion, meaningful HP carry-over, and varied double-edged Relic draft.

const META_PATH: String = "user://ew_campaign_meta.json"
const STAGES: Array[String] = [
	"aqueduct_trial",
	"oil_bridge_ambush",
	"gale_altar",
	"boss_furnace",
]
const STAGE_RANKS: Array[int] = [9, 8, 7, 6]
const RELIC_POOL_ORDER: Array[String] = [
	"LIGHTNING_PLATE",
	"CINDER_WICK",
	"GLACIER_GREAVES",
	"GALVANIC_CHALICE",
	"CONTRA_CHIME",
	"RESIN_MANTLE",
]

var active: bool = false
var stage_index: int = 0
var run_counter: int = 0
var bonus_starting_flux: int = 0
var total_rounds: int = 0
var hero_hp: Dictionary = {} # hero_id -> int
var hero_relics: Dictionary = {} # hero_id -> Array[String]


func start_new(seed_offset: int = -1) -> EWState:
	active = true
	stage_index = 0
	bonus_starting_flux = 0
	total_rounds = 0
	if seed_offset >= 0:
		run_counter = seed_offset
	else:
		run_counter = _load_run_counter() + 1
		_save_run_counter(run_counter)
	hero_hp = {}
	hero_relics = {}
	for hdef: Dictionary in EWTypes.HEROES.values():
		var hid: String = String(hdef["id"])
		hero_hp[hid] = int(hdef["hp"])
		hero_relics[hid] = []
	return build_current_stage_state()


static func _load_run_counter() -> int:
	if DisplayServer.get_name() == "headless" or not FileAccess.file_exists(META_PATH):
		return 0
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
	if parsed is Dictionary:
		return int(parsed.get("run_counter", 0))
	return 0


static func _save_run_counter(val: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var f := FileAccess.open(META_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"run_counter": val}))
		f.close()


func is_final_stage() -> bool:
	return stage_index >= STAGES.size() - 1


func get_current_rank() -> int:
	return STAGE_RANKS[clampi(stage_index, 0, STAGE_RANKS.size() - 1)]


func get_next_rank() -> int:
	var nxt := mini(STAGE_RANKS.size() - 1, stage_index + 1)
	return STAGE_RANKS[nxt]


func get_next_stage_preview() -> Dictionary:
	if is_final_stage():
		return {}
	var nxt_idx := clampi(stage_index + 1, 0, STAGES.size() - 1)
	var nxt_id: String = STAGES[nxt_idx]
	var preview_st := EWScenarios.build(nxt_id)
	var amb := preview_st.ambient_temp
	return {
		"stage_id": nxt_id,
		"title": preview_st.scenario_title,
		"ambient_temp": amb,
		"biome_name": String(EWTypes.BIOME_NAMES.get(amb, "")),
		"biome_hint": String(EWTypes.BIOME_HINTS.get(amb, "")),
		"objective": preview_st.objective_text,
		"next_rank": get_next_rank(),
	}


func get_relic_offer() -> Array[String]:
	var owned: Dictionary = {}
	for arr in hero_relics.values():
		for rid in arr:
			owned[rid] = true
	var offer: Array[String] = []
	var start_idx := (stage_index * 2 + run_counter) % RELIC_POOL_ORDER.size()
	for offset in range(RELIC_POOL_ORDER.size()):
		var rid: String = RELIC_POOL_ORDER[(start_idx + offset) % RELIC_POOL_ORDER.size()]
		if not owned.has(rid):
			offer.append(rid)
			if offer.size() >= 3:
				break
	return offer


func build_current_stage_state() -> EWState:
	var sc_id: String = STAGES[clampi(stage_index, 0, STAGES.size() - 1)]
	var st := EWScenarios.build(sc_id)
	st.sequence_rank = get_current_rank()
	if bonus_starting_flux > 0:
		st.flux = mini(st.config.max_flux, st.flux + bonus_starting_flux)

	for h in st.get_heroes():
		# Reset scenario default relics to player's drafted expedition build!
		for old_rid in h.relic_ids:
			if EWTypes.RELICS.has(old_rid):
				h.armor = maxi(0, h.armor - int(EWTypes.RELICS[old_rid].get("armor_bonus", 0)))
		h.relic_ids.clear()
		var drafted: Array = hero_relics.get(h.id, [])
		for rid in drafted:
			h.relic_ids.append(String(rid))
			if EWTypes.RELICS.has(rid):
				h.armor = mini(st.config.max_armor, h.armor + int(EWTypes.RELICS[rid].get("armor_bonus", 0)))
		if hero_hp.has(h.id):
			h.hp = clampi(int(hero_hp[h.id]), 2, h.max_hp)
	return st


func advance_after_victory(won_state: EWState, chosen_relic_id: String, recipient_hero_id: String) -> EWState:
	# Expedition Risk-Reward Dilemma (calibrated so Relic buildcraft is genuinely appealing!):
	# - Claim a Double-Edged Relic: +2 HP recovery (fallen revive at 3 HP), equip chosen relic
	# - Rest & Reforge (chosen_relic_id == ""): skip relic curse -> +3 HP recovery (fallen revive at 4 HP) & +1 Starting Flux next stage!
	total_rounds += maxi(1, won_state.round)
	var claiming_relic := chosen_relic_id != "" and EWTypes.RELICS.has(chosen_relic_id) and hero_relics.has(recipient_hero_id)
	var heal_amt := 2 if claiming_relic else 3
	var revive_hp := 3 if claiming_relic else 4
	for hdef: Dictionary in EWTypes.HEROES.values():
		var hid: String = String(hdef["id"])
		if won_state.bodies.has(hid):
			var hb: EWState.BodyEntity = won_state.bodies[hid]
			hero_hp[hid] = mini(hb.max_hp, maxi(revive_hp, hb.hp + heal_amt))
		else:
			hero_hp[hid] = revive_hp

	if claiming_relic:
		bonus_starting_flux = 0
		var arr: Array = hero_relics[recipient_hero_id]
		if not arr.has(chosen_relic_id):
			arr.append(chosen_relic_id)
	else:
		bonus_starting_flux = 1

	if not is_final_stage():
		stage_index += 1
	return build_current_stage_state()
