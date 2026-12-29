extends SceneTree
## External GPU evidence. Use --fixed-fps 30 --main-pack <pck> --script <absolute file>
## -- <new absolute directory> <PCK SHA256> [all|threat|flow].
## Drives actual production menus. Enemy paths, spawn clocks and lethal hits are controlled.

const Nursery = preload("res://scenes/campaign/nursery_chapter.tscn")
const Plate = preload("res://scripts/world/ReusableStepTrap.gd")
const EnemyActor = preload("res://scripts/actors/Enemy.gd")
const Shot = preload("res://scripts/components/Projectile.gd")
const SIZES := [Vector2i(960, 540), Vector2i(1280, 720)]
const PHASE_FRAMES := 36

var mode := "all"
var output := ""
var sandbox := ""
var view: SubViewport
var chapter: Node
var director: Node
var ui: Node
var hud: Control
var checks := 0
var failures: Array[String] = []
var images: Array[Dictionary] = []
var events: Array[Dictionary] = []
var traces: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		var message := ("%d: " % view.size.x if is_instance_valid(view) else "") + label
		failures.append(message)
		push_error("TEST FAIL: VerifyCombatReadability " + message)
	return ok

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not check(args.size() in [2, 3] and args[0].is_absolute_path() and not args[0].contains("://") and args[1].length() == 64 and args[1].is_valid_hex_number(false), "absolute evidence directory and PCK SHA256 required"):
		quit(1)
		return
	mode = args[2] if args.size() == 3 else "all"
	var sha := args[1].to_lower()
	var pack := OS.get_environment("VERIFY_JOURNEY_PCK")
	if not pack.is_empty():
		check(FileAccess.get_sha256(pack) == sha, "PCK hash before execution")
	check(mode in ["all", "threat", "flow"], "invalid group")
	check(DisplayServer.get_name() != "headless" and not RenderingServer.get_video_adapter_name().is_empty(), "real GPU required")
	check(FileAccess.file_exists("res://scripts/Main.gdc") and not ResourceLoader.exists("res://scripts/tests/fixtures/LegacyWaveMain.gd") and not ResourceLoader.exists("res://scripts/art/VerifyEndlessPackedViews.gd"), "isolated production PCK required")
	output = args[0].replace("\\", "/").simplify_path().trim_suffix("/")
	if not failures.is_empty() or not check(DirAccess.make_dir_recursive_absolute(output.get_base_dir()) == OK and DirAccess.make_dir_absolute(output) == OK, "new writable evidence directory required"):
		quit(1)
		return
	sandbox = "user://readability_gpu_" + Crypto.new().generate_random_bytes(16).hex_encode()
	if not check(DirAccess.make_dir_absolute(sandbox) == OK, "exclusive profile directory"):
		quit(1)
		return
	Engine.max_fps = 30
	for extent in SIZES:
		if not check(DirAccess.make_dir_absolute(output.path_join(str(extent.x))) == OK, "create width directory"):
			break
		view = SubViewport.new()
		view.size = extent
		view.world_2d = World2D.new()
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		view.notify_mouse_entered()
		chapter = Nursery.instantiate()
		chapter.campaign_store_path = sandbox.path_join("%d.json" % extent.x)
		chapter.journey_store_path = chapter.campaign_store_path + ".journey"
		chapter.audio_enabled = false
		chapter.run_seed = 521
		view.add_child(chapter)
		director = chapter.director
		ui = chapter.ui
		hud = ui.hud
		await exercise()
		if is_instance_valid(director):
			director._fail("验证结束")
		chapter.audio.begin_shutdown()
		var deadline := Time.get_ticks_msec() + 2000
		while not chapter.audio.is_shutdown_complete() and Time.get_ticks_msec() < deadline:
			await process_frame
		check(chapter.audio.is_shutdown_complete(), "silent audio drained")
		if mode != "threat" and failures.is_empty():
			chapter.free()
			paused = false
			await frames()
			await capture_defeat()
			check(images.any(func(entry: Dictionary) -> bool: return entry.width == view.size.x and entry.state == "defeat"), "defeat screen recorded")
		view.free()
		paused = false
		await process_frame
		if not failures.is_empty():
			break
	check(DirAccess.remove_absolute(sandbox) == OK, "no pre-victory save and empty sandbox removed")
	if not pack.is_empty():
		check(FileAccess.get_sha256(pack) == sha, "PCK hash after execution")
	var report := FileAccess.open(output.path_join("report.json"), FileAccess.WRITE)
	if check(report != null, "open report"):
		report.store_string(JSON.stringify({
			"passed": failures.is_empty(), "checks": checks, "failures": failures, "group": mode,
			"pck_sha256": sha, "pck_hash_checked_in_driver": not pack.is_empty(),
			"driver_sha256": FileAccess.get_sha256(get_script().resource_path),
			"adapter": RenderingServer.get_video_adapter_name(), "driver": RenderingServer.get_current_rendering_driver_name(),
			"captures": images, "events": events, "threats": traces, "frames_per_sequence": PHASE_FRAMES * 2,
			"scope": "Packed Nursery seed 521, isolated new profiles, actual actors, chapter UI and Godot pointer/key events. Controlled director spawn ticks, enemy physics held, player physics held only during staged occlusion and combo, real player and Spitter shots with scripted positions, lethal take_damage calls, move_up action toward Boss. Fresh chapter with 4 shield and 6 health against a controlled pressure plate for the defeat capture. No natural combat, audio output, human readability, victory or performance claim.",
		}, "\t"))
		report.flush()
		if report.get_error() != OK:
			check(false, "flush report")
		report.close()
	if failures.is_empty():
		print("Combat captures: %d (%d in sequence)" % [images.size(), traces.size()])
		print("TEST PASS: VerifyCombatReadability %d" % checks)
	quit(0 if failures.is_empty() else 1)

