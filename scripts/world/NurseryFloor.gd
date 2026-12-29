extends Node2D
## The irrigation mains follow the four clear aisles between real plant beds.
const Deck = preload("res://scripts/world/B1Deck.gd")
const Art = preload("res://scripts/world/B1WorldArt.gd")

var bounds := Rect2()
var map_seed := 0
var descriptors: Array[Dictionary] = []

func configure(area: Rect2, seed_value: int, obstacles: Array[Dictionary]) -> void:
	bounds = area
	map_seed = seed_value
	descriptors = obstacles.duplicate(true)
	queue_redraw()

func release_obstacle(footprint: Rect2) -> void:
	for index in descriptors.size():
		if Rect2(descriptors[index].rect)==footprint:
			descriptors.remove_at(index); queue_redraw(); return

const SPROUT := [
	"..........xxxxx", "........xxxxxxx", ".......xxx..xxx",
	".......xx..xxx.", "xxxx...x..xxx..", "xxxxxx..xxx....",
	".xx..xxx.......", "..xxxx.xx......", ".......xx......",
	"...xxxxxxxxx...", "....xxxxxxx....", "....xxxxxxx....", ".....xxxxx.....",
]
const FRONDS := ["...xx....", "...xx..xx", "xx..x.xx.", ".xx.xxx..", "...xxx..."]

func _draw() -> void:
	if not bounds.has_area():
		return
	Deck.draw_deck(self,bounds,1)
	# Double irrigation runs stop at the cross-aisle.
	for side in [-1,1]:
		for direction in [-1,1]:
			var p := Vector2(96*side,96*direction)
			draw_line(p,Vector2(side*96,direction*880),Color("293051"),12)
			draw_line(p,Vector2(side*1380,direction*96),Color("293051"),12)
			draw_line(p,Vector2(side*96,direction*880),Color("386075"),4)
			draw_line(p,Vector2(side*1380,direction*96),Color("386075"),4)
			Art.slab(self,Rect2(p-Vector2.ONE*10,Vector2.ONE*20),Color("46707b"))
	for entry in descriptors:
		var rect: Rect2 = entry.rect
		var sign_x := -1 if posmod(roundi(rect.position.x)+map_seed,2) else 1
		var foot := rect.get_center()+Vector2(sign_x*(rect.size.x*0.5+20),rect.size.y*0.5-4)
		Deck.motif(self,foot,FRONDS,4,Color("48817c"))
		Deck.motif(self,foot+Vector2(sign_x*16,16),FRONDS,2,Color("375571"))
	Deck.landmark(self,Vector2(0,-500),1,SPROUT)
	Deck.shadows(self,descriptors)
	Deck.rim(self,bounds,1)
