extends CharacterBody2D
class_name Enemy

signal died(enemy: Node, coin_value: int, source: StringName)
signal hit(source: StringName)
signal reinforcements_requested(enemy: Node, count: int)
signal damage_resolved(
	enemy: Node,
	source: StringName,
	amount: float,
	world_position: Vector2,
	direction: Vector2,
	killed: bool
)

const ProjectileScript = preload("res://scripts/components/Projectile.gd")
const HostilePalette = preload("res://scripts/effects/HostileEffectPalette.gd")
const CombatView = preload("res://scripts/systems/CombatView.gd")
const LobbedProjectileScript = preload("res://scripts/components/LobbedProjectile.gd")
const HealthComponentScript = preload("res://scripts/components/HealthComponent.gd")
const DamageTypes = preload("res://scripts/components/DamageTypes.gd")
const DamageRecap = preload("res://scripts/components/PlayerDamageRecap.gd")
const BurnStatusScript = preload("res://scripts/components/BurnStatus.gd")
const EnemyFlockScript = preload("res://scripts/components/EnemyFlock.gd")
const ScrapperAttackScript = preload("res://scripts/components/ScrapperAttack.gd")
const CinderChargeScript = preload("res://scripts/components/CinderChargeAttack.gd")
const PixelSkin := preload("res://scripts/effects/B1EnemySkin.gd")
const HitFeedbackScript = preload("res://scripts/effects/EnemyHitFeedback.gd")
const AttackDrawing = preload("res://scripts/effects/HostileAttackDrawing.gd")
const WorldStatusScript = preload("res://scripts/effects/EnemyWorldStatus.gd")
const NATIVE_SCRAPPER := preload("res://scenes/actors/native/rootling_paper_v3.tscn")
const NATIVE_SPITTER := preload("res://scenes/actors/native/sporeling_paper_v1.tscn")
const NATIVE_DASHER := preload("res://scenes/actors/native/cinder_runner_paper_v2.tscn")
const NATIVE_MARKSMAN := preload("res://scenes/actors/native/salt_needler_paper_v1.tscn")
const NATIVE_LOBBER := preload("res://scenes/actors/native/folio_lobber_paper_v1.tscn")
const NATIVE_BRUISER := preload("res://scenes/actors/native/stone_carrier_paper_v2.tscn")
const NATIVE_OVERSEER := preload("res://scenes/actors/native/root_commander_paper_v2.tscn")
const NativeRootMotion := preload("res://scripts/components/NativeRootCommanderMotion.gd")
const NativeStoneMotion := preload("res://scripts/components/NativeStoneCarrierMotion.gd")
const NativeFolioMotion := preload("res://scripts/components/NativeFolioMotion.gd")
const NativeNeedlerMotion := preload("res://scripts/components/NativeNeedlerMotion.gd")
const NativeCinderMotion := preload("res://scripts/components/NativeCinderRunnerMotion.gd")
const NativeSporeMotion := preload("res://scripts/components/NativeSporelingMotion.gd")
const NativeMotion = preload("res://scripts/components/NativeScrapperMotion.gd")
const ENEMY_HIT_FLASH_SHADER := preload("res://assets/art/shaders/dasher_hit_flash.gdshader")
const HIT_FLASH_AMOUNT := 0.35 # Preserve faction color and detail during sustained hits.

const DASHER_RUNTIME_SCALE := Vector2(0.5, 0.5)
const BRUISER_RUNTIME_SCALE := Vector2(0.66, 0.66)
const SPITTER_RUNTIME_SCALE := Vector2(0.45, 0.45)
const MARKSMAN_RUNTIME_SCALE := Vector2(0.55, 0.55)
const LOBBER_RUNTIME_SCALE := Vector2(0.60, 0.60)
const OVERSEER_RUNTIME_SCALE := Vector2(1.0, 1.0)
const RANGED_SAFE_MARGIN := 48.0
const RANGED_MIN_DISTANCE_FLOOR := 160.0
const RANGED_MIN_VIEW_FRACTION := 0.38
const RANGED_MAX_VIEW_FRACTION := 0.48
const ENEMY_PROJECTILE_BASE_SPEED := 260.0
const MARKSMAN_PROJECTILE_SPEED_MULTIPLIER := 3.5
const AttackTiming = preload("res://scripts/components/EnemyAttackTiming.gd")
const MARKSMAN_TELEGRAPH_SECONDS := AttackTiming.RANGED_WARNING
const MARKSMAN_TELEGRAPH_LENGTH := 1400.0
const BASE_MOVE_SPEED_MULTIPLIER := 1.10
const MELEE_ENEMY_SPEED := 235.0 * 0.90
const DASHER_ENEMY_SPEED := 235.0 * 1.10
const RANGED_ENEMY_SPEED := 235.0 * 0.60
const HIDDEN_DISPERSAL_SPEED_SCALE := 0.72
const MELEE_SEPARATION_PADDING := 48.0
const MELEE_SEPARATION_WEIGHT := 3.00
const MELEE_SURROUND_DISTANCE := 560.0
const MELEE_SURROUND_MAX_BLEND := 1.20
const GOLDEN_ANGLE := 2.399963229728653

enum EnemyKind { SCRAPPER, DASHER, SPITTER, BRUISER, MARKSMAN, LOBBER, OVERSEER }
enum FeedbackWeight { LIGHT, MEDIUM, HEAVY }

static var next_formation_slot_index := 0

var kind: EnemyKind = EnemyKind.SCRAPPER
var feedback_weight: int = FeedbackWeight.MEDIUM
var speed: float = 90.0
var contact_damage: float = 24.0
var coin_value: int = 1
var shield_drop_value: float = 0.0
var shoot_cooldown: float = 0.0
var health: Node
var projectile_parent: Node
var flash_timer: float = 0.0
var body_radius: float = 14.0
var attack_range: float = 32.0
var attack_windup: float = 0.45
var attack_recovery: float = 0.20
var melee_cycle_duration := 1.02
var attack_timer: float = 0.0
var attack_cooldown: float = 0.0
var attack_has_hit: bool = false
var is_attacking: bool = false
var ranged_keep_min: float = 320.0
var ranged_keep_max: float = 520.0
var attack_anchor_position: Vector2 = Vector2.ZERO
var attack_visual_direction := Vector2.RIGHT
var world_bounds: Rect2 = Rect2()
var death_resolved: bool = false
var target_player: Node2D
var ranged_is_winding_up := false
var ranged_windup_duration := 0.5
var ranged_windup_remaining := 0.0
var ranged_target_position := Vector2.ZERO
var boss_reinforcement_mask := 0
var overseer_burst_recovery_remaining := 0.0
var spawn_impulse_velocity := Vector2.ZERO
var spawn_impulse_remaining := 0.0
var burn_status: RefCounted = BurnStatusScript.new()
var hidden_dispersion_direction := Vector2.ZERO
var hidden_dispersion_timer := 0.0
var neighbor_provider: Callable
var flock: RefCounted = EnemyFlockScript.new()
var arena_navigation: Node
var static_visual: Sprite2D
var pixel_skin: PixelSkin
var native_visual: Node2D
var native_motion: RefCounted
var static_flash_material: ShaderMaterial
var static_visual_half_height := 0.0
var static_visual_base_scale := Vector2.ONE
var static_motion_elapsed := 0.0
var formation_slot_index := -1
var ground_warning: Node2D
var world_status: Node2D
var basic_attack: RefCounted = ScrapperAttackScript.new()
var charge_attack: RefCounted = CinderChargeScript.new()
var hit_feedback: Node2D

