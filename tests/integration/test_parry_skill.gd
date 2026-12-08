extends TestCase
## 스킬 「패리」(사장님 결정): 공명 50. 쓰면 짧은 받아치기 자세(0.4초)가 열리고, 그 사이 들어온 보스가 아닌 적의 공격은
## 피해가 없고 그 피해의 20%가 공격한 적에게 돌아간다. 보스의 공격(근접·탄)과 함정에는 통하지 않는다.
## 보스가 부른 소환수·분신(정예)은 보스가 아니라 통한다. 처음부터 가지고(슬롯 2, 키 5), 예전 저장을 열어도 생긴다.

const RABBIT := preload("res://src/enemies/killer_rabbit.tscn")
const SPITTER := preload("res://src/enemies/spore_spitter.tscn")
## 패리 스킬이 든 슬롯(새 캐릭터 기준)
const PARRY_SLOT := 1

var world: TestWorld


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_parry_skill.cfg")
	world = TestWorld.create(runner)


func after_each() -> void:
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	await wait_frames(2)
	TimeFx.reset()
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_parry_skill.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func _parry_skill() -> SkillData:
	return GameDB.skill(GameState.PARRY_SKILL)


func _melee_hit(attacker: Node, amount: float) -> DamageInfo:
	var info := DamageInfo.create(amount, DamageInfo.Kind.ENEMY_MELEE, attacker)
	if attacker is Node3D:
		info.hit_position = (attacker as Node3D).global_position
	return info


## 받는 피해 배율(난이도)을 곱한, 플레이어가 실제로 받을 피해
func _taken(amount: float) -> float:
	return amount * float(Settings.difficulty_params().damage_taken)


func test_parry_skill_data_and_start_slot() -> void:
	var s := _parry_skill()
	assert_not_null(s, "패리 스킬 데이터")
	if s == null:
		return
	assert_eq(s.kind, SkillData.Kind.PARRY)
	assert_eq(s.display_name, "패리")
	assert_eq(s.resonance_cost, 50.0, "사장님 값: 공명 50")
	assert_near(s.duration, 0.4, 0.001, "받아치기 자세 0.4초")
	assert_near(s.cooldown, 3.0, 0.001, "재사용 3초")
	assert_eq(s.source_enemy, &"", "공명 장치 기본 기록(분석으로 배우지 않는다)")
	assert_near(SkillCaster.PARRY_REFLECT_RATIO, 0.2, 0.0001, "되돌리는 몫 20%")
	assert_true(GameState.is_skill_unlocked(&"parry"), "처음부터 가진다")
	assert_eq(GameState.skill_slots[PARRY_SLOT], &"parry", "슬롯 2(키 5)")


func test_parry_costs_50_resonance_and_needs_it() -> void:
	var p := world.spawn_player(Vector3.ZERO)
	await wait_physics_frames(2)
	var reasons: Array[String] = []
	p.skills.cast_failed.connect(func(_slot: int, reason: String) -> void: reasons.append(reason))
	p.stats.add_resonance(49.0)
	assert_false(p.skills.cast_slot(PARRY_SLOT), "공명 49로는 못 쓴다")
	assert_near(p.stats.resonance, 49.0, 0.001, "실패하면 공명을 쓰지 않는다")
	assert_false(p.is_parrying(), "자세가 열리지 않는다")
	assert_true(reasons.size() == 1 and reasons[0].contains("공명이 부족"), "공명 부족 알림: %s" % [reasons])
	p.stats.add_resonance(1.0)
	assert_true(p.skills.cast_slot(PARRY_SLOT), "공명 50이면 쓴다")
	assert_near(p.stats.resonance, 0.0, 0.001, "공명 50 소모")
	assert_true(p.is_parrying(), "받아치기 자세")
	p.stats.add_resonance(100.0)
	assert_false(p.skills.cast_slot(PARRY_SLOT), "재사용 대기 중에는 다시 못 쓴다")
	assert_near(p.stats.resonance, 100.0, 0.001)
	await wait_seconds(3.1)
	assert_true(p.skills.cast_slot(PARRY_SLOT), "3초 뒤 다시 쓴다")
	assert_near(p.stats.resonance, 50.0, 0.001)


