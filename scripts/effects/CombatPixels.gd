extends RefCounted
## All combat stamps share one nearest-sampled atlas, no per-shot sprite nodes.
const ATLAS := preload("res://assets/art/effects/b1_combat.png")
const CELL := 14
enum Icon { COIN, HEART, SHIELD, PELLET, SHARD, GRENADE, DRONE, SPIKE, FIRE_A, FIRE_B }

static func stamp(canvas: CanvasItem, icon: Icon, at: Vector2 = Vector2.ZERO, scale: int = 2, alpha: float = 1.0) -> void:
	var extent := Vector2.ONE * CELL * scale
	var source := Rect2(icon * CELL, 0, CELL, CELL)
	var target := Rect2(at.round() - extent * 0.5, extent)
	canvas.draw_texture_rect_region(ATLAS, target, source, Color(Color.WHITE, alpha))
