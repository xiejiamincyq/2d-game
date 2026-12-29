extends Node2D
## Bronze rails show the clear service aisle. Live heat cues belong to actors.
const Deck = preload("res://scripts/world/B1Deck.gd")

var bounds := Rect2()
var map_seed := 0
var descriptors: Array[Dictionary] = []
func configure(area: Rect2,seed_value: int,obstacles: Array[Dictionary]) -> void:
	bounds = area
	map_seed = seed_value
	descriptors = obstacles.duplicate(true)
	queue_redraw()
func release_obstacle(footprint: Rect2) -> void:
	for index in descriptors.size():
		if Rect2(descriptors[index].rect)==footprint:
			descriptors.remove_at(index); queue_redraw(); return

const ANVIL := [
	".....xxxxxxxxxx", ".....xxxxxxxxxx", "xxxxx.xxxxxxxxx",
	".xxxxxxxxxxxx..", "...xxxxxxxxx...", ".....xxxxxx....",
	"......xxxx.....", ".....xxxxxx....", "....xxxxxxxx...",
	"...xxxxxxxxxx..", "...xxx....xxx..",
]
const TREAD := ["...xx...","..xxxx..",".xx..xx.","xx....xx"]

func _draw() -> void:
	if not bounds.has_area():
		return
	Deck.draw_deck(self,bounds,2)
	# Riveted edging of the 320-unit maintenance aisle.
	draw_rect(Rect2(-160,bounds.position.y,320,bounds.size.y),Color("693f3945"))
	for side in [-1,1]:
		draw_rect(Rect2(side*148-10,bounds.position.y,20,bounds.size.y),Color("342538"))
		draw_rect(Rect2(side*148-4,bounds.position.y,8,bounds.size.y),Color("6c4a4a"))
		for y in range(-960,990,64):
			draw_rect(Rect2(side*148-10,y,20,8),Color("89604f"))
		for y in range(-912,960,224):
			Deck.motif(self,Vector2(side*96,y),TREAD,5,Color("86614c"))
			Deck.motif(self,Vector2(side*96,y+32),TREAD,5,Color("685049"))
	Deck.landmark(self,Vector2(0,-660),2,ANVIL)
	Deck.shadows(self,descriptors)
	Deck.rim(self,bounds,2)
