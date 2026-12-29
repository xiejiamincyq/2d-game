extends Control
class_name PauseScreen

signal resume_requested
signal restart_requested

var panel: PanelContainer
var resume_button: Button
var restart_button: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var shade := ColorRect.new()
	shade.color = Color("123b3b99")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(500, 330)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	panel.add_child(box)

	var title := Label.new()
	title.text = "战术暂停"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	box.add_child(title)

	var hint := Label.new()
	hint.text = "敌人基础伤害为旧版三倍：小怪头顶 ! 表示即将出手\n追击者：短促爪击与锁向扑击，侧移躲避\n投掷落点与大型怪范围攻击仍有地面预警\nWASD 移动 · 自动攻击最近的敌人 · 右键冲刺 · Space 暂停\n升级与购买在遭遇清场后进行"
	hint.add_theme_font_size_override("font_size", 16)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", Color("1c625c"))
	box.add_child(hint)

	resume_button = Button.new()
	resume_button.text = "继续清剿"
	resume_button.custom_minimum_size = Vector2(220, 48)
	resume_button.focus_mode = Control.FOCUS_ALL
	resume_button.pressed.connect(func() -> void: resume_requested.emit())
	box.add_child(resume_button)

	restart_button = Button.new()
	restart_button.text = "重新开始"
	restart_button.custom_minimum_size = Vector2(220, 48)
	restart_button.focus_mode = Control.FOCUS_ALL
	restart_button.pressed.connect(func() -> void: restart_requested.emit())
	box.add_child(restart_button)
	resume_button.focus_neighbor_bottom = resume_button.get_path_to(restart_button)
	restart_button.focus_neighbor_top = restart_button.get_path_to(resume_button)

func show_screen() -> void:
	visible = true
	resume_button.grab_focus()

func hide_screen() -> void:
	visible = false

func apply_viewport_size(viewport_size: Vector2) -> void:
	panel.custom_minimum_size = Vector2(
		minf(500.0, viewport_size.x - 32.0),
		minf(330.0, viewport_size.y - 32.0)
	)

func get_required_size() -> Vector2:
	return panel.get_combined_minimum_size() + Vector2(32, 32)
