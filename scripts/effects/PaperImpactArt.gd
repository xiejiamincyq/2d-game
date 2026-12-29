extends RefCounted
## Project-original compact paper spark; no raster inputs, smoke, bloom, nodes
## or gameplay events. Life/placement/budget belong to CombatVfx.
const Palette = preload("res://scripts/effects/FriendlyEffectPalette.gd")
const STAMP = preload("res://assets/art/effects/b1_hit.png")

static func points(center: Vector2, radius: float, angle: float) -> PackedVector2Array:
	var shape := PackedVector2Array()
	for index in 8:
		var reach := radius if index % 2 == 0 else radius * 0.27
		shape.append(center + Vector2.RIGHT.rotated(angle + PI * float(index)/4.0) * reach)
	return shape
static func draw_impact(canvas: Node2D, center: Vector2, radius: float, angle: float, alpha: float) -> void:
	var size := Vector2.ONE * STAMP.get_width() * clampi(roundi(radius / 6.5), 1, 4)
	canvas.draw_texture_rect(STAMP, Rect2((center - size * 0.5).round(), size), false, Color(1, 1, 1, alpha))
	var dir := Vector2.from_angle(angle)
	for side in [-1.0, 1.0]:
		var chip: Vector2 = center + dir * radius * side
		canvas.draw_rect(Rect2(chip.round(), Vector2(4,4)), Color(Palette.CREAM, alpha))
