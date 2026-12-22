class_name EWBoardFX
extends RefCounted

## ELEMENT WARS - Causal Timeline FX, Hitstop, Delayed Directional Shake,
## Ghost Corpses, Procedural Vector Particles & De-Overlapped Combat Floaters.

const ELEM_FLOATER_COLORS: Dictionary = {
	EWEvents.ELEM_FIRE: Color(1.0, 0.68, 0.35),
	EWEvents.ELEM_FROST: Color(0.68, 0.96, 1.0),
	EWEvents.ELEM_BLIGHT: Color(0.66, 0.98, 0.46),
	EWEvents.ELEM_SPARK: Color(1.0, 0.94, 0.42),
}

var hitstop_timer: float = 0.0
var anim_speed: float = 1.0
var shake_enabled: bool = true
var shake_timer: float = 0.0
var shake_duration: float = 0.22
var shake_strength: float = 0.0
var shake_dir: Vector2 = Vector2.ZERO
var shake_queue: Array[Dictionary] = []
var _shake_spring: EWMotion.Spring2 = EWMotion.Spring2.new(
	EWMotion.SPRING_CAM_KICK.x, EWMotion.SPRING_CAM_KICK.y, EWMotion.SPRING_CAM_KICK.z, Vector2.ZERO
)
var _fx_clock: float = 0.0

var visual_offsets: Dictionary = {} # body_id -> { "offset": Vector2, "delay": float }
var body_flashes: Dictionary = {} # body_id -> { "life": float, "max_life": float, "delay": float, "color": Color, "pop": float }
var ghost_bodies: Array[Dictionary] = [] # killed units visible until fatal frame delay triggers shatter/pit-spiral
var particles: Array[Dictionary] = []
var ambient_particles: Array[Dictionary] = []
var floaters: Array[Dictionary] = []
var fx_bolts: Array[Dictionary] = []
var fx_rings: Array[Dictionary] = []


func clear() -> void:
	hitstop_timer = 0.0
	shake_timer = 0.0
	shake_strength = 0.0
	shake_dir = Vector2.ZERO
	shake_queue.clear()
	_shake_spring.snap(Vector2.ZERO)
	visual_offsets.clear()
	body_flashes.clear()
	ghost_bodies.clear()
	particles.clear()
	floaters.clear()
	fx_bolts.clear()
	fx_rings.clear()


func get_time_scale() -> float:
	## Unified hitstop time dilation consumed identically by 2D FX, 3D VFX & 3D Unit Rigs.
	return 0.08 if hitstop_timer > 0.0 else 1.0


func has_active_fx() -> bool:
	return (
		hitstop_timer > 0.0 or shake_timer > 0.0 or not shake_queue.is_empty() or
		not _shake_spring.is_settled(Vector2.ZERO, 0.25) or
		not visual_offsets.is_empty() or not body_flashes.is_empty() or
		not ghost_bodies.is_empty() or not particles.is_empty() or
		not floaters.is_empty() or not fx_bolts.is_empty() or not fx_rings.is_empty()
	)


func trigger_shake(strength: float = 6.0, duration: float = 0.22, dir: Vector2 = Vector2.ZERO, delay: float = 0.0) -> void:
	if not shake_enabled:
		return
	if delay > 0.005:
		shake_queue.append({"delay": delay, "strength": strength, "duration": duration, "dir": dir})
		return
	shake_strength = maxf(shake_strength, strength)
	shake_timer = maxf(shake_timer, duration)
	shake_duration = maxf(0.08, maxf(shake_duration, duration))
	if dir.length_squared() > 0.01:
		shake_dir = dir.normalized()
		_shake_spring.kick(shake_dir * strength * 0.85)
	else:
		_shake_spring.kick(Vector2(0.32, 0.95).normalized() * strength * 0.65)


func compute_shake_offset(anim_time: float) -> Vector2:
	if not shake_enabled:
		return Vector2.ZERO
	var out := _shake_spring.y
	if shake_timer > 0.0:
		var k := clampf(shake_timer / maxf(0.08, shake_duration), 0.0, 1.0)
		var decay := k * k * k
		out += Vector2(sin(anim_time * 38.0), cos(anim_time * 31.0)) * (shake_strength * 0.42 * decay)
	return out if out.length_squared() > 0.002 else Vector2.ZERO


