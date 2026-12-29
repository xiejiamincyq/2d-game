extends Node2D
## Saltstone quays and flush boardwalks over the actual dry causeways.
const Deck = preload("res://scripts/world/B1Deck.gd")

var bounds := Rect2()
var map_seed := 0
var descriptors: Array[Dictionary] = []
var causeways: Array[Rect2] = []
func configure(area: Rect2,seed_value: int,solids: Array[Dictionary],passages: Array[Rect2]) -> void:
	bounds = area
	map_seed = seed_value
	descriptors = solids.duplicate(true)
	causeways = passages.duplicate()
	queue_redraw()
func release_obstacle(footprint: Rect2) -> void:
	for index in descriptors.size():
		if Rect2(descriptors[index].rect)==footprint:
			descriptors.remove_at(index); queue_redraw(); return

const SHELL := [
	".....xxxxx.....", "...xx..x..xx...", ".xx..x.x.x..xx.",
	"x..x.x.x.x.x..x", "x..x.x.x.x.x..x", "x...x..x..x...x",
	".xx.x..x..x.xx.", "...x.x.x.x.x...", "....xx.x.xx....",
	".....xxxxx.....", "....xxxxxxx....",
]

func _draw() -> void:
	if not bounds.has_area():
		return
	Deck.draw_deck(self,bounds,3)
	for x in [-228,228]:
		draw_rect(Rect2(x-2,bounds.position.y,4,bounds.size.y),Color("43667a"))
	for y in [-136,136]:
		draw_rect(Rect2(bounds.position.x,y-2,bounds.size.x,4),Color("43667a"))
	# The boardwalks stop exactly at the ends of real reservoir gaps.
	for passage in causeways:
		var vertical := passage.size.x < passage.size.y
		var along := Vector2.DOWN if vertical else Vector2.RIGHT
		var across := Vector2.RIGHT if vertical else Vector2.DOWN
		draw_rect(passage,Color("3b5468"))
		var breadth := passage.size.dot(across)
		var length := passage.size.dot(along)
		for offset in range(8,int(length)-4,40):
			var start := passage.position + along*offset
			draw_line(start,start+across*breadth,Color("24384f"),4)
			draw_line(start+along*4,start+along*4+across*breadth,Color("4a6675"),4)
		for inset in [16,breadth-16]:
			var start: Vector2 = passage.position+across*inset
			draw_line(start,start+along*length,Color("657e7d"),8)
	Deck.landmark(self,Vector2(0,-672),3,SHELL)
	Deck.shadows(self,descriptors)
	Deck.rim(self,bounds,3)
