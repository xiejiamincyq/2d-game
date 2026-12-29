extends SceneTree
## Inspect the same layered actors instantiated by the six campaign maps.
const Player = preload("res://scripts/actors/Player.gd")
const ACTORS := [
	preload("res://scripts/actors/NurseryVineBoss.gd"),
	preload("res://scripts/actors/FoundryFurnaceBoss.gd"),
	preload("res://scripts/actors/SaltTideBoss.gd"),
	preload("res://scripts/actors/ArchiveArchivistBoss.gd"),
	preload("res://scripts/actors/EchoBellPriestBoss.gd"),
	preload("res://scripts/actors/RiftObserverBoss.gd")
]
var checks := 0
var failed := false

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, issue: String) -> void:
	checks += 1
	if not ok:
		failed = true
		push_error("B1BossSkinTest: " + issue)

func _pose(view: Node2D, art: Node2D, clip: String, phase: float) -> Array:
	check(view.sample_clip(clip, view.player.get_animation(clip).length * phase), clip)
	art.sample()
	var state := []
	for part in art.pieces:
		state.append(Vector3(part.sprite.position.x, part.sprite.position.y, part.turn))
	return state

func _run() -> void:
	var signatures := []
	for number in range(1, 7):
		var host := Node2D.new()
		root.add_child(host)
		var player := Player.new()
		player.position = Vector2.RIGHT * 250
		host.add_child(player)
		player.set_physics_process(false)
		var boss = ACTORS[number - 1].new()
		boss.setup(number, host, player)
		host.add_child(boss)
		boss.set_physics_process(false)
		var view: Node2D = boss.get_visual_node()
		var mesh: Polygon2D = view.get_node("Facing/Skin")
		var art: Node2D = mesh.get_node("B1BossSkin")
		check(art.chapter == number and art.pieces.size() >= 5, "wrong chapter art")
		check(mesh.self_modulate.a == 0 and art.is_visible_in_tree(), "competing skins")
		var signature := []
		for part in art.pieces:
			check(part.bone is Bone2D and view.skeleton.is_ancestor_of(part.bone), "detached sprite")
			check(part.sprite.material == boss.boss_flash_material, "lost hit feedback")
			check(part.sprite.position == part.sprite.position.snapped(Vector2.ONE * 4), "off-grid part")
			var pixels: Image = part.sprite.texture.get_image()
			check(pixels.get_used_rect().has_area(), "empty layer")
			signature.append(hash(pixels.get_data()))
		check(not signatures.has(signature), "reused another region's boss")
		signatures.append(signature)
		var idle := _pose(view, art, "idle", 0.0)
		var anchor: Vector2 = boss.global_position
		var action: String = boss.get_attack_director().DURATIONS.keys()[0]
		var warning := _pose(view, art, action + "_warning", 0.83)
		var strike := _pose(view, art, action + "_attack", 0.28)
		check(warning != idle and warning != strike, "unreadable attack " + action)
		view.set_facing_left(true)
		check(_pose(view, art, action + "_attack", 0.28) == strike, "double mirroring")
		check(boss.global_position == anchor, "pose moved hitbox")
		boss._release_death_visual()
		check(view.get_parent() == host and view.is_ancestor_of(art), "lost death layers")
		check(view.player.current_animation == "death", "detached without native clip")
		host.free()
	if not failed: print("TEST PASS: B1BossSkinTest %s" % checks)
	quit(1 if failed else 0)
