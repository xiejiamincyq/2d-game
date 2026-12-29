extends SceneTree
## Controlled transactions and a real, controlled-damage chapter. No ordinary-input claims.
const Growth = preload("res://scripts/systems/UpgradeSystem.gd")
const PlayerBody = preload("res://scripts/actors/Player.gd")
const Journey = preload("res://scripts/systems/CampaignJourney.gd")
const Session = preload("res://scripts/systems/CampaignSession.gd")
const SaltScene = preload("res://scenes/campaign/salt_chapter.tscn")
const Damage = preload("res://scripts/components/DamageTypes.gd")
var assertions := 0
var failures := 0

func check(condition: bool, message: String) -> bool:
	assertions += 1
	if not condition:
		failures += 1
		push_error("TEST FAIL: CampaignSettlementExhaustionTest " + message)
	return condition

func _initialize() -> void:
	call_deferred("_run")

func _growth_for(chapter: int, build: Dictionary) -> Node:
	var player := PlayerBody.new()
	root.add_child(player)
	player.set_physics_process(false)
	var growth := Growth.new()
	player.add_child(growth)
	check(growth.setup_chapter_with_carry(player, chapter, build), "valid inherited build refused")
	return growth

func _claim(growth: Node, offer: Dictionary) -> bool:
	if not check(growth.claim_free_offer(offer), "real free selection failed"):
		return false
	return check(growth.complete_settlement(offer), "claimed transaction could not close")

func _dash_stage(session: RefCounted, growth: Node) -> void:
	# First two offers never require a mobility purchase. Any two of the
	# three starting mobility options include an uncapped dash until clear 8.
	for step in [1, 2]:
		if not check(growth.prepare_settlement(step), "ordinary encounter failed"):
			return
		if not _claim(growth, growth.get_settlement_state().families[0].offers[0]):
			return
	if not check(growth.prepare_chapter_finale(2), "pre-Boss selection failed"):
		return
	var selected: Dictionary = {}
	for offer in growth.get_settlement_state().families[1].offers:
		if offer.id in ["dash_cooldown", "dash_impact"]:
			selected = offer
			break
	if not check(not selected.is_empty(), "dash unavailable before both caps") or not _claim(growth, selected):
		return
	var entry: Dictionary = session.journey.get_entry()
	check(session.record_defeat(entry.loop, entry.chapter, growth.coins, growth.upgrade_counts), "controlled receipt rejected")
	check(session.claim_pending(selected.id), "legitimate dash carry rejected")
	check(not session.claim_pending(selected.id), "duplicate carry accepted")

func _clear_encounter(chapter: Node) -> bool:
	var director: Node = chapter.director
	if director.encounter_index == 0:
		chapter.ui.proceed_button.pressed.emit()
	if not check(director.state == director.State.COMBAT and not paused, "ninth chapter could not start encounter"):
		return false
	for step in 120:
		director._process(0.25)
		if director.spawn_queue.is_empty() and director.active_portals.is_empty():
			break
	if not check(not director.get_active_enemies().is_empty(), "real encounter never spawned enemies"):
		return false
	for enemy in director.get_active_enemies().duplicate():
		enemy.take_damage(1e9, &"controlled_fixture")
	await process_frame
	await process_frame
	director._process(0.0)
	check(director.state == director.State.COLLECT, "missing post-combat collection")
	director._process(3.1)
	return check(director.state == director.State.REWARD and chapter.ui.settlement_screen.visible,
		"valid double-dash carry triggered a defeat instead of opening the shop")

