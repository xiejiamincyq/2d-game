extends SceneTree
## Exercise the chapter UI and the real settlement API, with no disk or external fixtures.
const Interface = preload("res://scripts/ui/ChapterRunUI.gd")
const Growth = preload("res://scripts/systems/UpgradeSystem.gd")
const PlayerBody = preload("res://scripts/actors/Player.gd")
var assertions := 0
var failures := 0
var ui: Node
var screen: Control
var viewport: SubViewport
var selected: Array[Dictionary] = []

func check(condition: bool, message: String) -> bool:
	assertions += 1
	if not condition:
		failures += 1
		push_error("TEST FAIL: CampaignSettlementSlotsTest " + message)
	return condition

func _initialize() -> void:
	call_deferred("_run")

func _shop(counts: Dictionary, coins: int) -> Node:
	var player := PlayerBody.new()
	root.add_child(player)
	player.set_physics_process(false)
	var growth := Growth.new()
	player.add_child(growth)
	check(growth.setup_chapter_with_carry(player, 1, {"coins": coins, "inherited_counts": counts}), "legal carry rejected")
	return growth

func _signal_slot(slot: int) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = KEY_1 + slot
	ui._unhandled_input(event)

func _price_and_visibility() -> void:
	var growth := _shop({}, 27)
	var signals := {"shop": 0, "progression": 0}
	growth.progression_state_changed.connect(func(_state: Dictionary) -> void: signals.progression += 1)
	growth.settlement_changed.connect(func(state: Dictionary) -> void:
		signals.shop += 1
		ui.set_encounter_reward(state, "苗圃外围")
	)
	var initial: String = screen.coin_label.text
	check(growth.prepare_settlement(1), "first shop unavailable")
	check(not screen.visible and screen.coin_label.text == initial, "invisible shop refreshed controls")
	ui.show_settlement()
	ui.set_encounter_reward(growth.get_settlement_state(), "苗圃外围")
	check(screen.coin_label.text.contains("27") and screen.coin_label.text.contains("免费"), "first unaffordable shop does not explain the free selection")
	for slot in 6:
		var offer: Dictionary = screen.current_offers[slot]
		var button: Button = screen.offer_buttons[slot]
		check(not button.disabled and button.text.contains("免费领取") and button.text.contains("%d 金币" % offer.cost), "free choice hides its price")
	var free: Dictionary = screen.current_offers[0]
	check(growth.claim_free_offer(free), "free choice refused")
	check(screen.coin_label.text.contains("保留") and not screen.close_button.disabled, "cannot tell that unspent money carries over")
	check(not screen.hint_label.text.contains("可追加购买") and screen.hint_label.text.contains("完成整备"), "zero affordable cards should not invite spending")
	for slot in range(1, 6):
		var cost: int = screen.current_offers[slot].cost
		var button: Button = screen.offer_buttons[slot]
		check(button.disabled and button.text.contains("%d 金币" % cost) and button.text.contains("还差 %d" % (cost - 27)), "unaffordable price or shortfall hidden")
	var purchase: Dictionary = screen.current_offers[1]
	check(growth.add_coins(purchase.cost - 27), "coin credit failed")
	check(not screen.offer_buttons[1].disabled and not screen.offer_buttons[1].text.contains("还差"), "new balance did not unlock exact-cost purchase")
	check(growth.purchase_settlement_offer(purchase) and growth.coins == 0, "exact-cost card not charged once")
	check(not growth.purchase_settlement_offer(purchase), "duplicate charged twice")
	check(growth.complete_settlement(free), "cannot close after the free pick")
	ui.hide_settlement()
	var published: int = signals.shop
	var progression: int = signals.progression
	for coin in 10:
		check(growth.add_coins(1), "post-shop pickup refused")
	check(growth.spend_coins(2) and growth.coins == 8 and signals.progression == progression + 11, "closed shop blocked gameplay balance updates")
	check(signals.shop == published, "closed shop rebuilt offers on coin changes")
	check(growth.prepare_settlement(2), "second shop unavailable")
	ui.show_settlement()
	check(screen.current_state.coins == 8 and screen.current_state.wave == 2, "hidden settlement failed to publish latest state on show")
	ui.hide_settlement()
	growth.player.free()

