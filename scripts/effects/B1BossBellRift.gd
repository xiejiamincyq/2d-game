extends RefCounted
## Sprite layers in four-unit pixels, drawn back to front. Each attacking part
## uses the bone that carries its chapter projectile or contact marker.

const BELL_WING := [
	"..###...........",
	".##V##..........",
	".#VVP###........",
	".#VUPPP###......",
	"##U##FPPP###....",
	"#V#r##FFPPV##...",
	"#U#rF#rUFVVV##..",
	"###FF#rU##VVU##.",
	".##Fr#r#FF#VUU##",
	".#Fr#rFFrr##UUU#",
	".#rr#FFrr#r#UUb#",
	".###rFr##FF#bbb#",
	"...##r#rFFrr#bb#",
	"....###Frrr##bb#",
	"......#rr##.####",
	"......###.......",
]

const BELL_CHAIN := [
	"..###.",
	"..#O#.",
	"..#Y#.",
	".##O##",
	".#Y#O#",
	".##O##",
	"..#Y#.",
	"..#O#.",
	".##Y##",
	".#Y#O#",
	".##O##",
	"..###.",
]

const BELL_PENDANT := [
	"...##...",
	"..#YY#..",
	".#WOOY#.",
	"##OsFO##",
	"#YsPPFr#",
	"#YPPFFr#",
	".#OFRr#.",
	"..#Oo#..",
	"...##...",
]

const BELL_CLAPPER := [
	"...#####...",
	"...#ooo#...",
	"...#OOO#...",
	"...#YYY#...",
	"..##YYY##..",
	".##OOOOO##.",
	".#YYWWYYY#.",
	"##YWWYYYO##",
	"#OYWYYYOoo#",
	"#OYYYOoooU#",
	".#OOOooUU#.",
	".##ooooo##.",
	"..#######..",
]

const BELL_HOOD := [
	".........########........",
	".......##YYYYYYYO##......",
	"......#YYWWWWYYYYOO#.....",
	".....#YWYYOOOYYOYYOo#....",
	"....#YWWYYYOYYYOOYOOo#...",
	"....#YWYY####Y####YOo#...",
	"...#OWYY##VVV#VVV##YOo#..",
	"...#YWWW#bbbbbbbb##YYo#..",
	"...#WWYO############Oo#..",
	"...#WYY##CT######TC##o#..",
	"...#YYY##CCCT##TCCC##o#..",
	"...#YOO##TTTT##TTTT##o#..",
	"..#OYYO###TT####TT###Oo#.",
	"..#YYYY##W########W##Yo#.",
	".#OWWWYO##W######W##OYoo#",
	".#YWWYYYY##########YOYOO#",
	"#YWWYYOOOOYYYYYYYYOOOYYO#",
	"#YYYOOOOOoOOOOOOOOOOOOOO#",
	"#OOoo################ooo#",
	".####bbUUUUUUUUUUbb#####.",
	".....##############......",
]

const BELL_CROWN := [
	"......###......",
	".....#YYY#.....",
	".##..#YWY#..##.",
	"#YY##YWWYY##YY#",
	"#YWOYYOOOYYOWY#",
	"#YWOO#sss#OOOY#",
	".#YO#sWPPF#OO#.",
	".#OO#sPPFFr#O#.",
	"..#YO#PFF#OO#..",
	"..#OOO#F#OOO#..",
	"..#YYY###YYY#..",
	"..#OOOOOOOOO#..",
	"...#########...",
]

const RIFT_PROBE := [
	"...#...",
	"..#C#..",
	".#CWC#.",
	".#WCT#.",
	".#C#T#.",
	"#T#s#A#",
	"#CsPPT#",
	"#TPFFT#",
	"#A#F#A#",
	".#A#B#.",
	".#VUB#.",
	"..#U#..",
	"..#B#..",
	"...#...",
]

const RIFT_TENDRIL := [
	".........####.",
	".......##AVV##",
	"......##TTVVU#",
	".....#ACCUUb##",
	"....#VCTUb###.",
	"...#VVUUb##...",
	"...#VUbb##....",
	".##UUb##......",
	"#VVUU##.......",
	"#VVU##...##...",
	"#UUU#...#CT#..",
	".#UUV###WC#...",
	".#bUVVACT#....",
	"..##UbBB#.....",
	"....####......",
]

const RIFT_KEEL := [
	"..######..",
	".#VVUUUU#.",
	"#AVVVVUUU#",
	"#TCAVVUUU#",
	".#ACCAAB#.",
	".#bACTAb#.",
	"..#bATb#..",
	"..##bb##..",
	"...#CC#...",
	"...#WT#...",
	"...#CT#...",
	"....##....",
]

