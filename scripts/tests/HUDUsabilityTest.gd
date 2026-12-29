extends SceneTree
## Real chapter theme, compact HUD and cached-update transitions; no saves.
const UI = preload("res://scripts/ui/ChapterRunUI.gd")
const Definitions = preload("res://scripts/campaign/ChapterRunDefinitions.gd")
var checks := 0
var failures := 0
var output := ""

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: HUDUsabilityTest " + label)

func settle() -> void:
	for frame in 8:
		await process_frame

func capture(view: SubViewport, label: String) -> void:
	if output.is_empty():
		return
	await RenderingServer.frame_post_draw
	check(view.get_texture().get_image().save_png(output + "/" + label + ".png") == OK, "capture " + label)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		output = args[0]
		check(DisplayServer.get_name() != "headless" and output.begins_with("res://build/diagnostics/") and not DirAccess.dir_exists_absolute(output), "fresh GPU evidence path")
		if failures:
			quit(1)
			return
		check(DirAccess.make_dir_recursive_absolute(output) == OK, "create capture directory")
	for dimensions in [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		var view := SubViewport.new()
		view.size = dimensions
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var ui = UI.new()
		view.add_child(ui)
		ui.apply_viewport_size(Vector2(dimensions))
		ui.hide_flow()
		ui.set_health(123.2, 150)
		ui.set_shield(19.1, 20)
		ui.set_progression_state({"coins": 91, "family_levels": {"ballistics": 3, "mobility": 2, "automation": 1}})
		ui.wave_label.text = "第2轮 · 第6关 · 外沿校线\n剩余 48"
		ui.set_run_stats(12, 59.9)
		await settle()
		check(ui.hud.grid.size.y <= 88.0, "normal chapter HUD exceeds height budget " + str(dimensions))
		check(ui.hud.health_value_label.text == "124 / 150" and ui.hud.shield_value_label.text == "护盾 20 / 20", "health/shield rounding lost")
		check(not ui.hud.health_value_label.get_global_rect().intersects(ui.hud.shield_value_label.get_global_rect()), "health/shield text overlaps")
		for label: Label in [ui.hud.health_value_label, ui.hud.shield_value_label, ui.hud.level_label, ui.hud.coin_value_label, ui.hud.wave_label, ui.hud.stats_label]:
			check(label.size.x >= label.get_minimum_size().x and label.size.y >= label.get_minimum_size().y, "clipped HUD text " + label.text)
		for button: Button in [ui.hud.pause_button, ui.hud.bgm_toggle_button]:
			check(button.size.y >= 44 and button.focus_mode == Control.FOCUS_ALL, "button size/focus")
		ui.set_run_stats(12, 60.01)
		check(ui.hud.stats_label.text == "击杀 12    用时 01:00", "whole-second boundary stale")
		ui.set_run_stats(13, 60.02)
		check(ui.hud.stats_label.text == "击杀 13    用时 01:00", "kill update within same second stale")
		ui.set_run_stats(0, 0.0)
		check(ui.hud.stats_label.text == "击杀 0    用时 00:00", "restart stale")
		ui.set_overdrive_charge(25.1, false)
		ui.set_overdrive_charge(25.4, false)
		check(is_equal_approx(ui.hud.overdrive_bar.value, 25.4) and ui.hud.overdrive_label.text == "超载 25%", "fractional charge quantized with caption")
		ui.set_overdrive_charge(25.6, false)
		check(ui.hud.overdrive_label.text == "超载 26%", "rounded charge boundary stale")
		ui.set_overdrive_charge(25.6, true)
		check(ui.hud.overdrive_label.text == "超载运行" and ui.hud.overdrive_bar.get_theme_stylebox("fill").bg_color.is_equal_approx(Color("f27a4b")), "active transition stale")
		ui.set_overdrive_charge(25.6, false)
		check(ui.hud.overdrive_label.text == "超载 26%" and ui.hud.overdrive_bar.get_theme_stylebox("fill").bg_color.is_equal_approx(Color("35b8ac")), "inactive transition stale")
		var notifications := [0]
		ui.hud.overdrive_label.theme_changed.connect(func() -> void: notifications[0] += 1)
		for tick in 120:
			ui.set_overdrive_charge(25.6, false)
		await settle()
		check(notifications[0] == 0, "unchanged charge still invalidates label theme")
		ui.show_boss_health(null, "裂隙观测者", 10800)
		ui.set_overdrive(true, 3.2)
		ui.set_combo(12)
		ui.set_overdrive_charge(100, true)
		check(ui.hud.overdrive_detail.is_visible_in_tree() and ui.hud.overdrive_detail.text.contains("3.2s") and ui.hud.overdrive_detail.text.contains("无敌") and ui.combo_panel.is_visible_in_tree() and ui.combo_label.text.contains("x12"), "combo and boost must stay visible together")
		ui.show_toast("激光协同强化")
		ui.hud.toast_tween.kill()
		await settle()
		var occupied: Array[Rect2] = []
		for control: Control in [ui.hud.grid, ui.boss_health_bar, ui.hud.combo_panel, ui.hud.toast_overlay, ui.hud.overdrive_panel]:
			var rect := control.get_global_rect()
			check(Rect2(Vector2.ZERO, Vector2(dimensions)).encloses(rect), "status %s outside viewport %s: %s" % [control.name, dimensions, rect])
			for previous in occupied:
				check(not previous.intersects(rect), "chapter status overlap")
			occupied.append(rect)
		await capture(view, str(dimensions.x) + "-combat")
		ui.hide_boss_health()
		ui.clear_combo()
		ui.hud._finish_toast()
		for chapter in range(1, 7):
			var definition: Dictionary = Definitions.get_definition(chapter)
			ui.present("第2轮 · 第%d关 / %s" % [chapter, definition.name], "本轮敌方生命 ×1.35；逐轮混入异区敌人。\n" + definition.intro, &"intro")
			await settle()
			check(Rect2(Vector2.ZERO, Vector2(dimensions)).encloses(ui.flow_panel.get_global_rect()), "intro panel overflows " + str(chapter))
			check(ui.flow_description.size.y >= ui.flow_description.get_minimum_size().y, "intro text clipped " + str(chapter))
			for button in [ui.proceed_button, ui.return_button]:
				check(ui.flow_panel.get_global_rect().encloses(button.get_global_rect()), "intro button outside panel")
			await capture(view, "%d-c%d-intro" % [dimensions.x, chapter])
		ui.hide_flow()
		ui.wave_label.text = "第999999轮 · 第6关 · 外沿校线\n剩余 144"
		ui.set_progression_state({"coins": 999999999999, "family_levels": {"ballistics": 999, "mobility": 999, "automation": 999}})
		await settle()
		check(Rect2(Vector2.ZERO, Vector2(dimensions)).encloses(ui.hud.grid.get_global_rect()), "long real values overflow HUD")
		ui.wave_label.text = "第2轮 · 第6关 · 外沿校线\n剩余 48"
		ui.set_progression_state({"coins": 91, "family_levels": {"ballistics": 3, "mobility": 2, "automation": 1}})
		await settle()
		check(ui.hud.grid.columns == 4 and ui.hud.grid.size.y <= 88.0, "HUD failed to compact after values shortened")
		view.queue_free()
		await settle()
	if failures == 0:
		print("TEST PASS: HUDUsabilityTest %d" % checks)
	quit(1 if failures else 0)
