extends RefCounted
## Draw opaque floor first. Chapter scripts mark real passages and room edges
## above it. Only physical scenery and the rim receive a high-contrast outline.
const Materials = preload("res://scripts/world/B1FloorMaterials.gd")
const Art = preload("res://scripts/world/B1WorldArt.gd")
const RAIL = preload("res://assets/art/environment/b1/rail.png")
const DOOR = preload("res://assets/art/environment/b1/door.png")
const PLANTER = preload("res://assets/art/environment/b1/planter.png")
const GREENHOUSE = preload("res://assets/art/environment/b1/greenhouse.png")
const TANK = preload("res://assets/art/environment/b1/tanks.png")
const TINT := [Color("ddfff9"),Color("ffbd9c"),Color("9de5fa"),
	Color("ffb9cd"),Color("e5c9ff"),Color("b2deff")]

static func draw_deck(canvas: Node2D, area: Rect2, chapter: int) -> void:
	var tile := Materials.get_tile(chapter)
	var size := tile.get_size() * 4.0
	var origin := (area.position / size).floor() * size
	for x in range(int(origin.x), ceili(area.end.x), int(size.x)):
		for y in range(int(origin.y), ceili(area.end.y), int(size.y)):
			var corner := Vector2(x,y)
			var part := Rect2(corner,size).intersection(area)
			canvas.draw_texture_rect_region(tile,part,Rect2((part.position-corner)/4.0,part.size/4.0))

static func rim(canvas: Node2D, area: Rect2, chapter: int) -> void:
	var tint: Color = TINT[chapter - 1]
	for y in [area.position.y, area.end.y - 22.0]:
		for x in range(int(area.position.x),int(area.end.x),100):
			var span := minf(100.0, area.end.x - x)
			canvas.draw_texture_rect_region(RAIL, Rect2(x,y,span,22), Rect2(0,0,span*0.5,11), tint)
	canvas.draw_texture_rect(DOOR, Rect2(-108,area.position.y,216,64), false, tint)
	for x in [area.position.x, area.end.x-16]:
		canvas.draw_rect(Rect2(x,area.position.y,16,area.size.y),Art.INK)
		for y in range(int(area.position.y)+12,int(area.end.y)-92,96):
			canvas.draw_rect(Rect2(x+4,y,8,88),Art.STEEL*tint)
			canvas.draw_rect(Rect2(x+4,y,8,4),Art.EDGE*tint)

static func shadows(canvas: Node2D, descriptors: Array[Dictionary]) -> void:
	for obstacle in descriptors:
		var shadow: Rect2 = obstacle.rect.grow(8.0)
		shadow.position.y += 4
		Art.slab(canvas,shadow,Color("180e2e80"),8)

# Low-value inlay at the actual boss landmark. Stamps are transparent and
# always subordinate to actor silhouettes and active warning colours.
static func motif(canvas: Node2D, at: Vector2, rows: Array, step: int, tint: Color) -> void:
	var sprite := Art.texture(rows)
	var extent := sprite.get_size() * step
	canvas.draw_texture_rect(sprite,Rect2((at-extent/2).round(),extent),false,tint)

static func landmark(canvas: Node2D, at: Vector2, chapter: int, rows: Array) -> void:
	var surface := Rect2(at-Vector2(176,128), Vector2(352,256))
	var body: Color = Materials.FACES[chapter-1]
	var ink: Color = Materials.INKS[chapter-1]
	var trim: Color = Materials.TRIMS[chapter-1]
	Art.slab(canvas,surface,ink,24)
	Art.slab(canvas,surface.grow(-4),trim,24)
	Art.slab(canvas,surface.grow(-12),body,20)
	for x in [-140,140]:
		for y in [-92,92]:
			Art.slab(canvas,Rect2(at+Vector2(x-8,y-8),Vector2(16,16)),trim,4)
	motif(canvas,at,rows,10,Color(TINT[chapter-1],0.22))

static func draw_station(canvas: Node2D, size: Vector2, role: StringName) -> void:
	var sprite: Texture2D = GREENHOUSE
	match role:
		&"plant_bed": sprite = PLANTER
		&"root_wall": sprite = TANK
	var cell := Vector2(24,31) if sprite == TANK else sprite.get_size()
	var scale := clampf(floorf(minf(size.x / cell.x, (size.y + 28) / cell.y)), 1.0, 6.0)
	var extent := cell * scale
	var body := Rect2(-size.x * 0.5,-size.y,size.x,size.y)
	Art.panel(canvas,body,Art.STEEL,Art.EDGE)
	for x in [-size.x/2+12, size.x/2-12]:
		canvas.draw_rect(Rect2(x-4,-size.y+10,8,size.y-20),Color("585faa"))
	for y in range(12,int(size.y-extent.y)-4,14):
		canvas.draw_rect(Rect2(-size.x*0.5+17,-size.y+y,size.x-34,6),Art.INK)
		canvas.draw_rect(Rect2(-size.x*0.5+17,-size.y+y,8,4),Art.TEAL)
	canvas.draw_texture_rect_region(sprite,Rect2(Vector2(-extent.x/2,-extent.y).round(),extent),Rect2(Vector2.ZERO,cell))
