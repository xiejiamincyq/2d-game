extends Node2D
## Glass and brass instruments sit on low opaque benches within their sort bounds.
const Art = preload("res://scripts/world/B1WorldArt.gd")
const SCOPE := [
	".......................########....",
	".....................##gyygwwwg##..",
	"...................##yggg#ttcctgg#.",
	".................##wgggg#tccwwttg#.",
	"...............##ygggfre#tccctttgg#",
	".............##yggrffres#ttttuuugg#",
	"............#geggfrffeees#tuuuungr#",
	"..........##gelesffeeses#uuuuunnrg#",
	".........#dgeelsssessses#unnnnagr#.",
	".......##dd#essssessddss##nnnafr#..",
	"......#gges#sddssdddddssfr####r#...",
	".....#ggele#dddssdddssfrffrggr#....",
	"...###rdsss#ddssddsfrffr#####......",
	"..#eg##sdds##ddssfrffr##...........",
	".#lge#rdssddd##rrffff##............",
	"#gelss#dddsdeeg##ff##..............",
	"#essddf###degwwge###...............",
	"#sddfr#...#egllgs#.................",
	".#df##....#segges#.................",
	"..##......#dsessd#.................",
	".........#seseesss#................",
	"........#sess#ssses#...............",
	".......#sess#.#ssses#..............",
	"......#sess#...#ssses#.............",
	".....#sess#.....#ssses#............",
	"....#eess#.......#sseee#...........",
	"....#####.........######...........",
]
const RELAY := [
	"............#######............",
	"..........##glwwwlg##..........",
	"........##ggeeellsggg##........",
	"......##gggffrrrrrfgggg##......",
	".....#ggrrr#########rrrgg#.....",
	"....#gggr##....#....##rggg#....",
	"...#gggr#.....#c#.....#rggg#...",
	"..#ggrr#.....#ctt#.....#rrgg#..",
	"..#ggfr#....#ccttt#....#rfgg#..",
	".#ggfr#....#cctttu#....#rfgg#..",
	".#ggrr#...#ccttttun#...#rrgg#..",
	"..####...#ccwwtttunn#...####...",
	".........#cttcttuuun#..........",
	"..####...#cttcctuuun#...####...",
	".#leee#...#ttctuuun#...#eeel#..",
	".#esss#....#tctuun#....#ssse#..",
	"..#esss#....#ttun#....#ssse#...",
	"..#sesss#....#tn#....#ssses#...",
	"...#sesdd#....##....#ddses#....",
	"....#sessd##......##dsses#.....",
	".....#sessss######ssssse#......",
	"......#gesssssssssssssg#.......",
	".......##gesssssssssg##........",
	".........##gggsssgg##..........",
	"........#essseddsessse#........",
	".......#essssesssesssse#.......",
	"......#leessssssssssseel#......",
	".....#ssssseeeeeeeeesssss#.....",
	".....#####################.....",
]

var footprint := Vector2.ZERO
var kind: StringName
func configure(size: Vector2,value: StringName) -> void:
	footprint = size; kind = value; queue_redraw()
func get_visual_bounds() -> Rect2:
	return Rect2(Vector2(-footprint.x/2-5,-footprint.y-68),Vector2(footprint.x+10,footprint.y+76))

func _draw() -> void:
	var w := footprint.x
	var h := footprint.y
	var scope := kind == &"scope_bench"
	Art.panel(self,Rect2(-w/2,-h,w,h),Color("384273"),Art.EDGE)
	Art.panel(self,Rect2(-w/2+8,-h+12,w-16,h-56),Art.DEEP,Art.STEEL)
	for x in [-w/2+16,w/2-16]:
		Art.screw(self,Vector2(x,-h+22))
		Art.screw(self,Vector2(x,-24))
	if scope:
		Art.stamp(self,SCOPE,Vector2(0,-98),4,global_position.x>0)
	else:
		Art.stamp(self,RELAY,Vector2(0,-104))
	Art.panel(self,Rect2(-52,-40,104,32),Art.STEEL,Art.EDGE)
	for i in 4:
		draw_rect(Rect2(-40+i*12,-28,8,8),Art.TEAL if i < 3 else Art.DEEP)
	draw_rect(Rect2(16,-28,24,8),Art.DEEP)
	draw_rect(Rect2(20,-28,12,4),Art.GOLD)
