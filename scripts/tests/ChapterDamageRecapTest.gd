extends SceneTree
## Controlled attack fixtures retain the real Player, shield, health and death signals.
const Subject = preload("res://scripts/actors/Player.gd")
const Plate = preload("res://scripts/world/ReusableStepTrap.gd")
const Claw = preload("res://scripts/components/ScrapperAttack.gd")
const Vine = preload("res://scripts/components/VineGuardAttackDirector.gd")
const Furnace = preload("res://scripts/components/FurnaceForemanAttackDirector.gd")
const Tide = preload("res://scripts/components/TideShellAttackDirector.gd")
const Beam = preload("res://scripts/components/RiftObserverBeam.gd")
const Health = preload("res://scripts/components/HealthComponent.gd")

class LegacyTarget extends Node2D:
	var health = null
	var hits: Array[float] = []
	func take_damage(amount: float) -> void:
		hits.append(amount)

class Attacker extends CharacterBody2D:
	var body_radius := 14.0
	var contact_damage := 23.0
	var is_fragment := false
	var death_resolved := false
	var entrance_resolved := true
	var world_bounds := Rect2()
	var health: Node
	func _ready() -> void:
		health = Health.new()
		add_child(health)
	func get_claw_origins() -> Array[Vector2]:
		return [Vector2(55, 0)]

var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: ChapterDamageRecapTest " + label)

func _initialize() -> void:
	call_deferred("_run")

func _player() -> Node:
	var actor := Subject.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	actor.add_shield(20) # Match the first chapter's starting shield.
	return actor

func _expect(player: Node, source: StringName, caption: String, absorbed: float, loss: float) -> void:
	var hit: Dictionary = player.get_last_hit()
	check(hit == {"source": source, "absorbed": absorbed, "health_loss": loss}, "incorrect hit for " + String(source))
	var lines: PackedStringArray = player.get_last_hit_summary().split("\n")
	check(lines.size() == 2 and lines[0].begins_with("最后受击 · ") and lines[0].contains(caption) and
		lines[0].contains("护盾抵消 " + String.num(absorbed, 2)) and lines[0].contains("实际扣血 " + String.num(loss, 2)) and
		not lines[1].is_empty() and lines[0].length() <= 44 and lines[1].length() <= 44, "incomplete recap for " + String(source))

func _health_and_death() -> void:
	var player := _player()
	check(player.get_last_hit().is_empty() and player.get_last_hit_summary().is_empty(), "fresh player fabricated a hit")
	check(player.take_damage(12.5, &"pressure_plate"), "shield-only hit refused")
	_expect(player, &"pressure_plate", "压板", 12.5, 0.0)
	var original: Dictionary = player.get_last_hit()
	var copy: Dictionary = player.get_last_hit()
	copy.clear()
	check(not original.is_empty() and player.get_last_hit() == original, "caller mutated live recap")
	check(not player.take_damage(999, &"vine_lash") and player.get_last_hit() == original, "post-hit guard changed record")
	player.health._process(0.4)
	player.set_damage_immunity(&"fixture", true)
	check(not player.take_damage(30, &"projectile") and player.get_last_hit() == original, "immunity changed record")
	player.set_damage_immunity(&"fixture", false)
	check(not player.take_damage(0) and not player.take_damage(-25) and player.get_last_hit() == original, "nonpositive damage changed record")
	check(not player.take_damage(NAN) and not player.take_damage(INF) and player.get_last_hit() == original, "non-finite damage changed record")
	check(player.take_damage(14.75, &"projectile"), "split hit refused")
	_expect(player, &"projectile", "投射物", 7.5, 7.25)
	check(player.health.current_health == 92.75 and player.shield == 0, "damage arithmetic changed")
	player.health._process(0.4)
	var synchronous: Array = []
	player.died.connect(func() -> void: synchronous.append([player.get_last_hit(), player.get_last_hit_summary()]))
	check(player.take_damage(999, &"unknown_future_source"), "lethal hit refused")
	_expect(player, &"unknown_future_source", "其他伤害", 0.0, 92.75)
	check(synchronous == [[player.get_last_hit(), player.get_last_hit_summary()]], "recap unavailable during death notification")
	player.health._process(0.4)
	check(not player.take_damage(5) and synchronous.size() == 1 and player.get_last_hit() == synchronous[0][0], "post-death hit replaced recap")
	player.free()
	var full := _player()
	var during: Array = []
	full.shield_changed.connect(func(_now: float, _maximum: float) -> void: during.append(full.get_last_hit()))
	full.died.connect(func() -> void: during.append(full.get_last_hit()))
	check(full.take_damage(800, &"vine_lash"), "overkill through full shield failed")
	_expect(full, &"vine_lash", "藤鞭", 20, 100)
	check(during == [full.get_last_hit(), full.get_last_hit()], "shield and death signals did not receive the same lethal hit")
	full.free()

