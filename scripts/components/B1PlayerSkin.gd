extends Node2D
## Pixel cutouts follow the chapter skeleton. Cosmetic offsets never affect
## projectile launch at the native wrist marker or the player's collider.
const BODY := preload("res://assets/art/actors/b1/player.png")
const GUN := preload("res://assets/art/actors/b1/rifle.png")
const FLASH := preload("res://assets/art/shaders/b1_player_flash.gdshader")
const CELL := 21
const ZOOM := 4
const TIPS := [Vector2(10.5, 14), Vector2(14.5, 1), Vector2(5, 13.5), Vector2(16, 13.5)]
const ORANGE := Color("ff8022")
const CREAM := Color("fffae0")
const INK := Color("180829")
const CYAN := Color("33ffea")

var view: Node2D
var mask_only := false
var frame := 0
var body_origin := Vector2.ZERO
var left_step := 0
var right_step := 0
var roll := 0.0
var muzzle := Vector2.ZERO
var aim := Vector2.RIGHT
var shot_age := 1.0
var hit_age := 1.0
var shield_hit := false
var charged := false
var fallen := false
var flash_level := 0.0

func attach(actor: Node2D, silhouette := false) -> void:
	view = actor
	mask_only = silhouette
	name = "PixelSkin"
	for face in view.DIRECTIONS:
		var side: Node2D = view.get_node(face)
		side.get_node("Skin").hide()
		var weapon := side.get_node("Skeleton2D/Torso/ArmR/ForearmR/HandR/Weapon")
		weapon.get_node("Pistol").hide()
		weapon.get_node("CopperSlide").hide()
	# The rig is scaled in world units. The cutouts have their own 4x grid.
	scale = Vector2.ONE / view.scale
	texture_filter = TEXTURE_FILTER_NEAREST
	if not mask_only:
		var paint := ShaderMaterial.new()
		paint.shader = FLASH
		material = paint
	view.add_child(self)

func sample(shot: float, hit: float, shield: bool, overdrive: bool) -> void:
	if not is_inside_tree():
		return
	frame = view.DIRECTIONS.find(view.facing)
	var torso: Bone2D = view.get_node(view.facing + "/Skeleton2D/Torso")
	var weapon: Bone2D = torso.get_node("ArmR/ForearmR/HandR/Weapon")
	muzzle = to_local(view.get_muzzle_position()).round()
	aim = Vector2.RIGHT.rotated(weapon.global_rotation - global_rotation)
	# The compact weapon marker belongs to the native pistol. Extend only the
	# visible B1 barrel past the ponytail and the left shoulder in those views.
	if frame == 1:
		muzzle += (aim * (27.0 if aim.x < -0.22 else 16.0)).round()
	elif frame == 2:
		muzzle += (aim * 10.0).round()
	fallen = view.clip == "death"
	shot_age = shot if view.clip not in ["entrance", "death", "dash"] else 1.0
	hit_age = hit
	shield_hit = shield
	charged = overdrive
	roll = roundf(torso.rotation * 8.0) / 8.0 if fallen else 0.0
	var shoulder := to_local(torso.global_position)
	var head := to_local(torso.get_node("Head").global_position)
	var tilt := clampf(head.x - shoulder.x, -7.0, 7.0)
	var stance := shoulder + Vector2(0.0 if fallen else tilt, 13)
	if not fallen:
		if hit_age < 0.19:
			var stagger := 1.0 - hit_age / 0.19
			stance += Vector2(-7.0 if aim.x >= 0 else 7.0, -4.0) * stagger * stagger
		elif shot_age < 0.055:
			stance -= aim * (3 if shot_age < 0.032 else 1)
	body_origin = stance.round()
	var stride := sin(float(torso.get_node("LegL").rotation)) * 12.0
	left_step = mini(0, roundi(stride))
	right_step = mini(0, roundi(-stride))
	var brightness := 0.92 if hit_age < 0.051 else (0.55 if hit_age >= 0.095 and hit_age < 0.137 else 0.0)
	if flash_level != brightness:
		flash_level = brightness
		material.set_shader_parameter("flash", flash_level)
	queue_redraw()