func frames(count := 3) -> void:
	for tick in count:
		await process_frame

func log_event(name: String, data := {}) -> void:
	events.append({"width": view.size.x, "event": name, "frame": Engine.get_process_frames(), "data": data})

func visible(control: Control) -> bool:
	return control.is_visible_in_tree() and control.size.x > 0 and control.size.y > 0 and Rect2(Vector2.ZERO, Vector2(view.size)).encloses(control.get_global_rect())

func separated(controls: Array) -> void:
	var occupied: Array[Rect2] = []
	for control: Control in controls:
		if not check(visible(control), "missing or cropped " + str(control.name)):
			continue
		var rect := control.get_global_rect()
		for other in occupied:
			check(not rect.intersects(other), "overlap %s and %s" % [rect, other])
		occupied.append(rect)

func mouse(control: Control, ratio := 0.5) -> void:
	if not check(visible(control) and not (control is Button and control.disabled), "target available " + str(control.name)):
		return
	var rect := control.get_global_rect()
	var point := Vector2(rect.position.x + rect.size.x * ratio, rect.get_center().y)
	log_event("click", {"target": control.text if control is Button else "music volume", "position": [point.x, point.y]})
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	view.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		view.push_input(event, true)
		await process_frame
	await frames()

func key(code: Key) -> void:
	log_event("key", {"key": OS.get_keycode_string(code)})
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		view.push_input(event, true)
		await process_frame
	await frames()

func wheel(scroll: ScrollContainer, direction: MouseButton) -> void:
	var at := scroll.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	view.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = direction
		event.pressed = down
		view.push_input(event, true)
	await frames()
	log_event("wheel", {"button": direction, "offset": scroll.scroll_vertical})

func save_frame(label: String) -> void:
	var path := output.path_join(str(view.size.x)).path_join(label + ".png")
	var pixels := view.get_texture().get_image()
	if check(pixels != null and pixels.get_size() == view.size and not FileAccess.file_exists(path) and pixels.save_png(path) == OK, "GPU capture " + label):
		images.append({"file": path, "state": label, "width": view.size.x, "height": view.size.y, "frame": Engine.get_process_frames(), "sha256": FileAccess.get_sha256(path)})

