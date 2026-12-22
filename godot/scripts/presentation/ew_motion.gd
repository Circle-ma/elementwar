class_name EWMotion
extends RefCounted

## ELEMENT WARS v5 - Pure Mathematical Motion Core (Second-Order Springs & Semantic Curves)
## Frame-rate independent semi-implicit damped spring solvers (f, zeta, r) with internal
## micro-substepping so 30Hz / 60Hz / 120Hz / 240Hz share identical physical feel,
## plus Japanese-craft tactical easing & trajectory curves.
## 100% pure presentation math: zero SceneTree, zero I/O, zero EWState mutation.

const MAX_SUBSTEP: float = 0.008 # >=125Hz internal integration stability ceiling

# Tuned Japanese-craft spring signatures (f Hz, zeta damping ratio, r initial response):
# Snappy starts, refined 10-15% elastic rebound, crisp settle, zero sluggish drift.
const SPRING_SQUASH := Vector3(5.4, 0.52, 0.80)
const SPRING_LEAN := Vector3(6.2, 0.58, 1.00)
const SPRING_CAM_ORBIT := Vector3(3.8, 0.88, 0.85)
const SPRING_CAM_DRAG := Vector3(7.6, 0.96, 1.05)
const SPRING_CAM_KICK := Vector3(6.6, 0.56, 0.0)
const SPRING_RETICLE := Vector3(9.2, 0.72, 1.15)


static func compute_spring_k(f: float, z: float, r: float) -> Vector3:
	var sf := maxf(0.25, f)
	var sz := maxf(0.05, z)
	var k1 := sz / (PI * sf)
	var k2 := 1.0 / ((TAU * sf) * (TAU * sf))
	var k3 := r * sz / (TAU * sf)
	return Vector3(k1, k2, k3)


static func compute_kick_gain(f: float, z: float) -> float:
	## Exact velocity multiplier so spring.kick(peak) reaches peak amplitude cleanly.
	var w0 := TAU * maxf(0.25, f)
	var sz := maxf(0.05, z)
	if sz < 0.999:
		var rt := sqrt(1.0 - sz * sz)
		return w0 * exp((sz / rt) * acos(sz))
	if sz <= 1.001:
		return w0 * 2.718281828
	var rt2 := sqrt(sz * sz - 1.0)
	return w0 * exp((sz / rt2) * log(sz + rt2))


class SpringF:
	extends RefCounted
	var y: float = 0.0
	var yd: float = 0.0
	var _xp: float = 0.0
	var _k1: float = 0.05
	var _k2: float = 0.001
	var _k3: float = 0.0
	var _kick_gain: float = 50.0

	func _init(f: float = 5.4, z: float = 0.55, r: float = 0.8, x0: float = 0.0) -> void:
		configure(f, z, r)
		snap(x0)

	func configure(f: float, z: float, r: float) -> void:
		var k := EWMotion.compute_spring_k(f, z, r)
		_k1 = k.x
		_k2 = k.y
		_k3 = k.z
		_kick_gain = EWMotion.compute_kick_gain(f, z)

	func configure_vec(params: Vector3) -> void:
		configure(params.x, params.y, params.z)

	func snap(x0: float) -> void:
		y = x0
		_xp = x0
		yd = 0.0

	func impulse(dv: float) -> void:
		yd += dv

	func kick(peak_delta: float) -> void:
		yd += peak_delta * _kick_gain

	func step(dt: float, target: float) -> float:
		var rem := clampf(dt, 0.0, 0.10)
		if rem <= 0.000001:
			return y
		var steps := maxi(1, int(ceil(rem / EWMotion.MAX_SUBSTEP)))
		var h := rem / float(steps)
		var xd := (target - _xp) / rem
		_xp = target
		var k2_stable := maxf(_k2, maxf(h * h * 0.5 + h * _k1 * 0.5, h * _k1))
		for _i in range(steps):
			y += h * yd
			yd += h * (target + _k3 * xd - y - _k1 * yd) / k2_stable
		return y

	func is_settled(target: float, eps: float = 0.001) -> bool:
		return absf(y - target) <= eps and absf(yd) <= eps * 8.0


