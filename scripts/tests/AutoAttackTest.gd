extends SceneTree
## Actual Player and enemy classes. Controlled geometry, no simulated damage.
const PlayerActor = preload("res://scripts/actors/Player.gd")
const Foe = preload("res://scripts/actors/Enemy.gd")
const Boss = preload("res://scripts/actors/OverseerBoss.gd")
const Grenade = preload("res://scripts/components/GrenadeProjectile.gd")
const ChapterUI = preload("res://scripts/ui/ChapterRunUI.gd")

var assertions := 0
var failures := 0
var shots: Array[Dictionary] = []
var roster: Array[Node] = []
var reads := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: AutoAttackTest " + message)

func _targets() -> Array[Node]:
	reads += 1
	return roster

func _enemy(host: Node, position: Vector2, player: Node2D) -> CharacterBody2D:
	var enemy := Foe.new()
	enemy.position = position
	enemy.setup(Foe.EnemyKind.SCRAPPER, 1, host, player)
	host.add_child(enemy)
	enemy.set_physics_process(false)
	return enemy

func _observe(shot: Node2D) -> void:
	shots.append({"muzzle":shot.global_position, "velocity":shot.velocity, "grenade":shot is Grenade})
	shot.free()

func _verify_hit(player: Node, target: CharacterBody2D, grenade: bool) -> void:
	player.fire_timer = 0.0
	shots.clear()
	player._update_primary_attack(1.0 / 60.0)
	check(shots.size() == 1 and player.primary_target == target, "no automatic shot or wrong nearest enemy")
	if shots.size() != 1: return
	var launch: Vector2 = shots[0].muzzle
	var speed: Vector2 = shots[0].velocity
	var inherited: Vector2 = player.velocity * (0.30 if grenade else 1.0)
	var expected_speed: float = player.projectile_speed * (0.48 if grenade else 1.0)
	check(shots[0].grenade == grenade and is_equal_approx((speed-inherited).length(), expected_speed), "projectile inheritance changed")
	check(launch.is_equal_approx(player.native_visual.get_muzzle_position()), "shot detached from hand muzzle")
	var closure := speed - target.velocity
	var duration := (target.global_position-launch).dot(closure) / closure.length_squared()
	check(duration > 0 and duration < 6.0, "invalid intercept time")
	check((launch+speed*duration).distance_to(target.global_position+target.velocity*duration)<0.01, "strafing shot would miss a moving target")
	check((player.weapon_aim_point-launch).normalized().dot((speed-inherited).normalized())>0.99999, "hand and launch direction disagree")

func _far_volley() -> void:
	var host := Node2D.new()
	root.add_child(host)
	var actor := PlayerActor.new()
	host.add_child(actor)
	actor.set_physics_process(false)
	actor.weapon_lines = 2
	actor.fired.connect(host.add_child)
	var small := _enemy(host, Vector2(510, 0), actor)
	var initial: float = small.health.current_health
	await physics_frame
	await process_frame
	actor._update_primary_attack(1.0/60.0)
	check(actor.primary_target == small and host.get_child_count()==4, "two-line volley was not emitted")
	for tick in 65:
		await physics_frame
		await process_frame
		if small.health.current_health < initial: break
	check(small.health.current_health < initial, "a small stationary enemy slipped through both automatic fire lanes at 510 px")
	host.free()
	await process_frame