func capture(label: String) -> void:
	await frames()
	await RenderingServer.frame_post_draw
	save_frame(label)
	log_event(label, {
		"kills": chapter.kills, "combo": chapter.combo, "charge": chapter.overdrive_charge,
		"active": chapter.overdrive_active, "coins": chapter.growth.coins,
		"paused": paused, "state": director.State.keys()[director.state], "grid": str(hud.grid.get_global_rect()),
	})

func capture_defeat() -> void:
	# Start fresh. Never overwrite the actor who supplied the live Boss frames.
	chapter = Nursery.instantiate()
	chapter.campaign_store_path = sandbox.path_join("defeat-%d.json" % view.size.x)
	chapter.journey_store_path = chapter.campaign_store_path + ".journey"
	chapter.audio_enabled = false
	chapter.run_seed = 521
	view.add_child(chapter)
	ui = chapter.ui
	hud = ui.hud
	director = chapter.director
	if not check(is_instance_valid(director) and chapter.session.journey_path.begins_with(sandbox + "/"), "defeat chapter with isolated profile"):
		return
	var entrance_deadline := Time.get_ticks_msec() + 10000
	while ui.proceed_button.disabled and Time.get_ticks_msec() < entrance_deadline:
		await process_frame
	await frames()
	if not check(ui.proceed_button.has_focus() and ui.proceed_button.size.x > view.size.x * 0.25, "settled defeat fixture before clicking"):
		return
	director.set_process(false)
	await mouse(ui.proceed_button)
	if not check(is_instance_valid(director) and director.state == director.State.COMBAT and not paused and not ui.flow_root.visible, "separate combat for defeat"):
		return
	var target: Node2D = chapter.player
	target.shield = 4
	target.health.current_health = 6
	var plate := Plate.new()
	chapter.map.add_child(plate)
	plate.position = target.position
	plate.target_player = target
	plate.set_active(true)
	plate._physics_process(0)
	plate._physics_process(plate.WARNING_SECONDS)
	await frames(6)
	check(director.state == director.State.FAILED and paused and ui.replay_button.has_focus(), "actual plate death, focus retry")
	for part in ["压板", "橙圈", "护盾抵消 4", "实际扣血 6", "金币", "继承"]:
		check(ui.flow_description.text.contains(part), "visible recap mentions " + part)
	separated([ui.flow_title, ui.flow_description, ui.replay_button, ui.return_button])
	await capture("defeat")
	chapter.audio.begin_shutdown()
	var deadline := Time.get_ticks_msec() + 2000
	while not chapter.audio.is_shutdown_complete() and Time.get_ticks_msec() < deadline:
		await process_frame
	check(chapter.audio.is_shutdown_complete(), "defeat audio drained")

func exercise() -> void:
	if not check(is_instance_valid(director) and chapter.session.journey_path.begins_with(sandbox + "/"), "real chapter with isolated profile"):
		return
	var deadline := Time.get_ticks_msec() + 10000
	while ui.proceed_button.disabled and Time.get_ticks_msec() < deadline:
		await process_frame
	if not check(not ui.proceed_button.disabled and ui.proceed_button.has_focus(), "natural entrance finishes before click"):
		return
	# Advance only the director's spawn clock explicitly. Do not write its state.
	director.set_process(false)
	await mouse(ui.proceed_button)
	if not check(director.state == director.State.COMBAT and not paused and not ui.flow_root.visible, "first encounter starts"):
		return
	await capture("compact")
	check(hud.grid.size.y <= 88 and not hud.bgm_volume_slider.is_visible_in_tree(), "compact grid without combat slider")
	separated([hud.grid, hud.overdrive_panel])
	separated([hud.health_value_label, hud.shield_value_label, hud.level_label, hud.coin_value_label, hud.wave_label, hud.stats_label, hud.pause_button, hud.bgm_toggle_button])
	for label: Label in [hud.health_value_label, hud.shield_value_label, hud.level_label, hud.coin_value_label, hud.wave_label, hud.stats_label]:
		check(label.size.x >= label.get_minimum_size().x and label.size.y >= label.get_minimum_size().y, "readable text " + label.text)
	if mode != "threat":
		await pause_music()
	if not failures.is_empty() or not spawn_actors():
		return
	# The controlled sequence parks living actors beneath the HUD for 72 frames.
	# Hold the player too, so an unrelated auto-volley cannot add real deaths
	# before the exact 14 -> 15 kill boundary. The explicit friendly shot stays.
	check(chapter.player.is_physics_processing(), "automatic combat active before staged HUD sequence")
	chapter.player.set_physics_process(false)
	if mode != "flow":
		await threat_sequence()
		check(traces.filter(func(row: Dictionary) -> bool: return row.width == view.size.x).size() == PHASE_FRAMES * 2, "complete continuous sequence")
	check(chapter.kills == 0 and chapter.combo == 0, "no incidental deaths during staged HUD sequence")
	if mode == "threat" or not failures.is_empty():
		chapter.player.set_physics_process(true)
	if mode != "threat" and failures.is_empty():
		await combat_flow()
		check(director.state == director.State.BOSS and is_instance_valid(director.get_active_boss()), "flow ends in actual Boss arena")
		var remaining := ["compact", "pause-music", "paused-build", "paused-engineering", "resume", "combo-14", "combo-15", "collect-1", "shop-1", "claimed-1", "collect-2", "shop-2", "claimed-2", "route", "shop-boss", "claimed-boss", "boss-start", "boss-direction", "boss-live"]
		for item in images:
			if item.width == view.size.x:
				remaining.erase(item.state)
		check(remaining.is_empty(), "missing key frames: " + ", ".join(remaining))