func test_parry_negates_hit_and_reflects_20_percent() -> void:
	var p := world.spawn_player(Vector3.ZERO)
	var rabbit := world.spawn(RABBIT, Vector3(0, 0, -2), PI)
	await wait_physics_frames(3)
	var parried_events: Array[Node] = []
	var cb := func(e: Node) -> void: parried_events.append(e)
	GameEvents.parry_succeeded.connect(cb)
	p.stats.add_resonance(50.0)
	assert_true(p.skills.cast_slot(PARRY_SLOT))
	var hp := p.stats.hp
	var rabbit_hp := rabbit.hp
	var result := p.receive_enemy_attack(_melee_hit(rabbit, 30.0))
	GameEvents.parry_succeeded.disconnect(cb)
	assert_true(result.parried, "받아쳤다")
	assert_near(float(result.damage), 0.0, 0.0001, "피해 0")
	assert_near(p.stats.hp, hp, 0.0001, "HP 그대로")
	assert_near(rabbit.hp, rabbit_hp - 30.0 * 0.2, 0.001, "공격한 적이 그 피해의 20%(6)를 받는다")
	assert_eq(parried_events.size(), 1, "패리 성공 신호(HUD 「패리!」)")
	assert_ne(rabbit.state, Enemy.State.STAGGER, "사장님 규칙에 없는 경직은 주지 않는다")
	assert_near(p.stats.resonance, 0.0, 0.001, "받아쳐도 공명을 되돌려 받지 않는다(50을 그대로 쓴다)")
	assert_false(p.has_counter(), "반격 기회는 열리지 않는다(간발의 회피 전용)")


func test_parry_window_edges() -> void:
	var p := world.spawn_player(Vector3.ZERO)
	var rabbit := world.spawn(RABBIT, Vector3(0, 0, -2), PI)
	await wait_physics_frames(3)
	var skill := _parry_skill()
	assert_near(p.skills.parry_window(skill), 0.4, 0.0001, "시작 도검(특성 없음)은 0.4초")
	# 창 안(0.3초 뒤): 받아친다
	p.stats.add_resonance(50.0)
	assert_true(p.skills.cast_slot(PARRY_SLOT))
	await wait_physics_frames(18)
	var hp := p.stats.hp
	var inside := p.receive_enemy_attack(_melee_hit(rabbit, 10.0))
	assert_true(inside.parried, "0.3초 뒤에는 아직 자세 안")
	assert_near(p.stats.hp, hp, 0.0001)
	# 창 밖(0.5초 뒤): 그대로 맞는다
	p.skills.reset_cooldowns()
	p.stats.add_resonance(50.0)
	assert_true(p.skills.cast_slot(PARRY_SLOT))
	await wait_physics_frames(30)
	assert_false(p.is_parrying(), "0.5초 뒤에는 자세가 풀렸다")
	var rabbit_hp := rabbit.hp
	var outside := p.receive_enemy_attack(_melee_hit(rabbit, 10.0))
	assert_false(outside.parried, "창이 지나면 받아치지 못한다")
	assert_near(float(outside.damage), _taken(10.0), 0.001, "피해를 그대로 받는다")
	assert_near(rabbit.hp, rabbit_hp, 0.0001, "되돌리는 피해도 없다")
	# 근접 칸 무기의 특성 「균형 잡힌 날」은 자세를 0.05초 늘린다(예전 「패링 판정 +0.05초」를 옮김).
	GameState.equip_item(WeaponItem.create(&"hand_axe", ItemRarity.Tier.IMPROVED, [&"balanced"] as Array[StringName]))
	await wait_physics_frames(2)
	assert_near(p.skills.parry_window(skill), 0.45, 0.0001, "균형 잡힌 날 +0.05초")


func test_parry_catches_projectile_blast_and_shot() -> void:
	var p := world.spawn_player(Vector3.ZERO)
	var spitter := world.spawn(SPITTER, Vector3(0, 0, -10), PI)
	await wait_physics_frames(3)
	var spore: EnemyAttackData = spitter.data.attacks[0]
	p.stats.add_resonance(100.0)
	assert_true(p.skills.cast_slot(PARRY_SLOT))
	var hp := p.stats.hp
	var spitter_hp := spitter.hp
	# 곡사 포자탄이 발밑에서 터진다(막을 수 없는 범위 피해지만 패리는 받아친다).
	Enemy.projectile_blast(spitter, spore, p.global_position + Vector3(0, 0.4, -0.6), weakref(spitter))
	assert_near(p.stats.hp, hp, 0.0001, "탄 폭발도 받아친다")
	assert_true(p.status.get_buildup(StatusEffects.Type.BURN) <= 0.0, "받아친 탄의 화상도 쌓이지 않는다")
	assert_near(spitter.hp, spitter_hp - spore.damage * 0.2, 0.001, "쏜 적이 탄 피해의 20%를 받는다")
	# 총격(즉발 탄)도 같은 길(receive_enemy_attack)로 받아친다.
	var shot := DamageInfo.create(20.0, DamageInfo.Kind.ENEMY_PROJECTILE, spitter)
	shot.parryable = false
	var r := p.receive_enemy_attack(shot)
	assert_true(r.parried, "총격도 받아친다(강한 공격이어도 보스가 아니면 통한다)")
	assert_near(spitter.hp, spitter_hp - spore.damage * 0.2 - 4.0, 0.001)


