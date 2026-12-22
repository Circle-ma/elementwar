class_name EWDioramaFX3D
extends Node3D

## ELEMENT WARS v5 - Real 3D Papercraft VFX Engine (Consumes Unified EWTimeline)
## Renders 3D lightning arcs, magnetic beams, expanding shockwave rings, tumbling 3D cut-paper
## confetti shards (MultiMeshInstance3D), and biome ambient motes (dust/embers/paper snow).

const MAX_SHARDS: int = 180
const MAX_AMBIENT: int = 56
const VFX_SHEETS: Dictionary = {
	"fire": "res://assets/papercraft/vfx/vfx_fire_sheet.png",
	"ice": "res://assets/papercraft/vfx/vfx_ice_sheet.png",
	"spark": "res://assets/papercraft/vfx/vfx_spark_sheet.png",
	"smoke": "res://assets/papercraft/vfx/vfx_smoke_sheet.png",
}

var _bolts_root: Node3D = null
var _rings_root: Node3D = null
var _flip_root: Node3D = null
var _shards_mm: MultiMeshInstance3D = null
var _ambient_mm: MultiMeshInstance3D = null
var _sheet_cache: Dictionary = {}

var _bolts: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _flipbooks: Array[Dictionary] = []
var _flashes: Array[Dictionary] = []
var _shards: Array[Dictionary] = []
var _ambient: Array[Dictionary] = []
var _last_ambient_biome: int = -99
var _board_w: float = 8.0
var _board_h: float = 8.0
var _fx_time: float = 0.0


func _ready() -> void:
	_bolts_root = Node3D.new()
	add_child(_bolts_root)
	_rings_root = Node3D.new()
	add_child(_rings_root)
	_flip_root = Node3D.new()
	add_child(_flip_root)
	_setup_shard_multimesh()
	_setup_ambient_multimesh()


func _setup_shard_multimesh() -> void:
	_shards_mm = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = MAX_SHARDS
	var tri := PrismMesh.new()
	tri.size = Vector3(0.11, 0.13, 0.015)
	mm.mesh = tri
	_shards_mm.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.72
	mat.emission_enabled = true
	mat.emission = Color(0.18, 0.16, 0.14)
	mat.emission_energy_multiplier = 0.35
	_shards_mm.material_override = mat
	_shards_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shards_mm)
	_hide_all_mm(mm)


func _setup_ambient_multimesh() -> void:
	_ambient_mm = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = MAX_AMBIENT
	# Soft glowing spherical sunlit motes / molten forge embers / crystalline frost sparkles!
	var orb := SphereMesh.new()
	orb.radius = 0.028
	orb.height = 0.056
	orb.radial_segments = 10
	orb.rings = 6
	mm.mesh = orb
	_ambient_mm.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.emission_enabled = true
	mat.emission = Color(0.6, 0.6, 0.6)
	mat.emission_energy_multiplier = 0.65
	_ambient_mm.material_override = mat
	_ambient_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ambient_mm)
	_hide_all_mm(mm)


func _hide_all_mm(mm: MultiMesh) -> void:
	var zt := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0))
	for i in range(mm.instance_count):
		mm.set_instance_transform(i, zt)
		mm.set_instance_color(i, Color(1, 1, 1, 0))


func clear() -> void:
	for b: Dictionary in _bolts:
		var n: Node = b.get("node", null) as Node
		if is_instance_valid(n):
			n.queue_free()
	_bolts.clear()
	for r: Dictionary in _rings:
		var n: Node = r.get("node", null) as Node
		if is_instance_valid(n):
			n.queue_free()
	_rings.clear()
	for fb: Dictionary in _flipbooks:
		var fn: Node = fb.get("node", null) as Node
		if is_instance_valid(fn):
			fn.queue_free()
	_flipbooks.clear()
	for fl: Dictionary in _flashes:
		var ln: Node = fl.get("light", null) as Node
		if is_instance_valid(ln):
			ln.queue_free()
	_flashes.clear()
	_shards.clear()
	if _shards_mm != null:
		_hide_all_mm(_shards_mm.multimesh)


func set_board_bounds(w: int, h: int) -> void:
	_board_w = float(maxi(4, w))
	_board_h = float(maxi(4, h))


