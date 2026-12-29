extends RefCounted
## Four world units per texel. Anchors are measured from the resting body centre.
## Shared left/right silhouettes mirror their pixels before the native rig moves.

const ROOT := [
	"......#####.",
	".....#glGG#.",
	"....#lLLlg##",
	"...#gGLlllg#",
	"..#lGGGgGll#",
	"..#lllg#Ggg#",
	".#GLll#.#lg#",
	"#lLlgg#..#g#",
	"#ggg##...###",
	"####........",
]

const WHIP := [
	"......#########.",
	"....##lllllLGGG#",
	"...#LLLGggggggg#",
	"..#LLlgg####GGG#",
	".##Llg##....###.",
	"#llGlg#.........",
	"#lLggG#.........",
	"#lLllG##........",
	".#lLlGG###......",
	".##lllgGGg#.....",
	"..##lllgGg#.....",
	"...#GllGGg#.....",
	"....#gGGgg#.....",
	".....#####......",
]

const CALYX := [
	".....##############.....",
	"....#gGGGGGGGgggGgg#....",
	"....#GllllllllllGGg#....",
	"....#lLllllllllllGg#....",
	"..###lLlllllllllllg####.",
	".#gGGglLLllllllLLglGGGG#",
	"#lLLLGggGGGGGGGGGGGlLLl#",
	".#lLLLlGg########glLLl#.",
	"..##llLL#oOOYYOOo#LLl##.",
	"....#GGl#OYWWYOOo#lG#...",
	"...#lLgl#OYWYYOOo#lgG#..",
	"..#lLLgg#oOYYOOoo#GlLl#.",
	".#lLlGggg#oOOOoo#GglLLl#",
	".#lGG#lllg######glggglg#",
	".####glllgGlGggGglg###g#",
	".....#Lg#gGggGg#gll#..##",
	"....#gg#.##glg#.##g#....",
	"....###...####...###....",
]

const CROWN := [
	"...........###...........",
	"..........#LLl#..........",
	"..####...#lLLll#....####.",
	".#LLll##.#lLllG#..##lLLl#",
	".#lLLllG##lGllG###llLLll#",
	"..#lLLllg##GGGg#llLLllG#.",
	"..#GlLllggg####gLLlllg#..",
	"...#GllGG##FssF##llggG#..",
	"....##GGg#FPWssPF#Ggg#...",
	".....####rPWssPPP####....",
	"......###rPPPPPPF###.....",
	"........#rFFFFFFFr#......",
	".........#########.......",
]

const MOUTH := [
	"........##########......",
	".....###LLLLLLLLLL###...",
	"....#LLLWWWLLLLLLLLLl#..",
	"...#LLWWLLLLLLLLLLLLLl#.",
	"..#LLLLLLLLLLLLLLLLLLll#",
	".#llLLL##LLLLLLLLLL##ll#",
	"#GllLLL####LLLLLL####ll#",
	"#GllLLLL####LLLL####Lll#",
	"#GllLLLLL###LLLL###LLll#",
	"#glLLLsLL###LLLL###LsLl#",
	"#glLLsssLLLLLLLLLLLssLl#",
	".#GlLLL##############l#.",
	".#GlLll#WW##WW##WW###l#.",
	"..#GGll##W##WW##W###l#..",
	"...#GGll##rrFFrr###lg#..",
	"....#GGlg##FPPF###gg#...",
	".....#gGGg######gGg#....",
	"......###gggGGGgg##.....",
	".........########.......",
]

const BUD := [
	"....##..##.",
	"...#ll##lL#",
	".###Ll#LlG#",
	"#lLlGGglG##",
	".#Glg##gg#.",
	"..###FF###.",
	"..#FPssPFr#",
	".#rPPWPPFr#",
	".#rFPPFFr##",
	".##rFFr##W#",
	"..##rr#W##.",
	"....####...",
]

const TREAD := [
	"....#######.",
	"...#Mmmmmbb#",
	"..#mmmmmmbb#",
	"..##########",
	".#oOOOOOOOo#",
	"#OYYOOOOOOo#",
	"#Oooooororo#",
	"#bbbbbbbbbb#",
	"#bb##bb##bb#",
	"############",
]

const CHIMNEY := [
	".....###....",
	".#..#Oo#....",
	"#O###YOO#.#.",
	"#OOOYYYOO#O#",
	".#OYYYWWYO#.",
	".#OYWYWWYO#.",
	"..##########",
	".#MMwwMMMmm#",
	".#mbbbbbbmm#",
	".#MMMMMMMMm#",
	"..##mmbbb##.",
	"...#YYOOO#..",
	"...#mbbbb#..",
	"...#YYOOO#..",
	"...#mbbbb#..",
	"...#Mmbbb#..",
	"...#######..",
]

const PAULDRON := [
	".....#########.",
	"...##YYYYYOOOo#",
	"..#YYWYYOOOOOo#",
	".#YOOOOOOOOOoo#",
	".#OOooooorrooo#",
	"#Oo#MM##MM#ooo#",
	"#Oo#bm##bm#ooo#",
	"#Ooooooooooooo#",
	".##rrrrrrrrrr#.",
	"..###########..",
	"..#mmmMmmmM#...",
	"..#bmbbmbbb#...",
	"..##########...",
]

