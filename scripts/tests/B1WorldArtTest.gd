extends SceneTree
## Chapter materials must have distinct seam geometry, not a shared tinted
## atlas. A real renderer also verifies that these materials reach the viewport.
const Definitions = preload("res://scripts/campaign/ChapterRunDefinitions.gd")
const Materials = preload("res://scripts/world/B1FloorMaterials.gd")
const Portal = preload("res://scripts/world/SpawnPortal.gd")

var checks := 0
var failures := 0
var patterns := {}
var rendered := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("TEST FAIL: B1WorldArtTest "+label)

func run() -> void:
	for chapter in range(1,7):
		var tile := Materials.rasterize(chapter)
		check_tile(tile,chapter)
		await check_map(chapter,tile)
	if failures == 0:
		print("GPU maps sampled: %d" % rendered)
		print("TEST PASS: B1WorldArtTest %d" % checks)
	quit(1 if failures else 0)

func check_tile(tile: Image, chapter: int) -> void:
	var seams := PackedByteArray()
	var opaque := true
	var darkest: Color = Materials.INKS[chapter-1]
	var quiet := true
	for y in tile.get_height():
		for x in tile.get_width():
			var pixel := tile.get_pixel(x,y)
			seams.append(1 if pixel.is_equal_approx(darkest) else 0)
			opaque = opaque and pixel.a == 1.0
			quiet = quiet and pixel.get_luminance() < 0.50
	var label := "chapter %d "%chapter
	check(opaque and quiet,label+"translucent or overbright combat floor")
	check(seams.has(0) and seams.has(1),label+"lost relief")
	check(not patterns.has(seams),label+"another chapter uses the same joints")
	patterns[seams] = chapter
	check(Materials.get_tile(chapter) == Materials.get_tile(chapter),label+"tile not reused")

func check_map(chapter: int, tile: Image) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1280,720)
	view.world_2d = World2D.new()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.canvas_transform = Transform2D(0,Vector2(640,360))
	var map: Node2D = Definitions.get_definition(chapter).map.instantiate()
	map.map_seed = 521
	view.add_child(map)
	var label := "chapter %d "%chapter
	check(map.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,label+"smooths pixel art")
	var records: Array = map.layout.get_obstacle_descriptors()
	check(not records.is_empty() and map.layout.get_child_count() == records.size(),label+"missing modules")
	for i in records.size():
		var wall: Node2D = map.layout.get_child(i)
		var art: Node2D = wall.get_node_or_null("PropArt" if chapter == 6 else "Art")
		var shape: CollisionShape2D = wall.get_node("CollisionShape2D")
		var rect: Rect2 = records[i].rect
		check(art != null and art.footprint == rect.size and shape.shape.size == rect.size,label+"mis-sized art")
		check(shape.global_position.is_equal_approx(rect.get_center()),label+"contact point differs")
		var before := shape.global_transform
		wall.update_player_occlusion(rect.get_center(),true,1.0)
		check(shape.global_transform == before and not shape.disabled and wall.modulate.a == 1.0,label+"fade changed solidity")
		wall.update_player_occlusion(rect.get_center(),false,1.0)
		check(art != null and art.modulate.a == 1.0,label+"upper prop stayed translucent")
	if DisplayServer.get_name() != "headless":
		var portal := Portal.new()
		map.add_child(portal)
		portal.set_process(false)
		portal.configure(Vector2.ZERO)
		portal.advance(portal.warning_duration*0.5)
		await process_frame
		await RenderingServer.frame_post_draw
		var frame := view.get_texture().get_image()
		var matching := 0
		# Probe the outer part of spawn, beyond the runners and centre seams.
		for y in range(10,720,16):
			for x in range(10,1280,16):
				var uv := Vector2i(floori((x-640)/4.0),floori((y-360)/4.0))
				var expected := tile.get_pixel(posmod(uv.x,tile.get_width()),posmod(uv.y,tile.get_height()))
				if frame.get_pixel(x,y).is_equal_approx(expected):
					matching += 1
		check(matching > 700,label+"rendered floor no longer matches its material")
		var warning := frame.get_region(Rect2i(590,310,100,100)).get_data()
		portal.advance(portal.warning_duration*0.5)
		await process_frame
		await RenderingServer.frame_post_draw
		var burst := view.get_texture().get_image().get_region(Rect2i(590,310,100,100)).get_data()
		check(portal.state == Portal.State.BURST and warning != burst,label+"portal warning and burst look identical")
		rendered += 1
	view.free()
	await process_frame
