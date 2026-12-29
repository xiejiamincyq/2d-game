extends "NurseryEncounterTest.gd"
## Direct the real map, actors and portal clocks explicitly; this is not an input pilot.
const Nursery = preload("res://scripts/systems/NurseryEncounterDirector.gd")
const Kinds = Nursery.EnemyScript.EnemyKind

class OpeningOnly extends Nursery:
	func _spore_flank_enabled() -> bool:
		return false

class LaterLoop extends Nursery:
	func _init() -> void:
		configure_loop(2)

class CapacityHold extends Nursery:
	var held := false
	func _can_spawn_enemy(kind: int) -> bool:
		return not held and super._can_spawn_enemy(kind)

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: NurseryReinforcementTest " + message)

func _second(script: Script) -> Dictionary:
	var fixture := _fixture(script, 521)
	await _clear_combat(fixture)
	check(fixture.director.get_encounter().id == &"spore_beds", "wrong encounter")
	return fixture

func _measure(flank: bool, fps: int) -> Dictionary:
	var fixture := await _second(Nursery if flank else OpeningOnly)
	var d: Nursery = fixture.director
	var info := d.get_encounter()
	var expected: int = info.scrapper + info.spitter
	var reserve := 5 if flank else 0
	var hud := {"last": -1, "valid": true}
	d.encounter_status.connect(func(_data: Dictionary, remaining: int) -> void:
		hud.last = remaining
		hud.valid = hud.valid and remaining == expected
	)
	check(d.get_second_encounter_hint().is_empty() == not flank, "hint does not match variant")
	check(d.begin_encounter() and d.active_portals.size() == 3, "opening portal count changed")
	check(d.spawn_queue.size() == reserve, "wrong reserve")
	for portal in d.active_portals:
		check(is_equal_approx(portal.warning_duration, 0.7), "opening warning changed")
	var first := -1.0
	var last := -1.0
	var warning := -1.0
	var late_first := -1.0
	var peak := 0
	var completed := false
	var times := []
	for tick in range(1, fps * 8):
		var time := float(tick) / fps
		var before := d.active_enemies.size()
		var waiting := not d.spawn_queue.is_empty()
		d._process(1.0 / fps)
		if waiting and d.spawn_queue.is_empty() and d.active_portals.size() == 1:
			warning = time
			var portal = d.active_portals[0]
			var offset: Vector2 = portal.global_position - fixture.player.global_position
			check(portal.state == portal.State.WARNING and is_equal_approx(portal.warning_duration, 0.7), "late warning lost")
			check(absf(offset.x) >= absf(offset.y) and offset.length() >= d.PORTAL_MIN_SAFE_DISTANCE, "unsafe side")
			check(d.arena_navigation.is_position_walkable(portal.global_position, d.PORTAL_WORLD_MARGIN), "buried side portal")
		peak = maxi(peak, d.active_portals.size())
		if d.active_enemies.size() > before:
			if first < 0.0:
				first = time
			last = time
			if warning >= 0.0:
				if late_first < 0.0:
					late_first = time
				check(d.active_enemies.size() == before + 1, "two arrivals in a side tick")
				times.append(time)
		if d.active_portals.is_empty() and d.spawn_queue.is_empty():
			completed = true
			break
	check(completed and d.active_enemies.size() == expected and d.state == d.State.COMBAT, "incomplete or cleared alive")
	check(hud.valid and hud.last == expected, "reserve lost from HUD")
	check(peak == 3 and d.population_load() <= d.LoopRules.MAX_POPULATION_LOAD, "population or portal cap exceeded")
	check(is_equal_approx(first, 0.7), "opening warning timing")
	if flank:
		check(is_equal_approx(warning, 4.0) and is_equal_approx(late_first - warning, 0.7), "side warning timing")
		check(times.size() == 5 and is_equal_approx(last, 5.5), "late count or duration")
		for i in range(1, times.size()):
			check(is_equal_approx(times[i] - times[i-1], 0.2), "side cadence")
	else:
		check(warning < 0.0 and last < 3.0, "unexpected control delay")
	var score := {"coins": 0, "scrappers": 0, "spitters": 0}
	d.enemy_killed.connect(func(_enemy: Node, _source: StringName, value: int) -> void: score.coins += value)
	var late_kinds: Array[int] = []
	for actor in d.active_enemies.duplicate():
		if actor.kind == Kinds.SCRAPPER: score.scrappers += 1
		if actor.kind == Kinds.SPITTER: score.spitters += 1
		if score.scrappers + score.spitters > expected - reserve:
			late_kinds.append(actor.kind)
		actor.take_damage(1e9, &"test")
	await process_frame
	await process_frame
	d._process(0.0)
	check(score.scrappers == info.scrapper and score.spitters == info.spitter, "composition changed")
	check(not flank or (late_kinds.count(Kinds.SCRAPPER) == 2 and late_kinds.count(Kinds.SPITTER) == 3), "wrong side roster")
	check(d.state == d.State.COLLECT and d.encounter_kills == expected, "clearance after real deaths")
	score.hearts = d.encounter_hearts
	score.shields = d.encounter_shields
	print("SPORE seed=521 variant=%s fps=%d first=%.3f last=%.3f side_warning=%.3f side_first=%.3f total=%d peak_portals=%d radius=%.1f %s" % [
		"B" if flank else "A", fps, first, last, warning, late_first, expected, peak, d.get_portal_spawn_distance(), JSON.stringify(score)])
	d._process(3.1)
	check(d.state == d.State.REWARD and d.claim_reward(fixture.growth.get_settlement_state().families[0].offers[0]), "claim blocked")
	check(d.finish_reward() and d.choose_route(&"risk"), "risk route blocked")
	score.risk_queue = d.spawn_queue.duplicate()
	score.rng = d.spawn_rng.state
	check(d.begin_encounter() and d.spawn_queue.is_empty() and d.active_portals.size() == 3, "risk wave altered")
	fixture.host.free()
	await process_frame
	return score

