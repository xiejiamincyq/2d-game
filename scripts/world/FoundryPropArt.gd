extends Node2D
## Restrained copper detailing, with heat kept behind the furnace grille.
const Art = preload("res://scripts/world/B1WorldArt.gd")
const FIREBOX := [
	"......#########......",
	"....##ggwwwwwgg##....",
	"..##gggrrrrrrrggg##..",
	".#ggrr#########rrgg#.",
	"#ggrr#oooyyyooo#rrgg#",
	"#grr#ooyooyoyyoo#rrg#",
	"#rr#ooyoyygoyoyoo#rr#",
	"#rf#yyoyyyyoyyyyy#fr#",
	"#rf#yyyywwwwwyyyy#fr#",
	"#ff#wwwwwwwwwwwww#ff#",
	"#ff###############ff#",
	"#rfgggggggggggggggfr#",
	".###################.",
]
const IRON := [
	"......####....",
	".....#geee#...",
	"....#glesse#..",
	"..##glesdss#..",
	".#geeeed##s#..",
	"#gelss##ee#d#.",
	"#eess#geess#d#",
	"#sdd#gesdsdd##",
	".#s#ssdd#dd#..",
	"..#########...",
]
const VALVE := [
	"....#####....",
	"..##gwwgg##..",
	".#gggrrrggg#.",
	".#gr#fgf#rg#.",
	"#gg#.#g#.#gg#",
	"#grf##e##frg#",
	"#grggeleggrg#",
	"#grf##s##frg#",
	"#gg#.#g#.#gg#",
	".#gr#fgf#rg#.",
	".#rggrrrggr#.",
	"..##rgggr##..",
	"....#####....",
]

var footprint := Vector2.ZERO
var kind: StringName
func configure(size: Vector2,role: StringName) -> void:
	footprint = size
	kind = role
	queue_redraw()

func _draw() -> void:
	var w := footprint.x
	var h := footprint.y
	Art.panel(self,Rect2(-w/2,-h,w,h),Art.STEEL,Art.EDGE)
	match kind:
		&"pipe_bank":
			for y in [-h*0.78,-h*0.41]:
				Art.panel(self,Rect2(-w/2,y-14,w,28),Color("975050"),Art.GOLD)
			for x in [-w/2+10,0,w/2-10]:
				Art.panel(self,Rect2(x-10,-h-4,20,h),Art.EDGE,Art.LIGHT)
				Art.screw(self,Vector2(x,-h+8))
				Art.screw(self,Vector2(x,-16))
			Art.stamp(self,VALVE,Vector2(0,-h*0.5))
		&"furnace":
			for x in [-w*0.32,w*0.32]:
				Art.panel(self,Rect2(x-16,-h-28,32,94),Color("7c4651"),Art.GOLD)
				Art.panel(self,Rect2(x-24,-h-34,48,24),Art.STEEL,Art.EDGE)
				draw_rect(Rect2(x-10,-h-24,20,6),Art.INK)
				for i in 3:
					draw_rect(Rect2(x-12,-h+i*16,24,6),Color("bb6d50"))
			Art.panel(self,Rect2(-w/2+4,-h+40,w-8,h-56),Color("633b52"),Color("bc7555"))
			Art.stamp(self,FIREBOX,Vector2(0,-62),6)
			for x in [-36,-12,12,36]:
				draw_rect(Rect2(x-4,-80,8,44),Art.DEEP)
			for x in [-w/2+16,w/2-16]:
				for y in [-h+56,-36]:
					Art.screw(self,Vector2(x,y))
		&"slag_stack":
			draw_rect(Rect2(-w/2+8,-h+8,w-16,h-52),Art.DEEP)
			var offset := posmod(roundi(global_position.x),3)
			for row in 2:
				for column in 3:
					var x := (column-1)*36
					var y := -h+12+row*36+((column+offset)%3)*8
					Art.stamp(self,IRON,Vector2(x,y),4,(row+column)%2==0)
			Art.panel(self,Rect2(-w/2,-44,w,40),Color("844757"),Color("d98756"))
			for x in [-w*0.32,w*0.32]:
				Art.panel(self,Rect2(x-10,-52,20,48),Art.STEEL,Art.EDGE)
				Art.screw(self,Vector2(x,-28))
			for i in [-1,0,1]:
				draw_rect(Rect2(i*16-4,-32,8,12),Art.INK)
