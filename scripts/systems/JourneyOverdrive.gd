extends RefCounted
## Energy belongs to the defeated role, never to its current wave, coins or killer.
const Factory = preload("res://scripts/campaign/RegionalEnemyFactory.gd")
const Kind = Factory.BaseEnemy.EnemyKind
const MAX_CHARGE := 100.0
const BOSS_HP_PER_POINT := 20.0

# Keep the six original enemy rewards. Chapter actors can share an underlying
# attack kind (e.g. a Sentinel and an Elite both extend the Spitter).
const BY_KIND := {
	Kind.SCRAPPER: 7.0, Kind.DASHER: 9.0, Kind.SPITTER: 11.0,
	Kind.MARKSMAN: 14.0, Kind.LOBBER: 18.0, Kind.BRUISER: 24.0,
}
# Region archive and combat share one table. The four base actors use
# their attack kind directly. Special actors must keep their own identity.
const BY_ROLE := {
	"root_pursuer": BY_KIND[Kind.SCRAPPER], "spore_spitter": BY_KIND[Kind.SPITTER],
	"slag_charger": BY_KIND[Kind.DASHER], "salt_needle": BY_KIND[Kind.MARKSMAN],
	"spark_gunner": 12.0, "flanking_crab": 12.0, "circling_shade": 13.0,
	"echo_sentinel": 15.0, "capsule_planter": 18.0, "splitting_mote": 14.0,
	"space_cutter": 18.0, "rift_elite": 24.0,
}
const REGIONAL_ACTORS := {
	Factory.SparkEnemy: "spark_gunner", Factory.CrabEnemy: "flanking_crab",
	Factory.ShadeEnemy: "circling_shade", Factory.SentinelEnemy: "echo_sentinel",
	Factory.PlanterEnemy: "capsule_planter", Factory.MoteEnemy: "splitting_mote",
	Factory.CutterEnemy: "space_cutter", Factory.EliteEnemy: "rift_elite",
}
const FRAGMENT := 3.0

static func from_kill(actor: Node) -> float:
	if not is_instance_valid(actor) or not actor is Factory.BaseEnemy or actor.is_in_group(&"bosses"):
		return 0.0
	if actor is Factory.MoteEnemy and actor.is_fragment:
		return FRAGMENT
	var role: String = REGIONAL_ACTORS.get(actor.get_script(), "")
	return BY_KIND.get(actor.kind, 0.0) if role.is_empty() else BY_ROLE[role]
