extends RefCounted
## Render only. Callers pass locked local geometry and the director's combat time.
## The coral edge stays fixed. The cream front reaches that edge at release.
const Terrain = preload("res://scripts/world/TerrainSweep.gd")
const INK := Color("281634")
const CORAL := Color("ff603d")
const HOT := Color("ff3752")
const GOLD := Color("ffd353")
const FLASH := Color("fff2cc")

static func _edge(canvas: Node2D, points: PackedVector2Array, tint: Color, width: float = 2.0) -> void:
	if points.size()<2: return
	canvas.draw_polyline(points,INK,width+4)
	canvas.draw_polyline(points,tint,width+1)

static func _arrow(canvas: Node2D, at: Vector2, axis: Vector2, size: float, tint: Color) -> void:
	var flank := axis.orthogonal()*size
	var foot := at-axis*size*0.6
	_edge(canvas,PackedVector2Array([(foot+flank).round(),(at+axis*size*0.6).round(),(foot-flank).round()]),tint)

static func _tint(progress: float) -> Color:
	return HOT if progress>=0.78 else CORAL

static func _fill(progress: float) -> Color:
	return Color(HOT,0.16+0.22*progress*progress)

static func _tick(canvas: Node2D, point: Vector2, lit: bool) -> void:
	var center := point.round()
	canvas.draw_rect(Rect2(center-Vector2(4,4),Vector2(8,8)),INK)
	canvas.draw_rect(Rect2(center-Vector2(2,2),Vector2(4,4)),FLASH if lit else CORAL)

## Show only the traversable corridor. A moving target is not a wall. The
## authoritative collision query still runs at release and during travel.
static func clipped_tip(canvas: Node2D, bounds: Rect2, a: Vector2, b: Vector2, radius: float) -> Vector2:
	var motion := b-a
	var travel := 1.0
	if bounds.has_area():
		var safe := bounds.grow(-radius)
		if not safe.has_point(a): return a
		for axis in 2:
			if motion[axis]>0: travel = minf(travel,(safe.end[axis]-a[axis])/motion[axis])
			elif motion[axis]<0: travel = minf(travel,(safe.position[axis]-a[axis])/motion[axis])
	var space := canvas.get_world_2d().direct_space_state
	var shape := CircleShape2D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0,a)
	query.collision_mask = Terrain.QUERY_LAYER
	if not space.intersect_shape(query,1).is_empty(): return a
	query.motion = motion*travel
	return a+query.motion*space.cast_motion(query)[0]

static func travel_lane(canvas: Node2D, bounds: Rect2, a: Vector2, b: Vector2, radius: float, charge: float, returning: bool = false) -> void:
	var tip := clipped_tip(canvas,bounds,a,b,radius)
	lane(canvas,canvas.to_local(a),canvas.to_local(tip),radius,charge,false,returning and tip.is_equal_approx(b))

## Capsule with the exact radius of the sweep, including both round ends.
static func lane(canvas: Node2D, a: Vector2, b: Vector2, radius: float, charge: float, active: bool = false, returning: bool = false) -> void:
	var length := a.distance_to(b)
	if length<0.01: return
	var axis := (b-a)/length
	var side := axis.orthogonal()*radius
	var progress := clampf(charge,0,1)
	var rim := PackedVector2Array()
	for i in 13: rim.append(a+side.rotated(-PI*i/12.0))
	for i in 13: rim.append(b-side.rotated(-PI*i/12.0))
	rim.append(rim[0])
	canvas.draw_colored_polygon(rim,CORAL if active else _fill(progress))
	_edge(canvas,rim,FLASH if active else _tint(progress),2 if radius<16 else 3)
	if active:
		canvas.draw_line(a,b,FLASH,5)
		return
	var front := a.lerp(b,progress)
	var section := side*0.82
	if radius>=12:
		for offset in [side,-side]:
			canvas.draw_line(a+offset,front+offset,FLASH,2)
	_edge(canvas,PackedVector2Array([front-section,front+section]),FLASH,3)
	var spacing := 56.0 if radius>=12 else 46.0
	var size := clampf(radius*0.55,2.5,9)
	var distance := spacing*0.5
	while distance<length-7:
		var at := a+axis*distance
		var lit := distance<=length*progress
		_arrow(canvas,at,axis,size, GOLD if lit else CORAL)
		if returning: _arrow(canvas,at-axis*12,-axis,size,GOLD if lit else CORAL)
		distance += spacing
	_tick(canvas,b,progress>=0.88)

