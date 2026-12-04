class_name EWAudio
extends Node

## ELEMENT WARS v5 - Zero-Asset Procedural Elemental Synth Audio
## Synthesizes crisp PCM AudioStreamWAV effects in memory (zero external audio files).
## Automatically becomes a silent zero-overhead no-op in --headless mode.

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 4

var enabled: bool = true
var muted: bool = false
var master_volume: float = 0.75
var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _next_player: int = 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless" or AudioServer.get_bus_count() == 0:
		enabled = false
		return
	for _i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.volume_db = _base_volume_db()
		add_child(p)
		_players.append(p)
	_build_bank()


func _base_volume_db() -> float:
	if master_volume <= 0.001:
		return -80.0
	return linear_to_db(clampf(master_volume, 0.01, 1.0)) - 5.5


func play(sfx_id: String, volume_offset_db: float = 0.0) -> void:
	if not enabled or muted or master_volume <= 0.001 or not _streams.has(sfx_id) or _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = _streams[sfx_id]
	p.volume_db = _base_volume_db() + volume_offset_db
	p.play()


func play_for_events(events: Array, chain_name: String = "") -> void:
	if not enabled or muted:
		return
	var played: Dictionary = {}
	for ev in events:
		var et: String = String(ev.get("type", ""))
		match et:
			"OVERLOAD":
				if not played.has("overload"):
					play("overload", 2.0); played["overload"] = true
			"FLASHOVER":
				if not played.has("flashover"):
					play("flashover", 2.5); played["flashover"] = true
			"MAGNET_SNAP":
				if not played.has("magnet"):
					play("magnet", 1.5); played["magnet"] = true
			"SHARD_WAVE", "BRITTLE_BURST":
				if not played.has("frost"):
					play("frost", 1.0); played["frost"] = true
			"SPAWN_BLOCK", "SPAWN", "SPAWN_TELEGRAPH":
				if not played.has("portal"):
					play("portal", 0.5); played["portal"] = true
			"SPARK_CHARGE":
				if not played.has("spark"):
					play("spark", -1.0); played["spark"] = true
			"COLLISION", "DROP_SLAM", "PIT_KILL", "PUSH":
				if not played.has("push"):
					play("push", 0.0); played["push"] = true
			"PHASE_SHIFT", "FIRE_SPREAD":
				var txt: String = String(ev.get("text", ""))
				if (txt.contains("冰") or txt.contains("霜") or txt.contains("雨")) and not played.has("frost"):
					play("frost", -1.5); played["frost"] = true
				elif not played.has("fire"):
					play("fire", -1.0); played["fire"] = true
			"MOVE":
				if not played.has("move") and played.is_empty():
					play("move", -4.0); played["move"] = true
	if chain_name != "":
		play("chain", 1.0)


func _build_bank() -> void:
	_streams["click"] = _synth_tone(0.045, 780.0, 960.0, 0.25, "sine")
	_streams["move"] = _synth_tone(0.075, 165.0, 92.0, 0.30, "tri")
	_streams["push"] = _synth_impact(0.14, 150.0, 46.0, 0.38)
	_streams["spark"] = _synth_zap(0.16, 1320.0, 420.0, 0.30)
	_streams["overload"] = _synth_zap(0.32, 920.0, 140.0, 0.48)
	_streams["frost"] = _synth_chime(0.24, [1046.5, 1568.0, 2093.0], 0.28)
	_streams["fire"] = _synth_noise_sweep(0.20, 420.0, 140.0, 0.34)
	_streams["flashover"] = _synth_impact(0.34, 210.0, 38.0, 0.52)
	_streams["magnet"] = _synth_tone(0.24, 220.0, 520.0, 0.36, "saw")
	_streams["portal"] = _synth_chime(0.22, [220.0, 277.2, 329.6], 0.32)
	_streams["chain"] = _synth_chime(0.36, [523.25, 659.25, 783.99, 1046.5], 0.28)
	_streams["victory"] = _synth_chime(0.50, [523.25, 659.25, 783.99, 1318.5], 0.34)
	_streams["defeat"] = _synth_chime(0.45, [311.13, 277.18, 220.0], 0.32)


