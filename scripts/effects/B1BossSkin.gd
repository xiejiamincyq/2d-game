extends Node2D
## Layered arcade sprites follow the existing bones in Facing space.
## The director still owns combat timing, movement, sockets and targeting.
const GardenForge = preload("res://scripts/effects/B1BossGardenForge.gd")
const TideArchive = preload("res://scripts/effects/B1BossTideArchive.gd")
const BellRift = preload("res://scripts/effects/B1BossBellRift.gd")
const Crests = preload("res://scripts/effects/B1BossCrests.gd")
const Regional = preload("res://scripts/effects/B1RegionalSprites.gd")
const RIGS := ["vine_guard", "furnace_foreman", "tide_shell", "spore_archivist", "bell_priest", "rift_observer"]
const EXTRA := {
	"B":"3b68c4", "b":"302451", "A":"54c8ff", "U":"7840c6", "F":"f54b98",
	"r":"9b2644", "D":"11646b", "w":"bbcee0",
}
const CELL := 4.0
const TURN_STEP := PI / 36.0
static var textures := {}
static var portraits := {}
# One lit component or mirrored pair per move. Use the director's actual
# attack clock. Never move its bone, muzzle or collision shape for a tell.
const EMITTERS := {
	&"lash": [&"HandR"], &"roots": [&"FootL", &"FootR"], &"seeds": [&"Crown"],
	&"jet": [&"Door"], &"ram": [&"HandL", &"HandR"], &"vents": [&"Chimney"],
	&"ripple": [&"Carapace"], &"pincer": [&"PincerL", &"PincerR"], &"salt": [&"Jaw"],
	&"page": [&"PageL", &"PageR"], &"seal": [&"Spine"], &"brood": [&"Cap"],
	&"bell": [&"Clapper"], &"pendant": [&"PendantL", &"PendantR"], &"crown": [&"Crown"],
	&"beam": [&"Pupil"], &"probes": [&"ProbeL", &"ProbeR"], &"refract": [&"Beacon"],
}
const PEAK_PALETTES := [
	{"G":"07945e", "l":"87f02e", "L":"fff533", "s":"fff4d5", "P":"ff344d"},
	{"O":"ff3b20", "o":"ba1747", "Y":"fff1ad", "m":"76353a", "M":"ff9150"},
	{"R":"fa2563", "r":"8d2149", "O":"ff7843", "A":"4589fa", "T":"3affee"},
	{"W":"ffe9ab", "w":"ffac64", "C":"fff4d5", "T":"ff67be", "M":"b04881"},
	{"Y":"fff0aa", "O":"ff9b2e", "o":"e33c26", "T":"ff4666", "C":"ffc8ab"},
	{"U":"a224a5", "V":"ff77b5", "A":"9365ff", "P":"ff6238", "F":"ff343c"},
]

class Piece:
	var bone: Bone2D
	var sprite: Sprite2D
	var center: Vector2
	var rest_inverse: Transform2D
	var turn := 0
	var min_phase := 1
	var peak_texture: Texture2D
	var signal_tip := false

var chapter: int
var torso: Bone2D
var pieces: Array[Piece] = []
var phase := 1
var _combat: Node
var _pulse := Node2D.new()
var _points := PackedVector2Array()
var _power := 0
var _transition := -1
var _entrance := -1


static func artwork(number: int) -> Array:
	if number <= 2: return GardenForge.layers(number)
	if number <= 4: return TideArchive.layers(number)
	return BellRift.layers(number)

# The same masters supply map portraits and the in-battle crest.
static func portrait(number: int) -> Texture2D:
	if number < 1 or number > RIGS.size():
		return null
	if not portraits.has(number):
		var image := Image.create(56, 56, false, Image.FORMAT_RGBA8)
		for layer in artwork(number):
			_paint(image, layer.rows, layer.at + Vector2i(28, 31), layer.get("flip", false), {})
		portraits[number] = ImageTexture.create_from_image(image)
	return portraits[number]

