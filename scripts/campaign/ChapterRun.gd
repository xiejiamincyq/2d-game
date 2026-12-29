extends Node2D
## Shared chapter coordinator. No wave snapshots or fake permanent clears.

const Definitions = preload("res://scripts/campaign/ChapterRunDefinitions.gd")
const Registry = preload("res://scripts/campaign/ChapterSceneRegistry.gd")
const Catalog = preload("res://scripts/systems/ChapterCatalog.gd")
const Player = preload("res://scripts/actors/Player.gd")
const Growth = preload("res://scripts/systems/UpgradeSystem.gd")
const Director = preload("res://scripts/systems/ChapterEncounterDirector.gd")
const Interface = preload("res://scripts/ui/NurseryChapterUI.gd")
const Audio = preload("res://scripts/systems/AudioManager.gd")
const Progress = preload("res://scripts/systems/CampaignProgress.gd")
const Store = preload("res://scripts/systems/CampaignProgressStore.gd")
const Session = preload("res://scripts/systems/CampaignSession.gd")
const LoopRules = preload("res://scripts/systems/CampaignLoopRules.gd")
const Feedback = preload("res://scripts/systems/CombatFeedback.gd")
const Vfx = preload("res://scripts/effects/CombatVfx.gd")
const Effects = preload("res://scripts/effects/CameraEffects.gd")
const BOSS_EXIT_TIMEOUT_MS := 1000
const Charge = preload("res://scripts/systems/JourneyOverdrive.gd")
const OVERDRIVE_DRAIN := 34.0
const IDLE_DRAIN := 7.0
const BOSS_HIT_GRACE := 1.5
const Framing = preload("res://scripts/systems/BossCameraFraming.gd")
const Outline = preload("res://scripts/effects/PlayerOcclusionOutline.gd")
const NativeDeathMotion = preload("res://scripts/components/NativeScrapperMotion.gd")
const Coin = preload("res://scripts/pickups/CoinPickup.gd")
const Heart = preload("res://scripts/pickups/HeartPickup.gd")
const Shield = preload("res://scripts/pickups/ShieldPickup.gd")
var campaign_store_path := Store.DEFAULT_PATH
var journey_store_path := ""
var run_loop := 0
var audio_enabled := true
var bgm_volume := 0.65
var bgm_muted := false
var run_seed: int = -9223372036854775807
var progress := Progress.new()
var session: RefCounted
var ui: GameUI
var audio: AudioManager
var map: Node2D
var player: CharacterBody2D
var growth: Node
var director: Node
var projectiles: Node2D
var pickups: Node2D
var feedback: CombatFeedback
var framing: Node
var clear_saved := false
var _clear_received := false
var _receipt_saved := false
var _pending_choice := ""
var _resuming_reward := false
var _pending_exit: Dictionary = {}
var _waiting_for_boss_exit := false
var manually_paused := false
var _last_upgrade := ""
var _starting_from_choice := false
var leaving := false
var kills := 0
var elapsed := 0.0
var overdrive_charge := 0.0
var _boss_charge_hold := 0.0
var overdrive_active := false
var combo := 0
var combo_remaining := 0.0
var definition: Dictionary