func pause_music() -> void:
	await mouse(hud.pause_button)
	if not check(paused and chapter.manually_paused and ui.resume_button.has_focus() and visible(ui.bgm_volume_slider), "pause exposes real volume slider"):
		return
	var before: float = chapter.audio.bgm_volume_linear
	await mouse(ui.bgm_volume_slider, 0.3)
	var changed: float = chapter.audio.bgm_volume_linear
	check(changed < before and is_equal_approx(changed, ui.bgm_volume_slider.value / 100.0) and ui.volume_caption.text.contains("%d%%" % roundi(changed * 100)), "volume caption and audio setting agree")
	separated([ui.volume_caption, ui.bgm_volume_slider, ui.pause_mute_button, ui.resume_button, ui.return_button])
	await mouse(ui.pause_mute_button)
	check(paused and chapter.audio.bgm_muted and ui.bgm_toggle_button.button_pressed and ui.volume_caption.text.contains("静音"), "muted without resuming")
	await mouse(ui.pause_mute_button)
	check(paused and not chapter.audio.bgm_muted and is_equal_approx(changed, chapter.audio.bgm_volume_linear), "restore the chosen level without resuming")
	log_event("volume", {"was": before, "now": changed})
	await capture("pause-music")
	await key(KEY_ESCAPE)
	check(not paused and not chapter.manually_paused and not ui.flow_root.visible and is_equal_approx(changed, chapter.audio.bgm_volume_linear), "Esc resumes and preserves music value")
	await capture("resume")

func spawn_actors() -> bool:
	if not check(not paused and director.state == director.State.COMBAT, "combat active before controlled spawn"):
		return false
	for step in 100:
		director._process(0.25)
		if director.spawn_queue.is_empty() and director.active_portals.is_empty():
			break
	var actors: Array = director.get_active_enemies()
	for actor in actors:
		actor.set_physics_process(false)
	log_event("controlled-spawn", {"encounter": director.encounter_index, "actors": actors.size()})
	return check(actors.size() > 15 and director.spawn_queue.is_empty() and director.active_portals.is_empty(), "full combat roster spawned")

func approach(index: int) -> float:
	if index < 14:
		return smoothstep(4, 14, index)
	if index < 21:
		return 1.0
	return 1.0 - smoothstep(21, 31, index)

