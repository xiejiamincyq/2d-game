extends SceneTree
## Check actual death/damage signals in the playable chapter coordinator.
## Registered as an external script against the exported PCK as well.
const Registry = preload("res://scripts/campaign/ChapterSceneRegistry.gd")
const Factory = preload("res://scripts/campaign/RegionalEnemyFactory.gd")
const Catalog = preload("res://scripts/systems/ChapterCatalog.gd")
const Store = preload("res://scripts/systems/CampaignProgressStore.gd")
const Progress = preload("res://scripts/systems/CampaignProgress.gd")
const Support = preload("TestSupport.gd")
const EXPECTED := {
	"root_pursuer": 7, "spore_spitter": 11, "slag_charger": 9, "spark_gunner": 12,
	"flanking_crab": 12, "salt_needle": 14, "splitting_mote": 14, "capsule_planter": 18,
	"echo_sentinel": 15, "circling_shade": 13, "rift_elite": 24, "space_cutter": 18,
}
var errors := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error("TEST FAIL: JourneyOverdriveTest " + message)

func _kill(scene: Node, actor: Node, value: int, label: String) -> void:
	scene.director.enemy_parent.add_child(actor)
	actor.set_physics_process(false)
	check(scene.director._register_enemy(actor), label + " entered encounter")
	scene.overdrive_charge = 0.0
	actor.take_damage(1, &"laser")
	check(scene.overdrive_charge == 0.0, label + " nonlethal damage")
	actor.take_damage(1e9, &"burn")
	check(scene.overdrive_charge == value, "%s expected %d got %s" % [label, value, scene.overdrive_charge])
	actor.died.emit(actor, actor.coin_value, &"burn")
	check(scene.overdrive_charge == value, label + " duplicate death")
	check(scene.ui.hud.overdrive_bar.value == value, label + " live HUD")
	check(scene.ui.hud.charge_gain.visible and scene.ui.hud.charge_gain.text == "+%d" % value, label + " individual gain")

func _run() -> void:
	var guide := preload("res://scripts/ui/CampaignStartScreen.gd").new()
	root.add_child(guide)
	for number in range(1, 7):
		guide.select_chapter(number)
		var roles: Array = Catalog.get_chapter(number).enemy_roles
		for i in 2:
			check(guide._regional_labels[i].text.contains("+%d" % EXPECTED[roles[i]]), "archive matches real kill reward")
			check(guide._regional_icons[i].texture != null, "archive renders actual enemy")
	guide.free()
	for number in range(1, 7):
		var path := "user://journey_boost_%d_%d.json" % [OS.get_process_id(), number]
		var progress = Progress.new()
		for previous in range(1, number):
			check(progress.record_boss_defeat(previous), "fixture progress")
		check(Store.new(path).save_progress(progress), "fixture save")
		var chapter = Registry.instantiate_chapter(number)
		chapter.campaign_store_path = path
		chapter.run_seed = 521
		chapter.audio_enabled = false
		root.add_child(chapter)
		var director: Node = chapter.director
		chapter.player.advance_entrance(2.0)
		chapter.ui.proceed_button.pressed.emit()
		check(director.state == director.State.COMBAT, "chapter entered")
		for role in Catalog.get_chapter(number).enemy_roles:
			var mob := Factory.create_actor(number, role, number, chapter.projectiles, chapter.player)
			_kill(chapter, mob, EXPECTED[role], role)
			chapter._process(0.5)
			check(is_equal_approx(chapter.overdrive_charge, EXPECTED[role] - 3.5), role + " unchanged mob decay")
		if number == 1:
			for pair in [[Factory.BaseEnemy.EnemyKind.BRUISER, 24], [Factory.BaseEnemy.EnemyKind.LOBBER, 18]]:
				var mob := Factory.BaseEnemy.new()
				mob.setup(pair[0], 1, chapter.projectiles, chapter.player)
				_kill(chapter, mob, pair[1], "reinforcement")
			var fragment := Factory.MoteEnemy.new()
			fragment.is_fragment = true
			fragment.setup(0, 1, chapter.projectiles, chapter.player)
			_kill(chapter, fragment, 3, "fragment")
		# Isolate the Boss with the same director, player, HUD and signal chain.
		director.state = director.State.BOSS_READY
		check(director.begin_boss(), "spawn chapter %d Boss" % number)
		var boss: Node = director.get_active_boss()
		chapter.overdrive_charge = 0.0
		boss.take_damage(1e6)
		check(chapter.overdrive_charge == 0.0, "invulnerable entrance")
		for frame in 90:
			boss._physics_process(1.0 / 60)
		check(boss.entrance_resolved, "real entrance clock")
		boss.take_damage(5, &"burn")
		check(is_equal_approx(chapter.overdrive_charge, 0.25), "fractional Boss burn")
		check(chapter.ui.hud.charge_gain.text == "首领 +0.25", "fractional damage receipt")
		boss.take_damage(15, &"laser")
		check(chapter.overdrive_charge == 1, "20 actual damage per charge")
		check(chapter.ui.hud.charge_gain.text == "首领 +1", "group rapid hits")
		chapter.ui.hud.advance_charge_gain(1.0)
		check(not chapter.ui.hud.charge_gain.visible, "expire receipt")
		for _shot in 13:
			boss.take_damage(10, &"bullet")
			chapter._process(1.0 / 13.0)
		check(is_equal_approx(chapter.overdrive_charge, 7.5), "base DPS still accumulates during continuous fire")
		chapter._process(1.5 - 1.0 / 13.0)
		check(is_equal_approx(chapter.overdrive_charge, 7.5), "hold until 1.5 seconds after last hit")
		chapter._process(0.5)
		check(is_equal_approx(chapter.overdrive_charge, 4.0), "normal decay after disengagement")
		boss.take_damage(1920)
		check(not chapter.ui.hud.charge_gain.visible, "threshold bar clear")
		check(chapter.overdrive_charge == 100 and chapter.overdrive_active and chapter.player.is_damage_immune(), "threshold")
		chapter._process(0.5)
		boss.take_damage(500)
		check(chapter.overdrive_charge == 83, "no refill during boost")
		chapter._process(3.0)
		boss.health.current_health = 30
		boss.take_damage(1e9)
		check(is_equal_approx(chapter.overdrive_charge, 1.5), "lethal damage capped to HP, no extra kill charge")
		check(not chapter.overdrive_active, "overkill cannot trigger a second boost")
		paused = false
		Support.stop_audio(chapter.audio)
		chapter.free()
		await process_frame
		for suffix in ["", ".bak", ".tmp", ".journey", ".journey.bak", ".journey.tmp"]:
			if FileAccess.file_exists(path + suffix):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	if errors == 0:
		print("TEST PASS: JourneyOverdriveTest %d" % checks)
	quit(0 if errors == 0 else 1)
