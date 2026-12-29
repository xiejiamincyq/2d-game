extends RefCounted
## Extra pieces on the existing bones. Left masters are reflected by the
## sprite baker. Their origin uses the same four-unit grid as the base skin.
const PETALS := [
	"...###......",
	"..#sPP##....",
	".#sWWPPP#...",
	"#sWWPFPPF#..",
	"#sPPFFFPFF#.",
	".#PFFrrFPF#.",
	".#PPFFrFPPF#",
	"..#FFFrrPFF#",
	"...##FrFFFr#",
	".###.#FrFr#.",
	"#sPP##rFr#..",
	"#PPFFFr###..",
	".#FFrrr#....",
	"..#####.....",
]
const THORNS := [
	"##........",
	"#Y##......",
	"#WYY#.....",
	".#YOO#....",
	".#YOoO#...",
	".#YOooO###",
	"..#OOo#lL#",
	"..#o##LLL#",
	"...#lLlGG#",
	"....#lGg#.",
	".....###..",
]
const STACK := [
	"....#....",
	"...#Y#...",
	".##YW#...",
	".#YWWY#..",
	"#YOYYOY#.",
	"#OOOooO#.",
	"#########",
	"#wMMmmmM#",
	".#bbbbb#.",
	"##MMMmm##",
	"#bbbbbbb#",
	"#Oo##Oo##",
	"#OY##Oo##",
	"#########",
]
const FLARE := [
	"...#......",
	"..#R#.....",
	".#RO#..#..",
	".#YO#.#R#.",
	"#YWYO#RO#.",
	"#YWWYORY#.",
	".#YWWYOO#.",
	".#OOYOOo#.",
	"..#oooo#..",
	".########.",
	".#wMMbbm#.",
	"..######..",
]
const REEF := [
	"##........",
	"#C#.......",
	"#WC#..#...",
	"#WCCT#C#..",
	".#WCT#C#..",
	".#CTT#CT#.",
	".#CTTACT#.",
	"..#TABBTA#",
	"..#ABBBTA#",
	"...#B##AB#",
	"....##.#B#",
	"........#.",
]
const CORAL := [
	"..#####......",
	".#CCCTT##....",
	"#WCTTTAAT#...",
	"#C##AABBAT#..",
	".#..##BBBAT#.",
	".....#ATRRA#.",
	"..###TTRROR#.",
	".#CTTRRrOOO##",
	".#TTARRrrORR#",
	"..##B##rrrRR#",
	"....#..#####.",
]
const CAPS := [
	"....#####..",
	"...#ssPPP#.",
	"..#sWWPPPF#",
	"..#WWPPFFR#",
	"..#PFFFrrr#",
	"...##WW###.",
	".###.wW#...",
	"#sPP#wW##..",
	"#PWFF#wW#..",
	"#FFrr#wW#..",
	".##w#MwW#..",
	"..#wwMM##..",
	"...####....",
]
const RIBBON := [
	"......####..",
	".....#sPPP#.",
	".....#PPFF#.",
	".....#FPFF#.",
	".....#PFFr#.",
	"....#sPFF#..",
	"...#sPFF#...",
	".##sPFF#....",
	"#Y###Fr#....",
	".#YWW##.....",
	".#rYY#......",
	".#Fr#.......",
	".#r#........",
	"..#.........",
]
const HORNS := [
	"..###.......",
	".#Y#........",
	"#YW#........",
	"#WY#........",
	"#YWY##......",
	"#OYWWY##....",
	".#OYYYYY##..",
	"..#oOOYYYY#.",
	"...##ooOOO#.",
	".....##oOo#.",
	".......###..",
]
const CHIME := [
	".....###..",
	"...##VV#..",
	"..#VPFF#..",
	".#VPFrF##.",
	"#VPFrrFV#.",
	"#VFrrFrF#.",
	"#Vr#rFF##.",
	"##Y##rF#..",
	"..#Y###...",
	"..#OO#....",
	".#YWYO#...",
	"#WWYYYO#..",
	"##OOOo##..",
	"..####....",
]
const PRISM := [
	"#..........",
	"#T#........",
	"#CT#.......",
	".#WCT#.....",
	".#WCCT#....",
	".#CCATA#...",
	"..#ABVUA#..",
	"..#ABBVUA#.",
	"...##BBUUA#",
	".....##BBU#",
	".......###.",
]
const DRONE := [
	"....#....",
	"...#V#...",
	"..#VUV#..",
	".#VUbUV#.",
	"#V#####U#",
	"#U#WPW#b#",
	"#U#PFP#b#",
	".#U###b#.",
	"..#TAT#..",
	".#CAAA#..",
	".#A###...",
	".##......",
]

# One distinct extension per health threshold, two clear wing or crown silhouettes.
static func layers(chapter: int) -> Array:
	var extra := []
	match chapter:
		1:
			_pair(extra, 2, PETALS, Vector2i(-19, -20), "Torso/Head/Crown")
			_pair(extra, 3, THORNS, Vector2i(-22, -13), "Torso/Shoulder@/Arm@")
		2:
			extra.append({"rows": STACK, "at": Vector2i(7, -22), "bone": "Torso/Chimney", "phase": 2})
			_pair(extra, 3, FLARE, Vector2i(-22, -17), "Torso/Shoulder@/Arm@")
		3:
			_pair(extra, 2, REEF, Vector2i(-20, -22), "Torso/Shoulder@/Arm@/Pincer@")
			_pair(extra, 3, CORAL, Vector2i(-22, -1), "Torso/LegB@")
		4:
			_pair(extra, 2, CAPS, Vector2i(-16, -22), "Torso/Head/Cap")
			_pair(extra, 3, RIBBON, Vector2i(-20, 1), "Torso/Cloak@")
		5:
			_pair(extra, 2, HORNS, Vector2i(-16, -22), "Torso/Bell")
			_pair(extra, 3, CHIME, Vector2i(-22, 0), "Torso/Arm@")
		6:
			_pair(extra, 2, PRISM, Vector2i(-17, -25), "Torso/Beacon")
			_pair(extra, 3, DRONE, Vector2i(-22, -4), "Torso/ScopeArm@/Elbow@/Probe@")
	return extra

static func _pair(data: Array, phase: int, rows: Array, left: Vector2i, path: String) -> void:
	data.append({"rows": rows, "bone": path.replace("@", "L"), "at": left, "phase": phase})
	var right := Vector2i(-left.x - rows[0].length(), left.y)
	data.append({"rows": rows, "bone": path.replace("@", "R"), "at": right, "phase": phase, "flip": true})
