extends Node
class_name AudioManager

const DamageTypes = preload("res://scripts/components/DamageTypes.gd")
const EnemyScript = preload("res://scripts/actors/Enemy.gd")
const OriginalOverdriveCue = preload("res://scripts/systems/OriginalOverdriveCue.gd")
const HIT_COOLDOWN := 0.055
const KILL_CONFIRM_COOLDOWN := 0.045
const SHOOT_COOLDOWN := 0.02
const BOSS_ATTACK_CUE_COOLDOWN := 0.4
const VOICE_POOL_SIZE := 16
# Reserve one damage channel and two alternating shot channels. Neither can be
# stolen by rapid coin pickups, enemy hits or the same volley's extra pellets.
const FIRST_SHARED := 3
const BGM_BPM := 168.0
const BGM_BEATS_PER_BAR := 4
const BGM_BAR_COUNT := 8

var streams: Dictionary = {}
var bgm_profile_id: StringName = &"industrial_hardcore_168"
var bgm_player: AudioStreamPlayer
var bgm_volume_linear: float = 0.65
var bgm_muted: bool = false
var hit_stream_names: Dictionary = {
	DamageTypes.GENERIC: "enemy_hit",
	DamageTypes.PROJECTILE: "hit_projectile",
	DamageTypes.LASER: "hit_laser",
	DamageTypes.ARC: "hit_arc",
	DamageTypes.DASH: "hit_dash",
	DamageTypes.SPIKE: "hit_spike",
	DamageTypes.BURN: "hit_laser",
}
var hit_cooldowns: Dictionary = {}
var kill_confirm_cooldown: float = 0.0
var shoot_cooldown: float = 0.0
var boss_cue_cooldowns: Dictionary = {}
var laser_loop_player: AudioStreamPlayer
var voice_pool: Array[AudioStreamPlayer] = []
var voice_cursor: int = FIRST_SHARED
var shot_voice := 1
var silent_mode := false
var shutting_down := false
var _playback_refs: Array[WeakRef] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if silent_mode or shutting_down:
		return
	streams["bgm"] = _make_bgm_loop()
	streams["shoot"] = _make_gunshot()
	streams["player_hit"] = _make_player_impact(false)
	streams["shield_hit"] = _make_player_impact(true)
	streams["coin"] = _make_tone(1040.0, 0.07, 0.1, 0.34, 1.35)
	streams["pickup"] = _make_tone(760.0, 0.06, 0.1, 0.28)
	streams["heart"] = _make_tone(620.0, 0.12, 0.08, 0.34, 1.45)
	streams["explosion"] = _make_impact(0.18, 0.78, 190.0, 48.0)
	streams["upgrade"] = _make_tone(520.0, 0.18, 0.22, 0.45, 1.8)
	streams["hit"] = _make_tone(180.0, 0.05, 0.18, 0.32)
	streams["enemy_hit"] = _make_impact(0.075, 0.58, 820.0, 0.42)
	streams["hit_light"] = _make_impact(0.045, 0.34, 1680.0, 520.0)
	streams["hit_heavy"] = _make_heavy_impact()
	streams["hit_projectile"] = _make_impact(0.055, 0.5, 980.0, 210.0)
	streams["hit_laser"] = _make_harmonic_impact(0.1, 0.36, 720.0, 0.08)
	streams["hit_arc"] = _make_harmonic_impact(0.12, 0.38, 430.0, 0.16)
	streams["hit_dash"] = _make_impact(0.09, 0.62, 310.0, 95.0)
	streams["hit_spike"] = _make_impact(0.045, 0.24, 2050.0, 620.0)
	streams["kill_confirm"] = _make_kill_confirm()
	streams["overdrive_kill"] = OriginalOverdriveCue.build()
	streams["laser_loop"] = _make_laser_loop()
	streams["start"] = _make_tone(360.0, 0.22, 0.18, 0.55, 2.2)
	streams["victory"] = _make_tone(740.0, 0.35, 0.16, 0.55, 1.6)
	streams["defeat"] = _make_tone(120.0, 0.45, 0.2, 0.55, 0.55)
	streams["boss_phase"] = _make_boss_phase_cue()
	streams["boss_transition"] = _make_boss_transition_cue()
	streams["boss_tentacle"] = _make_boss_tentacle_cue()
	streams["boss_barrage"] = _make_boss_barrage_cue()
	streams["boss_death"] = _make_boss_death_cue()
	laser_loop_player = AudioStreamPlayer.new()
	laser_loop_player.stream = streams["laser_loop"]
	laser_loop_player.volume_db = -18.0
	add_child(laser_loop_player)
	for index in range(VOICE_POOL_SIZE):
		var voice := AudioStreamPlayer.new()
		voice.volume_db = -8.0
		add_child(voice)
		voice_pool.append(voice)

