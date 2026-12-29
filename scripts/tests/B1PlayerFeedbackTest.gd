extends SceneTree

const Hero := preload("res://scripts/actors/Player.gd")
const Audio := preload("res://scripts/systems/AudioManager.gd")
var assertions := 0
var failures := 0
var impacts: Array[bool] = []

func check(ok: bool, reason: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: B1PlayerFeedbackTest " + reason)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var hero := Hero.new()
	root.add_child(hero)
	hero.set_physics_process(false)
	var audio := Audio.new()
	root.add_child(audio)
	hero.impact_received.connect(audio.play_player_impact)
	hero.impact_received.connect(func(only_shield: bool): impacts.append(only_shield))
	hero.fired.connect(func(shot: Node):
		audio.play_shot()
		shot.free())
	var skin: Node2D = hero.native_motion.skin
	var origin := hero.global_transform
	var idle: Vector2 = skin.body_origin
	hero.weapon_lines = 4
	hero._fire(Vector2(500,0))
	hero._update_visual_animation(0.016)
	check(skin.shot_age < 0.035 and skin.body_origin != idle, "actual volley lacks visible recoil")
	check(audio.voice_pool[1].playing and not audio.voice_pool[2].playing, "multi-line volley must play exactly one shot")
	hero._update_visual_animation(0.061)
	check(skin.shot_age > 0.068, "recoil never settled between shots")
	hero.shield = 3.0
	check(hero.take_damage(2.0), "shielded fixture rejected")
	check(impacts == [true] and skin.shield_hit and skin.flash_level > 0.8, "shield hit feedback missing")
	check(audio.voice_pool[0].playing and audio.voice_pool[0].stream == audio.streams.shield_hit, "shield impact silent")
	check(not hero.take_damage(3.0) and impacts.size() == 1, "immune damage replayed impact")
	hero.health._process(0.36)
	check(hero.take_damage(3.0) and impacts == [true, false], "shield break did not register a single HP impact")
	hero._update_visual_animation(0.024)
	check(not skin.shield_hit and skin.flash_level > 0.8 and skin.body_origin != idle, "missing HP flash and recoil")
	for i in 60:
		audio.play("coin")
	check(audio.voice_pool[0].stream == audio.streams.player_hit and audio.voice_pool[1].stream == audio.streams.shoot, "dense effects stole hero voices")
	check(audio.voice_pool.size() == 16, "player sounds grew voice pool")
	hero._update_visual_animation(0.4)
	check(skin.flash_level == 0 and hero.global_transform == origin, "impact persisted or changed gameplay position")
	for key in ["player_hit", "shield_hit", "shoot"]:
		var wav: AudioStreamWAV = audio.streams[key]
		var count := wav.data.size() >> 1
		var peak := 0.0
		var sum_sq := 0.0
		for i in count:
			var sample := float(wav.data.decode_s16(i * 2)) / 32768.0
			peak = maxf(peak, absf(sample))
			sum_sq += sample * sample
		var rms := sqrt(sum_sq / count)
		print("%s duration=%.3f peak=%.3f rms=%.3f" % [key, wav.get_length(), peak, rms])
		check(rms > 0.045 and wav.get_length() >= 0.06, key + " is too faint or short")
	audio.begin_shutdown()
	while not audio.is_shutdown_complete():
		await process_frame
	audio.free()
	hero.free()
	await process_frame
	if failures == 0:
		print("TEST PASS: B1PlayerFeedbackTest ", assertions)
	quit(1 if failures else 0)