func play_timeline(state: EWState, timeline: Dictionary) -> void:
	if state == null:
		return
	var cues: Array = timeline.get("cues", [])
	for raw_c in cues:
		if not (raw_c is Dictionary):
			continue
		var cue: Dictionary = raw_c
		var delay := float(cue.get("time", 0.0))
		var ev: Dictionary = cue.get("event", {})
		var et := String(cue.get("type", ev.get("type", "")))
		match et:
			"OVERLOAD":
				var org: Vector2i = ev.get("pos", Vector2i(-1, -1))
				for pair in ev.get("edges", []):
					if pair is Array and (pair as Array).size() == 2:
						_queue_bolt(state, pair[0] as Vector2i, pair[1] as Vector2i, Color(1.0, 0.90, 0.28), 0.48, delay)
				if state.in_bounds(org):
					_queue_ring(state, org, Color(1.0, 0.88, 0.25), 1.65, 0.44, delay)
					_queue_flipbook(state, org, "spark", 1.75, 0.50, delay, Color(1.0, 0.90, 0.42))
					_spawn_confetti(state, org, Color(1.0, 0.90, 0.34), Color(0.68, 0.48, 1.0), 18, delay)
			"SPARK_CHARGE":
				for pair in ev.get("edges", []):
					if pair is Array and (pair as Array).size() == 2:
						_queue_bolt(state, pair[0] as Vector2i, pair[1] as Vector2i, Color(0.45, 0.92, 1.0), 0.34, delay)
			"FLASHOVER":
				for t in ev.get("tiles", []):
					if t is Vector2i and state.in_bounds(t as Vector2i):
						_queue_ring(state, t as Vector2i, Color(1.0, 0.42, 0.10), 1.35, 0.46, delay)
						_queue_flipbook(state, t as Vector2i, "fire", 1.65, 0.52, delay, Color(1.0, 0.52, 0.16))
						_spawn_confetti(state, t as Vector2i, Color(1.0, 0.46, 0.14), Color(1.0, 0.88, 0.34), 10, delay)
			"MAGNET_SNAP":
				var fp: Vector2i = ev.get("from", Vector2i(-1, -1))
				var tp: Vector2i = ev.get("to", Vector2i(-1, -1))
				if state.in_bounds(fp) and state.in_bounds(tp):
					_queue_bolt(state, fp, tp, Color(0.32, 0.86, 1.0), 0.45, delay)
					_queue_flipbook(state, tp, "spark", 1.25, 0.42, delay, Color(0.42, 0.88, 1.0))
					_spawn_confetti(state, tp, Color(0.38, 0.88, 1.0), Color(0.92, 0.80, 0.48), 12, delay)
			"SHARD_WAVE":
				var sf: Vector2i = ev.get("from", Vector2i(-1, -1))
				var st_p: Vector2i = ev.get("to", Vector2i(-1, -1))
				if state.in_bounds(sf) and state.in_bounds(st_p):
					_queue_bolt(state, sf, st_p, Color(0.55, 0.96, 1.0), 0.40, delay)
					_queue_flipbook(state, st_p, "ice", 1.55, 0.48, delay, Color(0.36, 0.92, 1.0))
					_spawn_confetti(state, st_p, Color(0.38, 0.92, 1.0), Color(0.96, 0.99, 1.0), 14, delay)
			"BRITTLE_BURST", "SHATTER":
				var bp: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if state.in_bounds(bp):
					var col := Color(0.42, 0.92, 1.0) if et == "SHATTER" else Color(1.0, 0.42, 0.72)
					_queue_ring(state, bp, col, 1.15, 0.36, delay)
					_queue_flipbook(state, bp, "ice", 1.45, 0.46, delay, col)
					_spawn_confetti(state, bp, col, Color(0.98, 0.95, 0.90), 16, delay)
			"DEATH", "PIT_KILL", "DROP_SLAM":
				var dp: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if state.in_bounds(dp):
					var col := Color(0.96, 0.24, 0.42) if et != "DROP_SLAM" else Color(0.98, 0.76, 0.32)
					_queue_ring(state, dp, col, 1.10, 0.36, delay)
					_queue_flipbook(state, dp, "smoke", 1.45, 0.56, delay, col)
					_spawn_confetti(state, dp, col, Color(0.92, 0.84, 0.62), 16, delay)
			"RESONANCE_CHAIN", "OVERWATCH_TRIGGER", "LAW_REWRITE":
				var rp: Vector2i = ev.get("pos", Vector2i(-1, -1))
				if state.in_bounds(rp):
					var col := Color(0.76, 0.50, 1.0) if et == "LAW_REWRITE" else Color(1.0, 0.86, 0.30)
					_queue_ring(state, rp, col, 1.45, 0.48, delay)
					_spawn_confetti(state, rp, col, Color(1.0, 0.98, 0.86), 14, delay)


