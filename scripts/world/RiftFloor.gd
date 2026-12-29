extends Node2D
## Continuous observatory deck with registration ticks around instrument bays.
const Deck = preload("res://scripts/world/B1Deck.gd")
const Art = preload("res://scripts/world/B1WorldArt.gd")

var world_bounds := Rect2()
var island_profiles: Array[Dictionary] = []
var bypass_routes: Array[Dictionary] = []
func configure(bounds: Rect2,islands: Array[Dictionary],routes: Array[Dictionary]) -> void:
	world_bounds = bounds
	island_profiles = islands.duplicate(true); bypass_routes = routes.duplicate(true)
	queue_redraw()

const STAR := [
	".......x.......", ".......x.......", ".......x.......",
	"......xxx......", "......x.x......", ".....xx.xx.....",
	"...xxx.x.xxx...", "xxxx..xxx..xxxx", "...xxx.x.xxx...",
	".....xx.xx.....", "......x.x......", "......xxx......",
	".......x.......", ".......x.......", ".......x.......",
]
const CROSS := ["..x..","..x..","xxxxx","..x..","..x.."]

func _draw() -> void:
	if not world_bounds.has_area():
		return
	Deck.draw_deck(self,world_bounds,6)
	for route in bypass_routes:
		var path: Rect2 = route.rect
		draw_rect(path,Color("32477b77"))
		for y in [path.position.y+16,path.end.y-16]:
			draw_line(Vector2(path.position.x,y),Vector2(path.end.x,y),Color("465e87"),4)
			for x in range(ceili(path.position.x+12),floori(path.end.x)-6,64):
				draw_rect(Rect2(x,y-6,4,12),Color("547898"))
	for island in island_profiles:
		var rect: Rect2 = island.rect.grow(16)
		draw_rect(rect,Color("182143"),false,8)
		for x in [rect.position.x,rect.end.x]:
			for y in [rect.position.y,rect.end.y]:
				Art.slab(self,Rect2(x-10,y-10,20,20),Color("475c95"))
	# Two engraved constellations on the calibration floor.
	for side in [-1,1]:
		var line := PackedVector2Array()
		for pt in [Vector2(124,-72),Vector2(236,-132),Vector2(296,-48),Vector2(392,-92),Vector2(436,-200)]:
			line.append(pt*side)
		draw_polyline(line,Color("415283"),4)
		for point in line:
			Deck.motif(self,point,CROSS,4,Color("6380a2"))
	Deck.landmark(self,Vector2(0,-768),6,STAR)
	Deck.rim(self,world_bounds,6)
