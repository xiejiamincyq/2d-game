extends SceneTree
## Controlled actor deaths, real menus and settlement transactions. The injected
## subclass can fail before publication without changing the game or card pool.

const Nursery = preload("res://scenes/campaign/nursery_chapter.tscn")
const Support = preload("TestSupport.gd")
const Journey = preload("res://scripts/systems/CampaignJourney.gd")
const Journal = preload("res://scripts/systems/CampaignJourneyStore.gd")

class DeferredGrowth extends "res://scripts/systems/UpgradeSystem.gd":
	var fail_wave := 0
	var fail_finale := 0

	func prepare_settlement(completed_wave: int) -> bool:
		if completed_wave == fail_wave:
			fail_wave = 0
			return false
		return super.prepare_settlement(completed_wave)

	func prepare_chapter_finale(completed_encounters: int) -> bool:
		if fail_finale > 0:
			fail_finale -= 1
			return false
		return super.prepare_chapter_finale(completed_encounters)

var view: SubViewport
var chapter: Node
var director: Node
var growth: DeferredGrowth
var ui: Node
var directory := ""
var path := ""
var checks := 0
var failures := 0
var published := 0
var defeats := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: ChapterRewardRetryTest " + label)
	return ok

func frames() -> void:
	for tick in 4:
		await process_frame

func click(button: Button) -> void:
	if not check(button.is_visible_in_tree() and not button.disabled and Rect2(Vector2.ZERO, view.size).encloses(button.get_global_rect()), "reachable button " + button.text):
		return
	var at := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = at
	view.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		view.push_input(event, true)
	await frames()

func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		view.push_input(event, true)
	await frames()

func fixture(label: String) -> void:
	view = SubViewport.new()
	view.size = Vector2i(960, 540)
	view.world_2d = World2D.new()
	root.add_child(view)
	view.notify_mouse_entered()
	path = directory.path_join(label + ".json")
	chapter = Nursery.instantiate()
	chapter.campaign_store_path = path
	chapter.audio_enabled = false
	chapter.run_seed = 521
	view.add_child(chapter)
	director = chapter.director
	ui = chapter.ui
	director.set_process(false)
	chapter.player.advance_entrance(chapter.player.get_entrance_duration() + 0.01)
	chapter.player.set_physics_process(false)
	# Keep the production node, signal wiring and director references in place.
	chapter.growth.set_script(DeferredGrowth)
	growth = chapter.growth
	check(director.growth == growth and growth.setup_chapter_with_carry(chapter.player, 1, chapter.session.journey.get_build(), 521), "real chapter growth bound")
	check(growth.add_coins(2000), "synthetic balance for paid-offer assertions")
	published = 0
	defeats = 0
	director.run_failed.connect(func(_reason: String) -> void: defeats += 1)
	director.reward_ready.connect(func(_state: Dictionary) -> void: published += 1)
	growth.settlement_changed.connect(func(state: Dictionary) -> void:
		if director.state == director.State.PREPARING_REWARD:
			check(not director.retry_reward_preparation() and not director.claim_reward(state.families[0].offers[0]) and not director.finish_reward(), "no reentry while publishing")
	)
	await frames()
	await click(ui.proceed_button)

func clear_combat() -> void:
	check(director.state == director.State.COMBAT and not paused, "started combat")
	for step in 120:
		director._process(0.25)
		if director.spawn_queue.is_empty() and director.active_portals.is_empty():
			break
	check(not director.get_active_enemies().is_empty(), "real enemies")
	for actor in director.get_active_enemies().duplicate():
		actor.take_damage(1.0e9, &"controlled_fixture")
	await frames()
	director._process(0)
	check(director.state == director.State.COLLECT, "cleared into collection")
	director._process(3.1)
	await frames()

func verify_error(retryable: bool) -> void:
	check(director.state == director.State.REWARD_ERROR and paused and defeats == 0 and chapter.player.health.current_health > 0, "reward failure does not report a defeat")
	check(ui.flow_panel.is_visible_in_tree() and not ui.replay_button.visible and not ui.retry_save_button.visible and not ui.settlement_screen.visible, "dedicated preparation error screen")
	check(Rect2(Vector2.ZERO, view.size).encloses(ui.flow_panel.get_global_rect()), "error panel inside 960x540")
	check(ui.retry_reward_button.has_focus() if retryable else not ui.retry_reward_button.visible and ui.return_button.has_focus(), "safe default action")
	check(not director.begin_encounter() and not director.begin_boss() and not director.choose_route(&"supply") and not director.choose_route(&"risk") and not director.finish_reward(), "no alternate progression")
	check(not director.claim_reward({}) and not director.purchase_reward({}), "no claim during preparation failure")

