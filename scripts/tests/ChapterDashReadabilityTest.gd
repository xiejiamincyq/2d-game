extends SceneTree
## Exercise actual bound key, mouse and physics inputs, without moving the OS cursor.
const PlayerBody = preload("res://scripts/actors/Player.gd")
const Menu = preload("res://scripts/ui/CampaignStartScreen.gd")
const Definitions = preload("res://scripts/campaign/ChapterRunDefinitions.gd")
const AIM := Vector2(790, 270)
var failures := 0
var assertions := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: ChapterDashReadabilityTest " + message)

func _left(down: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_A
	key.pressed = down
	Input.parse_input_event(key)
	Input.flush_buffered_events()

func _dash(down: bool) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_RIGHT
	mouse.position = AIM
	mouse.global_position = AIM
	mouse.pressed = down
	Input.parse_input_event(mouse)
	Input.flush_buffered_events()

func _tick() -> void:
	await physics_frame
	await process_frame

func _exercise(boosted: bool, held: bool) -> void:
	var player := PlayerBody.new()
	player.position = Vector2(480, 270)
	root.add_child(player)
	var target := Enemy.new()
	target.position = AIM
	target.setup(Enemy.EnemyKind.SCRAPPER, 1, root, player)
	root.add_child(target)
	target.set_physics_process(false)
	player.fired.connect(func(shot: Node) -> void: shot.free())
	player.set_overdrive_active(boosted)
	await _tick()
	var motion := InputEventMouseMotion.new()
	motion.position = AIM
	motion.global_position = AIM
	root.push_input(motion, true)
	_left(true)
	await _tick()
	if not held:
		_left(false)
		await _tick()
	var start := player.global_position
	var cooldown: float = player.get_effective_dash_cooldown()
	_dash(true)
	await _tick()
	check(player.dash_active and Input.is_action_pressed("dash_melee"), "right button starts dash")
	check(player.primary_target == target and cos(player.gun_angle) > 0.8, "weapon aims at the right-hand enemy")
	check(player.dash_direction == Vector2.LEFT and player.global_position.x < start.x, "A or last movement leads dash left regardless of weapon")
	_dash(false)
	_left(false)
	await _tick()
	for i in 16:
		await _tick()
	check(not player.dash_active and is_equal_approx(start.x - player.global_position.x, player.dash_distance), "actual dash displacement")
	var ratio: float = player.get_dash_charge_ratio()
	var remaining: float = player.dash_cooldown_remaining
	check(ratio > 0 and ratio < 1 and is_equal_approx(ratio, 1.0 - remaining / cooldown), "progress is fraction of original cooldown")
	player.set_overdrive_active(not boosted)
	check(is_equal_approx(ratio, player.get_dash_charge_ratio()) and is_equal_approx(remaining, player.dash_cooldown_remaining), "overdrive cannot jump the current cooldown meter")
	player.dash_cooldown *= 0.93
	check(is_equal_approx(ratio, player.get_dash_charge_ratio()), "buying an upgrade cannot restart the current cooldown meter")
	_dash(true)
	await _tick()
	_dash(false)
	check(not player.dash_active and player.get_dash_charge_ratio() > ratio, "rejected input cannot reset the progress bar")
	for i in 150:
		if player.dash_cooldown_remaining <= 0.0:
			break
		await _tick()
	check(player.get_dash_charge_ratio() == 1.0 and player.dash_cooldown_remaining == 0, "ready indication matches the real countdown")
	_dash(true)
	await _tick()
	_dash(false)
	check(player.dash_active and absf(player.dash_cooldown_remaining - player.get_effective_dash_cooldown()) < 0.1, "next dash uses the changed cooldown")
	target.queue_free()
	player.queue_free()
	await process_frame

func _run() -> void:
	await _exercise(false, true)
	await _exercise(true, false)
	var menu := Menu.new()
	root.add_child(menu)
	await process_frame
	check(menu._footer.text.contains("自动攻击最近的敌人") and menu._footer.text.contains("移动方向") and not menu._footer.text.contains("向准星"), "menu teaches actual movement")
	check(Definitions.POLICIES[1].field_tip.contains("自动攻击最近的敌人") and Definitions.POLICIES[1].field_tip.contains("移动方向") and Definitions.POLICIES[1].field_tip.contains("脚下"), "intro teaches direction and readiness")
	menu.queue_free()
	await process_frame
	if failures == 0:
		print("TEST PASS: ChapterDashReadabilityTest %d" % assertions)
	quit(int(failures > 0))
