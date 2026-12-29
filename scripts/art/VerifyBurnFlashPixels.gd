extends SceneTree
## External fixture for Godot --audio-driver Dummy --rendering-driver vulkan
## --main-pack <pck> --script <absolute fixture> -- <fresh absolute dir> <pck sha256>.
## Set VERIFY_JOURNEY_PCK to the same package path for independent hash checks.
const Factory = preload("res://scripts/campaign/RegionalEnemyFactory.gd")
const Observer = preload("res://scripts/actors/RiftObserverBoss.gd")
const Target = preload("res://scripts/actors/Player.gd")
const Grenade = preload("res://scripts/components/GrenadeProjectile.gd")
const Kind = preload("res://scripts/components/DamageTypes.gd")
const SIZE := Vector2i(320, 320)
var output := ""
var checks := 0
var errors: Array[String] = []
var captures: Array[Dictionary] = []
var results := {}

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		errors.append(message)
		push_error("TEST FAIL: VerifyBurnFlashPixels " + message)
	return ok

func _capture(port: SubViewport, name: String) -> Image:
	# Two completed GPU frames let skinning and visibility changes settle.
	for frame in 2:
		await process_frame
		port.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
	var image := port.get_texture().get_image()
	check(image.get_size() == SIZE and image.get_format() == Image.FORMAT_RGBA8, "unexpected GPU readback")
	var path := output.path_join(name + ".png")
	check(not FileAccess.file_exists(path) and image.save_png(path) == OK, "PNG write " + name)
	captures.append({"file": path, "sha256": FileAccess.get_sha256(path),
		"width": image.get_width(), "height": image.get_height(), "state": name})
	return image

func _metrics(reference: Image, sample: Image) -> Dictionary:
	var a := reference.get_data()
	var b := sample.get_data()
	var pixels := 0
	var brighter := 0
	var changed := 0
	var sum := 0.0
	var max_delta := 0
	var alpha_changes := 0
	for i in range(0, a.size(), 4):
		if a[i+3] != b[i+3]:
			alpha_changes += 1
		# Ignore all antialiased edges and any partially transparent texels.
		if a[i+3] != 255 or b[i+3] != 255:
			continue
		var dr := int(b[i]) - int(a[i])
		var dg := int(b[i+1]) - int(a[i+1])
		var db := int(b[i+2]) - int(a[i+2])
		var dy := dr * 0.2126 + dg * 0.7152 + db * 0.0722
		var delta := maxi(absi(dr), maxi(absi(dg), absi(db)))
		max_delta = maxi(max_delta, delta)
		pixels += 1
		sum += dy
		if delta > 0:
			changed += 1
		if dy >= 10:
			brighter += 1
	return {"opaque_pixels": pixels, "changed_rgb": changed, "brighter_by_10": brighter,
		"mean_luma_delta_0_255": sum / maxi(pixels, 1), "max_channel_delta": max_delta,
		"alpha_changes": alpha_changes, "identical_rgba": a == b}

func _pose(actor: Node2D, view: Node2D) -> String:
	var data := [actor.global_transform, view.global_transform, view.get_node("Facing/Skin").global_transform,
		view.player.current_animation, view.player.current_animation_position]
	for index in view.skeleton.get_bone_count():
		data.append(view.skeleton.get_bone(index).global_transform)
	return var_to_bytes(data).hex_encode().sha256_text()

