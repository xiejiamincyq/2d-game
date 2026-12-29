extends "res://scripts/art/VerifyChapterBuildRun.gd"
## One isolated, input-only first chapter. See scripts/tests/measure_campaign_builds.py.
## Measure gameplay outcomes, including defeats. This is not a release or FPS gate.

const RUN_ROOT := "res://build/diagnostics/campaign-builds/"
const STEP_BUDGET := 30000
var ordinary_control := false
var chapter: Node
var segments: Array[Dictionary] = []
var segment: Dictionary = {}
var budget: Array[Dictionary] = []
var failure_reason := ""
var initial_layout := ""
var last_hp := 0.0
var last_shield := 0.0
var last_hurt_frame := -1
var last_action_state := -1
var last_overdrive := false
var policy := Policy.new(20261009)
var checked_frames := 0
var max_invulnerability := 0.0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 5 or not ChainEvidence.safe_id(args[0]) or not args[1].is_valid_int() or args[2] not in EVOLUTION_IDS or args[3] not in ["supply", "risk"] or args[4] not in ["evolve", "ordinary"]:
		quit(2)
		return
	initial_rng_seed = int(args[1])
	family = args[2]
	build_route = StringName(args[3])
	ordinary_control = args[4] == "ordinary"
	if initial_rng_seed < 0 or initial_rng_seed > 2147483647 or (ordinary_control and family != "ballistics"):
		quit(2)
		return
	output = RUN_ROOT + args[0] + "/%d_%s_%s_%s/" % [initial_rng_seed, family, build_route, args[4]]
	call_deferred("_run")

# The inherited pointer helper takes a screenshot at the final shop. Do not
# request a render buffer in this headless simulation.
func _capture(_chapter: Node, _step: int, _label: String) -> void:
	pass

func _observe_health(now: float, _maximum: float, shield: bool) -> void:
	var loss := (last_shield if shield else last_hp) - now
	if shield:
		last_shield = now
	else:
		last_hp = now
	if loss <= 0.0 or segment.is_empty():
		return
	var key := "shield_lost" if shield else "hp_lost"
	segment[key] += loss
	if segment.first_hurt_s == null:
		segment.first_hurt_s = chapter.elapsed - segment.start_s
	if last_hurt_frame != Engine.get_physics_frames():
		segment.hurt_frames += 1
		last_hurt_frame = Engine.get_physics_frames()

func _observe_hit(enemy: Node, source: StringName, amount: float, _at: Vector2, _direction: Vector2, killed: bool) -> void:
	if segment.is_empty():
		return
	var t: float = chapter.elapsed - segment.start_s
	if segment.first_hit_s == null:
		segment.first_hit_s = t
	if killed:
		segment.kills += 1
		segment.last_kill_s = t
	var boss: bool = enemy == chapter.director.get_active_boss()
	if boss and segment.first_boss_hit_s == null:
		segment.first_boss_hit_s = t
	var ledger: Dictionary = segment.boss_damage if boss else segment.other_damage
	ledger[source] = float(ledger.get(source, 0.0)) + amount
	if boss and source == &"projectile":
		segment.boss_projectile_hits += 1

func _attach() -> void:
	last_hp = chapter.player.health.current_health
	last_shield = chapter.player.shield
	initial_layout = JSON.stringify(chapter.map.layout.get_obstacle_descriptors()).sha256_text()
	chapter.player.health_changed.connect(_observe_health.bind(false))
	chapter.player.shield_changed.connect(_observe_health.bind(true))
	chapter.director.damage_resolved.connect(_observe_hit)
	chapter.director.run_failed.connect(func(reason: String) -> void: failure_reason = reason)
	chapter.map.layout.obstacle_destroyed.connect(func(_rect: Rect2) -> void:
		if not segment.is_empty():
			segment.walls_broken += 1
	)
	chapter.player.fired.connect(func(shot: Node) -> void:
		_audit_shot(chapter, shot)
		if not segment.is_empty():
			segment.shots += 1
			if shot is GrenadeContract:
				segment.grenades += 1
	)
	# Keep independent event and UI pointer observations in the isolated viewport.
	prepare_layout_capture(chapter)

