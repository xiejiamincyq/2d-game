extends Control

# Start-screen diorama in logical pixels, with the same specimens as the arena.
const Pixel = preload("res://scripts/ui/PixelUI.gd")
const HERO = preload("res://assets/art/actors/b1/player.png")
const RIFLE = preload("res://assets/art/actors/b1/rifle.png")
const Region = preload("res://scripts/ui/CampaignRegionIcon.gd")
var chapter := 1:
	set(value):
		chapter = clampi(value, 1, 6)
		queue_redraw()
const INK := Pixel.INK
const WALL := Color("2c1849")
const FLOOR := Color("61408a")
const DEEP := Color("483067")
const METAL := Color("5961ad")
const SHINE := Color("978ff0")
const GLASS := Color("087f92")
const FOAM := Color("1afbd7")

var _tick := 0
func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	resized.connect(queue_redraw)

func _lamp_color() -> Color:
	return Color("bd9560")

func _mist_offset(_index: int) -> Vector2:
	return Vector2.ZERO

func _draw() -> void:
	var zoom := maxf(1.0, floorf(minf(size.x / 320.0, size.y / 180.0)))
	draw_set_transform((size * 0.5).round(), 0.0, Vector2.ONE * zoom)
	var half_width := ceili(size.x / (2.0 * zoom))
	var half_height := ceili(size.y / (2.0 * zoom))
	_box(-half_width, -half_height, half_width * 2, half_height * 2, WALL)
	for x in range(-half_width, half_width, 24):
		_box(x, -half_height, 1, half_height + 37, INK)
		_box(x + 1, -half_height, 1, half_height + 37, DEEP)
	_box(-half_width, 35, half_width * 2, half_height, INK)
	_box(-half_width, 40, half_width * 2, half_height, FLOOR)
	for y in range(40, half_height, 15):
		_box(-half_width, y, half_width * 2, 1, WALL)
		_box(-half_width, y + 1, half_width * 2, 1, Color("7c56a4"))
	var columns := ceili(half_width / 27.0)
	for x in range(-columns, columns):
		_box(x * 27, 40, 1, half_height, WALL)
	for i in [-1, 1]:
		_pipe(i * 143, -half_height, half_height + 29, true)
		_pipe(i * 82, -half_height, half_height + 10, false)
		_pipe(i * 161, -half_height, half_height + 28, false)
		_grate(i * 69, 57)
		_grate(i * 39, 82)
		_box(i * 112 - 30, 39, 60, 6, DEEP)
		_box(i * 112 - 23, 45, 46, 3, DEEP)
	_box(-half_width, -half_height, half_width - 28, half_height + 39, Color("180829ee"))
	_box(-28, -half_height, 2, half_height + 39, DEEP)
	_tank(4, Region.actor_art(chapter, 0))
	_tank(109, Region.actor_art(chapter, 1))
	_box(33,-63,47,94,INK)
	_box(35,-61,43,88,METAL)
	_box(37,-58,39,80,WALL)
	for i in 6:
		_box(40,-54+12*i,33,9,DEEP)
		_box(43,-51+12*i,22,3,SHINE)
		_box(69,-51+12*i,2,3,_lamp_color() if i == _tick / 2 % 6 else GLASS)
	_box(21,44,62,6,DEEP)
	draw_texture_rect_region(HERO,Rect2(0,-32,84,84),Rect2(21,21,21,21))
	draw_texture_rect_region(RIFLE,Rect2(14,-28,84,84),Rect2(21,21,21,21))
	for i in 6:
		var offset := _mist_offset(i).round()
		draw_rect(Rect2(Vector2(12 + 17*i, 64+i%3*4) + offset, Vector2(12+5*i, 2)), Color("ab88ed57"))
	for x in [-38, -30, 26, 76, 90, 128, 149, 168]:
		_vine(x, -half_height, half_height - 70 + posmod(x * 17, 37))
	_crate(-158, 26)
	_crate(-131, 48)
	_crate(-161, 54)
	_crate(141, 26)
	_crate(123, 51)
	for x in [-161, -102, -87, 84, 102, 156]:
		_leaves(x, 86 + posmod(x, 9))

