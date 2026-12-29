extends SceneTree
## Inspect the actual rendered rows as well as the transaction summaries.
const Interface = preload("res://scripts/ui/ChapterRunUI.gd")
const Card = preload("res://scripts/ui/B1ShopCard.gd")
const Icons = preload("res://scripts/ui/B1ShopIcons.gd")
const Growth = preload("res://scripts/systems/UpgradeSystem.gd")
const PlayerBody = preload("res://scripts/actors/Player.gd")
const Definitions = preload("res://scripts/campaign/ChapterRunDefinitions.gd")

var view: SubViewport
var ui: Interface
var growth: Growth
var assertions := 0
var failures := 0
var selected: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: B1ShopPresentationTest " + message)

func _start(counts: Dictionary) -> void:
	if is_instance_valid(growth):
		growth.player.free()
	var player := PlayerBody.new()
	view.add_child(player)
	player.set_physics_process(false)
	growth = Growth.new()
	player.add_child(growth)
	check(growth.setup_chapter_with_carry(player, 1, {"coins": 24, "inherited_counts": counts}, 521), "chapter setup")
	check(growth.prepare_settlement(1), "first encounter")

func _check_catalog() -> void:
	var designs := {}
	for card in growth.upgrade_pool:
		var id := String(card.id)
		var design := str(Icons.TILES.get(id, []))
		check(Icons.TILES.has(id) and not designs.has(design), id + " has its own artwork")
		designs[design] = true
		var texture := Icons.icon(id)
		check(texture == Icons.icon(id) and texture.get_size() == Vector2(16, 16), id + " reusable 16px icon")

func _layout() -> void:
	for frame in 6:
		await process_frame

func _inspect(briefing: String, opening := false, receipt := "") -> void:
	ui.set_encounter_reward(growth.get_settlement_state(), "苗圃外围", briefing, receipt, opening)
	await _layout()
	var screen := ui.settlement_screen
	var panel: Rect2 = screen.panel.get_global_rect()
	var scroll: Rect2 = screen.chapter_scroll.get_global_rect()
	check(Rect2(Vector2.ZERO, view.size).encloses(panel), "shop fits " + str(view.size))
	for pinned: Control in [screen.next_hint, screen.close_button, screen.coin_label]:
		check(panel.encloses(pinned.get_global_rect()) and not scroll.intersects(pinned.get_global_rect()), "pinned guidance")
	for family: Label in screen.family_labels.values():
		var emblem := family.get_child(0) as TextureRect
		var width := family.get_theme_font("font").get_string_size(family.text, HORIZONTAL_ALIGNMENT_LEFT, -1, family.get_theme_font_size("font_size")).x
		check(emblem.get_rect().end.x < (family.size.x - width) * 0.5, "emblem clear of " + family.text)
	for i in 6:
		var card := screen.offer_buttons[i] as Card
		var offer: Dictionary = screen.current_offers[i]
		var bounds := card.get_global_rect()
		check(bounds.encloses(card.body.get_global_rect()), "card content fits " + card.title.text)
		check(card.number.text == str(i + 1) and card.item.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "item slot and pixel filter")
		if not screen.chapter_scroll.get_v_scroll_bar().visible:
			check(scroll.encloses(bounds), "full card " + card.title.text)
		for label: Label in [card.title, card.grade, card.details, card.action, card.price, card.difference]:
			if label.visible:
				check(bounds.encloses(label.get_global_rect()) and label.size.y >= label.get_minimum_size().y, "label bounds " + label.text)
		if offer.is_empty():
			check(card.disabled and not card.grade.visible and not card.price.visible and not card.details.text.is_empty(), "empty slot cleared")
			continue
		check(card.title.text == offer.label and card.details.text == offer.description and card.item.texture == Icons.icon(offer.id), "real item data")
		if offer.kind in ["specialization", "evolution"]:
			check(card.grade.text.contains("仅本关"), "temporary reward")
		else:
			check(card.grade.text.contains("%d/%d" % [offer.rank, offer.max_rank]), "current and maximum rank")
		if offer.sold:
			check(card.disabled and card.action.text == "已获得", "receipt")
			check(card.price.text == ("已支付 %d 金币" % offer.cost if offer.purchased else "免费领取"), "payment channel")
		elif not growth.settlement_reward_claimed:
			check(card.action.text == "免费领取" and (offer.cost == 0 or card.price.text == "另购 %d 金币" % offer.cost), "one free choice")
		elif offer.cost > growth.coins:
			check(card.disabled and card.difference.text == "还差 %d" % (offer.cost - growth.coins), "price difference")
		elif offer.affordable:
			check(not card.disabled and card.difference.text == "购后余 %d" % (growth.coins - offer.cost), "projected balance")

