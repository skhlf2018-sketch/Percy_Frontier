extends TestCase
## 치유 스킬(키 8, 사장님 결정: 「봉합」 대신)과 스킬 진화가 실제 플레이어에서 돌아가는지,
## 상태이상 지속 피해가 꾸준히 들어오고 저절로 풀리며 그 피해로 쓰러질 수 있는지(세비·이야기 연출 예외는 그대로).

var world: TestWorld


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_heal_settings.cfg")
	world = TestWorld.create(runner)


func after_each() -> void:
	TimeFx.reset()
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_heal_settings.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)


func test_key_8_casts_heal_and_every_cast_rolls_evolution() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	# 치유 스킬은 늘 공명이 든다(사장님 결정). 시험에서는 공명을 채워 두고 쓴다.
	p.stats.resonance = p.stats.max_resonance
	await wait_physics_frames(2)
	p.stats.take_damage(50.0)
	var rolled: Array = []
	var on_cast := func(slot: int, skill: SkillData) -> void: rolled.append([slot, skill.id])
	p.skills.skill_cast.connect(on_cast)
	_press(&"consumable_1")
	await wait_physics_frames(2)
	assert_eq(rolled, [[-1, GameState.HEAL_SKILL]], "키 8이 치유 스킬을 쓴다")
	assert_true(p.is_healing(), "재생: 서서히 회복 중")


func test_heal_stages_behave_by_name() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	await wait_physics_frames(2)
	# 회복(진화 1): 바로 45%
	GameState.debug_set_skill_stage(GameState.HEAL_SKILL, 1)
	p.stats.hp = 30.0
	p.stats.resonance = p.stats.max_resonance
	assert_true(p.skills.cast_heal())
	assert_near(p.stats.hp, 75.0, 0.01, "바로 최대 HP의 45%")
	# 완전회복(진화 3): HP 전부
	GameState.debug_set_skill_stage(GameState.HEAL_SKILL, 3)
	p.skills.reset_cooldowns()
	await wait_seconds(0.7)
	p.stats.hp = 5.0
	p.stats.resonance = p.stats.max_resonance
	assert_true(p.skills.cast_heal())
	assert_near(p.stats.hp, p.stats.max_hp, 0.01, "완전회복")
	# 가득 차 있으면 쓰지 않는다(공명·재사용을 쓰지 않음)
	p.skills.reset_cooldowns()
	await wait_seconds(0.5)
	assert_false(p.skills.cast_heal(), "HP가 가득 차면 못 쓴다")


func test_revive_stage_survives_one_lethal_hit() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	await wait_physics_frames(2)
	GameState.debug_set_skill_stage(GameState.HEAL_SKILL, 2)
	p.stats.hp = 20.0
	p.stats.resonance = p.stats.max_resonance
	assert_true(p.skills.cast_heal())
	assert_near(p.stats.hp, 85.0, 0.01, "부활: 바로 65%")
	assert_true(p.has_last_stand())
	var info := DamageInfo.create(500.0, DamageInfo.Kind.ENEMY_MELEE, null)
	info.direction = Vector3.BACK
	p.receive_area_damage(info)
	assert_true(p.alive, "한 번은 버틴다")
	assert_near(p.stats.hp, 1.0, 0.01, "HP 1")
	assert_false(p.has_last_stand(), "버팀은 한 번뿐")
	p.receive_area_damage(info)
	assert_false(p.alive, "두 번째는 쓰러진다")


func test_heal_always_costs_resonance() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	await wait_physics_frames(2)
	p.stats.take_damage(50.0)
	p.mark_combat()
	assert_false(p.skills.cast_heal(), "공명이 있어야 한다")
	p.stats.add_resonance(100.0)
	assert_true(p.skills.cast_heal())
	assert_near(p.stats.resonance, 100.0 - SkillEvolution.HEAL_STAGES[0].cost, 0.01)


func test_cast_rolls_evolution_with_same_chance() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	await wait_physics_frames(2)
	seed(7)
	var casts := 0
	var cap := 5000
	# 공명이 넉넉하고 재사용을 풀며 패리를 계속 쓴다: 언젠가 진화 1이 된다(1%).
	while GameState.skill_stage(&"parry") == 0 and casts < cap:
		p.stats.add_resonance(100.0)
		p.skills.reset_cooldowns()
		var slot := GameState.skill_slots.find(&"parry")
		if p.skills.cast_slot(slot):
			casts += 1
	assert_eq(GameState.skill_stage(&"parry"), 1, "패리도 쓰면 진화한다(%d번)" % casts)
	# 공명이 모자라 안 나간 것은 굴리지 않는다.
	GameState.debug_set_skill_stage(&"frost_pulse", 0)
	p.stats.resonance = 0.0
	var before := GameState.skill_evolution.stages.duplicate()
	for i in 500:
		p.skills.cast_slot(0)
	assert_eq(GameState.skill_evolution.stages, before, "시전되지 않으면 진화를 굴리지 않는다")


func test_evolved_parry_keeps_owner_rules() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	await wait_physics_frames(2)
	GameState.debug_set_skill_stage(&"parry", 3)
	var parry := p.skills.evolved(GameDB.skill(&"parry"))
	assert_eq(parry.resonance_cost, 50.0, "공명 50 그대로")
	assert_near(SkillCaster.PARRY_REFLECT_RATIO, 0.2, 0.0001, "20% 돌려줌 그대로")
	assert_gt(p.skills.parry_window(parry), GameDB.skill(&"parry").duration, "판정 시간이 길어진다")


func test_poison_kills_when_ignored() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	await wait_physics_frames(2)
	p.stats.hp = 3.0
	p.status.force_trigger(StatusEffects.Type.POISON)
	var pops: Array[float] = []
	var on_pop := func(_t: int, a: float) -> void: pops.append(a)
	GameEvents.status_damage.connect(on_pop)
	await wait_seconds(2.2)
	GameEvents.status_damage.disconnect(on_pop)
	assert_false(p.alive, "지속 피해로 쓰러질 수 있다(HP 1에서 멈추지 않는다)")
	assert_gt(pops.size(), 0, "피해가 들어올 때마다 HUD에 알린다")


func test_story_lock_and_death_rescue_still_apply() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	await wait_physics_frames(2)
	p.story_lock = true
	p.stats.hp = 3.0
	p.status.force_trigger(StatusEffects.Type.BURN)
	await wait_seconds(1.2)
	assert_true(p.alive, "이야기 연출 중에는 지속 피해를 막는다")
	assert_near(p.stats.hp, 3.0, 0.001)
	p.story_lock = false
	var rescued := [0]
	p.death_rescue = func(_attacker: Node) -> bool:
		rescued[0] += 1
		p.status.clear_all()
		p.stats.hp = p.stats.max_hp
		return true
	await wait_seconds(1.5)
	assert_true(p.alive, "세비: 쓰러질 뻔하면 death_rescue가 살린다(지속 피해 포함)")
	assert_gt(rescued[0], 0)