func _check_keys(state: Dictionary) -> void:
	selected.clear()
	if not check(screen.current_offers.size() == 6 and screen.offer_buttons.size() == 6, "slots were compacted across families"):
		return
	for slot in 6:
		var group: Dictionary = state.families[slot / 2]
		var button: Button = screen.offer_buttons[slot]
		var before := selected.size()
		_signal_slot(slot)
		if slot % 2 >= group.offers.size():
			button.pressed.emit()
			check(screen.current_offers[slot].is_empty() and button.disabled and button.visible, "missing slot became a fabricated offer")
			check(not button.text.is_empty() and button.tooltip_text == button.text, "missing slot kept stale card copy")
			check(selected.size() == before, "unavailable slot emitted a transaction")
		else:
			var offer: Dictionary = group.offers[slot % 2]
			check(button.text.begins_with("%d. " % (slot + 1)) and button.get_parent() == screen.family_labels[group.id].get_parent(), "wrong number or visual column")
			check(selected.size() == before + 1 and selected.back() == offer and screen.current_offers[slot] == offer, "shortcut bound to another offer")
	ui.hide_settlement()
	var count := selected.size()
	_signal_slot(0)
	screen.offer_buttons[0].pressed.emit()
	check(selected.size() == count, "a hidden shop emitted a selection")

func _show(growth: Node) -> Dictionary:
	if not check(growth.prepare_settlement(1), "sparse legal pool prevented settlement"):
		return {}
	var state: Dictionary = growth.get_settlement_state()
	ui.set_encounter_reward(state, "受控整备")
	ui.show_settlement()
	ui.set_encounter_reward(state, "受控整备")
	return state

func _sparse_columns(remaining: Array) -> void:
	var catalog := Growth.new()
	var counts := {}
	var to_reduce := remaining.duplicate()
	for card in catalog.upgrade_pool:
		if card.kind == "evolution":
			continue
		var family: int = Growth.FAMILY_IDS.find(card.family)
		var rank := int(card.max_rank)
		if to_reduce[family] > 0:
			to_reduce[family] -= 1
			rank -= 1
		if rank > 0:
			counts[card.id] = rank
	catalog.free()
	var growth := _shop(counts, 500)
	var state := _show(growth)
	if not state.is_empty():
		for index in 3:
			var cards: Array = state.families[index].offers
			check(cards.size() == maxi(1, remaining[index]), "unexpected number of live cards")
			check((cards[0].kind == "specialization") == (remaining[index] == 0), "specialization replaced a real card")
			if remaining[index] < 2:
				check(screen.offer_buttons[index * 2 + 1].text.contains("满级"), "vacant slot does not explain the rank cap")
		_check_keys(state)
	growth.player.free()

func _locked_support() -> void:
	var growth := _shop({"dash_cooldown": 4, "dash_impact": 4}, 500)
	var state := _show(growth)
	if not state.is_empty():
		check(screen.offer_buttons[3].text.contains("静滞地刺"), "missing prerequisite not explained")
		_check_keys(state)
		var first: Dictionary = state.families[1].offers[0]
		check(growth.claim_free_offer(first), "unlocking final starter failed")
		ui.set_encounter_reward(growth.get_settlement_state(), "受控整备")
		ui.show_settlement()
		check(screen.offer_buttons[3].disabled and screen.offer_buttons[3].text.contains("下次"), "unlocked card rerolled or stale locked message retained")
		ui.hide_settlement()
	growth.player.free()

