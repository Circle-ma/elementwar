class_name EWSimCtx
extends RefCounted

## ELEMENT WARS v5 - Ephemeral Simulation Context & FIFO Event Queue
## Isolated per simulate() invocation. Enforces bounded cascade depth, Flux economy & No-Self-Overload.

const EMERGENCE_FLUX_TAGS: Dictionary = {
	"OVERLOAD": true,
	"FLASHOVER": true,
	"MAGNET_SNAP": true,
	"THERMAL_SHOCK": true,
	"BRITTLE_BURST": true,
	"FREEZE": true,
	"WAX_ROOT": true,
	"OIL_FLARE": true,
	"CONDENSE_SPARK": true,
	"CONDENSE_BLIGHT": true,
	"BLIGHT_OVERDOSE": true,
	"PIT_KILL": true,
	"FRIENDLY_FIRE": true,
	"DROP_SLAM": true,
	"SPAWN_BLOCK": true,
}

var state: EWState
var events: Array[Dictionary] = []
var queue: Array[Dictionary] = []
var flux_earned: int = 0
var reaction_flux_awarded: bool = false
var resonance_bonus_awarded: bool = false
var flux_overcharged: bool = false
var resonance_axes: Dictionary = {}
var cascade_depth: int = 0
var queue_ops_run: int = 0
var major_tags: Dictionary = {}
var overloaded_tiles: Dictionary = {}
var flashover_tiles: Dictionary = {}
var primed_spark_tiles: Dictionary = {} # Tiles newly charged in THIS cast (prevents 1-click self-overload!)
var conductive_range_bonus: int = 0
var active_actor_id: String = ""


func emit(ev_type: String, data: Dictionary = {}) -> void:
	assert(EWEvents.is_known_type(ev_type), "Unregistered EW event type: " + ev_type)
	var ev: Dictionary = data.duplicate()
	ev["type"] = ev_type
	events.append(ev)


func enqueue(op: Dictionary) -> void:
	if queue.size() + queue_ops_run < EWTypes.MAX_QUEUE_OPS:
		queue.append(op)


func reset_beat_throttle() -> void:
	## Resets per-beat throttles between Beat 3 / Beat 4 / Advance Round inside END_TURN
	## and preview_end_turn so atomic END_TURN stays 100% hash-equivalent to stepped beats.
	reaction_flux_awarded = false
	resonance_bonus_awarded = false
	flux_overcharged = false
	resonance_axes.clear()
	overloaded_tiles.clear()
	flashover_tiles.clear()
	primed_spark_tiles.clear()
	queue_ops_run = 0


func award_reaction_flux(tag: String, pos: Vector2i = Vector2i(-1, -1), grant_flux: bool = true) -> void:
	major_tags[tag] = true
	if not grant_flux or not EMERGENCE_FLUX_TAGS.has(tag):
		return
	var fam: String = String(EWTypes.REACTION_TO_FAMILY.get(tag, tag))
	resonance_axes[fam] = true
	if not reaction_flux_awarded:
		reaction_flux_awarded = true
		if state.flux < state.config.max_flux:
			state.flux += 1
			flux_earned += 1
			emit("FLUX_GAIN", {
				"pos": pos, "amount": 1, "tag": tag, "family": fam,
				"element": EWEvents.ELEM_ARCANE, "text": "+1 靈能",
			})
		else:
			flux_overcharged = true
			emit("FLUX_OVERCHARGE", {"pos": pos, "tag": tag, "family": fam, "text": "靈能滿溢"})
	elif state.beat == EWTypes.Beat.PLAYER and not resonance_bonus_awarded and resonance_axes.size() >= 2:
		resonance_bonus_awarded = true
		var axes: Array[String] = []
		for fk in resonance_axes.keys():
			axes.append(String(fk))
		axes.sort()
		if state.flux < state.config.max_flux:
			state.flux += 1
			flux_earned += 1
			emit("RESONANCE_CHAIN", {
				"pos": pos, "amount": 1, "axes": axes, "element": EWEvents.ELEM_ARCANE,
				"text": "✦ 雙軸共鳴 +1靈能！"
			})
		else:
			flux_overcharged = true
			emit("RESONANCE_CHAIN", {
				"pos": pos, "amount": 0, "axes": axes, "element": EWEvents.ELEM_ARCANE,
				"text": "✦ 雙軸共鳴！"
			})
