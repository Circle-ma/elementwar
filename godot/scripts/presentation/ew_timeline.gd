class_name EWTimeline
extends RefCounted

## ELEMENT WARS v5 - Unified Causal Audio-Visual Presentation Choreographer
## Compiles pure semantic EWSim event arrays ONCE into a single timestamped timeline
## consumed identically by EWBoardFX (visuals/hitstop/shake/particles) and EWAudio (SFX/pitch).
## Guarantees zero audio-visual drift, zero duplicated delay constants, and zero sfx_key in core/.

const MAX_CASCADE_DELAY: float = 0.75
const ENEMY_ACT_STEP: float = 0.14
const MAJOR_REACTION_STEP: float = 0.09
const MEDIUM_REACTION_STEP: float = 0.08
const MINOR_REACTION_STEP: float = 0.07
const CHAIN_TAIL_GAP: float = 0.04
const PENTATONIC_SEMITONES: Array[float] = [0.0, 2.0, 4.0, 7.0, 9.0, 12.0, 14.0]


static func combo_pitch(step_idx: int) -> float:
	var semi: float = PENTATONIC_SEMITONES[clampi(step_idx, 0, PENTATONIC_SEMITONES.size() - 1)]
	return pow(2.0, semi / 12.0)


static func resolve_sfx_spec(ev: Dictionary, slice_empty: bool = true) -> Dictionary:
	## Pure semantic mapping: (event.type, event.element, event.substance) -> {id, vol_db, escalate}.
	var et := String(ev.get("type", ""))
	var elem := String(ev.get("element", ""))
	var sub := String(ev.get("substance", ""))
	match et:
		"OVERLOAD":
			return {"id": "overload", "vol_db": 2.0, "escalate": true}
		"FLASHOVER":
			return {"id": "flashover", "vol_db": 2.4, "escalate": true}
		"MAGNET_SNAP":
			return {"id": "magnet", "vol_db": 1.5, "escalate": true}
		"SHARD_WAVE", "BRITTLE_BURST", "SHATTER":
			return {"id": "frost", "vol_db": 1.0, "escalate": true}
		"RESONANCE_CHAIN":
			return {"id": "resonance", "vol_db": 2.2, "escalate": true}
		"FLUX_GAIN":
			return {"id": "flux", "vol_db": 0.4, "escalate": true}
		"OVERWATCH_SET", "OVERWATCH_TRIGGER":
			return {"id": "overwatch", "vol_db": 0.6, "escalate": false}
		"LAW_REWRITE":
			return {"id": "law", "vol_db": 1.0, "escalate": false}
		"SPAWN_BLOCK", "SPAWN", "SPAWN_TELEGRAPH":
			return {"id": "push" if (et == "SPAWN" and elem == EWEvents.ELEM_KINETIC) else "portal", "vol_db": 0.4, "escalate": false}
		"SPARK_CHARGE":
			return {"id": "spark", "vol_db": -1.0, "escalate": false}
		"DROP_SLAM", "PIT_KILL":
			return {"id": "push", "vol_db": 0.4, "escalate": true}
		"COLLISION", "PUSH":
			return {"id": "push", "vol_db": -0.4, "escalate": false}
		"FIRE_SPREAD":
			return {"id": "fire", "vol_db": -1.2, "escalate": false}
		"FLOW":
			return {"id": "water", "vol_db": -2.2, "escalate": false}
		"MOVE":
			if slice_empty:
				return {"id": "move", "vol_db": -4.0, "escalate": false}
			return {"id": "", "vol_db": 0.0, "escalate": false}
		"PHASE_SHIFT", "STATUS", "SURFACE":
			var mapped := _element_to_sfx(elem, sub)
			if mapped != "":
				return {"id": mapped, "vol_db": -1.2, "escalate": false}
	return {"id": "", "vol_db": 0.0, "escalate": false}


static func _element_to_sfx(elem: String, sub: String) -> String:
	match elem:
		EWEvents.ELEM_FIRE:
			return "fire"
		EWEvents.ELEM_FROST:
			return "frost"
		EWEvents.ELEM_WATER, EWEvents.ELEM_OIL:
			return "water"
		EWEvents.ELEM_SPARK:
			return "spark"
		EWEvents.ELEM_BLIGHT:
			return "blight"
		EWEvents.ELEM_KINETIC:
			return "push"
	if sub == "WATER" or sub == "OIL":
		return "water"
	return ""