func setup(enemy_kind: EnemyKind, wave_index: int, projectiles: Node, target: Node2D = null) -> void:
	if formation_slot_index < 0:
		formation_slot_index = next_formation_slot_index
		next_formation_slot_index = posmod(next_formation_slot_index + 1, 64)
	kind = enemy_kind
	basic_attack.cooldown = 1.6 + posmod(formation_slot_index, 8) * 0.17
	charge_attack.cooldown = 1.2 + posmod(formation_slot_index, 8) * 0.12
	projectile_parent = projectiles
	target_player = target
	var scale_factor := 1.0 + float(wave_index) * 0.13
	match kind:
		EnemyKind.SCRAPPER:
			feedback_weight = FeedbackWeight.MEDIUM
			speed = 80.0 + wave_index * 3.0
			contact_damage = 24.0
			coin_value = 1
			_add_health(36.0 * scale_factor)
		EnemyKind.DASHER:
			feedback_weight = FeedbackWeight.LIGHT
			speed = 145.0 + wave_index * 4.0
			contact_damage = 18.0
			coin_value = 2
			_add_health(22.0 * scale_factor)
		EnemyKind.SPITTER:
			ranged_windup_duration = AttackTiming.RANGED_WARNING
			feedback_weight = FeedbackWeight.LIGHT
			speed = 58.0 + wave_index * 2.0
			contact_damage = 15.0
			coin_value = 3
			shoot_cooldown = randf_range(1.0, 2.0)
			_add_health(28.0 * scale_factor)
		EnemyKind.BRUISER:
			feedback_weight = FeedbackWeight.HEAVY
			speed = 54.0 + wave_index * 1.5
			contact_damage = 54.0
			coin_value = 8
			shield_drop_value = 17.0 + wave_index * 1.5
			body_radius = 24.0
			attack_range = 46.0
			attack_windup = 0.5
			attack_recovery = 0.75
			melee_cycle_duration = 1.40
			_add_health(300.0 * scale_factor)
		EnemyKind.MARKSMAN:
			feedback_weight = FeedbackWeight.LIGHT
			speed = 62.0 + wave_index * 1.5
			contact_damage = 15.0
			coin_value = 5
			shoot_cooldown = randf_range(0.8, 1.4)
			ranged_windup_duration = MARKSMAN_TELEGRAPH_SECONDS
			ranged_keep_min = 260.0
			ranged_keep_max = 500.0
			_add_health(44.0 * scale_factor)
		EnemyKind.LOBBER:
			feedback_weight = FeedbackWeight.MEDIUM
			speed = 48.0 + wave_index * 1.2
			contact_damage = 24.0
			coin_value = 7
			shoot_cooldown = randf_range(1.0, 1.8)
			ranged_windup_duration = AttackTiming.RANGED_WARNING
			ranged_keep_min = 230.0
			ranged_keep_max = 460.0
			body_radius = 17.0
			_add_health(72.0 * scale_factor)
		EnemyKind.OVERSEER:
			attack_windup = 0.32
			attack_recovery = 0.55
			feedback_weight = FeedbackWeight.HEAVY
			speed = 42.0
			contact_damage = 72.0
			coin_value = 60
			body_radius = 40.0
			attack_range = 64.0
			shoot_cooldown = 2.4
			ranged_windup_duration = 0.9
			_add_health(1800.0 * scale_factor)
	if kind in [EnemyKind.BRUISER, EnemyKind.OVERSEER]:
		speed *= BASE_MOVE_SPEED_MULTIPLIER
	elif kind == EnemyKind.DASHER:
		speed = DASHER_ENEMY_SPEED
	elif is_ranged_kind():
		speed = RANGED_ENEMY_SPEED
	else:
		speed = MELEE_ENEMY_SPEED

func _ready() -> void:
	add_to_group("enemies")
	hit_feedback = HitFeedbackScript.new()
	hit_feedback.name = "HitFeedback"
	add_child(hit_feedback)
	ground_warning = Node2D.new()
	ground_warning.name = "GroundWarning"
	ground_warning.z_as_relative = false
	ground_warning.z_index = -1
	ground_warning.draw.connect(_draw_ground_warning)
	add_child(ground_warning)
	match kind:
		EnemyKind.SCRAPPER:
			_create_native_visual()
		EnemyKind.DASHER:
			_create_native_visual(NATIVE_DASHER)
		EnemyKind.SPITTER:
			_create_native_visual(NATIVE_SPITTER)
		EnemyKind.BRUISER:
			_create_native_visual(NATIVE_BRUISER)
		EnemyKind.MARKSMAN:
			_create_native_visual(NATIVE_MARKSMAN)
		EnemyKind.LOBBER:
			_create_native_visual(NATIVE_LOBBER)
		EnemyKind.OVERSEER:
			_create_native_visual(NATIVE_OVERSEER)
	pixel_skin = PixelSkin.new()
	pixel_skin.bind(native_visual)
	pixel_skin.sample(self)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = body_radius
	shape.shape = circle
	add_child(shape)
	world_status = WorldStatusScript.new()
	add_child(world_status)