func threat_sequence() -> void:
	var actor: Node2D
	var spitter: Node2D
	var stats: Control = hud.grid.get_child(1)
	var wave: Control = hud.grid.get_child(2)
	var stats_rect := stats.get_global_rect()
	var wave_rect := wave.get_global_rect()
	var stats_start := Vector2(stats_rect.get_center().x, stats_rect.end.y + 90)
	var wave_start := Vector2(wave_rect.get_center().x, wave_rect.end.y + 90)
	var parked := 0
	for enemy in director.get_active_enemies():
		if actor == null and enemy.kind == EnemyActor.EnemyKind.SCRAPPER:
			actor = enemy
		elif spitter == null and enemy.kind == EnemyActor.EnemyKind.SPITTER:
			spitter = enemy
		else:
			var at: Vector2 = view.get_canvas_transform() * enemy.global_position
			if stats_rect.merge(wave_rect).grow(100).has_point(at):
				enemy.global_position = view.get_canvas_transform().affine_inverse() * Vector2(88 + 60 * parked, view.size.y * 0.6)
				parked += 1
	if not check(is_instance_valid(actor) and is_instance_valid(spitter), "real scrapper and spitter available"):
		return
	actor.global_position = view.get_canvas_transform().affine_inverse() * wave_start
	spitter.global_position = view.get_canvas_transform().affine_inverse() * stats_start
	log_event("controlled-motion", {"scrapper": actor.get_instance_id(), "spitter": spitter.get_instance_id(), "other_actors_moved": parked})
	await frames(7)
	chapter.player._spawn_bullet(Vector2.UP)
	var friendly := chapter.projectiles.get_child(-1) as Shot
	if not check(is_instance_valid(friendly) and friendly.target_group == &"enemies", "player shot created"):
		return
	friendly.set_physics_process(false)
	friendly.global_position = view.get_canvas_transform().affine_inverse() * wave_rect.get_center()
	await capture("friendly")
	check(is_instance_valid(friendly) and stats.modulate.a > 0.85 and wave.modulate.a > 0.85, "friendly shots do not hide status")
	if is_instance_valid(friendly):
		friendly.queue_free()
	var shot: Shot
	var previous := -1
	var dimmed := [0, 0]
	var transitions := [0, 0]
	var fading := [false, false]
	for tick in PHASE_FRAMES * 2:
		await process_frame
		var phase := tick / PHASE_FRAMES
		var local := tick % PHASE_FRAMES
		if tick == PHASE_FRAMES:
			# Fire through the real Spitter path. Only its trajectory is staged.
			spitter.ranged_target_position = view.get_canvas_transform().affine_inverse() * stats_rect.get_center()
			spitter._fire_spitter()
			shot = chapter.projectiles.get_child(-1) as Shot
			if not check(is_instance_valid(shot) and shot.target_group == &"player", "hostile shot created by Spitter"):
				return
			shot.set_physics_process(false)
		var target := wave_rect if phase == 0 else stats_rect
		var threat: Node2D = actor if phase == 0 else shot
		if not check(is_instance_valid(threat) and threat.is_visible_in_tree(), "threat present at frame %d" % tick):
			return
		var start := wave_start if phase == 0 else stats_start
		threat.global_position = view.get_canvas_transform().affine_inverse() * start.lerp(target.get_center(), approach(local))
		await RenderingServer.frame_post_draw
		var frame := Engine.get_process_frames()
		if not check(previous < 0 or frame == previous + 1, "consecutive process frames"):
			return
		previous = frame
		var position := view.get_canvas_transform() * threat.global_position
		var alpha := [hud.grid.get_child(0).modulate.a, stats.modulate.a, wave.modulate.a, hud.grid.get_child(3).modulate.a]
		check(alpha[0] > 0.95 and alpha[3] > 0.95, "health and controls retain opacity")
		for card in 2:
			if fading[card] != (alpha[card + 1] < 0.65):
				transitions[card] += 1
				fading[card] = not fading[card]
		if phase == 0 and position.y <= target.end.y + 48:
			check(alpha[2] < 0.65 and actor.native_visual.is_visible_in_tree(), "visible enemy head protected at frame %d" % tick)
		if local >= 14 and local <= 21 and target.has_point(position) and alpha[2 - phase] < 0.65 and alpha[1 + phase] > 0.85:
			dimmed[phase] += 1
		if local in [0, PHASE_FRAMES - 1]:
			check(alpha[1] > 0.85 and alpha[2] > 0.85, "both central cards return to idle")
		traces.append({"width": view.size.x, "index": tick, "frame": frame, "kind": "scrapper" if phase == 0 else "hostile_projectile", "id": threat.get_instance_id(), "position": [position.x, position.y], "inside": target.has_point(position), "alpha": alpha})
		save_frame("threat-%03d" % tick)
	log_event("occlusion", {"wave_card": str(wave_rect), "stats_card": str(stats_rect), "dimmed_hold_frames": dimmed, "transitions": transitions})
	check(transitions == [2, 2], "each affected card fades and recovers once")
	check(dimmed[0] >= 4 and dimmed[1] >= 4, "targeted avoidance for actor and projectile")
	if is_instance_valid(shot):
		shot.queue_free()