# A single hit can queue both transitions. The bar and body show the
# form that is actually emerging before progressing to the next one.
static func displayed_phase(combat: Node) -> int:
	if combat.state in [combat.State.TRANSITION_1, combat.State.TRANSITION_2]:
		if combat.state_elapsed >= combat.TRANSITION_SECONDS * (5.0 / 12.0):
			return combat.current_phase + 1
	return maxi(1, combat.current_phase)

func bind(view: Node2D) -> void:
	var rig := view.scene_file_path.get_file().get_slice("_paper", 0)
	chapter = RIGS.find(rig) + 1
	assert(chapter > 0)
	name = "B1BossSkin"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var skin: Polygon2D = view.get_node("Facing/Skin")
	torso = view.skeleton.get_node("Torso")
	_combat = view.get_parent().get_attack_director()
	var data := Crests.layers(chapter) + artwork(chapter)
	var tips := {}
	for index in data.size():
		var layer: Dictionary = data[index]
		var piece := Piece.new()
		piece.min_phase = layer.get("phase", 1)
		piece.bone = view.skeleton.get_node(layer.bone)
		# Multi-layer pages have one tip, while the furnace has two stacks.
		if piece.min_phase == 1 and not tips.has(piece.bone):
			piece.signal_tip = true
			tips[piece.bone] = true
		elif piece.min_phase == 2 and chapter == 2:
			piece.signal_tip = true
		piece.rest_inverse = _rest_in_rig(piece.bone).affine_inverse()
		var rows: Array = layer.rows
		var center := Vector2i(rows[0].length() / 2, rows.size() / 2)
		piece.center = Vector2(Vector2i(layer.at) + center) * CELL
		var key := Vector3i(chapter, index, 1)
		if not textures.has(key):
			var flip: bool = layer.get("flip", false)
			textures[key] = _bake(rows, center, flip, {})
			textures[Vector3i(chapter, index, 3)] = _bake(rows, center, flip, PEAK_PALETTES[chapter - 1])
		piece.peak_texture = textures[Vector3i(chapter, index, 3)]
		piece.sprite = Sprite2D.new()
		piece.sprite.texture = textures[key]
		piece.sprite.scale = Vector2.ONE * CELL
		piece.sprite.material = skin.material
		add_child(piece.sprite)
		pieces.append(piece)
	_pulse.draw.connect(_draw_signals)
	add_child(_pulse)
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

static func _bake(rows: Array, center: Vector2i, mirror: bool, overrides: Dictionary) -> ImageTexture:
	# Transparent padding leaves room to turn a long claw or leaf.
	var width: int = rows[0].length()
	var half := ceili(Vector2(width, rows.size()).length() * 0.5) + 1
	var image := Image.create(half * 2, half * 2, false, Image.FORMAT_RGBA8)
	_paint(image, rows, Vector2i(half, half) - center, mirror, overrides)
	return ImageTexture.create_from_image(image)

static func _paint(image: Image, rows: Array, at: Vector2i, mirror: bool, overrides: Dictionary) -> void:
	var palette := Regional.PALETTE.merged(EXTRA).merged(overrides, true)
	var width: int = rows[0].length()
	for y in rows.size():
		assert(rows[y].length() == width)
		for x in width:
			var token: String = rows[y][width - 1 - x if mirror else x]
			if token != ".":
				image.set_pixel(at.x + x, at.y + y, Color(palette[token]))

func _process(_delta: float) -> void:
	sample()

func _exit_tree() -> void:
	# The native death clip is reparented. Keep its final form, never the
	# departed director or an attack cue from the last living frame.
	_combat = null