const RIFT_SHELL := [
	"..........#######..........",
	".......###UVVVVVU###.......",
	".....##VVVVVVVVVVVVU##.....",
	"....#VVVVUUU###UUUUVVU#....",
	"...#VVVUUU##TCT##UUUUVU#...",
	"..#VVUUUbb##ATA##bUUUUVU#..",
	".#VVUUbb####U#U####bbUUVU#.",
	".#VUUbb#############bbUUU#.",
	"#VUUb#################bUUU#",
	"#UUb###################bUU#",
	"#Ub#####################bU#",
	"#Ub#####################bU#",
	"#Ub#####################bU#",
	"#Ub#####################bU#",
	"#VUbb#################bbUU#",
	"#UVUbb###############bbUUB#",
	".#bTVVbb###########bbUUTb#.",
	".#bTCTVVbb#######bbUUCTTb#.",
	"..#bATCCAVVUUUUUVVACCTAb#..",
	"...#bbAATTCCCCCCTTTAAbB#...",
	"....##UbBBATTTTABBBbU##....",
	"......##UbbBBBBBbbU##......",
	"........##UUUUUUU##........",
	"..........#######..........",
]

const RIFT_LENS := [
	".......#######.......",
	"....###wWWWWWw###....",
	"..##wWWWWWWWWWWWw##..",
	".#wWWWWWWWWWWWWWWWw#.",
	"#wWWWWWWWWWWWWWWWWWw#",
	"#WWWWWWWWWWWWWWWWWWW#",
	"#wWWWWWWWWWWWWWWWWWw#",
	".#wWWWWWWWWWWWWWWWw#.",
	"..##wwWWWWWWWWWWW##..",
	"....###wwwwwww###....",
	".......#######.......",
]

const RIFT_PUPIL := [
	"...#####...",
	"..#sPPPP#..",
	".#sWW#PPF#.",
	"#PsWW##PPF#",
	"#PPP####PF#",
	"#PF######F#",
	"#FFP####FF#",
	"#FFPP##sWF#",
	".#FRR#FsF#.",
	"..#rrrrr#..",
	"...#####...",
]

const RIFT_BEACON := [
	".........#.........",
	"........#C#........",
	".......#CWC#.......",
	"......#CWCTT#......",
	"..##..#CCTTT#..##..",
	".#CT#..#TTA#..#TC#.",
	"#CCCT#..#A#..#TCCC#",
	".#TTT#...#...#TTT#.",
	"..#AA#..###..#AA#..",
	"...##..#UVU#..##...",
	"......#VUUUU#......",
	".......#####.......",
]


static func layers(chapter: int) -> Array:
	if chapter == 5:
		return [
			{"bone": "Torso/ArmL", "at": Vector2i(-22, -15), "rows": BELL_WING},
			{"bone": "Torso/ArmR", "at": Vector2i(6, -15), "rows": BELL_WING, "flip": true},
			{"bone": "Torso/ArmL/ForearmL/HandL/ChainL", "at": Vector2i(-17, -3), "rows": BELL_CHAIN},
			{"bone": "Torso/ArmR/ForearmR/HandR/ChainR", "at": Vector2i(11, -3), "rows": BELL_CHAIN, "flip": true},
			{"bone": "Torso/ArmL/ForearmL/HandL/ChainL/PendantL", "at": Vector2i(-18, 7), "rows": BELL_PENDANT},
			{"bone": "Torso/ArmR/ForearmR/HandR/ChainR/PendantR", "at": Vector2i(10, 7), "rows": BELL_PENDANT},
			{"bone": "Torso/Bell/Clapper", "at": Vector2i(-5, 2), "rows": BELL_CLAPPER},
			{"bone": "Torso/Bell", "at": Vector2i(-12, -13), "rows": BELL_HOOD},
			{"bone": "Torso/Head/Crown", "at": Vector2i(-7, -25), "rows": BELL_CROWN},
		]
	if chapter == 6:
		return [
			{"bone": "Torso/LegL/ShinL", "at": Vector2i(-16, -2), "rows": RIFT_TENDRIL},
			{"bone": "Torso/LegR/ShinR", "at": Vector2i(2, -2), "rows": RIFT_TENDRIL, "flip": true},
			{"bone": "Torso/Keel/Counterweight", "at": Vector2i(-5, 2), "rows": RIFT_KEEL},
			{"bone": "Torso", "at": Vector2i(-13, -18), "rows": RIFT_SHELL},
			{"bone": "Torso/Lens", "at": Vector2i(-10, -13), "rows": RIFT_LENS},
			{"bone": "Torso/Lens/Pupil", "at": Vector2i(-4, -13), "rows": RIFT_PUPIL},
			{"bone": "Torso/ScopeArmL/ElbowL/ProbeL", "at": Vector2i(-22, -17), "rows": RIFT_PROBE},
			{"bone": "Torso/ScopeArmR/ElbowR/ProbeR", "at": Vector2i(15, -17), "rows": RIFT_PROBE, "flip": true},
			{"bone": "Torso/Beacon", "at": Vector2i(-9, -27), "rows": RIFT_BEACON},
		]
	return []