func retry(finale: bool) -> void:
	verify_error(true)
	var before := growth.get_snapshot_state()
	var health: float = chapter.player.health.current_health
	var count := published
	check(ui.flow_title.text.contains("首领前") == finale and ui.retry_reward_button.text == "重试整备", "specific preparation label")
	await click(ui.return_button)
	check(ui.confirm_panel.is_visible_in_tree() and ui.cancel_button.has_focus(), "exit requires explicit confirmation")
	ui.retry_reward_requested.emit()
	await key(KEY_ESCAPE)
	director._process(5.0)
	check(ui.retry_reward_button.has_focus() and published == count and growth.get_snapshot_state() == before, "cancel returns with no implicit publication")
	if finale:
		await key(KEY_ENTER)
		verify_error(true)
		check(growth.get_snapshot_state() == before and published == count and chapter.player.health.current_health == health, "second failed attempt preserves purchases, coins and healing")
	await click(ui.retry_reward_button)
	var reward := growth.get_settlement_state()
	check(director.state == director.State.REWARD and published == count + 1 and reward.transaction == before.settlement.generation + 1, "retry publishes one new transaction")
	check(reward.stage_kind == ("boss_prep" if finale else "encounter") and not reward.reward_claimed and not reward.closed, "retry returns to the intended free choice")
	check(growth.coins == before.coins and growth.upgrade_counts == before.upgrade_counts and growth.family_levels == before.family_levels and chapter.player.health.current_health == health, "no replayed purchase, coins or healing")
	check(not director.retry_reward_preparation() and not director.finish_reward() and not director.begin_boss() and growth.get_settlement_state() == reward, "duplicate retry and skipped selection rejected")

func buy_and_finish() -> int:
	var screen: Control = ui.settlement_screen
	if not check(screen.visible and screen.close_button.disabled, "real free choice required"):
		return -1
	var balance := growth.coins
	await key(KEY_ENTER)
	check(growth.coins == balance and growth.settlement_reward_claimed and screen.close_button.has_focus(), "free choice accepted once")
	var paid: Dictionary = screen.current_offers[4]
	await click(screen.offer_buttons[4])
	var spent := growth.coins
	check(spent == balance - paid.cost and not director.purchase_reward(paid) and not director.retry_reward_preparation() and growth.coins == spent, "one paid transaction, no duplicate debit")
	await click(screen.close_button)
	return spent

func route(risk: bool) -> void:
	await fixture("risk" if risk else "supply")
	growth.fail_wave = 1 if risk else 2
	for number in [1, 2]:
		await clear_combat()
		if number == (1 if risk else 2):
			await retry(false)
		await buy_and_finish()
	if not check(director.state == director.State.ROUTE and published == 2, "two separate encounter rewards"):
		return
	growth.fail_finale = 2
	var balance := growth.coins
	if risk:
		await click(ui.risk_button)
		check(growth.coins == balance and director.encounter_index == 2, "risk pays after the third reward")
		growth.fail_wave = 3
		await clear_combat()
		await retry(false)
		var spent := await buy_and_finish()
		check(growth.coins == spent + 35, "risk bonus granted exactly once before retry")
	else:
		chapter.player.health.damage(60)
		var health: float = chapter.player.health.current_health
		await click(ui.supply_button)
		check(growth.coins == balance + 12 and chapter.player.health.current_health == health + 20, "supply coins and healing granted once")
	await retry(true)
	await buy_and_finish()
	check(director.state == director.State.BOSS and is_instance_valid(director.get_active_boss()) and published == (4 if risk else 3) and defeats == 0, "real Boss only after all accepted transactions")

func workshop() -> void:
	await fixture("workshop")
	for pick in [0, 2]:
		await clear_combat()
		await click(ui.settlement_screen.offer_buttons[pick])
		await click(ui.settlement_screen.close_button)
	var before := growth.get_snapshot_state()
	var health: float = chapter.player.health.current_health
	check(health > 0 and ui.supply_button.has_focus() and ui.trail.expanded, "safe route default")
	check(not director.choose_route(&"workshop") and not director.choose_route(&"workshop", "fake") and not director.choose_route(&"risk", "mobility"), "malformed route rejected")
	check(growth.family_levels.ballistics == 2 and growth.family_levels.mobility == 2, "split free choices")
	var preview := growth.route_preview()
	check(preview.current.is_empty() and preview.options[0].evolution == "榴弹协议" and preview.options[2].evolution.is_empty(), "forecast checks family level")
	for size in [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(960, 540)]:
		view.size = size
		await frames()
		await click(ui.workshop_button)
		check(ui.trail.family_nodes[0].has_focus() and ui.trail.family_nodes[0].text.contains("榴弹协议"), "keyboard can inspect actual next evolution")
		check(ui.trail.calibrating and ui.flow_panel.get_global_rect().encloses(ui.trail.get_global_rect()) and Rect2(Vector2.ZERO, view.size).encloses(ui.flow_panel.get_global_rect()), "route fits viewport")
		await key(KEY_DOWN)
		check(ui.trail.family_nodes[1].has_focus(), "keyboard flow through calibrations")
		await key(KEY_ESCAPE)
		check(ui.workshop_button.has_focus() and not ui.trail.calibrating and growth.get_snapshot_state() == before and director.route == &"", "cancel previews without changing any reward")
	await key(KEY_ENTER)
	await click(ui.return_button)
	check(ui.workshop_button.has_focus() and director.state == director.State.ROUTE, "mouse back returns to fork")
	await key(KEY_ENTER)
	growth.fail_finale = 2
	growth.upgrade_applied.connect(func(_label: String) -> void:
		check(not director.choose_route(&"workshop", "ballistics") and not director.choose_route(&"supply") and not growth.calibrate("mobility"), "no duplicate or cross-route grant from signal")
	, CONNECT_ONE_SHOT)
	await key(KEY_ENTER)
	check(director.route == &"workshop" and growth.family_levels == {"ballistics": 3, "mobility": 2, "automation": 1}, "one free specialization")
	check(growth.upgrade_counts == before.upgrade_counts and growth.coins == before.coins and chapter.player.health.current_health == health, "no extra cards, coins or healing")
	await retry(true)
	check(ui.settlement_screen.current_offers[0].label == preview.options[0].evolution, "published offer matches forecast")
	check(growth.family_levels.ballistics == 3 and not growth.calibrate("ballistics"), "retry never awards a second specialization")
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	check(director.state == director.State.BOSS and growth.acquired_evolution_id == "orbital_storm", "third route reaches real Boss with forecast evolution")