class Spring2:
	extends RefCounted
	var y: Vector2 = Vector2.ZERO
	var yd: Vector2 = Vector2.ZERO
	var _xp: Vector2 = Vector2.ZERO
	var _k1: float = 0.05
	var _k2: float = 0.001
	var _k3: float = 0.0
	var _kick_gain: float = 50.0

	func _init(f: float = 5.4, z: float = 0.55, r: float = 0.8, x0: Vector2 = Vector2.ZERO) -> void:
		configure(f, z, r)
		snap(x0)

	func configure(f: float, z: float, r: float) -> void:
		var k := EWMotion.compute_spring_k(f, z, r)
		_k1 = k.x
		_k2 = k.y
		_k3 = k.z
		_kick_gain = EWMotion.compute_kick_gain(f, z)

	func configure_vec(params: Vector3) -> void:
		configure(params.x, params.y, params.z)

	func snap(x0: Vector2) -> void:
		y = x0
		_xp = x0
		yd = Vector2.ZERO

	func impulse(dv: Vector2) -> void:
		yd += dv

	func kick(peak_delta: Vector2) -> void:
		yd += peak_delta * _kick_gain

	func step(dt: float, target: Vector2) -> Vector2:
		var rem := clampf(dt, 0.0, 0.10)
		if rem <= 0.000001:
			return y
		var steps := maxi(1, int(ceil(rem / EWMotion.MAX_SUBSTEP)))
		var h := rem / float(steps)
		var xd := (target - _xp) / rem
		_xp = target
		var k2_stable := maxf(_k2, maxf(h * h * 0.5 + h * _k1 * 0.5, h * _k1))
		for _i in range(steps):
			y += yd * h
			yd += (target + xd * _k3 - y - yd * _k1) * (h / k2_stable)
		return y

	func is_settled(target: Vector2, eps: float = 0.001) -> bool:
		return y.distance_to(target) <= eps and yd.length() <= eps * 8.0


class Spring3:
	extends RefCounted
	var y: Vector3 = Vector3.ZERO
	var yd: Vector3 = Vector3.ZERO
	var _xp: Vector3 = Vector3.ZERO
	var _k1: float = 0.05
	var _k2: float = 0.001
	var _k3: float = 0.0
	var _kick_gain: float = 50.0

	func _init(f: float = 6.0, z: float = 0.70, r: float = 1.0, x0: Vector3 = Vector3.ZERO) -> void:
		configure(f, z, r)
		snap(x0)

	func configure(f: float, z: float, r: float) -> void:
		var k := EWMotion.compute_spring_k(f, z, r)
		_k1 = k.x
		_k2 = k.y
		_k3 = k.z
		_kick_gain = EWMotion.compute_kick_gain(f, z)

	func configure_vec(params: Vector3) -> void:
		configure(params.x, params.y, params.z)

	func snap(x0: Vector3) -> void:
		y = x0
		_xp = x0
		yd = Vector3.ZERO

	func impulse(dv: Vector3) -> void:
		yd += dv

	func kick(peak_delta: Vector3) -> void:
		yd += peak_delta * _kick_gain

	func step(dt: float, target: Vector3) -> Vector3:
		var rem := clampf(dt, 0.0, 0.10)
		if rem <= 0.000001:
			return y
		var steps := maxi(1, int(ceil(rem / EWMotion.MAX_SUBSTEP)))
		var h := rem / float(steps)
		var xd := (target - _xp) / rem
		_xp = target
		var k2_stable := maxf(_k2, maxf(h * h * 0.5 + h * _k1 * 0.5, h * _k1))
		for _i in range(steps):
			y += yd * h
			yd += (target + xd * _k3 - y - yd * _k1) * (h / k2_stable)
		return y

	func is_settled(target: Vector3, eps: float = 0.001) -> bool:
		return y.distance_to(target) <= eps and yd.length() <= eps * 8.0


# --- Frame-Rate Independent Exponential Damping ---
static func exp_alpha(speed: float, dt: float) -> float:
	return clampf(1.0 - exp(-maxf(0.0, speed) * maxf(0.0, dt)), 0.0, 1.0)


static func damp_f(cur: float, target: float, speed: float, dt: float) -> float:
	return lerpf(cur, target, exp_alpha(speed, dt))


static func damp_v2(cur: Vector2, target: Vector2, speed: float, dt: float) -> Vector2:
	return cur.lerp(target, exp_alpha(speed, dt))


static func damp_v3(cur: Vector3, target: Vector3, speed: float, dt: float) -> Vector3:
	return cur.lerp(target, exp_alpha(speed, dt))


# --- Core Semantic Easing Family (t in [0, 1]) ---
static func ease_out_cubic(t: float) -> float:
	var u := clampf(t, 0.0, 1.0)
	var m := 1.0 - u
	return 1.0 - m * m * m


static func ease_out_quart(t: float) -> float:
	var u := clampf(t, 0.0, 1.0)
	var m := 1.0 - u
	return 1.0 - m * m * m * m