func _resume_ninth(chapter: Node) -> void:
	var director: Node = chapter.director
	if not check(chapter.run_loop == 2 and chapter.growth.upgrade_counts == {"dash_cooldown": 4, "dash_impact": 4},
			"saved journey did not resume with both capped dashes in loop 2"):
		return
	chapter.player.advance_entrance(chapter.player.get_entrance_duration() + 0.01)
	check(chapter.ui.proceed_button.has_focus(), "ninth chapter must complete its real entrance")
	director.set_process(false)
	chapter.player.set_physics_process(false)
	paused = true
	var screen: Control = chapter.ui.settlement_screen
	if not await _clear_encounter(chapter):
		return
	var group: Dictionary = chapter.growth.get_settlement_state().families[1]
	if not check(group.offers.size() == 1 and group.offers[0].id == "mine", "last eligible mobility card hidden"):
		return
	screen.offer_buttons[2].pressed.emit()
	check(chapter.player.mine_level == 1, "slot 3 did not unlock spikes")
	screen.close_button.pressed.emit()
	if not await _clear_encounter(chapter):
		return
	check(chapter.growth.get_settlement_state().families[1].offers.size() == 2, "newly unlocked mobility pool did not refill")
	screen.offer_buttons[2].pressed.emit()
	screen.close_button.pressed.emit()
	chapter.ui.supply_button.pressed.emit()
	if not check(screen.current_offers[2].get("id") == "rift_overdrive", "legitimate evolution missing"):
		return
	screen.offer_buttons[2].pressed.emit()
	screen.close_button.pressed.emit()
	if not check(director.state == director.State.BOSS and director.get_active_boss() != null and not paused, "settlement could not advance to Boss"):
		return
	paused = false
	var boss: Node = director.get_active_boss()
	for frame in 360:
		if boss.entrance_resolved:
			break
		await process_frame
	check(boss.entrance_resolved and boss.take_damage(1e9, &"controlled_fixture"), "controlled Boss defeat failed")
	await process_frame
	await process_frame
	check(director.state == director.State.CLEARED and chapter.session.has_pending_clear(), "ninth chapter failed to reach inheritance")
	var fresh := Session.new(chapter.campaign_store_path)
	check(fresh.load() and fresh.claim_pending("mine"), "ninth pending reward did not survive reload")
	check(fresh.journey.get_entry() == {"loop": 2, "chapter": 4}, "ninth clear did not advance")
	check(fresh.journey.get_build().inherited_counts == {"dash_cooldown": 4, "dash_impact": 4, "mine": 1}, "wrong ninth inheritance")

func _old_save_case() -> void:
	var path := "user://settlement_exhaustion_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var suffixes := ["", ".bak", ".tmp", ".journey", ".journey.bak", ".journey.tmp"]
	for suffix in suffixes:
		if not check(not FileAccess.file_exists(path + suffix) and not DirAccess.dir_exists_absolute(path + suffix), "fixture path is not empty"):
			return
	for stage in 8:
		var session := Session.new(path)
		if not check(session.load(), "isolated campaign journal could not reload"):
			break
		var growth := _growth_for(stage % 6 + 1, session.journey.get_build())
		_dash_stage(session, growth)
		growth.player.free()
		if failures > 0:
			break
	if failures == 0:
		var chapter := SaltScene.instantiate()
		chapter.campaign_store_path = path
		chapter.run_seed = 521
		chapter.audio_enabled = false
		root.add_child(chapter)
		await _resume_ninth(chapter)
		paused = false
		chapter.audio.begin_shutdown()
		chapter.free()
		await process_frame
	for suffix in suffixes:
		if FileAccess.file_exists(path + suffix):
			check(DirAccess.remove_absolute(path + suffix) == OK, "owned journal cleanup failed")

func _earn_remaining_ranks() -> Dictionary:
	# No rank injection. For each controlled clear, carry an actual first
	# encounter pick, so its prerequisites were already in the permanent build.
	var catalog := Growth.new()
	var counts := {}
	var total := 0
	for card in catalog.upgrade_pool:
		if card.kind != "evolution":
			counts[card.id] = card.max_rank
			total += int(card.max_rank)
	catalog.free()
	var journey := Journey.new()
	for stage in total:
		var entry := journey.get_entry()
		var growth := _growth_for(entry.chapter, journey.get_build())
		var carry := ""
		for step in [1, 2, 3]:
			var ready: bool = growth.prepare_chapter_finale(2) if step == 3 else growth.prepare_settlement(step)
			if not check(ready, "stage %d shop %d cannot open" % [stage + 1, step]):
				break
			var groups: Array = growth.get_settlement_state().families
			var choice: Dictionary = groups[0].offers[0]
			for group in groups:
				if group.offers[0].kind != "specialization":
					choice = group.offers[0]
					break
			if step == 1:
				carry = choice.id
			if not _claim(growth, choice):
				break
		if failures == 0:
			check(journey.commit_clear(entry.loop, entry.chapter, growth.coins, growth.upgrade_counts, carry),
				"stage %d valid card cannot be carried" % [stage + 1])
		growth.player.free()
		if failures > 0:
			return {}
	check(journey.get_build().inherited_counts == counts, "real first picks did not reach all ordinary caps")
	check(journey.checkpoint_coins(500), "could not seed an affordable max-rank transaction")
	return journey.to_state()