func _tile_fx_pos(state: EWState, c: Vector2i, y_extra: float = 0.55) -> Vector3:
	var ty := EWDioramaTerrainBuilder.unit_stand_y(state.cell_at(c))
	return EWDioramaTerrainBuilder.coord_to_world(c, ty + y_extra)


func _queue_bolt(state: EWState, from_c: Vector2i, to_c: Vector2i, col: Color, dur: float, delay: float) -> void:
	if not state.in_bounds(from_c) or not state.in_bounds(to_c) or _bolts_root == null:
		return
	var im := ImmediateMesh.new()
	var mat := EWDioramaTerrainBuilder.make_glow_mat(col, col, 2.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := EWDioramaTerrainBuilder.spawn_mesh(_bolts_root, im, mat, Vector3.ZERO, Vector3.ZERO, true)
	mi.visible = false
	_bolts.append({
		"node": mi, "mesh": im, "mat": mat,
		"p0": _tile_fx_pos(state, from_c, 0.58), "p1": _tile_fx_pos(state, to_c, 0.58),
		"color": col, "delay": delay, "life": dur, "max_life": dur, "step_accum": 1.0,
	})


func _queue_ring(state: EWState, c: Vector2i, col: Color, max_r: float, dur: float, delay: float) -> void:
	if _rings_root == null:
		return
	var mat := EWDioramaTerrainBuilder.make_glow_mat(col, col, 2.2)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mi := EWDioramaTerrainBuilder.spawn_mesh(
		_rings_root, EWDioramaTerrainBuilder.make_torus(0.42, 0.52, 24), mat, _tile_fx_pos(state, c, 0.12), Vector3.ZERO, true
	)
	mi.visible = false
	_rings.append({
		"node": mi, "mat": mat, "color": col, "max_r": max_r,
		"delay": delay, "life": dur, "max_life": dur,
	})


func _spawn_confetti(state: EWState, c: Vector2i, col_a: Color, col_b: Color, count: int, delay: float) -> void:
	var origin := _tile_fx_pos(state, c, 0.45)
	var floor_y := EWDioramaTerrainBuilder.unit_stand_y(state.cell_at(c)) + 0.04
	for i in range(count):
		if _shards.size() >= MAX_SHARDS:
			break
		var ang := (TAU * float(i) / float(maxi(1, count))) + randf_range(-0.35, 0.35)
		var spd := randf_range(1.4, 3.6)
		_shards.append({
			"pos": origin + Vector3(randf_range(-0.15, 0.15), randf_range(-0.1, 0.2), randf_range(-0.15, 0.15)),
			"vel": Vector3(cos(ang) * spd, randf_range(2.2, 4.4), sin(ang) * spd),
			"rot": Vector3(randf() * TAU, randf() * TAU, randf() * TAU),
			"rvel": Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9)),
			"color": col_a if (i % 2 == 0) else col_b,
			"floor_y": floor_y,
			"flutter_ph": randf() * TAU,
			"delay": delay,
			"life": randf_range(0.55, 0.92),
			"max_life": 0.92,
		})


func _get_sheet_tex(kind: String) -> Texture2D:
	if _sheet_cache.has(kind):
		return _sheet_cache[kind] as Texture2D
	var p := String(VFX_SHEETS.get(kind, ""))
	if p != "" and ResourceLoader.exists(p):
		var t := load(p) as Texture2D
		if t != null:
			_sheet_cache[kind] = t
			return t
	return null


