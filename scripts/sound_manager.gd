extends Node
## Procedural sound synthesizer for Punch Car Royale.
## Generates crisp arcade SFX in memory with zero external audio assets.

const SAMPLE_RATE := 22050
const POOL_SIZE := 10

var _players: Array[AudioStreamPlayer] = []
var _next_player_idx := 0
var _streams: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		_players.append(player)

	_streams["whoosh_light"] = _build_whoosh(0.14, 520.0, 180.0, 0.35)
	_streams["whoosh_mega"] = _build_whoosh(0.24, 780.0, 130.0, 0.55)
	_streams["hit_light"] = _build_impact(0.16, 170.0, 0.55)
	_streams["hit_mega"] = _build_impact(0.28, 115.0, 0.85)
	_streams["bump"] = _build_impact(0.08, 220.0, 0.25)
	_streams["charge_ready"] = _build_chime([587.33, 880.0], 0.08, 0.35)
	_streams["eliminated"] = _build_eliminated(0.45, 0.55)
	_streams["victory"] = _build_chime([523.25, 659.25, 783.99, 1046.5], 0.11, 0.45)


func play_whoosh(is_mega: bool = false) -> void:
	_play_stream(_streams["whoosh_mega" if is_mega else "whoosh_light"], 0.95 if is_mega else 1.05)


func play_hit(is_mega: bool = false) -> void:
	_play_stream(_streams["hit_mega" if is_mega else "hit_light"], _rng.randf_range(0.94, 1.06))


func play_bump() -> void:
	_play_stream(_streams["bump"], _rng.randf_range(0.9, 1.15))


func play_charge_ready() -> void:
	_play_stream(_streams["charge_ready"], 1.0)


func play_eliminated() -> void:
	_play_stream(_streams["eliminated"], 1.0)


func play_victory() -> void:
	_play_stream(_streams["victory"], 1.0)


func _play_stream(stream: AudioStreamWAV, pitch: float = 1.0) -> void:
	if stream == null or _players.is_empty():
		return
	var player := _players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % POOL_SIZE
	player.stop()
	player.stream = stream
	player.pitch_scale = pitch
	player.play()


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var clamped := clampf(samples[i], -1.0, 1.0)
		var pcm := int(roundf(clamped * 32767.0))
		data.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _build_whoosh(duration: float, start_freq: float, end_freq: float, gain: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(count)
		var env := sin(t * PI) * (1.0 - t * 0.4)
		var freq := lerpf(start_freq, end_freq, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var noise := _rng.randf_range(-1.0, 1.0) * 0.45
		var tone := sin(phase) * 0.55
		samples[i] = (noise + tone) * env * gain
	return _make_wav(samples)


func _build_impact(duration: float, base_freq: float, gain: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(count)
		var env := exp(-t * 10.0)
		var freq := lerpf(base_freq * 1.8, base_freq * 0.45, minf(t * 2.5, 1.0))
		phase += TAU * freq / float(SAMPLE_RATE)
		var punch := sin(phase)
		var crack := _rng.randf_range(-1.0, 1.0) * exp(-t * 28.0) * 0.8
		samples[i] = clampf((punch + crack) * env * gain, -1.0, 1.0)
	return _make_wav(samples)


func _build_chime(freqs: Array, note_duration: float, gain: float) -> AudioStreamWAV:
	var note_samples := int(note_duration * SAMPLE_RATE)
	var total := note_samples * freqs.size()
	var samples := PackedFloat32Array()
	samples.resize(total)
	for n in freqs.size():
		var freq: float = freqs[n]
		var phase := 0.0
		for i in note_samples:
			var t := float(i) / float(note_samples)
			var env := sin(minf(t * 5.0, 1.0) * PI * 0.5) * exp(-t * 3.5)
			phase += TAU * freq / float(SAMPLE_RATE)
			samples[n * note_samples + i] = sin(phase) * env * gain
	return _make_wav(samples)


func _build_eliminated(duration: float, gain: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(count)
		var env := (1.0 - t) * (1.0 - t * 0.3)
		var freq := lerpf(620.0, 85.0, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var whistle := sin(phase) * 0.65
		var rumble := _rng.randf_range(-1.0, 1.0) * maxf(0.0, t - 0.55) * 0.9
		samples[i] = (whistle + rumble) * env * gain
	return _make_wav(samples)
