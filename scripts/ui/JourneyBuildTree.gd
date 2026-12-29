extends Control
## Only draw a wire for a real prerequisite. The card catalog owns both
## purchase and inheritance rules. Positions keep siblings side by side.
const Build = preload("res://scripts/systems/UpgradeSystem.gd")
const Paper = preload("res://scripts/ui/CampaignMenuTheme.gd")
const Pixel = preload("res://scripts/ui/PixelUI.gd")
const Icons = preload("res://scripts/ui/B1ShopIcons.gd")
const CELLS := {
	"ballistics": [
		"damage", "fire_rate", "gun_lines",
		"", "orbital_storm", "",
		"bullet_speed", "pierce", "siege_rounds",
	],
	"mobility": [
		"dash_cooldown", "move_speed", "dash_impact",
		"spike_density", "mine", "spike_resonance",
		"", "rift_overdrive", "",
	],
	"automation": [
		"drone_pierce", "drone", "drone_damage",
		"health", "thunder_matrix", "shield_capacity",
		"arc_capacitor", "arc", "arc_relay",
	],
}
const TINT := {"ballistics": Pixel.GOLD, "mobility": Pixel.CYAN, "automation": Pixel.PINK}
const TILE := Vector2(144, 68)
const STEP := Vector2(166, 89)
const OWNED := Color("84fdba")
var _group := ""
var _owned: Dictionary = {}
var _slots: Dictionary = {}
var _links: Array[Array] = []
var _active := ""
var _level := 1

func _ready() -> void:
	custom_minimum_size = TILE + STEP * 2.0
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST

func configure(group: String, entries: Array[Dictionary], buttons: Array[Button], counts: Dictionary, level: int) -> void:
	_group = group
	_owned = counts.duplicate()
	_level = level
	_links.clear()
	_slots.clear()
	for i in entries.size():
		var card := entries[i]
		var slot: int = CELLS[group].find(card.id)
		var button := buttons[i]
		button.icon = Icons.icon(card.id)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 32)
		button.add_theme_constant_override("h_separation", 4)
		button.add_theme_font_size_override("font_size", 15)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_stylebox_override("hover", Paper.box(Color("503565"), TINT[group], 2, 5))
		button.add_theme_stylebox_override("pressed", Paper.box(Color("2b1c48"), Pixel.CREAM, 2, 5))
		button.position = Vector2(slot % 3, floori(slot / 3.0)) * STEP
		button.size = TILE
		_slots[card.id] = button
		for required in Build.prerequisites(card):
			_links.append([required, card.id])
	queue_redraw()

func inspect(id: String) -> void:
	_active = id
	for key in _slots:
		var acquired := int(_owned.get(key, 0)) > 0
		var selected: bool = id == key
		var edge := Color("65447f")
		var fill := Color("291641")
		if acquired:
			edge = OWNED
			fill = Color("173242")
		if key in ["orbital_storm", "rift_overdrive", "thunder_matrix"]:
			fill = Color("4a273e")
			edge = Pixel.GOLD
		if selected:
			edge = TINT[_group]
			fill = Color("432359").lerp(edge, 0.18)
		var button: Button = _slots[key]
		button.add_theme_stylebox_override("normal", Paper.box(fill, edge, 3 if selected else 2, 5))
		button.add_theme_color_override("font_color", Pixel.CREAM if not acquired else OWNED)
	queue_redraw()

func focus_order() -> Array[Control]:
	var ordered: Array[Control] = []
	for key in CELLS[_group]:
		if _slots.has(key):
			ordered.append(_slots[key])
	return ordered

func link_arrows() -> void:
	# Tab remains linear. Arrows follow the visual grid, skipping blank cells.
	for i in 9:
		var key: String = CELLS[_group][i]
		if not _slots.has(key):
			continue
		var button: Button = _slots[key]
		for step in [-3, 3, -1, 1]:
			var j: int = i + step
			var field: String = {-3:"focus_neighbor_top", 3:"focus_neighbor_bottom", -1:"focus_neighbor_left", 1:"focus_neighbor_right"}[step]
			var fallback := button.focus_previous if step < 0 else button.focus_next
			button.set(field, fallback)
			while j >= 0 and j < 9 and (absi(step) == 3 or floori(j / 3.0) == floori(i / 3.0)):
				var neighbor: String = CELLS[_group][j]
				if _slots.has(neighbor):
					button.set(field, button.get_path_to(_slots[neighbor]))
					break
				j += step

func _draw() -> void:
	if _group.is_empty():
		return
	for edge in _links:
		var start: Vector2 = _slots[edge[0]].get_rect().get_center()
		var end: Vector2 = _slots[edge[1]].get_rect().get_center()
		var tint := OWNED if int(_owned.get(edge[0], 0)) > 0 else Color("8e6dae")
		if _active in edge:
			tint = OWNED if tint == OWNED else Pixel.GOLD
		var vector := (end - start).normalized()
		var along := Vector2(-vector.y, vector.x)
		var tip := ((start + end) / 2).floor() + vector * 4
		draw_line(start, end, tint, 4)
		for i in 4:
			for side in [-1, 1]:
				draw_rect(Rect2(tip - vector * i * 2 + along * i * side * 2 - Vector2(1, 1), Vector2(3, 3)), tint)
	if _group != "automation":
		var y := 1 if _group == "ballistics" else 2
		var center := TILE.y * 0.5 + STEP.y * y
		_caption(Vector2(0, center + 5), "流派 %d / %d 级" % [_level, Build.CHAPTER_EVOLUTION_MIN_FAMILY_LEVEL])
		_caption(Vector2(2 * STEP.x, center + 5), "首领前进化")

func _caption(at: Vector2, text: String) -> void:
	draw_string(get_theme_default_font(), at, text, HORIZONTAL_ALIGNMENT_CENTER, TILE.x, 15, Pixel.LILAC)
