extends Node2D
## Keep the chapter-specific footprint and occlusion anchor.

const Deck = preload("res://scripts/world/B1Deck.gd")
var footprint := Vector2.ZERO
var kind: StringName

func configure(size: Vector2, role: StringName) -> void:
	footprint = size
	kind = role
	queue_redraw()

func _draw() -> void:
	Deck.draw_station(self, footprint, kind)