func _all_maxed(family_index: int, maxed_state: Dictionary) -> void:
	var journey := Journey.new()
	check(journey.restore_state(maxed_state), "maxed journey refused")
	var counts: Dictionary = maxed_state.inherited_counts
	var entry := journey.get_entry()
	var growth := _growth_for(entry.chapter, journey.get_build())
	var previous := {}
	for step in [1, 2, 3]:
		if not check(growth.prepare_settlement(step), "maxed encounter must still allow a free selection"):
			growth.player.free()
			return
		var state: Dictionary = growth.get_settlement_state()
		for family in state.families:
			check(family.offers.size() == 1 and family.offers[0].kind == "specialization", "unavailable family must offer a local level")
		var choice: Dictionary = state.families[family_index].offers[0]
		var other: Dictionary = state.families[(family_index + 1) % 3].offers[0]
		check(not growth.complete_settlement(choice) and not growth.purchase_settlement_offer(choice), "free gate bypassed")
		check(not growth.claim_free_offer(previous), "stale or empty transaction accepted")
		check(not growth.claim_free_offer({"transaction": state.transaction, "id": "damage"}), "unoffered card accepted")
		check(growth.claim_free_offer(choice), "specialization rejected")
		var purchased_state: Dictionary = growth.get_settlement_state()
		check(not purchased_state.families[(family_index + 1) % 3].offers[0].affordable, "specialization advertised as a purchase")
		check(not growth.claim_free_offer(other) and not growth.purchase_settlement_offer(other), "second specialization accepted")
		check(not growth.purchase_settlement_offer(choice), "claimed level purchased again")
		check(growth.family_levels[choice.family] == step + 1 and growth.family_levels[other.family] == 1, "incorrect family level")
		var source: StringName = [Damage.PROJECTILE, Damage.DASH, Damage.LASER][family_index]
		check(is_equal_approx(growth.player.get_effective_damage_multiplier(source), pow(1.05, step)), "real damage multiplier did not follow levels")
		check(growth.upgrade_counts == counts and growth.coins == 500, "local level became a permanent card or changed balance")
		check(growth.complete_settlement(choice) and not growth.complete_settlement(choice), "transaction did not close exactly once")
		previous = choice
	if check(growth.prepare_chapter_finale(3), "all-max finale refused"):
		var finale: Dictionary = growth.get_settlement_state()
		var evolution: Dictionary = finale.families[family_index].offers[0]
		var expected: String = ["orbital_storm", "rift_overdrive", "thunder_matrix"][family_index]
		check(evolution.id == expected, "only eligible evolution replaced by a fallback")
		check(not growth.claim_free_offer(previous), "stale specialization accepted in finale")
		check(_claim(growth, evolution) and growth.player.active_build_evolutions.has(expected), "real evolution failed")
		check(journey.commit_clear(entry.loop, entry.chapter, growth.coins, growth.upgrade_counts, ""), "maxed build could not clear without a carry choice")
		check(journey.get_build().inherited_counts == counts and journey.to_state().cleared_stage == maxed_state.cleared_stage + 1, "maxed journey failed to progress cleanly")
	growth.player.free()

func _run() -> void:
	seed(40759)
	await _old_save_case()
	var maxed_state := _earn_remaining_ranks()
	if not maxed_state.is_empty():
		for family_index in 3:
			_all_maxed(family_index, maxed_state)
	await process_frame
	if failures == 0:
		print("TEST PASS: CampaignSettlementExhaustionTest %d" % assertions)
	quit(0 if failures == 0 else 1)