func inspect_build() -> void:
	await mouse(hud.pause_button)
	if not check(paused and visible(ui.build_button), "pause offers current build"):
		return
	var before: Dictionary = chapter.growth.get_snapshot_state()
	var charge: float = chapter.overdrive_charge
	await mouse(ui.build_button)
	var guide: Control = ui.build_guide
	check(visible(guide) and ui.build_back.has_focus() and guide.rule.text.contains("本关新增 1 级"), "first reward and inherited ranks distinguished")
	await capture("paused-build")
	await mouse(guide.tabs[2])
	check(guide.summary.text.contains("无人机部署") and guide.summary.text.contains("电弧启动器"), "remaining evolution requirements")
	await capture("paused-engineering")
	await key(KEY_ESCAPE)
	check(paused and ui.build_button.has_focus() and not guide.visible and before == chapter.growth.get_snapshot_state() and charge == chapter.overdrive_charge, "view cannot change rewards, resume or spend charge")
	await mouse(ui.resume_button)
	check(not paused and chapter.player.overdrive_active, "explicit resume restores retained boost")

func combat_flow() -> void:
	var first: Array = director.get_active_enemies().duplicate()
	first.sort_custom(func(a: Node, b: Node) -> bool: return a.kind < b.kind)
	for index in 14:
		defeat(first[index])
	check(is_equal_approx(chapter.overdrive_charge, 98.0), "fourteen pursuers give 98 before decay")
	await capture("combo-14")
	check(chapter.kills == 14 and not chapter.overdrive_active and chapter.combo == 14, "before boost, fourteen registered kills")
	defeat(first[14])
	await capture("combo-15")
	chapter.player.set_physics_process(true)
	check(chapter.player.is_physics_processing(), "restore ordinary player movement and automatic attacks")
	if not check(chapter.kills == 15 and chapter.combo == 15 and chapter.overdrive_active and chapter.player.overdrive_active, "fifteenth real kill activates boost"):
		return
	check(hud.combo_label.text.contains("x15") and hud.overdrive_label.text == "超载运行" and hud.overdrive_detail.text.contains("无敌") and hud.overdrive_detail.text.contains("s"), "both effects legible at once")
	separated([hud.grid, hud.overdrive_panel, hud.combo_panel])
	for number in [1, 2]:
		if number == 2:
			await inspect_build()
			if not spawn_actors():
				return
		if not await collect(number):
			return
		if not await settle_reward(str(number), "第二场" if number == 1 else "选择路线"):
			return
	if not check(paused and director.state == director.State.ROUTE and ui.supply_button.has_focus(), "first choice at route"):
		return
	await capture("route")
	await mouse(ui.supply_button)
	if not check(director.state == director.State.REWARD and chapter.growth.get_settlement_state().stage_kind == "boss_prep", "supply leads to actual Boss shop"):
		return
	if not await settle_reward("boss", "迎战首领"):
		return
	director.set_process(true)
	if not check(director.state == director.State.BOSS and is_instance_valid(director.get_active_boss()) and not paused and not ui.flow_root.visible and not ui.settlement_screen.visible, "one action enters Boss fight"):
		return
	await capture("boss-start")
	var boss: Node2D = director.get_active_boss()
	var automatic := [0]
	chapter.player.fired.connect(func(_shot: Node) -> void:
		if chapter.player.primary_target == boss and not Input.is_action_pressed("fire"):
			automatic[0] += 1
	)
	var initial := view.get_canvas_transform() * boss.global_position
	var area := Rect2(Vector2.ZERO, Vector2(view.size))
	log_event("boss-entry", {"position": [initial.x, initial.y], "arrow": ui.boss_direction_indicator.is_visible_in_tree(), "entrance_resolved": boss.entrance_resolved})
	if not check(not boss.entrance_resolved and not area.has_point(initial), "controlled origin exercises offscreen Boss entrance"):
		return
	var samples := 0
	for step in 100:
		if boss.entrance_resolved:
			break
		if not check_direction(boss):
			return
		samples += 1
		await process_frame
		await RenderingServer.frame_post_draw
	await capture("boss-direction")
	check(boss.entrance_resolved and (area.has_point(view.get_canvas_transform() * boss.global_position) or visible(ui.boss_direction_indicator)), "after entrance the Boss or its direction is visible")
	check(samples > 0, "observed entrance before normal camera takeover")
	if ui.boss_direction_indicator.is_visible_in_tree():
		check_direction(boss)
	log_event("boss-cue", {"entrance_frames": samples, "rect": str(ui.boss_direction_indicator.get_global_rect())})
	# Approach through the player's ordinary movement input. Never move the Boss.
	var start: Vector2 = chapter.player.global_position
	Input.action_press("move_up")
	for tick in 70:
		await process_frame
		if chapter.player.global_position.y <= boss.global_position.y + 140:
			break
	Input.action_release("move_up")
	log_event("move_up", {"from_y": start.y, "to_y": chapter.player.global_position.y})
	await frames(18)
	await capture("boss-live")
	check(automatic[0] > 0, "resumed player actually fires at the live Boss without fire input")
	log_event("automatic-fire", {"boss_shots": automatic[0]})
	var at := view.get_canvas_transform() * boss.global_position
	log_event("boss-projection", {"id": boss.get_instance_id(), "position": [at.x, at.y], "bar": str(ui.boss_health_bar.get_global_rect())})
	check(Rect2(Vector2.ZERO, Vector2(view.size)).has_point(at) and ui.boss_health_bar.health_bar.value > 0, "living Boss projected in viewport")
	separated([hud.grid, ui.boss_health_bar, hud.overdrive_panel])