func tick(delta: float, board_rect: Rect2, ambient_temp: int, wind: int) -> void:
	var raw_dt := clampf(delta, 0.0, 0.08)
	_fx_clock += raw_dt
	# Spring punch ticks smoothly even across micro-hitstop for crisp tactile recoil
	if shake_enabled:
		_shake_spring.step(raw_dt, Vector2.ZERO)
	else:
		_shake_spring.snap(Vector2.ZERO)

	if hitstop_timer > 0.0:
		hitstop_timer = maxf(0.0, hitstop_timer - raw_dt)
		if shake_timer > 0.0:
			shake_timer = maxf(0.0, shake_timer - raw_dt * 0.35)
		return

	var spd := clampf(anim_speed, 0.5, 4.0)
	var eff_dt := raw_dt * spd

	if shake_timer > 0.0:
		shake_timer = maxf(0.0, shake_timer - raw_dt)
		if shake_timer <= 0.0:
			shake_strength = 0.0
			shake_dir = Vector2.ZERO

	for i in range(shake_queue.size() - 1, -1, -1):
		shake_queue[i]["delay"] = float(shake_queue[i]["delay"]) - raw_dt
		if float(shake_queue[i]["delay"]) <= 0.0:
			var sq: Dictionary = shake_queue[i]
			shake_queue.remove_at(i)
			trigger_shake(float(sq["strength"]), float(sq["duration"]), sq["dir"] as Vector2, 0.0)

	for bid in visual_offsets.keys():
		var raw_v: Variant = visual_offsets[bid]
		if raw_v is Dictionary:
			var vd: Dictionary = raw_v
			var dly: float = float(vd.get("delay", 0.0))
			if dly > 0.0:
				vd["delay"] = maxf(0.0, dly - raw_dt)
				continue
			var off: Vector2 = EWMotion.damp_v2(vd.get("offset", Vector2.ZERO) as Vector2, Vector2.ZERO, 19.0, eff_dt)
			if off.length() < 0.7:
				visual_offsets.erase(bid)
			else:
				vd["offset"] = off
		elif raw_v is Vector2:
			var off2: Vector2 = EWMotion.damp_v2(raw_v as Vector2, Vector2.ZERO, 19.0, eff_dt)
			if off2.length() < 0.7:
				visual_offsets.erase(bid)
			else:
				visual_offsets[bid] = off2

	for bid in body_flashes.keys():
		var bf: Dictionary = body_flashes[bid]
		var dly: float = float(bf.get("delay", 0.0))
		if dly > 0.0:
			bf["delay"] = maxf(0.0, dly - raw_dt)
			continue
		bf["life"] = float(bf["life"]) - eff_dt
		if float(bf["life"]) <= 0.0:
			body_flashes.erase(bid)

	for i in range(ghost_bodies.size() - 1, -1, -1):
		var gb: Dictionary = ghost_bodies[i]
		var dly: float = float(gb.get("delay", 0.0))
		if dly > 0.0:
			gb["delay"] = maxf(0.0, dly - raw_dt)
			continue
		if not bool(gb.get("burst_done", false)):
			gb["burst_done"] = true
			var bcol: Color = gb.get("burst_color", Color(1.0, 0.45, 0.35))
			spawn_burst(gb["pos_px"] as Vector2, bcol, 14 if not bool(gb.get("pit_fall", false)) else 8, 120.0)
			if bool(gb.get("hitstop", false)):
				hitstop_timer = maxf(hitstop_timer, 0.044)
		gb["life"] = float(gb["life"]) - eff_dt
		if float(gb["life"]) <= 0.0:
			ghost_bodies.remove_at(i)

	for i in range(particles.size() - 1, -1, -1):
		var pt: Dictionary = particles[i]
		var dly: float = float(pt.get("delay", 0.0))
		if dly > 0.0:
			pt["delay"] = maxf(0.0, dly - raw_dt)
			continue
		pt["life"] = float(pt["life"]) - eff_dt
		if float(pt["life"]) <= 0.0:
			particles.remove_at(i)
			continue
		var vel: Vector2 = pt["vel"]
		vel *= pow(0.18, eff_dt)
		vel.y += float(pt.get("gravity", 40.0)) * eff_dt
		pt["vel"] = vel
		pt["pos"] = (pt["pos"] as Vector2) + vel * eff_dt

	_tick_timed_list(floaters, eff_dt, raw_dt, -26.0)
	_tick_timed_list(fx_bolts, eff_dt, raw_dt)
	_tick_timed_list(fx_rings, eff_dt, raw_dt)
	_tick_ambient_particles(raw_dt, board_rect, ambient_temp, wind)


