extends SceneTree
## Sample each real actor between attacks and its automatic decision clock.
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
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("TEST FAIL: JourneyBossTacticsTest " + label)

func _automatic(boss: Node, player: Player, distance: float, move: StringName) -> void:
	var clock: Node = boss.get_attack_director()
	player.position = boss.position + Vector2.RIGHT * distance
	boss._update_visual_facing(player.position)
	clock.attack_gap = 0
	clock.advance(1.0 / 60.0)
	check(clock.action_stage == clock.Stage.WARNING and clock.action == move, "%s at %.0f expected %s, got %s" % [boss.get_display_name(), distance, move, clock.action])
	check(clock.is_movement_locked(), "no sliding through the wind-up")
	clock.set_target_hidden(true)
	check(not clock.is_attacking(), "hidden target cancels the telegraph")
	clock.set_target_hidden(false)

func _run() -> void:
	for number in range(1, 7):
		var host := Node2D.new()
		root.add_child(host)
		var player := Player.new()
		player.position = Vector2.RIGHT * 160
		host.add_child(player)
		player.set_physics_process(false)
		var boss = ACTORS[number - 1].new()
		boss.world_bounds = Rect2(-1600, -1200, 3200, 2400)
		boss.setup(number, host, player)
		host.add_child(boss)
		boss.set_physics_process(false)
		var clock: Node = boss.get_attack_director()
		clock.advance(1.4)
		check(clock.current_phase == 1, "finished entrance")
		check(boss.get_combat_safe_rect().has_point(boss.position), "sample inside safe camera rect")
		match number:
			1:
				player.position.x = 230
				check(boss.get_combat_movement_direction(player).x > 0, "vine closes to real lash range")
				_automatic(boss, player, 229, &"seeds")
				_automatic(boss, player, 166, &"lash")
				_automatic(boss, player, 166, &"seeds")
			2:
				player.position.x = 255
				check(boss.get_combat_movement_direction(player).x > 0, "furnace closes to reach")
				_automatic(boss, player, 315, &"ram")
				_automatic(boss, player, 158, &"jet")
			3:
				_automatic(boss, player, 225, &"ripple")
				_automatic(boss, player, 223, &"salt")
				_automatic(boss, player, 222, &"ripple")
				_automatic(boss, player, 120, &"pincer")
			4:
				player.position.x = 276
				clock.next_primary = &"page"
				var page: Vector2 = boss.get_combat_movement_direction(player)
				clock.next_primary = &"seal"
				check(page.y * boss.get_combat_movement_direction(player).y < 0, "archivist changes side for the seal")
			5:
				player.position.x = 150
				clock.next_action_index = 0
				check(boss.get_combat_movement_direction(player).x > 0, "priest advances for bell")
				clock.next_action_index = 1
				check(boss.get_combat_movement_direction(player).x < 0, "priest opens space for pendants")
			6:
				player.position.x = 250
				clock.next_action_index = 0
				var beam: Vector2 = boss.get_combat_movement_direction(player)
				clock.next_action_index = 1
				check(beam.y * boss.get_combat_movement_direction(player).y < 0, "observer countersweeps for probes")
		boss.position = Vector2(900, 0)
		check(boss.get_combat_movement_direction(player).x < 0, "offscreen return overrides footwork")
		host.free()
		await process_frame
	if failures == 0:
		print("TEST PASS: JourneyBossTacticsTest %d" % checks)
	quit(1 if failures else 0)