func conflict(already_open: bool) -> void:
	await fixture("existing" if already_open else "changed")
	if not already_open:
		growth.fail_wave = 1
		await clear_combat()
		verify_error(true)
	check(growth.prepare_settlement(1), "independent legal publication")
	var offers: Array = growth.get_settlement_state().families[0].offers
	check(growth.claim_free_offer(offers[0]) and growth.purchase_settlement_offer(offers[1]), "existing transaction includes real payment")
	var existing := growth.get_snapshot_state()
	if already_open:
		await clear_combat()
	else:
		await click(ui.retry_reward_button)
	verify_error(false)
	check(not director.retry_reward_preparation() and not director.claim_reward(offers[0]) and not director.purchase_reward(offers[1]) and growth.get_snapshot_state() == existing and published == 0, "conflict preserves the entire independent transaction")
	await click(ui.return_button)
	check(ui.cancel_button.has_focus(), "conflict exit confirms first")
	await click(ui.cancel_button)
	check(growth.get_snapshot_state() == existing and not FileAccess.file_exists(path + ".journey"), "cancelled return does not write")
	await click(ui.return_button)
	await click(ui.confirm_button)
	var saved := Journey.new()
	check(not is_instance_valid(chapter) and view.get_child(0).ui.start_screen.visible, "explicit return reaches tent")
	check(Journal.new(path + ".journey").load_journey(saved) == Journal.LoadResult.LOADED and saved.get_build().coins == existing.coins and saved.to_state().cleared_stage == 0 and saved.get_pending_clear().is_empty(), "only the actual balance checkpointed, no clear")

func finale_conflict() -> void:
	await fixture("finale-conflict")
	for number in 2:
		await clear_combat()
		await buy_and_finish()
	growth.fail_finale = 1
	var prior := growth.coins
	await click(ui.supply_button)
	verify_error(true)
	check(growth.coins == prior + 12 and growth.prepare_chapter_finale(2), "independent valid finale opened during retry")
	var offer: Dictionary = growth.get_settlement_state().families[0].offers[0]
	check(growth.claim_free_offer(offer), "independent finale already claimed")
	var existing := growth.get_snapshot_state()
	await click(ui.retry_reward_button)
	verify_error(false)
	check(growth.get_snapshot_state() == existing and published == 2 and director.get_active_boss() == null, "existing finale not replayed, closed or skipped")
	check(growth.complete_settlement({"transaction": growth.settlement_generation}), "transaction owner can still finish")
	check(not director.retry_reward_preparation() and not director.begin_boss() and growth.coins == prior + 12, "conflict remains blocked after independent closure")

func death_during_retry() -> void:
	await fixture("death")
	growth.fail_wave = 1
	await clear_combat()
	verify_error(true)
	chapter.player.health.damage(10000)
	await frames()
	check(defeats == 1 and director.state == director.State.FAILED and ui.replay_button.visible and not ui.retry_reward_button.visible, "actual death supersedes preparation failure")
	check(not director.retry_reward_preparation() and published == 0, "no retry after actual defeat")

func dispose() -> void:
	paused = false
	for node in view.get_children():
		Support.stop_audio(node.audio)
	view.free()
	await process_frame
	if FileAccess.file_exists(path + ".journey"):
		check(DirAccess.remove_absolute(path + ".journey") == OK, "delete only isolated journal")

func run() -> void:
	directory = "user://reward_retry_" + Crypto.new().generate_random_bytes(16).hex_encode()
	if not check(DirAccess.make_dir_absolute(directory) == OK, "isolated profile"):
		quit(1)
		return
	for variant in [false, true]:
		await route(variant)
		await dispose()
		if failures:
			break
		await conflict(variant)
		await dispose()
		if failures:
			break
	if not failures:
		await workshop()
		await dispose()
	if not failures:
		await finale_conflict()
		await dispose()
	if not failures:
		await death_during_retry()
		await dispose()
	check(DirAccess.remove_absolute(directory) == OK, "isolated profiles cleaned")
	if failures == 0:
		print("TEST PASS: ChapterRewardRetryTest %d" % checks)
	quit(1 if failures else 0)
