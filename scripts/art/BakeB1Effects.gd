extends SceneTree
## Original B1 sprite masters. Run with godot --headless --script res://scripts/art/BakeB1Effects.gd
## Each glyph is centered in a transparent cell. Keep order synced with CombatPixels.Icon.

const PALETTE := {
	"#": "180829", "p": "543574", "v": "a63dea", "m": "ec7bff",
	"t": "00a8b9", "c": "19fff0", "b": "3472c8", "s": "afc6ff",
	"r": "fa2038", "d": "b41642", "o": "ff8100", "y": "ffca08", "w": "fff7cc",
}
const CELL := 14
const ICONS := [
	# Coin, heart, shield
	["..#####..", ".#oyyyo#.", "#oywwyyo#", "#ywwyyyo#", "#ywywyyo#", "#yyywyyo#", "#oyyyyoo#", ".#ooooo#.", "..#####.."],
	[".####.####.", "#rrrr#rrrr#", "#rwwrrrrrr#", "#rwrrwrrrr#", "#rrrwwwrrd#", ".#rrrwrrd#.", "..#rrrrd#..", "...#rrd#...", "....#d#....", ".....#....."],
	["....###....", "..##wcw##..", "##wccccct##", "#wcwwccctb#", "#wcwcccctb#", "#wcccccctb#", ".#wcccctb#.", ".#wcccctb#.", "..#wcctb#..", "...#wtb#...", "....#b#....", ".....#....."],
	# Hostile pellet, boss shard, grenade
	["..rrr..", ".rooor.", "rowwwor", "rowwwor", "rowwwor", ".rooor.", "..rrr.."],
	["...#...", "..#r#..", ".#rmr#.", ".#mwm#.", "#rwwwr#", ".#mwm#.", ".#rmr#.", "..#r#..", "...#..."],
	[".....y..", "...#o..y", "..#s##..", ".#oooo#.", "#owsppo#", "#ospppo#", "#oppppo#", ".#oooo#.", "..####.."],
	# Drone, spike
	[".ccc......ccc.", "..#..####..#..", ".o##sswwss##o.", "#yo#pppppp#oy#", "#oo#pccccp#oo#", ".###ppccpp###.", "...##bbbb##...", "....#o##o#....", ".....#..#....."],
	["...#...", "..#w#..", "..#c#..", ".#wcm#.", ".#ccv#.", ".#cmv#.", "#pvvvp#", ".#####."],
	# Violet flame cycle
	["...m...", "...vm..", "..vmv..", "v.vmv.v", "vvwmvvv", "vmwwvmv", ".vwmmv.", "..vvv.."],
	["....m..", "..v....", "..vm.v.", "..vmvmv", "vvwmvmv", "vmwwmmv", ".vmwmv.", "..vvv.."],
]
const HIT := [
	".........o...",
	"..y.....o....",
	"..oy...yo..y.",
	"...oy.yw..o..",
	"...oywwwwy...",
	"....wwwwwyo..",
	"oyywwwwwwwyyo",
	"...oywwww....",
	"...oywwwyo...",
	"..oy..yw.yo..",
	".oy...oy..yo.",
	".......o...y.",
	".......o.....",
]

func _initialize() -> void:
	var atlas := Image.create(CELL * ICONS.size(), CELL, false, Image.FORMAT_RGBA8)
	for i in range(ICONS.size()):
		_stamp(atlas, ICONS[i], CELL * i, CELL)
	var hit := Image.create(HIT.size(), HIT.size(), false, Image.FORMAT_RGBA8)
	_stamp(hit, HIT, 0, HIT.size())
	var saved := atlas.save_png("res://assets/art/effects/b1_combat.png") == OK
	saved = hit.save_png("res://assets/art/effects/b1_hit.png") == OK and saved
	quit(0 if saved else 1)

func _stamp(image: Image, rows: Array, left: int, size: int) -> void:
	var origin := Vector2i(left + (size - rows[0].length()) / 2, (size - rows.size()) / 2)
	for y in range(rows.size()):
		assert(rows[y].length() == rows[0].length() and rows[y].length() <= size)
		for x in range(rows[y].length()):
			var key: String = rows[y][x]
			if key != ".":
				image.set_pixelv(origin + Vector2i(x, y), Color(PALETTE[key]))