func _test(label: String, boss: bool) -> void:
	var port := SubViewport.new()
	port.size = SIZE
	port.transparent_bg = true
	port.world_2d = World2D.new()
	port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(port)
	# Hide every unrelated canvas item. The actual Actor and its polygon,
	# material, skeleton and native hit animation remain in their original tree.
	var hidden := Node2D.new()
	port.add_child(hidden)
	hidden.hide()
	var target := Target.new()
	hidden.add_child(target)
	target.position = Vector2(700, 160)
	target.set_physics_process(false)
	var actor: Node2D
	if boss:
		actor = Observer.new()
		actor.setup(6, hidden, target)
	else:
		actor = Factory.create_actor(1, "root_pursuer", 1, hidden, target)
	actor.position = Vector2(160, 182)
	port.add_child(actor)
	actor.set_physics_process(false)
	var view: Node2D = actor.get_visual_node()
	var skin: Polygon2D = view.get_node("Facing/Skin")
	for item in actor.get_children():
		if item is CanvasItem and item != view:
			item.hide()
	if boss:
		actor._physics_process(1.41)
		check(actor.entrance_resolved, "Boss did not finish entrance")
	# A real hit is sampled 81ms later: its 80ms white flash has already
	# expired, but the recoil animation is still in the hit clip.
	actor.take_damage(1, Kind.PROJECTILE)
	actor._physics_process(0.081)
	check(view.player.current_animation == "hit" and is_equal_approx(view.player.current_animation_position, 0.081), label + " reference is not actual recoil")
	var pose := _pose(actor, view)
	var baseline: Image
	var normal: Image
	var rows := {}
	for step in ["reference", "normal", "empty_control", "ignition", "laser_hits", "grenade_core", "burn_tick", "last_tick", "recovered"]:
		if step == "grenade_core" and not boss:
			continue
		var before: float = actor.health.current_health
		match step:
			"normal", "recovered":
				actor.take_damage(1, Kind.PROJECTILE)
				check(is_equal_approx(before - actor.health.current_health, 1), "normal damage")
			"empty_control":
				skin.hide()
			"ignition":
				skin.show()
				check(actor.apply_burn_stack(1, 0.08) and actor.apply_burn_stack(1, 0.12, 0, Kind.SILENT_BURN), "stack rejected")
			"laser_hits":
				for index in 3:
					actor.take_damage(1, Kind.LASER)
				check(actor.get_burn_stack_count() == 2 and is_equal_approx(before - actor.health.current_health, 3.0), label + " missing direct hits")
			"grenade_core":
				var shot := Grenade.new()
				shot.enemy_provider = func() -> Array: return [actor]
				hidden.add_child(shot)
				shot.global_position = actor.global_position
				var amount := shot.damage * Grenade.BOSS_CORE_MULTIPLIER
				shot._explode()
				check(actor.get_burn_stack_count() == 2 and is_equal_approx(before - actor.health.current_health, amount), label + " missing inner grenade hit")
			"burn_tick":
				actor._update_burn(0.04)
				check(actor.get_burn_stack_count() == 2 and is_equal_approx(before - actor.health.current_health, 0.048), label + " sustained damage missing")
			"last_tick":
				actor._update_burn(0.10)
				check(actor.get_burn_stack_count() == 0 and is_equal_approx(before - actor.health.current_health, 0.072), label + " missing final damage")
		var name: String = label + "_" + step
		var image := await _capture(port, name)
		var hash := _pose(actor, view)
		check(hash == pose, "pose changed in " + name)
		var row := {"file": name + ".png", "sha256": FileAccess.get_sha256(output.path_join(name + ".png")),
			"pose_sha256": hash, "damage": before - actor.health.current_health, "stacks": actor.get_burn_stack_count()}
		rows[step] = row
		if step == "empty_control":
			check(not image.get_used_rect().has_area(), "non-skin pixels leaked into " + label)
			row["visible_pixels"] = 0 if not image.get_used_rect().has_area() else -1
			continue
		if step == "reference":
			baseline = image
			var rect := image.get_used_rect()
			check(rect.has_area() and Rect2i(Vector2i.ONE, SIZE - Vector2i(2,2)).encloses(rect), label + " empty or clipped")
			row["bounds"] = [rect.position.x,rect.position.y,rect.size.x,rect.size.y]
		row.merge(_metrics(baseline, image))
		check(row.alpha_changes == 0 and row.opaque_pixels > 500, "invalid body mask " + name)
		if step in ["normal", "recovered"]:
			check(row.mean_luma_delta_0_255 > 10.0 and row.brighter_by_10 > row.opaque_pixels * 0.65, "missing visible feedback " + name)
			if step == "normal":
				normal = image
			else:
				check(normal.get_data() == image.get_data(), "ordinary feedback did not recover")
		else:
			check(row.identical_rgba, "visible change from the unlit reference " + name)
		print("PIXELS ", name, " body=", row.opaque_pixels, " changed=", row.changed_rgb, " delta=", row.mean_luma_delta_0_255)
	results[label] = {"scene": view.scene_file_path, "clip": view.player.current_animation,
		"clip_time_s": view.player.current_animation_position, "bones": view.skeleton.get_bone_count(), "frames": rows}
	port.free()
	await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var pack := OS.get_environment("VERIFY_JOURNEY_PCK")
	if not check(args.size() == 2 and args[0].is_absolute_path() and args[1].length() == 64, "absolute output and PCK SHA256 required"):
		quit(2)
		return
	output = args[0].replace("\\","/").simplify_path().trim_suffix("/")
	check(FileAccess.file_exists("res://scripts/actors/Enemy.gdc") and not ResourceLoader.exists("res://scripts/tests/ChapterBurnFlashTest.gd"), "compiled game pack required")
	var pack_before := not pack.is_empty() and FileAccess.get_sha256(pack) == args[1]
	check(pack_before, "missing or mismatched pack")
	var driver := RenderingServer.get_current_rendering_driver_name()
	var adapter := RenderingServer.get_video_adapter_name()
	check(driver.to_lower() == "vulkan" and RenderingServer.get_rendering_device() != null and not adapter.is_empty(), "Vulkan GPU required")
	check(AudioServer.get_driver_name() == "Dummy", "Dummy audio required")
	if not errors.is_empty() or not check(DirAccess.make_dir_absolute(output) == OK, "output must be a new directory"):
		quit(2)
		return
	await _test("root_pursuer", false)
	await _test("rift_observer", true)
	var pack_after := FileAccess.get_sha256(pack) == args[1]
	check(results.size() == 2 and captures.size() == 17 and pack_after, "incomplete or changed pack")
	var report := FileAccess.open(output.path_join("report.json"), FileAccess.WRITE)
	if report == null:
		quit(1)
		return
	report.store_string(JSON.stringify({"passed": errors.is_empty(), "failures": errors, "checks": checks,
		"pck_hash_checked_in_driver": pack_before and pack_after, "pck_sha256": args[1],
		"driver_sha256": FileAccess.get_sha256(get_script().resource_path), "captures": captures,
		"engine": Engine.get_version_info().string, "adapter": adapter, "driver": driver, "audio": AudioServer.get_driver_name(),
		"scope": "Native hit clip held at 81ms. Unrelated canvas children hidden. Normal and recovery vs unlit recoil, same bones and positions. Negative control hides the skin. Luma delta uses Rec.709 weights on 8-bit output codes of fully opaque pixels. Controlled damage and burn clocks, not a full-scene perceptual test.",
		"actors": results}, "\t"))
	report.close()
	if errors.is_empty():
		print("TEST PASS: VerifyBurnFlashPixels %d" % checks)
	quit(0 if errors.is_empty() else 1)