func _new_segment(boss: bool, start: float) -> void:
	segment = {
		"stage": "boss" if boss else "encounter_%d" % (chapter.director.encounter_index + 1),
		"start_s": start, "combat_s": 0.0, "collect_s": 0.0, "first_hit_s": null, "first_hurt_s": null,
		"first_boss_hit_s": null, "last_kill_s": null, "last_enemy_at_s": null, "last_enemy_cleanup_s": null,
		"hp_start": last_hp, "shield_start": last_shield, "hp_lost": 0.0, "shield_lost": 0.0, "hurt_frames": 0,
		"peak_enemies": 0, "kills": 0, "shots": 0, "grenades": 0, "walls_broken": 0,
		"layout_sha256": JSON.stringify(chapter.map.layout.get_obstacle_descriptors()).sha256_text(),
		"dash_s": 0.0, "overdrive_charge_start": chapter.overdrive_charge,
		"distance_px": 0.0, "target_px_seconds": 0.0, "target_s": 0.0,
		"overdrive_starts": 0, "overdrive_s": 0.0, "overdrive_with_targets_s": 0.0,
		"boss_damage": {}, "other_damage": {}, "boss_projectile_hits": 0,
	}
	segments.append(segment)

func _observe_targets(director: Node, live_count: int) -> void:
	segment.peak_enemies = maxi(segment.peak_enemies, live_count)
	if segment.stage == "boss" or live_count != 1 or segment.last_enemy_at_s != null:
		return
	if not director.spawn_queue.is_empty() or not director.pending_births.is_empty():
		return
	for queue in director.portal_spawn_queues.values():
		if not queue.is_empty():
			return
	segment.last_enemy_at_s = chapter.elapsed - segment.start_s

func _drive(step: int, ready: bool) -> float:
	var director: Node = chapter.director
	var position: Vector2 = chapter.player.global_position
	var threats: Array[Vector2] = []
	var nearest := INF
	var boss: Node = director.get_active_boss()
	for enemy in director.get_active_enemies():
		if not is_instance_valid(enemy) or enemy.health.current_health <= 0:
			continue
		threats.append(enemy.global_position)
		if enemy == boss and not boss.entrance_resolved:
			continue
		var distance := position.distance_to(enemy.global_position)
		if distance < nearest:
			nearest = distance
	_observe_targets(director, threats.size())
	# A neutral input frame clears the real spawn guard after every modal.
	if not ready:
		return nearest
	var danger := INF
	for shot in chapter.projectiles.get_children():
		if shot is Projectile and shot.target_group == &"player" and shot.global_position.distance_to(position) < 400:
			var future: Vector2 = shot.global_position + shot.velocity * 0.18
			threats.append(shot.global_position)
			threats.append(future)
			danger = minf(danger, position.distance_to(future))
	var steering := pilot_motion(chapter, policy, step, threats, null, plate_threats(chapter, threats, danger))
	var direction: Vector2 = steering.direction
	for axis in [["move_left", -direction.x], ["move_right", direction.x], ["move_up", -direction.y], ["move_down", direction.y]]:
		if axis[1] > 0:
			Input.action_press(axis[0], axis[1])
	if steering.dash and direction != Vector2.ZERO:
		Input.action_press("dash_melee")
	return nearest

func _observe_frame(before: Vector2, dt: float, collecting: bool, boosted: bool, nearest: float) -> void:
	var player: Node = chapter.player
	checked_frames += 1
	max_invulnerability = maxf(max_invulnerability, player.health.invulnerable_time)
	for source in player._damage_immunity_sources:
		check((source == PlayerContract.OVERDRIVE_MODIFIER and player.overdrive_active) or
			(source == PlayerContract.DASH_IMMUNITY_SOURCE and player.dash_active), "unexpected immunity source")
	check(player.health.invulnerable_time <= 0.35001, "post-hit immunity exceeded production duration")
	var layout: Node = chapter.map.layout
	if not Clearance.has_body_clearance(player.position, layout.world_bounds, layout.obstacle_descriptors, player.get_body_radius()):
		terrain_witnesses.append(Clearance.body_clearance_witness(player.position, layout.world_bounds, layout.obstacle_descriptors, player.get_body_radius()))
		check(false, "movement penetrated terrain")
	if collecting:
		segment.collect_s += dt
	else:
		segment.combat_s += dt
		segment.distance_px += before.distance_to(player.position)
		if player.dash_active:
			segment.dash_s += dt
	if boosted:
		segment.overdrive_s += dt
		if not last_overdrive:
			segment.overdrive_starts += 1
	last_overdrive = boosted
	if is_finite(nearest) and not collecting:
		segment.target_s += dt
		segment.target_px_seconds += nearest * dt
		if boosted:
			segment.overdrive_with_targets_s += dt