static func _tick_timed_list(items: Array[Dictionary], life_dt: float, delay_dt: float, drift_y: float = 0.0) -> void:
	for i in range(items.size() - 1, -1, -1):
		var it := items[i]
		if float(it.get("delay", 0.0)) > 0.0:
			it["delay"] = maxf(0.0, float(it["delay"]) - delay_dt)
			continue
		it["life"] = float(it["life"]) - life_dt
		if drift_y != 0.0:
			it["pos_px"] = (it["pos_px"] as Vector2) + Vector2(0.0, drift_y * life_dt)
		if float(it["life"]) <= 0.0:
			items.remove_at(i)


func _tick_ambient_particles(delta: float, board_rect: Rect2, ambient_temp: int, wind: int) -> void:
	if board_rect.size.x < 10.0 or ambient_temp == EWTypes.AmbientTemp.TEMPERATE:
		ambient_particles.clear()
		return
	var target_count := 16
	var wv := Vector2(EWTypes.dir_vec(wind)) * 22.0 if wind != EWTypes.Dir.NONE else Vector2.ZERO
	while ambient_particles.size() < target_count:
		var is_frost := ambient_temp == EWTypes.AmbientTemp.FROST
		ambient_particles.append({
			"pos": board_rect.position + Vector2(randf() * board_rect.size.x, randf() * board_rect.size.y),
			"vel": (Vector2(randf_range(-8, 8), randf_range(12, 26)) if is_frost else Vector2(randf_range(-10, 10), randf_range(-28, -12))),
			"sz": randf_range(1.6, 3.0) if is_frost else randf_range(1.5, 2.7),
			"alpha": randf_range(0.22, 0.50),
			"phase": randf() * TAU,
		})
	for ap: Dictionary in ambient_particles:
		var p: Vector2 = (ap["pos"] as Vector2) + ((ap["vel"] as Vector2) + wv) * delta
		if p.x < board_rect.position.x:
			p.x += board_rect.size.x
		elif p.x > board_rect.end.x:
			p.x -= board_rect.size.x
		if p.y < board_rect.position.y:
			p.y += board_rect.size.y
		elif p.y > board_rect.end.y:
			p.y -= board_rect.size.y
		ap["pos"] = p
		ap["phase"] = float(ap["phase"]) + delta * 3.0


func spawn_burst(center: Vector2, col: Color, count: int, speed: float, delay: float = 0.0, gravity: float = 45.0) -> void:
	for i in range(count):
		var ang := (TAU * float(i) / float(maxi(1, count))) + randf_range(-0.28, 0.28)
		var spd := speed * randf_range(0.45, 1.18)
		particles.append({
			"pos": center + Vector2(cos(ang), sin(ang)) * randf_range(2.0, 6.0),
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"color": col.lightened(randf_range(-0.08, 0.24)),
			"size": randf_range(2.2, 4.8),
			"life": randf_range(0.24, 0.48),
			"max_life": 0.48,
			"delay": delay,
			"gravity": gravity,
		})


func spawn_event_fx(
	state: EWState,
	events: Array,
	tile_size: float,
	tile_center_fn: Callable,
	text_formatter: Callable = Callable()
) -> void:
	play_timeline(state, EWTimeline.compile(events), tile_size, tile_center_fn, text_formatter)


