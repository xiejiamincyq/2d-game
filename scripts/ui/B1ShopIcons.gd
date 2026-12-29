extends RefCounted
## Sixteen-pixel item markers for the shop, guide and inheritance preview.
## One empty cell on each side is reserved for the ink contour.
const Pixel = preload("res://scripts/ui/PixelUI.gd")
const PALETTE := {
	"#": Pixel.DARK, "s": Color("614773"), "m": Color("a699bd"), "W": Pixel.CREAM,
	"R": Color("cd2b43"), "O": Color("ff742c"), "Y": Pixel.GOLD, "G": Pixel.LIME,
	"B": Color("4161bd"), "T": Color("127f95"), "C": Pixel.CYAN, "H": Color("97ffee"),
	"V": Color("713acd"), "P": Pixel.PINK, "F": Color("ff4fa2"), "A": Color("ffc7fa"),
}

const TILES := {
	"damage": [
		".....YY", "....YWWO", "...YWWYYO", "...YWYYOO", "...YWWYOO", "...YWYYOR",
		"...RROORR", "..WYYYYYOO", "..WYOOROOR", "..WYOOYOOR", "..WYRYWYOR", "..WYOOROOR",
		"...######", "..WYYOOOOO",
	],
	"fire_rate": [
		"........O", ".....O..YO", "....OYO.WYO", "....YWWYWWO.O", "...OYWYOWWYOY", "..OOWWO.YYYYO",
		"..YWWYYOORRO", "..OYO#mmWWWm", ".mmWW#mmsss#", "Wmmmms#mmWWm", "mssss##msss#", ".ssss#mmWWWm",
		"......#msssm",
	],
	"bullet_speed": [
		"...........Y", ".........YYY", ".......YYWYY", "......OWWWYO", "....m#mWWYO", "Y..mW#mYYOO",
		"..mWmm#OOO", ".mWmmms#O", "O.mmmss#", "..#sss#.Y", ".O.###", "Y.Y", ".O",
	],
	"pierce": [
		".....m", "....WWm", "...mWms.....Y", "...mWms...YWO", "...mWms.YWWYO", ".YY#mm#WYOO",
		"YYWW#YWOOR", "OWOOY#RO.", "RRR#Wm#..O", "..#mWms....Y", "...mWms", "....mms", ".....s",
	],
	"gun_lines": [
		"..YY......YY", ".YWYO....YWYO", ".YOOO....YOOO", ".###R....###R", ".WmmO....WmmO",
		".mssR....mssR", "..OO......OO", "..Y.......Y", "...OY....YO", "....YOOOOY", ".....YWWY", ".....OYYO",
		".....OOOO",
	],
	"siege_rounds": [
		".........OOO", ".......OYYWR", "......OYWWYR", "......RYYOOR", ".....m#OORR", "..OOmWW#OO",
		".YOmWmmW#R", "OR#Wmmsm#O", "..O#sss#OO", ".OYOR##.YO", "OYYOR...RO", "WWY....OR", "WY", "Y",
	],
	"orbital_storm": [
		"......Y..OOO", "..Y.....W##YY", "......W#mm#.O", "....Wmmm##.O", "...Wmmsss.",
		"..YYOOOOOO", ".YO#OYYO#OR", "OYY#OYYO#OOR", "O##R####R##R", "OWY#OYYO#OOR", "OYY#OYYO#OOR",
		".ORR####RRR", "..ROOYYOOR", "...RRRRRR",
	],
	"move_speed": [
		"....CWCCCC", "....HWCCCT", "....CCCCCT", "HC..TTTTTC", ".CH.CWCCCT", "HCC.CCCCTT",
		".CC.TTCCCT", "...CWWTCCCHH", "...TCTWTCCTCH", "...TCCTTTTTTC", "...WmWWWmmmms", "...msmmmsmsss",
	],
	"mine": [
		"......H", "......W", ".....CWC", ".....HWC", ".....WCC", ".H...WCC...H", ".WH..WCT..HW",
		".CWH.HCT.CWT", "..CC.WCT.WC", "..TCCTTTCTT", ".mmWmWWmWWmm", "mssCCCTTTTsss", "ss##TTTTT##ss",
	],
	"spike_density": [
		"....C...C", "....C...H", "...HWC.HWC", "...HCT.CTT", ".C.CCT.CTT.C", ".W.TTT.TTT.H",
		".W#.##C##.#W", "HWC..HWC..HWC", "HCC..HWC..CCT", "CCT..HCT..CCT", "TCT..CCT..TTT",
		"mmWmmWmmWmmWm", "ssssCTCTCssss",
	],
	"dash_cooldown": [
		".....WWW", ".....mms", "...HHHCCC..C", "..HCCTTTCC.C", ".HCT..C..CCC", "HC....W.CCCC",
		"HC....W", "CC....WWW", "TC......C..C", "TC.........C", ".TC.......CC", "..TCC...CCT", "....TTTTT",
	],
	"dash_impact": [
		".H.....H", ".WH....WH", ".CWH...CWH", ".CCWH..CCWH", "..CCWH..CCWH", "...CCWH..CCWH",
		"...CCCW..CCCW", "..CCCT..CCCT", ".CCCT..CCCT", ".CCT...CCT", ".CT....CT", ".T.....T",
	],
	"spike_resonance": [
		"......C", "......H", "...C..W..C", "..C..HWC..C", ".C..CHWCC..C", "C..C.WCC.C..C",
		"H..H.WCC.H..H", "C..C.HCT.C..C", ".C..TCCTT..C", "..C.TTTTT.C", "...CmmWmmC", "....sssss",
	],
	"rift_overdrive": [
		".....HCC", "....WHCCT", "...WCCCTTT", "..HCTTBBTTC", ".CCTB####BTC", ".CBB#H##H#BC", "CCTB#C##C#BBC",
		".CTB######BC", "...CTCCCCCC", "..TTTCCCCCTT", ".CB#TTTT#BBC", "CT..BCCT...BC", "B....BB.....B",
	],
	"drone": [
		"......PP", "...m..A...m", "AWWWm.P..mWWWm", "..m.PPPPPP.m", ".mmAWWAPPVVmm", "VVsPP####VVVVs",
		".VVV#WCC#VVVV", "..V##CCC###V", "....VPPPPV", "...T..VV..T", "...C......C",
	],
	"drone_pierce": [
		"......W", "......WP", ".....WWPP", ".....WPVP", "....WWPVPP...P", "....WAPP#P.PP",
		"...WWP#VPPHHC", "CCCHWW#AP#P", "...WA#PVP#P.PP", "..WAPPAVVPPP", ".WPPVVVVVVVVP", "VVVVPPPPPPPVPV",
	],
	"drone_damage": [
		".........A", "......APPW", "..P..PWPVV..P", "....PWVVVPP", "...PVVVPAPP", "..WVVPA#WWA",
		"..PVVV#WCCH", "...VP#WCC#..P", "..PP#WCC#PP", ".PP.WCC..V", "..HCCC", ".WCCC", "WCC", "CC",
	],
	"arc": [
		".......AAAAP", "......AWWAP", ".....AWAPP", "....AWWPP", "...AWAPP", "..AAWWAPPPPP", ".AWWWWAAAPP",
		".PPPPWWAPP", "....PWAPP", "....WWPP", "...WWPP", "...WPP", "..PP", "..P",
	],
	"arc_capacitor": [
		"....mm..mm", "....WW..WW", "..PPPPPPPPPP", ".APWWWAAAPPPV", ".PPVP#HH##PPV", ".APV#WH###PPV",
		".APV#WHHCCPPV", ".APV###WH#PPV", ".APV##WH##PPV", ".PPVVVVVVVPPV", ".APWWAAPPPPPV", "..VVVVVVVVVV",
		"....ss..ss", "....mm..mm",
	],
	"arc_relay": [
		"..AP", ".AWPP...AAPP", ".PPPV...AWPPV", "..PV..CC.PVV", "..C..HCH..C", "..H..CC...C", "..CHCH...CH",
		"..C.CH..HC", ".APP...PPP", "AAWPP.PAWPP", "PPPPV.PPPPV", ".VVV...VVV",
	],
	"health": [
		"....AAAAP", "....WPPPP", "..PPPPPPPPP", ".AWAAAAAAPPP", "PWPP####PPPPV", "PAP#WGGG#PPPV",
		"PP##WGGG##PPV", "PP#WWGGGG#PPV", "PP##GGGG##PPV", "PPV#GGGG#VPPV", "PPVV####VVPPV", ".PPPPPPPPPPV",
		"..VVVVVVVVV",
	],
	"shield_capacity": [
		".....AAA", "...AAWWPPP", ".APPCCCTTPPP", "APPCCWWCTTPPV", "APCHHWCCTTTPV", "APCHWCCTTTTPV",
		"PPCHCCTTTTTPV", "PPCCTTTTTTBPV", ".PTTTTTTTBPV", ".PPTTTTTBPPV", "..PPTTTBPPV", "...PPBBPPV", "....PPPPV",
		".....VVV",
	],
	"thunder_matrix": [
		".....HHH", "...HHWPACC", ".HHPPAPPPVCC", "HWAAAAAAAPVPC", "WPP#WWAAAA##C", "HP#WWAAA#P#VC", "HP#W##PAAPPVC",
		"HP#WWWW##PPVC", "CPPP##W#P#PVC", "CPPP#W#PP#PVC", "CPV#W#PPVVPVC", ".CCPVVVVVVCC", "...CCCCCCC", ".....CCC",
	],
	"specialization": [
		"......Y", ".....YWY", ".....YWY", "....YWWYO", "YYYYWWYYYYYYO", ".YWWYYYYYYYO",
		"..YYYYYYYYO", "...YYOOYYO", "...YYOOYYO", "..YYO..OYYO", "..YO....OYO", "..O......OO",
	],
	"unknown": [
		"....WWWW", "...m....s", ".YYYYYYYYYY", "YWWOOOOOOOYR", "OYOOOOOOOOOR", "###mWWmm####",
		"YOOOmmsOOOOR", "OYOOOOOOOOOR", "OYOORRRROOOR", ".RRRRRRRRRR",
	],
}

static var _icons := {}

static func icon(id: String) -> Texture2D:
	if id.begins_with("specialize_"):
		id = "specialization"
	if not TILES.has(id):
		id = "unknown"
	if _icons.has(id):
		return _icons[id]
	var rows: Array = TILES[id]
	var width := 0
	for row: String in rows:
		width = maxi(width, row.length())
	var offset := Vector2i((16 - width) / 2, (16 - rows.size()) / 2)
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	# A shared one-cell outline prevents a bright edge from bleeding into
	# selected or disabled backgrounds. Paint all silhouettes before details.
	for outline in [true, false]:
		for y in rows.size():
			for x in rows[y].length():
				var pixel: String = rows[y][x]
				if pixel == ".":
					continue
				var at := offset + Vector2i(x, y)
				if outline:
					image.fill_rect(Rect2i(at - Vector2i.ONE, Vector2i(3, 3)), Pixel.DARK)
				else:
					image.set_pixelv(at, PALETTE[pixel])
	_icons[id] = ImageTexture.create_from_image(image)
	return _icons[id]