func _queue_flipbook(state: EWState, c: Vector2i, kind: String, sz: float, dur: float, delay: float, light_col: Color) -> void:
	if _flip_root == null or DisplayServer.get_name() == "headless":
		return
	var tex := _get_sheet_tex(kind)
	if tex == null:
		return
	var spr := Sprite3D.new()
	spr.texture = tex
	spr.hframes = 4
	spr.vframes = 4
	spr.frame = 0
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.pixel_size = sz / 256.0
	spr.position = _tile_fx_pos(state, c, 0.68)
	spr.shaded = false
	spr.no_depth_test = false
	spr.modulate = Color(1.0, 1.0, 1.0, 0.96)
	spr.visible = false
	_flip_root.add_child(spr)
	_flipbooks.append({"node": spr, "delay": delay, "life": dur, "max_life": dur})
	if _flashes.size() < 4:
		var omni := EWDioramaTerrainBuilder.spawn_omni_light(_flip_root, spr.position, light_col, 3.8, 4.4, 1.4)
		omni.visible = false
		_flashes.append({"light": omni, "base": 3.8, "delay": delay, "life": dur * 0.72, "max_life": dur * 0.72})


func tick(delta: float, ambient_temp: int, wind: int, delay_delta: float = -1.0) -> void:
	var dt := clampf(delta, 0.0, 0.08)
	var d_dt := dt if delay_delta < 0.0 else clampf(delay_delta, 0.0, 0.08)
	_fx_time += dt
	for i in range(_flipbooks.size() - 1, -1, -1):
		var fb: Dictionary = _flipbooks[i]
		var fd := float(fb["delay"])
		if fd > 0.0:
			fb["delay"] = maxf(0.0, fd - d_dt)
			continue
		var spr: Sprite3D = fb["node"] as Sprite3D
		fb["life"] = float(fb["life"]) - dt
		if float(fb["life"]) <= 0.0:
			if is_instance_valid(spr):
				spr.queue_free()
			_flipbooks.remove_at(i)
			continue
		spr.visible = true
		var prog := clampf(1.0 - float(fb["life"]) / maxf(0.01, float(fb["max_life"])), 0.0, 0.999)
		spr.frame = mini(15, int(prog * 16.0))
		var sc := lerpf(0.72, 1.0, EWMotion.ease_out_back(minf(1.0, prog / 0.22), 1.35))
		spr.scale = Vector3.ONE * sc
		var fade := 1.0 if prog < 0.78 else (1.0 - EWMotion.ease_in_cubic((prog - 0.78) / 0.22))
		spr.modulate = Color(1.0, 1.0, 1.0, 0.96 * fade)
	for i in range(_flashes.size() - 1, -1, -1):
		var fl: Dictionary = _flashes[i]
		var ld := float(fl["delay"])
		if ld > 0.0:
			fl["delay"] = maxf(0.0, ld - d_dt)
			continue
		var lgt: OmniLight3D = fl["light"] as OmniLight3D
		fl["life"] = float(fl["life"]) - dt
		if float(fl["life"]) <= 0.0:
			if is_instance_valid(lgt):
				lgt.queue_free()
			_flashes.remove_at(i)
			continue
		lgt.visible = true
		var k := clampf(float(fl["life"]) / maxf(0.01, float(fl["max_life"])), 0.0, 1.0)
		lgt.light_energy = float(fl["base"]) * pow(k, 2.3)

	# 1. Update 3D zigzag bolts (crisp 22Hz stepped crackle + smooth width/alpha envelope)
	for i in range(_bolts.size() - 1, -1, -1):
		var b: Dictionary = _bolts[i]
		var dly := float(b["delay"])
		if dly > 0.0:
			b["delay"] = maxf(0.0, dly - d_dt)
			continue
		var mi: MeshInstance3D = b["node"] as MeshInstance3D
		b["life"] = float(b["life"]) - dt
		if float(b["life"]) <= 0.0:
			if is_instance_valid(mi):
				mi.queue_free()
			_bolts.remove_at(i)
			continue
		mi.visible = true
		var u := clampf(1.0 - float(b["life"]) / maxf(0.01, float(b["max_life"])), 0.0, 1.0)
		var accum := float(b.get("step_accum", 1.0)) + dt
		if accum >= 0.045:
			b["step_accum"] = fmod(accum, 0.045)
			var w_env := 0.058 * maxf(0.28, pow(sin(clampf(u, 0.02, 0.98) * PI), 0.45)) * (1.0 - u * 0.35)
			_rebuild_bolt_ribbon(b["mesh"] as ImmediateMesh, b["p0"] as Vector3, b["p1"] as Vector3, w_env)
		else:
			b["step_accum"] = accum
		var bmat: StandardMaterial3D = b["mat"] as StandardMaterial3D
		var bcol: Color = b["color"]
		var ba := pow(1.0 - u, 1.35)
		bmat.albedo_color = Color(bcol.r, bcol.g, bcol.b, ba)
		bmat.emission_energy_multiplier = 2.8 * ba

	# 2. Update 3D shockwave rings (explosive ease-out quartic wave + bright peak flash)
	for i in range(_rings.size() - 1, -1, -1):
		var r: Dictionary = _rings[i]
		var dly := float(r["delay"])
		if dly > 0.0:
			r["delay"] = maxf(0.0, dly - d_dt)
			continue
		var mi: MeshInstance3D = r["node"] as MeshInstance3D
		r["life"] = float(r["life"]) - dt
		if float(r["life"]) <= 0.0:
			if is_instance_valid(mi):
				mi.queue_free()
			_rings.remove_at(i)
			continue
		mi.visible = true
		var u := clampf(1.0 - float(r["life"]) / maxf(0.01, float(r["max_life"])), 0.0, 1.0)
		var env := EWMotion.ring_expansion(u)
		var sc := float(r["max_r"]) * float(env["scale_frac"])
		var sy := lerpf(1.45, 0.45, EWMotion.ease_out_cubic(u))
		mi.scale = Vector3(sc, sy, sc)
		var mat: StandardMaterial3D = r["mat"] as StandardMaterial3D
		var col: Color = r["color"]
		var flash_v := float(env["flash"])
		var c_out := col.lerp(Color(1.0, 0.99, 0.94), flash_v * 0.55)
		mat.albedo_color = Color(c_out.r, c_out.g, c_out.b, float(env["alpha"]) * 0.88)
		mat.emission_energy_multiplier = 2.2 + flash_v * 1.4

	# 3. Update 3D tumbling cut-paper confetti shards (with lateral flutter & smooth tail dissolve)
	if _shards_mm != null:
		var mm := _shards_mm.multimesh
		var zt := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0))
		var out_idx := 0
		for i in range(_shards.size() - 1, -1, -1):
			var s: Dictionary = _shards[i]
			var dly := float(s["delay"])
			if dly > 0.0:
				s["delay"] = maxf(0.0, dly - d_dt)
				continue
			s["life"] = float(s["life"]) - dt
			if float(s["life"]) <= 0.0:
				_shards.remove_at(i)
				continue
			var pos: Vector3 = s["pos"]
			var vel: Vector3 = s["vel"]
			var fph := float(s.get("flutter_ph", 0.0)) + dt * 9.5
			s["flutter_ph"] = fph
			vel.y -= 9.0 * dt
			vel *= pow(0.30, dt)
			var flutter := Vector3(sin(fph) * 0.36, 0.0, cos(fph * 0.82) * 0.36) if pos.y > float(s["floor_y"]) + 0.03 else Vector3.ZERO
			pos += (vel + flutter) * dt
			var fy := float(s["floor_y"])
			if pos.y < fy:
				pos.y = fy
				vel.y = absf(vel.y) * 0.32
				vel.x *= 0.55
				vel.z *= 0.55
				s["rvel"] = (s["rvel"] as Vector3) * 0.65
			s["pos"] = pos
			s["vel"] = vel
			var rot: Vector3 = (s["rot"] as Vector3) + (s["rvel"] as Vector3) * dt
			s["rot"] = rot
			var k := clampf(float(s["life"]) / maxf(0.01, float(s["max_life"])), 0.0, 1.0)
			var tail_sc := 1.0 if k > 0.35 else EWMotion.ease_out_cubic(k / 0.35)
			var b_mat := Basis.from_euler(rot).scaled(Vector3.ONE * (0.18 + 0.92 * tail_sc))
			if out_idx < MAX_SHARDS:
				mm.set_instance_transform(out_idx, Transform3D(b_mat, pos))
				mm.set_instance_color(out_idx, s["color"] as Color)
				out_idx += 1
		for j in range(out_idx, MAX_SHARDS):
			mm.set_instance_transform(j, zt)

	_tick_ambient(dt, ambient_temp, wind)


