extends RefCounted
## Only damage accepted by Player reaches this recap. The attacker still owns
## timing, contact, and amount. Player attack multipliers use a separate ledger.
const SOURCES := {
	&"pressure_plate": ["压板", "脚下亮起橙圈时走出圈外，也可以提前摧毁压板。"],
	&"enemy_contact": ["敌人近身攻击", "敌人抬手时侧移，离开它正前方。"],
	&"enemy_pounce": ["敌人飞扑", "看到扑击路线后向侧面走，别沿直线后退。"],
	&"projectile": ["敌方投射物", "迎面来弹时横向移动，借墙挡住后续弹道。"],
	&"marksman": ["远程直射", "射线锁定后向侧面走，离开整条弹道。"],
	&"lobbed": ["抛射爆炸", "抛射物落地前，离开标记的爆炸范围。"],
	&"cinder_charge": ["冲锋撞击", "锁定方向后横移，避开整条冲锋路线。"],
	&"crab_pincer": ["蟹钳夹击", "蟹钳抬起时退到扇形范围外。"],
	&"mote_pulse": ["孢群近击", "避开孢群前方，也要和分裂的小孢子保持距离。"],
	&"echo_ring": ["哨兵音波", "避开扩张的波沿，或绕到碑柱后面。"],
	&"shade_ambush": ["幽影侧袭", "留意侧面的预警，横移避开突进路线。"],
	&"space_cut": ["空间切线", "切线锁定后向两侧走，别沿着切线移动。"],
	&"elite_sweep": ["精英横扫", "靠近精英时留意扇形预警，退到轮廓外。"],
	&"rift_shard": ["精英碎片", "沿碎片之间的空隙移动，或绕到设备岛后面。"],
	&"vine_lash": ["藤冠守卫的藤鞭", "看到扇形预警，绕到藤鞭侧面或退到扇区外。"],
	&"vine_roots": ["藤冠守卫的根刺", "离开中心落点后继续移动，避开两侧的根刺。"],
	&"vine_seed": ["藤冠守卫的种雨", "种子沿预览弹道飞行，提前走到弹道间隙。"],
	&"furnace_jet": ["炉心督工的扇喷", "看到扇形预警后，向最近的侧边走出扇区。"],
	&"furnace_ram": ["炉心督工的冲撞", "沿锁定路线的侧面躲开，等督工撞墙停下。"],
	&"furnace_vents": ["炉心督工的热喷口", "看清三个落点，走出橙圈再停下。"],
	&"tide_ripple": ["潮壳巨兽的环潮", "危险在扩张的波沿，提前退入中心或向外跑。"],
	&"tide_pincer": ["潮壳巨兽的侧钳", "沿钳尖扫掠轮廓的侧面走出预警区。"],
	&"tide_salt": ["潮壳巨兽的盐喷", "看清分叉弹道，借闸墙挡住盐片。"],
	&"archive_page": ["藏孢书记的页刃", "页刃锁定后向侧面移动，或绕到书架后面。"],
	&"archive_seal": ["藏孢书记的菌封", "看清两处锁定落点，走到两个圈外。"],
	&"bell_priest_strike": ["钟骨司祭的钟槌", "钟槌落下前向侧面走，离开狭长的预警区。"],
	&"bell_priest_pendant": ["钟骨司祭的双坠", "双坠会沿原路折返，等它们飞回再穿过。"],
	&"bell_priest_crown": ["钟骨司祭的冠钟", "避开分叉弹道，利用碑柱挡住后续音钉。"],
	&"rift_observer_beam": ["裂隙观测者的窄束", "窄束锁定后立即横移，离开整条射线。"],
	&"rift_observer_probe": ["裂隙观测者的探针", "留意两处标记，避开探针的路线和落点。"],
	&"rift_observer_refract": ["裂隙观测者的折射", "碎片分批到来，走弹道间隙或借设备岛挡住。"],
	&"foundry_heat": ["热喷口", "预警时离开喷口，等热气散去再通过。"],
	&"salt_tide": ["盐蚀潮带", "向潮带最近的侧边走，避开亮起的区域。"],
	&"archive_spore": ["孢巢", "离开孢巢范围，或提前摧毁孢巢。"],
	&"echo_beat": ["回声连击", "第一处落点亮起后，留意相邻的第二处落点。"],
	&"rift_fault": ["裂隙断层", "横向避开移动的裂隙。"],
}
const FALLBACK := ["其他伤害", "保持移动，留意脚下和身边的预警。"]

static func describe(hit: Dictionary) -> String:
	if hit.is_empty():
		return ""
	var info: Array = SOURCES.get(hit.source, FALLBACK)
	return "最后受击 · %s / 护盾抵消 %s / 实际扣血 %s\n%s" % [
		info[0], String.num(hit.absorbed, 2), String.num(hit.health_loss, 2), info[1],
	]

# Some existing targets only accept the amount. Choose the signature before
# delivery so a rejected hit is never retried.
static func deliver(target: Node, amount: float, source: StringName) -> void:
	if Callable(target, &"take_damage").get_argument_count() == 1:
		target.take_damage(amount)
	else:
		target.take_damage(amount, source)