## Concentric timer for a fixed ground strike. Outermost radius is never animated.
static func mark(canvas: Node2D, center: Vector2, radius: float, charge: float, active: bool) -> void:
	var progress := clampf(charge,0,1)
	canvas.draw_circle(center,radius,Color(HOT,0.5) if active else _fill(progress))
	canvas.draw_arc(center,radius,0,TAU,48,INK,6)
	canvas.draw_arc(center,radius,0,TAU,48,FLASH if active else _tint(progress),3)
	if not active:
		var inner := (radius-4)*(1-progress)
		if inner>3: canvas.draw_arc(center,inner,0,TAU,36,FLASH,2)
		# The timer stays readable even if the player covers the centre.
		if progress>0.01: canvas.draw_arc(center,radius,-PI/2,-PI/2+TAU*progress,48,FLASH,2)
		_tick(canvas,center,progress>=0.78)
	for axis in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		var pointer: Vector2 = center+axis*(radius+5)
		_arrow(canvas,pointer,-axis,4,FLASH if active or progress>=0.78 else GOLD)

## The far edge is made of terrain-clipped rays from the actual attack.
static func cone(canvas: Node2D, origin: Vector2, tips: PackedVector2Array, charge: float) -> void:
	if tips.size()<2: return
	var progress := clampf(charge,0,1)
	var rim := PackedVector2Array([origin])
	var advancing := PackedVector2Array()
	var previous := origin
	for tip in tips:
		if not previous.is_equal_approx(origin) and absf((tip-origin).cross(previous-origin))>0.001:
			canvas.draw_colored_polygon(PackedVector2Array([origin,previous,tip]),_fill(progress))
		rim.append(tip)
		advancing.append(origin.lerp(tip,progress))
		previous = tip
	rim.append(origin)
	_edge(canvas,rim,_tint(progress),3)
	if progress>0.03: _edge(canvas,advancing,FLASH)
	# Broken gold hatching stays inside the fixed warning edge when the player
	# overlaps the advancing front. Sample the same wall-clipped rays.
	for i in range(1,tips.size() - 1,2):
		var point := tips[i]
		var ray := origin.direction_to(point)
		if origin.distance_to(point) > 38:
			var inner := point - ray * 17 + ray.orthogonal() * 3
			canvas.draw_line(inner.round(), (point - ray * 6).round(), FLASH if progress >= 0.78 else GOLD, 4)
	var axis := origin.direction_to(tips[tips.size()/2])
	var reach := origin.distance_to(tips[tips.size()/2])
	for i in range(1,5):
		var distance := 40.0*i
		if distance>=reach-12: break
		_arrow(canvas,origin+axis*distance,axis,10,GOLD if distance<=reach*progress else CORAL)
	for i in range(0,tips.size(),2): _tick(canvas,tips[i],progress>=0.78)

static func pincer(canvas: Node2D, hull: PackedVector2Array, first: Vector2, last: Vector2, charge: float) -> void:
	canvas.draw_colored_polygon(hull,_fill(charge))
	_edge(canvas,hull,_tint(charge),3)
	if first.distance_to(last)>8:
		_arrow(canvas,first.lerp(last,charge),first.direction_to(last),6,FLASH)

## For a propagating wave, leave the safe centre unshaded. Interrupted arcs
## indicate maximum travel and never look like a second solid damage wave.
static func wave(canvas: Node2D, center: Vector2, start: float, finish: float, charge: float) -> void:
	for i in 32:
		var angle := TAU*i/32
		canvas.draw_arc(center,finish,angle-0.055,angle+0.055,6,Color(CORAL,0.76),2)
		if i%4==0:
			var axis := Vector2.from_angle(angle)
			_arrow(canvas,center+axis*(start+14+charge*14),axis,8,FLASH if charge>=0.78 else GOLD)
