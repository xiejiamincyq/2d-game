extends Control
## UI-only request boundary. Selection never writes progress or starts a director.

signal start_requested
signal chapter_requested(chapter: int)
signal quit_requested
signal recovery_requested(id: String)
signal recheck_requested
signal bgm_volume_changed(value: float)
signal bgm_mute_changed(muted: bool)

const Pixel = preload("res://scripts/ui/PixelUI.gd")
const Charge = preload("res://scripts/systems/JourneyOverdrive.gd")
const Catalog = preload("res://scripts/systems/ChapterCatalog.gd")
const Progress = preload("res://scripts/systems/CampaignProgress.gd")
const EntryPolicy = preload("res://scripts/systems/CampaignEntryPolicy.gd")
const MenuTheme = preload("res://scripts/ui/CampaignMenuTheme.gd")
const Backdrop = preload("res://scripts/ui/CampaignAnimatedBackdrop.gd")
const RegionIcon = preload("res://scripts/ui/CampaignRegionIcon.gd")
const FieldGuide = preload("res://scripts/ui/CampaignFieldGuide.gd")
const Recovery = preload("res://scripts/ui/CampaignRecoveryPanel.gd")
enum Page { COVER, CHAPTERS, SETTINGS, JOURNAL, RECOVERY }

var page := Page.COVER
var selected_chapter := 1
var start_button: Button
var regions_button: Button
var journal_button: Button
var recovery_button: Button
var journal: FieldGuide
var recovery: Recovery
var _body: HBoxContainer
var _counts: Dictionary = {}
var settings_button: Button
var quit_button: Button
var back_button: Button
var launch_button: Button
var cover_panel: PanelContainer
var chapter_buttons: Array[Button] = []
var detail_label: Label
var storage_label: Label
var volume_slider: HSlider
var mute_button: CheckButton
var _progress = Progress.new()
var _ready_chapters: Array[int] = []
var _storage_notice := ""
var _pending_chapter := 0
var _margin: MarginContainer
var _header: VBoxContainer
var _title: Label
var _subtitle: Label
var _kicker: Label
var _regions_panel: PanelContainer
var _settings_panel: PanelContainer
var _cover_notice: Label
var _back_row: HBoxContainer
var _progress_label: Label
var _grid: GridContainer
var _footer: Label
var _background: Backdrop
var _regional_icons: Array[TextureRect] = []
var _regional_labels: Array[Label] = []

