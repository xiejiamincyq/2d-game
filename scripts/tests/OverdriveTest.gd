extends SceneTree

const MainScript = preload("res://scripts/Main.gd")
const EnemyScript = preload("res://scripts/actors/Enemy.gd")
const DamageTypes = preload("res://scripts/components/DamageTypes.gd")
const ProjectileScript = preload("res://scripts/components/Projectile.gd")
const TestSupport = preload("res://scripts/tests/TestSupport.gd")

var assertions := 0

func _assert_true(condition: bool, message: String) -> bool:
	assertions += 1
	if condition:
		return true
	push_error("TEST FAIL: OverdriveTest: " + message)
	quit(1)
	return false

func _spawn_enemy(scene: Node, kind: int) -> Node:
	scene.wave_director._spawn_enemy_at(kind, Vector2(320.0, 0.0))
	return scene.wave_director.active_enemies[-1]

func _check_kill_charge(scene: Node) -> bool:
	var previous_charge := 0.0
	for kind in [
		EnemyScript.EnemyKind.SCRAPPER, EnemyScript.EnemyKind.DASHER, EnemyScript.EnemyKind.SPITTER,
		EnemyScript.EnemyKind.MARKSMAN, EnemyScript.EnemyKind.LOBBER, EnemyScript.EnemyKind.BRUISER,
	]:
		scene.overdrive_charge = 0.0
		var enemy := _spawn_enemy(scene, kind)
		enemy.take_damage(1.0, DamageTypes.LASER)
		if not _assert_true(is_zero_approx(scene.overdrive_charge), "nonlethal minion damage granted charge"):
			return false
		enemy.take_damage(enemy.health.max_health, DamageTypes.PROJECTILE)
		if not _assert_true(scene.overdrive_charge > previous_charge, "kill reward did not increase for kind %d" % kind):
			return false
		previous_charge = scene.overdrive_charge
	return true

func _check_boss_charge(scene: Node) -> bool:
	scene.overdrive_charge = 0.0
	var overseer := _spawn_enemy(scene, EnemyScript.EnemyKind.OVERSEER)
	overseer.health.current_health = 40.0
	overseer.take_damage(60.0, DamageTypes.PROJECTILE)
	if not _assert_true(is_equal_approx(scene.overdrive_charge, 2.0), "legacy Overseer did not use Boss damage rules"):
		return false

	scene.overdrive_charge = 0.0
	var boss: Node = scene.wave_director._spawn_boss_at(Vector2(320.0, 0.0))
	boss.set_physics_process(false)
	boss.take_damage(200.0, DamageTypes.PROJECTILE)
	if not _assert_true(is_zero_approx(scene.overdrive_charge), "rejected entrance hit granted charge"):
		return false
	boss._physics_process(boss.get_attack_director().ENTRANCE_SECONDS + 0.01)
	var kills: int = scene.kill_count
	var combo: int = scene.combo_count
	boss.take_damage(5.0, DamageTypes.BURN)
	boss.take_damage(25.0, DamageTypes.LASER)
	if not _assert_true(is_equal_approx(scene.overdrive_charge, 1.5), "Boss hits lost fractional charge"):
		return false
	if not _assert_true(scene.kill_count == kills and scene.combo_count == combo, "Boss hits counted as kills"):
		return false

	scene.overdrive_charge = 99.0
	boss.take_damage(40.0, DamageTypes.PROJECTILE)
	if not _assert_true(scene.overdrive_active and scene.overdrive_charge == scene.OVERDRIVE_MAX_CHARGE, "Boss damage did not cap and activate overdrive"):
		return false
	scene._update_combo(1.0)
	var remaining: float = scene.overdrive_charge
	boss.take_damage(100.0, DamageTypes.ARC)
	_spawn_enemy(scene, EnemyScript.EnemyKind.DASHER).take_damage(100.0)
	if not _assert_true(is_equal_approx(scene.overdrive_charge, remaining), "Boss damage or reinforcement kill refilled active overdrive"):
		return false
	scene._update_combo(3.0)

	boss.health.current_health = 10.0
	boss.take_damage(200.0, DamageTypes.DASH)
	if not _assert_true(is_equal_approx(scene.overdrive_charge, 0.5), "Boss death counted overkill or added a kill bonus"):
		return false
	return _assert_true(scene.kill_count == kills + 2, "reinforcement and Boss deaths should each count once")

func _initialize() -> void:
	var scene: Node = MainScript.new()
	root.add_child(scene)
	await process_frame
	scene._start_run()
	scene.player.advance_entrance(scene.player.get_entrance_duration() + 0.01)
	scene._transition_to(scene.RunState.PLAYING)
	if not _check_kill_charge(scene) or not _check_boss_charge(scene):
		return
	scene.overdrive_charge = scene.OVERDRIVE_MAX_CHARGE - 7.0
	_spawn_enemy(scene, EnemyScript.EnemyKind.SCRAPPER).take_damage(100.0)
	if not _assert_true(scene.overdrive_active and scene.player.is_damage_immune(), "threshold kill did not enter invulnerable overdrive"):
		return
	if not _assert_true(is_equal_approx(scene.player.get_effective_fire_rate(), scene.player.fire_rate * 2.0), "overdrive did not double fire rate"):
		return
	scene._transition_to(scene.RunState.WAVE_CLEAR)
	if not _assert_true(
		not scene.overdrive_active
		and not scene.player.overdrive_active
		and not scene.player.is_damage_immune(),
		"entering the pre-upgrade flow did not immediately exit overdrive"
	):
		return
	scene._set_overdrive(true)
	scene._transition_to(scene.RunState.SETTLEMENT)
	if not _assert_true(
		not scene.overdrive_active
		and not scene.player.overdrive_active
		and not scene.player.is_damage_immune(),
		"opening the upgrade page did not immediately exit overdrive"
	):
		return
	scene._transition_to(scene.RunState.PLAYING)
	scene._set_overdrive(true)
	scene._update_combo(4.0)
	if not _assert_true(not scene.overdrive_active and not scene.player.is_damage_immune(), "overdrive did not end and clear immunity"):
		return
	var projectile := ProjectileScript.new()
	projectile.overdrive_visual = true
	projectile.velocity = Vector2(620.0, 0.0)
	root.add_child(projectile)
	await process_frame
	var gpu_emitter_count := 0
	for child in projectile.get_children():
		if child is GPUParticles2D:
			gpu_emitter_count += 1
	if not _assert_true(gpu_emitter_count == 0, "each overdrive projectile still allocates a GPU particle emitter"):
		return
	projectile.queue_free()
	TestSupport.stop_audio(scene.audio)
	await create_timer(0.25).timeout
	scene.queue_free()
	paused = false
	await process_frame
	print("TEST PASS: OverdriveTest %d" % assertions)
	quit(0)