func test_parry_does_not_work_on_boss() -> void:
	var p := world.spawn_player(Vector3(0, 0, 9))
	var boss := world.spawn_species(&"mire_maw", Vector3(0, 0, -6), 0.0)
	await wait_physics_frames(3)
	assert_true(boss.is_boss(), "늪턱 구렁은 보스")
	assert_false(boss.parry_skill_works())
	p.stats.add_resonance(100.0)
	assert_true(p.skills.cast_slot(PARRY_SLOT), "보스 앞에서도 쓸 수는 있다(공명은 쓴다)")
	var hp := p.stats.hp
	var boss_hp := boss.hp
	var r := p.receive_enemy_attack(_melee_hit(boss, 40.0))
	assert_false(r.parried, "보스의 근접 공격은 받아치지 못한다")
	assert_near(p.stats.hp, hp - _taken(40.0), 0.001, "피해를 그대로 받는다")
	assert_near(boss.hp, boss_hp, 0.0001, "보스에게 되돌리는 피해도 없다")
	# 보스의 탄(진흙 뱉기)도 마찬가지
	var spit: EnemyAttackData = null
	for a: EnemyAttackData in boss.data.attacks:
		if a.kind == EnemyAttackData.Kind.PROJECTILE:
			spit = a
	assert_not_null(spit, "보스의 탄 공격")
	if spit:
		hp = p.stats.hp
		Enemy.projectile_blast(boss, spit, p.global_position + Vector3(0, 0.4, -0.6), weakref(boss))
		assert_lt(p.stats.hp, hp, "보스의 탄 폭발도 그대로 맞는다")
		assert_near(boss.hp, boss_hp, 0.0001)
	assert_true(p.is_parrying(), "자세는 열려 있었다(보스라서 안 통했을 뿐)")


func test_parry_works_on_boss_summons_and_clone() -> void:
	var p := world.spawn_player(Vector3.ZERO)
	var clone := world.spawn_species(&"beast_kingdom_clone", Vector3(0, 0, -5), 0.0)
	var mummy := world.spawn_species(&"bandage_mummy", Vector3(4, 0, -4), 0.0)
	await wait_physics_frames(3)
	assert_eq(clone.data.threat_tier, EnemyData.ThreatTier.ELITE, "왕의 분신은 정예")
	assert_false(clone.is_boss(), "분신은 보스가 아니다")
	assert_true(clone.parry_skill_works(), "분신에게는 통한다")
	p.stats.add_resonance(100.0)
	assert_true(p.skills.cast_slot(PARRY_SLOT))
	var hp := p.stats.hp
	var clone_hp := clone.hp
	var mummy_hp := mummy.hp
	assert_true(p.receive_enemy_attack(_melee_hit(clone, 50.0)).parried, "분신의 공격을 받아친다")
	assert_true(p.receive_enemy_attack(_melee_hit(mummy, 25.0)).parried, "스핑크스가 부르는 미라도 받아친다")
	assert_near(p.stats.hp, hp, 0.0001)
	assert_near(clone.hp, clone_hp - 10.0, 0.001, "분신에게 50의 20%")
	assert_near(mummy.hp, mummy_hp - 5.0, 0.001, "미라에게 25의 20%")


func test_parry_ignores_traps() -> void:
	var p := world.spawn_player(Vector3.ZERO)
	var trap := Node3D.new()
	world.root.add_child(trap)
	await wait_physics_frames(3)
	p.stats.add_resonance(50.0)
	assert_true(p.skills.cast_slot(PARRY_SLOT))
	var hp := p.stats.hp
	ArrowTrap.arrow_hit(trap, {"position": p.get_chest_position(), "collider": p}, Vector3.FORWARD, weakref(trap))
	assert_near(p.stats.hp, hp - _taken(ArrowTrap.ARROW_DAMAGE), 0.001, "함정 화살은 받아칠 상대가 없어 그대로 맞는다")