func _chapter_number() -> int: return 1
func _bind_region() -> bool: return true

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	Engine.time_scale = 1
	definition = Definitions.get_definition(_chapter_number())
	ui = Interface.new()
	ui.risk_name = definition.get("risk_name", "路线")
	add_child(ui)
	audio = Audio.new()
	audio.silent_mode = not audio_enabled or DisplayServer.get_name() == "headless"
	add_child(audio)
	audio.set_bgm_volume(bgm_volume)
	audio.set_bgm_muted(bgm_muted)
	ui.set_bgm_state(bgm_volume, bgm_muted)
	ui.bgm_volume_changed.connect(audio.set_bgm_volume)
	ui.bgm_mute_changed.connect(audio.set_bgm_muted)
	ui.proceed_requested.connect(_proceed)
	ui.route_requested.connect(_choose_route)
	ui.calibration_requested.connect(func(family: String) -> void: _choose_route(&"workshop", family))
	ui.pause_requested.connect(_toggle_pause)
	ui.resume_requested.connect(_toggle_pause)
	ui.return_requested.connect(func() -> void: _leave(false))
	ui.replay_requested.connect(func() -> void: _leave(true))
	ui.retry_save_requested.connect(_retry_clear_save)
	ui.retry_reward_requested.connect(_retry_reward)
	ui.discard_and_quit_requested.connect(_discard_and_quit)
	ui.carry_choice_requested.connect(_claim_carry)
	ui.next_chapter_requested.connect(func() -> void:
		if clear_saved and _chapter_number() < 6:
			_leave(true, false, _chapter_number() + 1)
	)
	ui.settlement_offer_selected.connect(_claim_offer)
	ui.settlement_close_requested.connect(_finish_reward)
	if DisplayServer.get_name() == "headless" and campaign_store_path == Store.DEFAULT_PATH:
		campaign_store_path = "user://five_minute_overdrive_campaign_test_v1.json"
	session = Session.new(campaign_store_path, journey_store_path)
	if not session.load():
		ui.present("章节无法启动", session.failure_message, &"error")
		return
	progress = session.progress
	var allowed_loop: int = session.loop_for_chapter(_chapter_number())
	if definition.is_empty() or allowed_loop == 0 or (run_loop > 0 and run_loop != allowed_loop):
		ui.present("章节无法启动", "该章节尚未解锁或内容未完成。请先击败前一关首领，再返回帐篷选择。", &"error")
		return
	run_loop = allowed_loop
	if session.has_pending_clear():
		_clear_received = true
		_receipt_saved = true
		_resuming_reward = true
		ui.hud.hide()
		_present_carry()
		return
	if run_seed == -9223372036854775807:
		run_seed = randi()
	_build_world()