func _physics_process(delta: float) -> void:
	_update_burn(delta)
	if death_resolved:
		basic_attack.cancel()
		charge_attack.cancel()
		return
	if flash_timer > 0.0:
		flash_timer = maxf(0.0, flash_timer - delta)
		_queue_visual_redraw()
	_update_hit_flash()
	if spawn_impulse_remaining > 0.0:
		_cancel_stone_slam()
		_cancel_root_commander_actions()
		_cancel_native_ranged_windup()
		if charge_attack.is_active():
			charge_attack.cancel()
			_queue_visual_redraw()
		if basic_attack.is_active():
			basic_attack.cancel()
			_queue_visual_redraw()
		velocity = spawn_impulse_velocity
		move_and_slide()
		_clamp_to_world_bounds()
		_update_static_motion(delta)
		spawn_impulse_remaining = maxf(0.0, spawn_impulse_remaining - delta)
		if is_zero_approx(spawn_impulse_remaining):
			spawn_impulse_velocity = Vector2.ZERO
		return
	var player := get_target_player()
	if player == null:
		_cancel_stone_slam()
		_cancel_root_commander_actions()
		_cancel_native_ranged_windup()
		if charge_attack.is_active():
			charge_attack.cancel()
			_queue_visual_redraw()
		if basic_attack.is_active():
			basic_attack.cancel()
			_queue_visual_redraw()
		if is_target_hidden():
			_update_hidden_target_dispersion(delta)
		else:
			velocity = Vector2.ZERO
		_update_static_motion(delta)
		return
	hidden_dispersion_timer = 0.0
	var to_player: Vector2 = player.global_position - global_position
	var desired: Vector2 = to_player.normalized()
	var facing_target := player.global_position
	if kind in [EnemyKind.BRUISER,EnemyKind.OVERSEER] and is_attacking:
		facing_target = global_position + attack_visual_direction * 100.0
	elif kind == EnemyKind.OVERSEER and ranged_is_winding_up:
		facing_target = ranged_target_position
	if kind == EnemyKind.SCRAPPER and basic_attack.stage in [basic_attack.Stage.WARNING, basic_attack.Stage.ACTIVE]:
		facing_target = global_position + basic_attack.direction * 100.0
	if kind == EnemyKind.DASHER and charge_attack.is_active():
		facing_target = global_position + charge_attack.direction * 100.0
	_update_enemy_facing(facing_target)
	if kind == EnemyKind.OVERSEER:
		_update_overseer(delta, player, to_player.length())
		if is_attacking or ranged_is_winding_up or overseer_burst_recovery_remaining>0:
			desired = Vector2.ZERO
	elif is_ranged_kind():
		desired = _get_ranged_desired_velocity(to_player, get_camera_safe_rect())
	else:
		if kind == EnemyKind.DASHER and not is_attacking and charge_attack.tick(self, player, delta):
			attack_cooldown = maxf(attack_cooldown,0.4)
			_update_enemy_facing(global_position + charge_attack.direction * 100.0)
			_update_static_motion(delta)
			_queue_visual_redraw()
			return
		if kind == EnemyKind.SCRAPPER and not is_attacking:
			basic_attack.consider(self, player, delta)
			if basic_attack.is_active():
				basic_attack.advance(delta)
				velocity = basic_attack.get_velocity()
				if basic_attack.stage == basic_attack.Stage.RECOVERY or not basic_attack.is_active():
					var pursuit := _apply_arena_navigation(_get_melee_desired_velocity(to_player), player.global_position)
					velocity = _resolve_flock_velocity(pursuit, to_player, delta)
				if not basic_attack.is_active():
					attack_cooldown = maxf(attack_cooldown, basic_attack.get_released_delay())
				move_and_slide()
				_clamp_to_world_bounds()
				basic_attack.resolve_hit(self, player)
				if get_slide_collision_count() > 0:
					basic_attack.finish_motion()
				_update_static_motion(delta)
				_queue_visual_redraw()
				return
		_update_melee_attack(delta, player, to_player.length())
		if is_attacking:
			velocity = Vector2.ZERO
			global_position = attack_anchor_position
			_update_static_motion(delta)
			_queue_visual_redraw()
			return
		desired = _get_melee_desired_velocity(to_player)
	desired = _apply_arena_navigation(desired, player.global_position)
	if _uses_flocking():
		velocity = _resolve_flock_velocity(desired, to_player, delta)
	else:
		velocity = desired * get_effective_move_speed()
	move_and_slide()
	_clamp_to_world_bounds()
	match kind:
		EnemyKind.SPITTER:
			_update_spitter(delta, player)
		EnemyKind.MARKSMAN:
			_update_marksman(delta, player)
		EnemyKind.LOBBER:
			_update_lobber(delta, player)
	_update_static_motion(delta)

func apply_spawn_impulse(initial_velocity: Vector2, duration: float, elapsed: float = 0.0) -> void:
	var simulated_elapsed := clampf(elapsed, 0.0, maxf(0.0, duration))
	global_position += initial_velocity * simulated_elapsed
	spawn_impulse_velocity = initial_velocity
	spawn_impulse_remaining = maxf(0.0, duration - simulated_elapsed)
	velocity = initial_velocity if spawn_impulse_remaining > 0.0 else Vector2.ZERO

func get_target_player() -> Node2D:
	var target := target_player if is_instance_valid(target_player) else get_tree().get_first_node_in_group("player") as Node2D
	if target != null and target.has_method("is_stealthed") and bool(target.call("is_stealthed")):
		return null
	return target

func _cancel_native_ranged_windup() -> void:
	if kind in [EnemyKind.MARKSMAN, EnemyKind.LOBBER] and ranged_is_winding_up:
		ranged_is_winding_up = false
		shoot_cooldown = maxf(shoot_cooldown,1.7 if kind==EnemyKind.MARKSMAN else 2.2)
		_queue_visual_redraw()

func _cancel_stone_slam() -> void:
	if kind!=EnemyKind.BRUISER or not is_attacking:
		return
	is_attacking = false
	attack_has_hit = false
	attack_timer = 0
	attack_cooldown = maxf(attack_cooldown,0.4)
	_queue_visual_redraw()

func _cancel_root_commander_actions() -> void:
	if kind!=EnemyKind.OVERSEER:
		return
	if ranged_is_winding_up:
		shoot_cooldown = maxf(shoot_cooldown,1.2)
	if is_attacking:
		attack_cooldown = maxf(attack_cooldown,0.4)
	is_attacking = false
	attack_has_hit = false
	attack_timer = 0
	ranged_is_winding_up = false
	ranged_windup_remaining = 0
	overseer_burst_recovery_remaining = 0
	if native_motion!=null:
		native_motion.cancel_actions()
	_queue_visual_redraw()

func is_target_hidden() -> bool:
	return is_instance_valid(target_player) and target_player.has_method("is_stealthed") and bool(target_player.call("is_stealthed"))

