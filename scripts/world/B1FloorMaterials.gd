extends RefCounted
## Six quiet floor materials at 4 world units per pixel. Each atlas repeats at
## 960 x 768, independent of map seed and of the position of the real walls.
const INKS := [Color("382953"), Color("332233"), Color("20364b"),
	Color("312235"), Color("302444"), Color("192044")]
const FACES := [Color("4b386d"), Color("483241"), Color("2c4a61"),
	Color("463044"), Color("42345a"), Color("282f58")]
const TRIMS := [Color("56427a"), Color("593f49"), Color("36536c"),
	Color("51384b"), Color("4f3e63"), Color("303c6d")]
const SIZES := [Vector2i(24,16), Vector2i(40,32), Vector2i(30,16),
	Vector2i(48,8), Vector2i(24,12), Vector2i(60,48)]
static var _tiles := {}

static func get_tile(chapter: int) -> Texture2D:
	if _tiles.has(chapter):
		return _tiles[chapter]
	var texture := ImageTexture.create_from_image(rasterize(chapter))
	_tiles[chapter] = texture
	return texture

static func rasterize(chapter: int) -> Image:
	var image := Image.create(240,192,false,Image.FORMAT_RGBA8)
	var size: Vector2i = SIZES[chapter - 1]
	var ink: Color = INKS[chapter - 1]
	var body: Color = FACES[chapter - 1]
	var lip: Color = TRIMS[chapter - 1]
	image.fill(ink)
	for y in range(0,image.get_height(),size.y):
		var row := floori(float(y)/size.y)
		var stagger := 0
		match chapter:
			3, 5: stagger = (row % 2) * (size.x >> 1)
			4: stagger = (row % 3) * 16
		for x in range(-stagger,image.get_width(),size.x):
			var at := Vector2i(x,y)
			var id := posmod((posmod(x,240)+17)*(row+7)+row*31,29)
			var top := body.lerp(lip if id < 15 else ink, (id % 5) * 0.055)
			image.fill_rect(Rect2i(at+Vector2i.ONE,size-Vector2i.ONE), top)
			image.fill_rect(Rect2i(x+2,y+1,size.x-3,1),lip)
			match chapter:
				1: _lab(image,at,id,ink)
				2: _casting(image,at,id,ink,lip)
				3: _salt(image,at,id,lip)
				4: _oak(image,at,id,lip)
				5: _slate(image,at,id,ink,lip)
				6: _circuit(image,at,id,ink,lip)
	return image

static func _lab(image: Image, at: Vector2i, id: int, ink: Color) -> void:
	if id == 3:
		image.fill_rect(Rect2i(at+Vector2i(4,3),Vector2i(16,11)),ink)
		for x in range(6,20,3):
			image.fill_rect(Rect2i(at+Vector2i(x,4),Vector2i(1,9)),Color("5d4d80"))
	elif id < 5:
		for i in 3:
			image.fill_rect(Rect2i(at+Vector2i(6+i*2,9-i),Vector2i(3,1)),ink)
	elif id == 7:
		# Dull clusters of moss cling to the joints.
		for i in 5:
			image.fill_rect(Rect2i(at+Vector2i(2+i*3,14-posmod(i*7,3)),Vector2i(3,2)),Color("355465"))
		image.fill_rect(Rect2i(at+Vector2i(7,11),Vector2i(2,2)),Color("4c6771"))

static func _casting(image: Image, at: Vector2i, id: int, ink: Color, lip: Color) -> void:
	for dx in [3,35]:
		for dy in [3,27]:
			image.fill_rect(Rect2i(at+Vector2i(dx,dy),Vector2i(2,2)),ink)
			image.fill_rect(Rect2i(at+Vector2i(dx,dy+2),Vector2i(2,1)),lip)
	if id < 5:
		for i in 4:
			var slot := at + Vector2i(9,9+i*4)
			image.fill_rect(Rect2i(slot,Vector2i(22,3)),ink)
			image.fill_rect(Rect2i(slot+Vector2i(2,1),Vector2i(14,1)),Color("783f3c"))
	elif id % 4 == 0:
		for i in 3:
			image.fill_rect(Rect2i(at+Vector2i(13+i*2,18-i*2),Vector2i(2,5)),lip)

static func _salt(image: Image, at: Vector2i, id: int, lip: Color) -> void:
	if id % 7 == 0:
		for i in range(-2,3):
			image.fill_rect(Rect2i(at+Vector2i(10+i*2,7+absi(i)),Vector2i(2,1)),Color("496982"))
			image.fill_rect(Rect2i(at+Vector2i(18+i*2,11-absi(i)),Vector2i(2,1)),lip)
	elif id < 12:
		image.fill_rect(Rect2i(at+Vector2i(2,12),Vector2i(6,2)),lip)
		image.fill_rect(Rect2i(at+Vector2i(9,11),Vector2i(2,1)),lip)

static func _oak(image: Image, at: Vector2i, id: int, lip: Color) -> void:
	if id < 13:
		image.fill_rect(Rect2i(at+Vector2i(4+id,4),Vector2i(15,1)),lip)
		image.fill_rect(Rect2i(at+Vector2i(20+id,5),Vector2i(8,1)),lip)
	if id % 5 == 0:
		image.fill_rect(Rect2i(at+Vector2i(2,4),Vector2i(2,2)),Color("654351"))

static func _slate(image: Image, at: Vector2i, id: int, ink: Color, lip: Color) -> void:
	image.fill_rect(Rect2i(at+Vector2i(1,1),Vector2i(2,1)),ink)
	if id < 7:
		image.fill_rect(Rect2i(at+Vector2i(4+id,8),Vector2i(5,1)),lip)
	elif id == 15:
		for offset in [Vector2i(8,6),Vector2i(12,8),Vector2i(17,5)]:
			image.fill_rect(Rect2i(at+offset,Vector2i(2,1)),Color("785174"))

static func _circuit(image: Image, at: Vector2i, id: int, ink: Color, lip: Color) -> void:
	var bus := Color("374679")
	for x in [4,54]:
		image.fill_rect(Rect2i(at+Vector2i(x,6),Vector2i(2,16)),ink)
		image.fill_rect(Rect2i(at+Vector2i(x,23),Vector2i(2,3)),bus)
	if id % 3 != 0:
		for y in [28,32]:
			image.fill_rect(Rect2i(at+Vector2i(36,y),Vector2i(24,1)),bus)
			for i in range(1,9):
				image.fill_rect(Rect2i(at+Vector2i(36-i,y+i),Vector2i.ONE),bus)
			image.fill_rect(Rect2i(at+Vector2i(19,y+8),Vector2i(10,1)),bus)
			image.fill_rect(Rect2i(at+Vector2i(16,y+7),Vector2i(3,3)),bus)
	for at_star in [Vector2i(12+id,9),Vector2i(37-id,21),Vector2i(46,38)]:
		image.fill_rect(Rect2i(at+at_star,Vector2i.ONE),Color("566799"))
	if id < 12:
		image.fill_rect(Rect2i(at+Vector2i(18,9),Vector2i(7,1)),lip)
		image.fill_rect(Rect2i(at+Vector2i(21,6),Vector2i(1,7)),bus)
