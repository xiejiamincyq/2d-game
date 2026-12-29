extends Area2D
class_name HeartPickup

const Pixels = preload("res://scripts/effects/CombatPixels.gd")

signal collected(value: float)

@export var value: float = 20.0
var collected_once := false

func _ready() -> void:
	monitoring = true
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 9.0
	shape.shape = circle
	add_child(shape)
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group(&"player"):
		return
	var health: Variant = body.get("health")
	if health == null or float(health.current_health) >= float(health.max_health):
		return
	_try_collect()

func _try_collect() -> bool:
	if collected_once:
		return false
	collected_once = true
	set_deferred("monitoring", false)
	collected.emit(value)
	queue_free()
	return true

func _draw() -> void:
	Pixels.stamp(self, Pixels.Icon.HEART)
