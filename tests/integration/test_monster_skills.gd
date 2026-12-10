extends TestCase
## 1지역 몬스터 분석 스킬 8종(기획서 §8.5, §10.3): 늑대의 울음, 혀 당기기, 거미줄 덫, 멧돼지 돌진, 음파 탐지,
## 포자낭 심기, 이끼 재생, 사마귀 낫. 몬스터마다 기능이 다르고, 분석도 100%나 스킬 핵으로 해금되며 슬롯에 들어간다.

const DUMMY := preload("res://src/enemies/training_dummy.tscn")
const CHARGER := preload("res://src/enemies/rock_charger.tscn")
const GAME := preload("res://src/main/game.tscn")

const NEW_SKILLS := {
	&"wolf_howl": &"wolf_alpha", &"tongue_pull": &"bog_toad", &"web_snare": &"cave_spider",
	&"boar_rush": &"thorn_boar", &"echo_sonar": &"cave_bat", &"spore_mine": &"bloat_pod",
	&"moss_regen": &"mossback_calf", &"mantis_scythe": &"bark_mantis",
}

var world: TestWorld
var hits: Array[HitResult] = []


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_monster_skills.cfg")
	world = TestWorld.create(runner)
	hits.clear()
	GameEvents.hit_confirmed.connect(_on_hit)


func after_each() -> void:
	GameEvents.hit_confirmed.disconnect(_on_hit)
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	for n in runner.get_tree().root.find_children("SkillZone_*", "", true, false):
		n.queue_free()
	await wait_frames(2)
	TimeFx.reset()
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_monster_skills.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func _on_hit(result: HitResult) -> void:
	hits.append(result)


## 스킬을 해금해 슬롯 2(인덱스 1)에 넣고 공명을 채운다.
func _ready_skill(p: Player, id: StringName) -> void:
	GameState.unlock_skill(id)
	GameState.assign_skill(id, 1)
	p.stats.add_resonance(100.0)
	p.skills.reset_cooldowns()


func _hits_on(target: Node) -> int:
	var n := 0
	for h in hits:
		if h.target == target:
			n += 1
	return n


func test_new_skills_come_from_first_region_and_differ() -> void:
	assert_eq(GameDB.SKILLS.size(), 17, "기존 4종 + 패리 + 치유 스킬 + 1지역 새 8종 + 2지역 세디아 3종")
	var kinds := {}
	for s: SkillData in GameDB.SKILLS:
		assert_false(kinds.has(s.kind), "%s: 스킬마다 기능(종류)이 다르다" % s.id)
		kinds[s.kind] = true
		assert_ne(s.short_name, "", "%s: HUD 칸 이름" % s.id)
		assert_ne(s.role_label(), "")
	for sid: StringName in NEW_SKILLS:
		var s := GameDB.skill(sid)
		assert_not_null(s, "스킬 %s" % sid)
		if s == null:
			continue
		assert_eq(s.source_enemy, NEW_SKILLS[sid])
		var e := GameDB.enemy(NEW_SKILLS[sid])
		assert_eq(e.analysis_skill, sid, "%s를 분석하면 %s를 배운다" % [e.id, sid])
		assert_true(e.threat_tier < EnemyData.ThreatTier.BOSS and e.in_catalog, "1지역 몬스터")
		assert_gt(s.resonance_cost, 0.0, "공명을 쓴다")
		assert_gt(s.cooldown, 0.0)


