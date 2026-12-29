extends SceneTree
## External GPU driver for a frozen --main-pack. No project or test fixtures required.
## Usage: --main-pack game.pck --script <absolute script> -- <new absolute output> <PCK SHA256>

const Main = preload("res://scenes/Main.tscn")
const Journey = preload("res://scripts/systems/CampaignJourney.gd")
const Journal = preload("res://scripts/systems/CampaignJourneyStore.gd")
const Growth = preload("res://scripts/systems/UpgradeSystem.gd")
const Player = preload("res://scripts/actors/Player.gd")
const ChapterUI = preload("res://scripts/ui/ChapterRunUI.gd")
const SIZES := [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]
const DASH := {"dash_cooldown": 4, "dash_impact": 4}
const REQUIRED := [
	"new-cover", "regions", "briefing", "route", "workshop", "calibrated", "guide-engineering", "recovery-blocked", "recovery-preview", "restored-cover",
	"guide-inherited", "guide-one-prerequisite", "carry-pending", "carry-preview", "carry-saved",
	"shop-first", "shop-first-claimed", "shop-sparse", "shop-sparse-claimed",
]

var output := ""
var sandbox := ""
var view: SubViewport
var checks := 0
var failures: Array[String] = []
var captures: Array[Dictionary] = []
var actions: Array[Dictionary] = []
var observations: Array[Dictionary] = []
var owned: Array[String] = []
var archives: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		var detail := ("%d: " % view.size.x if is_instance_valid(view) else "") + message
		failures.append(detail)
		push_error("TEST FAIL: VerifyJourneyScreens " + detail)
	return ok

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not check(args.size() == 2 and args[0].is_absolute_path() and not args[0].contains("://") and args[1].length() == 64 and args[1].is_valid_hex_number(false), "require a new absolute evidence path and PCK SHA256"):
		quit(1)
		return
	var sha := args[1].to_lower()
	var engine_args := OS.get_cmdline_args()
	var index := engine_args.find("--main-pack")
	# Godot may consume --main-pack before exposing CLI arguments. The launcher
	# verifies the PCK externally or also supplies its absolute path here.
	var pack := engine_args[index + 1] if index >= 0 and index + 1 < engine_args.size() else OS.get_environment("VERIFY_JOURNEY_PCK")
	if not pack.is_empty():
		check(FileAccess.get_sha256(pack) == sha, "PCK hash before execution")
	check(DisplayServer.get_name() != "headless" and not RenderingServer.get_video_adapter_name().is_empty(), "real graphics adapter required")
	check(FileAccess.file_exists("res://scripts/Main.gdc") and not ResourceLoader.exists("res://scripts/art/VerifyEndlessPackedViews.gd") and not ResourceLoader.exists("res://scripts/tests/fixtures/LegacyWaveMain.gd"), "compiled production pack required")
	output = args[0].replace("\\", "/").simplify_path().trim_suffix("/")
	if not failures.is_empty() or not check(DirAccess.make_dir_recursive_absolute(output.get_base_dir()) == OK and DirAccess.make_dir_absolute(output) == OK, "refuse an existing or unwritable evidence directory"):
		quit(1)
		return
	sandbox = "user://journey_gpu_" + Crypto.new().generate_random_bytes(16).hex_encode()
	if not check(DirAccess.make_dir_absolute(sandbox) == OK, "exclusive synthetic profiles directory"):
		quit(1)
		return
	for extent in SIZES:
		view = SubViewport.new()
		view.size = extent
		view.world_2d = World2D.new()
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		view.notify_mouse_entered()
		var stem := sandbox.path_join(str(extent.x))
		await fresh(stem + "-new")
		await clear_view()
		if failures.is_empty():
			await route(stem + "-route")
			await clear_view()
		if failures.is_empty():
			await recovery(stem + "-pending")
			await clear_view()
		if failures.is_empty():
			await shop(stem + "-first", false)
			await clear_view()
		if failures.is_empty():
			await shop(stem + "-sparse", true)
			await clear_view()
		var remaining := REQUIRED.duplicate()
		for item in captures:
			if item.width == extent.x:
				remaining.erase(item.state)
		check(remaining.is_empty(), "missing captures: " + ", ".join(remaining))
		view.free()
		if not failures.is_empty():
			break
	for path in owned:
		if FileAccess.file_exists(path):
			check(DirAccess.remove_absolute(path) == OK, "remove owned synthetic file " + path.get_file())
	for directory in archives:
		check(DirAccess.remove_absolute(directory) == OK, "remove empty owned archive")
	check(DirAccess.remove_absolute(sandbox) == OK, "synthetic profiles removed without recursive deletion")
	if not pack.is_empty():
		check(FileAccess.get_sha256(pack) == sha, "PCK hash after execution")
	var file := FileAccess.open(output.path_join("report.json"), FileAccess.WRITE)
	if check(file != null, "write report"):
		file.store_string(JSON.stringify({
			"passed": failures.is_empty(), "checks": checks, "failures": failures,
			"pck_sha256": sha, "pck_hash_checked_in_driver": not pack.is_empty(),
			"driver_sha256": FileAccess.get_sha256(get_script().resource_path),
			"adapter": RenderingServer.get_video_adapter_name(), "driver": RenderingServer.get_current_rendering_driver_name(),
			"captures": captures, "actions": actions, "observations": observations,
			"scope": "Compiled PCK GPU subviewports. Godot mouse/key events, synthetic profiles only. Real Main to chapter pending claim. Route checks use a live chapter with controlled lethal hits before real reward choices. First shops use standalone production Player + UpgradeSystem + chapter UI with 24 coins added, without combat or director. Not human input or playthrough evidence.",
		}, "\t"))
		file.flush()
		if file.get_error() != OK:
			check(false, "flush report")
		file.close()
	if failures.is_empty():
		print("Journey captures: %d" % captures.size())
		print("TEST PASS: VerifyJourneyScreens %d" % checks)
	quit(0 if failures.is_empty() else 1)

