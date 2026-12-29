extends Node2D
## Pale processional inlays follow both seeded rings and their true gateways.
const Deck = preload("res://scripts/world/B1Deck.gd")

var bounds := Rect2()
var map_seed := 0
var rings: Array[Dictionary] = []
var gates: Array[Dictionary] = []
var echo_sites: Array[Vector2] = []
func configure(area: Rect2,seed_value: int,profiles: Array[Dictionary],openings: Array[Dictionary],sites: Array[Vector2]) -> void:
	bounds = area; map_seed = seed_value; rings = profiles.duplicate(true); gates = openings.duplicate(true); echo_sites = sites.duplicate(); queue_redraw()

const BELL := [
	"......xxx......", "......x.x......", "....xxxxxxx....",
	"...xx.....xx...", "..xx..xx...xx..", "..xx.x.....xx..",
	"..xx.......xx..", "..xx.......xx..", ".xx.........xx.",
	"xx...........xx", "xxxxxxxxxxxxxxx", "......xxx......",
]
const PETAL := ["..x..",".xxx.","xxxxx",".xxx.","..x.."]

func _draw() -> void:
	if not bounds.has_area():
		return
	Deck.draw_deck(self,bounds,5)
	for ring in rings:
		for offset in [-44,44]:
			var radii: Vector2 = ring.radii + Vector2.ONE*offset
			var trace := PackedVector2Array()
			for step in 361:
				var point: Vector2 = ring.center + Vector2.from_angle(step*TAU/360)*radii
				trace.append(point.snapped(Vector2.ONE*4))
			draw_polyline(trace,Color("76607a"),4)
		for index in ring.stations*2:
			var point: Vector2 = ring.center + Vector2.from_angle(index*PI/ring.stations)*ring.radii
			Deck.motif(self,point,PETAL,3,Color("6f5075"))
	for gate in gates:
		var direction: Vector2 = (gate.outside-gate.inside).normalized()
		var at: Vector2 = gate.rect.get_center()
		draw_line(at-direction*130,at+direction*130,Color("4f3c61"),104)
		for i in [-2,-1,0,1,2]:
			Deck.motif(self,at+direction*i*48,PETAL,4,Color("785b70"))
		for side in [-1,1]:
			var start: Vector2 = at+direction.orthogonal()*side*48
			draw_line(start-direction*126,start+direction*126,Color("907068"),4)
			for end in [-1,1]:
				Deck.motif(self,start+direction*end*126,PETAL,4,Color("987878"))
	for site in echo_sites:
		Deck.motif(self,site,BELL,4,Color("85637e"))
	Deck.landmark(self,Vector2(0,-672),5,BELL)
	Deck.rim(self,bounds,5)