func test_analysis_and_core_unlock_new_skills_into_slots() -> void:
	GameState.bestiary.complete(GameDB.enemy(&"bog_toad"))
	assert_true(GameState.is_skill_unlocked(&"tongue_pull"), "분석도 100%로 해금")
	assert_eq(GameState.skill_slots[2], &"tongue_pull", "빈 슬롯에 들어간다(1·2는 서리 파동·패리)")
	var bestiary := GameState.bestiary
	bestiary.rng.seed = 1
	var unlocked := false
	for i in 400:
		if bestiary.roll_core_drop(GameDB.enemy(&"cave_bat"), 0.0):
			unlocked = true
			break
	assert_true(unlocked and GameState.is_skill_unlocked(&"echo_sonar"), "스킬 핵으로도 해금")
	GameState.complete_all_analysis()
	assert_eq(GameState.unlocked_skills.size(), GameDB.SKILLS.size(), "분석으로 모든 스킬(1지역 12종 + 세디아 3종, 패리는 처음부터)")
	assert_eq(GameState.skill_slots.size(), GameState.SKILL_SLOT_COUNT, "슬롯은 그대로 4개")


func test_hud_and_skill_window_show_new_skill() -> void:
	var game: Game = GAME.instantiate()
	game.mode = Game.Mode.TRAINING
	runner.add_child(game)
	await wait_physics_frames(4)
	GameState.unlock_skill(&"web_snare")
	await wait_frames(3)
	var slot: SkillSlot = game.hud._skill_slots[2]
	assert_false(slot.empty, "HUD 스킬 칸에 들어간다")
	assert_eq(slot.title, "거미줄")
	assert_eq(slot.sub_text, "공명 25")
	game.menus.open_status(StatusWindow.TAB_SKILLS)
	await wait_frames(2)
	var texts: Array[String] = []
	for l in game.menus.status_window._skills_box.find_children("*", "Label", true, false):
		texts.append((l as Label).text)
	var listed := false
	for t in texts:
		if t.contains("거미줄 덫") and t.contains("제어"):
			listed = true
	assert_true(listed, "스킬 창에 이름과 역할이 나온다")
	game.menus.close_all()
	runner.get_tree().paused = false
	game.queue_free()
	await wait_frames(2)


func test_wolf_howl_staggers_enemies_around() -> void:
	var p := world.spawn_player(Vector3.ZERO)
	var near := world.spawn_species(&"ash_wolf", Vector3(0, 0, -4), 0.0)
	var behind := world.spawn_species(&"ash_wolf", Vector3(3, 0, 5), 0.0)
	var far := world.spawn_species(&"ash_wolf", Vector3(0, 0, -20), 0.0)
	await wait_physics_frames(3)
	_ready_skill(p, &"wolf_howl")
	assert_true(p.skills.cast_slot(1))
	await wait_physics_frames(2)
	assert_eq(near.state, Enemy.State.STAGGER, "가까운 적은 겁에 질려 굳는다")
	assert_eq(behind.state, Enemy.State.STAGGER, "뒤쪽 적도 굳는다(주변 전체)")
	assert_ne(far.state, Enemy.State.STAGGER, "멀리 있는 적은 닿지 않는다")
	assert_near(p.stats.resonance, 70.0, 0.5, "공명 30")


func test_tongue_pull_drags_light_enemy_and_pulls_player_to_heavy() -> void:
	var p := world.spawn_player(Vector3.ZERO)
	var wolf := world.spawn_species(&"ash_wolf", Vector3(0, 0, -12), 0.0)
	await wait_physics_frames(3)
	_ready_skill(p, &"tongue_pull")
	TestWorld.aim_at(p, Vector3(6, 1, 0))
	var reasons: Array[String] = []
	p.skills.cast_failed.connect(func(_s: int, r: String) -> void: reasons.append(r))
	assert_false(p.skills.cast_slot(1), "조준한 적이 없으면 쓰지 않는다")
	assert_near(p.stats.resonance, 100.0, 0.01, "공명을 쓰지 않는다")
	assert_eq(reasons.size(), 1)
	TestWorld.aim_at(p, wolf.global_position + Vector3.UP * 0.6)
	assert_true(p.skills.cast_slot(1))
	await wait_seconds(0.5)
	assert_lt(wolf.global_position.distance_to(p.global_position), 4.0, "가벼운 적은 눈앞으로 끌려온다")
	assert_true(wolf.state == Enemy.State.STAGGER, "끌려온 적은 굳는다")
	wolf.queue_free()
	# 무거운 적(바위등 돌격수)은 끌려오지 않고 내가 끌려간다.
	var charger := world.spawn(CHARGER, Vector3(0, 0, -14), 0.0)
	await wait_physics_frames(3)
	p.skills.reset_cooldowns()
	p.stats.add_resonance(100.0)
	var start := p.global_position
	var charger_at := charger.global_position
	TestWorld.aim_at(p, charger.global_position + Vector3.UP * 1.0)
	assert_true(p.skills.cast_slot(1))
	await wait_seconds(0.5)
	assert_lt(charger.global_position.distance_to(charger_at), 1.5, "무거운 적은 끌려오지 않는다")
	assert_gt(start.distance_to(p.global_position), 5.0, "대신 내가 끌려간다")


