extends "res://scripts/systems/ChapterEncounterDirector.gd"
## First chapter policy, shared clearance/reward flow stays in the base.
const BOSS_LABEL := "藤冠守卫：藤鞭、锁点根刺与王冠种雨"
const VineBoss = preload("res://scripts/actors/NurseryVineBoss.gd")
const HEART_CHANCE := 0.08
const SMALL_SHIELD_CHANCE := 0.10
const SMALL_SHIELD_VALUE := 9.0
const SPORE_FLANK_ENABLED := true
const SPORE_FLANK_DELAY := 4.0
const SPORE_FLANK_KINDS := [
	EnemyScript.EnemyKind.SPITTER, EnemyScript.EnemyKind.SCRAPPER, EnemyScript.EnemyKind.SPITTER,
	EnemyScript.EnemyKind.SCRAPPER, EnemyScript.EnemyKind.SPITTER,
]
const TrapField = preload("res://scripts/world/ReusableTrapField.gd")
var trap_field: Node2D
var supply_rng := RandomNumberGenerator.new()
var encounter_kills := 0
var encounter_hearts := 0
var encounter_shields := 0
var _flank_delay := -1.0
var _flank_position := Vector2.INF

func start_run(seed_value: int,target: PlayerBody,enemies: Node2D,projectiles: Node2D,portals: Node2D,build: BuildSystem,navigation: ArenaLayout) -> bool:
	if state!=State.IDLE or not is_instance_valid(navigation) or navigation.get_parent()==null: return false
	var field := navigation.get_parent().get_node_or_null("TrapField")
	if not is_instance_valid(field) or field.get_script()!=TrapField or not field.is_inside_tree() or field.layout!=navigation: return false
	trap_field = field
	trap_field.tree_exiting.connect(_on_trap_departure)
	return super.start_run(seed_value,target,enemies,projectiles,portals,build,navigation)

func _on_trap_departure() -> void: _fail("苗圃压板所有者离场")

func _on_state_changed(next: State) -> void:
	if is_instance_valid(trap_field): trap_field.set_active(next==State.COMBAT,4 if encounter_index==2 else 2)

func _on_run_started() -> void:
	# Supply randomness must not alter map, portal or enemy composition rolls.
	supply_rng.seed = run_seed ^ 0x4E555253
	trap_field.configure(arena_navigation,run_seed,player)

func _prepare_encounter(index: int) -> void:
	_flank_delay = -1.0
	encounter_kills = 0
	encounter_hearts = 0
	encounter_shields = 0
	super._prepare_encounter(index)

# Release builds have no runtime switch. Keep the experiment on the first loop only.
func _spore_flank_enabled() -> bool:
	return SPORE_FLANK_ENABLED and run_loop == 1

func get_second_encounter_hint() -> String:
	return "侧翼会有喷吐者增援，留好转移路线。" if _spore_flank_enabled() else ""

func _in_spore_beds() -> bool:
	return state == State.COMBAT and encounter_index == 1 and _spore_flank_enabled()

func _open_portals_for_queues(queues: Array[Array]) -> void:
	if _in_spore_beds():
		# The shared dispatcher has just emptied spawn_queue. Keep the reserve
		# there, so both the HUD and the clearance check always account for it.
		for kind in SPORE_FLANK_KINDS:
			var largest: Array = []
			for queue in queues:
				if queue.size() > largest.size() and queue.has(kind):
					largest = queue
			if not largest.is_empty():
				largest.erase(kind)
				spawn_queue.append(kind)
		_flank_delay = SPORE_FLANK_DELAY
	super._open_portals_for_queues(queues)

func _process_portal_attack(delta: float) -> void:
	if _in_spore_beds():
		# A blocked portal retries with a zero timer. Stay below the shared
		# overlap tolerance so a hitch cannot spawn two on its first free tick.
		delta = minf(delta, PORTAL_SPAWN_INTERVAL - 0.001)
		if _flank_delay >= 0.0:
			_flank_delay = maxf(0.0, _flank_delay - delta)
	super._process_portal_attack(delta)