func settle() -> void:
	for frame in 4:
		await process_frame

func clear_view() -> void:
	for node in view.get_children():
		if "audio" in node and is_instance_valid(node.audio):
			node.audio.begin_shutdown()
			var deadline := Time.get_ticks_msec() + 2000
			while not node.audio.is_shutdown_complete() and Time.get_ticks_msec() < deadline:
				await process_frame
			check(node.audio.is_shutdown_complete(), "scene audio drained")
		node.free()
	paused = false
	await process_frame

func in_bounds(control: Control) -> bool:
	return control.is_visible_in_tree() and control.size.x > 0 and control.size.y > 0 and Rect2(Vector2.ZERO, Vector2(view.size)).encloses(control.get_global_rect())

func capture(label: String, controls: Array) -> void:
	await settle()
	await RenderingServer.frame_post_draw
	var data: Array[Dictionary] = []
	for control: Control in controls:
		check(in_bounds(control), label + " viewport bounds " + str(control.name))
		var rect := control.get_global_rect()
		var entry := {"rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y]}
		if control is Label or control is Button:
			entry.text = control.text
		data.append(entry)
	var path := output.path_join("%s-%dx%d.png" % [label, view.size.x, view.size.y])
	var pixels := view.get_texture().get_image()
	if check(pixels != null and pixels.get_size() == view.size and has_contrast(pixels) and not FileAccess.file_exists(path) and pixels.save_png(path) == OK, label + " GPU pixels"):
		captures.append({"file": path, "sha256": FileAccess.get_sha256(path), "width": view.size.x, "height": view.size.y, "state": label, "controls": data})

func has_contrast(pixels: Image) -> bool:
	var base := pixels.get_pixel(0, 0).get_luminance()
	for x in range(0, view.size.x, 32):
		for y in range(0, view.size.y, 32):
			if absf(base - pixels.get_pixel(x, y).get_luminance()) > 0.2:
				return true
	return false

func click(button: Button) -> void:
	if not check(in_bounds(button) and not button.disabled, "clickable target " + button.text):
		return
	var at := button.get_global_rect().get_center()
	actions.append({"width": view.size.x, "click": button.text, "at": [at.x, at.y]})
	var pointer := InputEventMouseMotion.new()
	pointer.position = at
	pointer.global_position = at
	view.push_input(pointer, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		view.push_input(event, true)
	await settle()

func key(code: Key, popup: Window = null) -> void:
	actions.append({"width": view.size.x, "key": OS.get_keycode_string(code), "popup": popup != null})
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		if popup != null:
			event.window_id = popup.get_window_id()
			Input.parse_input_event(event)
		else:
			view.push_input(event, true)
	await settle()

func enter_tent(path: String) -> Node:
	var main: Node = Main.instantiate()
	main.campaign_store_path = path
	main.journey_store_path = path + ".journey"
	main.audio_enabled = false
	view.add_child(main)
	await settle()
	check(main.campaign_session.campaign_path == path and main.campaign_session.journey_path == path + ".journey", "isolated Main session")
	return main

func fresh(path: String) -> void:
	var files := DirAccess.get_files_at(sandbox)
	var main: Node = await enter_tent(path)
	var menu: Control = main.ui.start_screen
	var version := str(ProjectSettings.get_setting("application/config/version"))
	check(menu._kicker.text.contains(version) and main.get_window().title.contains(version), "menu and window match the running build")
	var panel := menu.cover_panel.get_theme_stylebox("panel") as StyleBoxFlat
	check(panel != null and panel.bg_color.is_equal_approx(Color("180829")), "opaque plum menu surface")
	check(panel != null and panel.border_color.is_equal_approx(Color("b996da")) and panel.border_width_left >= 3, "cover uses the shared B1 pixel border")
	check(main.campaign_storage_ok and menu.start_button.text.contains("开始旅程") and menu.start_button.has_focus(), "new player primary action")
	check(menu._cover_notice.text.contains("继承") and menu._cover_notice.text.contains("金币") and menu._cover_notice.text.contains("下一轮"), "onboarding explains carry, currency and loops")
	await capture("new-cover", menu.get_active_controls() + [menu._cover_notice])
	await click(menu.regions_button)
	await click(menu.chapter_buttons[5])
	check(menu.launch_button.disabled and menu.selected_chapter == 6, "inspect locked region without unlocking it")
	await capture("regions", menu.get_active_controls())
	await click(menu.back_button)
	await click(menu.journal_button)
	if not check(menu.page == menu.Page.JOURNAL and menu.back_button.has_focus(), "open field guide"):
		return
	var guide: Control = menu.journal
	check(guide.summary.text.contains("尚未继承") and guide.family == "ballistics", "zero inherited state")
	for tab in 3:
		await key(KEY_TAB)
	if not check(guide.tabs[2].has_focus(), "keyboard reaches engineering tab"):
		return
	await key(KEY_ENTER)
	if not check(guide.family == "automation", "keyboard activates engineering"):
		return
	await inspect_card(guide, "雷网矩阵")
	check(guide.selection.id == "thunder_matrix" and guide.rule.text.contains("无人机部署") and guide.rule.text.contains("电弧启动器") and not guide.rule.text.contains("已有") and guide.rule.text.contains("不继承"), "two unmet prerequisites and temporary evolution")
	await capture("guide-engineering", menu.get_active_controls())
	await key(KEY_ESCAPE)
	check(menu.page == menu.Page.COVER and menu.start_button.has_focus() and DirAccess.get_files_at(sandbox) == files, "read-only guide and Esc")

func route(path: String) -> void:
	var chapter: Node = preload("res://scenes/campaign/nursery_chapter.tscn").instantiate()
	chapter.campaign_store_path = path
	chapter.run_seed = 521
	chapter.audio_enabled = false
	view.add_child(chapter)
	var director: Node = chapter.director
	var ui: Node = chapter.ui
	chapter.player.advance_entrance(2.0)
	chapter.player.set_physics_process(false)
	director.set_process(false)
	await capture("briefing", [ui.flow_panel, ui.trail, ui.flow_description, ui.proceed_button, ui.details_button, ui.return_button])
	await click(ui.proceed_button)
	var screen: Control = ui.settlement_screen
	for pick in [0, 2]:
		if not check(director.state == director.State.COMBAT and not paused, "enter encounter"):
			return
		for step in 120:
			director._process(0.25)
			if director.spawn_queue.is_empty() and director.active_portals.is_empty():
				break
		for enemy in director.get_active_enemies().duplicate():
			enemy.take_damage(1e9, &"controlled_fixture")
		await settle()
		director._process(0)
		director._process(3.1)
		await settle()
		if not check(director.state == director.State.REWARD and paused, "real encounter reward"):
			return
		await click(screen.offer_buttons[pick])
		await click(screen.close_button)
	if not check(director.state == director.State.ROUTE and ui.supply_button.has_focus(), "safe route focus"):
		return
	await capture("route", [ui.flow_panel, ui.trail, ui.flow_description, ui.return_button] + ui.trail.nodes)
	await click(ui.workshop_button)
	await capture("workshop", [ui.flow_panel, ui.trail, ui.flow_description, ui.return_button] + ui.trail.family_nodes)
	check(ui.trail.family_nodes[0].text.contains("榴弹协议"), "forecast evolution")
	await key(KEY_ENTER)
	check(director.route == &"workshop" and screen.current_offers[0].id == "orbital_storm", "actual evolution after calibration")
	await capture("calibrated", [screen.panel, screen.offer_buttons[0], screen.close_button])
	check(not FileAccess.file_exists(path + ".journey"), "no implicit save while choosing route")

func inspect_card(guide: Control, title: String) -> void:
	for card: Button in guide.cards:
		if card.visible and card.text.contains(title):
			await click(card)
			return
	check(false, "missing guide card " + title)

func write_journal(path: String, journey: Journey) -> bool:
	var journal := Journal.new(path)
	if not check(journal.load_journey(Journey.new()) == Journal.LoadResult.MISSING and journal.save_journey(journey), "write validated synthetic journal"):
		return false
	owned.append(path)
	return true

func recovery(path: String) -> void:
	var source := Journey.new()
	if not check(source.commit_clear(1, 1, 0, {"drone": 1}, "drone") and source.begin_pending_clear(1, 2, 24, {"drone": 2}), "legal inherited and pending states"):
		return
	var save := path + ".journey"
	if not write_journal(save + ".bak", source):
		return
	var damaged := FileAccess.open(save, FileAccess.WRITE)
	if not check(damaged != null, "create controlled corrupt primary"):
		return
	damaged.store_string("{truncated")
	damaged.close()
	owned.append(save)
	var before := Journal.file_hashes(save)
	var main: Node = await enter_tent(path)
	var menu: Control = main.ui.start_screen
	if not check(not main.campaign_storage_ok and menu.start_button.disabled and menu.recovery_button.visible, "block play until explicit recovery"):
		return
	await capture("recovery-blocked", menu.get_active_controls() + [menu._cover_notice])
	await click(menu.recovery_button)
	var panel: Control = menu.recovery
	if not check(menu.page == menu.Page.RECOVERY and menu.back_button.has_focus() and panel.confirm.visible, "recovery screen defaults to Back"):
		return
	for token in ["备份", "第 1 轮第 2 关", "24 金币", "待领取通关继承", "修改时间"]:
		check(panel.preview.text.contains(token), "backup preview " + token)
	await capture("recovery-preview", menu.get_active_controls())
	await key(KEY_ESCAPE)
	check(menu.page == menu.Page.COVER and menu.start_button.disabled and before == Journal.file_hashes(save) and DirAccess.get_directories_at(sandbox).size() == archives.size(), "Esc writes nothing and retains lockout")
	await click(menu.recovery_button)
	if not check(before == Journal.file_hashes(save) and panel.confirm.text.contains("恢复备份"), "reopened backup awaits consent"):
		return
	await click(panel.confirm)
	var dirs: Array[String] = []
	for folder in DirAccess.get_directories_at(sandbox):
		if folder.begins_with(save.get_file() + ".recovery-"):
			dirs.append(folder)
	if not check(dirs.size() == 1, "one archive within synthetic profiles"):
		return
	var archive := sandbox.path_join(dirs[0])
	archives.append(archive)
	for role in ["primary", "backup"]:
		var original := archive.path_join(role + ".json")
		if check(FileAccess.get_sha256(original) == before[role], "preserved " + role):
			owned.append(original)
	var restored := Journal.file_hashes(save)
	if not check(menu.page == menu.Page.COVER and main.campaign_storage_ok and main.campaign_session.journey.to_state() == source.to_state() and restored.primary == before.backup and restored.backup == before.backup, "explicit restore preserves pending receipt and files"):
		return
	check(menu.start_button.text.contains("领取通关继承") and not menu.start_button.disabled, "pending claim is the primary action")
	await capture("restored-cover", menu.get_active_controls() + [menu._cover_notice])
	await click(menu.journal_button)
	if not check(menu.page == menu.Page.JOURNAL, "open inherited guide"):
		return
	var guide: Control = menu.journal
	await inspect_card(guide, "雷网矩阵")
	check(guide.rule.text.contains("无人机部署（已有）") and guide.rule.text.contains("电弧启动器") and not guide.rule.text.contains("电弧启动器（已有）"), "distinguish inherited and missing prerequisites")
	await capture("guide-one-prerequisite", menu.get_active_controls())
	await inspect_card(guide, "无人机部署")
	check(guide.selection.id == "drone" and guide.heading.text.contains("已继承 1/4") and guide.summary.text.contains("已继承 1 项，共 1 级"), "restored inherited card and total")
	await capture("guide-inherited", menu.get_active_controls())
	await click(menu.back_button)
	await click(menu.start_button)
	if not check(not is_instance_valid(main) and view.get_child_count() == 1, "real Main to pending chapter transition"):
		return
	var chapter := view.get_child(0)
	var ui: Node = chapter.ui
	if not check(chapter.session.has_pending_clear() and chapter.player == null and ui.carry_selector.item_count == 2 and ui.carry_selector.has_focus(), "resume directly to pending claim"):
		return
	await capture("carry-pending", [ui.flow_panel, ui.flow_title, ui.flow_description, ui.carry_selector, ui.carry_hint, ui.next_button, ui.replay_button, ui.return_button])
	if not await preview(ui):
		return
	await capture("carry-preview", [ui.confirm_panel, ui.confirm_title, ui.confirm_description, ui.cancel_button, ui.confirm_button])
	await key(KEY_ESCAPE)
	check(ui.carry_selector.has_focus() and ui.carry_selector.selected == 0 and chapter.session.has_pending_clear() and Journal.file_hashes(save) == restored, "cancel preview without spending")
	if not await preview(ui) or not check(Journal.file_hashes(save) == restored, "reopened preview still read-only"):
		return
	await click(ui.confirm_button)
	var saved := Journey.new()
	check(source.finalize_pending_clear("drone") and Journal.new(save).load_journey(saved) == Journal.LoadResult.LOADED and saved.to_state() == source.to_state(), "exact one-rank award survives disk reload")
	check(chapter.clear_saved and not chapter.session.has_pending_clear() and ui.next_button.has_focus() and not ui.replay_button.disabled and not ui.return_button.disabled and ui.flow_description.text.contains("已继承至 2 级"), "post-claim navigation and result")
	await capture("carry-saved", [ui.flow_panel, ui.flow_title, ui.flow_description, ui.next_button, ui.replay_button, ui.return_button])
	observations.append({"width": view.size.x, "before_restore": before, "after_restore": restored, "after_claim": saved.to_state()})

func preview(ui: Node) -> bool:
	var selector: OptionButton = ui.carry_selector
	await click(selector)
	var popup := selector.get_popup()
	if not check(popup.visible, "real carry menu opens"):
		return false
	for step in 3:
		if popup.get_focused_item() == 1:
			break
		await key(KEY_DOWN, popup)
	if not check(popup.get_focused_item() == 1, "keyboard selects drone option"):
		return false
	await key(KEY_ENTER, popup)
	if not check(not popup.visible and ui.confirm_panel.is_visible_in_tree() and ui.cancel_button.has_focus(), "preview opens with cancel focus"):
		return false
	return check(ui.confirm_title.text.contains("无人机部署") and ui.confirm_description.text.contains("1 → 2") and ui.confirm_description.text.contains("无人机 +1") and ui.next_button.disabled and ui.return_button.disabled and ui.replay_button.disabled, "effect preview and locked navigation")

func shop(path: String, sparse: bool) -> void:
	# Supply a real first encounter transaction directly, independent of combat.
	var journey := Journey.new()
	if sparse:
		var state := {"version": Journey.VERSION, "cleared_stage": 12, "coins": 0, "inherited_counts": DASH}
		if not check(journey.restore_state(state), "legal eight-rank dash profile") or not write_journal(path, journey):
			return
		journey = Journey.new()
		if not check(Journal.new(path).load_journey(journey) == Journal.LoadResult.LOADED and journey.get_build().inherited_counts == DASH, "read back both capped dashes"):
			return
	var player := Player.new()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.hide()
	view.add_child(player)
	var growth := Growth.new()
	view.add_child(growth)
	var ui := ChapterUI.new()
	view.add_child(ui)
	var screen: Control = ui.settlement_screen
	if not check(growth.setup_chapter_with_carry(player, 1, journey.get_build()) and growth.add_coins(24), "chapter one shop setup"):
		return
	seed(521)
	if not check(growth.prepare_settlement(1), "legal first settlement transaction"):
		return
	var initial := growth.get_settlement_state()
	var selected: Array[String] = []
	ui.settlement_offer_selected.connect(func(offer: Dictionary) -> void:
		selected.append(offer.id)
		check(growth.claim_free_offer(offer), "real free offer accepted")
	)
	ui.settlement_close_requested.connect(func() -> void:
		check(growth.complete_settlement({"transaction": initial.transaction}), "close same transaction")
		ui.hide_settlement()
	)
	growth.settlement_changed.connect(show_shop.bind(ui))
	ui.flow_root.hide()
	ui.hud.hide()
	ui.show_settlement()
	show_shop(initial, ui)
	await settle()
	var prefix := "shop-sparse" if sparse else "shop-first"
	if not check(initial.stage_kind == "encounter" and initial.wave == 1 and initial.coins == 24 and screen.current_offers.size() == 6, "six fixed slots in first shop"):
		return
	check(screen.coin_label.text.contains("24") and screen.coin_label.text.contains("免费") and screen.coin_label.text.contains("留") and screen.close_button.disabled, "24 coins: one free choice, retain balance")
	var controls := [screen.panel, screen.title_label, screen.wave_label, screen.coin_label, screen.hint_label, screen.next_hint, screen.close_button]
	controls.append_array(screen.family_labels.values())
	check(not screen.chapter_scroll.is_ancestor_of(screen.next_hint) and not screen.chapter_scroll.is_ancestor_of(screen.close_button) and not screen.chapter_scroll.is_ancestor_of(screen.coin_label), "fixed preview, finish and currency")
	for i in 6:
		var group: Dictionary = initial.families[i / 2]
		var card: Button = screen.offer_buttons[i]
		var expected: Dictionary = group.offers[i % 2] if i % 2 < group.offers.size() else {}
		check(screen.current_offers[i] == expected and card.text.begins_with("%d. " % (i + 1)), "slot %d agrees with actual transaction" % (i + 1))
		if sparse and i == 3:
			check(expected.is_empty() and card.disabled and card.text.contains("静滞地刺"), "slot four explains missing prerequisite")
		else:
			check(not expected.is_empty() and expected.family == Growth.FAMILY_IDS[i / 2] and not card.disabled and card.text.contains(expected.label), "offer in own column %d" % (i + 1))
		var family: Label = screen.family_labels[group.id]
		check(is_equal_approx(family.get_global_rect().get_center().x, card.get_global_rect().get_center().x), "family header aligned with slot")
		controls.append(card)
	check(screen.current_offers[4].get("id") == "drone" and screen.current_offers[5].get("id") == "arc", "engineering stays on 5 and 6")
	await capture(prefix, controls)
	if sparse:
		await key(KEY_4)
		check(selected.is_empty() and growth.get_settlement_state() == initial, "empty number key does not spend")
		await key(KEY_5)
	else:
		await click_shop(screen, screen.offer_buttons[4])
	var after := growth.get_settlement_state()
	check(selected == ["drone"] and after.reward_claimed and after.coins == 24 and after.family_levels.automation == 2 and after.family_levels.mobility == 1, "selected drone once with unchanged balance")
	check(screen.coin_label.text.contains("24") and screen.coin_label.text.contains("保留") and screen.offer_buttons[4].text.contains("已获得") and not screen.close_button.disabled and screen.close_button.has_focus(), "post-claim currency and safe finish focus")
	await capture(prefix + "-claimed", controls)
	await click_shop(screen, screen.close_button)
	check(growth.get_settlement_state().closed and not screen.visible, "finish by actual click")
	observations.append({"width": view.size.x, "shop": prefix, "inherited": journey.get_build().inherited_counts, "selected": selected, "coins": after.coins, "levels": after.family_levels})

func show_shop(state: Dictionary, ui: Node) -> void:
	# Supply the same chapter-one labels a director would provide during play.
	ui.set_encounter_reward(state, "苗圃外围")
	ui.settlement_screen.set_preview("下一场   /   孢子植床")

func click_shop(screen: Control, button: Button) -> void:
	var scroll: ScrollContainer = screen.chapter_scroll
	if scroll != null and scroll.is_ancestor_of(button):
		scroll.ensure_control_visible(button)
		await settle()
		check(scroll.get_global_rect().has_point(button.get_global_rect().get_center()), "shop click inside scroll clip")
	await click(button)