func _build_world() -> void:
	map = definition.map.instantiate()
	map.map_seed = run_seed
	map.process_mode = PROCESS_MODE_PAUSABLE
	add_child(map)
	var enemies := _layer("Enemies", true)
	projectiles = _layer("Projectiles")
	projectiles.z_index = Outline.OUTLINE_Z_INDEX + 1
	pickups = _layer("Pickups")
	var portals := _layer("Portals")
	player = Player.new()
	player.world_bounds = map.layout.world_bounds
	player.projectile_parent = projectiles
	map.add_child(player)
	map.layout.occlusion_target = player
	var camera := Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8
	camera.limit_left = int(map.layout.world_bounds.position.x)
	camera.limit_top = int(map.layout.world_bounds.position.y)
	camera.limit_right = int(map.layout.world_bounds.end.x)
	camera.limit_bottom = int(map.layout.world_bounds.end.y)
	player.add_child(camera)
	camera.make_current()
	var outline := Outline.new()
	player.add_child(outline)
	outline.setup(player, enemies, map.layout)
	var vfx := Vfx.new()
	map.add_child(vfx)
	var effects := Effects.new()
	player.add_child(effects)
	effects.setup(camera)
	framing = Framing.new()
	player.add_child(framing)
	framing.setup(camera, player, ui, map.layout.world_bounds)
	feedback = Feedback.new()
	add_child(feedback)
	feedback.setup(vfx, effects, audio, func() -> bool: return overdrive_active)
	player.fired.connect(func(projectile: Node) -> void:
		projectile.world_bounds = map.layout.world_bounds
		projectiles.add_child(projectile)
		if projectile.has_signal("exploded"):
			projectile.exploded.connect(func(position: Vector2, _radius: float) -> void:
				audio.play("explosion")
				vfx.request_effect(&"blast", position, Vector2.UP, 1.4)
			)
		audio.play_shot()
	)
	player.impact_received.connect(audio.play_player_impact)
	player.health_changed.connect(ui.set_health)
	player.shield_changed.connect(ui.set_shield)
	player.laser_active_changed.connect(audio.set_laser_active)
	player.entrance_finished.connect(func() -> void:
		if not leaving and director.state == Director.State.INTRO:
			ui.proceed_button.disabled = false
			if ui.proceed_button.is_visible_in_tree() and not ui.details_button.has_focus():
				ui.proceed_button.grab_focus()
			get_tree().paused = true
	)
	growth = Growth.new()
	add_child(growth)
	growth.progression_state_changed.connect(ui.set_progression_state)
	growth.settlement_changed.connect(func(state: Dictionary) -> void:
		if not state.closed and ui.settlement_screen.is_visible_in_tree():
			_present_reward(state)
	)
	growth.upgrade_applied.connect(func(label: String) -> void:
		# A shop receipt belongs on the decision screen. Never carry a delayed
		# notification into the player's line of sight at the next entrance.
		_last_upgrade = label
		audio.play("upgrade")
	)
	if not growth.setup_chapter_with_carry(player, _chapter_number(), session.journey.get_build(), run_seed):
		_modal("章节无法启动", "章节成长上下文无法初始化。未开始战斗、未保存进度；请返回帐篷。", &"error")
		return
	director = definition.director.new()
	# Shared combat's deferred drop callback targets its chapter owner.
	director.process_mode = PROCESS_MODE_PAUSABLE
	add_child(director)
	director.encounter_prepared.connect(_on_prepared)
	director.encounter_status.connect(func(encounter: Dictionary, remaining: int) -> void:
		var label: String = definition.boss_name if director.state == Director.State.BOSS else encounter.name
		ui.wave_label.text = "%s · %s  剩余 %d" % [_location_label(), label, remaining]
	)
	director.reward_ready.connect(_on_reward)
	director.reward_preparation_failed.connect(_on_reward_preparation_failed)
	director.route_ready.connect(func() -> void:
		_modal("岔路 / 选择路线", definition.route, &"route")
		var hp: float = player.health.current_health
		var maximum: float = player.health.max_health
		var vitals := "生命 %d / %d    ·    金币 %d" % [ceili(hp), ceili(maximum), growth.coins]
		ui.offer_routes(vitals, ceili(minf(maximum - hp, Director.SUPPLY_HEAL)), growth.route_preview())
	)
	director.chapter_boss_ready.connect(func(label: String) -> void:
		if not _starting_from_choice:
			_modal("首领区域", label + "\n" + definition.boss_hint, &"boss")
	)
	director.chapter_cleared.connect(save_clear)
	director.run_failed.connect(func(reason: String) -> void:
		var summary := reason
		if player.health.current_health <= 0 and not player.get_last_hit_summary().is_empty():
			summary = player.get_last_hit_summary()
		_modal("探索失败", summary + "\n离开时保存金币，已继承能力与解锁保留。本关的临时构筑会重置。", &"failed")
		audio.play("defeat")
	)
	director.boss_spawned.connect(func(boss: Node, label: String, maximum: float) -> void:
		framing.track_boss(boss)
		ui.show_boss_health(boss, label, maximum)
		ui.wave_label.text = "%s · %s" % [_location_label(), definition.boss_name]
	)
	director.boss_health_changed.connect(ui.set_boss_health)
	director.boss_defeated.connect(func(_boss: Node) -> void: ui.hide_boss_health())
	director.boss_cue.connect(audio.play_boss_cue)
	director.damage_resolved.connect(feedback.on_damage_resolved)
	director.damage_resolved.connect(_on_damage_charge.unbind(3))
	director.enemy_killed.connect(_on_kill)
	director.collection_window_changed.connect(ui.set_collection_window)
	if not director.configure_loop(run_loop) or not _bind_region() or not director.start_run(run_seed, player, enemies, projectiles, portals, growth, map.layout):
		_modal("章节无法启动", "区域资源或战斗流程无法初始化。未开始战斗、未保存进度；请返回帐篷。", &"error")
		return
	player.set_enemy_provider(director.get_attack_targets)
	player.primary_target_provider = director.get_primary_targets
	ui.set_health(player.health.current_health, player.health.max_health)
	ui.set_shield(player.shield, player.max_shield)
	ui.proceed_button.disabled = true
	get_tree().paused = false
	player.begin_spawn_input_guard()
	player.begin_entrance()
	audio.play_bgm()

func _layer(label: String, sorted := false) -> Node2D:
	var layer := Node2D.new()
	layer.name = label
	layer.y_sort_enabled = sorted
	map.add_child(layer)
	return layer

