extends SceneTree
## B1 actor pixel masters. One symbol per texel. Rebuild without resampling:
## godot --headless --path . --script res://scripts/art/B1ActorSprites.gd

const OUTPUT := "res://assets/art/actors/b1/"
const COLORS := {
	".": "00000000", "#": "180829", "m": "563468", "M": "9d7ca5", "W": "fff4d5",
	"T": "00efd0", "t": "00adbb", "C": "93ffdc", "S": "ffdaab", "s": "ff99a1",
	"Y": "ffda18", "O": "ff8b04", "o": "e44b18", "R": "ff3038", "P": "ff63c8",
	"L": "d4fa04", "l": "8ae212", "G": "21c756", "g": "07945e", "V": "ab77f8",
}

const BODY_FRONT := [
	"...........####......",
	"........###TTTT#.....",
	".......#TTT#TTt#.....",
	".......#Tt####t#.....",
	"......####TTTT##.....",
	".....#YOTTTTTTT#.....",
	".....#OOTTC#TTTt#....",
	".....#TT#SSSS#Tt#....",
	".....#ttS#SSS#St#....",
	".....#ttS#SSS#St#....",
	"......##sSSSSSs#.....",
	".....#OO#SSSSS#O#....",
	".....#o#W#####Wo#....",
	"......#MM#WW#MM#.....",
	"......#m#WYYW#m#.....",
	".......###mm###......",
	".......#WW##WW#......",
	"......####..####.....",
	"......#MM#..#MM#.....",
	".....############....",
	".....................",
]
const BODY_BACK := [
	".........####........",
	".......##TTTT#.......",
	"......#TTTTt#........",
	"......#t###TT##......",
	"......##TTT##TT#.....",
	".....#TTTTTYOTTT#....",
	".....#tTTTTOOTTt#....",
	".....#ttT#TTTT#t#....",
	".....#tt#TTttTT##....",
	"......##Tt#t##T#.....",
	".......#t#tt#t##.....",
	"......#W#######......",
	"......#W#OOOO#W#.....",
	"......###oYYo###.....",
	"......#m#oooo#m#.....",
	".......########......",
	".......#WW##WW#......",
	"......####..####.....",
	"......#MM#..#MM#.....",
	".....############....",
	".....................",
]
const BODY_RIGHT := [
	"......####...........",
	".....#TTTT#..........",
	"....###TTTt#.........",
	"...#TTTT#t#..........",
	"..#TTTT#######.......",
	"..#T##T#YO#TTT#......",
	"...#TTt#OO#TCTT#.....",
	"...#Tt#T##T#TTT#.....",
	"...###tTT##SSSt#.....",
	"......#tt#SS#SS#.....",
	".....####SSS#SS#.....",
	"....#OO#WSSSSS#......",
	"....#Oo##m#####......",
	"....#oo#WWWW#m#......",
	".....##OO####........",
	"......###WWW##.......",
	".....#WW####WW#......",
	"....####...#####.....",
	"....#MM#....#MM#.....",
	"...##############....",
	".....................",
]
const WEAPON_FRONT := [
	"........#####........",
	".......#MWWWM#.......",
	".......#m#W#m#.......",
	"........#WWW#........",
	"........#OYO#........",
	".........###.........",
]
const WEAPON_BACK := [
	".............###.....",
	".............#O#.....",
	"............#WWW#....",
	"............#M#W#....",
	"............#M#W#....",
	"............#mMM#....",
	"............##m##....",
	".............###.....",
]
const WEAPON_RIGHT := [
	".......#######.......",
	"......#WWWWWW###.....",
	".....#MM#MM#W#O#.....",
	".....#mm###MM###.....",
	"......##...##........",
]

