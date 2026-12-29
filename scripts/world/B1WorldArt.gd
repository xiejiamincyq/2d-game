extends RefCounted
## B1 environment primitives. Art uses the same ink and 4-unit grid as the
## actors, with cooler shadows and fewer bright colours than combat sprites.
const INK := Color("180e2e")
const DEEP := Color("292044")
const STEEL := Color("44406b")
const EDGE := Color("7771a6")
const LIGHT := Color("a8afda")
const GOLD := Color("df9355")
const TEAL := Color("42abb5")
const COLORS := {
	"#":INK, "d":DEEP, "s":STEEL, "e":EDGE, "l":LIGHT,
	"x":Color.WHITE, "w":Color("f5dba3"), "r":Color("98464c"), "o":Color("d76a40"), "g":GOLD,
	"y":Color("ffd677"), "t":TEAL, "c":Color("72d9d8"), "a":Color("335581"),
	"b":Color("5179ab"), "n":Color("29516b"), "u":Color("2b767f"),
	"p":Color("a354a6"), "m":Color("df7db4"), "v":Color("603f84"),
	"j":Color("66b791"), "k":Color("4d786d"), "f":Color("7a4f55"),
}
static var _sprites := {}

# A stamp is created once and shared. Transparent cells never cover a route.
static func texture(rows: Array) -> Texture2D:
	var key: String = rows[0] + "/" + str(rows.hash())
	if not _sprites.has(key):
		var raster := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
		for row in rows.size():
			assert(rows[row].length() == raster.get_width())
			for column in raster.get_width():
				var cell: String = rows[row][column]
				if cell != ".":
					raster.set_pixel(column, row, COLORS[cell])
		_sprites[key] = ImageTexture.create_from_image(raster)
	return _sprites[key]

static func stamp(node: Node2D, rows: Array, at: Vector2, step := 4, flip := false) -> void:
	var sprite := texture(rows)
	var extent := sprite.get_size() * step
	var corner := (at - extent * 0.5).round()
	if flip:
		extent.x *= -1
	node.draw_texture_rect(sprite, Rect2(corner, extent), false)

static func slab(node: Node2D, rect: Rect2, color: Color, cut := 4.0) -> void:
	# Remove one step at each corner, staying inside the declared footprint.
	cut = minf(cut, minf(rect.size.x, rect.size.y) * 0.5)
	node.draw_rect(Rect2(rect.position + Vector2(0,cut), rect.size - Vector2(0,cut*2)), color)
	node.draw_rect(Rect2(rect.position + Vector2(cut,0), Vector2(rect.size.x-cut*2,cut)), color)
	node.draw_rect(Rect2(rect.position.x+cut,rect.end.y-cut,rect.size.x-cut*2,cut),color)

static func panel(node: Node2D, rect: Rect2, face: Color, trim: Color, stroke := 4.0) -> void:
	slab(node, rect, INK, stroke)
	slab(node, rect.grow(-stroke), face, stroke)
	var inset := rect.grow(-stroke * 2)
	node.draw_rect(Rect2(inset.position.x,rect.position.y+stroke,inset.size.x,stroke), trim)
	node.draw_rect(Rect2(inset.position.x,rect.end.y-stroke*2,inset.size.x,stroke), face.darkened(0.30))

static func screw(node: Node2D, at: Vector2) -> void:
	node.draw_rect(Rect2(at-Vector2(5,5),Vector2(10,10)),INK)
	node.draw_rect(Rect2(at-Vector2(3,3),Vector2(6,6)),EDGE)
	node.draw_rect(Rect2(at-Vector2(3,3),Vector2(4,2)),LIGHT)

static func base(node: Node2D, size: Vector2) -> void:
	# Remains opaque under the fading prop. Its bottom edge is the contact line.
	var rect := Rect2(-size.x*0.5, -size.y, size.x, size.y)
	node.draw_rect(rect, INK)
	node.draw_rect(rect.grow(-4), DEEP)
	node.draw_rect(Rect2(rect.position.x+6,-8,size.x-12,4),STEEL)
	for x in [rect.position.x+6,rect.end.x-18]:
		node.draw_rect(Rect2(x,-8,12,4),EDGE)