func _process(delta: float) -> void:
	_prune_playback_refs()
	for source in hit_cooldowns.keys():
		hit_cooldowns[source] = maxf(0.0, float(hit_cooldowns[source]) - delta)
	kill_confirm_cooldown = maxf(0.0, kill_confirm_cooldown - delta)
	shoot_cooldown = maxf(0.0, shoot_cooldown - delta)
	for cue in boss_cue_cooldowns.keys():
		boss_cue_cooldowns[cue] = maxf(0.0, float(boss_cue_cooldowns[cue]) - delta)

func play_hit(source: StringName, feedback_weight: int = EnemyScript.FeedbackWeight.MEDIUM) -> bool:
	if shutting_down:
		return false
	var resolved: StringName = source if hit_stream_names.has(source) else DamageTypes.GENERIC
	if float(hit_cooldowns.get(resolved, 0.0)) > 0.0:
		return false
	hit_cooldowns[resolved] = HIT_COOLDOWN
	play(_get_hit_stream_name(resolved, feedback_weight))
	return true

func play_shot() -> bool:
	if shutting_down:
		return false
	if shoot_cooldown > 0.0:
		return false
	shoot_cooldown = SHOOT_COOLDOWN
	play("shoot")
	return true

func play_player_impact(shield_only: bool) -> void:
	play("shield_hit" if shield_only else "player_hit")

func play_kill_confirm() -> bool:
	if shutting_down:
		return false
	if kill_confirm_cooldown > 0.0:
		return false
	kill_confirm_cooldown = KILL_CONFIRM_COOLDOWN
	play("kill_confirm")
	return true

func play_overdrive_kill() -> bool:
	if shutting_down:
		return false
	if kill_confirm_cooldown > 0.0:
		return false
	kill_confirm_cooldown = KILL_CONFIRM_COOLDOWN
	play("overdrive_kill")
	return true

func play_boss_cue(cue: StringName) -> bool:
	if shutting_down:
		return false
	var key := String(cue)
	if not streams.has(key):
		return false
	if key == "boss_tentacle" or key == "boss_barrage":
		if float(boss_cue_cooldowns.get(key, 0.0)) > 0.0:
			return false
		boss_cue_cooldowns[key] = BOSS_ATTACK_CUE_COOLDOWN
	play(key)
	return true

func _get_hit_stream_name(source: StringName, feedback_weight: int) -> String:
	if feedback_weight == EnemyScript.FeedbackWeight.LIGHT:
		return "hit_light"
	if feedback_weight == EnemyScript.FeedbackWeight.HEAVY:
		return "hit_heavy"
	return String(hit_stream_names.get(source, "enemy_hit"))

func set_laser_active(active: bool) -> void:
	if shutting_down:
		return
	if not is_instance_valid(laser_loop_player):
		laser_loop_player = null
		return
	if active and not laser_loop_player.playing:
		_play_tracked(laser_loop_player)
	elif not active and laser_loop_player.playing:
		laser_loop_player.stop()

func play(name: String) -> void:
	if silent_mode or shutting_down:
		return
	if not streams.has(name):
		return
	var voice: AudioStreamPlayer
	var gain := -8.0
	if name in ["player_hit", "shield_hit"]:
		voice = voice_pool[0]
		gain = -3.5
	elif name == "shoot":
		voice = voice_pool[shot_voice]
		shot_voice = 3 - shot_voice
		gain = -5.0
	else:
		for index in range(FIRST_SHARED, voice_pool.size()):
			if not voice_pool[index].playing:
				voice = voice_pool[index]
				break
		if voice == null:
			voice = voice_pool[voice_cursor]
			voice_cursor = FIRST_SHARED if voice_cursor + 1 >= voice_pool.size() else voice_cursor + 1
	if voice.playing:
		voice.stop()
	voice.stream = streams[name]
	voice.volume_db = gain
	_play_tracked(voice)