# Sprout with tiny mauve boots.
const SCRAPPER := [
	"..###....###..",
	"..#LL#..#LL#..",
	"..#lLL##LLl#..",
	"...###ll###...",
	".....#l#......",
	"....##L###....",
	"...#LLLLLL#...",
	"..#LLLLL#LL#..",
	"..#LLLLL#LL#..",
	"..#LLsLLLLL#..",
	"..##llWWWl##..",
	".#MM######MM#.",
	".############.",
	"..............",
]
# Horned leaf runner. The unflipped master faces right.
const DASHER := [
	"................",
	"................",
	".......##.......",
	"....###l#.#..#..",
	"...#lllLl##W##W#",
	"...##lLLLL#W##W#",
	".##llllLLL#WW#W#",
	"#llLLllL##LLL##.",
	".##lGGl#LLLLLL#.",
	"#llggG#lLLL#LLL#",
	".#gLlG##lLLLLL#.",
	".##l####L#WWW#..",
	".#LL#..#LL###...",
	".###....###.....",
	"....#######.....",
	"................",
]
# Split cap, siphon snout and acid sac.
const SPITTER := [
	"....#####.....",
	"...#PPPPV#....",
	"..#PWWPPV#....",
	".#VPPPPPVV#...",
	".#VV######....",
	"..##LLL#L####.",
	"..#LLLL#L#gGl#",
	".#glLLLLl#G#l#",
	".#GlLLllg#ggl#",
	".#TgllGGg####.",
	"..#TGGgg#.....",
	"....#####.....",
	"...#MM##MM#...",
	"...########...",
]
# Broccoli bruiser, fists raised. Cyan seed tank at the back.
const BRUISER := [
	"........##..##.......",
	"....##.#ll##ll#......",
	"...#WW#llllllll###...",
	"..#MM#GllGGllGGlll#..",
	"..####GGGGGGGGGGll#..",
	".#CTT##GGG##GGG#GG#..",
	".#TTTT####LL###L##...",
	".#TYOT#LLLLLLLLL###..",
	".#TOOT#LLL#LLLL#L#O#.",
	"..#TTT#LLL##LL##L##O#",
	"..#MMM#LLLW#LL#WL#mO#",
	"...###l#LLLLLLLL#MMm#",
	"...#OlL#LL#####L#MMm#",
	"..##OO##LL#W#W#L####.",
	".#MM#OO#Ll#####l#....",
	".#MMm#O##llLLLl##....",
	".#mMm####GGGGGgl#....",
	"..###lG########ll#...",
	"...#lll#......#lll#..",
	"..#################..",
	".....................",
]
# Hooded sniper, glowing scope and a long amber-tipped barrel.
const MARKSMAN := [
	".......##.........",
	"......#ll##.......",
	".....#LLLGl#......",
	"....#lGLGGG#......",
	"...#lGGGgggg#.....",
	"...#GGg######.....",
	"...#Gg##RR#Y#.....",
	"...#gg#oYY###.....",
	"....#gg###M#......",
	"...##l###MM#######",
	"..#OGGM#WWWWMMMmO#",
	"..#og#LM#mmm######",
	"..###g#L##m#......",
	"...#Ggg##.#.......",
	"..#ggg##l##.......",
	"..##MM##MM#.......",
	"...########.......",
	"..................",
]
# Spore mortar, heavy red flower and a wide trailing root.
const LOBBER := [
	"...........#####...",
	"......###.#mMMM##..",
	".....#lll#MM###MM#.",
	"....#llL#MM#####M#.",
	".....##l#OMM###Mm#.",
	"...####l#oOMMMmm#..",
	"..#RRRRR##oOOmm#...",
	".#RWWRYYRR##oo#....",
	".#RRRRYRRRR###.....",
	"..#ooooooo##l#.....",
	".#g#######L#l#.....",
	".#GlLLLL#LLL##.....",
	".#GgLLSL#LLL#......",
	".#ggGllllll#.......",
	"..##ggGGGg#........",
	"...#ll###ll#.......",
	"..#LLL###LLL#......",
	"..###########......",
	"...................",
]

# A single red eye in a cracked germination tank, surrounded by carnivorous roots.
# The throne is bilateral, so the right half is reflected from this 16px master.
const OVERSEER_HALF := [
	"......##........",
	"......#l##..####",
	"......#LlG##mMWM",
	"..###..#lG#m###M",
	"..#Ll#####CTTTT#",
	"...#LlG##CTCCTTT",
	"...##GG#CTTCTTYY",
	"..#MM###CTTTTYOO",
	".#MMm###TTTTTTOO",
	".#m##Oo#ttTTTTTt",
	".#M#OY##mmmmMMMM",
	".##OYo#MM##YY###",
	"..#Oo##mm######R",
	".##o#l###GG##RRY",
	".#m#LLL##g#RRYYW",
	".#m#lGLLg##RRYWW",
	".#M##GLlLG#oRRYY",
	".##WW#GllGg##oRR",
	".#GlW##GGglLl###",
	".#lLGG#WW##llLLL",
	".##GlGg#WW####ll",
	"..#Ggll#WW##WW##",
	"..##gGRR#W###W#W",
	".#ML##oo######RR",
	".#mllG##GGg#####",
	".##GlLLL#lllGGgg",
	"..#GG##L##GlLLLl",
	".#GL##Gg#l###Ggl",
	"#llG#GLG#Gl#G##g",
	"#ll##lL##Ll##ll#",
	"###.###.####.###",
	"................",
]

func _stamp(image: Image, position: Vector2i, rows: Array, mirror := false) -> void:
	var width: int = rows[0].length()
	for y in rows.size():
		var row: String = rows[y]
		assert(row.length() == width, row)
		for x in width:
			var dest := position + Vector2i(width - 1 - x if mirror else x, y)
			image.set_pixelv(dest, Color(COLORS[row[x]]))

func _save(image: Image, name: String) -> void:
	var error := image.save_png(OUTPUT + name + ".png")
	if error != OK:
		push_error(error_string(error))
		quit(1)

func _cardinals(front: Array, back: Array, side: Array, offsets: Vector3i) -> Image:
	var atlas := Image.create(42, 42, false, Image.FORMAT_RGBA8)
	_stamp(atlas, Vector2i(0, offsets.x), front)
	_stamp(atlas, Vector2i(21, offsets.y), back)
	_stamp(atlas, Vector2i(0, 21 + offsets.z), side, true)
	_stamp(atlas, Vector2i(21, 21 + offsets.z), side)
	return atlas

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	_save(_cardinals(BODY_FRONT, BODY_BACK, BODY_RIGHT, Vector3i.ZERO), "player")
	_save(_cardinals(WEAPON_FRONT, WEAPON_BACK, WEAPON_RIGHT, Vector3i(8, 1, 11)), "rifle")
	var enemies := {
		"scrapper": SCRAPPER, "dasher": DASHER, "spitter": SPITTER,
		"bruiser": BRUISER, "marksman": MARKSMAN, "lobber": LOBBER,
	}
	for key in enemies:
		var size: int = enemies[key].size()
		var sprite := Image.create(size, size, false, Image.FORMAT_RGBA8)
		_stamp(sprite, Vector2i.ZERO, enemies[key])
		_save(sprite, key)
	var overseer := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_stamp(overseer, Vector2i.ZERO, OVERSEER_HALF)
	_stamp(overseer, Vector2i(16, 0), OVERSEER_HALF, true)
	_save(overseer, "overseer")
	quit()
