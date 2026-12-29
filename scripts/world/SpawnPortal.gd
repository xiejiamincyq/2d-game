extends Node2D
class_name SpawnPortal

signal burst_started(portal: Node)
signal closed(portal: Node)

enum State { WARNING, BURST, CLOSED }

const WARNING_TEXTURE = preload("res://assets/art/environment/b1/warning.png")
const BURST_TEXTURE = preload("res://assets/art/environment/b1/burst.png")
const CYAN := Color("33fff2")
const MAGENTA := Color("f559bf")
const ORANGE := Color("ff571f")

var state: int = State.CLOSED
var warning_duration := 0.7
var burst_duration := 0.45
var state_time := 0.0

func _ready() -> void:
	visible = state != State.CLOSED

func configure(world_position: Vector2, warning_seconds: float = 0.7, burst_seconds: float = 0.45) -> void:
	global_position = world_position
	warning_duration = maxf(0.01, warning_seconds)
	burst_duration = maxf(0.01, burst_seconds)
	state_time = 0.0
	state = State.WARNING
	visible = true
	queue_redraw()

func advance(delta: float) -> bool:
	if state == State.CLOSED:
		return false
	var remaining := maxf(0.0, delta)
	var transitioned := false
	while remaining > 0.0001 and state != State.CLOSED:
		var duration := warning_duration if state == State.WARNING else burst_duration
		var until_transition := maxf(0.0, duration - state_time)
		var step := minf(remaining, until_transition)
		state_time += step
		remaining -= step
		if state_time + 0.0001 < duration:
			break
		state_time = 0.0
		transitioned = true
		if state == State.WARNING:
			state = State.BURST
			burst_started.emit(self)
		else:
			state = State.CLOSED
			visible = false
			closed.emit(self)
	queue_redraw()
	return transitioned

func _process(delta: float) -> void:
	advance(delta)

func _draw() -> void:
	if state == State.CLOSED:
		return
	var warning := state == State.WARNING
	var sprite: Texture2D = WARNING_TEXTURE if warning else BURST_TEXTURE
	var size := sprite.get_size() * (3.0 if warning else 4.0)
	var pulse := 1.0 if int(state_time * 9.0) % 2 == 0 else 0.76
	draw_texture_rect(sprite, Rect2(-size * 0.5, size), false, Color(1, 1, 1, pulse))
	# Brackets close during the warning and spring outward with the burst.
	var phase := clampf(state_time/(warning_duration if warning else burst_duration),0,1)
	var reach := 40 - floori(phase*4)*4 if warning else 28 + floori(phase*6)*4
	var color := Color("ff9a52") if warning else Color(CYAN,1-phase)
	for x in [-1,1]:
		for y in [-1,1]:
			var corner := Vector2(x,y)*reach
			for along in [Vector2(-x,0),Vector2(0,-y)]:
				var end: Vector2 = corner + along*10
				draw_line(corner,end,Color(Color("180e2e"),color.a),8)
				draw_line(corner,end,color,4)
	if warning:
		draw_rect(Rect2(-26,36,52,8),Color("180e2e"))
		for tick in 6:
			var ready := (tick+1) <= ceili(phase*6.0)
			draw_rect(Rect2(-23+tick*8,38,6,4),Color("ffdd84") if ready else Color("78334b"))
