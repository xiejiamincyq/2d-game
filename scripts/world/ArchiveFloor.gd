extends Node2D
## A worn oak reading hall with brass thresholds at each pair of exits.
const Deck = preload("res://scripts/world/B1Deck.gd")

var bounds := Rect2()
var map_seed := 0
var chambers: Array[Rect2] = []
var doorways: Array[Rect2] = []
func configure(area: Rect2,seed_value: int,rooms: Array[Rect2],doors: Array[Rect2]) -> void:
	bounds = area; map_seed = seed_value; chambers = rooms.duplicate(); doorways = doors.duplicate(); queue_redraw()

const BOOK := [
	"....xxx.xxx....", ".xx...x.x...xx.", "x..xx..x..xx..x",
	"x....x.x.x....x", "x.xx...x...xx.x", "x...xx.x.xx...x",
	"x......x......x", "x.xx...x...xx.x", "x...xx.x.xx...x",
	"x......x......x", "xxxxx..x..xxxxx", ".....xxxxx.....",
]
const LEAF := [
	".xxxxxx", ".xxxxxx", ".x....x", ".xxxxxx",
	".x...xx", ".xxxxx.", ".x..x..", ".xxx...",
]
const STITCH := ["..x..", ".x.x.", "x...x", ".x.x.", "..x.."]

func _draw() -> void:
	if not bounds.has_area():
		return
	Deck.draw_deck(self,bounds,4)
	var runner := Rect2(-164,bounds.position.y,328,bounds.size.y)
	draw_rect(runner,Color("572e4b"))
	for sign_x in [-1,1]:
		for inset in [124,156]:
			draw_rect(Rect2(sign_x*inset-2,runner.position.y,4,runner.size.y),Color("90624f"))
		for y in range(-984,1000,72):
			Deck.motif(self,Vector2(sign_x*140,y),STITCH,4,Color("926457"))
	for direction in [-1,1]:
		Deck.motif(self,Vector2(0,direction*232),BOOK,6,Color("7b4957"))
		for x in [272,456]:
			var y := 184 if x==272 else -36
			Deck.motif(self,Vector2(x,y)*direction,LEAF,3,Color("684653"))
			Deck.motif(self,Vector2(x+22,y+16)*direction,LEAF,2,Color("79505b"))
	for room in chambers:
		var rug := room.grow(-76)
		draw_rect(rug,Color("362737"))
		draw_rect(rug.grow(-6),Color("4e304a"))
		draw_rect(rug.grow(-20),Color("825052"),false,4)
		Deck.motif(self,room.get_center(),BOOK,6,Color("694459"))
	for door in doorways:
		# Bronze thresholds are only drawn across actual openings.
		var across := Vector2.RIGHT if door.size.x > door.size.y else Vector2.DOWN
		var along := Vector2.DOWN if door.size.x > door.size.y else Vector2.RIGHT
		var width := door.size.dot(across)
		var span := door.size.dot(along)
		draw_rect(door,Color("6a3e50"))
		for offset in [8,span-8]:
			var start: Vector2 = door.position+along*offset
			draw_line(start,start+across*width,Color("9a735c"),4)
		for i in [-1,0,1]:
			Deck.motif(self,door.get_center()+across*i*56,STITCH,4,Color("ad8061"))
	Deck.landmark(self,Vector2(0,-672),4,BOOK)
	Deck.rim(self,bounds,4)
