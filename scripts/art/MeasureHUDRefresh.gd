extends SceneTree
## Isolated HUD workload, not a whole-game FPS benchmark. No save access.
const HUD = preload("res://scripts/ui/HUD.gd")
const ThemeFactory = preload("res://scripts/ui/CampaignMenuTheme.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or FileAccess.file_exists(args[0]):
		push_error("A fresh report path is required")
		quit(1)
		return
	var hud = HUD.new()
	hud.theme = ThemeFactory.create()
	root.add_child(hud)
	await process_frame
	await process_frame
	hud.set_run_stats(4, 10.0)
	hud.set_overdrive_charge(25.0, false)
	var samples: Array[int] = []
	var notifications := [0]
	hud.overdrive_label.theme_changed.connect(func() -> void: notifications[0] += 1)
	for batch in 7:
		var started := Time.get_ticks_usec()
		for tick in 20000:
			hud.set_run_stats(4, 10.0 + float(tick % 60) / 60.0)
			hud.set_overdrive_charge(25.0, false)
		samples.append(Time.get_ticks_usec() - started)
		await process_frame
	var report := {"scope": "isolated unchanged HUD updates; no FPS or gameplay claim", "source_sha256": FileAccess.get_sha256("res://scripts/ui/HUD.gd"), "iterations_per_batch": 20000, "microseconds": samples, "theme_notifications": notifications[0], "grid_height": hud.grid.size.y}
	DirAccess.make_dir_recursive_absolute(args[0].get_base_dir())
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print(JSON.stringify(report))
	hud.queue_free()
	await process_frame
	quit(0)