func _pick_offer(live: Node) -> Button:
	var state: Dictionary = live.growth.get_settlement_state()
	if state.stage_kind != "boss_prep":
		return super._pick_offer(live)
	# Both arms get exactly one free finale pick, no extra Boss-prep buys.
	# Compare the actual alternative card, not a fictional no-upgrade skip.
	if state.reward_claimed:
		return null
	if not ordinary_control:
		return super._pick_offer(live)
	var screen: Control = live.ui.settlement_screen
	for index in screen.current_offers.size():
		var offer: Dictionary = screen.current_offers[index]
		if offer.get("family") == family and offer.get("kind") != "evolution" and offer.get("free_available", false):
			return screen.offer_buttons[index]
	return null

func _shop_step() -> void:
	var state: Dictionary = chapter.growth.get_settlement_state()
	var screen: Control = chapter.ui.settlement_screen
	if not state.reward_claimed:
		var slots := []
		for offer in screen.current_offers:
			slots.append([offer.get("id", ""), offer.get("cost", 0)])
		budget.append({
			"transaction": state.transaction, "stage": state.stage_kind, "balance": state.coins,
			"hp": last_hp, "shield": last_shield, "offers": slots, "picks": [],
			"level": chapter.growth.family_levels[family],
			"before": chapter.growth.upgrade_counts.duplicate(true),
		})
	if budget.is_empty() or budget.back().transaction != state.transaction:
		check(false, "unexpected reward transaction")
		return
	var target := _pick_offer(chapter)
	if target == null:
		if not state.reward_claimed or screen.close_button.disabled:
			check(false, "missing mandatory free selection")
			return
		await _click(screen.close_button)
		return
	var slot: int = screen.offer_buttons.find(target)
	var card: Dictionary = screen.current_offers[slot]
	var cost: int = card.cost if state.reward_claimed else 0
	await _click(target)
	var after: Dictionary = chapter.growth.get_settlement_state()
	check(after.transaction == state.transaction and after.reward_claimed and screen.current_offers[slot].sold, "real pointer selection failed")
	check(after.coins == state.coins - cost, "unexpected price or free charge")
	budget.back().picks.append({"id": card.id, "paid": cost, "remaining": after.coins})
	if not state.reward_claimed:
		var cheapest := -1
		for offer in screen.current_offers:
			if not offer.sold and offer.cost > 0 and (cheapest < 0 or offer.cost < cheapest):
				cheapest = offer.cost
		budget.back()["cheapest_after_free"] = cheapest if cheapest > 0 else null
		budget.back()["shortfall"] = maxi(0, cheapest - after.coins) if cheapest > 0 else null

func _play() -> String:
	var director: Node = chapter.director
	var last_elapsed := 0.0
	for step in STEP_BUDGET:
		_release()
		var state: int = director.state
		if failures > 0:
			return "invalid"
		if state == director.State.CLEARED:
			return "cleared"
		if state == director.State.FAILED:
			check(chapter.player.health.current_health <= 0, "unexpected failure: " + failure_reason)
			return "defeated"
		if state in [director.State.COMBAT, director.State.COLLECT, director.State.BOSS]:
			if state != director.State.COLLECT and state != last_action_state:
				_new_segment(state == director.State.BOSS, last_elapsed)
			var before: Vector2 = chapter.player.global_position
			var boosted: bool = chapter.overdrive_active
			var nearest := _drive(step, state == last_action_state)
			await physics_frame
			await process_frame
			var delta: float = chapter.elapsed - last_elapsed
			_observe_frame(before, delta, state == director.State.COLLECT, boosted, nearest)
			last_elapsed = chapter.elapsed
		elif state in [director.State.INTRO, director.State.BOSS_READY]:
			var button: Button = chapter.ui.proceed_button
			if button.is_visible_in_tree() and not button.disabled:
				await _click(button)
			else:
				await process_frame
		elif state == director.State.REWARD:
			await _shop_step()
		elif state == director.State.ROUTE:
			await _click(chapter.ui.risk_button if build_route == &"risk" else chapter.ui.supply_button)
		else:
			await process_frame
		last_action_state = state
	return "timeout"