func _ready() -> void:
	name = "CampaignStartScreen"
	mouse_filter = MOUSE_FILTER_STOP
	theme = MenuTheme.create()
	_background = Backdrop.new()
	_background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_background)
	texture_filter = TEXTURE_FILTER_NEAREST
	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_margin.add_child(column)
	_header = VBoxContainer.new()
	_header.add_theme_constant_override("separation", 5)
	column.add_child(_header)
	_kicker = _label("六章无尽旅程    /    " + str(ProjectSettings.get_setting("application/config/version")), 17, Color("47f7db"))
	_title = _label("废土清剿协议", 38, Color("fff2cd"))
	_subtitle = _label("WASTELAND   PROTOCOL", 18, Color("47f7db"))
	_title.add_theme_color_override("font_outline_color", Color("100522"))
	_title.add_theme_constant_override("outline_size", 6)
	for label in [_kicker, _title, _subtitle]:
		_header.add_child(label)
	var body := HBoxContainer.new()
	_body = body
	body.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(body)
	cover_panel = PanelContainer.new()
	cover_panel.custom_minimum_size.x = 380
	cover_panel.size_flags_vertical = SIZE_SHRINK_BEGIN
	body.add_child(cover_panel)
	var actions := _box(cover_panel)
	actions.add_child(_label("整备帐篷", 22))
	start_button = _button(actions, "开始探索", request_primary)
	var browse := HBoxContainer.new()
	browse.add_theme_constant_override("separation", 10)
	actions.add_child(browse)
	regions_button = _button(browse, "六区档案", func() -> void: show_page(Page.CHAPTERS))
	journal_button = _button(browse, "继承手册", func() -> void: show_page(Page.JOURNAL))
	recovery_button = _button(browse, "检查存档", func() -> void: show_page(Page.RECOVERY))
	for button in [regions_button, journal_button, recovery_button]:
		button.size_flags_horizontal = SIZE_EXPAND_FILL
	settings_button = _button(actions, "声音设置", func() -> void: show_page(Page.SETTINGS))
	quit_button = _button(actions, "退出游戏", func() -> void: quit_requested.emit())
	start_button.icon = Pixel.glyph("play", Pixel.GOLD, 2)
	var start_style := Pixel.frame(Pixel.CYAN, Color("154059"), 9)
	start_style.content_margin_left = 16
	start_button.add_theme_stylebox_override("normal", start_style)
	regions_button.icon = Pixel.glyph("skull", Color("ff8b94"), 2)
	journal_button.icon = Pixel.glyph("seed", Pixel.LIME, 2)
	settings_button.icon = Pixel.glyph("music", Pixel.PINK, 2)
	quit_button.icon = Pixel.glyph("pause", Pixel.LILAC, 2)
	var notice := _label("每六关为一轮；击败首领后解锁下一关。\n通关可继承一项能力，金币跨关保留。", 16)
	_cover_notice = notice
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A minimum width keeps wrapping labels from collapsing their parent panel.
	notice.custom_minimum_size.x = 326
	actions.add_child(notice)
	_regions_panel = PanelContainer.new()
	_regions_panel.add_theme_stylebox_override("panel", Pixel.frame(Pixel.LILAC, Pixel.INK, 14))
	_regions_panel.size_flags_horizontal = SIZE_EXPAND_FILL
	_regions_panel.size_flags_vertical = SIZE_SHRINK_BEGIN
	body.add_child(_regions_panel)
	var regions := _box(_regions_panel)
	_back_row = HBoxContainer.new()
	regions.add_child(_back_row)
	back_button = _button(_back_row, "← 返回帐篷", func() -> void: show_page(Page.COVER))
	_progress_label = _label("", 17)
	_progress_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_back_row.add_child(_progress_label)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 10)
	regions.add_child(_grid)
	for chapter in range(1, 7):
		var button := _button(_grid, "", select_chapter.bind(chapter))
		button.name = "Chapter%d" % chapter
		button.custom_minimum_size = Vector2(218, 70)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 16)
		var icon := RegionIcon.new()
		icon.chapter = chapter
		icon.size = Vector2(56, 56)
		icon.position = Vector2(9, 7)
		button.add_child(icon)
		chapter_buttons.append(button)
	var bestiary := HBoxContainer.new()
	bestiary.add_theme_constant_override("separation", 12)
	regions.add_child(bestiary)
	bestiary.add_child(Pixel.icon("bolt", Pixel.GOLD, 2))
	bestiary.add_child(_label("超载充能", 16, Pixel.GOLD))
	for i in 2:
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2(34, 34)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bestiary.add_child(icon)
		_regional_icons.append(icon)
		var enemy_label := _label("", 16, Pixel.CREAM)
		enemy_label.size_flags_horizontal = SIZE_EXPAND_FILL
		bestiary.add_child(enemy_label)
		_regional_labels.append(enemy_label)
	bestiary.add_child(_label("首领每损失 %d 生命  +1" % Charge.BOSS_HP_PER_POINT, 16, Pixel.CYAN))
	var detail_row := HBoxContainer.new()
	detail_row.add_theme_constant_override("separation", 18)
	regions.add_child(detail_row)
	detail_label = _label("", 17)
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_label.size_flags_horizontal = SIZE_EXPAND_FILL
	detail_label.custom_minimum_size = Vector2(400, 78)
	detail_row.add_child(detail_label)
	launch_button = _button(detail_row, "区域制作中", _launch)
	launch_button.size_flags_vertical = SIZE_SHRINK_CENTER
	launch_button.custom_minimum_size.x = 174
	storage_label = _label("", 16, Color("ffad86"))
	storage_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	regions.add_child(storage_label)
	_settings_panel = PanelContainer.new()
	_settings_panel.custom_minimum_size.x = 380
	_settings_panel.add_theme_stylebox_override("panel", Pixel.frame(Pixel.LILAC, Pixel.INK, 14))
	_settings_panel.size_flags_vertical = SIZE_SHRINK_BEGIN
	body.add_child(_settings_panel)
	var settings := _box(_settings_panel)
	var sound_title := HBoxContainer.new()
	sound_title.add_theme_constant_override("separation", 12)
	settings.add_child(sound_title)
	sound_title.add_child(Pixel.icon("music", Pixel.PINK))
	sound_title.add_child(_label("背景音乐", 22))
	volume_slider = HSlider.new()
	volume_slider.min_value = 0
	volume_slider.max_value = 1
	volume_slider.step = 0.01
	volume_slider.custom_minimum_size = Vector2(326, 44)
	volume_slider.focus_mode = FOCUS_ALL
	volume_slider.value_changed.connect(func(value: float) -> void: bgm_volume_changed.emit(value))
	settings.add_child(volume_slider)
	mute_button = CheckButton.new()
	mute_button.text = "静音背景音乐"
	mute_button.custom_minimum_size.y = 44
	mute_button.toggled.connect(func(value: bool) -> void: bgm_mute_changed.emit(value))
	settings.add_child(mute_button)
	settings.add_child(_label("音量与游戏内音乐设置同步。", 16))
	_footer = _label("WASD 移动   ·   自动攻击最近的敌人   ·   右键沿移动方向冲刺   ·   空格暂停   ·   Esc 返回", 16, Color("fff2cd"))
	_footer.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_footer.add_theme_stylebox_override("normal", MenuTheme.box(Color("180829f5"), Color.TRANSPARENT, 0, 6))
	column.add_child(_footer)
	set_campaign(_progress)
	apply_viewport_size(size)
	show_page(Page.COVER)

