extends SceneTree
## Use the real six actors and clocks. No scheduled damage or world targeting
## may be changed by the chapter skins, portrait or HUD countdown.
const Bar = preload("res://scripts/ui/BossHealthBar.gd")
const Player = preload("res://scripts/actors/Player.gd")
const ACTORS := [
	preload("res://scripts/actors/NurseryVineBoss.gd"),
	preload("res://scripts/actors/FoundryFurnaceBoss.gd"),
	preload("res://scripts/actors/SaltTideBoss.gd"),
	preload("res://scripts/actors/ArchiveArchivistBoss.gd"),
	preload("res://scripts/actors/EchoBellPriestBoss.gd"),
	preload("res://scripts/actors/RiftObserverBoss.gd"),
]
var checks := 0
var failed := false
var portraits := []

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, issue: String) -> void:
	checks += 1
	if not ok:
		failed = true
		push_error("TEST FAIL: B1BossPresentationTest " + issue)

func _step(boss: Node, dt: float) -> void:
	while dt > 0.000001:
		var step := minf(dt, 1.0 / 120.0)
		boss._physics_process(step)
		dt -= step

func _check_cue(boss: Node, bar: Bar, skin: Node, action: StringName) -> void:
	var combat: Node = boss.get_attack_director()
	var label := String(action)
	if not combat.start_action(action):
		check(false, "could not arm " + label)
		return
	var position: Vector2 = boss.global_position
	var target_hp: float = combat.target_player.health.current_health
	var seconds: float = combat.DURATIONS[action][0]
	_step(boss, seconds * 0.1)
	skin.sample()
	bar._process(0)
	var early: int = skin._power
	_step(boss, seconds * 0.8)
	skin.sample()
	bar._process(0)
	check(skin._power > early and early > 0 and not skin._points.is_empty(), label + " missing wind-up")
	check(bar.cue_label.visible and bar.cue_label.text.contains(Bar.MOVES[action]) and bar._segments == 7, label + " HUD missed warning clock")
	check(boss.global_position == position and combat.target_player.health.current_health == target_hp, label + " moved or damaged in warning")
	for width in [360, 540, 689, 920]:
		bar.size.x = width
		check(bar.name_label.get_rect().end.x < bar.cue_label.get_rect().position.x, label + " title covers countdown")
		check(bar.cue_label.get_rect().end.x < bar.phase_label.get_rect().position.x and bar.cue_label.get_rect().end.y <= 18, label + " countdown covers HP or phase")
	combat.cancel_action()
	skin.sample()
	bar._process(0)
	check(skin._power == 0 and not bar.cue_label.visible, label + " retained cancelled tell")

func _run() -> void:
	var bar := Bar.new()
	root.add_child(bar)
	for i in ACTORS.size():
		var host := Node2D.new()
		root.add_child(host)
		var player := Player.new()
		player.position = Vector2.RIGHT * 150
		host.add_child(player)
		player.set_physics_process(false)
		var boss = ACTORS[i].new()
		boss.world_bounds = Rect2(-1200, -1200, 2400, 2400)
		boss.setup(i + 1, host, player)
		host.add_child(boss)
		boss.set_physics_process(false)
		var skin: Node = boss.get_visual_node().get_node("Facing/Skin/B1BossSkin")
		var combat: Node = boss.get_attack_director()
		bar.show_boss(boss.get_display_name(), boss.health.max_health)
		bar.bind_actor(boss)
		boss.health_changed.connect(bar.set_boss_health)
		check(bar.portrait != null and bar.cue_label.visible and bar._trail == 1.0, "stale binding")
		var image := bar.portrait.get_image()
		var fingerprint := hash(image.get_data())
		check(image.get_used_rect().has_area() and not portraits.has(fingerprint), "blank or reused portrait")
		portraits.append(fingerprint)
		_step(boss, 1.41)
		var count := 0
		var original: Texture2D
		for phase in range(1, 4):
			if phase > 1:
				# A single hit queues both forms. Actual HP drops first.
				if phase == 2:
					boss.take_damage(boss.health.max_health * 0.72)
					check(is_equal_approx(bar.health_bar.ratio, 0.28) and bar._trail > 0.9, "damage hidden by animation")
				_step(boss, 0.1)
				bar._process(0)
				skin.sample()
				check(bar.cue_label.visible and bar.cue_label.text == Bar.CHANGES[i][phase - 2], "missing transition")
				check(skin.phase == phase - 1 and bar._phase == skin.phase, "queued phase shown too early")
				_step(boss, 0.56)
				bar._process(1)
			combat.attack_gap = 99
			skin.sample()
			check(skin.phase == phase and combat.current_phase == phase and bar._phase == phase, "phase out of sync")
			var visible := 0
			for part in skin.pieces:
				if part.sprite.visible:
					visible += 1
					if part.min_phase == 1:
						if phase == 1: original = part.sprite.texture
						if phase == 3: check(part.sprite.texture == part.peak_texture, "missing phase 3 palette")
			check(visible > count, "missing new silhouette")
			count = visible
		check(original != null and original != skin.pieces.back().sprite.texture, "phase palette frozen")
		check(is_equal_approx(bar._trail, bar.health_bar.ratio), "damage tail never settled")
		player.position = Vector2.RIGHT * 150
		boss.position = Vector2.ZERO
		for action in combat.DURATIONS:
			_check_cue(boss, bar, skin, action)
		var first: StringName = combat.DURATIONS.keys()[0]
		check(combat.start_action(first), "warning restart failed")
		_step(boss, 0.08)
		skin.sample()
		bar._process(0)
		if i % 2 == 0:
			combat.set_target_hidden(true)
			skin.sample()
			bar._process(0)
			check(not bar.cue_label.visible and skin._power == 0, "stealth did not cancel telegraph")
			combat.shutdown()
			bar._process(0)
			check(not bar.visible, "shutdown retained Boss rail")
		host.free()
		bar._process(0)
		check(not bar.visible and not bar.cue_label.visible and bar.portrait == null, "retained freed Boss")
		bar.show_boss("深渊监工 / OVERSEER", 1000)
		bar.bind_actor(null)
		check(bar.visible and not bar.cue_label.visible and bar.portrait == null, "legacy reentry retained binding")
		bar.hide_boss()
	bar.free()
	await process_frame
	if not failed:
		print("TEST PASS: B1BossPresentationTest %d" % checks)
	quit(1 if failed else 0)
