extends Node2D
## Layered arcade sprites follow the existing bones in Facing space.
## The director still owns combat timing, movement, sockets and targeting.
const GardenForge = preload("res://scripts/effects/B1BossGardenForge.gd")
const TideArchive = preload("res://scripts/effects/B1BossTideArchive.gd")
const BellRift = preload("res://scripts/effects/B1BossBellRift.gd")
const Regional = preload("res://scripts/effects/B1RegionalSprites.gd")
const RIGS := ["vine_guard", "furnace_foreman", "tide_shell", "spore_archivist", "bell_priest", "rift_observer"]
const EXTRA := {
	"B":"3b68c4", "b":"302451", "A":"54c8ff", "U":"7840c6", "F":"f54b98",
	"r":"9b2644", "D":"11646b", "w":"bbcee0",
}
const CELL := 4.0
const TURN_STEP := PI / 36.0
static var textures := {}

class Piece:
	var bone: Bone2D
	var sprite: Sprite2D
	var center: Vector2
	var rest_inverse: Transform2D
	var turn := 0

var chapter: int
var torso: Bone2D
var pieces: Array[Piece] = []

static func artwork(number: int) -> Array:
	if number <= 2: return GardenForge.layers(number)
	if number <= 4: return TideArchive.layers(number)
	return BellRift.layers(number)

func bind(view: Node2D) -> void:
	var rig := view.scene_file_path.get_file().get_slice("_paper", 0)
	chapter = RIGS.find(rig) + 1
	assert(chapter > 0)
	name = "B1BossSkin"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var skin: Polygon2D = view.get_node("Facing/Skin")
	torso = view.skeleton.get_node("Torso")
	var data := artwork(chapter)
	for index in data.size():
		var layer: Dictionary = data[index]
		var piece := Piece.new()
		piece.bone = view.skeleton.get_node(layer.bone)
		piece.rest_inverse = _rest_in_rig(piece.bone).affine_inverse()
		var rows: Array = layer.rows
		var center := Vector2i(rows[0].length() / 2, rows.size() / 2)
		piece.center = Vector2(Vector2i(layer.at) + center) * CELL
		var key := Vector2i(chapter, index)
		if not textures.has(key):
			textures[key] = _bake(rows, center, layer.get("flip", false))
		piece.sprite = Sprite2D.new()
		piece.sprite.texture = textures[key]
		piece.sprite.scale = Vector2.ONE * CELL
		piece.sprite.material = skin.material
		add_child(piece.sprite)
		pieces.append(piece)
	skin.self_modulate.a = 0.0
	skin.add_child(self)
	sample()

static func _rest_in_rig(bone: Bone2D) -> Transform2D:
	var rest := bone.rest
	var parent := bone.get_parent()
	while parent is Bone2D:
		rest = parent.rest * rest
		parent = parent.get_parent()
	return rest

static func _bake(rows: Array, center: Vector2i, mirror: bool) -> ImageTexture:
	# Transparent padding leaves room to turn a long claw or leaf.
	var width: int = rows[0].length()
	var half := ceili(Vector2(width, rows.size()).length() * 0.5) + 1
	var image := Image.create(half * 2, half * 2, false, Image.FORMAT_RGBA8)
	var palette := Regional.PALETTE.merged(EXTRA)
	for y in rows.size():
		assert(rows[y].length() == width)
		for x in width:
			var token: String = rows[y][width - 1 - x if mirror else x]
			if token != ".":
				image.set_pixel(half + x - center.x, half + y - center.y, Color(palette[token]))
	return ImageTexture.create_from_image(image)

func _process(_delta: float) -> void:
	sample()

func sample() -> void:
	# Detached death views keep their player without depending on the actor.
	var rig_from_world := global_transform.affine_inverse()
	var base := torso.position - torso.rest.origin
	for piece in pieces:
		var pose := rig_from_world * piece.bone.global_transform * piece.rest_inverse
		var offset := pose * piece.center - piece.center
		# Limit travel relative to the attachment while retaining the full stride.
		var shift := base + (offset - base).limit_length(CELL * 2.5)
		piece.sprite.position = piece.center + shift.snapped(Vector2.ONE * CELL)
		var next := clampi(roundi(pose.get_rotation() / TURN_STEP), -6, 6)
		if piece.turn != next:
			piece.turn = next
			piece.sprite.set_instance_shader_parameter("part_angle", TURN_STEP * next)
