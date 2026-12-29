extends SceneTree
## Sample the same warning, release, recovery and cancellation poses used
## by each regional controller. Damage/hit-box behavior has separate tests.
const Factory := preload("res://scripts/campaign/RegionalEnemyFactory.gd")
const Catalog := preload("res://scripts/systems/ChapterCatalog.gd")
const DIRECT_SHOTS := ["spore_spitter", "spark_gunner", "salt_needle", "capsule_planter"]

var checks := 0
var errors := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error("TEST FAIL: B1EnemyMotionTest " + label)

func _initialize() -> void:
	call_deferred("_run")

func _pose(actor: Node, role: String, step: int) -> void:
	var charge = actor.charge_attack
	var attack = actor.basic_attack
	if role == "slag_charger":
		charge.stage = [charge.Stage.IDLE, charge.Stage.WARNING, charge.Stage.ACTIVE, charge.Stage.RECOVERY, charge.Stage.IDLE][step]
		charge.elapsed = [0.0, 0.35, 0.03, 0.15, 0.0][step]
	elif role in DIRECT_SHOTS:
		actor.ranged_target_position = actor.target_player.global_position
		if role == "capsule_planter":
			actor.planned_plant_position = actor.global_position + Vector2.RIGHT * 56
		actor.ranged_is_winding_up = step == 1
		actor.ranged_windup_remaining = 0.05
		if step == 2:
			actor.native_motion.notify_shot()
	else:
		attack.stage = [attack.Stage.IDLE, attack.Stage.WARNING, attack.Stage.ACTIVE, attack.Stage.RECOVERY, attack.Stage.IDLE][step]
		var release: float = attack.get_warning_duration()
		var end: float = release + attack.get_active_duration()
		attack.elapsed = [0.0, release - 0.04, release + 0.02, end + 0.08, 0.0][step]
		if role == "rift_elite":
			attack.mode = attack.Mode.SHARDS
	actor._update_static_motion([0.0, 0.02, 0.015, 0.185, 0.40][step])

func _run() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var target := Node2D.new()
	world.add_child(target)
	target.position = Vector2(600, 280)
	var roster := {}
	for chapter in range(1, Catalog.CHAPTER_COUNT + 1):
		for role in Catalog.get_chapter(chapter).enemy_roles:
			var actor := Factory.create_actor(chapter, role, 0, world, target)
			actor.position = Vector2(360, 280)
			world.add_child(actor)
			actor.set_physics_process(false)
			var skin: Node2D = actor.pixel_skin
			var view: Node2D = actor.get_visual_node()
			roster[skin.texture] = role
			check(skin.is_visible_in_tree() and skin.use_parent_material and skin.get_parent() == view.get_node("Facing/Skin"), role + " lost feedback layer")
			check(skin.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, role + " smoothed pixel art")
			var initial := actor.transform
			var release: int
			for step in 5:
				_pose(actor, role, step)
				check(skin.clip == String(view.player.assigned_animation), role + " diverged from native clip")
				if step == 1:
					check(skin.clip.ends_with("warning") and skin.frame >= 5, role + " warning not visible before release")
				if step == 2:
					release = skin.frame
					check((skin.clip.ends_with("attack") or skin.clip == "charge") and release <= 2, role + " missing release pose")
				if step == 3:
					check(skin.clip.ends_with("recovery") or skin.frame > release, role + " strike froze on release")
				if step == 4:
					check(skin.clip == "idle", role + " stale release")
			check(actor.transform == initial and world.get_child_count() == 2, role + " visual sampling moved actor or spawned a projectile")
			actor.free()
	check(roster.size() == 12, "each region needs two distinct silhouettes")
	world.free()
	await process_frame
	if not errors:
		print("TEST PASS: B1EnemyMotionTest %d" % checks)
	quit(1 if errors else 0)
