extends PanelContainer
## Read-only catalog. The live battle's family level is deliberately not a saved rank.

signal controls_changed

const TreeBoard = preload("res://scripts/ui/JourneyBuildTree.gd")
const Icons = preload("res://scripts/ui/B1ShopIcons.gd")
const Pixel = preload("res://scripts/ui/PixelUI.gd")
const Growth = preload("res://scripts/systems/UpgradeSystem.gd")
const Paper = preload("res://scripts/ui/CampaignMenuTheme.gd")
const ACCENT := Color("ffd981")

var toolbar: HBoxContainer
var tabs: Array[Button] = []
var cards: Array[Button] = []
var summary: Label
var heading: Label
var details: Label
var rule: Label
var family := ""
var selection: Dictionary = {}
var _catalog: Array[Dictionary] = []
var board: TreeBoard
var _hero: TextureRect
var _labels: Dictionary = {}
var _family_cards: Array[Dictionary] = []
var _counts: Dictionary = {}
var _inherited: Dictionary = {}
var _run_levels: Dictionary = {}
var _evolution := ""
var _boss_started := false

func _ready() -> void:
	add_theme_stylebox_override("panel", Pixel.frame(Pixel.LILAC, Pixel.INK, 14))
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_SHRINK_BEGIN
	var growth := Growth.new()
	_catalog = growth.upgrade_pool.duplicate(true)
	growth.free()
	var max_count := 0
	for id in Growth.FAMILY_IDS:
		var count := 0
		for card in _catalog:
			if card.family == id:
				_labels[card.id] = card.label
				count += 1
		max_count = maxi(max_count, count)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	add_child(content)
	toolbar = HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 10)
	content.add_child(toolbar)
	for id in Growth.FAMILY_IDS:
		var tab := _button(toolbar, _select_family.bind(id))
		tab.icon = Pixel.glyph(id, TreeBoard.TINT[id], 2)
		tab.add_theme_font_size_override("font_size", 16)
		tabs.append(tab)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	content.add_child(row)
	board = TreeBoard.new()
	row.add_child(board)
	for i in max_count:
		var card := _button(board, _inspect.bind(i))
		card.focus_entered.connect(_inspect.bind(i))
		cards.append(card)
	var notes := VBoxContainer.new()
	notes.add_theme_constant_override("separation", 10)
	notes.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(notes)
	var headline := HBoxContainer.new()
	headline.add_theme_constant_override("separation", 10)
	notes.add_child(headline)
	_hero = TextureRect.new()
	_hero.custom_minimum_size = Vector2(48, 48)
	_hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero.texture_filter = Control.TEXTURE_FILTER_NEAREST
	headline.add_child(_hero)
	heading = _text(headline, 20)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	details = _text(notes, 16)
	rule = _text(notes, 15)
	rule.add_theme_color_override("font_color", ACCENT)
	summary = _text(content, 16)