func _process_spawn_timer(delta: float) -> int:
	# The director only reaches this path after all opening portals have closed.
	if _flank_delay < 0.0:
		return super._process_spawn_timer(delta)
	_flank_delay -= minf(delta, PORTAL_SPAWN_INTERVAL)
	if _flank_delay > 0.0001:
		return 0
	if not is_instance_valid(portal_parent) or not portal_parent.is_inside_tree() or portal_parent.is_queued_for_deletion():
		_fail("侧翼传送门所有者离场")
		return 0
	_flank_position = _find_flank_position(player.global_position)
	if not _flank_position.is_finite():
		_flank_delay = PORTAL_SPAWN_INTERVAL
		return 0
	var queues: Array[Array] = [spawn_queue.duplicate()]
	spawn_queue.clear()
	_flank_delay = -1.0
	super._open_portals_for_queues(queues)
	_flank_position = Vector2.INF
	return 0

func sample_portal_position_avoiding(origin: Vector2, rng: RandomNumberGenerator, occupied: Array[Vector2]) -> Vector2:
	if _flank_position.is_finite():
		return _flank_position
	return super.sample_portal_position_avoiding(origin, rng, occupied)

func _find_flank_position(origin: Vector2) -> Vector2:
	# Try the ordinary warning ring first. A corner or intact walls can rule out
	# every angle. Try smaller/larger safe rings before waiting for a new opening.
	var preferred := get_portal_spawn_distance()
	var radius := clampf(preferred, PORTAL_MIN_SAFE_DISTANCE, PORTAL_MAX_SAFE_DISTANCE)
	var inner := PORTAL_MIN_SAFE_DISTANCE + 1.0
	var outer := PORTAL_MAX_SAFE_DISTANCE - 1.0
	for distance: float in [preferred, (radius + inner) * 0.5, inner, (radius + outer) * 0.5, outer]:
		var point := _flank_on_ring(origin, distance)
		if point.is_finite():
			return point
	return Vector2.INF

func _flank_on_ring(origin: Vector2, radius: float) -> Vector2:
	# Prefer intact cover, then either open side, then steeper angles at the edge.
	# No extra RNG calls, so the next encounter keeps its seeded order.
	var side := Vector2.RIGHT if run_seed % 2 == 0 else Vector2.LEFT
	var fallback := Vector2.INF
	for degrees in [0, 15, -15, 30, -30, 45, -45, 60, -60, 75, -75, 90]:
		if abs(degrees) > 45 and fallback.is_finite():
			break
		for direction: Vector2 in [side, -side]:
			var point := origin + direction.rotated(deg_to_rad(degrees)) * radius
			if point.distance_to(origin) < PORTAL_MIN_SAFE_DISTANCE or not arena_navigation.is_position_walkable(point, PORTAL_WORLD_MARGIN):
				continue
			if not fallback.is_finite():
				fallback = point
			for step in range(1, 8):
				if not arena_navigation.is_position_walkable(origin.lerp(point, step / 8.0), 0.0):
					return point
	return fallback

func _roll_enemy_drops(_enemy: Node) -> Dictionary:
	var heart := supply_rng.randf() < HEART_CHANCE
	var shield := supply_rng.randf() < SMALL_SHIELD_CHANCE
	if state == State.COMBAT:
		encounter_kills += 1
		heart = heart or (encounter_hearts == 0 and encounter_kills >= 5)
		shield = shield or (encounter_shields == 0 and encounter_kills >= 8)
		if heart: encounter_hearts += 1
		if shield: encounter_shields += 1
	return {"heart": heart, "shield": shield, "shield_value": SMALL_SHIELD_VALUE}

func _chapter_number() -> int: return 1
func _boss_label() -> String: return BOSS_LABEL
func _boss_position() -> Vector2: return Vector2(0,-500)
func _boss_available() -> bool: return true
func _create_boss_actor() -> Node: return VineBoss.new()
func _build_encounters() -> Array[Dictionary]:
	return [
		{"id": &"root_outskirts", "name": "苗圃外围", "scrapper": spawn_rng.randi_range(14, 18), "spitter": spawn_rng.randi_range(2, 3), "rate": 0.18},
		{"id": &"spore_beds", "name": "孢子植床", "scrapper": spawn_rng.randi_range(20, 24), "spitter": spawn_rng.randi_range(4, 5), "rate": 0.15},
		{"id": &"overgrown_detour", "name": "高风险：过生根巢", "scrapper": spawn_rng.randi_range(30, 34), "spitter": spawn_rng.randi_range(6, 7), "rate": 0.12},
	]
func _encounter_kinds(encounter: Dictionary) -> Array[int]:
	var kinds: Array[int] = []
	for _count in encounter.scrapper: kinds.append(EnemyScript.EnemyKind.SCRAPPER)
	for _count in encounter.spitter: kinds.append(EnemyScript.EnemyKind.SPITTER)
	return kinds