func _plate_and_legacy() -> void:
	var player := _player()
	var plate := Plate.new()
	root.add_child(plate)
	plate.target_player = player
	plate.set_active(true)
	plate._physics_process(0)
	check(plate.stage == plate.Stage.WARNING and player.get_last_hit().is_empty(), "warning counted as a hit")
	plate._physics_process(plate.WARNING_SECONDS)
	_expect(player, &"pressure_plate", "压板", 20, 0)
	check(player.health.current_health == 100 and player.shield == 0, "shield-only pressure incorrect")
	plate._physics_process(plate.COOLDOWN_SECONDS)
	plate._physics_process(0)
	player.position = Vector2(100, 0)
	player.health._process(1)
	plate._physics_process(plate.WARNING_SECONDS)
	_expect(player, &"pressure_plate", "压板", 20, 0)
	check(player.health.current_health == 100, "dodged plate did damage")
	var legacy := LegacyTarget.new()
	root.add_child(legacy)
	plate.target_player = legacy
	plate._physics_process(plate.COOLDOWN_SECONDS)
	plate._physics_process(0)
	plate._physics_process(plate.WARNING_SECONDS)
	check(legacy.hits == [20.0], "single-argument receiver missed or duplicated damage")
	legacy.free()
	plate.free()
	player.free()

func _contact() -> void:
	var actor := Attacker.new()
	root.add_child(actor)
	var player := _player()
	for row in [[Claw, &"enemy_contact", "近身"], [preload("res://scripts/components/CrabPincerAttack.gd"), &"crab_pincer", "蟹钳"],
			[preload("res://scripts/components/MotePulseAttack.gd"), &"mote_pulse", "孢群"],
			[preload("res://scripts/components/EchoRingAttack.gd"), &"echo_ring", "音波"],
			[preload("res://scripts/components/ShadeAmbushAttack.gd"), &"shade_ambush", "侧袭"]]:
		player.position = Vector2(30, 0)
		player.health._process(0.5)
		player.add_shield(20)
		var attack: RefCounted = row[0].new()
		check(attack.begin(actor, player, Claw.Move.CLAW), "contact windup failed")
		attack.advance(attack.get_warning_duration() + 0.06)
		attack._resolve_player_hit(actor, player)
		_expect(player, row[1], row[2], 20, 3)
	check(player.health.current_health == 85, "contact loss incorrect")
	for row in [[preload("res://scripts/components/SpaceCutAttack.gd"), &"space_cut", "切线"],
			[preload("res://scripts/components/EliteHybridAttack.gd"), &"elite_sweep", "横扫"]]:
		var attack: RefCounted = row[0].new()
		player.health._process(0.5)
		attack.stage = attack.Stage.ACTIVE
		attack._resolve_player_hit(actor, player)
		_expect(player, row[1], row[2], 0, 23)
	var charge := preload("res://scripts/components/CinderChargeAttack.gd").new()
	player.health._process(0.5)
	charge._resolve_player_hit(actor, player, Vector2.ZERO, Vector2(50, 0))
	_expect(player, &"cinder_charge", "冲锋", 0, 23)
	check(player.health.current_health == 16, "special attack damage changed")
	player.free()
	actor.free()