static func ease_out_expo(t: float) -> float:
	var u := clampf(t, 0.0, 1.0)
	if u >= 1.0:
		return 1.0
	return (1.0 - pow(2.0, -10.0 * u)) / (1.0 - pow(2.0, -10.0))


static func ease_in_cubic(t: float) -> float:
	var u := clampf(t, 0.0, 1.0)
	return u * u * u


static func ease_in_out_quint(t: float) -> float:
	var u := clampf(t, 0.0, 1.0)
	if u < 0.5:
		return 16.0 * u * u * u * u * u
	var m := -2.0 * u + 2.0
	return 1.0 - (m * m * m * m * m) * 0.5


static func ease_out_back(t: float, overshoot: float = 1.45) -> float:
	## Crisp ~10-13% tactile overshoot peaking around t=0.72 and settling cleanly at 1.0.
	var u := clampf(t, 0.0, 1.0)
	var c3 := overshoot + 1.0
	var m := u - 1.0
	return 1.0 + c3 * m * m * m + overshoot * m * m


static func ease_in_back(t: float, anticipation: float = 1.25) -> float:
	var u := clampf(t, 0.0, 1.0)
	var c3 := anticipation + 1.0
	return c3 * u * u * u - anticipation * u * u


# --- Tactile Locomotion & Combat Trajectory Curves ---
static func hop_arc(t: float, peak_t: float = 0.42) -> float:
	## Asymmetric gravity-weighted hop: explosive launch -> poised apex -> crisp landing.
	var u := clampf(t, 0.0, 1.0)
	var pk := clampf(peak_t, 0.20, 0.75)
	if u <= pk:
		var a := u / pk
		return 1.0 - (1.0 - a) * (1.0 - a)
	var d := (u - pk) / (1.0 - pk)
	return 1.0 - d * d


static func slide_curve(t: float) -> float:
	## Low-friction ice/oil momentum glide with smooth brake tail.
	return ease_out_quart(t)


static func push_curve(t: float) -> float:
	## Explosive kinetic knockback launch tapering sharply into friction stop.
	return ease_out_expo(t)


static func magnet_curve(t: float) -> float:
	## Brief magnetic anticipation pull (0..0.18) followed by explosive exponential snap!
	var u := clampf(t, 0.0, 1.0)
	if u < 0.18:
		var w := u / 0.18
		return -0.09 * sin(w * PI)
	var s := (u - 0.18) / 0.82
	return ease_out_expo(s)


static func drop_trajectory(t: float, from_w: Vector3, to_w: Vector3) -> Vector3:
	## Roll cleanly off cliff lip (0..0.30) then gravity-accelerate into a heavy landing slam.
	var u := clampf(t, 0.0, 1.0)
	var hx := ease_out_cubic(u)
	var pos := Vector3(lerpf(from_w.x, to_w.x, hx), from_w.y, lerpf(from_w.z, to_w.z, hx))
	if u < 0.28:
		var lip := u / 0.28
		pos.y = from_w.y + sin(lip * PI) * 0.11
	else:
		var fall := (u - 0.28) / 0.72
		var grav := fall * fall
		pos.y = lerpf(from_w.y, to_w.y, grav)
	return pos


static func ring_expansion(u: float) -> Dictionary:
	## Shockwave progress u in [0, 1] -> {scale_frac, alpha, flash}.
	var t := clampf(u, 0.0, 1.0)
	var scale_f := 0.16 + 0.84 * ease_out_quart(t)
	var alpha := pow(1.0 - t, 1.55)
	var flash := maxf(0.0, 1.0 - t * 4.5)
	return {"scale_frac": scale_f, "alpha": alpha, "flash": flash}


static func floater_envelope(u: float) -> Dictionary:
	## Combat floater life progress u in [0, 1] -> {scale, alpha, rise_frac}.
	var t := clampf(u, 0.0, 1.0)
	var sc := 1.0
	if t < 0.16:
		sc = lerpf(0.68, 1.0, ease_out_back(t / 0.16, 1.55))
	elif t > 0.78:
		sc = lerpf(1.0, 0.90, (t - 0.78) / 0.22)
	var alpha := 1.0
	if t < 0.08:
		alpha = t / 0.08
	elif t > 0.68:
		alpha = 1.0 - ease_in_cubic((t - 0.68) / 0.32)
	var rise_f := ease_out_cubic(minf(1.0, t * 1.15))
	return {"scale": sc, "alpha": clampf(alpha, 0.0, 1.0), "rise_frac": rise_f}
