extends Node2D
## Stepped plum plinths anchor a hanging bronze bell or a moon-carved marker.
const Art = preload("res://scripts/world/B1WorldArt.gd")
const BELL := [
	"........#######........",
	".......#eelllee#.......",
	".......#es###se#.......",
	".#####################.",
	"#elleeeeeeeeeeeeeellee#",
	"#sssssssssssssssssssss#",
	".#####################.",
	"..#vs#...#gwg#...#sv#..",
	"..#vs#..#rgggr#..#sv#..",
	"..#es#.#gwwgggr#.#se#..",
	"..#es##gwgggggrr##se#..",
	"..#es##wggrrrgrr##se#..",
	"..#es##ggrgggrff##se#..",
	"..#vs##gfrgwgrff##sv#..",
	"..#vs##gfrgggrff##sv#..",
	"..#es##grffffrrr##se#..",
	"..#es#ggwwggggggr#se#..",
	"..#es#rrrrrrrrrrr#se#..",
	"..#vd#############dv#..",
	"..#vs#...#ggg#...#sv#..",
	"..#es#....###....#se#..",
	".##ss##.........##ss##.",
	"#elleee#.......#eeelle#",
	"#essssd#.......#essssd#",
	".######.........######.",
]
const MARKER := [
	"......#######......",
	"....##lelelle##....",
	"...#lleseeeeese#...",
	"..#lessevvvvvsse#..",
	".#lessvdddddddvse#.",
	".#lesvdddggddddvs#.",
	".#lesvddgddddddvs#.",
	".#lesvdggddddddvs#.",
	".#lesvdggddddgdvs#.",
	".#lesvddggddggdvs#.",
	".#lesvdddggggddvs#.",
	".#lesvdddddddddvs#.",
	".#lesvdsdsssdsdvs#.",
	".#sesvdddddddddvs#.",
	".#sesvdddsssdddvs#.",
	".#sesvdddddddddvs#.",
	".#essssssssssssss#.",
	"#leeeeeeeeeeeeeees#",
	"#esssssvsssssvsssd#",
	"#sdddsdddddddsdddd#",
	".#################.",
]

var footprint := Vector2.ZERO
var kind: StringName
func configure(size: Vector2,value: StringName) -> void: footprint = size; kind = value; queue_redraw()

func _draw() -> void:
	var w := footprint.x
	var h := footprint.y
	Art.panel(self,Rect2(-w/2,-h,w,h),Color("53436d"),Art.EDGE)
	var bell := kind == &"bell_column"
	Art.stamp(self,BELL if bell else MARKER,Vector2(0,-64 if bell else -56))
	Art.panel(self,Rect2(-w/2,-24,w,24),Art.STEEL,Art.EDGE)
	for x in [-w/2+14,w/2-14]:
		draw_rect(Rect2(x-4,-16,8,8),Color("ad7962"))
	if bell:
		draw_rect(Rect2(-8,-16,16,8),Art.GOLD)