func check_direction(boss: Node2D) -> bool:
	var cue: Control = ui.boss_direction_indicator
	if not check(visible(cue), "Boss direction visible during offscreen entrance"):
		return false
	var rect := cue.get_global_rect()
	if not boss.entrance_resolved:
		var player: Node2D = chapter.player
		var actor: Rect2 = player.get_visual_node().get_global_transform_with_canvas() * player.get_visual_rect()
		check(not rect.grow(8).intersects(actor), "entrance cue leaves space around stationary player")
	for occupied in ui.get_combat_occluder_rects():
		if not check(not rect.intersects(occupied), "Boss direction %s overlaps HUD %s" % [rect, occupied]):
			return false
	var projected: Rect2 = boss.get_visual_node().get_global_transform_with_canvas() * boss.get_visual_rect()
	var toward := rect.get_center().direction_to(projected.get_center())
	return check(cue.direction.dot(toward) > 0.95, "Boss direction points toward actual actor")

func defeat(actor: Node) -> void:
	check(actor.take_damage(1.0e9, &"controlled_fixture") and actor.death_resolved, "production actor lethal damage accepted")

func collect(number: int) -> bool:
	var remaining: Array = director.get_active_enemies().duplicate()
	var start: int = chapter.kills
	for actor in remaining:
		defeat(actor)
	await frames(2)
	director._process(0)
	if not check(director.state == director.State.COLLECT and chapter.kills == start + remaining.size() and not paused, "cleared actors enter pickup window"):
		return false
	# Let production coin homing, the pickup timer and charge update naturally.
	var charge: float = chapter.overdrive_charge
	var duration: float = director.collection_remaining
	var before: int = chapter.growth.coins
	director.set_process(true)
	await frames(7)
	await capture("collect-" + str(number))
	separated([hud.collection_panel, hud.overdrive_panel, hud.combo_panel])
	check(director.collection_remaining < duration and director.collection_remaining > 0 and hud.collection_label.text.contains("超载计时暂停"), "pickup countdown explains boost hold")
	for tick in 180:
		if director.state != director.State.COLLECT:
			break
		await process_frame
	director.set_process(false)
	log_event("pickup", {"window": duration, "charge_before": charge, "charge_after": chapter.overdrive_charge, "coins_before": before, "coins_after": chapter.growth.coins})
	check(chapter.growth.coins > before and chapter.overdrive_active and is_equal_approx(chapter.overdrive_charge, charge), "real pickups collected, no boost drain")
	return check(director.state == director.State.REWARD and paused and not hud.collection_panel.visible, "actual reward follows collection timer")