func test_web_snare_lays_web_that_slows_enemies() -> void:
	var p := world.spawn_player(Vector3.ZERO)
	var dummy := world.spawn(DUMMY, Vector3(0, 0, -8), PI)
	await wait_physics_frames(3)
	_ready_skill(p, &"web_snare")
	TestWorld.aim_at(p, dummy.global_position + Vector3.UP * 1.0)
	assert_true(p.skills.cast_slot(1))
	var zone: SkillZone = null
	for i in 90:
		await wait_physics_frames(1)
		for n in runner.get_tree().root.find_children("SkillZone_*", "", true, false):
			zone = n as SkillZone
		if zone and dummy.status.is_snared():
			break
	assert_not_null(zone, "거미줄이 땅에 깔린다")
	assert_true(dummy.status.is_snared(), "거미줄 위의 적은 속박된다")
	assert_near(dummy.status.move_multiplier(), 0.25, 0.01, "이동 속도 25%")
	await wait_seconds(6.5)
	assert_false(is_instance_valid(zone) and not zone.is_queued_for_deletion(), "6초 뒤 사라진다")
	assert_false(dummy.status.is_snared(), "벗어나면 곧 풀린다")


func test_boar_rush_charges_through_and_staggers() -> void:
	var p := world.spawn_player(Vector3.ZERO)
	var wolf := world.spawn_species(&"ash_wolf", Vector3(0, 0, -5), 0.0)
	await wait_physics_frames(3)
	_ready_skill(p, &"boar_rush")
	var start := p.global_position
	assert_true(p.skills.cast_slot(1))
	await wait_physics_frames(2)
	assert_false(p.is_invulnerable(), "돌진은 무적이 아니다")
	await wait_seconds(0.6)
	assert_gt(start.distance_to(p.global_position), 4.0, "앞으로 길게 내달린다")
	var staggered := false
	for h in hits:
		if h.target == wolf and h.staggered:
			staggered = true
	assert_eq(_hits_on(wolf), 1, "길을 막은 적을 한 번 친다")
	assert_true(staggered, "부딪힌 적은 크게 경직된다")


func test_echo_sonar_exposes_enemies_behind_walls() -> void:
	var p := world.spawn_player(Vector3.ZERO)
	world.add_box(Vector3(0, 2, -6), Vector3(8, 4, 1))
	var dummy := world.spawn(DUMMY, Vector3(0, 0, -12), PI)
	var far := world.spawn(DUMMY, Vector3(0, 0, -60), PI)
	await wait_physics_frames(3)
	_ready_skill(p, &"echo_sonar")
	assert_true(p.skills.cast_slot(1))
	await wait_physics_frames(2)
	assert_true(dummy.status.is_exposed(), "벽 너머의 적도 드러난다")
	assert_false(far.status.is_exposed(), "35m 밖은 닿지 않는다")
	var info := DamageInfo.create(10.0, DamageInfo.Kind.GUN, p)
	assert_near(dummy.status.damage_taken_multiplier(info), 1.15, 0.001, "받는 피해 +15%")
	var overlay: StandardMaterial3D = null
	for g in dummy._geometry:
		if is_instance_valid(g) and g.material_overlay:
			overlay = g.material_overlay as StandardMaterial3D
	assert_not_null(overlay, "윤곽이 그려진다")
	if overlay:
		assert_true(overlay.no_depth_test, "벽 너머로도 보인다")
	await wait_seconds(10.2)
	assert_false(dummy.status.is_exposed(), "10초 뒤 풀린다")