func _run() -> void:
	check(InputMap.action_get_events("fire").is_empty(), "physical fire binding remains")
	var arena := Node2D.new()
	root.add_child(arena)
	var actor := PlayerActor.new()
	actor.position = Vector2(300, 240)
	arena.add_child(actor)
	actor.set_physics_process(false)
	actor.fired.connect(_observe)
	actor.primary_target_provider = _targets
	var ui := ChapterUI.new()
	arena.add_child(ui)
	ui.hide_flow()
	check(ui.find_children("*", "AimReticle", true, false).is_empty() and not ui.has_method("set_aim_reticle_visible"), "HUD still owns the combat cursor")
	var far := _enemy(arena, actor.position+Vector2(-220,0), actor)
	var near := _enemy(arena, actor.position+Vector2(120,0), actor)
	var ignored := _enemy(arena, actor.position+Vector2(40,0), actor)
	var foreign_view := SubViewport.new()
	foreign_view.world_2d = World2D.new()
	arena.add_child(foreign_view)
	var foreign := _enemy(foreign_view, actor.position+Vector2(16,0), actor)
	var prop := StaticBody2D.new()
	prop.position = actor.position + Vector2(14,0)
	prop.add_to_group("enemies")
	arena.add_child(prop)
	var boss := Boss.new()
	boss.position = actor.position+Vector2(94,0)
	boss.setup(1, arena, actor)
	arena.add_child(boss)
	boss.set_physics_process(false)
	boss.set_process(false)
	var cursor := InputEventMouseMotion.new()
	cursor.position = far.position
	root.push_input(cursor, true)
	Input.action_press("fire")
	for step in 120:
		actor._physics_process(1.0/60.0)
	check(reads == 120 and shots.is_empty() and actor.primary_target == null, "manual fire or global group bypassed empty roster")
	Input.action_release("fire")
	roster.assign([null, foreign, prop, far, boss, near])
	actor._physics_process(1.0/60.0)
	check(shots.size()==1 and actor.primary_target==near, "nearest acquisition, entrance immunity, or stored burst")
	if not shots.is_empty():
		check(shots[0].velocity.x>0 and cos(actor.gun_angle)>0.99, "cursor overrode automatic facing")
	near.position = actor.position + Vector2(220,0)
	actor._update_primary_attack(0.001)
	check(actor.primary_target==near and shots.size()==1, "equal distance jitter or cooldown reset")
	far.position = actor.position + Vector2(-100,0)
	actor._update_primary_attack(0.001)
	check(actor.primary_target==far and shots.size()==1, "closer enemy must replace old target without bypassing cooldown")
	boss.entrance_resolved = true
	actor._update_primary_attack(0.001)
	check(actor.primary_target==boss, "active Boss cannot be targeted")
	boss.health.current_health = 0
	far.health.set_invulnerable(2)
	actor._update_primary_attack(0.001)
	check(actor.primary_target==near, "dead or guarded target selected")
	far.health.invulnerable_time = 0
	far.queue_free()
	actor._update_primary_attack(0.001)
	check(actor.primary_target==near, "queued actor selected")
	roster.append(ignored)
	ignored.free()
	actor.velocity = Vector2(0, 215)
	near.velocity = Vector2(-38, 65)
	_verify_hit(actor, near, false)
	actor.weapon_lines = 3
	actor.fire_timer = 0.0
	shots.clear()
	actor._update_primary_attack(1.0/60.0)
	check(shots.size()==3, "volley size changed")
	if shots.size()==3:
		for line in 3:
			var spread := deg_to_rad(float(line-1)*7.5)
			var expected: Vector2 = (shots[1].velocity-actor.velocity).rotated(spread)+actor.velocity
			check(shots[line].muzzle==shots[1].muzzle and shots[line].velocity.distance_to(expected)<0.01, "invalid shared muzzle or angular spread")
	actor.weapon_lines = 1
	actor.activate_build_evolution("orbital_storm")
	_verify_hit(actor, near, true)
	shots.clear()
	actor.entrance_active = true
	actor._physics_process(0.5)
	actor.entrance_active = false
	actor.dash_active = true
	actor._update_primary_attack(0.5)
	actor.dash_active = false
	actor._activate_assassin_stealth()
	actor._physics_process(0.5)
	check(actor.is_stealthed() and shots.is_empty(), "entrance, dash or stealth fired the weapon")
	actor._update_stealth(0.8)
	actor._physics_process(1.0/60.0)
	check(not actor.is_stealthed() and shots.size()==1, "stealth did not resume with a single volley")
	actor.projectile_parent = arena
	actor.drone_count = 1
	actor._sync_drone_visuals()
	check(arena.find_children("*","DroneLockReticle",true,false).is_empty() and actor.drone_lasers.size()==1, "drone icon remains or beam removed")
	actor.drone_count = 0
	actor._sync_drone_visuals()
	shots.clear()
	roster.clear()
	actor._physics_process(0.1)
	check(actor.primary_target==null and not actor.weapon_aim_point.is_finite() and shots.is_empty(), "no-target state retained aim")
	roster.assign([near])
	actor.health.current_health = 0.0
	actor._physics_process(0.5)
	check(shots.is_empty() and not Input.is_action_pressed("fire"), "dead player fired")
	arena.free()
	await process_frame
	await _far_volley()
	if failures==0:
		print("TEST PASS: AutoAttackTest %d" % assertions)
	quit(int(failures>0))
