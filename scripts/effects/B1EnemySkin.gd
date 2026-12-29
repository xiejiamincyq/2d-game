extends Node2D
## Replacement pixel layer on each native Skin. The rig keeps its sockets,
## mirror, hit material and death lifetime. Read the sampled pose; never tick AI.
const Art := preload("res://scripts/effects/B1RegionalSprites.gd")
const CELL := 4.0
const INK := Color("180829")
const HOT := Color("ff673a")
const LIGHT := Color("fff4d5")
const GOLD := Color("ffda18")
const GLOW := Color("ffe8a6")
const SHOTS := ["sporeling", "salt_needler", "folio_lobber", "ember_spark", "capsule_planter"]
const PULSES := ["splitting_mote", "echo_sentinel", "root_commander"]

var role: String
var texture: Texture2D
var clip := ""
var frame := -1
var aim := Vector2.RIGHT
var clock: AnimationPlayer
var torso: Bone2D
var chest := Vector2.ZERO
var socket: Node2D
var nozzle := Vector2.ZERO
var ranged_pose := false
var lift := Vector2.ZERO

func bind(view: Node2D) -> void:
	name = "B1EnemySkin"
	role = view.scene_file_path.get_file().get_slice("_paper", 0)
	texture = Art.sprite(role)
	lift = Vector2.UP * (16.0 if role in ["rootling", "sporeling", "root_commander", "stone_carrier"] else 8.0)
	clock = view.player
	torso = view.skeleton.get_node("Torso")
	match role:
		"salt_needler":
			socket = torso.get_node("ArmR/ForearmR/HandR/NeedleGun/Muzzle")
		"ember_spark":
			socket = torso.get_node("ArmR/Nozzle/Muzzle")
		"folio_lobber":
			socket = torso.get_node("ArmR/ForearmR/HandR/Payload/Release")
		"rift_elite":
			socket = torso.get_node("ArmR/ForearmR/BladeR/Muzzle")
	var skin: Polygon2D = view.get_node("Facing/Skin")
	skin.self_modulate.a = 0.0
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	use_parent_material = true
	skin.add_child(self)
	set_process(false)

func sample(actor: CharacterBody2D) -> void:
	# Some warnings outlast the original keys. At the final sampled key
	# current_animation becomes empty while assigned_animation retains it.
	var next_clip := String(clock.assigned_animation)
	if next_clip.is_empty():
		return
	var steps := 8 if next_clip != "idle" else 4
	var phase := _phase(steps)
	if next_clip == "charge_warning":
		phase = clampi(int(steps * actor.charge_attack.elapsed / actor.charge_attack.WARNING), 0, steps - 1)
	var pose := ((torso.position - torso.rest.origin) / CELL).round().limit_length(2).round() * CELL
	var direction := Vector2.RIGHT
	var tip := Vector2.ZERO
	var shoot := role in SHOTS
	if role == "rift_elite":
		shoot = actor.basic_attack.mode == actor.basic_attack.Mode.SHARDS
	if next_clip.ends_with("warning") or next_clip.ends_with("attack") or next_clip == "charge":
		var world_dir: Vector2 = actor.attack_visual_direction
		if actor.basic_attack.is_active():
			world_dir = actor.basic_attack.direction
		elif actor.charge_attack.is_active():
			world_dir = actor.charge_attack.direction
		elif role == "capsule_planter":
			world_dir = actor.global_position.direction_to(actor.planned_plant_position)
		elif role in SHOTS:
			world_dir = actor.global_position.direction_to(actor.ranged_target_position)
		if world_dir != Vector2.ZERO:
			direction = to_local(actor.global_position + world_dir).normalized()
		if socket != null:
			tip = to_local(socket.global_position).snapped(Vector2.ONE * CELL)
	if clip == next_clip and frame == phase and chest == pose and aim.is_equal_approx(direction) and nozzle == tip and ranged_pose == shoot:
		return
	clip = next_clip
	frame = phase
	chest = pose
	aim = direction
	nozzle = tip
	ranged_pose = shoot
	queue_redraw()

func _phase(steps: int) -> int:
	return clampi(int(clock.current_animation_position * steps / maxf(clock.current_animation_length, 0.001)), 0, steps - 1)

func detach() -> void:
	# Only the native death animation runs autonomously after detachment.
	clip = "death"
	frame = 0
	set_process(true)
	queue_redraw()

func _process(_delta: float) -> void:
	var next := _phase(8)
	if next != frame:
		frame = next
		queue_redraw()