const FIREBOX := [
	".....###############....",
	"...##MmmmbbbbbbmmMM##...",
	"..#MMMmmmbbbbbbbmmmmm#..",
	".#Mmmmbbbbbbbbbbbbbbbb#.",
	".#Mmbbbbbbbbbbbbbbbbbm#.",
	".#Mmbbbbbbbbbbbbbbbbbm#.",
	".#Mmbbbbbbbbbbbbbbbbbm#.",
	".#Mmmmbbbbbbbbbbbbbbmm#.",
	"#MMmmmbbbbbbbbbbbbbbbmm#",
	"#bMbmmmmmmbbbbbbbbbbbbb#",
	"#mMb#MMmmbbbbbbbbbbbbbm#",
	"#mMb#MMmmmbbbbbbbbmmmmM#",
	"#mMb#MMmmmbbbbbbbbbbmmM#",
	"#mMb#MMmmmbbbbbbbbbbmmM#",
	"#mMb#MMmmmbbbbbbbbbbmmM#",
	"#mMb#MMmmmbbbbbbbbbbmmM#",
	"#mMb#MMmmmbbbbbbbbbbmmM#",
	"#mmm#mmmmmmmmmmmmmmmmmb#",
	"#bbb####################",
	"#bbb#YYbbYYbbYYbbYYbbYY#",
	".#bb#YbbYYbbYYbbYYbbYY#.",
	"..####################..",
	"...#bbbbbbbbbbbbbbbb#...",
	"....################....",
]

const VISOR := [
	"........#########....",
	"......##YYWWYYYOO##..",
	".....#YYYYYYOOOOOOO#.",
	"....#YYOOOOOOOOOOOoo#",
	"..##OOoooooooOOOOOoo#",
	".#oOOoo##############",
	".#oOoo##WWY######YW##",
	".#Oooo###WYY####YY###",
	".#oooo####YY####YY###",
	".#ooo################",
	".#ooor#MMMmmbbbbmmm##",
	"..#rrr##############.",
	"...######.....#####..",
]

const GRATE := [
	"...#############..",
	".##MwwwwMMMMMMMm#.",
	"#MM############Mm#",
	"#M#Ooorrroooooor##",
	"#m#OYYOoOoOYOYOo##",
	"#m#YWWWYOOYYWYOO##",
	"#m#YW#WY#YY#WY#Y##",
	"#m#YY#YY#WY#YY#Y##",
	".#m#O#OO#OY#OO#o#.",
	".#m##############.",
	"..#bbbbbbbbbbbb#..",
	"...############...",
]

const PISTON := [
	"...######...",
	"..#YOOOOO##.",
	".#YOOOOOOOo#",
	"#YOOOoooooo#",
	"#Oo#MM#oo#o#",
	"#Oo#MM#oo#o#",
	"#Oooooooooo#",
	"############",
	"#Mb#Mb#Mb#m#",
	"#Mm#Mm#Mm#m#",
	"#mm#mm#mm##.",
	".########...",
]

const GARDEN := [
	{"bone": "Torso/LegL/ShinL/FootL", "at": Vector2i(-12, 8), "rows": ROOT},
	{"bone": "Torso/LegR/ShinR/FootR", "at": Vector2i(0, 8), "rows": ROOT, "flip": true},
	{"bone": "Torso/ShoulderL/ArmL/ForearmL", "at": Vector2i(-20, -8), "rows": WHIP},
	{"bone": "Torso/ShoulderR/ArmR/ForearmR", "at": Vector2i(4, -8), "rows": WHIP, "flip": true},
	{"bone": "Torso", "at": Vector2i(-12, -2), "rows": CALYX},
	{"bone": "Torso/Head/Crown", "at": Vector2i(-12, -22), "rows": CROWN},
	{"bone": "Torso/Head", "at": Vector2i(-11, -13), "rows": MOUTH},
	{"bone": "Torso/ShoulderL/ArmL/ForearmL/HandL", "at": Vector2i(-20, 0), "rows": BUD},
	{"bone": "Torso/ShoulderR/ArmR/ForearmR/HandR", "at": Vector2i(9, 0), "rows": BUD, "flip": true},
]

const FORGE := [
	{"bone": "Torso/LegL/ShinL/FootL", "at": Vector2i(-13, 8), "rows": TREAD},
	{"bone": "Torso/LegR/ShinR/FootR", "at": Vector2i(1, 8), "rows": TREAD, "flip": true},
	{"bone": "Torso/Chimney", "at": Vector2i(-16, -22), "rows": CHIMNEY},
	{"bone": "Torso/ShoulderL/ArmL", "at": Vector2i(-19, -9), "rows": PAULDRON},
	{"bone": "Torso/ShoulderR/ArmR", "at": Vector2i(4, -9), "rows": PAULDRON, "flip": true},
	{"bone": "Torso", "at": Vector2i(-12, -10), "rows": FIREBOX},
	{"bone": "Torso/Head", "at": Vector2i(-10, -14), "rows": VISOR},
	{"bone": "Torso/Chest/Door", "at": Vector2i(-8, -3), "rows": GRATE},
	{"bone": "Torso/ShoulderL/ArmL/ForearmL/HandL", "at": Vector2i(-21, -1), "rows": PISTON},
	{"bone": "Torso/ShoulderR/ArmR/ForearmR/HandR", "at": Vector2i(9, -1), "rows": PISTON, "flip": true},
]

static func layers(chapter: int) -> Array:
	match chapter:
		1: return GARDEN
		2: return FORGE
	return []
