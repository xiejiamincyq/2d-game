extends SceneTree

const Guide = preload("res://scripts/effects/BossTelegraph.gd")
const Terrain = preload("res://scripts/world/TerrainSweep.gd")
var checks := 0
var failures := 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		push_error("TEST FAIL: BossTelegraphTest "+description)
		failures += 1

func _initialize() -> void:
	var host := Node2D.new()
	root.add_child(host)
	host.position = Vector2(500,400)
	var wall := StaticBody2D.new()
	wall.collision_layer = 1|Terrain.QUERY_LAYER
	wall.position = Vector2(100,0)
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(20,80)
	collider.shape = shape
	wall.add_child(collider)
	host.add_child(wall)
	await physics_frame
	await physics_frame
	var start := host.global_position
	var target := start+Vector2(200,0)
	var bounds := Rect2(start-Vector2(160,160),Vector2(400,320))
	var stopped := Guide.clipped_tip(host,bounds,start,target,6)
	check(absf(stopped.x-(start.x+84))<1.0 and stopped.y==start.y,"projectile warning must touch the nearer wall at the real projectile radius")
	check(Guide.clipped_tip(host,bounds,wall.global_position,target,6)==wall.global_position,"blocked origin leaked a warning past a wall")
	var above := Vector2(0,-60)
	check(Guide.clipped_tip(host,bounds,start+above,target+above,6)==target+above,"clear flight stopped prematurely")
	var endpoint := Guide.clipped_tip(host,bounds,start,start-Vector2(400,0),12)
	check(endpoint==start-Vector2(148,0),"the tip of a charge went past the arena")
	wall.collision_layer = 1
	await physics_frame
	check(Guide.clipped_tip(host,bounds,start,target,6)==target,"nonterrain body hid the warning")
	host.free()
	if failures==0: print("TEST PASS: BossTelegraphTest %d" % checks)
	quit(1 if failures else 0)