func play_bgm() -> void:
	if silent_mode or shutting_down:
		return
	if bgm_player == null:
		bgm_player = AudioStreamPlayer.new()
		bgm_player.stream = streams["bgm"]
		add_child(bgm_player)
	_apply_bgm_volume()
	if not bgm_player.playing:
		_play_tracked(bgm_player)

# Terminal disposal, not a pause: re-entering the tree cannot restart this manager.
# The caller must keep SceneTree frames running until is_shutdown_complete().
# Track replaced/stopped voices too, because stop() retires them asynchronously.
func _play_tracked(player: AudioStreamPlayer) -> void:
	player.play()
	if player.has_stream_playback():
		_playback_refs.append(weakref(player.get_stream_playback()))

func _prune_playback_refs() -> void:
	for index in range(_playback_refs.size() - 1, -1, -1):
		if _playback_refs[index].get_ref() == null:
			_playback_refs.remove_at(index)

func begin_shutdown() -> void:
	if shutting_down:
		return
	shutting_down = true
	for child in get_children():
		if child is AudioStreamPlayer:
			if child.has_stream_playback():
				_playback_refs.append(weakref(child.get_stream_playback()))
			child.stop()
			child.stream = null
	streams.clear()
	voice_pool.clear()
	bgm_player = null
	laser_loop_player = null

func is_shutdown_complete() -> bool:
	_prune_playback_refs()
	return shutting_down and _playback_refs.is_empty()

func _exit_tree() -> void:
	# Best effort only. Normal close drains before this synchronous callback.
	begin_shutdown()

func stop_bgm() -> void:
	if bgm_player != null:
		bgm_player.stop()

func set_bgm_volume(value: float) -> void:
	bgm_volume_linear = clampf(value, 0.0, 1.0)
	_apply_bgm_volume()

func set_bgm_muted(muted: bool) -> void:
	bgm_muted = muted
	_apply_bgm_volume()

func _apply_bgm_volume() -> void:
	if bgm_player == null:
		return
	if bgm_muted or bgm_volume_linear <= 0.001:
		bgm_player.volume_db = -80.0
	else:
		bgm_player.volume_db = linear_to_db(bgm_volume_linear) - 10.0

