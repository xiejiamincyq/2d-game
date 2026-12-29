extends Area2D
class_name ShieldPickup

const Pixels = preload("res://scripts/effects/CombatPixels.gd")

signal collected(value: float)

@export var value: float = 9.0
var collected_once: bool = false

func _ready() -> void:
	set_deferred("monitoring", true)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 11.0
	shape.shape = circle
	add_child(shape)
	body_entered.connect(_on_body_entered)
	set_physics_process(false)

func _physics_process(_delta: float) -> void:
	# Shield drops are intentionally stationary and require direct contact.
	pass

func _draw() -> void:
	Pixels.stamp(self, Pixels.Icon.SHIELD)

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if float(body.get("shield")) >= float(body.get("max_shield")):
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