func play_timeline(
	state: EWState,
	timeline: Dictionary,
	tile_size: float,
	tile_center_fn: Callable,
	text_formatter: Callable = Callable()
) -> void:
	## Executes visual FX directly from a compiled EWTimeline (bit-exact sync with EWAudio).
	if state == null:
		return
	var tile_slots: Dictionary = {} # Vector2i -> int for de-overlapped vertical stacking!
	var cues: Array = timeline.get("cues", [])

	for raw_cue in cues:
		if not (raw_cue is Dictionary):
			continue
		var cue: Dictionary = raw_cue
		var cascade_delay: float = float(cue.get("time", 0.0))
		var ev: Dictionary = cue.get("event", {})
		var et: String = String(cue.get("type", ev.get("type", "")))
		var elem: String = String(cue.get("element", ev.get("element", "")))
		match et:
			"ENEMY_ACT":
				var ep: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if state.in_bounds(ep):
					add_ring(tile_center_fn.call(ep), Color(1.0, 0.36, 0.38), tile_size * 0.78, 0.30, cascade_delay)
			"MOVE", "PUSH", "MAGNET_SNAP":
				var bid: String = String(ev.get("body_id", ""))
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				if bid != "" and state.in_bounds(fp) and state.in_bounds(tp) and fp != tp:
					var fp_px: Vector2 = tile_center_fn.call(fp)
					var tp_px: Vector2 = tile_center_fn.call(tp)
					var seg_off := fp_px - tp_px
					if visual_offsets.has(bid) and visual_offsets[bid] is Dictionary:
						visual_offsets[bid]["offset"] = (visual_offsets[bid]["offset"] as Vector2) + seg_off
					else:
						visual_offsets[bid] = {"offset": seg_off, "delay": cascade_delay}
					if et == "PUSH":
						spawn_burst(fp_px, Color(0.85, 0.88, 0.94, 0.8), 4, 58.0, cascade_delay, 0.0)
				if et == "MAGNET_SNAP" and state.in_bounds(fp) and state.in_bounds(tp):
					var m_from: Vector2 = tile_center_fn.call(fp)
					var m_to: Vector2 = tile_center_fn.call(tp)
					add_bolt(m_from, m_to, Color(0.42, 0.90, 1.0), 4.0, 0.48, cascade_delay)
					add_floater(tp, tile_center_fn.call(tp), _ev_label(ev, "磁極相吸!", text_formatter), Color(0.55, 0.95, 1.0), cascade_delay, tile_slots)
					spawn_burst(m_to, Color(0.45, 0.92, 1.0), 10, 110.0, cascade_delay)
					trigger_shake(8.5, 0.24, m_to - m_from, cascade_delay)
					if cascade_delay <= 0.01:
						hitstop_timer = maxf(hitstop_timer, 0.038)
			"DAMAGE":
				var p: Vector2i = ev.get("pos", Vector2i(-1, -1))
				var bid: String = String(ev.get("body_id", ""))
				if bid != "":
					body_flashes[bid] = {
						"life": 0.14, "max_life": 0.14, "delay": cascade_delay,
						"color": Color(1.0, 0.96, 0.86), "pop": 0.16,
					}
				if state.in_bounds(p):
					var is_pierce := bool(ev.get("pierce", false))
					var col := Color(1.0, 0.92, 0.30) if is_pierce else Color(1.0, 0.45, 0.38)
					add_floater(p, tile_center_fn.call(p), _ev_label(ev, "", text_formatter), col, cascade_delay, tile_slots)
					spawn_burst(tile_center_fn.call(p), col, 6, 82.0, cascade_delay)
			"DEATH", "PIT_KILL", "SHATTER":
				var dp: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if state.in_bounds(dp):
					var is_pit := (et == "PIT_KILL" or String(ev.get("source", "")) == "PIT_FALL")
					var sc: String = String(ev.get("short_code", ""))
					var dp_px: Vector2 = tile_center_fn.call(dp)
					if sc != "":
						var bcol := Color(0.58, 0.92, 1.0) if et == "SHATTER" else Color(1.0, 0.38, 0.34)
						ghost_bodies.append({
							"coord": dp,
							"pos_px": dp_px,
							"short_code": sc,
							"faction": int(ev.get("faction", EWTypes.Faction.ENEMY)),
							"archetype": String(ev.get("archetype", "")),
							"delay": cascade_delay,
							"life": 0.26 if is_pit else 0.14,
							"max_life": 0.26 if is_pit else 0.14,
							"pit_fall": is_pit,
							"burst_color": bcol,
							"burst_done": false,
							"hitstop": et == "PIT_KILL",
						})
					if et == "PIT_KILL":
						add_ring(dp_px, Color(1.0, 0.30, 0.42), tile_size * 0.95, 0.36, cascade_delay)
						add_floater(dp, dp_px, _ev_label(ev, "墜淵秒殺!", text_formatter), Color(1.0, 0.38, 0.44), cascade_delay, tile_slots)
						trigger_shake(7.0, 0.22, Vector2.DOWN, cascade_delay)
					elif et == "SHATTER":
						spawn_burst(dp_px, Color(0.70, 0.96, 1.0), 10, 105.0, cascade_delay)
			"OVERLOAD":
				var org: Vector2i = ev.get("pos", Vector2i(-1, -1))
				_spawn_network_bolts(ev, tile_center_fn, Color(1.0, 0.94, 0.32), 3.5, 0.48, cascade_delay)
				if state.in_bounds(org):
					_spawn_impact(org, tile_center_fn.call(org), tile_size * 1.45, 0.42, Color(1.0, 0.94, 0.34),
						"⚡ " + _ev_label(ev, "過載震爆!", text_formatter), cascade_delay, tile_slots, [14, 130.0, 10.0])
				trigger_shake(8.5, 0.25, Vector2.ZERO, cascade_delay)
				if cascade_delay <= 0.01:
					hitstop_timer = maxf(hitstop_timer, 0.044)
			"FLASHOVER":
				var org: Vector2i = ev.get("pos", Vector2i(-1, -1))
				for t in ev.get("tiles", []):
					if t is Vector2i and state.in_bounds(t):
						var tpx: Vector2 = tile_center_fn.call(t)
						add_ring(tpx, Color(1.0, 0.48, 0.14), tile_size * 1.22, 0.44, cascade_delay)
						spawn_burst(tpx, Color(1.0, 0.56, 0.16), 7, 118.0, cascade_delay, -18.0)
				if state.in_bounds(org):
					add_floater(org, tile_center_fn.call(org), "💥 " + _ev_label(ev, "炭煙閃爆!", text_formatter), Color(1.0, 0.66, 0.24), cascade_delay, tile_slots)
				trigger_shake(9.5, 0.28, Vector2.ZERO, cascade_delay)
				if cascade_delay <= 0.01:
					hitstop_timer = maxf(hitstop_timer, 0.048)
			"SPARK_CHARGE":
				_spawn_network_bolts(ev, tile_center_fn, Color(0.45, 0.90, 1.0), 2.3, 0.34, cascade_delay)
			"SHARD_WAVE":
				var fpx: Vector2 = tile_center_fn.call(ev.get("from", Vector2i.ZERO))
				var st_p: Vector2i = ev.get("to", Vector2i.ZERO)
				var tpx: Vector2 = tile_center_fn.call(st_p)
				add_bolt(fpx, tpx, Color(0.72, 0.96, 1.0), 4.0, 0.42, cascade_delay)
				spawn_burst(tpx, Color(0.76, 0.98, 1.0), 10, 110.0, cascade_delay)
				add_floater(st_p, tpx, _ev_label(ev, "冰晶飛濺!", text_formatter), Color(0.72, 0.97, 1.0), cascade_delay, tile_slots)
				trigger_shake(6.0, 0.19, tpx - fpx, cascade_delay)
			"BRITTLE_BURST":
				var bp: Vector2i = ev.get("pos", Vector2i.ZERO)
				_spawn_impact(bp, tile_center_fn.call(bp), tile_size * 0.96, 0.34, Color(1.0, 0.54, 0.80),
					_ev_label(ev, "碎甲爆發!", text_formatter), cascade_delay, tile_slots, [11, 120.0, 45.0])
				trigger_shake(7.2, 0.21, Vector2.ZERO, cascade_delay)
			"DROP_SLAM":
				var dp: Vector2i = ev.get("pos", Vector2i.ZERO)
				_spawn_impact(dp, tile_center_fn.call(dp), tile_size * 0.94, 0.34, Color(0.98, 0.78, 0.40),
					_ev_label(ev, "高台墜撞!", text_formatter), cascade_delay, tile_slots, [9, 98.0, 25.0])
				trigger_shake(6.5, 0.20, Vector2.DOWN, cascade_delay)
			"RESONANCE_CHAIN":
				var rp: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if state.in_bounds(rp):
					_spawn_impact(rp, tile_center_fn.call(rp), tile_size * 1.35, 0.50, Color(1.0, 0.90, 0.40),
						_ev_label(ev, "✦ 雙軸共鳴！", text_formatter), cascade_delay, tile_slots, [12, 95.0, -25.0])
			"OVERWATCH_TRIGGER":
				var op: Vector2i = ev.get("pos", Vector2i.ZERO)
				_spawn_impact(op, tile_center_fn.call(op), tile_size * 1.12, 0.40, Color(1.0, 0.90, 0.40),
					_ev_label(ev, "延時觸發!", text_formatter), cascade_delay, tile_slots)
				trigger_shake(5.8, 0.18, Vector2.ZERO, cascade_delay)
			"SPAWN_BLOCK", "SPAWN", "SPAWN_TELEGRAPH":
				var sp_p: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if state.in_bounds(sp_p):
					var scol := Color(1.0, 0.86, 0.32) if et == "SPAWN_BLOCK" else Color(0.95, 0.32, 0.58)
					_spawn_impact(sp_p, tile_center_fn.call(sp_p), tile_size * 1.05, 0.40, scol,
						_ev_label(ev, "", text_formatter), cascade_delay, tile_slots)
					if et == "SPAWN_BLOCK":
						trigger_shake(5.5, 0.17, Vector2.ZERO, cascade_delay)
			"PHASE_SHIFT", "STATUS", "FIRE_SPREAD", "FLUX_GAIN", "FLUX_OVERCHARGE", "INTENT_CANCEL", "OVERWATCH_SET", "LAW_REWRITE":
				var p: Vector2i = ev.get("pos", Vector2i(-1, -1))
				var txt := _ev_label(ev, "", text_formatter)
				if txt != "" and state.in_bounds(p):
					var col: Color = Color(1.0, 0.88, 0.38) if et in ["FLUX_GAIN", "FLUX_OVERCHARGE"] else (
						Color(1.0, 0.68, 0.35) if et == "FIRE_SPREAD" else ELEM_FLOATER_COLORS.get(elem, Color(0.84, 0.95, 1.0)) as Color
					)
					add_floater(p, tile_center_fn.call(p), txt, col, cascade_delay, tile_slots)


