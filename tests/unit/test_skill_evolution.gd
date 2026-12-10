extends TestCase
## 스킬 진화(사장님 결정): 진화 0~3, 쓸 때마다 0→1 1% · 1→2 0.3% · 2→3 0.1%(모든 스킬 같은 확률), 저장, 진화 효과,
## 치유 스킬의 단계별 이름과 효과.


func before_each() -> void:
	GameState.reset_session()


func after_each() -> void:
	GameState.reset_session()


func test_chances_are_one_table_for_every_skill() -> void:
	assert_eq(SkillEvolution.MAX_STAGE, 3)
	assert_near(SkillEvolution.chance_for(0), 0.01, 0.0000001, "0→1은 1%")
	assert_near(SkillEvolution.chance_for(1), 0.003, 0.0000001, "1→2는 0.3%")
	assert_near(SkillEvolution.chance_for(2), 0.001, 0.0000001, "2→3은 0.1%")
	assert_eq(SkillEvolution.chance_for(3), 0.0, "3이 끝")
	# 확률은 행운 같은 능력치와 상관없다: 능력치를 올려도 같은 굴림 값에서 결과가 같다.
	GameState.progress.unspent_points = 50
	GameState.progress.allocate(PlayerProgress.Stat.LUC, 50)
	var ev := SkillEvolution.new()
	assert_false(ev.roll(&"frost_pulse", 0.0100001), "1%를 넘는 값이면 진화하지 않는다")
	assert_true(ev.roll(&"frost_pulse", 0.0099999), "1% 안이면 진화한다")


func test_roll_thresholds_per_stage_and_stops_at_three() -> void:
	var ev := SkillEvolution.new()
	var raised: Array = []
	ev.stage_raised.connect(func(id: StringName, s: int) -> void: raised.append([id, s]))
	assert_true(ev.roll(&"parry", 0.009))
	assert_eq(ev.stage_of(&"parry"), 1)
	assert_false(ev.roll(&"parry", 0.004), "진화 1에서는 0.3% 안이어야 한다")
	assert_true(ev.roll(&"parry", 0.0029))
	assert_eq(ev.stage_of(&"parry"), 2)
	assert_false(ev.roll(&"parry", 0.002))
	assert_true(ev.roll(&"parry", 0.0009))
	assert_eq(ev.stage_of(&"parry"), 3)
	assert_false(ev.roll(&"parry", 0.0), "3에서 멈춘다")
	assert_eq(ev.stage_of(&"parry"), 3)
	assert_eq(raised, [[&"parry", 1], [&"parry", 2], [&"parry", 3]])


## 많이 굴리면 비율이 확률에 가깝다. 모든 스킬이 같은 확률이다.
func test_many_rolls_match_chances_for_all_skills() -> void:
	seed(12345)
	var n := 200_000
	for stage in 3:
		var ups := 0
		var ev := SkillEvolution.new()
		for i in n:
			ev.set_stage(&"frost_pulse", stage)
			if ev.roll(&"frost_pulse"):
				ups += 1
		var p := SkillEvolution.CHANCES[stage]
		var sd := sqrt(p * (1.0 - p) / n)
		assert_near(float(ups) / n, p, sd * 5.0, "진화 %d→%d 비율 %.5f" % [stage, stage + 1, float(ups) / n])
	# 스킬마다 따로 굴려도 같은 확률(모든 스킬이 한 표를 쓴다)
	var ev2 := SkillEvolution.new()
	var counts := {}
	for s: SkillData in GameDB.SKILLS:
		var ups := 0
		for i in 20_000:
			ev2.set_stage(s.id, 0)
			if ev2.roll(s.id):
				ups += 1
		counts[s.id] = ups
		assert_near(float(ups) / 20_000.0, 0.01, 0.0035, "%s: 1%% 근처(%d)" % [s.display_name, ups])


func test_save_round_trip_and_old_save_is_zero() -> void:
	GameState.debug_set_skill_stage(&"frost_pulse", 3)
	GameState.debug_set_skill_stage(GameState.HEAL_SKILL, 2)
	var d := GameState.to_dict()
	assert_eq(d.skill_evolution, {"frost_pulse": 3, "healing": 2})
	GameState.reset_session()
	assert_eq(GameState.skill_stage(&"frost_pulse"), 0)
	GameState.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_eq(GameState.skill_stage(&"frost_pulse"), 3)
	assert_eq(GameState.skill_stage(GameState.HEAL_SKILL), 2)
	assert_eq(GameState.skill_stage(&"parry"), 0)
	# 예전 저장(진화 기록이 없다)은 모두 0이고, 치유 스킬이 생긴다.
	var old := d.duplicate(true)
	old.erase("skill_evolution")
	old.unlocked_skills = ["frost_pulse", "fire_spore"]
	GameState.from_dict(old)
	for s: SkillData in GameDB.SKILLS:
		assert_eq(GameState.skill_stage(s.id), 0, "%s 진화 0" % s.id)
	assert_true(GameState.is_skill_unlocked(GameState.HEAL_SKILL), "예전 저장에도 치유 스킬이 생긴다")
	assert_true(GameState.is_skill_unlocked(GameState.PARRY_SKILL))
	# 이상한 값은 걸러 읽는다.
	old.skill_evolution = {"frost_pulse": 9, "missing_skill": 2, "parry": -3}
	GameState.from_dict(old)
	assert_eq(GameState.skill_stage(&"frost_pulse"), 3)
	assert_eq(GameState.skill_stage(&"parry"), 0)