func _click(control: Control) -> void:
	# Route pointer input through the viewport, including the nested labels.
	var at := control.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	view.push_input(move, true)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = at
		click.global_position = at
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		view.push_input(click, true)

func _run() -> void:
	view = SubViewport.new()
	view.size = Vector2i(960, 540)
	view.world_2d = World2D.new()
	root.add_child(view)
	ui = Interface.new()
	view.add_child(ui)
	ui.hide_flow()
	var screen := ui.settlement_screen
	ui.settlement_offer_selected.connect(func(offer: Dictionary) -> void: selected.append(offer))
	view.notify_mouse_entered()
	var next := "下一场   /   孢子植床"
	_start({})
	_check_catalog()
	await _inspect(next, true)
	var free: Dictionary = screen.current_offers[0]
	_click(screen.offer_buttons[0].item)
	check(selected == [free], "icon selects its card exactly once")
	check(growth.claim_free_offer(free), "free claim")
	await _inspect(next, false, free.label)
	var sale: Dictionary = screen.current_offers[4]
	_click(screen.offer_buttons[4].price)
	check(selected == [free], "disabled price ignores pointer input")
	check(growth.add_coins(int(sale.cost) - growth.coins), "exact payment")
	await _inspect(next, false, free.label)
	_click(screen.offer_buttons[4].price)
	check(selected.size() == 2 and selected.back() == screen.current_offers[4], "price selects the right card after funding")
	check(growth.purchase_settlement_offer(sale), "purchase")
	view.size = Vector2i(1280, 720)
	await _inspect(next, false, sale.label)

	var full := {}
	for card in growth.upgrade_pool:
		if card.kind != "evolution" and card.family == "ballistics":
			full[card.id] = card.max_rank
	_start(full)
	await _inspect(next, true)
	check(screen.current_offers[0].kind == "specialization" and screen.current_offers[1].is_empty(), "real exhausted family")

	view.size = Vector2i(960, 540)
	_start({"mine": 1})
	for wave in [1, 2]:
		if wave == 2:
			check(growth.prepare_settlement(2), "next encounter")
		var pick: Dictionary = growth.get_settlement_state().families[1].offers[0]
		check(growth.claim_free_offer(pick) and growth.complete_settlement(pick), "mobility build")
	check(growth.prepare_chapter_finale(2), "boss preparations")
	await _inspect("藤冠守卫   /   " + Definitions.get_definition(1).boss_hint, true)
	check(screen.current_offers[2].id == "rift_overdrive", "long evolution")
	var long_card := screen.offer_buttons[2] as Card
	var tip := long_card._make_custom_tooltip(long_card.tooltip_text) as Label
	check(tip.text == long_card.text and tip.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and tip.custom_minimum_size.x < view.size.x, "wrapped evolution tooltip")
	tip.free()
	# Exercise the overflow path even where the platform font fits four rows.
	screen.set_preview(screen.next_hint.text + "\n" + Definitions.get_definition(1).field_tip)
	await _layout()
	check(screen.chapter_scroll.get_v_scroll_bar().visible, "overflow in the card region only")
	var finish: Rect2 = screen.close_button.get_global_rect()
	var preview: Rect2 = screen.next_hint.get_global_rect()
	screen.chapter_scroll.ensure_control_visible(screen.offer_buttons[5])
	await _layout()
	check(screen.chapter_scroll.scroll_vertical > 0 and screen.chapter_scroll.get_global_rect().encloses(screen.offer_buttons[5].get_global_rect()), "lower card reachable")
	check(screen.close_button.get_global_rect() == finish and screen.next_hint.get_global_rect() == preview, "pinned after scrolling")
	view.free()
	await process_frame
	if failures == 0:
		print("TEST PASS: B1ShopPresentationTest %d" % assertions)
	quit(0 if failures == 0 else 1)
