class_name EWAudio
extends Node

## ELEMENT WARS - Swappable Audio Bank with Zero-Asset 8-Voice Procedural Synth Fallback
## Consumes compiled EWTimeline audio cues (zero duplicated delay math, zero CJK/sfx_key coupling)
## with ascending pentatonic pitch escalation for multi-reaction chains.
## Override any key incrementally via register_stream() or register_audio_manifest().

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 8

var enabled: bool = true
var muted: bool = false
var master_volume: float = 0.75
var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _custom_streams: Dictionary = {} # User/asset overrides that take precedence over synth defaults
var _scheduled: Array[Dictionary] = []
var _next_player: int = 0


func _ready() -> void:
	if EWStorage.is_headless() or AudioServer.get_bus_count() == 0 or AudioServer.get_driver_name() == "Dummy":
		enabled = false
		set_process(false)
		return
	for _i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.volume_db = _base_volume_db()
		add_child(p)
		_players.append(p)
	_build_bank()
	set_process(true)


func _exit_tree() -> void:
	_scheduled.clear()
	for p in _players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_players.clear()
	_streams.clear()
	_custom_streams.clear()


func _process(delta: float) -> void:
	if _scheduled.is_empty():
		return
	for i in range(_scheduled.size() - 1, -1, -1):
		_scheduled[i]["delay"] = float(_scheduled[i]["delay"]) - delta
		if float(_scheduled[i]["delay"]) <= 0.0:
			var item: Dictionary = _scheduled[i]
			_scheduled.remove_at(i)
			play(String(item["id"]), float(item["vol"]), float(item["pitch"]))


func _base_volume_db() -> float:
	if master_volume <= 0.001:
		return -80.0
	return linear_to_db(clampf(master_volume, 0.01, 1.0)) - 5.5


func register_stream(sfx_key: String, stream: AudioStream) -> void:
	## Registers (or clears when null) an external AudioStream override for a semantic sfx_key.
	if sfx_key == "":
		return
	if stream == null:
		_custom_streams.erase(sfx_key)
		if enabled:
			_build_bank()
		else:
			_streams.erase(sfx_key)
	else:
		_custom_streams[sfx_key] = stream
		_streams[sfx_key] = stream


func register_audio_manifest(path_map: Dictionary) -> int:
	## Loads res:// AudioStream resources into sfx_key slots; skips missing assets gracefully.
	var loaded := 0
	for raw_k in path_map.keys():
		var skey: String = String(raw_k)
		var res_path: String = String(path_map[raw_k])
		if res_path != "" and ResourceLoader.exists(res_path):
			var res: Resource = load(res_path)
			if res is AudioStream:
				register_stream(skey, res as AudioStream)
				loaded += 1
	return loaded


func get_stream(sfx_key: String) -> AudioStream:
	if _streams.has(sfx_key):
		return _streams[sfx_key] as AudioStream
	return null


func play(sfx_id: String, volume_offset_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if not enabled or muted or master_volume <= 0.001 or not _streams.has(sfx_id) or _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = _streams[sfx_id]
	p.volume_db = _base_volume_db() + volume_offset_db
	p.pitch_scale = clampf(pitch_scale, 0.65, 2.0)
	p.play()


func schedule_play(sfx_id: String, delay: float, volume_offset_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if not enabled or muted or not _streams.has(sfx_id):
		return
	if delay <= 0.005:
		play(sfx_id, volume_offset_db, pitch_scale)
		return
	_scheduled.append({"id": sfx_id, "delay": delay, "vol": volume_offset_db, "pitch": pitch_scale})


func clear_scheduled() -> void:
	_scheduled.clear()


func play_timeline(timeline: Dictionary) -> void:
	## Schedules audio cues directly from a compiled EWTimeline (bit-exact sync with EWBoardFX).
	if not enabled or muted:
		return
	for raw_cue in timeline.get("audio_cues", []):
		if not (raw_cue is Dictionary):
			continue
		var cue: Dictionary = raw_cue
		var sid := String(cue.get("id", ""))
		if sid != "" and _streams.has(sid):
			schedule_play(sid, float(cue.get("time", 0.0)), float(cue.get("vol_db", 0.0)), float(cue.get("pitch", 1.0)))


func _build_bank() -> void:
	_streams["click"] = _synth_tone(0.045, 780.0, 960.0, 0.22, "sine")
	_streams["cancel"] = _synth_tone(0.055, 360.0, 210.0, 0.18, "tri")
	_streams["move"] = _synth_tone(0.075, 165.0, 92.0, 0.28, "tri")
	_streams["push"] = _synth_impact(0.14, 155.0, 44.0, 0.38)
	_streams["spark"] = _synth_zap(0.16, 1320.0, 420.0, 0.28)
	_streams["overload"] = _synth_zap(0.30, 920.0, 140.0, 0.46)
	_streams["frost"] = _synth_chime(0.22, [1046.5, 1568.0, 2093.0], 0.26)
	_streams["water"] = _synth_tone(0.14, 280.0, 620.0, 0.26, "sine")
	_streams["blight"] = _synth_noise_sweep(0.22, 1600.0, 520.0, 0.24)
	_streams["fire"] = _synth_noise_sweep(0.20, 440.0, 140.0, 0.32)
	_streams["flashover"] = _synth_impact(0.32, 220.0, 36.0, 0.50)
	_streams["magnet"] = _synth_tone(0.22, 220.0, 540.0, 0.34, "saw")
	_streams["flux"] = _synth_chime(0.18, [880.0, 1318.5], 0.22)
	_streams["resonance"] = _synth_chime(0.42, [523.25, 659.25, 783.99, 1046.5, 1318.5], 0.32)
	_streams["overwatch"] = _synth_chime(0.20, [659.25, 987.77], 0.24)
	_streams["law"] = _synth_chime(0.34, [293.66, 440.0, 587.33, 880.0], 0.30)
	_streams["portal"] = _synth_chime(0.22, [220.0, 277.2, 329.6], 0.30)
	_streams["chain"] = _synth_chime(0.34, [523.25, 659.25, 783.99, 1046.5], 0.26)
	_streams["victory"] = _synth_chime(0.50, [523.25, 659.25, 783.99, 1318.5], 0.34)
	_streams["defeat"] = _synth_chime(0.45, [311.13, 277.18, 220.0], 0.32)
	for raw_k in _custom_streams.keys():
		_streams[raw_k] = _custom_streams[raw_k]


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
			var onset := float(fi) * 0.042
			if sec < onset:
				continue
			var lt := clampf((sec - onset) / maxf(0.05, dur - onset), 0.0, 1.0)
			var f: float = float(freqs[fi])
			var env := pow(1.0 - lt, 2.0) * minf(1.0, lt * 35.0)
			acc += (sin(TAU * f * sec) * 0.75 + sin(TAU * f * 2.0 * sec) * 0.25) * env
		_pack_sample(buf, i, (acc / float(count)) * amp * 1.45 * (1.0 - t * 0.15))
	return _make_wav(buf)