func _draw() -> void:
	if clip == "death":
		_draw_death()
		return
	var winding := clip.ends_with("warning")
	var releasing := clip.ends_with("attack") or clip == "charge"
	var shooting := ranged_pose
	var pulse := role in PULSES
	var art := texture
	var shift := chest + lift
	var upper := Vector2.ZERO
	var stride := 0.0
	if clip == "walk":
		stride = [0, 1, 1, 0, 0, -1, -1, 0][frame] * CELL
		shift.y -= absf(stride)
	elif winding:
		var tension := 1 if frame < 4 else 2
		upper = Vector2(-aim.x, 1.0) * CELL * tension
		if role == "rootling":
			art = Art.sprite("rootling_low")
			upper.y = 0
		if pulse:
			upper = Vector2.DOWN * CELL * tension
	elif releasing:
		var kick: int = [3, 3, 2, 2, 1, 1, 0, 0][frame]
		if clip == "charge":
			kick = 2
		if shooting:
			upper = -aim * CELL * kick
			if role == "sporeling" and frame < 5:
				art = Art.sprite("sporeling_shoot")
		elif pulse:
			upper.y = -kick * CELL
		else:
			shift += (aim * CELL * kick).snapped(Vector2.ONE * CELL)
			upper = aim * CELL * mini(kick, 1)
			if role == "rootling" and frame < 6:
				art = Art.sprite("rootling_bite")
	elif clip == "hit":
		upper = Vector2.LEFT * CELL * (2 if frame < 4 else 1)
	elif clip.ends_with("recovery"):
		upper = Vector2.DOWN * CELL * (1 if frame < 4 else 0)
	# Whole rows travel independently. Overlap the shoulders instead of
	# resampling the image when the knees bend or the weapon kicks.
	upper = upper.snapped(Vector2.ONE * CELL)
	var side := art.get_size()
	var top_left := -side * CELL * 0.5 + shift
	var cut := floorf(side.y * 0.7)
	upper.y = minf(upper.y, 2 * CELL)
	if upper.y < 0:
		shift.y += upper.y
		top_left.y += upper.y
		upper.y = 0
	var head := Vector2(side.x, cut)
	var hip := Vector2(side.x, side.y - cut)
	var lower_pos := top_left + Vector2(stride, cut * CELL)
	draw_texture_rect_region(art, Rect2(lower_pos, hip * CELL), Rect2(0, cut, hip.x, hip.y))
	draw_texture_rect_region(art, Rect2(top_left + upper, head * CELL), Rect2(Vector2.ZERO, head))
	if winding or releasing:
		var center := shift + upper
		if pulse:
			_draw_pulse(center, winding)
		elif shooting:
			_draw_muzzle(center, winding)
		elif clip == "charge" or clip == "charge_warning":
			_draw_speed(center, winding)
		else:
			_draw_claw(center, winding)

func _dot(at: Vector2, tint: Color, size: float = 4.0) -> void:
	draw_rect(Rect2(at.snapped(Vector2(3, 3)) - Vector2.ONE * floorf(size / 2.0), Vector2.ONE * size), tint)

func _draw_muzzle(center: Vector2, winding: bool) -> void:
	var origin := nozzle if socket != null else center + aim * 22.0
	# Keep the nozzle physically connected to the animated shoulder even
	# when the anatomical rig is longer than the compact pixel sprite.
	if socket != null and origin.distance_to(center) > 23:
		var hand := center + center.direction_to(origin) * 16.0
		var length := ceili(hand.distance_to(origin) / CELL)
		var metal := Color("91ffe4") if role == "rift_elite" else Color("a46a91")
		for i in length:
			_dot(hand.lerp(origin, float(i) / length), INK, 11)
		for i in length:
			_dot(hand.lerp(origin, float(i) / length), metal if i % 3 != 0 else LIGHT, 5)
	var color := Color("d4fa04") if role == "sporeling" else HOT
	if role in ["rift_elite", "capsule_planter"]:
		color = Color("ff63c8")
	if winding:
		var size := 5.0 + frame
		_dot(origin, INK, size + 4)
		_dot(origin, color, size)
		_dot(origin, LIGHT, size - 3)
		for side in [-1, 1]:
			_dot(origin + aim.orthogonal() * side * (18 - frame), GOLD)
	elif frame < 5:
		for axis in [aim, aim.orthogonal(), -aim.orthogonal()]:
			for i in range(4 - frame):
				_dot(origin + axis * (i * 5 + 4), color, 8.0 - i)
			_dot(origin + axis * (13 + frame * 3), GOLD)
		_dot(origin, LIGHT, 12 - frame)

func _draw_claw(center: Vector2, winding: bool) -> void:
	# Pull the talons back, then rake across the locked attack direction.
	var normal := aim.orthogonal()
	var cold := role in ["space_cutter", "rift_elite", "circling_shade"]
	var edge := Color("35f8f8") if cold else HOT
	if winding:
		for i in 3:
			var at := center + aim * (18 - frame + 3 * i) + normal * (19 + 4 * i)
			_dot(at, INK, 9)
			_dot(at, edge if frame < 5 else GOLD, 6)
			_dot(at + aim * 3, LIGHT, 3)
	elif frame < 6:
		for i in 10:
			var u := float(i) / 9.0
			var at := center + aim * (18 + 12 * sin(PI * u)) + normal * (5 + 21 * u - frame * 9)
			_dot(at, edge, 8 if i < 6 else 5)
			if i < 6:
				_dot(at + aim * 2, LIGHT)

func _draw_speed(center: Vector2, winding: bool) -> void:
	for side in [-1, 1]:
		var origin: Vector2 = center + aim.orthogonal() * side * 15
		if winding:
			_dot(origin + aim * (18 + frame), GOLD, 8)
			_dot(origin + aim * (21 + frame), LIGHT)
		else:
			for i in 6:
				_dot(origin - aim * (14 + i * 6 + (frame % 2) * 5), LIGHT if i < 3 else HOT, 6 - i * 0.5)

func _draw_pulse(center: Vector2, winding: bool) -> void:
	var size := 30 - 2 * frame if winding else 23 + 3 * frame
	for i in 8:
		var at := center + Vector2.from_angle(PI * 0.25 * i) * size
		_dot(at, HOT, 8 if winding else 6)
		_dot(at, LIGHT, 4 if winding else 3)

func _draw_death() -> void:
	var spread := 5.0 + frame * 3.0
	if frame < 4:
		var size := texture.get_size()
		var height := floorf(size.y * (1.0 - frame * 0.23))
		var src := Rect2(0, 0, size.x, height)
		var at := Vector2(-size.x * 0.5, size.y * 0.5 - height) * CELL + lift
		draw_texture_rect_region(texture, Rect2(at, src.size * CELL), src)
	for i in 7:
		var at := Vector2.from_angle(TAU * i / 7) * spread + Vector2.DOWN * (frame * frame * 0.5 - 10)
		_dot(at, GLOW if i % 2 == 0 else Color("ff63c8"), 8.0 - frame)