func test_telegraph_marks_parryable_attacks_only_for_non_bosses() -> void:
	var p := world.spawn_player(Vector3(0, 0, 9))
	var rabbit := world.spawn(RABBIT, Vector3(4, 0, 4), PI)
	var boss := world.spawn_species(&"mire_maw", Vector3(0, 0, -6), 0.0)
	await wait_physics_frames(3)
	rabbit.target = p
	rabbit._start_attack(rabbit.data.attacks[0])
	assert_true(bool(rabbit.telegraph_info().get("parryable", false)), "보스가 아닌 적의 전조는 노란 ◇(패리 통함)")
	boss.target = p
	var jaw: EnemyAttackData = null
	for a: EnemyAttackData in boss.data.attacks:
		if a.id == &"jaw_snap":
			jaw = a
	assert_true(jaw != null and jaw.parryable, "턱 내리꽂기는 가벼운 공격(데이터)")
	if jaw:
		boss._start_attack(jaw)
		var info := boss.telegraph_info()
		assert_false(info.is_empty(), "보스 전조")
		assert_false(bool(info.get("parryable", true)), "보스의 공격은 가벼워도 빨간 ▲(패리 안 통함)")


func test_live_rabbit_bite_is_parried() -> void:
	var p := world.spawn_player(Vector3.ZERO)
	var rabbit := world.spawn(RABBIT, Vector3(0, 0, -3.5), PI)
	world.bake()
	await wait_physics_frames(3)
	TestWorld.aim_at(p, rabbit.global_position + Vector3.UP * 0.4)
	rabbit.alert(p)
	# 실제 공격 흐름(전조 → 물기 → Player.receive_enemy_attack)을 받아치는지 본다: 자세를 길게 열어 둔다.
	p.start_parry(8.0)
	var hp := p.stats.hp
	var rabbit_hp := rabbit.hp
	var parried: Array[Node] = []
	var cb := func(e: Node) -> void: parried.append(e)
	GameEvents.parry_succeeded.connect(cb)
	for i in 8 * 60:
		await wait_physics_frames(1)
		if not parried.is_empty():
			break
	GameEvents.parry_succeeded.disconnect(cb)
	assert_false(parried.is_empty(), "토끼가 물었고 받아쳤다")
	assert_true(not parried.is_empty() and parried[0] == rabbit, "받아친 상대는 그 토끼")
	assert_near(p.stats.hp, hp, 0.0001, "물려도 피해가 없다")
	assert_lt(rabbit.hp, rabbit_hp, "토끼가 되돌린 피해를 받았다")


func test_save_and_load_keeps_parry() -> void:
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.reset_session()
	GameState.from_dict(d)
	assert_true(GameState.is_skill_unlocked(&"parry"))
	assert_eq(GameState.skill_slots[PARRY_SLOT], &"parry", "슬롯 그대로")
	# 패리를 알던 저장에서 플레이어가 슬롯에서 뺐다면 그대로 둔다(슬롯을 다 채운 뒤 패리 자리에 다른 스킬을 넣는다).
	GameState.unlock_skill(&"wolf_howl")
	GameState.unlock_skill(&"tongue_pull")
	GameState.unlock_skill(&"web_snare")
	assert_true(GameState.assign_skill(&"web_snare", PARRY_SLOT))
	assert_false(GameState.skill_slots.has(&"parry"), "패리를 슬롯에서 뺐다")
	d = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.from_dict(d)
	assert_true(GameState.is_skill_unlocked(&"parry"), "해금은 그대로")
	assert_false(GameState.skill_slots.has(&"parry"), "뺀 슬롯을 마음대로 채우지 않는다")


func test_legacy_save_gains_parry() -> void:
	var base: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	# 패리 스킬이 생기기 전의 저장: 기본 기록은 서리 파동 하나뿐이었다.
	var old := base.duplicate(true)
	old.unlocked_skills = ["frost_pulse", "wolf_howl"]
	old.skill_slots = ["frost_pulse", "wolf_howl", "", ""]
	GameState.from_dict(old)
	assert_true(GameState.is_skill_unlocked(&"parry"), "예전 저장을 열어도 패리가 생긴다")
	assert_eq(GameState.skill_slots, [&"frost_pulse", &"wolf_howl", &"parry", &""] as Array[StringName], "첫 빈 슬롯에 들어간다")
	# 슬롯이 꽉 찬 예전 저장: 해금만 되고, 고른 스킬은 밀어내지 않는다(공명 장치 → 스킬에서 넣는다).
	var full := base.duplicate(true)
	full.unlocked_skills = ["frost_pulse", "wolf_howl", "tongue_pull", "web_snare"]
	full.skill_slots = ["frost_pulse", "wolf_howl", "tongue_pull", "web_snare"]
	GameState.from_dict(full)
	assert_true(GameState.is_skill_unlocked(&"parry"))
	assert_eq(GameState.skill_slots, [&"frost_pulse", &"wolf_howl", &"tongue_pull", &"web_snare"] as Array[StringName])
	assert_true(GameState.assign_skill(&"parry", 3), "스킬 창에서 넣을 수 있다")