func _push(code: Key, down: bool, shift := false, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	event.shift_pressed = shift
	event.echo = echo
	viewport.push_input(event, true)

func _key(code: Key, shift := false) -> void:
	_push(code, true, shift)
	await process_frame
	_push(code, false, shift)
	await process_frame
	await process_frame

func _focus_cycle(paid: bool) -> void:
	var growth := _shop({"dash_cooldown": 4, "dash_impact": 4} if paid else {}, 500 if paid else 24)
	selected.clear()
	var apply := func(offer: Dictionary) -> void:
		if growth.settlement_reward_claimed:
			check(growth.purchase_settlement_offer(offer), "valid paid transaction")
		else:
			check(growth.claim_free_offer(offer), "valid free transaction")
	ui.settlement_offer_selected.connect(apply)
	growth.settlement_changed.connect(func(state: Dictionary) -> void: ui.set_encounter_reward(state, "苗圃外围"))
	var initial := _show(growth)
	var finish := func() -> void:
		check(growth.complete_settlement(initial), "explicit finish only")
		ui.hide_settlement()
	ui.settlement_close_requested.connect(finish)
	await process_frame
	await process_frame
	check(screen.offer_buttons[0].has_focus(), "first free choice focused")
	for slot in ([1, 2, 4, 5, 0] if paid else [1, 2, 3, 4, 5, 0]):
		await _key(KEY_TAB)
		check(screen.offer_buttons[slot].has_focus(), "Tab skips unavailable slots and the underlying HUD")
	await _key(KEY_TAB, true)
	check(screen.offer_buttons[5].has_focus(), "reverse Tab wraps to last offer")
	await _key(KEY_TAB)
	await _key(KEY_RIGHT)
	check(screen.offer_buttons[2].has_focus(), "right reaches the next family")
	await _key(KEY_LEFT)
	check(screen.offer_buttons[0].has_focus(), "left returns to first family")
	if not paid:
		await _key(KEY_DOWN)
		check(screen.offer_buttons[1].has_focus(), "down reaches second row")
		await _key(KEY_UP)
		check(screen.offer_buttons[0].has_focus(), "up returns to first row")
		_push(KEY_SPACE, true)
		await process_frame
		_push(KEY_SPACE, true, false, true)
		await process_frame
		_push(KEY_SPACE, false)
		await process_frame
		await process_frame
		check(selected.size() == 1 and growth.coins == 24 and screen.visible and screen.close_button.has_focus(), "held Space and release cannot close or buy")
		for code in [KEY_TAB, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
			await _key(code, code == KEY_TAB)
			check(screen.close_button.has_focus(), "only finish reachable on insufficient funds")
		await _key(KEY_TAB)
		check(screen.close_button.has_focus(), "Tab cannot select HUD mute after free claim")
	else:
		await _key(KEY_4)
		check(selected.is_empty(), "empty numeric slot stays inert")
		# A number key claims a different offer while Space is still down.
		# The old free card must not become a paid click on release.
		screen.offer_buttons[0].grab_focus()
		_push(KEY_SPACE, true)
		await process_frame
		_push(KEY_3, true)
		_push(KEY_3, false)
		_push(KEY_SPACE, false)
		await process_frame
		await process_frame
		check(selected.size() == 1 and selected[0].id == "mine" and growth.coins == 500, "number key preserves sparse slot identity without spending on Space release")
		check(screen.visible and not growth.settlement_closed and screen.close_button.has_focus(), "Space release leaves time for optional purchases")
		await _key(KEY_TAB)
		check(screen.offer_buttons[0].has_focus(), "Tab from finish reaches a paid offer")
		var cost: int = screen.current_offers[0].cost
		await _key(KEY_ENTER)
		check(selected.size() == 2 and growth.coins == 500 - cost and screen.close_button.has_focus(), "keyboard purchase returns to finish")
		await _key(KEY_TAB)
		check(screen.offer_buttons[1].has_focus(), "sold offers drop out of focus order")
		var button: Button = screen.offer_buttons[4]
		var point := button.get_global_rect().get_center()
		for down in [true, false]:
			var event := InputEventMouseButton.new()
			event.position = point
			event.pressed = down
			event.button_index = MOUSE_BUTTON_LEFT
			viewport.push_input(event, true)
			await process_frame
		await process_frame
		check(selected.size() == 3 and selected.back().id == "drone" and growth.coins == 500 - cost - selected.back().cost and screen.close_button.has_focus(), "mouse purchase returns to finish")
	await _key(KEY_ENTER)
	check(growth.settlement_closed and not screen.visible, "explicit Enter closes the shop")
	ui.settlement_offer_selected.disconnect(apply)
	ui.settlement_close_requested.disconnect(finish)
	growth.player.free()

func _final_shop_hints(balance: int, split: bool) -> void:
	var growth := _shop({}, balance)
	for wave in [1, 2]:
		check(growth.prepare_settlement(wave), "real shop before the finale")
		var family := 1 if wave == 2 and split else 0
		var free: Dictionary = growth.get_settlement_state().families[family].offers[0]
		check(growth.claim_free_offer(free) and growth.complete_settlement(free), "build before Boss shop")
	check(growth.prepare_chapter_finale(2), "Boss shop offered")
	var state: Dictionary = growth.get_settlement_state()
	ui.set_encounter_reward(state, "首领前整备", "", "", true)
	var title: Label = screen.family_labels["ballistics"]
	check(screen.hint_label.text.contains("进入整备前"), "qualification timing is explicit")
	var first: Dictionary = state.families[0].offers[0]
	if split:
		check(first.kind != "evolution" and growth.claim_free_offer(first), "split choices before final reward")
		ui.set_encounter_reward(growth.get_settlement_state(), "首领前整备")
		check(title.text.contains("3级") and not title.text.contains("进化可选") and not title.text.contains("进化就绪"), "third level at finale does not repopulate offers")
	else:
		check(first.id == "orbital_storm" and first.cost == 186 and title.text.contains("进化可选"), "evolution is free even when unaffordable")
		check(growth.claim_free_offer(state.families[0].offers[1]), "free ordinary card instead")
		ui.set_encounter_reward(growth.get_settlement_state(), "首领前整备")
		if balance < first.cost:
			check(screen.offer_buttons[0].disabled and title.text.contains("进化还差 %d 金币" % (first.cost - balance)) and not title.text.contains("进化可选"), "evolution caption agrees with disabled card and live price")
			check(not growth.purchase_settlement_offer(first) and growth.coins == balance, "insufficient funds stay rejected")
		else:
			check(not screen.offer_buttons[0].disabled and title.text.contains("进化可选"), "paid evolution available at exact price")
			check(growth.purchase_settlement_offer(first), "buy evolution")
			ui.set_encounter_reward(growth.get_settlement_state(), "首领前整备")
			check(title.text.contains("已进化") and screen.offer_buttons[0].disabled and growth.coins == balance - first.cost, "paid evolution now unavailable")
	check(growth.complete_settlement(first), "close finale")
	ui.hide_settlement()
	growth.player.free()

func _run() -> void:
	seed(1863)
	viewport = SubViewport.new()
	viewport.size = Vector2i(960, 540)
	root.add_child(viewport)
	viewport.notify_mouse_entered()
	ui = Interface.new()
	viewport.add_child(ui)
	ui.hide_flow()
	screen = ui.settlement_screen
	ui.settlement_offer_selected.connect(func(offer: Dictionary) -> void: selected.append(offer))
	_price_and_visibility()
	_locked_support()
	for remaining in [[0, 1, 2], [1, 2, 0], [2, 0, 1], [0, 0, 0], [2, 2, 2]]:
		_sparse_columns(remaining)
	await process_frame
	await _focus_cycle(false)
	await _focus_cycle(true)
	_final_shop_hints(72, false)
	_final_shop_hints(186, false)
	_final_shop_hints(72, true)
	viewport.free()
	await process_frame
	if failures == 0:
		print("TEST PASS: CampaignSettlementSlotsTest %d" % assertions)
	quit(0 if failures == 0 else 1)