func test_spore_mine_arms_and_bursts_when_enemy_comes_close() -> void:
	var p := world.spawn_player(Vector3.ZERO)
	await wait_physics_frames(3)
	_ready_skill(p, &"spore_mine")
	TestWorld.aim_at(p, Vector3(0, 0, -5))
	assert_true(p.skills.cast_slot(1))
	await wait_physics_frames(2)
	var mine: SkillZone = null
	for n in runner.get_tree().root.find_children("SkillZone_*", "", true, false):
		mine = n as SkillZone
	assert_not_null(mine, "포자낭을 땅에 심는다")
	if mine == null:
		return
	assert_lt(Vector2(mine.global_position.x, mine.global_position.z).distance_to(Vector2(0, -5)), 0.8, "조준한 땅에")
	assert_false(mine.is_armed(), "바로 무장되지 않는다")
	await wait_seconds(0.8)
	assert_true(is_instance_valid(mine) and mine.is_armed(), "적이 없으면 기다린다")
	var dummy := world.spawn(DUMMY, Vector3(0.6, 0, -5.8), PI)
	var hp_before := dummy.data.max_hp
	for i in 30:
		await wait_physics_frames(1)
		if not is_instance_valid(mine) or mine.is_queued_for_deletion():
			break
	assert_false(is_instance_valid(mine) and not mine.is_queued_for_deletion(), "적이 다가오면 터진다")
	assert_lt(dummy.hp, hp_before, "터지면 피해를 준다")


func test_moss_regen_stops_bleeding_and_heals_over_time() -> void:
	var p := world.spawn_player(Vector3.ZERO)
	await wait_physics_frames(3)
	_ready_skill(p, &"moss_regen")
	var reasons: Array[String] = []
	p.skills.cast_failed.connect(func(_s: int, r: String) -> void: reasons.append(r))
	assert_false(p.skills.cast_slot(1), "HP가 가득하고 출혈이 없으면 쓰지 않는다")
	assert_eq(reasons.size(), 1)
	p.stats.take_damage(60.0)
	p.status.add_buildup(StatusEffects.Type.BLEED, 200.0)
	assert_true(p.status.is_active(StatusEffects.Type.BLEED))
	var hp := p.stats.hp
	assert_true(p.skills.cast_slot(1))
	assert_false(p.status.is_active(StatusEffects.Type.BLEED), "출혈이 멎는다")
	await wait_seconds(8.2)
	assert_near(p.stats.hp, minf(hp + 45.0, p.stats.max_hp), 1.5, "8초 동안 45 회복")


func test_mantis_scythe_cuts_twice_in_front_only() -> void:
	var p := world.spawn_player(Vector3.ZERO)
	var front := world.spawn(DUMMY, Vector3(0, 0, -2.6), PI)
	var back := world.spawn(DUMMY, Vector3(0, 0, 2.6), 0.0)
	await wait_physics_frames(3)
	_ready_skill(p, &"mantis_scythe")
	assert_true(p.skills.cast_slot(1))
	await wait_seconds(0.4)
	assert_eq(_hits_on(front), 2, "앞쪽 적을 두 번 벤다")
	assert_eq(_hits_on(back), 0, "뒤쪽은 베지 않는다")
	assert_gt(front.status.get_buildup(StatusEffects.Type.BLEED) + front.status.get_remaining(StatusEffects.Type.BLEED), 0.0,
		"출혈을 쌓는다")