func _modal(title: String, description: String, stage: StringName) -> void:
	if leaving:
		return
	if feedback != null:
		feedback.reset_all()
	if framing != null:
		framing.set_combat_state(false, true)
	get_tree().paused = true
	if director != null and director.state == Director.State.CLEARED:
		NativeDeathMotion.settle_cleared_death_tails(self)
	audio.set_laser_active(false)
	var has_progress: bool = stage == &"intro" and director != null and director.encounter_index > 0
	if director != null and stage in [&"intro", &"route", &"pause", &"boss", &"failed"]:
		var step: int = director.encounter_index
		if stage == &"route":
			step = 2
		elif stage == &"boss" or director.state == Director.State.BOSS:
			step = 4
		ui.trail.configure(_chapter_number(), director.encounters, definition.boss_name, definition.risk_name, step, director.route)
	ui.present(title, description, stage, has_progress)
	if stage == &"failed":
		ui.present_stats(kills, elapsed)

func _on_prepared(encounter: Dictionary) -> void:
	ui.wave_label.text = "%s · %s" % [_location_label(), encounter.name]
	if _starting_from_choice:
		return
	var brief := "%s   /   %s\n%s" % [definition.name, encounter.name, definition.field_tip]
	var detail := "地图种子 %d   ·   本轮敌方生命 ×%.2f\n%s" % [run_seed, LoopRules.health_scale(run_loop), definition.intro]
	if run_loop > 1:
		detail += "\n本轮会出现异区敌人，留意分批增援。"
	_modal(_location_label() + "   /   行动要点", brief, &"intro")
	ui.offer_region_details(detail)

func _location_label() -> String:
	return "第%d轮 · 第%d关"%[run_loop,_chapter_number()]

func _proceed() -> void:
	if leaving or player == null or player.is_entrance_active() or manually_paused:
		return
	var started: bool = director.begin_encounter() if director.state == Director.State.INTRO else director.begin_boss()
	if started:
		_resume_combat()

func _resume_combat() -> void:
	ui.hide_flow()
	get_tree().paused = false
	player.begin_spawn_input_guard()
	# Player clears transient modifiers on pause; restore the frozen chapter state.
	player.set_overdrive_active(overdrive_active)
	framing.set_combat_state(true, false)

func _on_reward_preparation_failed(finale: bool, can_retry: bool) -> void:
	if can_retry:
		var title := "首领前整备暂未就绪" if finale else "遭遇整备暂未就绪"
		_modal(title, "本场战斗已结束。重试只会重新打开整备，不会重复发放奖励。\n返回帐篷会保留金币和已继承的能力，结束本次探索。", &"reward_error")
	else:
		_modal("整备进度不一致", "为避免重复领取，已停止准备新奖励。已有整备记录未被覆盖。\n返回帐篷会保留金币和已继承的能力，结束本次探索。", &"reward_conflict")

func _retry_reward() -> void:
	if not leaving and _pending_exit.is_empty() and ui.retry_reward_button.is_visible_in_tree():
		director.retry_reward_preparation()

func _on_reward(state: Dictionary) -> void:
	_modal("遭遇胜利", "整备后继续探索。", &"reward")
	ui.flow_root.hide()
	_last_upgrade = ""
	_present_reward(state, true)

func _present_reward(state: Dictionary, opening := false) -> void:
	var preview := ""
	if state.stage_kind == "boss_prep":
		preview = definition.boss_name + "   /   " + definition.boss_hint
	elif int(state.wave) == 1:
		preview = "下一场   /   " + String(director.encounters[1].name)
		if director.has_method("get_second_encounter_hint"):
			var hint: String = director.get_second_encounter_hint()
			if not hint.is_empty():
				preview += "   ·   " + hint
	elif int(state.wave) == 2:
		preview = "接下来可领取补给、校准流派，或进入%s多战一场。" % definition.risk_name
	ui.set_encounter_reward(state, director.get_encounter().name, preview, _last_upgrade, opening)

func _claim_offer(offer: Dictionary) -> void:
	if leaving or manually_paused or director.state != Director.State.REWARD:
		return
	if growth.get_settlement_state().reward_claimed:
		director.purchase_reward(offer)
	else:
		director.claim_reward(offer)

func _finish_reward() -> void:
	if not leaving and not _starting_from_choice and director.state == Director.State.REWARD:
		_advance_from_choice(director.finish_reward)

func _choose_route(route: StringName, family := "") -> void:
	if not leaving and not _starting_from_choice and director.state == Director.State.ROUTE:
		_advance_from_choice(director.choose_route.bind(route, family))

func _advance_from_choice(commit: Callable) -> void:
	# The player has read the briefing and explicitly pressed "enter" on the
	# previous screen. Preserve Director's independent preparation and gates.
	_starting_from_choice = not player.is_entrance_active()
	var accepted: bool = commit.call()
	var launch := accepted and _starting_from_choice
	_starting_from_choice = false
	if launch and director.state in [Director.State.INTRO, Director.State.BOSS_READY]:
		_proceed()

func _toggle_pause() -> void:
	if leaving or not _pending_exit.is_empty() or director == null or director.state not in [Director.State.COMBAT, Director.State.COLLECT, Director.State.BOSS]:
		return
	manually_paused = not manually_paused
	if manually_paused:
		_modal("暂停探索", "WASD 移动，自动攻击最近的敌人。右键向移动方向冲刺，脚下白条满时可用。\n回车操作选中项，空格或 Esc 继续。回帐篷保留金币与继承，本关重置。", &"pause")
		ui.offer_run_build(
			session.journey.get_build().inherited_counts, growth.upgrade_counts,
			growth.family_levels, growth.acquired_evolution_id, director.state == Director.State.BOSS
		)
	else:
		_resume_combat()

func save_clear(chapter: int) -> bool:
	if leaving or clear_saved or chapter != _chapter_number() or director == null or director.state != Director.State.CLEARED or director.defeated_boss_instance <= 0:
		return false
	if _receipt_saved:
		return false
	_clear_received = true
	if not session.record_defeat(run_loop, chapter, growth.coins, growth.upgrade_counts):
		_modal("首领已击败 · 保存失败", session.failure_message + " 可重试保存通关；本次奖励尚未提交。", &"save_error")
		return false
	_receipt_saved = true
	_present_carry()
	return true

func _present_carry() -> void:
	if session.has_pending_clear():
		var choices: Array[Dictionary] = session.journey.get_pending_choices()
		if choices.is_empty():
			_claim_carry("")
			return
		_modal("选择通关继承", "本次通关奖励已登记，可关闭游戏后继续领取。", &"cleared")
		var build: Dictionary = session.journey.get_build()
		ui.present_chapter_clear(_chapter_number(), choices, build.coins, false, build.inherited_counts)
		if _resuming_reward:
			ui.flow_title.text = "继续领取%s通关奖励" % _location_label()
		else:
			ui.present_stats(kills, elapsed)
		return
	_show_saved_clear()

func _claim_carry(card_id: String) -> void:
	if leaving or not _clear_received or not _receipt_saved or clear_saved or not session.has_pending_clear():
		return
	_pending_choice = card_id
	var chosen_label := ""
	for card: Dictionary in session.journey.get_pending_choices():
		if card.id == card_id:
			chosen_label = String(card.label).trim_suffix(" · 继承一级")
			break
	if not session.claim_pending(card_id):
		_modal("通关奖励 · 保存失败", session.failure_message + " 已登记奖励保留，可重试或回帐篷后继续领取。", &"save_error")
		return
	_show_saved_clear(chosen_label, not card_id.is_empty())

func _show_saved_clear(chosen_label := "", reward_claimed := true) -> void:
	progress = session.progress
	clear_saved = true
	_modal("%s通关 · 已保存" % _location_label(), "金币与继承能力已保存。", &"cleared")
	var choices: Array[Dictionary] = []
	var build: Dictionary = session.journey.get_build()
	ui.present_chapter_clear(_chapter_number(), choices, build.coins, reward_claimed)
	if not _resuming_reward:
		ui.present_stats(kills, elapsed)
	ui.flow_title.text = "%s通关 · 已保存" % _location_label()
	if not chosen_label.is_empty():
		ui.flow_description.text = "金币 %d · %s 已继承至 %d 级。重玩本关不会重复领取。" % [
			build.coins, chosen_label, build.inherited_counts[_pending_choice],
		]
		if _chapter_number() == 6:
			ui.flow_description.text += "\n返回帐篷后继续，进入下一轮第1关。重玩仍为第%d轮第6关。" % run_loop
	audio.play("victory")

func _retry_clear_save() -> void:
	if not _pending_exit.is_empty():
		var request := _pending_exit.duplicate()
		_pending_exit.clear()
		_leave(request.replay, request.quit_app, request.destination_chapter)
		return
	if _receipt_saved:
		_claim_carry(_pending_choice)
	else:
		save_clear(_chapter_number())

func _on_damage_charge(actor: Node, _source: StringName, actual_damage: float) -> void:
	# The damage signal precedes death, including the final fraction of HP.
	if director.state == Director.State.BOSS and actor != null and actor == director.get_active_boss():
		_gain_charge(actual_damage / Charge.BOSS_HP_PER_POINT, true)

func _gain_charge(amount: float, from_boss: bool) -> void:
	if leaving or overdrive_active or not is_finite(amount) or amount <= 0.0:
		return
	# At 13 x 10 base DPS, even perfect tracking earns only 6.5/s. A short
	# hold makes sustained Boss damage visible without changing either rate.
	if from_boss:
		_boss_charge_hold = BOSS_HIT_GRACE
	overdrive_charge = minf(Charge.MAX_CHARGE, overdrive_charge + amount)
	if is_equal_approx(overdrive_charge, Charge.MAX_CHARGE):
		overdrive_charge = Charge.MAX_CHARGE
		_set_overdrive(true)
	else:
		ui.hud.note_charge_gain(amount, from_boss)
	ui.set_overdrive_charge(overdrive_charge, overdrive_active)

func _on_kill(enemy: Node, _source: StringName, _coins: int) -> void:
	kills += 1
	# A terminal modal pauses _process before its next stats refresh.
	ui.set_run_stats(kills, elapsed)
	combo += 1
	combo_remaining = 3.0
	_gain_charge(Charge.from_kill(enemy), false)
	ui.set_combo(combo)

func spawn_coins(position: Vector2, value: int) -> void:
	if leaving:
		return
	var coin := Coin.new()
	coin.value = value
	coin.target_player = player
	coin.position = position
	pickups.add_child(coin)
	coin.collected.connect(func(amount: int) -> void: growth.add_coins(amount); audio.play("coin"))

func spawn_heart(position: Vector2, value: float = 20.0) -> void:
	if leaving:
		return
	var heart := Heart.new()
	heart.position = position
	heart.value = value
	pickups.add_child(heart)
	heart.collected.connect(func(amount: float) -> void: player.heal(amount); audio.play("heart"))

func spawn_shield(position: Vector2, value: float = 9.0) -> void:
	if leaving:
		return
	var shield := Shield.new()
	shield.position = position
	shield.value = value
	pickups.add_child(shield)
	shield.collected.connect(func(amount: float) -> void: player.add_shield(amount); audio.play("pickup"))

func _process(delta: float) -> void:
	if not leaving and director != null and not get_tree().paused and director.state in [Director.State.COMBAT, Director.State.COLLECT, Director.State.BOSS]:
		elapsed += delta
		ui.set_run_stats(kills, elapsed)
		ui.hud.advance_charge_gain(delta)
		ui.hud.update_threats(delta, director.active_enemies, projectiles, player)
		# A final kill can trigger a full charge. The compulsory collection
		# window lasts longer than a full boost, so preserve it for combat.
		if director.state != Director.State.COLLECT:
			var decay_time := maxf(0.0, delta - _boss_charge_hold)
			_boss_charge_hold = maxf(0.0, _boss_charge_hold - delta)
			var consumed := OVERDRIVE_DRAIN * delta if overdrive_active else IDLE_DRAIN * decay_time
			overdrive_charge = maxf(0, overdrive_charge - consumed)
			if overdrive_active:
				if overdrive_charge == 0:
					_set_overdrive(false)
				else:
					ui.set_overdrive(true, overdrive_charge / OVERDRIVE_DRAIN)
			ui.set_overdrive_charge(overdrive_charge, overdrive_active)
		combo_remaining = maxf(0, combo_remaining - delta)
		if combo_remaining == 0 and combo > 0:
			combo = 0
			ui.clear_combo()

func _set_overdrive(active: bool) -> void:
	overdrive_active = active
	_boss_charge_hold = 0.0
	player.set_overdrive_active(active)
	ui.set_overdrive(active, overdrive_charge / OVERDRIVE_DRAIN)
	if active:
		audio.play("upgrade")

func _boss_clear_in_progress() -> bool:
	if _clear_received or not is_instance_valid(director) or director.state != Director.State.BOSS:
		return false
	# A close can reenter from health_changed before the credit, or from
	# boss_defeated just after the actor has been removed from the director.
	var boss: Node = director.get_active_boss()
	return director.boss_defeat_pending or director.boss_defeated_for_wave or (boss != null and boss.health.current_health <= 0.0)

func _leave(replay: bool, quit_app := false, destination_chapter := 0) -> void:
	if leaving or _waiting_for_boss_exit:
		return
	if _boss_clear_in_progress():
		# Only the director's normal tree exit can authorize a clear. Do not set
		# leaving or write a coin-only checkpoint while that signal is pending.
		_waiting_for_boss_exit = true
		var deadline := Time.get_ticks_msec() + BOSS_EXIT_TIMEOUT_MS
		while _boss_clear_in_progress() and Time.get_ticks_msec() < deadline:
			await get_tree().process_frame
		_waiting_for_boss_exit = false
		if _boss_clear_in_progress():
			_exit_save_failed(replay, quit_app, destination_chapter, "等待首领通关确认超时，奖励尚未登记。请重试保存。")
			return
	# An accepted death is not just a balance checkpoint. Retry its receipt before
	# abandoning the scene after a transient save failure; never lose the reward.
	if _clear_received and not _receipt_saved:
		save_clear(_chapter_number())
		if not _receipt_saved:
			_exit_save_failed(replay, quit_app, destination_chapter)
			return
	if not quit_app and replay and session != null and session.has_pending_clear():
		return
	if growth != null and session != null and not session.checkpoint_coins(growth.coins):
		_exit_save_failed(replay, quit_app, destination_chapter)
		return
	_finish_leave(replay, quit_app, destination_chapter)

func _exit_save_failed(replay: bool, quit_app: bool, destination_chapter: int, notice := "") -> void:
	_pending_exit = {"replay": replay, "quit_app": quit_app, "destination_chapter": destination_chapter}
	_modal("旅程保存失败", notice if not notice.is_empty() else session.failure_message, &"save_error")
	ui.offer_exit_retry(quit_app, _clear_received and not _receipt_saved)

func _discard_and_quit() -> void:
	if not leaving and not _pending_exit.is_empty():
		_finish_leave(false, true, 0)

func _finish_leave(replay: bool, quit_app: bool, destination_chapter: int) -> void:
	_pending_exit.clear()
	leaving = true
	get_tree().paused = true
	if feedback != null:
		feedback.reset_all()
	audio.begin_shutdown()
	var deadline := Time.get_ticks_msec() + 2000
	while not audio.is_shutdown_complete():
		if Time.get_ticks_msec() >= deadline:
			push_error("Chapter audio shutdown timed out")
			get_tree().quit(1)
			return
		await get_tree().process_frame
	if quit_app:
		_finish_close(0)
		return
	var selected_chapter: int = _chapter_number() if destination_chapter == 0 else destination_chapter
	var destination: Node = Registry.instantiate_chapter(selected_chapter) if replay else load("res://scenes/Main.tscn").instantiate()
	if destination == null:
		push_error("Chapter destination unavailable")
		get_tree().quit(1)
		return
	if replay:
		destination.run_loop = run_loop
		# A fresh run must not silently reuse the prior seed, even on RNG collision.
		destination.run_seed = randi()
		if destination.run_seed == run_seed: destination.run_seed = run_seed + 1 if run_seed < 9223372036854775807 else 0
	destination.campaign_store_path = campaign_store_path
	destination.journey_store_path = journey_store_path
	destination.audio_enabled = audio_enabled
	# Chapter replays keep audio preferences; Main reload also receives them.
	if replay:
		destination.bgm_volume = audio.bgm_volume_linear
		destination.bgm_muted = audio.bgm_muted
	else:
		destination.initial_bgm_volume = audio.bgm_volume_linear
		destination.initial_bgm_muted = audio.bgm_muted
	get_tree().paused = false
	get_parent().add_child(destination)
	if destination.get_parent() == get_tree().root:
		get_tree().current_scene = destination
	queue_free()

func _finish_close(exit_code: int) -> void:
	get_tree().quit(exit_code)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_leave(false, true)

func _exit_tree() -> void:
	if framing != null and is_instance_valid(framing):
		framing.reset_framing()
	if feedback != null and is_instance_valid(feedback):
		feedback.reset_all()