func _spawn_network_bolts(
	ev: Dictionary, tile_center_fn: Callable, col: Color, w: float, dur: float, delay: float
) -> void:
	var edges: Array = ev.get("edges", [])
	if not edges.is_empty():
		for pair: Array in edges:
			if pair.size() == 2:
				add_bolt(tile_center_fn.call(pair[0]), tile_center_fn.call(pair[1]), col, w, dur, delay)
	else:
		var org: Vector2i = ev.get("pos", Vector2i(-1, -1))
		for t in ev.get("tiles", []):
			if t is Vector2i and t != org:
				add_bolt(tile_center_fn.call(org), tile_center_fn.call(t), col, w, dur, delay)


func _spawn_impact(
	coord: Vector2i, center_px: Vector2, ring_r: float, ring_dur: float,
	col: Color, fl_txt: String, delay: float, tile_slots: Dictionary, burst: Array = []
) -> void:
	add_ring(center_px, col, ring_r, ring_dur, delay)
	if burst.size() >= 3:
		spawn_burst(center_px, col, int(burst[0]), float(burst[1]), delay, float(burst[2]))
	add_floater(coord, center_px, fl_txt, col, delay, tile_slots)


static func _ev_label(ev: Dictionary, fallback: String, text_formatter: Callable) -> String:
	if text_formatter.is_valid():
		var formatted := String(text_formatter.call(ev))
		if formatted != "":
			return formatted
	var raw := String(ev.get("text", ""))
	return raw if raw != "" else fallback