func _make_wav(samples: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SAMPLE_RATE
	w.stereo = false
	w.data = samples
	return w


func _pack_sample(buf: PackedByteArray, idx: int, val: float) -> void:
	var iv := clampi(int(val * 32767.0), -32767, 32767)
	buf.encode_s16(idx * 2, iv)


func _synth_tone(dur: float, f0: float, f1: float, amp: float, shape: String) -> AudioStreamWAV:
	var n := int(dur * float(SAMPLE_RATE))
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(maxi(1, n - 1))
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 1.8) * minf(1.0, t * 24.0)
		var s := sin(phase)
		if shape == "tri":
			s = (2.0 / PI) * asin(sin(phase))
		elif shape == "saw":
			s = (fmod(phase / TAU, 1.0) * 2.0 - 1.0) * 0.65 + sin(phase * 0.5) * 0.35
		_pack_sample(buf, i, s * env * amp)
	return _make_wav(buf)


func _synth_impact(dur: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * float(SAMPLE_RATE))
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var phase := 0.0
	var seed_v := 1337
	for i in range(n):
		var t := float(i) / float(maxi(1, n - 1))
		var freq := lerpf(f0, f1, pow(t, 0.5))
		phase += TAU * freq / float(SAMPLE_RATE)
		seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
		var noise := (float(seed_v % 2000) / 1000.0) - 1.0
		var env := pow(1.0 - t, 2.2)
		var s := sin(phase) * 0.72 + noise * 0.28 * pow(1.0 - t, 1.5)
		_pack_sample(buf, i, s * env * amp)
	return _make_wav(buf)


func _synth_zap(dur: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * float(SAMPLE_RATE))
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var phase := 0.0
	var seed_v := 4242
	for i in range(n):
		var t := float(i) / float(maxi(1, n - 1))
		var jitter := sin(t * 95.0) * 180.0
		var freq := maxf(60.0, lerpf(f0, f1, t) + jitter)
		phase += TAU * freq / float(SAMPLE_RATE)
		seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
		var crack := ((float(seed_v % 2000) / 1000.0) - 1.0) * 0.45
		var sq := 0.55 if sin(phase) >= 0.0 else -0.55
		var env := pow(1.0 - t, 1.5)
		_pack_sample(buf, i, (sq + crack) * env * amp)
	return _make_wav(buf)


func _synth_noise_sweep(dur: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * float(SAMPLE_RATE))
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var seed_v := 7771
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(maxi(1, n - 1))
		seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
		var noise := (float(seed_v % 2000) / 1000.0) - 1.0
		var cut := clampf(lerpf(f0, f1, t) / float(SAMPLE_RATE) * 4.0, 0.02, 0.8)
		lp = lp + cut * (noise - lp)
		var env := sin(t * PI) * pow(1.0 - t * 0.5, 1.2)
		_pack_sample(buf, i, lp * env * amp * 2.2)
	return _make_wav(buf)


func _synth_chime(dur: float, freqs: Array, amp: float) -> AudioStreamWAV:
	var n := int(dur * float(SAMPLE_RATE))
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var count := maxi(1, freqs.size())
	for i in range(n):
		var t := float(i) / float(maxi(1, n - 1))
		var sec := float(i) / float(SAMPLE_RATE)
		var acc := 0.0
		for fi in range(count):
			var onset := float(fi) * 0.045
			if sec < onset:
				continue
			var lt := clampf((sec - onset) / maxf(0.05, dur - onset), 0.0, 1.0)
			var f: float = float(freqs[fi])
			var env := pow(1.0 - lt, 2.0) * minf(1.0, lt * 35.0)
			acc += (sin(TAU * f * sec) * 0.75 + sin(TAU * f * 2.0 * sec) * 0.25) * env
		_pack_sample(buf, i, (acc / float(count)) * amp * 1.45 * (1.0 - t * 0.15))
	return _make_wav(buf)