func settle_reward(label: String, action: String) -> bool:
	var screen: Control = ui.settlement_screen
	await frames(5)
	if not check(visible(screen.panel) and visible(screen.next_hint) and screen.offer_buttons[0].has_focus() and screen.close_button.disabled and screen.close_button.text.contains(action), "real shop and next action " + action):
		return false
	var scroll: ScrollContainer = screen.chapter_scroll
	var hint: Rect2 = screen.next_hint.get_global_rect()
	var close: Rect2 = screen.close_button.get_global_rect()
	var panel: Rect2 = screen.panel.get_global_rect()
	for family in screen.family_labels.values():
		check(scroll.get_global_rect().encloses(family.get_global_rect()), "evolution requirements in the card viewport")
	check(panel.encloses(hint) and panel.encloses(close) and not scroll.is_ancestor_of(screen.next_hint) and not scroll.is_ancestor_of(screen.close_button), "fixed preview and action in panel")
	separated([screen.title_label, screen.wave_label, screen.coin_label, screen.hint_label, scroll, screen.next_hint, screen.close_button])
	if label == "boss":
		check(screen.next_hint.text.contains("种雨") and screen.next_hint.text.contains("0.65") and director.get_active_boss() == null, "Boss mechanics before launch")
	elif label == "1":
		check(screen.next_hint.text.contains(director.encounters[1].name), "next encounter named before launch")
	var start: int = chapter.growth.coins
	var charge: float = chapter.overdrive_charge
	await capture("shop-" + label)
	if label == "boss" and scroll.get_v_scroll_bar().visible:
		var bar := scroll.get_v_scroll_bar()
		while scroll.scroll_vertical < bar.max_value - bar.page:
			var before := scroll.scroll_vertical
			await wheel(scroll, MOUSE_BUTTON_WHEEL_DOWN)
			if not check(scroll.scroll_vertical > before, "real wheel reveals lower cards"):
				return false
		check(scroll.scroll_vertical > 0 and screen.next_hint.get_global_rect() == hint and screen.close_button.get_global_rect() == close, "scrolling long cards preserves the pinned briefing")
		for slot in [1, 3, 5]:
			check(scroll.get_global_rect().encloses(screen.offer_buttons[slot].get_global_rect()), "full second row accessible by wheel")
		await capture("shop-boss-scroll")
		while scroll.scroll_vertical > 0:
			var before := scroll.scroll_vertical
			await wheel(scroll, MOUSE_BUTTON_WHEEL_UP)
			if not check(scroll.scroll_vertical < before, "real wheel returns to first row"):
				return false
		check(scroll.scroll_vertical == 0 and screen.offer_buttons[0].has_focus(), "return to the first visible choice")
	await key(KEY_ENTER)
	if not check(paused and chapter.growth.get_settlement_state().reward_claimed and chapter.growth.coins == start and screen.close_button.has_focus(), "real free selection, safe focus"):
		return false
	await capture("claimed-" + label)
	check(screen.next_hint.get_global_rect() == hint and screen.close_button.get_global_rect() == close and is_equal_approx(chapter.overdrive_charge, charge), "pinned shop guidance and frozen charge")
	log_event("preview-" + label, {"hint": screen.next_hint.text, "action": screen.close_button.text, "preview_rect": str(hint), "button_rect": str(close), "scroll_rect": str(scroll.get_global_rect())})
	if label == "1":
		await key(KEY_ENTER)
	else:
		await mouse(screen.close_button)
	return true