func _box(parent: Node) -> VBoxContainer:
	var result := VBoxContainer.new()
	result.add_theme_constant_override("separation", 8)
	parent.add_child(result)
	return result

func _label(text: String, font_size: int, color := MenuTheme.TEXT) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	return result

func _button(parent: Node, text: String, action: Callable) -> Button:
	var result := Button.new()
	result.text = text
	result.custom_minimum_size.y = 44
	result.focus_mode = FOCUS_ALL
	result.pressed.connect(action)
	parent.add_child(result)
	return result

func set_bgm_state(volume: float, muted: bool) -> void:
	volume_slider.set_value_no_signal(clampf(volume, 0, 1))
	mute_button.set_pressed_no_signal(muted)

func set_journey(entry: Dictionary, build: Dictionary, pending: bool, is_new := false) -> void:
	if not _storage_notice.is_empty():
		return
	_pending_chapter = int(entry.chapter) if pending else 0
	_counts = build.inherited_counts.duplicate()
	var action := "开始旅程" if is_new else "继续旅程"
	start_button.text = "领取通关继承 · 第%d关" % int(entry.chapter) if pending else "%s · 第%d轮第%d关" % [action, int(entry.loop), int(entry.chapter)]
	_cover_notice.text = "金币 %d · 已继承 %d 项能力\n六关为一轮；第六关后继续下一轮。" % [int(build.coins), (build.inherited_counts as Dictionary).size()]
	if is_new:
		_cover_notice.text = "击败首领，继承一项能力。\n金币跨关保留，六关后进入下一轮。"
	_background.chapter = int(entry.chapter)
	select_chapter(int(entry.chapter))

func set_recovery_options(options: Array[Dictionary]) -> void:
	if recovery == null:
		recovery = Recovery.new()
		_body.add_child(recovery)
		recovery.hide()
		recovery.recheck_requested.connect(func() -> void: recheck_requested.emit())
		recovery.confirmation_requested.connect(func(id: String) -> void: recovery_requested.emit(id))
	recovery.set_options(_storage_notice, options)
	_link_focus()

