extends SceneTree
## Material and occlusion state on real actors. No captured pixels or balance claims.
const Factory = preload("res://scripts/campaign/RegionalEnemyFactory.gd")
const Catalog = preload("res://scripts/systems/ChapterCatalog.gd")
const Damage = preload("res://scripts/components/DamageTypes.gd")
const Grenade = preload("res://scripts/components/GrenadeProjectile.gd")
const BOSSES := [
	preload("res://scripts/actors/OverseerBoss.gd"),
	preload("res://scripts/actors/NurseryVineBoss.gd"),
	preload("res://scripts/actors/FoundryFurnaceBoss.gd"),
	preload("res://scripts/actors/SaltTideBoss.gd"),
	preload("res://scripts/actors/ArchiveArchivistBoss.gd"),
	preload("res://scripts/actors/EchoBellPriestBoss.gd"),
	preload("res://scripts/actors/RiftObserverBoss.gd"),
]
var checks := 0
var failures := 0
var host := Node2D.new()
var actors := Node2D.new()
var player := preload("res://scripts/actors/Player.gd").new()
var outline := preload("res://scripts/effects/PlayerOcclusionOutline.gd").new()

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("TEST FAIL: ChapterBurnFlashTest " + label)

func _blast(actor: Node2D, offset: float, multiplier: float) -> void:
	var shot := Grenade.new()
	shot.enemy_provider = func() -> Array: return [actor]
	host.add_child(shot)
	shot.position = actor.position + Vector2(offset, 0)
	var before: float = actor.health.current_health
	shot._explode()
	check(is_equal_approx(before - actor.health.current_health, shot.damage * multiplier), "Boss grenade amount changed")

func _probe(actor: Node, label: String, boss: bool) -> void:
	actors.add_child(actor)
	actor.set_physics_process(false)
	actor.position = Vector2(0, 24)
	var view: Node2D = actor.get_visual_node()
	var skin: ShaderMaterial = view.get_node("Facing/Skin").material
	if boss:
		actor.take_damage(1, Damage.PROJECTILE)
		check(is_zero_approx(skin.get_shader_parameter("flash_amount")), label + " flashed before entrance")
		actor.entrance_resolved = true
	var hp: float = actor.health.current_health
	actor.take_damage(1, Damage.PROJECTILE)
	check(is_equal_approx(skin.get_shader_parameter("flash_amount"), 0.35), label + " lost normal hit feedback")
	actor.apply_burn_stack(1, 0.04)
	check(is_zero_approx(skin.get_shader_parameter("flash_amount")), label + " retained a pre-ignition flash")
	actor.take_damage(1, Damage.PROJECTILE)
	check(is_zero_approx(skin.get_shader_parameter("flash_amount")), label + " flashed from a projectile during burn")
	actor._update_burn(0.02)
	check(actor.get_burn_stack_count() == 1 and is_zero_approx(skin.get_shader_parameter("flash_amount")), label + " flashed on burn tick")
	if label == "root_pursuer":
		outline._process(0)
		check(outline.visible and actor.modulate.a == 1 and actor.should_show_health_bar(), "burn hid outline, body or health")
	actor._update_burn(0.03)
	check(actor.get_burn_stack_count() == 0 and is_zero_approx(skin.get_shader_parameter("flash_amount")), label + " flashed on final burn tick")
	check(is_equal_approx(actor.health.current_health, hp - 2.024), label + " burn changed damage")
	actor.apply_burn_stack(1, 0.04, 0, Damage.SILENT_BURN)
	if boss:
		_blast(actor, 0.0, Grenade.BOSS_CORE_MULTIPLIER)
		check(is_zero_approx(skin.get_shader_parameter("flash_amount")), label + " flashed at blast center while burning")
	actor._update_burn(0.05)
	check(actor.get_burn_stack_count() == 0 and is_zero_approx(skin.get_shader_parameter("flash_amount")), label + " flashed on final drone tick")
	if boss:
		_blast(actor, Grenade.PROXIMITY_RADIUS + actor.body_radius + 4, 1.0)
	else:
		actor.take_damage(1, Damage.LASER)
	check(is_equal_approx(skin.get_shader_parameter("flash_amount"), 0.35), label + " failed to resume normal flash")
	actor.apply_burn_stack(1, 4.0)
	actor.take_damage(actor.health.current_health, Damage.BURN)
	check(actor.death_resolved and view.is_in_group("native_death_tail") and view.player.current_animation == "death", label + " lost death tail")
	check(is_zero_approx(skin.get_shader_parameter("flash_amount")), label + " corpse flashed")
	outline._process(0)
	check(not outline.visible, label + " corpse caused false occlusion")
	actor.free()
	view.free()

func _run() -> void:
	root.add_child(host)
	host.add_child(actors)
	host.add_child(player)
	player.set_physics_process(false)
	player.add_child(outline)
	outline.setup(player, actors, null)
	var roles := 0
	for number in range(1, Catalog.CHAPTER_COUNT + 1):
		for role in Catalog.get_chapter(number).enemy_roles:
			_probe(Factory.create_actor(number, role, 0, host, player), role, false)
			roles += 1
	check(roles == 12, "regional roles missing")
	for script in BOSSES:
		var actor: Node = script.new()
		actor.setup(5, host, player)
		_probe(actor, script.resource_path.get_file(), true)
	host.free()
	await process_frame
	if failures == 0:
		print("TEST PASS: ChapterBurnFlashTest %d" % checks)
	quit(1 if failures else 0)
