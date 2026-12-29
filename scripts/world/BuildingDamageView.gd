extends Node2D
## B1 ink and stepped cracks share the obstacle's four-unit grid.
## Child-only drawing: never modulate, displace or resize the physical owner.
const INK:=Color("180e2e")
const PAPER:=Color("f3eddc")
const MINT:=Color("9bd7bd")
const FLASH_SECONDS:=0.08
var health_ratio:=1.0
var flash_remaining:=0.0
var damage_level:=0
var solid_rect:=Rect2()
var bar_rect:=Rect2()
var bar: Node2D

func configure(body: Node2D) -> void:
	var collider: CollisionShape2D=body.get_node("CollisionShape2D")
	solid_rect=Rect2(collider.position-collider.shape.size/2,collider.shape.size)
	var silhouette: Variant=body.get("occlusion_rect")
	var top: float=silhouette.position.y if silhouette is Rect2 else solid_rect.position.y
	bar_rect=Rect2(Vector2(-28,top-12),Vector2(56,6))

func _ready() -> void:
	z_index=1
	bar=Node2D.new(); bar.name="HealthBar"
	bar.z_as_relative=false; bar.z_index=18 # Under player silhouette and hostile cues.
	bar.draw.connect(_draw_bar); add_child(bar)
	bar.visible=visible
	set_process(flash_remaining>0)

func refresh(current: float,maximum: float) -> void:
	var previous:=health_ratio
	health_ratio=clampf(current/maxf(maximum,0.001),0,1)
	damage_level=3 if health_ratio<=0.25 else 2 if health_ratio<=0.5 else 1 if health_ratio<=0.75 else 0
	visible=health_ratio>0 and health_ratio<1
	if is_instance_valid(bar): bar.visible=visible
	if health_ratio<previous and visible: flash_remaining=FLASH_SECONDS
	if not visible: flash_remaining=0
	set_process(flash_remaining>0)
	queue_redraw()
	if is_instance_valid(bar): bar.queue_redraw()

func _process(delta: float) -> void:
	if not is_finite(delta) or delta<=0: return
	flash_remaining=maxf(0,flash_remaining-delta)
	queue_redraw()
	if flash_remaining==0: set_process(false)

func _draw_bar() -> void:
	draw_health_bar(bar)

func draw_health_bar(canvas: Node2D) -> void:
	canvas.draw_rect(bar_rect,INK)
	canvas.draw_rect(Rect2(bar_rect.position+Vector2.ONE,Vector2(54,4)),Color("453665"))
	canvas.draw_rect(Rect2(bar_rect.position+Vector2.ONE,Vector2(54*health_ratio,4)),MINT if health_ratio>0.25 else PAPER)

func _draw() -> void:
	if flash_remaining>0:
		var inset:=minf(2,minf(solid_rect.size.x,solid_rect.size.y)*0.2)
		draw_rect(solid_rect.grow(-inset),Color(PAPER,flash_remaining/FLASH_SECONDS*0.8),false,4)
	# Fractures start at the lip. Long basins and bookcases keep their
	# centres clear, even when multiple edges have failed.
	if damage_level == 0:
		return
	var tall := solid_rect.size.y > solid_rect.size.x
	var inset := minf(16.0,minf(solid_rect.size.x,solid_rect.size.y)*0.5)
	var safe := solid_rect.grow(-inset)
	for index in damage_level:
		var along: float = [0.21,0.72,0.48][index]
		var edge := 1.0 if index == 1 else 0.0
		var anchor := Vector2(edge,along) if tall else Vector2(along,edge)
		var center := safe.position+anchor*safe.size
		for cell in [Vector2(-2,-3),Vector2(-1,-2),Vector2(0,-1),Vector2(1,-2),
				Vector2(-1,0),Vector2(-1,1),Vector2(0,2),Vector2(1,3)]:
			var offset: Vector2 = cell * (4 if index == 0 else -4)
			if tall:
				offset = Vector2(offset.y,offset.x)
			var at := (center+offset).snapped(Vector2.ONE*2)
			draw_rect(Rect2(at-Vector2(2,2),Vector2(6,6)),INK)
			draw_rect(Rect2(at+Vector2(2,-2),Vector2(2,4)),Color(PAPER,0.65))
