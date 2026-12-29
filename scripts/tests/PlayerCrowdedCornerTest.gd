extends SceneTree
## Ordinary physics fixture fitted to the wall and end position observed in the
## 23018 first-region diagnostic. Original enemy positions were not recorded.
const Layout = preload("res://scripts/world/NurseryArenaLayout.gd")
const Player = preload("res://scripts/actors/Player.gd")
const Enemy = preload("res://scripts/actors/Enemy.gd")
const START := Vector2(1027.8388671875,396.86474609375)
const WITNESS := Vector2(1027.89562988281,396.865447998047)
const NEIGHBORS := [
	Vector2(1015.09814453125,425.020172119141),
	Vector2(997.189514160156,400.816558837891),
	Vector2(1009.44897460938,372.025756835938),
]
var checks := 0
var failures := 0
var layout: Node
var wall_rect: Rect2

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: PlayerCrowdedCornerTest " + label)

func _initialize() -> void:
	call_deferred("_run")

func _gap(point: Vector2, radius: float) -> float:
	return point.distance_to(point.clamp(wall_rect.position, wall_rect.end)) - radius

# Independent geometric check so the same fixture also runs against the
# compiled pack, where the automation driver is deliberately absent.
func _valid_position(point: Vector2, radius: float) -> bool:
	var bounds: Rect2 = layout.world_bounds.grow(-radius + 0.05)
	if point != point.clamp(bounds.position, bounds.end):
		return false
	for obstacle in layout.obstacle_descriptors:
		var rect: Rect2 = obstacle.rect
		if point.distance_to(point.clamp(rect.position, rect.end)) < radius - 0.05:
			return false
	return true

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--physics-hz="):
			Engine.physics_ticks_per_second = arg.trim_prefix("--physics-hz=").to_int()
	check(Engine.physics_ticks_per_second in [30, 60, 120], "unsupported physics rate")
	layout = Layout.new()
	root.add_child(layout)
	layout.generate_map(503484326)
	for body in layout.get_children():
		var shape: CollisionShape2D = body.get_node("CollisionShape2D")
		var rect := Rect2(shape.global_position - shape.shape.size / 2, shape.shape.size)
		if rect.position.distance_to(Vector2(1043.877075,295.745544)) < 0.001:
			wall_rect = rect
			check(not shape.disabled and (body.collision_layer & 1) != 0, "missing solid wall")
			break
	check(wall_rect.has_area(), "original nursery wall missing")
	check(not _valid_position(WITNESS, Player.BODY_RADIUS), "source witness unexpectedly accepted")
	await process_frame
	for count in range(4):
		await _case(count, false)
	await _case(3, true)
	if failures == 0:
		print("TEST PASS: PlayerCrowdedCornerTest %d" % checks)
	quit(1 if failures else 0)

func _case(count: int, hurt: bool) -> void:
	var actor := Player.new()
	actor.position = START
	actor.world_bounds = layout.world_bounds
	root.add_child(actor)
	var foes: Array[CharacterBody2D] = []
	for index in count:
		var enemy := Enemy.new()
		enemy.setup(Enemy.EnemyKind.SCRAPPER, 1, root, actor)
		enemy.position = NEIGHBORS[index]
		enemy.world_bounds = layout.world_bounds
		root.add_child(enemy)
		check(START.distance_to(enemy.position) > actor.get_body_radius() + enemy.body_radius, "initial actor overlap")
		check(_gap(enemy.position, enemy.body_radius) > 0.0, "initial foe in wall")
		for other in foes:
			check(other.position.distance_to(enemy.position) > other.body_radius + enemy.body_radius, "initial foe overlap")
		foes.append(enemy)
	check(_gap(actor.position, actor.player_collision.shape.radius) > 0.0, "initial player in wall")
	for step in [24.0,48.0,72.0]:
		check(layout.is_position_walkable(START + Vector2.ONE.normalized() * step, actor.get_body_radius()), "pilot would reject diagonal input")
	if hurt:
		check(actor.take_damage(19.0) and actor.health.current_health == 81, "missing damage control")
	Input.action_press("move_right")
	Input.action_press("move_down")
	await physics_frame
	var start_transform: Transform2D = PhysicsServer2D.body_get_state(actor.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	check(start_transform.origin == START, "start transform not synchronized")
	for enemy in foes:
		var transform: Transform2D = PhysicsServer2D.body_get_state(enemy.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
		check(transform.origin == enemy.position, "foe transform not synchronized")
	await process_frame
	Input.action_release("move_right")
	Input.action_release("move_down")
	var gap := _gap(actor.position, actor.player_collision.shape.radius)
	print("CROWDED CORNER ", JSON.stringify({"foes":count, "hurt":hurt, "x":actor.position.x, "y":actor.position.y, "physical_gap":gap, "slides":actor.get_slide_collision_count()}))
	check(not actor.dash_active and not actor.is_stealthed() and not actor.player_collision.disabled, "wrong motion branch")
	check(actor.get_slide_collision_count() > 0, "native contact solver not exercised")
	check(_valid_position(actor.position, actor.get_body_radius()), "ordinary movement entered terrain")
	check(gap >= -0.05, "collision circle inside actual rectangle")
	var frame_motion := actor.get_effective_move_speed() / Engine.physics_ticks_per_second
	if count == 0:
		check(actor.position.y > START.y + frame_motion * 0.25, "unobstructed corner slide stalled")
	if count == 3:
		Input.action_press("move_right")
		Input.action_press("move_down")
		for step in 8:
			await physics_frame
			await process_frame
			check(_valid_position(actor.position, actor.get_body_radius()), "continued pressure entered terrain")
		Input.action_release("move_right")
		Input.action_release("move_down")
	for enemy in foes:
		enemy.free()
	var previous := actor.position
	Input.action_press("move_left")
	await physics_frame
	await process_frame
	Input.action_release("move_left")
	check(previous.x - actor.position.x > frame_motion * 0.75 and _gap(actor.position, actor.get_body_radius()) > 0.0, "could not leave corner")
	actor.free()