static func _step_advance_after(ev_type: String) -> float:
	match ev_type:
		"OVERLOAD", "FLASHOVER":
			return MAJOR_REACTION_STEP
		"MAGNET_SNAP", "SHARD_WAVE", "BRITTLE_BURST", "PIT_KILL", "OVERWATCH_TRIGGER":
			return MEDIUM_REACTION_STEP
		"DROP_SLAM", "SPAWN_BLOCK":
			return MINOR_REACTION_STEP
	return 0.0


static func compile(events: Array, chain_name: String = "", speed_scale: float = 1.0) -> Dictionary:
	## Compiles a causal event array into synchronized visual + audio + camera-impact cues.
	var inv_speed := 1.0 / clampf(speed_scale, 0.5, 4.0)
	var max_delay := MAX_CASCADE_DELAY * inv_speed
	var cues: Array[Dictionary] = []
	var audio_cues: Array[Dictionary] = []
	var impact_cues: Array[Dictionary] = []
	var t_cursor := 0.0
	var combo_step := 0
	var enemy_acts := 0
	var slice_idx := 0
	var seen_sfx: Dictionary = {}

	for raw_ev in events:
		if not (raw_ev is Dictionary):
			continue
		var ev: Dictionary = raw_ev
		var et := String(ev.get("type", ""))
		if et == "ENEMY_ACT":
			if enemy_acts > 0:
				t_cursor = minf(max_delay, t_cursor + ENEMY_ACT_STEP * inv_speed)
				slice_idx += 1
				seen_sfx.clear()
			enemy_acts += 1
			cues.append({
				"time": t_cursor,
				"type": et,
				"slice": slice_idx,
				"event": ev,
				"element": String(ev.get("element", "")),
				"sfx_id": "",
			})
			continue

		var sfx_spec := resolve_sfx_spec(ev, seen_sfx.is_empty())
		var sfx_id := String(sfx_spec["id"])
		var emit_sfx := sfx_id != "" and not seen_sfx.has(sfx_id)
		var pitch := 1.0
		if emit_sfx:
			seen_sfx[sfx_id] = true
			var esc := bool(sfx_spec["escalate"])
			pitch = combo_pitch(combo_step) if esc else 1.0
			audio_cues.append({
				"time": t_cursor,
				"id": sfx_id,
				"vol_db": float(sfx_spec["vol_db"]),
				"pitch": pitch,
				"slice": slice_idx,
				"event_type": et,
			})
			if esc:
				combo_step += 1

		cues.append({
			"time": t_cursor,
			"type": et,
			"slice": slice_idx,
			"event": ev,
			"element": String(ev.get("element", "")),
			"sfx_id": sfx_id if emit_sfx else "",
			"pitch": pitch,
		})

		var imp_lvl := _impact_level(et)
		if imp_lvl > 0:
			var imp_pos: Vector2i = ev.get("pos", ev.get("to", Vector2i(-1, -1)))
			var imp_from: Vector2i = ev.get("from", Vector2i(-1, -1))
			var imp_dir := Vector2.ZERO
			if imp_from.x >= 0 and imp_pos.x >= 0 and imp_from != imp_pos:
				imp_dir = Vector2(imp_pos - imp_from).normalized()
			impact_cues.append({
				"time": t_cursor,
				"level": imp_lvl,
				"type": et,
				"pos": imp_pos,
				"dir": imp_dir,
			})

		var step_dt := _step_advance_after(et) * inv_speed
		if step_dt > 0.0:
			t_cursor = minf(max_delay, t_cursor + step_dt)
			slice_idx += 1
			seen_sfx.clear()

	var total_dur := t_cursor
	if chain_name != "":
		var chain_t := minf(max_delay + 0.05 * inv_speed, t_cursor + CHAIN_TAIL_GAP * inv_speed)
		audio_cues.append({
			"time": chain_t,
			"id": "chain",
			"vol_db": 0.8,
			"pitch": combo_pitch(mini(combo_step, 4)),
			"slice": slice_idx,
			"event_type": "CHAIN_CALLOUT",
		})
		total_dur = maxf(total_dur, chain_t)

	return {
		"cues": cues,
		"audio_cues": audio_cues,
		"impact_cues": impact_cues,
		"total_duration": total_dur,
		"chain_name": chain_name,
		"slice_count": slice_idx + 1,
		"speed_scale": clampf(speed_scale, 0.5, 4.0),
	}


static func _impact_level(ev_type: String) -> int:
	match ev_type:
		"OVERLOAD", "FLASHOVER", "MAGNET_SNAP", "PIT_KILL":
			return 2
		"DROP_SLAM", "SHARD_WAVE", "BRITTLE_BURST", "RESONANCE_CHAIN", "OVERWATCH_TRIGGER":
			return 1
	return 0