func sample() -> void:
	var action := &""
	var buildup := 0.0
	var strike := 0.0
	var change := -1
	var entering := -1
	if is_instance_valid(_combat) and not _combat.is_queued_for_deletion() and _combat.state != _combat.State.DEATH:
		if _combat.state == _combat.State.ENTRANCE:
			entering = clampi(int(_combat.state_elapsed / _combat.ENTRANCE_SECONDS * 18), 0, 18)
		elif _combat.state in [_combat.State.TRANSITION_1, _combat.State.TRANSITION_2]:
			change = clampi(int(_combat.state_elapsed / _combat.TRANSITION_SECONDS * 12), 0, 12)
		var form := displayed_phase(_combat)
		if phase != form:
			phase = form
			for i in pieces.size():
				pieces[i].sprite.texture = pieces[i].peak_texture if phase == 3 else textures[Vector3i(chapter, i, 1)]
		if not _combat.target_hidden and _combat.action_stage == _combat.Stage.WARNING:
			action = _combat.action
			buildup = clampf(_combat.action_elapsed / _combat.DURATIONS[action][0], 0, 1)
		elif not _combat.target_hidden and _combat.action_stage == _combat.Stage.ACTIVE:
			action = _combat.action
			strike = clampf(1.0 - _combat.action_elapsed / 0.12, 0, 1)
	var emitters: Array = EMITTERS.get(action, [])
	var points := PackedVector2Array()
	var rig_from_world := global_transform.affine_inverse()
	var base := torso.position - torso.rest.origin
	for piece in pieces:
		piece.sprite.visible = phase >= piece.min_phase
		if not piece.sprite.visible:
			continue
		var pose := rig_from_world * piece.bone.global_transform * piece.rest_inverse
		var offset := pose * piece.center - piece.center
		# Limit travel relative to the attachment while retaining the full stride.
		var shift := base + (offset - base).limit_length(CELL * 2.5)
		var emitter := (piece.min_phase == 1 or piece.signal_tip) and piece.bone.name in emitters
		if emitter:
			# A four-unit recoil on the emitting part, in addition to the
			# native swing. Lift the tip during anticipation, snap on release.
			shift.y += CELL * (strike - buildup)
			shift.x += CELL * signf(piece.center.x) * (strike - buildup)
		piece.sprite.position = piece.center + shift.snapped(Vector2.ONE * CELL)
		if emitter and piece.signal_tip:
			points.append(piece.sprite.position)
		var next := clampi(roundi(pose.get_rotation() / TURN_STEP), -6, 6)
		if piece.turn != next:
			piece.turn = next
			piece.sprite.set_instance_shader_parameter("part_angle", TURN_STEP * next)

	var strength := ceili((buildup + strike) * 5)
	if strength != _power or points != _points or change != _transition or entering != _entrance:
		_points = points
		_power = strength
		_transition = change
		_entrance = entering
		_pulse.queue_redraw()

func _draw_signals() -> void:
	if _power > 0:
		for tip in _points:
			# The glint stays on the sprite. Ground marks continue to denote
			# the attack geometry, not extra sparks or a second warning zone.
			var radius := (_power + 1) * 2
			var horizontal := Rect2(tip - Vector2(radius, 2), Vector2(radius * 2, 4))
			var vertical := Rect2(tip - Vector2(2, radius), Vector2(4, radius * 2))
			_pulse.draw_rect(horizontal.grow(2), Color("4b153b"))
			_pulse.draw_rect(vertical.grow(2), Color("4b153b"))
			_pulse.draw_rect(horizontal, Color("ffda18"))
			_pulse.draw_rect(vertical, Color("ffda18"))
			_pulse.draw_rect(Rect2(tip - Vector2(4, 4), Vector2(8, 8)), Color("fff4d5"))
	if _entrance >= 0 or _transition >= 0:
		var span := _entrance if _entrance >= 0 else _transition
		var end := 18 if _entrance >= 0 else 12
		var width := mini(span, end - span) * 4
		for side in [-1, 1]:
			var y := 36 - roundi(float(span) * 20 / end) * 4
			var x: float = side * (52 + 2 * span) - width * 0.5
			_pulse.draw_rect(Rect2(x, y, width, 4), Color("fff4d5"))
			_pulse.draw_rect(Rect2(x, y + 4, width, 4), Color("ffda18"))