func _box(x: int, y: int, w: int, h: int, color: Color) -> void:
	draw_rect(Rect2(x, y, w, h), color)

func _pipe(x: int, y: int, height: int, copper: bool) -> void:
	_box(x - 6, y, 12, height, INK)
	_box(x - 4, y, 8, height, Color("994157") if copper else METAL)
	_box(x - 3, y, 3, height, Pixel.ORANGE if copper else SHINE)
	for row in range(y + 10, y + height, 34):
		_box(x - 8, row, 16, 8, INK)
		_box(x - 6, row + 2, 12, 4, DEEP)
		_box(x - 4, row + 2, 4, 4, SHINE)

func _tank(x: int, specimen: Texture2D) -> void:
	_box(x - 26, -61, 52, 96, INK)
	_box(x - 23, -56, 46, 82, FOAM)
	_box(x - 20, -54, 40, 77, GLASS)
	_box(x - 16, -52, 32, 72, Color("07526c"))
	for i in 8:
		var bx := x + (i * 11 % 32) - 16
		var by := 19 - (_tick * (i % 2 + 1) + i * 13) % 70
		_box(bx, by, 2, 2, FOAM)
	var bob := roundi(sin(_tick * 0.38 + signi(x)) * 2)
	var extent := specimen.get_size()
	var rect := Rect2(Vector2(x, -18 + bob) - extent, extent * 2.0)
	if x > 0:
		rect.size.x = -rect.size.x
	draw_texture_rect(specimen, rect, false)
	_box(x - 20, -47, 2, 36, Pixel.CREAM)
	_box(x + 18, -20, 2, 37, FOAM)
	_box(x - 19, 19, 38, 3, FOAM)
	for y in [-70, 22]:
		_box(x - 29, y, 58, 16, INK)
		_box(x - 26, y + 3, 52, 9, METAL)
		_box(x - 26, y + 3, 52, 2, SHINE)
		_box(x - 16, y + 4, 32, 8, INK)
		for lamp in 4:
			_box(x - 13 + lamp * 7, y + 6, 5, 4, Pixel.ORANGE if lamp != _tick % 4 else Pixel.GOLD)

func _vine(x: int, y: int, length: int) -> void:
	_box(x, y, 2, length, Color("359e50"))
	for j in range(2, length, 8):
		var side := 1 if (j / 8) % 2 == 0 else -1
		_box(x + 2 * side - 1, y + j, 5, 4, Pixel.LIME)
		_box(x + 4 * side - 1, y + j - 3, 4, 5, Pixel.LIME)

func _grate(x: int, y: int) -> void:
	_box(x - 9, y, 18, 10, DEEP)
	for i in 4:
		_box(x - 7 + i * 4, y + 2, 2, 6, INK)

func _crate(x: int, y: int) -> void:
	_box(x, y, 32, 27, INK)
	_box(x + 2, y + 2, 28, 22, Color("c34628"))
	_box(x + 3, y + 3, 26, 17, Color("fc801a"))
	_box(x + 2, y + 2, 28, 2, Pixel.GOLD)
	_box(x, y + 7, 32, 2, INK)
	for i in [5, 22]:
		_box(x + i, y + 4, 5, 8, INK)
		_box(x + i + 1, y + 5, 3, 5, METAL)

func _leaves(x: int, y: int) -> void:
	for i in range(-2, 3):
		for j in 5:
			var u := x + i * j * 2
			var v := y - j * (5 - absi(i))
			_box(u - 7, v - 5, 14, 12, INK)
			_box(u - 4, v - 3, 8, 9, GLASS)
			_box(u - 4, v - 3, 4, 5, FOAM)
