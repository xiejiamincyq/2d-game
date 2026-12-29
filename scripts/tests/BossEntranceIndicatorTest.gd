extends "NurseryChapterTest.gd"
## Production chapter and HUD, controlled entrance clock. No progress or natural-win claim.
const Nursery = preload("res://scenes/campaign/nursery_chapter.tscn")

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: BossEntranceIndicatorTest " + message)

func _check_cue(chapter: Node, boss: Node2D, label: String) -> void:
	var cue: Control = chapter.ui.boss_direction_indicator
	var band: Rect2 = chapter.framing.safe_screen_rect
	var plate := cue.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, cue.size)
	var actor: Rect2 = boss.get_visual_node().get_global_transform_with_canvas() * boss.get_visual_rect()
	check(not band.encloses(actor) and cue.is_visible_in_tree(), label + ": off-screen Boss has no cue")
	check(band.encloses(plate) and not plate.intersects(actor.grow(8.0)), label + ": cue clips HUD or body reserve")
	check(cue.direction.dot((actor.get_center() - plate.get_center()).normalized()) > 0.999, label + ": arrow misses projected body")
	check(cue.mouse_filter == Control.MOUSE_FILTER_IGNORE and cue.focus_mode == Control.FOCUS_NONE, label + ": cue intercepts input")

func _entrance(chapter: Node, boss: Node2D, view: SubViewport) -> void:
	# Freeze only the entrance clock. The real camera and HUD must place the cue.
	boss.set_physics_process(false)
	await process_frame
	await process_frame
	var rig = chapter.framing
	var camera: Camera2D = rig.camera
	var cue: Control = chapter.ui.boss_direction_indicator
	var start := boss.global_position
	var projected := boss.get_global_transform_with_canvas().origin
	check(chapter.ui.boss_health_bar.is_visible_in_tree() and not boss.entrance_resolved, "missed live entrance")
	check(start == Vector2(0, -500) and chapter.player.global_position.is_zero_approx() and projected.y < 0, "original pose not exercised")
	check(camera.zoom == Vector2.ONE and camera.position_smoothing_enabled and not rig._has_active_boss(), "entrance started joint camera early")
	_check_cue(chapter, boss, "spawn")
	print("ENTRANCE viewport=%s boss=%s cue=%s visible=%s" % [view.size, projected, cue.position, cue.visible])
	chapter._toggle_pause()
	check(paused and not cue.visible, "pause left entrance arrow visible")
	chapter.ui.resume_button.pressed.emit()
	await process_frame
	await process_frame
	_check_cue(chapter, boss, "resumed")
	var center := camera.global_position
	var navigation: Rect2 = rig.reference.visible_rect
	# A visible, safely framed Boss needs no plate. Repositioning the Boss alone
	# must never steer the ordinary player camera before entrance completion.
	var actor: Rect2 = boss.get_visual_node().get_global_transform_with_canvas() * boss.get_visual_rect()
	var to_world := view.canvas_transform.affine_inverse()
	var inside: Vector2 = rig.safe_screen_rect.get_center() + Vector2(220, 0)
	boss.global_position += to_world * inside - to_world * actor.get_center()
	rig.step_framing(1.0)
	actor = boss.get_visual_node().get_global_transform_with_canvas() * boss.get_visual_rect()
	check(rig.safe_screen_rect.encloses(actor) and not cue.visible, "cue shown over fully framed entrance")
	boss.global_position.y -= 110
	rig.step_framing(1.0)
	_check_cue(chapter, boss, "partly behind HUD")
	boss.hide()
	rig.step_framing(1.0)
	check(not cue.visible, "hidden Boss retained cue")
	boss.show()
	boss.global_position = Vector2(1100, 0)
	rig.step_framing(1.0)
	_check_cue(chapter, boss, "side")
	check(camera.global_position == center and camera.zoom == Vector2.ONE and camera.position_smoothing_enabled, "entrance panned or zoomed camera")
	check(rig.reference.visible_rect == navigation, "entrance steered navigation")
	boss.global_position = start
	for size in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(960, 540)]:
		view.size = size
		chapter.ui.apply_viewport_size(Vector2(size))
		await process_frame
		await process_frame
		_check_cue(chapter, boss, "resized %s" % size)
	boss._physics_process(1.39)
	rig.step_framing(1.0 / 60.0)
	_check_cue(chapter, boss, "before unlock")
	var initial: float = boss.health.current_health
	boss.take_damage(1.0, &"test")
	check(not boss.entrance_resolved and boss.health.current_health == initial, "cue enabled damage before 1.4 s")
	boss._physics_process(0.02)
	rig.step_framing(1.0 / 60.0)
	boss.take_damage(1.0, &"test")
	check(boss.entrance_resolved and boss.health.current_health < initial, "damage still blocked after 1.4 s")
	check(not camera.position_smoothing_enabled and rig._has_active_boss(), "joint framing failed to take over")
	rig.reset_framing()
	check(not cue.visible, "reset retained cue")

func _run() -> void:
	var path := "user://boss_entrance_%d.json" % OS.get_process_id()
	for suffix in ["", ".bak", ".journey", ".journey.bak", ".journey.tmp"]:
		check(not FileAccess.file_exists(path + suffix), "synthetic path already exists")
	if failures:
		quit(1)
		return
	var view := SubViewport.new()
	view.size = Vector2i(960, 540)
	view.world_2d = World2D.new()
	root.add_child(view)
	var chapter := Nursery.instantiate()
	chapter.campaign_store_path = path
	chapter.audio_enabled = false
	chapter.run_seed = 521
	view.add_child(chapter)
	for frame in 360:
		if not chapter.player.is_entrance_active(): break
		await process_frame
	check(not chapter.ui.proceed_button.disabled, "player entry did not finish")
	await _battle(chapter)
	await _battle(chapter)
	chapter.ui.supply_button.pressed.emit()
	check(Support.claim_chapter_finale(chapter), "actual finale UI path failed")
	var boss = chapter.director.get_active_boss()
	check(boss != null, "missing Vine Guard")
	if boss != null:
		await _entrance(chapter, boss, view)
	await _dispose(chapter)
	view.free()
	await process_frame
	check(not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".journey"), "entrance test unexpectedly wrote progress")
	check(Support.cleanup_journey_fixture(path), "synthetic fixture cleanup failed")
	if not failures:
		print("TEST PASS: BossEntranceIndicatorTest %d" % assertions)
	quit(1 if failures else 0)
