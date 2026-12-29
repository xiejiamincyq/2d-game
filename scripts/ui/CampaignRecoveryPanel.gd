extends PanelContainer
## No file access. Only the session which produced a preview can restore it.

signal recheck_requested
signal confirmation_requested(id: String)

const Pixel = preload("res://scripts/ui/PixelUI.gd")
var toolbar: HBoxContainer
var reason: Label
var preview: Label
var instructions: Label
var recheck: Button
var confirm: Button
var _source := ""

func _ready() -> void:
	add_theme_stylebox_override("panel", Pixel.frame(Pixel.GOLD, Pixel.INK, 14))
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_SHRINK_BEGIN
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	add_child(column)
	toolbar = HBoxContainer.new()
	column.add_child(toolbar)
	var space := Control.new()
	space.size_flags_horizontal = SIZE_EXPAND_FILL
	toolbar.add_child(space)
	recheck = _button(toolbar, "重新检查")
	recheck.icon = Pixel.glyph("shield", Pixel.CYAN, 2)
	recheck.pressed.connect(func() -> void:
		if is_visible_in_tree():
			recheck_requested.emit()
	)
	reason = _label(column, 20)
	reason.add_theme_color_override("font_color", Color("ffd981"))
	preview = _label(column, 21)
	instructions = _label(column, 17)
	confirm = _button(column, "")
	confirm.icon = Pixel.glyph("seed", Pixel.LIME, 2)
	confirm.pressed.connect(_confirm)

func _label(parent: Container, font_size: int) -> Label:
	var line := Label.new()
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", font_size)
	parent.add_child(line)
	return line

func _button(parent: Container, title: String) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 46
	parent.add_child(button)
	return button

func set_options(notice: String, options: Array[Dictionary]) -> void:
	reason.text = notice
	_source = ""
	if options.size() == 1 and options[0].id in ["primary", "backup"]:
		_source = options[0].id
	preview.visible = not _source.is_empty()
	confirm.visible = preview.visible
	confirm.disabled = not preview.visible
	if _source.is_empty():
		preview.text = ""
		confirm.text = ""
		instructions.text = "请保留原文件。解决问题后，选「重新检查」读取最新状态。返回帐篷不会替换存档。"
		return
	var info := options[0]
	var modified := "时间未知"
	if int(info.modified_unix) > 0:
		modified = Time.get_datetime_string_from_unix_time(int(info.modified_unix), true) + " UTC"
	var source := "备份" if _source == "backup" else "主档"
	var pending := "待领取通关继承" if bool(info.pending) else "可继续探索"
	preview.text = "%s   /   第 %d 轮第 %d 关   ·   %d 金币   ·   %s\n修改时间   %s" % [source, info.loop, info.chapter, info.coins, pending, modified]
	instructions.text = "确认后，先将原文件保存在存档目录的 .recovery-… 文件夹，再启用这份进度。临时文件不会作为存档使用。返回帐篷不会写入。"
	confirm.text = "确认%s并保留原文件" % info.label

func _confirm() -> void:
	if not is_visible_in_tree() or confirm.disabled or _source.is_empty():
		return
	confirm.disabled = true
	confirmation_requested.emit(_source)

func focus_targets() -> Array[Control]:
	var result: Array[Control] = [recheck]
	if confirm.visible and not confirm.disabled:
		result.append(confirm)
	return result