func add_floater(coord: Vector2i, center_px: Vector2, text: String, col: Color, delay: float, tile_slots: Dictionary) -> void:
	if text.is_empty():
		return
	var slot := int(tile_slots.get(coord, 0))
	tile_slots[coord] = slot + 1
	var y_stack := -10.0 - float(slot) * 18.0
	floaters.append({
		"coord": coord,
		"slot": slot,
		"pos_px": center_px + Vector2(0.0, y_stack),
		"text": text,
		"color": col,
		"delay": delay,
		"life": 1.12,
		"max_life": 1.12,
	})


func add_bolt(from_px: Vector2, to_px: Vector2, col: Color, w: float, dur: float, delay: float = 0.0) -> void:
	fx_bolts.append({
		"from_px": from_px,
		"to_px": to_px,
		"color": col,
		"width": w,
		"delay": delay,
		"life": dur,
		"max_life": dur,
	})


func add_ring(center_px: Vector2, col: Color, max_r: float, dur: float, delay: float = 0.0) -> void:
	fx_rings.append({
		"center_px": center_px,
		"color": col,
		"max_r": max_r,
		"delay": delay,
		"life": dur,
		"max_life": dur,
	})


func get_visual_offset(body_id: String) -> Vector2:
	if not visual_offsets.has(body_id):
		return Vector2.ZERO
	var raw_v: Variant = visual_offsets[body_id]
	if raw_v is Dictionary:
		return raw_v.get("offset", Vector2.ZERO)
	if raw_v is Vector2:
		return raw_v
	return Vector2.ZERO