func _update_hidden_target_dispersion(delta: float) -> void:
	hidden_dispersion_timer -= delta
	if hidden_dispersion_timer <= 0.0 or hidden_dispersion_direction == Vector2.ZERO:
		hidden_dispersion_direction = Vector2.RIGHT.rotated(randf() * TAU)
		hidden_dispersion_timer = randf_range(0.7, 1.35)
	hidden_dispersion_direction = _apply_local_avoidance(hidden_dispersion_direction)
	velocity = hidden_dispersion_direction * get_effective_move_speed() * HIDDEN_DISPERSAL_SPEED_SCALE
	move_and_slide()
	_clamp_to_world_bounds()

func get_effective_move_speed() -> float:
	return speed * (1.0 - burn_status.get_slow_fraction())

func set_neighbor_provider(provider: Callable) -> void:
	neighbor_provider = provider

func set_arena_navigation(navigation: Node) -> void:
	arena_navigation = navigation

func _apply_arena_navigation(desired: Vector2, player_position: Vector2) -> Vector2:
	if desired == Vector2.ZERO or arena_navigation == null or not arena_navigation.has_method("get_navigation_direction"):
		return desired
	if is_ranged_kind():
		return _apply_local_avoidance(desired)
	var navigation_target := player_position
	var navigation_direction: Vector2 = arena_navigation.get_navigation_direction(global_position, navigation_target, body_radius)
	if navigation_direction == Vector2.ZERO:
		return desired
	return (navigation_direction * 0.86 + desired * 0.14).normalized()

func _apply_local_avoidance(desired: Vector2) -> Vector2:
	if desired == Vector2.ZERO or arena_navigation == null or not arena_navigation.has_method("get_avoidance_direction"):
		return desired
	var avoidance_direction: Vector2 = arena_navigation.get_avoidance_direction(global_position, desired, body_radius)
	return avoidance_direction if avoidance_direction != Vector2.ZERO else desired

func _get_melee_desired_velocity(to_player: Vector2) -> Vector2:
	var distance := to_player.length()
	if distance <= 0.001:
		return _get_melee_separation_direction()
	var pursuit := to_player / distance
	var slot_angle := fposmod(float(formation_slot_index) * GOLDEN_ANGLE, TAU)
	var current_radial := -pursuit
	var slot_angle_error := wrapf(slot_angle - current_radial.angle(), -PI, PI)
	var orbit_direction := current_radial.orthogonal() * signf(slot_angle_error)
	var surround_progress := 1.0 - clampf(
		(distance - attack_range) / maxf(1.0, MELEE_SURROUND_DISTANCE - attack_range),
		0.0,
		1.0
	)
	var angular_urgency := clampf(absf(slot_angle_error) / (PI * 0.5), 0.0, 1.0)
	var formation_direction := (
		pursuit
		+ orbit_direction * angular_urgency * surround_progress * MELEE_SURROUND_MAX_BLEND
	).normalized()
	if _uses_flocking():
		return formation_direction # Local separation is applied after map navigation.
	var separation := _get_melee_separation_direction()
	return (formation_direction + separation * MELEE_SEPARATION_WEIGHT).normalized()

func _uses_flocking() -> bool:
	return body_radius < 24.0 and kind != EnemyKind.OVERSEER

func _resolve_flock_velocity(desired: Vector2, to_player: Vector2, delta: float) -> Vector2:
	var flock_velocity: Vector2 = flock.steer(self, desired, _get_neighbor_candidates(), get_effective_move_speed(), body_radius, delta)
	var radial_intent := Vector2.ZERO
	var safe_rect := get_camera_safe_rect() if is_ranged_kind() else Rect2()
	if is_ranged_kind():
		if safe_rect.has_point(global_position):
			if to_player.length() < get_dynamic_ranged_min_distance(safe_rect):
				radial_intent = -to_player.normalized()
			elif to_player.length() > get_dynamic_ranged_max_distance(safe_rect):
				radial_intent = to_player.normalized()
	# The flock cannot reverse the ranged role's retreat/approach policy.
	if radial_intent != Vector2.ZERO and flock_velocity.dot(radial_intent) < 0.0:
		flock_velocity = flock_velocity.slide(radial_intent)
		if flock_velocity.length_squared() < 0.001:
			var side := 1.0 if formation_slot_index % 2 == 0 else -1.0
			flock_velocity = radial_intent.orthogonal() * side * get_effective_move_speed() * 0.28
	# Terrain avoidance follows social steering without erasing its pace.
	var resolved := _apply_local_avoidance(flock_velocity.normalized()).normalized() * flock_velocity.length()
	if radial_intent != Vector2.ZERO and resolved.dot(radial_intent) < 0.0:
		resolved = resolved.slide(radial_intent)
	if is_ranged_kind():
		# Reapply the existing camera guard after social/terrain steering. Camera
		# return has priority over range retreat at an edge, just as before flocking.
		if resolved.length_squared() < 0.001 and not safe_rect.has_point(global_position):
			resolved = _get_ranged_desired_velocity(to_player, safe_rect) * get_effective_move_speed()
		resolved = constrain_ranged_direction(resolved, safe_rect)
	return resolved

func _get_melee_separation_direction() -> Vector2:
	var separation := Vector2.ZERO
	for candidate in _get_neighbor_candidates():
		var other := candidate as Node2D
		if other == null or other == self or not is_instance_valid(other):
			continue
		var other_radius_value: Variant = other.get("body_radius")
		if other_radius_value == null:
			continue
		var desired_gap := body_radius + float(other_radius_value) + MELEE_SEPARATION_PADDING
		var offset := global_position - other.global_position
		var distance := offset.length()
		if distance >= desired_gap:
			continue
		if distance <= 0.001:
			offset = Vector2.RIGHT if get_instance_id() < other.get_instance_id() else Vector2.LEFT
			distance = 0.0
		separation += offset.normalized() * (1.0 - distance / desired_gap)
	return separation.limit_length(1.0)

func _get_neighbor_candidates() -> Array[Node]:
	if neighbor_provider.is_valid():
		var provided: Variant = neighbor_provider.call()
		if provided is Array:
			var neighbors: Array[Node] = []
			neighbors.assign(provided)
			return neighbors
	return get_tree().get_nodes_in_group("enemies")

func apply_burn_stack(
	base_attack: float,
	duration: float,
	slow_fraction: float = 0.0,
	damage_source: StringName = DamageTypes.BURN
) -> bool:
	var added: bool = burn_status.apply_stack(base_attack, duration, slow_fraction, damage_source)
	if flash_timer > 0.0 and get_burn_stack_count() > 0:
		flash_timer = 0.0
		_update_hit_flash()
		_queue_visual_redraw()
	return added