func _rebuild_bolt_ribbon(im: ImmediateMesh, p0: Vector3, p1: Vector3, half_w: float) -> void:
	im.clear_surfaces()
	var segs := 8
	var pts: Array[Vector3] = [p0]
	var ctrl := (p0 + p1) * 0.5 + Vector3(0.0, 0.36, 0.0)
	for i in range(1, segs):
		var t := float(i) / float(segs)
		var omt := 1.0 - t
		var arc_p := p0 * (omt * omt) + ctrl * (2.0 * omt * t) + p1 * (t * t)
		var jitter := Vector3(randf_range(-0.14, 0.14), randf_range(-0.10, 0.16), randf_range(-0.14, 0.14))
		pts.append(arc_p + jitter)
	pts.append(p1)
	var span_d := (p1 - p0).normalized()
	var side := Vector3(-span_d.z, 0.0, span_d.x).normalized() * half_w
	var up := Vector3(0.0, half_w, 0.0)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for pt: Vector3 in pts:
		im.surface_add_vertex(pt + up)
		im.surface_add_vertex(pt - up)
	im.surface_end()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for pt: Vector3 in pts:
		im.surface_add_vertex(pt + side)
		im.surface_add_vertex(pt - side)
	im.surface_end()


func _tick_ambient(delta: float, ambient_temp: int, wind: int) -> void:
	if _ambient_mm == null:
		return
	var mm := _ambient_mm.multimesh
	if _last_ambient_biome != ambient_temp:
		_last_ambient_biome = ambient_temp
		_ambient.clear()
	while _ambient.size() < MAX_AMBIENT:
		var is_frost := ambient_temp == EWTypes.AmbientTemp.FROST
		var is_arid := ambient_temp == EWTypes.AmbientTemp.ARID
		var vy := randf_range(-0.62, -0.22) if is_frost else (randf_range(0.38, 0.92) if is_arid else randf_range(-0.08, 0.18))
		var col := Color(0.84, 0.96, 1.0, 0.56) if is_frost else (
			Color(1.0, randf_range(0.46, 0.78), 0.18, 0.72) if is_arid
			else (Color(1.0, 0.86, 0.88, 0.42) if (_ambient.size() % 5 == 0) else Color(1.0, 0.90, 0.58, 0.46))
		)
		_ambient.append({
			"pos": Vector3(randf_range(-2.4, _board_w + 2.4), randf_range(-0.6, 4.2), randf_range(-2.4, _board_h + 2.4)),
			"vel": Vector3(randf_range(-0.22, 0.22), vy, randf_range(-0.22, 0.22)),
			"phase": randf() * TAU,
			"scale": randf_range(0.65, 1.45),
			"color": col,
		})
	var wv := Vector2(EWTypes.dir_vec(wind))
	var wind_3 := Vector3(wv.x, 0.0, wv.y) * 0.78
	for i in range(_ambient.size()):
		var a: Dictionary = _ambient[i]
		var pos: Vector3 = (a["pos"] as Vector3) + ((a["vel"] as Vector3) + wind_3) * delta
		var ph := float(a["phase"]) + delta * 2.4
		pos.x += sin(ph) * 0.12 * delta
		pos.z += cos(ph * 0.8) * 0.09 * delta
		if pos.x < -2.6:
			pos.x = _board_w + 2.6
		elif pos.x > _board_w + 2.6:
			pos.x = -2.6
		if pos.z < -2.6:
			pos.z = _board_h + 2.6
		elif pos.z > _board_h + 2.6:
			pos.z = -2.6
		if pos.y < -0.8:
			pos.y = 4.2
		elif pos.y > 4.4:
			pos.y = -0.6
		a["pos"] = pos
		a["phase"] = ph
		var shimmer := 0.78 + 0.22 * sin(ph * 1.6)
		var rot := Basis.from_euler(Vector3(ph * 0.6, ph, ph * 0.4)).scaled(Vector3.ONE * float(a["scale"]) * shimmer)
		mm.set_instance_transform(i, Transform3D(rot, pos))
		mm.set_instance_color(i, a["color"] as Color)
