extends SceneTree
## The same map and build must not depend on how many FX or UI frames ran.
const Growth = preload("res://scripts/systems/UpgradeSystem.gd")
const Body = preload("res://scripts/actors/Player.gd")

var assertions := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: CampaignOfferSeedTest " + message)

func _initialize() -> void:
	call_deferred("_run")

func _offers(map_seed: int, noise: int, inherited: Dictionary = {}) -> Array:
	var player := Body.new()
	root.add_child(player)
	var growth := Growth.new()
	check(growth.setup_chapter_with_carry(player, 1, {"coins": 140, "inherited_counts": inherited}, map_seed), "valid seeded chapter")
	var result := []
	for stage in [1, 2, 3, 4]:
		for ignored in noise:
			randi()
		var published := growth.prepare_chapter_finale(3) if stage == 4 else growth.prepare_settlement(stage)
		check(published, "real transaction %d" % stage)
		var snapshot: Dictionary = growth.get_settlement_state()
		var ids := []
		for group in snapshot.families:
			var values := []
			for card in group.offers:
				values.append([card.id, card.cost])
			ids.append(values)
		result.append(ids)
		var first: Dictionary = snapshot.families[0].offers[0]
		check(growth.claim_free_offer(first) and growth.complete_settlement(first), "finish real offer")
	growth.free()
	player.free()
	return result

func _run() -> void:
	var seen := []
	for map_seed in [0, 521, 19037, 2147483647, 3982777134]:
		var normal := _offers(map_seed, 0)
		check(normal == _offers(map_seed, 127), "unrelated global rolls changed a seeded shop")
		check(normal[3][0][0][0] == "orbital_storm", "focused progression still qualifies")
		var sparse := _offers(map_seed, 3, {"dash_impact": 4, "dash_cooldown": 4, "drone": 1})
		for stage in 4:
			check(normal[stage][0] == sparse[stage][0], "another family rerolled firepower offers")
			check(sparse[stage][1].size() == 1, "one legal mobility offer")
		seen.append(normal)
	check(seen[0] != seen[1] and seen[1] != seen[2], "distinct maps preserve variety")
	await process_frame
	if failures == 0:
		print("TEST PASS: CampaignOfferSeedTest %d" % assertions)
	quit(1 if failures else 0)