## Copies the progression model. Readiness is explicit and defaults to none.
## A nonempty storage notice blocks chapter launch; no alternate game mode exists.
func set_campaign(progress: CampaignProgress, ready_chapters: Array[int] = [], storage_notice := "") -> void:
	_pending_chapter = 0
	_progress.restore_state(progress.to_state())
	_ready_chapters.clear()
	for chapter in ready_chapters:
		if chapter >= 1 and chapter <= 6 and chapter not in _ready_chapters:
			_ready_chapters.append(chapter)
	_storage_notice = storage_notice
	_counts.clear()
	journal_button.visible = storage_notice.is_empty()
	recovery_button.visible = not storage_notice.is_empty()
	if recovery != null:
		recovery.set_options(storage_notice, [])
	var target := EntryPolicy.default_chapter(_progress, _ready_chapters, storage_notice.is_empty())
	start_button.disabled = target == 0
	if not storage_notice.is_empty():
		start_button.text = "请先处理存档异常"
	elif target == 0:
		start_button.text = "区域制作中"
	elif _progress.is_campaign_complete():
		start_button.text = "重返六区"
	else:
		start_button.text = ("开始探索" if target == 1 else "继续探索") + " · 第%d区" % target
	_cover_notice.text = storage_notice if not storage_notice.is_empty() else "每六关为一轮；击败首领后解锁下一关。\n通关可继承一项能力，金币跨关保留。"
	storage_label.text = storage_notice
	storage_label.visible = not storage_notice.is_empty()
	_progress_label.text = "通关 %d / 6 · 解锁至第 %d 区" % [_progress.to_state().cleared_chapters.size(), _progress.get_highest_unlocked_chapter()]
	for chapter in range(1, 7):
		var data: Dictionary = Catalog.get_chapter(chapter)
		var state := "已通关" if _progress.has_cleared(chapter) else ("已解锁" if _progress.is_unlocked(chapter) else "锁定")
		if chapter not in _ready_chapters:
			state += " · 制作中"
		chapter_buttons[chapter - 1].text = "%02d  %s\n%s" % [chapter, data.name, state]
	select_chapter(selected_chapter)

func select_chapter(chapter: int) -> void:
	var data: Dictionary = Catalog.get_chapter(chapter)
	if data.is_empty():
		return
	selected_chapter = chapter
	for i in chapter_buttons.size():
		var tint: Color = RegionIcon.COLORS[i]
		var fill := Pixel.INK.lerp(tint, 0.18 if chapter == i + 1 else 0.055)
		var edge := tint if chapter == i + 1 else Pixel.TRACK
		chapter_buttons[i].add_theme_stylebox_override("normal", Pixel.frame(edge, fill, 9))
	for i in 2:
		var role: String = data.enemy_roles[i]
		_regional_icons[i].texture = RegionIcon.actor_art(chapter, i)
		_regional_labels[i].text = "%s  +%d" % [RegionIcon.ROLES[role][0], Charge.BY_ROLE[role]]
		if role == "splitting_mote":
			_regional_labels[i].text += "   子体 +%d" % Charge.FRAGMENT
	detail_label.add_theme_color_override("font_color", RegionIcon.COLORS[chapter - 1].lerp(Pixel.CREAM, 0.55))
	detail_label.text = "%02d / %s\n%s\n区域首领：%s" % [chapter, data.name, data.description, data.boss_name]
	launch_button.disabled = not _can_launch()
	if not _storage_notice.is_empty():
		launch_button.text = "请先处理存档异常"
	elif _pending_chapter > 0 and chapter != _pending_chapter:
		launch_button.text = "请先领取第%d关奖励" % _pending_chapter
	elif _can_launch():
		launch_button.text = "领取通关继承" if _pending_chapter > 0 else "进入区域"
	else:
		launch_button.text = "击败前区首领后解锁" if not _progress.is_unlocked(chapter) else "区域制作中"
	_link_focus()

func _can_launch() -> bool:
	return _storage_notice.is_empty() and (_pending_chapter == 0 or selected_chapter == _pending_chapter) and _progress.is_unlocked(selected_chapter) and selected_chapter in _ready_chapters

func _launch() -> void:
	if _can_launch():
		chapter_requested.emit(selected_chapter)

func request_primary() -> void:
	if page != Page.COVER:
		return
	if EntryPolicy.default_chapter(_progress, _ready_chapters, _storage_notice.is_empty()) == 0:
		start_button.disabled = true
		_link_focus()
		return
	start_requested.emit()