func _finish(outcome: String) -> void:
	_release()
	for row in segments:
		if row.collect_s > 0 and row.last_enemy_at_s != null and row.last_kill_s != null and row.last_kill_s >= row.last_enemy_at_s:
			row.last_enemy_cleanup_s = row.last_kill_s - row.last_enemy_at_s
		row["mean_nearest_px"] = row.target_px_seconds / row.target_s if row.target_s > 0 else null
		row.erase("target_px_seconds")
	var journal := EndlessEvidence.Journey.new()
	var status := EndlessEvidence.Journal.new(output + "campaign.json.journey").load_journey(journal)
	var pending := journal.get_pending_clear()
	if outcome == "cleared":
		check(chapter.director.defeated_boss_instance > 0 and chapter.session.has_pending_clear(), "no genuine pending clear")
		check(status == EndlessEvidence.Journal.LoadResult.LOADED and pending == chapter.session.journey.get_pending_clear(), "pending clear missing from actual disk journal")
		check(chapter.director.route == build_route, "wrong route")
		check(chapter.kills >= minimum_victory_kills(chapter) and actual_shots > 0, "missing actual attacks or kills")
	else:
		check(pending.is_empty(), "unexpected receipt for unfinished run")
	if ordinary_control:
		check(chapter.growth.acquired_evolution_id.is_empty() and actual_grenades == 0, "control used an evolution")
	elif not budget.is_empty() and budget.back().stage == "boss_prep":
		for offer in budget.back().offers:
			if offer[0] == EVOLUTION_IDS[family]:
				check(chapter.growth.acquired_evolution_id == offer[0] and chapter.player.active_build_evolutions.has(offer[0]), "offered evolution not equipped")
	check(nearest_shots == actual_shots and shots_with_fire_input == 0, "wrong automatic target or manual attack detected")
	check(initial_rng_seed >= 0 and chapter.director.run_seed == chapter.run_seed, "spawn and map seeds differ")
	check(EndlessEvidence.real_save_hashes() == protected_saves, "default player save changed")
	var report := {
		"schema": 1, "valid": failures == 0, "outcome": outcome, "failure_reason": failure_reason,
		"seed": initial_rng_seed, "actual_map_seed": chapter.run_seed, "layout_sha256": initial_layout,
		"family": family, "route": build_route, "actual_route": String(chapter.director.route),
		"arm": "ordinary" if ordinary_control else "evolve", "evolution": chapter.growth.acquired_evolution_id,
		"elapsed_s": chapter.elapsed, "hp": last_hp, "shield": last_shield, "coins": chapter.growth.coins,
		"segments": segments, "shops": budget, "kills": chapter.kills, "shots": actual_shots,
		"nearest_shots": nearest_shots, "shots_with_fire_input": shots_with_fire_input,
		"grenades": actual_grenades, "explosions": actual_explosions, "aim": "auto_nearest", "pointer_error": maximum_pointer_error,
		"terrain_witnesses": terrain_witnesses, "pending_clear": not pending.is_empty(),
		"end_state": chapter.director.State.keys()[chapter.director.state], "checks": assertions,
		"engine": Engine.get_version_info().string, "physics_hz": Engine.physics_ticks_per_second,
		"immunity_checked_frames": checked_frames, "max_post_hit_immunity_s": max_invulnerability,
		"input_policy": "native pilot, automatic nearest-enemy fire, one free finale choice, no extra finale purchases",
		"scope": "Headless AI, first chapter only. Game seconds. Walls include all sources. Overdrive targets exclude Boss entrance but do not test line of sight.",
	}
	var file := FileAccess.open(output + "report.json", FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	if failures == 0:
		print("BUILD MEASURED: %s %d" % [outcome, assertions])
	shutdown_failed_scene(chapter)
	build_view.free()
	quit(0 if failures == 0 else 1)

func _run() -> void:
	if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(2)
		return
	protected_saves = EndlessEvidence.real_save_hashes()
	_release()
	prepare_scene_host()
	var main := MainScene.instantiate()
	main.campaign_store_path = output + "campaign.json"
	main.audio_enabled = false
	scene_host().add_child(main)
	await process_frame
	await launch_campaign_entry(main)
	await process_frame
	chapter = actual_scene()
	if not is_instance_valid(chapter) or not chapter.has_method("_chapter_number") or chapter._chapter_number() != 1:
		check(false, "first chapter did not launch")
		quit(1)
		return
	check(chapter.run_loop == 1 and chapter.growth.coins == 0 and chapter.growth.upgrade_counts.is_empty(), "new run inherited a build")
	check(chapter.player.health.current_health == 100 and chapter.player.shield == 20, "modified starting health or shield")
	_attach()
	var outcome := await _play()
	_finish(outcome)