func copy_body(source: Node2D) -> void:
	frame = source.frame
	body_origin = source.body_origin
	roll = source.roll
	left_step = source.left_step
	right_step = source.right_step
	queue_redraw()

func _draw() -> void:
	var cell := Vector2(frame % 2, frame >> 1) * CELL
	var back := frame == 1
	if back and not mask_only and not fallen:
		_draw_gun(cell)
	draw_set_transform(body_origin, roll)
	# Split boots at the ankle row so actual leg swings lift alternating feet.
	var corner := Vector2(-42, -60)
	draw_texture_rect_region(BODY, Rect2(corner + Vector2(0, 64 + left_step), Vector2(40, 20)), Rect2(cell + Vector2(0, 16), Vector2(10, 5)))
	draw_texture_rect_region(BODY, Rect2(corner + Vector2(40, 64 + right_step), Vector2(44, 20)), Rect2(cell + Vector2(10, 16), Vector2(11, 5)))
	draw_texture_rect_region(BODY, Rect2(corner, Vector2(21, 16) * ZOOM), Rect2(cell, Vector2(21, 16)))
	draw_set_transform(Vector2.ZERO)
	if mask_only:
		return
	if not back and not fallen:
		_draw_gun(cell)
	if shot_age < 0.057:
		_draw_flare()
	if hit_age < 0.21:
		_draw_impact()

func _draw_gun(cell: Vector2) -> void:
	var delta_angle := wrapf(aim.angle() - float(view.ANGLES[view.facing]), -PI, PI)
	var kick := 0.0
	if shot_age < 0.068:
		kick = 6.0 if shot_age < 0.035 else 3.0
	var anchor := (muzzle - aim * kick).round()
	draw_set_transform(anchor, snappedf(delta_angle, PI / 16.0))
	draw_texture_rect_region(GUN, Rect2(-TIPS[frame] * ZOOM, Vector2.ONE * CELL * ZOOM), Rect2(cell, Vector2.ONE * CELL))
	draw_set_transform(Vector2.ZERO)

func _draw_flare() -> void:
	var hot := shot_age < 0.035
	var center := (muzzle + aim * (8 if hot else 13)).round()
	var radius := 12 if hot else 7
	# Keep the dash charge bar readable when firing straight down.
	if center.y > 12.0:
		center.y = 12.0
		radius = 10 if hot else 7
	var rim := Color("b855ff") if charged else ORANGE
	var fill := CYAN if charged else Color("ffe327")
	for axis in [Vector2.RIGHT, Vector2.DOWN]:
		var size: Vector2 = axis * radius + axis.orthogonal().abs() * 4
		draw_rect(Rect2(center - size, size * 2), rim)
	draw_rect(Rect2(center - Vector2(7, 7), Vector2(14, 14)), fill)
	draw_rect(Rect2(center - Vector2(4, 4), Vector2(8, 8)), CREAM)
	for side in [-1, 1]:
		var ember: Vector2 = center + aim * 12.0 + aim.orthogonal() * (12.0 * side)
		if ember.y < 20.0 or absf(ember.x) > 32.0:
			draw_rect(Rect2(ember.round(), Vector2(4, 4)), fill)

func _draw_impact() -> void:
	var phase := hit_age / 0.21
	var color := CYAN if shield_hit else Color("ff374e")
	for index in 8:
		var ray := Vector2.RIGHT.rotated((index + 0.5) * PI / 4.0)
		var origin := Vector2(0, -18) + ray * (29 + 22 * phase)
		var count := 4 - floori(phase * 3)
		for step in count:
			var point := (origin + ray * 4.0 * step).snapped(Vector2(2, 2))
			draw_rect(Rect2(point - Vector2(3, 3), Vector2(6, 6)), INK)
			draw_rect(Rect2(point - Vector2(2, 2), Vector2(4, 4)), CREAM if step == 0 else color)