func _button(parent: Control, action: Callable) -> Button:
	var button := Button.new()
	button.custom_minimum_size.y = 44
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _text(parent: Container, font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func set_build(counts: Dictionary) -> void:
	_run_levels.clear()
	_inherited.clear()
	_evolution = ""
	_boss_started = false
	_counts = counts.duplicate()
	var total := 0
	var first := ""
	for i in Growth.FAMILY_IDS.size():
		var id := Growth.FAMILY_IDS[i]
		var ranks := 0
		for card in _catalog:
			if card.family == id:
				ranks += int(_counts.get(card.id, 0))
		if ranks > 0 and first.is_empty():
			first = id
		total += ranks
		tabs[i].text = "%s  ·  已继承 %d 级" % [Growth.FAMILY_LABELS[id], ranks]
	var prefix := "尚未继承能力" if total == 0 else "已继承 %d 项，共 %d 级" % [_counts.size(), total]
	summary.text = prefix + "   /   每关首次通关可从本关获得的普通能力中继承一级。重玩只保留金币。"
	_select_family(first if not first.is_empty() else Growth.FAMILY_IDS[0])

## A pause snapshot, separate from the tent's inherited-only catalog.
func set_run_build(inherited: Dictionary, counts: Dictionary, levels: Dictionary, evolution: String, boss_started: bool) -> void:
	_inherited = inherited.duplicate()
	_counts = counts.duplicate()
	_run_levels = levels.duplicate()
	_evolution = evolution
	_boss_started = boss_started
	var first := Growth.FAMILY_IDS[0]
	for i in Growth.FAMILY_IDS.size():
		var id := Growth.FAMILY_IDS[i]
		tabs[i].text = "%s  ·  流派 %d 级" % [Growth.FAMILY_LABELS[id], _run_levels[id]]
		if _run_levels[id] > _run_levels[first]:
			first = id
	for card in _catalog:
		if card.id == _evolution or (_run_levels[first] == 1 and _counts.has(card.id)):
			first = card.family
			break
	_select_family(first)

func _progress(card: Dictionary) -> String:
	if not _evolution.is_empty():
		return "已进化「%s」   ·   本关只能进化一次，效果不继承。" % _labels[_evolution]
	if _boss_started:
		return "首领前整备已结束，本关未进化。"
	var missing := PackedStringArray()
	if _run_levels[family] < Growth.CHAPTER_EVOLUTION_MIN_FAMILY_LEVEL:
		missing.append("流派达到 %d 级" % Growth.CHAPTER_EVOLUTION_MIN_FAMILY_LEVEL)
	for id in Growth.prerequisites(card):
		if int(_counts.get(id, 0)) == 0:
			missing.append(_labels[id])
	var status := "条件已满足" if missing.is_empty() else "还需" + "、".join(missing)
	return "首领前进化「%s」   ·   %s。符合条件的最高等级流派提供一张进化牌。" % [card.label, status]

func _select_family(id: String) -> void:
	family = id
	_family_cards.clear()
	for i in tabs.size():
		_mark(tabs[i], Growth.FAMILY_IDS[i] == id)
	for card in _catalog:
		if card.family == family:
			_family_cards.append(card)
	var first := -1
	var first_gain := -1
	for i in cards.size():
		cards[i].visible = i < _family_cards.size()
		if not cards[i].visible:
			continue
		var entry := _family_cards[i]
		var current := int(_counts.get(entry.id, 0))
		if first < 0 and current > 0:
			first = i
		var badge := "进化" if entry.kind == "evolution" else "%d/%d" % [current, entry.max_rank]
		if not _run_levels.is_empty():
			if entry.kind == "evolution":
				summary.text = _progress(entry) + "\n本关构筑   /   免费选牌或工坊专精提升流派等级。   /   空格或 Esc 返回暂停"
				if entry.id == _evolution:
					badge = "已进化"
					first_gain = i
			else:
				var base := int(_inherited.get(entry.id, 0))
				badge = "继承 %d" % base if base > 0 else "未获得"
				if current > base:
					badge = "继承%d +%d" % [base, current - base] if base > 0 else "新增 %d" % current
					if first_gain < 0:
						first_gain = i
		cards[i].text = "%s\n%s" % [entry.label, badge]
	board.configure(id, _family_cards, cards, _counts, int(_run_levels.get(id, 1)))
	_inspect(first_gain if first_gain >= 0 else maxi(0, first))
	controls_changed.emit()

func _mark(button: Button, selected: bool) -> void:
	if selected:
		button.add_theme_stylebox_override("normal", Paper.box(Color("513367"), ACCENT, 2, 9))
	else:
		button.remove_theme_stylebox_override("normal")

func _inspect(index: int) -> void:
	if index >= _family_cards.size():
		return
	selection = _family_cards[index]
	board.inspect(selection.id)
	_hero.texture = Icons.icon(selection.id)
	heading.add_theme_color_override("font_color", TreeBoard.TINT[family])
	var level := int(_counts.get(selection.id, 0))
	var ultimate: bool = selection.kind == "evolution"
	var rank := "局内进化" if ultimate else "已继承 %d/%d" % [level, selection.max_rank]
	if not _run_levels.is_empty():
		rank = "已进化" if selection.id == _evolution else "未进化"
		if not ultimate:
			rank = "当前 %d/%d 级" % [level, selection.max_rank]
	if not ultimate and level == int(selection.max_rank):
		rank += "  满级"
	heading.text = "%s   %s" % [selection.label, rank]
	details.text = selection.description
	var names := PackedStringArray()
	for id in Growth.prerequisites(selection):
		names.append("%s%s" % [_labels[id], "（已有）" if _counts.has(id) else ""])
	rule.text = "没有前置要求" if names.is_empty() else "需要 " + "、".join(names)
	if not _run_levels.is_empty():
		if ultimate:
			rule.text = "进化门槛   ·   流派 %d 级" % Growth.CHAPTER_EVOLUTION_MIN_FAMILY_LEVEL
			if not names.is_empty():
				rule.text += "\n需要 " + "、".join(names)
		else:
			var base := int(_inherited.get(selection.id, 0))
			rule.text = "继承 %d 级   ·   本关新增 %d 级\n%s" % [base, level - base, rule.text]
	elif ultimate:
		rule.text += "\n首领前，流派达到 %d 级才有机会出现。符合条件的最高等级流派提供一张进化牌。本关有效，不继承。" % Growth.CHAPTER_EVOLUTION_MIN_FAMILY_LEVEL
	else:
		rule.text += "\n继承所需的前置能力须已带入本关。流派每关从 1 级开始，免费选牌或工坊专精升 1 级。"

func focus_targets() -> Array[Control]:
	var result: Array[Control] = []
	result.append_array(tabs)
	result.append_array(board.focus_order())
	return result