func _projectiles() -> void:
	for row in [[preload("res://scripts/components/Projectile.gd"), &"projectile", "投射物"],
			[preload("res://scripts/components/VineSeedProjectile.gd"), &"vine_seed", "种雨"],
			[preload("res://scripts/components/TideSaltProjectile.gd"), &"tide_salt", "盐喷"],
			[preload("res://scripts/components/ArchivePageProjectile.gd"), &"archive_page", "页刃"],
			[preload("res://scripts/components/BellPriestCrownProjectile.gd"), &"bell_priest_crown", "冠钟"],
			[preload("res://scripts/components/RiftShardProjectile.gd"), &"rift_shard", "碎片"]]:
		var player := _player()
		var shot: Node = row[0].new()
		shot.target_group = &"player"
		root.add_child(shot)
		if row[1] == &"bell_priest_crown":
			shot.set_target(player)
		var damage: float = shot.damage
		shot._try_hit(player)
		_expect(player, row[1], row[2], minf(damage, 20), maxf(0, damage - 20))
		shot.free()
		player.free()
	var player := _player()
	var lob := preload("res://scripts/components/LobbedProjectile.gd").new()
	root.add_child(lob)
	lob.configure(Vector2(200, 0), player.position, player)
	lob.damage = 48
	lob._physics_process(lob.flight_duration)
	_expect(player, &"lobbed", "抛射", 20, 28)
	lob.free()
	player.free()

func _boss_attacks() -> void:
	var actor := Attacker.new()
	root.add_child(actor)
	for row in [[Vine, &"lash", &"vine_lash", "藤鞭", 54], [Vine, &"roots", &"vine_roots", "根刺", 60],
			[Furnace, &"ram", &"furnace_ram", "冲撞", 54], [Furnace, &"jet", &"furnace_jet", "扇喷", 48],
			[Furnace, &"vents", &"furnace_vents", "热喷口", 42], [Tide, &"pincer", &"tide_pincer", "侧钳", 48],
			[Tide, &"ripple", &"tide_ripple", "环潮", 42]]:
		var attack: Node = row[0].new()
		var player := _player()
		actor.position = Vector2.ZERO
		player.position = Vector2(50, 0)
		attack.target_player = player
		attack.boss = actor
		attack.action = row[1]
		if row[0] == Vine:
			attack.root_centers.append(player.position)
			attack._resolve_hit()
		elif row[0] == Furnace:
			if attack.action == &"ram":
				attack._advance_ram(0.10)
			else:
				attack.vent_centers.append(player.position)
				attack._resolve_area_hit()
		else:
			if attack.action == &"ripple":
				player.position = Vector2(124, 0)
			attack.previous_target = player.position
			attack.previous_claws.append(Vector2(45, 0))
			attack._resolve_active(0, 0.10)
		_expect(player, row[2], row[3], 20, row[4] - 20)
		check(player.health.current_health == 120 - row[4], "incorrect Boss damage for " + String(row[2]))
		attack.free()
		player.free()
	var player := _player()
	player.position = Vector2(60, 0)
	var beam := Beam.new()
	check(beam.arm(actor, player, Vector2.ZERO, Vector2.RIGHT), "observer beam did not arm")
	beam.resolve_hit(player.position, player.position)
	_expect(player, &"rift_observer_beam", "窄束", 20, 16)
	player.free()
	actor.free()

func _run() -> void:
	var actor := _player()
	check(actor.has_method("get_last_hit") and actor.has_method("get_last_hit_summary"), "missing Player damage recap")
	actor.free()
	if failures == 0:
		_health_and_death()
		_plate_and_legacy()
		_contact()
		_projectiles()
		_boss_attacks()
	if failures == 0:
		print("TEST PASS: ChapterDamageRecapTest %d" % checks)
	quit(1 if failures else 0)