func get_burn_stack_count() -> int:
	return burn_status.get_stack_count()

func _update_burn(delta: float) -> void:
	var damage_by_source: Dictionary = burn_status.advance_by_source(delta)
	for damage_source in damage_by_source:
		var burn_damage := float(damage_by_source[damage_source])
		if burn_damage > 0.0:
			take_damage(burn_damage, damage_source)

func is_ranged_kind() -> bool:
	return kind in [EnemyKind.SPITTER, EnemyKind.MARKSMAN, EnemyKind.LOBBER]

func get_camera_safe_rect() -> Rect2:
	var safe_rect := CombatView.visible_rect(get_viewport(), global_position).grow(-RANGED_SAFE_MARGIN)
	if world_bounds.size != Vector2.ZERO:
		safe_rect = safe_rect.intersection(world_bounds.grow(-body_radius))
	return safe_rect

func get_dynamic_ranged_min_distance(safe_rect: Rect2) -> float:
	return calculate_dynamic_ranged_min_distance(safe_rect, ranged_keep_min)

func get_dynamic_ranged_max_distance(safe_rect: Rect2) -> float:
	var minimum := get_dynamic_ranged_min_distance(safe_rect)
	var visible_span := minf(safe_rect.size.x, safe_rect.size.y)
	return minf(ranged_keep_max, maxf(minimum + 80.0, visible_span * RANGED_MAX_VIEW_FRACTION))

static func calculate_dynamic_ranged_min_distance(safe_rect: Rect2, configured_maximum: float = 320.0) -> float:
	var visible_span := minf(safe_rect.size.x, safe_rect.size.y)
	return minf(configured_maximum, maxf(RANGED_MIN_DISTANCE_FLOOR, visible_span * RANGED_MIN_VIEW_FRACTION))

static func calculate_dynamic_ranged_max_distance(
	safe_rect: Rect2,
	configured_minimum_max: float = 320.0,
	configured_maximum: float = 520.0
) -> float:
	var minimum := calculate_dynamic_ranged_min_distance(safe_rect, configured_minimum_max)
	var visible_span := minf(safe_rect.size.x, safe_rect.size.y)
	return minf(configured_maximum, maxf(minimum + 80.0, visible_span * RANGED_MAX_VIEW_FRACTION))

func _get_ranged_desired_velocity(to_player: Vector2, safe_rect: Rect2 = Rect2()) -> Vector2:
	if safe_rect.size == Vector2.ZERO:
		safe_rect = get_camera_safe_rect()
	if not safe_rect.has_point(global_position):
		var return_target := global_position.clamp(safe_rect.position, safe_rect.end)
		if return_target.distance_squared_to(global_position) <= 0.001:
			return_target = safe_rect.get_center()
		return (return_target - global_position).normalized()
	var distance := to_player.length()
	if distance <= 0.01:
		return constrain_ranged_direction(Vector2.RIGHT, safe_rect)
	var toward_player := to_player / distance
	var dynamic_minimum := get_dynamic_ranged_min_distance(safe_rect)
	var dynamic_maximum := get_dynamic_ranged_max_distance(safe_rect)
	if distance < dynamic_minimum:
		return constrain_ranged_direction(-toward_player, safe_rect)
	if distance > dynamic_maximum:
		return constrain_ranged_direction(toward_player * 0.65, safe_rect)
	var strafe_side := 1.0
	if int(Time.get_ticks_msec() / 1400 + get_instance_id()) % 2 == 0:
		strafe_side = -1.0
	return constrain_ranged_direction(toward_player.orthogonal() * strafe_side * 0.28, safe_rect)

func constrain_ranged_direction(direction: Vector2, safe_rect: Rect2) -> Vector2:
	if direction == Vector2.ZERO or safe_rect.size == Vector2.ZERO:
		return Vector2.ZERO
	var movement_rect := safe_rect.grow(-body_radius)
	if movement_rect.size.x <= 0.0 or movement_rect.size.y <= 0.0:
		return (safe_rect.get_center() - global_position).normalized()
	var lookahead := maxf(24.0, speed * 0.25)
	var target := global_position + direction.normalized() * lookahead
	var constrained_target := target.clamp(movement_rect.position, movement_rect.end)
	if constrained_target.distance_squared_to(target) <= 0.001:
		return direction
	var correction := constrained_target - global_position
	if correction.length_squared() <= 0.001:
		return (movement_rect.get_center() - global_position).normalized() * direction.length()
	return correction.normalized() * direction.length()

func _is_in_visible_engagement_zone(player: Node2D) -> bool:
	var safe_rect := get_camera_safe_rect()
	if safe_rect.size == Vector2.ZERO or not safe_rect.has_point(global_position):
		return false
	var distance := global_position.distance_to(player.global_position)
	return distance >= get_dynamic_ranged_min_distance(safe_rect) and distance <= get_dynamic_ranged_max_distance(safe_rect)

func _draw() -> void:
	var body_color := Color(0.84, 0.18, 0.16)
	var accent := Color(1.0, 0.72, 0.1)
	if kind == EnemyKind.DASHER:
		body_color = Color(0.96, 0.35, 0.75)
		accent = Color(0.2, 1.0, 0.95)
	elif kind == EnemyKind.SPITTER:
		body_color = Color(0.18, 0.9, 0.42)
		accent = Color(0.7, 0.2, 1.0)
	elif kind == EnemyKind.BRUISER:
		body_color = Color(0.46, 0.12, 0.68)
		accent = Color(0.25, 1.0, 0.35)
	elif kind == EnemyKind.MARKSMAN:
		body_color = Color("24324d")
		accent = Color("33fff2")
	elif kind == EnemyKind.LOBBER:
		body_color = Color("5a214b")
		accent = Color("f559bf")
	elif kind == EnemyKind.OVERSEER:
		body_color = Color("190d2c")
		accent = Color("ff571f")
	if flash_timer > 0.0:
		body_color = Color.WHITE
	var size := body_radius * 1.7
	if static_visual == null and native_visual == null:
		draw_rect(Rect2(Vector2(-size * 0.5, -size * 0.5), Vector2(size, size)), body_color)
	if not should_show_health_bar() and should_show_status_marker():
		var status_y := -static_visual_half_height - 6.0 if static_visual != null else -body_radius - 3.0
		draw_rect(Rect2(-body_radius * 0.55, status_y, body_radius * 1.1, 5), accent)
	if static_visual == null and native_visual == null:
		draw_rect(Rect2(-body_radius - 2, -3, (body_radius + 2) * 2.0, 6), body_color.darkened(0.25))
	if static_visual == null and native_visual == null:
		draw_rect(Rect2(-5, -5, 4, 4), Color.BLACK)
		draw_rect(Rect2(3, -5, 4, 4), Color.BLACK)