func _make_tone(freq: float, duration: float, attack: float, volume: float, sweep: float = 1.0) -> AudioStreamWAV:
	var sample_rate := 22050
	var sample_count := int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	for i in range(sample_count):
		var t := float(i) / float(sample_rate)
		var progress := float(i) / maxf(1.0, float(sample_count - 1))
		var env := minf(1.0, progress / maxf(0.001, attack)) * (1.0 - progress)
		var current_freq := lerpf(freq, freq * sweep, progress)
		var sample := sin(TAU * current_freq * t) * env * volume
		var value := int(clampf(sample, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, value)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav

func _make_player_impact(shield_only: bool) -> AudioStreamWAV:
	# A broken descending pulse for lost HP and two glass partials for armor.
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var count := int((0.155 if shield_only else 0.205) * wav.mix_rate)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for index in count:
		var t := float(index) / wav.mix_rate
		var p := float(index) / (count - 1)
		var envelope := minf(1.0, t * 600.0) * pow(1.0 - p, 1.35)
		var sample: float
		if shield_only:
			sample = 0.39 * sin(TAU * t * 1190.0) + 0.25 * sin(TAU * t * 1760.0)
			sample += 0.16 * sin(TAU * t * 474.0)
		else:
			phase += TAU * lerpf(385.0 if p < 0.32 else 224.0, 78.0, p) / wav.mix_rate
			var bite := 0.36 * sin(phase) + 0.13 * sin(phase * 3.0) + 0.06 * sin(phase * 5.0)
			sample = bite + 0.31 * sin(phase * 0.5) + 0.14 * sin(TAU * t * 2180.0) * exp(-t * 95.0)
		data.encode_s16(index * 2, roundi(clampf(sample * envelope, -1.0, 1.0) * 32767.0))
	wav.data = data
	return wav

func _make_gunshot() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.072
	var sample_count := int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var noise_seed := 0x51A7B00
	for i in range(sample_count):
		noise_seed = int((1103515245 * noise_seed + 12345) & 0x7fffffff)
		var t := float(i) / float(sample_rate)
		var progress := float(i) / maxf(1.0, float(sample_count - 1))
		var attack := minf(1.0, t / 0.0015)
		var noise := (float(noise_seed % 2000) / 1000.0) - 1.0
		var crack := noise * exp(-t * 165.0) * 0.88
		var body_frequency := lerpf(145.0, 72.0, progress)
		var body := sin(TAU * body_frequency * t) * exp(-t * 38.0) * 0.48
		var snap_frequency := lerpf(1180.0, 260.0, progress)
		var snap := sin(TAU * snap_frequency * t) * exp(-t * 62.0) * 0.38
		var sample := (crack + body + snap) * attack * 0.82
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav

func _make_bgm_loop() -> AudioStreamWAV:
	var sample_rate := 16000
	var total_beats := BGM_BEATS_PER_BAR * BGM_BAR_COUNT
	var seconds_per_beat := 60.0 / BGM_BPM
	var duration := float(total_beats) * seconds_per_beat
	var sample_count := int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var bass_notes := PackedFloat32Array([
		55.0, 55.0, 65.41, 55.0,
		49.0, 55.0, 73.42, 65.41,
		55.0, 82.41, 73.42, 55.0,
		49.0, 55.0, 65.41, 49.0,
	])
	var motif_notes := PackedFloat32Array([220.0, 196.0, 220.0, 246.94])
	var noise_seed := 0x4D3C2B1A
	for i in range(sample_count):
		noise_seed = int((1103515245 * noise_seed + 12345) & 0x7fffffff)
		var t := float(i) / float(sample_rate)
		var beat_position := t / seconds_per_beat
		var beat_index := int(floor(beat_position)) % total_beats
		var beat_phase := fmod(beat_position, 1.0)
		var beat_time := beat_phase * seconds_per_beat
		var bar_beat := beat_index % BGM_BEATS_PER_BAR
		var eighth_position := beat_position * 2.0
		var eighth_index := int(floor(eighth_position)) % bass_notes.size()
		var eighth_phase := fmod(eighth_position, 1.0)
		var eighth_time := eighth_phase * seconds_per_beat * 0.5
		var sixteenth_position := beat_position * 4.0
		var sixteenth_index := int(floor(sixteenth_position)) % 16
		var sixteenth_phase := fmod(sixteenth_position, 1.0)

		var kick_envelope := minf(1.0, beat_phase / 0.012) * exp(-beat_phase * 10.5)
		var kick_frequency := lerpf(165.0, 46.0, minf(1.0, beat_phase * 2.4))
		var kick_body := sin(TAU * kick_frequency * beat_time)
		var kick_click := sin(TAU * 1850.0 * beat_time) * exp(-beat_phase * 52.0)
		var kick_accent := 1.0 if bar_beat in [0, 2] else 0.86
		var kick := clampf((kick_body * 1.5 + kick_click * 0.38) * kick_envelope, -1.0, 1.0) * kick_accent

		var bass_attack := minf(1.0, eighth_phase / 0.035)
		var bass_envelope := bass_attack * pow(1.0 - eighth_phase, 0.72)
		var bass_frequency: float = bass_notes[eighth_index]
		var bass_saw := fmod(bass_frequency * eighth_time, 1.0) * 2.0 - 1.0
		var bass_sub := sin(TAU * bass_frequency * 0.5 * eighth_time)
		var bass_gate := 1.0 if eighth_index not in [3, 7, 11, 15] else 0.28
		var bass := clampf((bass_saw * 0.72 + bass_sub * 0.58) * 1.45, -1.0, 1.0) * bass_envelope * bass_gate

		var noise := (float(noise_seed % 2000) / 1000.0) - 1.0
		var transient_attack := minf(1.0, sixteenth_phase / 0.025)
		var hat_envelope := transient_attack * exp(-sixteenth_phase * (12.0 if sixteenth_index % 4 == 2 else 24.0))
		var metallic := sin(TAU * 3150.0 * t) * 0.55 + sin(TAU * 4725.0 * t) * 0.28
		var hat := (noise * 0.72 + metallic * 0.28) * hat_envelope

		var snare_envelope := minf(1.0, beat_phase / 0.018) * exp(-beat_phase * 16.0) if bar_beat in [1, 3] else 0.0
		var snare_tone := sin(TAU * 190.0 * beat_time) * 0.38
		var snare := (noise * 0.78 + snare_tone) * snare_envelope

		var motif_step := int(floor(beat_position * 0.5)) % 4
		var motif_frequency: float = motif_notes[motif_step]
		var motif_phase := fmod(beat_position * 0.5, 1.0)
		var motif_attack := minf(1.0, motif_phase / 0.08)
		var motif_envelope := motif_attack * pow(1.0 - motif_phase, 1.5)
		var motif_wave := signf(sin(TAU * motif_frequency * t)) * 0.62 + sin(TAU * motif_frequency * 2.0 * t) * 0.18
		var motif := motif_wave * motif_envelope

		var sidechain := lerpf(0.42, 1.0, minf(1.0, beat_phase * 4.8))
		var raw_mix := kick * 0.66 + bass * 0.5 * sidechain + snare * 0.25 + hat * 0.12 + motif * 0.09 * sidechain
		var sample := clampf(raw_mix * 0.92, -0.94, 0.94)
		var value := int(clampf(sample, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, value)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = sample_count
	wav.data = data
	return wav

func _make_impact(duration: float, volume: float, start_freq: float, end_freq: float) -> AudioStreamWAV:
	var sample_rate := 22050
	var sample_count := int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var noise_seed := 12345
	for i in range(sample_count):
		noise_seed = int((1103515245 * noise_seed + 12345) & 0x7fffffff)
		var t := float(i) / float(sample_rate)
		var progress := float(i) / maxf(1.0, float(sample_count - 1))
		var env := pow(1.0 - progress, 2.2)
		var noise := (float(noise_seed % 2000) / 1000.0) - 1.0
		var sweep_freq := lerpf(start_freq, end_freq, progress)
		var tone := sin(TAU * sweep_freq * t) * 0.55
		var click := sin(TAU * (sweep_freq * 2.1) * t) * (1.0 - progress) * 0.28
		var sample := (noise * 0.45 + tone + click) * env * volume
		var value := int(clampf(sample, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, value)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav

func _make_heavy_impact() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.13
	var sample_count := int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var noise_seed := 0x2F6E2B1
	for i in range(sample_count):
		noise_seed = int((1103515245 * noise_seed + 12345) & 0x7fffffff)
		var t := float(i) / float(sample_rate)
		var progress := float(i) / maxf(1.0, float(sample_count - 1))
		var attack := minf(1.0, t / 0.002)
		var envelope := attack * pow(1.0 - progress, 1.7)
		var frequency := lerpf(180.0, 55.0, progress)
		var low_body := sin(TAU * frequency * t) * 0.72
		var low_harmonic := sin(TAU * frequency * 2.0 * t) * 0.22
		var noise := ((float(noise_seed % 2000) / 1000.0) - 1.0) * exp(-t * 45.0) * 0.28
		var sample := (low_body + low_harmonic + noise) * envelope * 0.74
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav

func _make_harmonic_impact(duration: float, volume: float, frequency: float, noise_mix: float) -> AudioStreamWAV:
	var sample_rate := 22050
	var sample_count := int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var noise_seed := 24681
	for i in range(sample_count):
		noise_seed = int((1103515245 * noise_seed + 12345) & 0x7fffffff)
		var t := float(i) / float(sample_rate)
		var progress := float(i) / maxf(1.0, float(sample_count - 1))
		var attack := minf(1.0, progress / 0.12)
		var envelope := attack * pow(1.0 - progress, 1.8)
		var harmonic := sin(TAU * frequency * t) + sin(TAU * frequency * 2.0 * t) * 0.36
		var noise := ((float(noise_seed % 2000) / 1000.0) - 1.0) * noise_mix
		data.encode_s16(i * 2, int(clampf((harmonic * 0.55 + noise) * envelope * volume, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav

func _make_kill_confirm() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.12
	var sample_count := int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var noise_seed := 97531
	for i in range(sample_count):
		noise_seed = int((1103515245 * noise_seed + 12345) & 0x7fffffff)
		var t := float(i) / float(sample_rate)
		var progress := float(i) / maxf(1.0, float(sample_count - 1))
		var envelope := pow(1.0 - progress, 2.0)
		var low_frequency := lerpf(230.0, 78.0, progress)
		var low_impact := sin(TAU * low_frequency * t) * 0.72
		var confirm_click := sin(TAU * 1320.0 * t) * exp(-progress * 18.0) * 0.5
		var noise := ((float(noise_seed % 2000) / 1000.0) - 1.0) * exp(-progress * 24.0) * 0.22
		var sample := (low_impact + confirm_click + noise) * envelope * 0.68
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav

func _make_laser_loop() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 1.0
	var sample_count := int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	for i in range(sample_count):
		var t := float(i) / float(sample_rate)
		var modulation := 0.82 + 0.18 * sin(TAU * 3.0 * t)
		var harmonics := sin(TAU * 180.0 * t) * 0.55 + sin(TAU * 360.0 * t) * 0.28 + sin(TAU * 540.0 * t) * 0.12
		data.encode_s16(i * 2, int(clampf(harmonics * modulation * 0.22, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = sample_count
	wav.data = data
	return wav

func _make_boss_phase_cue() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.5
	var sample_count := int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	for i in range(sample_count):
		var t := float(i) / float(sample_rate)
		var progress := float(i) / maxf(1.0, float(sample_count - 1))
		var attack := minf(1.0, progress / 0.08)
		var envelope := attack * pow(1.0 - progress, 1.4)
		var frequency := lerpf(220.0, 660.0, progress)
		var body := sin(TAU * frequency * t) * 0.6 + sin(TAU * frequency * 1.5 * t) * 0.25
		var shimmer := sin(TAU * frequency * 3.0 * t) * exp(-progress * 4.0) * 0.2
		data.encode_s16(i * 2, int(clampf((body + shimmer) * envelope * 0.6, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav

func _make_boss_transition_cue() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.45
	var sample_count := int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	for i in range(sample_count):
		var t := float(i) / float(sample_rate)
		var progress := float(i) / maxf(1.0, float(sample_count - 1))
		var tone_freq := 440.0 if int(progress * 4.0) % 2 == 0 else 330.0
		var envelope := pow(1.0 - progress, 1.2)
		var body := sin(TAU * tone_freq * t) * 0.55 + sin(TAU * tone_freq * 2.0 * t) * 0.18
		data.encode_s16(i * 2, int(clampf(body * envelope * 0.6, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav

func _make_boss_tentacle_cue() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.28
	var sample_count := int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var noise_seed := 0x0B0551
	for i in range(sample_count):
		noise_seed = int((1103515245 * noise_seed + 12345) & 0x7fffffff)
		var t := float(i) / float(sample_rate)
		var progress := float(i) / maxf(1.0, float(sample_count - 1))
		var envelope := pow(1.0 - progress, 1.5)
		var sweep := sin(TAU * lerpf(1400.0, 260.0, progress) * t) * 0.4
		var noise := ((float(noise_seed % 2000) / 1000.0) - 1.0) * 0.5
		data.encode_s16(i * 2, int(clampf((sweep + noise) * envelope * 0.55, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav

func _make_boss_barrage_cue() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.22
	var sample_count := int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	for i in range(sample_count):
		var t := float(i) / float(sample_rate)
		var progress := float(i) / maxf(1.0, float(sample_count - 1))
		var metallic := sin(TAU * 1870.0 * t) * 0.5 + sin(TAU * 2490.0 * t) * 0.3 + sin(TAU * 3110.0 * t) * 0.15
		var envelope := exp(-progress * 6.0)
		data.encode_s16(i * 2, int(clampf(metallic * envelope * 0.5, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav

func _make_boss_death_cue() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.85
	var sample_count := int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var noise_seed := 0xDEA7
	for i in range(sample_count):
		noise_seed = int((1103515245 * noise_seed + 12345) & 0x7fffffff)
		var t := float(i) / float(sample_rate)
		var progress := float(i) / maxf(1.0, float(sample_count - 1))
		var attack := minf(1.0, progress / 0.02)
		var envelope := attack * pow(1.0 - progress, 1.6)
		var frequency := lerpf(95.0, 28.0, progress)
		var low := sin(TAU * frequency * t) * 0.8
		var rumble := ((float(noise_seed % 2000) / 1000.0) - 1.0) * exp(-progress * 3.0) * 0.5
		data.encode_s16(i * 2, int(clampf((low + rumble) * envelope * 0.7, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav
