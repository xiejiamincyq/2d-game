extends RefCounted
## Pixel masters in four-world-unit cells, relative to the physical centre.
## Mirrored pairs share the same art, with independent joints on each side.

# Salt king. Shards, gaze, jaw and both raised pincers move independently.
const WALKER := [
	".....#######",
	"...##OORRrr#",
	"..#YOOORrr##",
	".#YRRRr###..",
	".#RRrr#.....",
	"#TTr##......",
	"#CT#........",
	"###.........",
]

const FORELEG := [
	"......######",
	"....##ORRRr#",
	"...#YORRrr##",
	"..#OORrr##..",
	".#WRrr##....",
	".#ORr#......",
	"#CTT#.......",
	"#TA#........",
	"###.........",
]

const ARM := [
	".#########..",
	"#ORRRRRRRr#.",
	"#OOOORRRRrr#",
	"#OOrrrRROOr#",
	"#rrrrrrRROO#",
	".#rrrRROOOr#",
	".###rrRRrr#.",
	"....######..",
]

const CARAPACE := [
	".......##########.......",
	".....##ssOOOOOOOo##.....",
	"...##sOOOOORRRRRRoo##...",
	"..#sOORRoooooooooRRRo#..",
	".##ORRo############oR##.",
	"#sOOR################RR#",
	"#OOR##################R#",
	"#RR##################Rr#",
	"#R####################r#",
	"#Rr##################rr#",
	"#rRR################RRr#",
	".#rROO############OORr#.",
	".#rRRooORRRRRRRROooRRr#.",
	"..#rRRRRROOOOOORRRRRr#..",
	"...#rrRRRYWWWWYRRRrr#...",
	"....##rrrOYWWYOrrr##....",
	"......###rOYYOr###......",
	".........######.........",
]

const CRYSTALS := [
	".........##.........",
	"........#WW#........",
	".......#WWCT#.......",
	"..##...#WCCT#...##..",
	".#CW#..#WCTT#..#WC#.",
	".#CCT##WCCTTA##CCT#.",
	".#WCTT#WCCCTA#WCAT#.",
	"..#CTT#CCTTTA#TTA#..",
	"..#TTTACCTTTBTTAA#..",
	"...#TAACTTTAATTA#...",
	"...#AABBTAABBABB#...",
	"....############....",
]

const JAW := [
	"##############",
	"#WW########WW#",
	".#W########W#.",
	"..###rrrr###..",
	"...#Rssssr#...",
	"....######....",
]

const EYE := [
	"#####..",
	"#WYY##.",
	"#YYYY##",
	".#OYYY#",
	"..#####",
]

const CLAW := [
	".....####....",
	"...##ssOO#...",
	"..#WOOOORR#..",
	".#WOORRRRRR#.",
	".#OORRR####..",
	"#OORRR#....#.",
	"#ORRR#....#W#",
	"#RRRR#...#OR#",
	"#RRRR####ORR#",
	"#RRRRRRRRRRR#",
	"#rRRROOORRRr#",
	".#rROYYOORr#.",
	".#rrOWYOrrr#.",
	"..##rOOrr##..",
	"....#####....",
]

# Living grimoire. Each eye rides its own leaf, and the bookmark is its tongue.
const PAGE_WING := [
	"##..........",
	"#W##........",
	"#WWW##......",
	".#WWWW##....",
	".#wWWWWW##..",
	"..#wWWWWWW#.",
	"..##wwWWWWW#",
	".#WWMMwWWWW#",
	".#WWWWwwWWW#",
	"..#WWWWWWWW#",
	"...#wwWWWWW#",
	"...###wWWWW#",
	"..#WWWMMWWW#",
	"...##WWWWww#",
	".....######.",
]

const BOOK_LEAF := [
	"..########.....",
	".#YWWWWWWW##...",
	".#WWWWWWWWWW##.",
	"##WWwwwwWWWWWW#",
	"#YWWWWWWWWWWWW#",
	"#YWwwWWWWWWWWWm",
	"#OwwWWWWWWWWWWm",
	"#VWWWWWWWWWWWWm",
	"#UWWWWWWWWWWWWm",
	"#UWWWWWWWWWWWWm",
	"#UWWWWWWWWWWWWm",
	"#UWWWWWWWWWWWWm",
	"#VWwwWWWWWWWWWm",
	"#YWWWWWWWWWWWWm",
	"#YWWwwwwWWWWWWm",
	"#YwwMMMMwwWWWWm",
	"#OYwWWWWMMwwWWm",
	"#YYOwwwwwwMMwwm",
	"#OYYOVVVVVUUUmm",
	".##OUUUUUUUUUU#",
	"...#########Ub#",
	"............###",
]