func get_health_bar_rect() -> Rect2:
	var width := body_radius * 1.6
	var top := -static_visual_half_height - 8.0 if static_visual != null or native_visual != null else -body_radius - 12.0
	return Rect2(-width * 0.5, top, width, 6.0)

func get_visual_node() -> Node2D:
	return native_visual if native_visual != null else static_visual

func get_visual_rect() -> Rect2:
	if native_visual != null:
		return native_visual.get_node("Facing").transform * native_visual.body_rect
	return static_visual.get_rect() if static_visual != null else Rect2()

func get_attack_marker_top() -> float:
	# Keep the warning's outlined dot clear of the persistent small-enemy bar.
	if should_show_health_bar():
		return get_health_bar_rect().position.y - 6.0
	return -static_visual_half_height - 7.0 if static_visual != null or native_visual != null else -body_radius - 7.0

func should_show_attack_marker() -> bool:
	if death_resolved or is_target_hidden():
		return false
	return (kind == EnemyKind.SCRAPPER and basic_attack.stage == basic_attack.Stage.WARNING) or (kind == EnemyKind.DASHER and charge_attack.stage == charge_attack.Stage.WARNING) or (is_attacking and attack_timer > 0.0) or ranged_is_winding_up

func _queue_visual_redraw() -> void:
	queue_redraw()
	if is_instance_valid(world_status):
		world_status.refresh()
	if is_instance_valid(ground_warning):
		ground_warning.queue_redraw()

func _draw_ground_warning() -> void:
	if kind == EnemyKind.SCRAPPER:
		basic_attack.draw_warning(ground_warning, self)
	if kind == EnemyKind.DASHER:
		AttackDrawing.draw_strokes(ground_warning,charge_attack.get_attack_strokes(self))
	var accent := Color(1.0, 0.72, 0.1)
	if kind == EnemyKind.SPITTER:
		accent = Color(0.7, 0.2, 1.0)
	if is_attacking:
		if attack_has_hit and attack_timer >= -0.12:
			if kind in [EnemyKind.BRUISER,EnemyKind.OVERSEER]:
				# Actual melee is radial (range+8); no filled ground fan or huge flash.
				var progress := clampf(-attack_timer/0.12,0,1)
				var radius := lerpf(attack_range*0.6,attack_range+8,progress)
				ground_warning.draw_arc(Vector2.ZERO,radius,0,TAU,32,Color("171f25"),3.0)
				var ink := Color("91b47d") if kind==EnemyKind.OVERSEER else Color("e0b074")
				ground_warning.draw_arc(Vector2.ZERO,radius,0,TAU,32,ink,1.0)
			else:
				AttackDrawing.draw_strokes(ground_warning, AttackDrawing.claw_strokes(Vector2.ZERO, attack_visual_direction, -attack_timer / 0.12, attack_range, PI / 3.0))
	if ranged_is_winding_up:
		var warning_color := HostilePalette.CORAL if kind in [EnemyKind.MARKSMAN, EnemyKind.LOBBER, EnemyKind.OVERSEER] else accent
		var target_local := to_local(ranged_target_position)
		if kind == EnemyKind.MARKSMAN:
			if ranged_windup_remaining <= 0.10:
				ground_warning.draw_line(Vector2.ZERO, target_local, Color(0.02, 0.04, 0.06, 0.65), 3.0)
				ground_warning.draw_line(Vector2.ZERO, target_local, Color(warning_color, 0.65), 1.0)
		if kind == EnemyKind.LOBBER:
			ground_warning.draw_arc(target_local, 72.0, 0.0, TAU, 48, Color(HostilePalette.OUTLINE, 0.8), 3.0, true)
			ground_warning.draw_arc(target_local, 72.0, 0.0, TAU, 48, Color(warning_color, 0.7), 1.5, true)

func should_show_health_bar() -> bool:
	if health == null or health.current_health <= 0.0:
		return false
	# Small enemies and overseers keep bars; preserve bruisers' damaged-only policy.
	return kind != EnemyKind.BRUISER or health.current_health < health.max_health

func should_show_status_marker() -> bool:
	# Colored placeholder strips duplicate the illustrated silhouettes and carry no state.
	return static_visual == null and native_visual == null and kind not in [EnemyKind.BRUISER, EnemyKind.OVERSEER]

func _create_native_visual(scene: PackedScene = NATIVE_SCRAPPER) -> void:
	native_visual = scene.instantiate()
	native_visual.name = "NativeVisual"
	native_visual.show_behind_parent = true
	add_child(native_visual)
	match kind:
		EnemyKind.OVERSEER:
			static_visual_half_height = 96.0 # Staff/hood action clearance, not hitbox.
		EnemyKind.BRUISER:
			static_visual_half_height = 96.0 # Raised fist/warning clearance, not hitbox.
		EnemyKind.SPITTER:
			static_visual_half_height = 60.0 # Cap and gait; not collision radius.
		EnemyKind.DASHER:
			static_visual_half_height = 44.0 # Low ram mask and spring-shin gait.
		EnemyKind.MARKSMAN:
			static_visual_half_height = 54.0 # Hood plus modest gait margin, not hitbox.
		EnemyKind.LOBBER:
			static_visual_half_height = 56.0 # Floppy cap and satchel, not hitbox.
		_:
			static_visual_half_height = 58.0
	static_flash_material = ShaderMaterial.new()
	static_flash_material.shader = ENEMY_HIT_FLASH_SHADER
	static_flash_material.set_shader_parameter("flash_amount", 0.0)
	native_visual.get_node("Facing/Skin").material = static_flash_material
	match kind:
		EnemyKind.BRUISER:
			native_motion = NativeStoneMotion.new(native_visual)
		EnemyKind.OVERSEER:
			native_motion = NativeRootMotion.new(native_visual)
		EnemyKind.SPITTER:
			native_motion = NativeSporeMotion.new(native_visual)
		EnemyKind.DASHER:
			native_motion = NativeCinderMotion.new(native_visual)
		EnemyKind.MARKSMAN:
			native_motion = NativeNeedlerMotion.new(native_visual)
		EnemyKind.LOBBER:
			native_motion = NativeFolioMotion.new(native_visual)
		_:
			native_motion = NativeMotion.new(native_visual)

