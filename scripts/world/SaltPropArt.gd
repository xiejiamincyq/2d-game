extends Node2D
## Low brine tanks retain their full opaque rim. Hoists stand above dry ground.
const Art = preload("res://scripts/world/B1WorldArt.gd")
const SALT := [
	"........t........",
	".......tct.......",
	".......cwt.......",
	"....t..cwt..tc...",
	"...tct.cct.tcc...",
	"...jct.cct.tcj...",
	"...jct.tut.tuj...",
	".tcjut.unt.uu.cc.",
	"..ttuuuun.uttct..",
	"...ununnnnnuu....",
	"...nnnannnnnn....",
	"....aaannaaa.....",
]
const WINCH := [
	".....#####.....",
	"...##gwwwg##...",
	"..#gggrrrggg#..",
	".#ggf#ggg#fgg#.",
	".#gr##fgf##rg#.",
	"#gg###fgf###gg#",
	"#grff#ele#ffrg#",
	"#grgg#lsl#ggrg#",
	"#grff#ese#ffrg#",
	"#gg###fgf###gg#",
	".#gr##fgf##rg#.",
	".#ggf#ggg#fgg#.",
	"..#gggrrrggg#..",
	"...##rgwgr##...",
	".....#####.....",
]

var footprint := Vector2.ZERO
var kind: StringName
func configure(size: Vector2,role: StringName) -> void:
	footprint = size
	kind = role
	queue_redraw()

func _draw() -> void:
	var body := Rect2(Vector2(-footprint.x/2,-footprint.y),footprint)
	if kind == &"reservoir":
		_pool(body)
	else:
		_gate(body)

func _pool(body: Rect2) -> void:
	Art.panel(self,body,Color("3c577d"),Color("668fbe"))
	var water := body.grow(-12)
	Art.slab(self,water,Color("192040"))
	Art.slab(self,water.grow(-4),Color("173a59"))
	Art.slab(self,water.grow(-8),Color("205576"))
	var phase := posmod(roundi(global_position.x+global_position.y),37)
	for y in range(int(water.position.y)+14,int(water.end.y)-10,36):
		for x in range(int(water.position.x)+12,int(water.end.x)-80,108):
			var index := posmod(x*103+y*17+phase,29)
			var start := Vector2(x+index,y+index%6)
			draw_rect(Rect2(start,Vector2(40,4)),Color("1a426a"))
			draw_rect(Rect2(start+Vector2(8,-4),Vector2(16+index,4)),Color("317996"))
			if index % 3 == 0:
				draw_rect(Rect2(start+Vector2(24,-8),Vector2(12,4)),Color("60a3ae"))
	var scale := 4 if water.size.y >= 80 else 2
	for side in [-1,1]:
		var point: Vector2 = water.get_center()+Vector2(water.size.x/2-scale*11,water.size.y/2-scale*8)*side
		Art.stamp(self,SALT,point,scale,side==1)
	for x in range(int(body.position.x)+12,int(body.end.x)-8,96):
		for y in [body.position.y+8,body.end.y-8]:
			Art.screw(self,Vector2(x,y))
	for y in range(int(body.position.y)+40,int(body.end.y)-22,96):
		for x in [body.position.x+8,body.end.x-8]:
			Art.screw(self,Vector2(x,y))

func _gate(body: Rect2) -> void:
	Art.panel(self,body,Color("35628a"),Art.TEAL)
	for i in [-1,0,1]:
		draw_rect(Rect2(i*16-6,body.position.y+12,12,body.size.y-28),Art.DEEP)
		draw_rect(Rect2(i*16-6,body.position.y+12,4,body.size.y-28),Color("5c9bc0"))
	Art.panel(self,Rect2(body.position.x,body.position.y-8,body.size.x,28),Art.STEEL,Art.LIGHT)
	Art.stamp(self,WINCH,Vector2(0,body.position.y+12))
	Art.panel(self,Rect2(body.position.x,-40,body.size.x,32),Art.STEEL,Art.EDGE)
	for x in [-body.size.x/2+12,body.size.x/2-12]:
		Art.screw(self,Vector2(x,-24))
	draw_rect(Rect2(-12,-28,24,8),Art.INK)
	draw_rect(Rect2(-8,-28,16,4),Art.TEAL)