func test_evolution_makes_skills_stronger() -> void:
	for s: SkillData in GameDB.SKILLS:
		var prev := SkillEvolution.evolved(s, 0)
		for stage in range(1, 4):
			var e := SkillEvolution.evolved(s, stage)
			assert_eq(e.id, s.id)
			assert_le(e.cooldown, prev.cooldown, "%s 진화 %d: 재사용이 늘지 않는다" % [s.id, stage])
			if s.kind == SkillData.Kind.PARRY:
				assert_eq(e.resonance_cost, 50.0, "패리는 공명 50 그대로(사장님 규칙)")
				assert_gt(e.duration, prev.duration, "패리 판정 시간이 늘어난다")
			elif s.kind == SkillData.Kind.HEAL:
				assert_ge(e.heal_instant_ratio + e.heal_over_time_ratio, prev.heal_instant_ratio + prev.heal_over_time_ratio)
			else:
				assert_le(e.resonance_cost, prev.resonance_cost)
				assert_ge(e.damage, prev.damage)
				assert_lt(e.cooldown, prev.cooldown, "%s: 재사용이 짧아진다" % s.id)
			prev = e
	var frost := GameDB.skill(&"frost_pulse")
	var f3 := SkillEvolution.evolved(frost, 3)
	assert_near(f3.damage, frost.damage * 2.6, 0.01, "서리 진화 3: 위력 ×2.6")
	assert_near(f3.radius, frost.radius * 1.5, 0.01, "범위 ×1.5")
	assert_true(SkillEvolution.evolved(frost, 2) == SkillEvolution.evolved(frost, 2), "같은 단계는 자료를 나눠 쓴다")
	assert_true(SkillEvolution.evolved(frost, 0) == frost, "진화 0은 원래 자료")
	var scythe := GameDB.skill(&"mantis_scythe")
	assert_eq(SkillEvolution.evolved(scythe, 2).hits, scythe.hits + 2, "사마귀 낫은 베는 횟수가 늘어난다")
	assert_ne(SkillEvolution.effect_text(frost, 1), "")
	assert_eq(SkillEvolution.effect_text(frost, 0), "")


func test_heal_skill_names_and_numbers_by_stage() -> void:
	var heal := GameDB.skill(GameState.HEAL_SKILL)
	assert_not_null(heal)
	assert_eq(heal.kind, SkillData.Kind.HEAL)
	var names: Array[String] = []
	for stage in 4:
		names.append(SkillEvolution.evolved(heal, stage).display_name)
	assert_eq(names, ["재생", "회복", "부활", "완전회복"] as Array[String], "사장님이 지은 이름")
	var regen := SkillEvolution.evolved(heal, 0)
	assert_eq(regen.heal_instant_ratio, 0.0, "재생은 서서히")
	assert_gt(regen.heal_over_time_ratio, 0.0)
	assert_gt(regen.duration, 0.0)
	assert_gt(SkillEvolution.evolved(heal, 1).heal_instant_ratio, 0.0, "회복은 바로")
	assert_gt(SkillEvolution.evolved(heal, 2).last_stand_time, 0.0, "부활은 잠깐 쓰러지지 않는다")
	assert_near(SkillEvolution.evolved(heal, 3).heal_instant_ratio, 1.0, 0.0001, "완전회복은 HP 전부")
	# 다른 스킬은 이름 그대로
	assert_eq(SkillEvolution.evolved(GameDB.skill(&"frost_pulse"), 3).display_name, "서리 파동")


func test_debug_set_stage_announces() -> void:
	var titles: Array[String] = []
	var on_announce := func(t: String, _s: String, _k: int) -> void: titles.append(t)
	GameEvents.announcement.connect(on_announce)
	GameState.debug_set_skill_stage(&"frost_pulse", 1)
	GameState.debug_set_skill_stage(GameState.HEAL_SKILL, 1)
	GameEvents.announcement.disconnect(on_announce)
	assert_eq(titles, ["「서리 파동」이(가) 진화했다!", "「재생」이(가) 진화했다!"] as Array[String])
	assert_eq(GameState.evolved_skill(GameState.HEAL_SKILL).display_name, "회복")
