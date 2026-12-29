extends RefCounted
## Native 4x deck sits below hazards. Retain each region's real route, chamber
## and platform markings under the grid, without painting extra impassable walls.
const GRID = preload("res://assets/art/environment/b1/floor.png")
const RAIL = preload("res://assets/art/environment/b1/rail.png")
const DOOR = preload("res://assets/art/environment/b1/door.png")
const PLANTER = preload("res://assets/art/environment/b1/planter.png")
const GREENHOUSE = preload("res://assets/art/environment/b1/greenhouse.png")
const PIPE = preload("res://assets/art/environment/b1/pipe.png")
const TANK = preload("res://assets/art/environment/b1/tanks.png")
const TINT := [Color("fffaffed"), Color("ffc194bc"), Color("8cffe8b0"), Color("afffcdb5"), Color("f6afefac"), Color("acccffac")]

static func draw_deck(canvas: Node2D, area: Rect2, chapter: int) -> void:
	var tint: Color = TINT[chapter - 1]
	# Tile from the map centre to keep the alignment independent of the seed.
	var tile := GRID.get_size() * 4.0
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			var quad := Rect2(tile * Vector2(x, y) - tile * 0.5, tile)
			var part := quad.intersection(area)
			if not part.has_area():
				continue
			canvas.draw_texture_rect_region(GRID, part, Rect2((part.position - quad.position) / 4.0, part.size / 4.0), tint)
	for y in [area.position.y, area.end.y - 22.0]:
		for x in range(int(area.position.x),int(area.end.x),100):
			var span := minf(100.0, area.end.x - x)
			canvas.draw_texture_rect_region(RAIL, Rect2(x,y,span,22), Rect2(0,0,span*0.5,11), Color(tint,1.0))
	canvas.draw_texture_rect(DOOR, Rect2(-108,area.position.y,216,64), false, Color(tint,1.0))
	for x in [area.position.x, area.end.x-10]:
		canvas.draw_rect(Rect2(x,area.position.y,10,area.size.y),Color("160929"))

static func draw_station(canvas: Node2D, size: Vector2, role: StringName) -> void:
	var sprite: Texture2D
	var frame := 0
	match role:
		&"plant_bed": sprite = PLANTER
		&"root_wall", &"pipe_bank": sprite = TANK if size.y > size.x else PIPE
		&"reservoir":
			sprite = TANK
			frame = 1 if canvas.global_position.x > 0 else 0
		_: sprite = GREENHOUSE
	var cell := Vector2(24,31) if sprite == TANK else sprite.get_size()
	var scale := clampf(floorf(minf(size.x / cell.x, (size.y + 28) / cell.y)), 1.0, 6.0)
	var extent := cell * scale
	var body := Rect2(-size.x * 0.5,-size.y,size.x,size.y)
	canvas.draw_rect(body,Color("1c1134"))
	canvas.draw_rect(body.grow(-5),Color("393768"))
	for i in [-1,1]:
		canvas.draw_rect(Rect2(i*(size.x/2-10)-4,-size.y+8,8,size.y-16),Color("585faa"))
	var tiles := maxi(1, floori(size.x / extent.x))
	var rows := maxi(1, floori((size.y + 22) / extent.y))
	var space := maxf(0, size.y - rows * extent.y)
	for y in range(8, int(space) - 6, 14):
		canvas.draw_rect(Rect2(-size.x * 0.5 + 17, -size.y + y, size.x-34, 6), Color("180829"))
		canvas.draw_rect(Rect2(-size.x * 0.5 + 17, -size.y + y, 8, 4), Color("36b2b1"))
	for row in rows:
		for column in tiles:
			var at := Vector2((column - tiles * 0.5) * extent.x,(row - rows) * extent.y)
			canvas.draw_texture_rect_region(sprite,Rect2(at.round(),extent),Rect2(frame*cell.x,0,cell.x,cell.y))
