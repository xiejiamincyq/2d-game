extends Node
## Player owns normal visual time. Only terminal death uses paused UI time.
const Actor = preload("res://scenes/actors/native/player_paper_v1.tscn")
const PixelSkin = preload("res://scripts/components/B1PlayerSkin.gd")
var skin: Node2D
var flash_age := 1.0
var shield_hit := false
var target: Node2D
var view: Node2D
var shot_remaining := 0.0
var death_seconds := -1.0

func setup(player: Node2D) -> Node2D:
	target = player
	process_mode = PROCESS_MODE_ALWAYS
	view = Actor.instantiate()
	view.name = "NativePlayer"
	view.scale = Vector2.ONE * target.PLAYER_SIZE_SCALE
	target.add_child(view)
	skin = PixelSkin.new()
	skin.attach(view)
	target.health.died.connect(_begin_death)
	advance(0)
	return view

func advance(delta: float) -> void:
	# Detached build fixtures may initialize Player before Skeleton2D enters a tree.
	if death_seconds >= 0 or not view.is_inside_tree():
		return
	shot_remaining = maxf(0, shot_remaining - delta)
	flash_age += delta
	sync_attributes()
	view.set_aim(Vector2.RIGHT.rotated(target.gun_angle))
	if target.entrance_active:
		view.sample_clip("entrance", target.entrance_elapsed)
	elif target.dash_active:
		view.sample_clip("dash", target.dash_duration - target.dash_timer)
	elif target.visual_hit_timer > 0.38:
		view.sample_clip("hit", 0.6 - target.visual_hit_timer)
	elif shot_remaining > 0:
		view.sample_moving_shot("walk" if target.velocity.length_squared() > 1 else "idle", target.visual_elapsed, 0.16 - shot_remaining)
	else:
		view.sample_clip("walk" if target.velocity.length_squared() > 1 else "idle", target.visual_elapsed)
	if target.weapon_aim_point.is_finite():
		view.aim_hand_at(target.weapon_aim_point)
	skin.sample(flash_age, 0.6 - target.visual_hit_timer, shield_hit, target.overdrive_active)

func impact(shield: bool) -> void:
	shield_hit = shield
	if death_seconds < 0:
		advance(0)

func sync_attributes() -> void:
	view.position = Vector2(0, target.entrance_visual_offset)
	view.modulate = Color.WHITE
	if target.visual_hit_timer > 0.36:
		view.modulate = Color(0.55, 1, 1) if shield_hit else Color(1, 0.56, 0.62)
	view.modulate.a = 0.42 if target.is_stealthed() else 1.0

func prepare_shot(direction: Vector2, aim_point: Vector2 = Vector2.INF) -> Vector2:
	shot_remaining = 0.16
	view.set_aim(direction)
	view.sample_moving_shot("walk" if target.velocity.length_squared() > 1 else "idle", target.visual_elapsed, 0)
	view.aim_hand_at(aim_point)
	# Keep the return stroke visible even when the weapon fires above 20 Hz.
	if flash_age >= 0.062:
		flash_age = 0.0
	skin.sample(flash_age, 0.6 - target.visual_hit_timer, shield_hit, target.overdrive_active)
	return view.get_muzzle_position()

func _begin_death() -> void:
	death_seconds = 0
	sync_attributes()
	view.sample_clip("death", 0)
	skin.sample(1.0, 1.0, false, false)

func _process(delta: float) -> void:
	if death_seconds >= 0 and death_seconds < 0.55:
		death_seconds = minf(0.55, death_seconds + delta)
		view.sample_clip("death", death_seconds)
		skin.sample(1.0, 1.0, false, false)