func _create_static_visual(texture: Texture2D, visual_scale: Vector2, node_name: String) -> void:
	static_visual = Sprite2D.new()
	static_visual.name = node_name
	static_visual.centered = true
	static_visual.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	static_visual.texture = texture
	static_visual.scale = visual_scale
	static_visual_base_scale = visual_scale
	static_visual.show_behind_parent = true
	static_visual_half_height = texture.get_height() * visual_scale.y * 0.5
	static_flash_material = ShaderMaterial.new()
	static_flash_material.shader = ENEMY_HIT_FLASH_SHADER
	static_flash_material.set_shader_parameter("flash_amount", 0.0)
	static_visual.material = static_flash_material
	add_child(static_visual)

func _update_static_motion(delta: float) -> void:
	if native_visual != null:
		native_motion.update(self, delta)
		pixel_skin.sample(self)
		return
	if static_visual == null:
		return
	if kind == EnemyKind.SCRAPPER and basic_attack.stage == basic_attack.Stage.WARNING and basic_attack.move == basic_attack.Move.POUNCE:
		static_visual.position = basic_attack.direction * 2.0
		static_visual.rotation = signf(basic_attack.direction.x) * 0.06
		static_visual.scale = static_visual_base_scale * Vector2(1.03, 0.97)
		return
	if velocity.length_squared() > 1.0:
		static_motion_elapsed += delta
		var step := sin(static_motion_elapsed * 10.0)
		var compression := absf(step) * 0.035
		static_visual.position.y = -absf(step) * 1.8
		static_visual.rotation = step * 0.025
		static_visual.scale = static_visual_base_scale * Vector2(1.0 + compression, 1.0 - compression)
	else:
		static_motion_elapsed = 0.0
		static_visual.position = static_visual.position.lerp(Vector2.ZERO, minf(1.0, delta * 12.0))
		static_visual.rotation = lerpf(static_visual.rotation, 0.0, minf(1.0, delta * 12.0))
		static_visual.scale = static_visual.scale.lerp(static_visual_base_scale, minf(1.0, delta * 12.0))

func _update_enemy_facing(target_global_position: Vector2) -> void:
	var face_left := target_global_position.x < global_position.x
	if static_visual != null:
		static_visual.flip_h = face_left
	if native_visual != null:
		native_visual.set_facing_left(face_left)

func _update_hit_flash() -> void:
	var amount := HIT_FLASH_AMOUNT if flash_timer > 0.0 else 0.0
	if static_flash_material != null:
		static_flash_material.set_shader_parameter("flash_amount", amount)

func take_damage(
	amount: float,
	source: StringName = DamageTypes.GENERIC,
	hit_direction: Vector2 = Vector2.ZERO
) -> bool:
	if health == null or death_resolved:
		return false
	var health_before: float = health.current_health
	if not health.damage(amount):
		return false
	var resolved_source: StringName = DamageTypes.resolve(source)
	var actual_damage: float = maxf(0.0, health_before - health.current_health)
	var killed: bool = health.current_health <= 0.0
	if is_instance_valid(hit_feedback):
		hit_feedback.request_hit(hit_direction, body_radius, actual_damage)
	flash_timer = HitFeedbackScript.body_flash_duration(resolved_source, get_burn_stack_count() > 0)
	if native_visual != null and not killed:
		native_motion.notify_hit()
		_update_static_motion(0.0)
	_update_hit_flash()
	_queue_visual_redraw()
	damage_resolved.emit(
		self,
		resolved_source,
		actual_damage,
		global_position,
		hit_direction,
		killed
	)
	hit.emit(resolved_source)
	if killed:
		_die(resolved_source)
	return killed

func _add_health(max_health: float) -> void:
	health = HealthComponentScript.new()
	health.max_health = max_health
	add_child(health)

func get_feedback_weight() -> int:
	return feedback_weight

func get_health_ratio() -> float:
	if health == null or float(health.max_health) <= 0.0:
		return 0.0
	return clampf(float(health.current_health) / float(health.max_health), 0.0, 1.0)

func _die(source: StringName) -> void:
	if death_resolved:
		return
	death_resolved = true
	_cancel_stone_slam()
	_cancel_root_commander_actions()
	charge_attack.cancel()
	if native_visual != null:
		static_flash_material.set_shader_parameter("flash_amount", 0.0)
		native_motion.release_death(get_parent())
		pixel_skin.detach()
		native_visual = null
	died.emit(self, coin_value, source)
	queue_free()

func _update_melee_attack(delta: float, player: Node2D, distance: float) -> void:
	if attack_cooldown > 0.0:
		attack_cooldown -= delta
	if not is_attacking and attack_cooldown <= 0.0 and distance <= attack_range:
		is_attacking = true
		attack_anchor_position = global_position
		attack_visual_direction = global_position.direction_to(player.global_position)
		if attack_visual_direction == Vector2.ZERO:
			attack_visual_direction = Vector2.RIGHT
		attack_timer = attack_windup
		attack_has_hit = false
	if not is_attacking:
		return
	attack_timer -= delta
	if not attack_has_hit and attack_timer <= 0.0:
		attack_has_hit = true
		var terrain_query=preload("res://scripts/components/TerrainDamageQuery.gd")
		var terrain_attack=preload("res://scripts/components/TerrainAttackDamage.gd")
		var terrain_targets:=terrain_attack.visible(self,terrain_query.collect_in_circle(self,global_position,attack_range+8.0),global_position)
		if global_position.distance_to(player.global_position) <= attack_range + 8.0 and player.has_method("take_damage"):
			DamageRecap.deliver(player, contact_damage, &"enemy_contact")
		terrain_attack.apply(self,terrain_targets,global_position,contact_damage,&"enemy",{},func(): return is_attacking)
	if attack_timer <= -attack_recovery:
		is_attacking = false
		attack_cooldown = maxf(0.15, melee_cycle_duration - attack_windup - attack_recovery)
		_queue_visual_redraw()

func _update_spitter(delta: float, player: Node2D) -> void:
	if ranged_is_winding_up:
		ranged_windup_remaining -= delta
		_queue_visual_redraw()
		if ranged_windup_remaining <= 0.0:
			ranged_is_winding_up = false
			_fire_spitter()
		return
	if not _is_in_visible_engagement_zone(player):
		return
	shoot_cooldown -= delta
	if shoot_cooldown > 0.0 or projectile_parent == null:
		return
	shoot_cooldown = randf_range(1.8, 2.7) - ranged_windup_duration
	ranged_target_position = player.global_position
	ranged_is_winding_up = true
	ranged_windup_remaining = ranged_windup_duration
	_queue_visual_redraw()

