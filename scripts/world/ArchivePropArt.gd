extends Node2D
## Walnut shelves use the wall's real dimensions, including the short corner stacks.
const Art = preload("res://scripts/world/B1WorldArt.gd")
const CAPS := [
	"....####.......",
	"...#pmmp#......",
	"..#pmmwmp#.....",
	".#pmpmmmpv#....",
	".#vvppppvv####.",
	"..###ww###pmmp#",
	"....#gl#.#pppp#",
	"....#gl#..#lw#.",
	"...#eglg##sls#.",
	"..#ssessedssd#.",
	"..############.",
]

var footprint := Vector2.ZERO
func configure(size: Vector2) -> void: footprint = size; queue_redraw()

const CLOTH := [Color("785686"),Color("a7555b"),Color("97695f"),
	Color("4b7880"),Color("665a94"),Color("af794d")]
const WALNUT := Color("683b4b")
const BEVEL := Color("ae6d58")

func _draw() -> void:
	var body := Rect2(-footprint.x/2,-footprint.y-12,footprint.x,footprint.y+12)
	var seed_index := absi(roundi(global_position.x*3+global_position.y*7))
	Art.panel(self,body,WALNUT,BEVEL)
	var rows := maxi(1,roundi((body.size.y-12)/48))
	var columns := maxi(1,roundi((body.size.x-8)/104))
	var extent := (body.size-Vector2(8,16))/Vector2(columns,rows)
	for row in rows:
		for column in columns:
			var corner := body.position+Vector2(4,8)+Vector2(column,row)*extent
			_shelf(Rect2(corner,extent),seed_index+row*7+column*11)
	for x in [body.position.x+6,body.end.x-10]:
		draw_rect(Rect2(x,body.position.y+8,4,body.size.y-16),BEVEL)
		for y in [body.position.y+8,body.end.y-16]:
			draw_rect(Rect2(x-2,y,8,8),Art.GOLD)
	if body.size.x > 80:
		var x := (body.size.x/2-34)*(-1 if seed_index%2 else 1)
		Art.stamp(self,CAPS,Vector2(x,body.position.y+8),3)
		if body.size.x > 300:
			Art.stamp(self,CAPS,Vector2(-x*0.6,body.position.y+8),3,true)

func _shelf(rect: Rect2, first: int) -> void:
	var box := rect.grow(-4)
	draw_rect(box,Art.INK)
	draw_rect(Rect2(box.position.x,box.end.y,box.size.x,4),BEVEL)
	var x := box.position.x+4
	var index := first
	while x+8 < box.end.x:
		var width := 8+posmod(index*13,3)*2
		var height := box.size.y-4-posmod(index*7,8)*2
		var book := Rect2(x,box.end.y-height,minf(width,box.end.x-x-2),height)
		var cloth: Color = CLOTH[posmod(index*17+floori(index/4.0),CLOTH.size())]
		draw_rect(book,cloth)
		draw_rect(Rect2(x,book.position.y,book.size.x,4),cloth.lightened(0.2))
		if index % 3 == 0:
			draw_rect(Rect2(x,box.end.y-8,book.size.x,4),Art.GOLD)
		x += width+2
		index += 1