func show_page(next: Page) -> void:
	if next not in Page.values():
		return
	if next == Page.JOURNAL:
		if not _storage_notice.is_empty():
			return
		if journal == null:
			journal = FieldGuide.new()
			_body.add_child(journal)
			journal.controls_changed.connect(_link_focus)
		journal.set_build(_counts)
	elif next == Page.RECOVERY:
		if _storage_notice.is_empty():
			return
		if recovery == null:
			set_recovery_options([])
	page = next
	cover_panel.visible = page == Page.COVER
	_regions_panel.visible = page == Page.CHAPTERS
	_settings_panel.visible = page == Page.SETTINGS
	if journal != null:
		journal.visible = page == Page.JOURNAL
	if recovery != null:
		recovery.visible = page == Page.RECOVERY
	_title.text = ["废土清剿协议", "六区档案", "声音设置", "继承手册", "检查存档"][page]
	_kicker.visible = page == Page.COVER
	_subtitle.visible = page == Page.COVER
	var parent: Node = _back_row
	match page:
		Page.SETTINGS: parent = _settings_panel.get_child(0)
		Page.JOURNAL: parent = journal.toolbar
		Page.RECOVERY: parent = recovery.toolbar
	if back_button.get_parent() != parent:
		back_button.reparent(parent, false)
		parent.move_child(back_button, 0)
	_link_focus()
	((regions_button if start_button.disabled else start_button) if page == Page.COVER else back_button).grab_focus()

func apply_viewport_size(extent: Vector2) -> void:
	var padding := 24 if extent.x < 1100 else 48
	for side in ["left", "top", "right", "bottom"]:
		_margin.add_theme_constant_override("margin_" + side, padding)
	_title.add_theme_font_size_override("font_size", 32 if extent.x < 1100 else 38)
	_footer.add_theme_font_size_override("font_size", 14 if extent.x < 1100 else 16)

func get_active_controls() -> Array[Control]:
	var result: Array[Control] = [_title, _footer]
	match page:
		Page.COVER:
			result.append_array([cover_panel, start_button, regions_button, journal_button if journal_button.visible else recovery_button, settings_button, quit_button])
		Page.CHAPTERS:
			result.append_array([_regions_panel, back_button, _progress_label, detail_label, launch_button])
			result.append_array(chapter_buttons)
		Page.SETTINGS:
			result.append_array([_settings_panel, back_button, volume_slider, mute_button])
		Page.JOURNAL:
			result.append_array([journal, back_button, journal.heading, journal.details, journal.rule, journal.summary])
			result.append_array(journal.focus_targets())
		Page.RECOVERY:
			result.append_array([recovery, back_button, recovery.reason, recovery.instructions])
			if recovery.preview.visible:
				result.append(recovery.preview)
			result.append_array(recovery.focus_targets())
	return result

func _link_focus() -> void:
	var controls: Array[Control] = []
	match page:
		Page.COVER:
			if not start_button.disabled:
				controls.append(start_button)
			controls.append_array([regions_button, journal_button if journal_button.visible else recovery_button, settings_button, quit_button])
		Page.CHAPTERS:
			controls = [back_button]
			controls.append_array(chapter_buttons)
			if not launch_button.disabled:
				controls.append(launch_button)
		Page.SETTINGS:
			controls = [back_button, volume_slider, mute_button]
		Page.JOURNAL:
			controls = [back_button]
			controls.append_array(journal.focus_targets())
		Page.RECOVERY:
			controls = [back_button]
			controls.append_array(recovery.focus_targets())
	for i in controls.size():
		var before := controls[(i - 1 + controls.size()) % controls.size()]
		var after := controls[(i + 1) % controls.size()]
		controls[i].focus_previous = controls[i].get_path_to(before)
		controls[i].focus_next = controls[i].get_path_to(after)
		controls[i].focus_neighbor_top = controls[i].focus_previous
		controls[i].focus_neighbor_bottom = controls[i].focus_next
	if page == Page.JOURNAL:
		journal.board.link_arrows()

func _unhandled_input(event: InputEvent) -> void:
	if visible and page != Page.COVER and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		show_page(Page.COVER)
		get_viewport().set_input_as_handled()