func _cover_origin(d: Nursery) -> Vector2:
	# Use the generated, still intact arena instead of injecting a test wall.
	var offset := Vector2.RIGHT * d.get_portal_spawn_distance() * 0.5
	for data in d.arena_navigation.get_obstacle_descriptors():
		var center := Rect2(data.rect).get_center()
		if d.arena_navigation.is_position_walkable(center - offset, d.PORTAL_WORLD_MARGIN) and d.arena_navigation.is_position_walkable(center + offset, d.PORTAL_WORLD_MARGIN):
			return center - offset
	check(false, "no legal cover fixture")
	return Vector2.ZERO

func _edge_positions(d: Nursery) -> void:
	var bounds := d.world_bounds.grow(-24.0)
	for y in 7:
		for x in 11:
			var origin := bounds.position + Vector2(x / 10.0, y / 6.0) * bounds.size
			if not d.arena_navigation.is_position_walkable(origin, 20.0):
				continue
			var target := d._find_flank_position(origin)
			check(target.is_finite() and target.distance_to(origin) >= d.PORTAL_MIN_SAFE_DISTANCE and d.arena_navigation.is_position_walkable(target, d.PORTAL_WORLD_MARGIN), "unsafe flank at edge")

func _hitches_and_clearance() -> void:
	var fixture := await _second(CapacityHold)
	var d: CapacityHold = fixture.director
	check(d.begin_encounter(), "hitch fixture")
	for step in 30:
		var before := d.active_enemies.size()
		var cap := d.active_portals.size()
		d._process(10.0)
		check(d.active_enemies.size() - before <= cap, "opening catch-up burst")
		if d.active_portals.is_empty(): break
	for actor in d.active_enemies.duplicate(): actor.take_damage(1e9, &"test")
	await process_frame
	await process_frame
	d._process(0.0)
	check(d.active_enemies.is_empty() and d.spawn_queue.size() == 5 and d.state == d.State.COMBAT, "early clear with reserve")
	_edge_positions(d)
	var original_bounds: Rect2 = d.arena_navigation.world_bounds
	# At the ordinary warning distance even the corners of this legal inset
	# are too close. A smaller ring must work, but never closer than 260 px.
	d.arena_navigation.world_bounds = Rect2(-272, -272, 544, 544)
	var inside := d._find_flank_position(Vector2.ZERO)
	check(inside.is_finite() and inside.length() < d.get_portal_spawn_distance() and inside.length() >= d.PORTAL_MIN_SAFE_DISTANCE and d.arena_navigation.is_position_walkable(inside, d.PORTAL_WORLD_MARGIN), "no fallback inside a narrow arena")
	d.arena_navigation.world_bounds = Rect2(-100, -100, 200, 200)
	for step in 25: d._process(10.0)
	check(d.active_portals.is_empty() and d.active_enemies.is_empty() and d.spawn_queue.size() == 5 and d.state == d.State.COMBAT, "impossible arena lost or discharged reserve")
	d.arena_navigation.world_bounds = original_bounds
	fixture.player.global_position = _cover_origin(d)
	for step in 25:
		d._process(10.0)
		if not d.active_portals.is_empty(): break
	check(d.active_portals.size() == 1 and d.active_enemies.is_empty(), "no warning after hitch")
	if not d.active_portals.is_empty():
		var origin: Vector2 = fixture.player.global_position
		var point: Vector2 = d.active_portals[0].global_position
		var behind_cover := false
		for step in range(1, 8):
			if not d.arena_navigation.is_position_walkable(origin.lerp(point, step / 8.0), 0.0):
				behind_cover = true
		check(behind_cover and is_equal_approx(point.distance_to(origin), d.get_portal_spawn_distance()), "moved player or intact cover ignored")
	d.held = true
	for step in 15: d._process(10.0)
	check(d.active_portals.size() == 1 and d.active_enemies.is_empty(), "population hold ignored or portal discarded")
	d.held = false
	for step in 12:
		var before := d.active_enemies.size()
		d._process(10.0)
		check(d.active_enemies.size() - before <= 1, "catch-up burst after capacity released")
	check(d.active_enemies.size() == 5 and d.active_portals.is_empty(), "reinforcement lost after hold")
	fixture.host.free()
	await process_frame

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	if args.has("--control") or args.has("--candidate"):
		await _measure(args.has("--candidate"), 60)
		quit(1 if failures else 0)
		return
	var control := await _measure(false, 60)
	for fps in [30, 60, 120]:
		check(control == await _measure(true, fps), "drops, payout, spawn RNG or next encounter changed")
	await _hitches_and_clearance()
	var later := _fixture(LaterLoop, 521)
	later.director._prepare_encounter(1)
	check(later.director.run_loop == 2 and later.director.get_second_encounter_hint().is_empty(), "loop two hint")
	check(later.director.begin_encounter() and later.director.spawn_queue.is_empty(), "loop two reserve")
	later.host.free()
	await process_frame
	if not failures:
		print("TEST PASS: NurseryReinforcementTest %d" % assertions)
	quit(1 if failures else 0)
