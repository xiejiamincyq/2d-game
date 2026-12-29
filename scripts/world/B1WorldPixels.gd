extends CanvasLayer

const SCREEN = preload("res://assets/art/shaders/b1_world.gdshader")
var pixel_pass := ShaderMaterial.new()
var last_origin := Vector2.INF

func _ready() -> void:
	name = "WorldPixels"
	layer = 5
	var canvas := ColorRect.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pixel_pass.shader = SCREEN
	canvas.material = pixel_pass
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sync_origin()
	RenderingServer.frame_pre_draw.connect(_sync_origin)

func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_sync_origin):
		RenderingServer.frame_pre_draw.disconnect(_sync_origin)

func _sync_origin() -> void:
	var vp := get_viewport()
	var origin := (vp.get_final_transform() * vp.canvas_transform).origin.round().posmod(2.0)
	if last_origin != origin:
		pixel_pass.set_shader_parameter("camera_offset", origin)
		last_origin = origin