const ROOT := [
	".......######.......",
	"......#VUUUUb#......",
	".....#VU####Ub#.....",
	"....##U######b##....",
	"...#UU########Ub#...",
	"..#UWWWWWWWWWWWWb#..",
	".#UWWWWWWWWWWWWWWb#.",
	"#UWWWWWWWmmWWWWWWWb#",
	"#UWWWWWWWmmWWWWWWWb#",
	"#UWWWWWWWmmWWWWWWWb#",
	"#UWWWWWWWmmWWWWWWWb#",
	"#UWWWWWWWmmWWWWWWWb#",
	"#UWWWWWWWmmWWWWWWWb#",
	"#UWWWWWWWmmWWWWWWWb#",
	"#UWWWWWWWmmWWWWWWWb#",
	"#UWWWWWWWmmWWWWWWWb#",
	"#UWWWWWWWmmWWWWWWWb#",
	"#UWWWWWWWmmWWWWWWWb#",
	"#UWWWWWWWmmWWWWWWWb#",
	"#UVVVVVVUUUUVVVVVVb#",
	".##UUUUUUUUUUUUUU##.",
	"...##############...",
	".....##########.....",
]

const CROWN := [
	".....#######.....",
	"...##PPPPPPF##...",
	"..#PPWWPPPFFFV#..",
	".#PWWWPFFFWFFUV#.",
	".#PPPFFFFWWWUUU#.",
	"#VFFFUUUUUUUUUUb#",
	"#UUUbbbVVVbbbUUU#",
	".####CTTTTTC####.",
	"....#TTDTDTT#....",
	"....#TD###DT#....",
	"....#########....",
]

const MOUTH := [
	"##..............##",
	"#b##############b#",
	".#bWW########WWb#.",
	"..#bW########Wb#..",
	"..####rrrrrr####..",
	"....##RRRRRR##....",
	".....#sRRRRR#.....",
	".....#sRRRRR#.....",
	".....#sRRRrr#.....",
	".....#RR#Rrr#.....",
	".....#r#.#rr#.....",
	".....##...##......",
]

const SPORES := [
	"..###....",
	".#WPP#...",
	".#PPF#...",
	"..###....",
	"......#..",
	".....#T#.",
	"......#..",
]

const GEM := [
	"..####..",
	".#OYYO#.",
	"#OYWYYO#",
	".#OYYO#.",
	"..#OO#..",
	"...##...",
]

const PAGE_EYE := [
	"###......",
	"#b###....",
	"##b####..",
	".#bTTT###",
	".#bCTTTT#",
	"..#CTTTT#",
	"...######",
]

static func layers(chapter: int) -> Array:
	match chapter:
		3: return _salt_king()
		4: return _grimoire()
	return []

static func _salt_king() -> Array:
	return [
		{"bone": "Torso/LegBL", "at": Vector2i(-20, 0), "rows": WALKER},
		{"bone": "Torso/LegBR", "at": Vector2i(8, 0), "rows": WALKER, "flip": true},
		{"bone": "Torso/LegFL", "at": Vector2i(-16, 5), "rows": FORELEG},
		{"bone": "Torso/LegFR", "at": Vector2i(4, 5), "rows": FORELEG, "flip": true},
		{"bone": "Torso/ShoulderL/ArmL", "at": Vector2i(-17, -6), "rows": ARM},
		{"bone": "Torso/ShoulderR/ArmR", "at": Vector2i(5, -6), "rows": ARM, "flip": true},
		{"bone": "Torso/Carapace", "at": Vector2i(-10, -19), "rows": CRYSTALS},
		{"bone": "Torso", "at": Vector2i(-12, -9), "rows": CARAPACE},
		{"bone": "Torso/Head/EyeStalkL", "at": Vector2i(-8, -5), "rows": EYE},
		{"bone": "Torso/Head/EyeStalkR", "at": Vector2i(1, -5), "rows": EYE, "flip": true},
		{"bone": "Torso/Head/Jaw", "at": Vector2i(-7, 0), "rows": JAW},
		{"bone": "Torso/ShoulderL/ArmL/PincerL", "at": Vector2i(-22, -15), "rows": CLAW},
		{"bone": "Torso/ShoulderR/ArmR/PincerR", "at": Vector2i(9, -15), "rows": CLAW, "flip": true},
	]

static func _grimoire() -> Array:
	return [
		{"bone": "Torso/CloakL", "at": Vector2i(-22, -13), "rows": PAGE_WING},
		{"bone": "Torso/CloakR", "at": Vector2i(10, -13), "rows": PAGE_WING, "flip": true},
		{"bone": "Torso/Book", "at": Vector2i(-10, -12), "rows": ROOT},
		{"bone": "Torso/Head/Cap", "at": Vector2i(-9, -20), "rows": CROWN},
		{"bone": "Torso/Book/PageL", "at": Vector2i(-15, -10), "rows": BOOK_LEAF},
		{"bone": "Torso/Book/PageR", "at": Vector2i(0, -10), "rows": BOOK_LEAF, "flip": true},
		{"bone": "Torso/Book/PageL", "at": Vector2i(-11, -6), "rows": PAGE_EYE},
		{"bone": "Torso/Book/PageR", "at": Vector2i(2, -6), "rows": PAGE_EYE, "flip": true},
		{"bone": "Torso/Book/Spine", "at": Vector2i(-9, 2), "rows": MOUTH},
		{"bone": "Torso/Head/GillL", "at": Vector2i(-17, -19), "rows": SPORES},
		{"bone": "Torso/Book/Spine", "at": Vector2i(-4, -10), "rows": GEM},
	]