func _fire_spitter() -> void:
	if projectile_parent == null:
		return
	var shot := ProjectileScript.new()
	shot.velocity = (ranged_target_position - global_position).normalized() * 260.0
	shot.damage = 21.0
	shot.radius = 5.0
	shot.lifetime = 6.0
	shot.target_group = &"player"
	shot.tint = HostilePalette.ACID
	shot.world_bounds = world_bounds
	projectile_parent.add_child(shot)
	shot.global_position = global_position
	if native_visual != null:
		native_motion.notify_shot()

func _update_marksman(delta: float, player: Node2D) -> void:
	_update_ranged_windup(delta, player, EnemyKind.MARKSMAN)

func _update_lobber(delta: float, player: Node2D) -> void:
	_update_ranged_windup(delta, player, EnemyKind.LOBBER)

func _update_ranged_windup(delta: float, player: Node2D, attack_kind: int) -> void:
	if ranged_is_winding_up:
		ranged_windup_remaining -= delta
		_queue_visual_redraw()
		if ranged_windup_remaining <= 0.0:
			ranged_is_winding_up = false
			if attack_kind == EnemyKind.MARKSMAN:
				_fire_marksman(player)
			else:
				_fire_lobber(player)
			_queue_visual_redraw()
		return
	if not _is_in_visible_engagement_zone(player):
		return
	shoot_cooldown -= delta
	if shoot_cooldown > 0.0 or projectile_parent == null:
		return
	ranged_is_winding_up = true
	ranged_windup_remaining = ranged_windup_duration
	if attack_kind == EnemyKind.MARKSMAN:
		var aim_direction := (player.global_position - global_position).normalized()
		if aim_direction == Vector2.ZERO:
			aim_direction = Vector2.RIGHT
		ranged_target_position = global_position + aim_direction * MARKSMAN_TELEGRAPH_LENGTH
	else:
		ranged_target_position = player.global_position
	shoot_cooldown = randf_range(1.7, 2.4) if attack_kind == EnemyKind.MARKSMAN else randf_range(2.2, 3.0)
	shoot_cooldown += (0.5 if attack_kind == EnemyKind.MARKSMAN else 0.72) - ranged_windup_duration
	_queue_visual_redraw()

func _fire_marksman(player: Node2D) -> void:
	if projectile_parent == null or not is_instance_valid(player):
		return
	var shot := ProjectileScript.new()
	# Projectile._ready builds the physics circle from the configured radius.
	shot.radius = 3.0
	projectile_parent.add_child(shot)
	shot.global_position = native_motion.get_safe_muzzle(self) if native_visual != null else global_position
	shot.velocity = (ranged_target_position - shot.global_position).normalized() * ENEMY_PROJECTILE_BASE_SPEED * MARKSMAN_PROJECTILE_SPEED_MULTIPLIER
	shot.damage = 36.0
	shot.damage_source = &"marksman"
	shot.lifetime = 2.0
	shot.target_group = &"player"
	shot.tint = HostilePalette.CORAL
	shot.world_bounds = world_bounds
	if native_visual != null:
		native_motion.notify_shot()

func _fire_lobber(player: Node2D) -> void:
	if projectile_parent == null or not is_instance_valid(player):
		return
	var shot := LobbedProjectileScript.new()
	projectile_parent.add_child(shot)
	var origin: Vector2 = native_motion.get_safe_release(self) if native_visual != null else global_position
	shot.configure(origin, ranged_target_position, player)
	shot.damage = 48.0
	shot.splash_radius = 72.0
	shot.flight_duration = 0.9
	if native_visual != null:
		native_motion.notify_shot()

func _update_overseer(delta: float, player: Node2D, distance: float) -> void:
	if death_resolved or spawn_impulse_remaining>0 or get_target_player()==null:
		_cancel_root_commander_actions()
		return
	_request_boss_reinforcements_at_health_thresholds()
	if ranged_is_winding_up:
		ranged_windup_remaining -= delta
		_queue_visual_redraw()
		if ranged_windup_remaining <= 0.0:
			ranged_is_winding_up = false
			_fire_overseer_burst()
			_queue_visual_redraw()
		return
	shoot_cooldown -= delta
	if overseer_burst_recovery_remaining>0:
		# Recovery owns movement/pose, while the existing shot cooldown still ticks.
		overseer_burst_recovery_remaining = maxf(0,overseer_burst_recovery_remaining-delta)
		return
	if is_attacking:
		_update_melee_attack(delta,player,distance)
		_queue_visual_redraw()
		return
	if shoot_cooldown <= 0.0 and projectile_parent != null and distance <= 520.0:
		ranged_is_winding_up = true
		ranged_windup_remaining = ranged_windup_duration
		ranged_target_position = player.global_position
		shoot_cooldown = 3.4
		_queue_visual_redraw()
		return
	_update_melee_attack(delta, player, distance)
	_queue_visual_redraw()

func _request_boss_reinforcements_at_health_thresholds() -> void:
	if health == null or health.max_health <= 0.0:
		return
	var ratio: float = health.current_health / health.max_health
	if ratio <= 0.66 and (boss_reinforcement_mask & 1) == 0:
		boss_reinforcement_mask |= 1
		reinforcements_requested.emit(self, 18)
		if native_motion!=null: native_motion.notify_command()
	if ratio <= 0.33 and (boss_reinforcement_mask & 2) == 0:
		boss_reinforcement_mask |= 2
		reinforcements_requested.emit(self, 24)
		if native_motion!=null: native_motion.notify_command()

func _fire_overseer_burst() -> void:
	if projectile_parent == null or death_resolved or spawn_impulse_remaining>0 or get_target_player()==null:
		return
	overseer_burst_recovery_remaining = NativeRootMotion.BURST_RECOVERY
	_update_static_motion(0)
	var origin: Vector2 = native_motion.get_safe_core_origin(self) if native_visual!=null else global_position
	for index in range(12):
		var shot := ProjectileScript.new()
		shot.radius = 5.0
		projectile_parent.add_child(shot)
		shot.global_position = origin
		shot.velocity = Vector2.RIGHT.rotated(TAU * float(index) / 12.0) * 310.0
		shot.damage = 30.0
		shot.lifetime = 3.0
		shot.target_group = &"player"
		shot.tint = HostilePalette.CORAL
		shot.world_bounds = world_bounds

func _clamp_to_world_bounds() -> void:
	if world_bounds.size == Vector2.ZERO:
		return
	var playable := world_bounds.grow(-body_radius)
	global_position = global_position.clamp(playable.position, playable.end)