func get_flash_alpha(body_id: String) -> float:
	if not body_flashes.has(body_id):
		return 0.0
	var bf: Dictionary = body_flashes[body_id]
	if float(bf.get("delay", 0.0)) > 0.0:
		return 0.0
	return clampf(float(bf["life"]) / maxf(0.01, float(bf["max_life"])), 0.0, 1.0)


func get_scale_pop(body_id: String) -> float:
	var a := get_flash_alpha(body_id)
	if a <= 0.0:
		return 1.0
	return 1.0 + sin(a * PI) * float(body_flashes[body_id].get("pop", 0.14))


func draw_ambient(canvas: CanvasItem, ambient_temp: int) -> void:
	if ambient_particles.is_empty():
		return
	var is_frost := ambient_temp == EWTypes.AmbientTemp.FROST
	for ap: Dictionary in ambient_particles:
		var a := float(ap["alpha"]) * (0.7 + 0.3 * sin(float(ap["phase"])))
		var col := Color(0.82, 0.96, 1.0, a) if is_frost else Color(1.0, 0.56, 0.20, a)
		canvas.draw_circle(ap["pos"] as Vector2, float(ap["sz"]), col)


func draw_ghosts(canvas: CanvasItem, font: Font, tile_size: float) -> void:
	for gb: Dictionary in ghost_bodies:
		var waiting := float(gb.get("delay", 0.0)) > 0.0
		var k := 1.0 if waiting else clampf(float(gb["life"]) / maxf(0.01, float(gb["max_life"])), 0.0, 1.0)
		var scale_f := (0.2 + 0.8 * k) if (bool(gb.get("pit_fall", false)) and not waiting) else (1.0 if waiting else 1.0 + (1.0 - k) * 0.25)
		var rad := tile_size * 0.32 * scale_f
		var center: Vector2 = gb["pos_px"]
		var faction := int(gb.get("faction", EWTypes.Faction.ENEMY))
		var col := Color(0.72, 0.18, 0.24, k) if faction == EWTypes.Faction.ENEMY else Color(0.55, 0.65, 0.78, k)
		if not waiting and not bool(gb.get("pit_fall", false)):
			col = col.lerp(Color(1.0, 0.96, 0.92, k), 0.7)
		var sides := 4 if faction == EWTypes.Faction.ENEMY else 6
		var pts := PackedVector2Array()
		var rot := (1.0 - k) * 3.8 if (bool(gb.get("pit_fall", false)) and not waiting) else 0.0
		for i in range(sides):
			var ang := (TAU * float(i) / float(sides)) - PI * 0.5 + rot
			pts.append(center + Vector2(cos(ang), sin(ang)) * rad)
		canvas.draw_colored_polygon(pts, col)
		var fsz := maxi(10, int(roundf(16.0 * scale_f)))
		canvas.draw_string(font, center + Vector2(-fsz * 0.5, fsz * 0.35), String(gb["short_code"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(1, 1, 1, k))


func draw_overlays(canvas: CanvasItem, font: Font) -> void:
	for ring: Dictionary in fx_rings:
		if float(ring.get("delay", 0.0)) > 0.0:
			continue
		var u: float = clampf(1.0 - float(ring["life"]) / maxf(0.01, float(ring["max_life"])), 0.0, 1.0)
		var env := EWMotion.ring_expansion(u)
		var col: Color = ring["color"]
		var rad := float(ring["max_r"]) * float(env["scale_frac"])
		var a := float(env["alpha"])
		canvas.draw_arc(ring["center_px"] as Vector2, rad, 0, TAU, 32, Color(col.r, col.g, col.b, a), 3.4 * a + 1.0)
		canvas.draw_arc(ring["center_px"] as Vector2, rad * 0.76, 0, TAU, 24, Color(1, 1, 1, a * 0.52 + float(env["flash"]) * 0.35), 1.5 * a + 0.5)

	var bolt_tick := int(floor(_fx_clock * 22.0))
	for bi in range(fx_bolts.size()):
		var bolt: Dictionary = fx_bolts[bi]
		if float(bolt.get("delay", 0.0)) > 0.0:
			continue
		var u: float = clampf(1.0 - float(bolt["life"]) / maxf(0.01, float(bolt["max_life"])), 0.0, 1.0)
		var env_a := pow(1.0 - u, 1.35)
		var w_env := maxf(0.35, pow(sin(clampf(u, 0.02, 0.98) * PI), 0.45)) * (1.0 - u * 0.35)
		var col: Color = bolt["color"]
		var p1: Vector2 = bolt["from_px"]
		var p2: Vector2 = bolt["to_px"]
		var seed_v := float(bolt_tick * 13 + bi * 29)
		var j1 := Vector2(sin(seed_v * 1.7) * 6.0, cos(seed_v * 2.3) * 6.0)
		var j2 := Vector2(cos(seed_v * 1.9 + 1.4) * 6.0, sin(seed_v * 2.7 + 0.8) * 6.0)
		var m1 := p1.lerp(p2, 0.33) + j1
		var m2 := p1.lerp(p2, 0.67) + j2
		var poly := PackedVector2Array([p1, m1, m2, p2])
		var bw := float(bolt["width"]) * w_env
		canvas.draw_polyline(poly, Color(col.r, col.g, col.b, env_a * 0.38), bw * 2.1, true)
		canvas.draw_polyline(poly, Color(col.r, col.g, col.b, env_a), bw, true)
		canvas.draw_polyline(poly, Color(1.0, 1.0, 1.0, env_a * 0.78), maxf(1.0, bw * 0.38), true)

	for pt: Dictionary in particles:
		if float(pt.get("delay", 0.0)) > 0.0:
			continue
		var k: float = clampf(float(pt["life"]) / maxf(0.01, float(pt["max_life"])), 0.0, 1.0)
		var col: Color = pt["color"]
		col.a *= EWMotion.ease_out_cubic(k)
		var sz := float(pt["size"]) * (0.35 + 0.65 * EWMotion.ease_out_cubic(k))
		canvas.draw_rect(Rect2((pt["pos"] as Vector2) - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), col, true)

	for fl: Dictionary in floaters:
		if float(fl.get("delay", 0.0)) > 0.0:
			continue
		var u: float = clampf(1.0 - float(fl["life"]) / maxf(0.01, float(fl["max_life"])), 0.0, 1.0)
		var env := EWMotion.floater_envelope(u)
		var alpha := float(env["alpha"])
		var fsz := maxi(10, int(round(13.0 * float(env["scale"]))))
		var txt: String = String(fl["text"])
		var col: Color = fl["color"]
		col.a = alpha
		var t_sz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
		var pos: Vector2 = (fl["pos_px"] as Vector2) - Vector2(t_sz.x * 0.5, 0.0)
		var pill := Rect2(pos + Vector2(-5, -float(fsz) + 1.0), Vector2(t_sz.x + 10, float(fsz) + 3.0))
		canvas.draw_rect(pill, Color(0.04, 0.05, 0.09, alpha * 0.78), true)
		canvas.draw_string(font, pos + Vector2(0, 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, col)
