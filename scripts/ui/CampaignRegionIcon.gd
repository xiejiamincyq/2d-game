extends Control
## The six field dossiers use the same silhouettes as the live encounter.
const Boss = preload("res://scripts/effects/B1BossSkin.gd")
const Enemy = preload("res://scripts/effects/B1RegionalSprites.gd")
const Catalog = preload("res://scripts/systems/ChapterCatalog.gd")
const Pixel = preload("res://scripts/ui/PixelUI.gd")
const COLORS := [Color("a7ed37"), Color("ff9342"), Color("4ff6e8"), Color("fb88e6"), Color("ffd140"), Color("bc9dff")]
const ROLES := {
	"root_pursuer": ["追击幼根", "rootling"], "spore_spitter": ["孢子射手", "sporeling"],
	"slag_charger": ["炉渣冲锋者", "cinder_runner"], "spark_gunner": ["余烬枪手", "ember_spark"],
	"flanking_crab": ["侧袭蟹", "flanking_crab"], "salt_needle": ["盐针射手", "salt_needler"],
	"splitting_mote": ["分裂母孢", "splitting_mote"], "capsule_planter": ["孢囊种植者", "capsule_planter"],
	"circling_shade": ["环行幽影", "circling_shade"], "echo_sentinel": ["回声哨兵", "echo_sentinel"],
	"space_cutter": ["空间切线者", "space_cutter"], "rift_elite": ["裂隙精英", "rift_elite"],
}
var chapter := 1:
	set(value):
		chapter = clampi(value, 1, 6)
		queue_redraw()

static func actor_art(number: int, index: int) -> Texture2D:
	var role: String = Catalog.get_chapter(number).enemy_roles[index]
	return Enemy.sprite(ROLES[role][1])

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(44, 44)

func _draw() -> void:
	var color: Color = COLORS[chapter - 1]
	var end := size - Vector2.ONE * 3
	draw_rect(Rect2(Vector2.ZERO, size), color.lerp(Pixel.DARK, 0.84))
	for x in [0, end.x]:
		for y in [0, end.y]:
			draw_rect(Rect2(x, y, 3, 3), color)
	draw_texture_rect(Boss.portrait(chapter), Rect2(Vector2.ZERO, size), false)
