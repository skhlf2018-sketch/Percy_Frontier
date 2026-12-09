extends TestCase


func test_xp_curve_grows() -> void:
	assert_gt(PlayerProgress.xp_to_next(2), PlayerProgress.xp_to_next(1))
	assert_gt(PlayerProgress.xp_to_next(10), PlayerProgress.xp_to_next(9))


func test_level_up_carries_over_xp_and_grants_points() -> void:
	var p := PlayerProgress.new()
	var levels := []
	p.leveled_up.connect(func(l: int, _pts: int) -> void: levels.append(l))
	var need := PlayerProgress.xp_to_next(1)
	var gained := p.add_xp(need + 5)
	assert_eq(gained, 1)
	assert_eq(p.level, 2)
	assert_eq(p.xp, 5, "남은 경험치는 다음 레벨로 넘어간다")
	assert_eq(p.unspent_points, PlayerProgress.POINTS_PER_LEVEL)
	assert_eq(levels, [2])


func test_many_levels_at_once() -> void:
	var p := PlayerProgress.new()
	var total := 0
	for l in range(1, 5):
		total += PlayerProgress.xp_to_next(l)
	assert_eq(p.add_xp(total), 4)
	assert_eq(p.level, 5)
	assert_eq(p.unspent_points, 4 * PlayerProgress.POINTS_PER_LEVEL)


func test_level_raises_hp_and_stamina() -> void:
	var p := PlayerProgress.new()
	var hp1 := p.max_hp()
	var st1 := p.max_stamina()
	p.add_xp(PlayerProgress.xp_to_next(1))
	assert_near(p.max_hp(), hp1 + PlayerProgress.HP_PER_LEVEL)
	assert_near(p.max_stamina(), st1 + PlayerProgress.STAMINA_PER_LEVEL)


## 사장님 결정: 최대 스태미나는 레벨이 오를 때마다 1씩만 오른다(기본 100은 그대로).
func test_stamina_rises_one_per_level() -> void:
	assert_near(PlayerProgress.STAMINA_PER_LEVEL, 1.0)
	var p := PlayerProgress.new()
	assert_near(p.max_stamina(), 100.0)
	p.level = 130
	assert_near(p.max_stamina(), 229.0)


## 능력 포인트(지구력)로는 최대 스태미나를 못 올린다. 회복 속도만 늘고, 설명 글에도 최대 스태미나가 없다.
func test_endurance_does_not_raise_max_stamina() -> void:
	var p := PlayerProgress.new()
	p.set_origin(&"survivor")
	var before := p.max_stamina()
	assert_near(before, 100.0, 0.001, "성향 보너스(지구력)도 최대 스태미나를 올리지 않는다")
	p.unspent_points = 30
	assert_true(p.allocate(PlayerProgress.Stat.END, 30))
	assert_near(p.max_stamina(), before)
	assert_true(p.stamina_regen_mult() > 1.5, "지구력은 회복 속도는 그대로 올린다")
	assert_false(p.stat_effect_text(PlayerProgress.Stat.END).contains("최대"))
	assert_false(PlayerProgress.STAT_DESCRIPTIONS[PlayerProgress.Stat.END].begins_with("최대 스태미나"))


## 예전 저장(지구력에 포인트를 넣은 Lv 50)을 불러와도 새 규칙으로 계산한다.
func test_old_save_uses_new_stamina_rule() -> void:
	var p := PlayerProgress.new()
	p.from_dict({"name": "옛 캐릭터", "origin": "survivor", "level": 50, "xp": 0, "total_xp": 0,
		"unspent": 0, "allocated": [0, 40, 0, 0, 0, 0, 0], "curve": PlayerProgress.CURVE_VERSION})
	assert_eq(p.level, 50)
	assert_near(p.max_stamina(), 149.0)


func test_allocation_spends_points_and_applies_effects() -> void:
	var p := PlayerProgress.new()
	p.unspent_points = 5
	assert_true(p.allocate(PlayerProgress.Stat.VIT, 2))
	assert_eq(p.unspent_points, 3)
	assert_near(p.max_hp(), PlayerProgress.BASE_HP + 8.0)
	assert_false(p.allocate(PlayerProgress.Stat.VIT, 4), "남은 포인트보다 많이 쓸 수 없다")
	assert_true(p.apply_allocation([0, 0, 0, 1, 2, 0, 0]))
	assert_eq(p.unspent_points, 0)
	assert_gt(p.move_speed_mult(), 1.0)
	assert_lt(p.recoil_mult(), 1.0)
	assert_false(p.apply_allocation([1, 0, 0, 0, 0, 0, 0]))


## 공명 장치 창의 +(Shift+는 10씩, 누르고 있으면 계속)가 묻는 "더 올릴 수 있는 포인트": 남은 포인트만큼(능력치 상한은 없다)
func test_room_for_respects_points_without_stat_cap() -> void:
	var p := PlayerProgress.new()
	p.set_origin(&"blade")
	p.unspent_points = 100
	var plan := [0, 0, 0, 0, 0, 0, 0]
	assert_eq(p.room_for(PlayerProgress.Stat.VIT, plan), 100, "남은 포인트 전부")
	plan = [50, 0, 0, 0, 0, 0, 0]
	assert_eq(p.room_for(PlayerProgress.Stat.VIT, plan), 50, "계획한 만큼 빼고")
	assert_eq(p.room_for(PlayerProgress.Stat.LUC, plan), 50, "남은 포인트까지")
	plan = [55, 0, 45, 0, 0, 0, 0]
	assert_eq(p.room_for(PlayerProgress.Stat.AGI, plan), 0, "남은 포인트가 없다")
	assert_true(p.allocate(PlayerProgress.Stat.VIT, 100), "60을 넘겨도 올릴 수 있다")
	assert_eq(p.stat(PlayerProgress.Stat.VIT), PlayerProgress.BASE_STAT + 100)
	assert_eq(p.room_for(-1, plan), 0)
	assert_eq(p.room_for(PlayerProgress.STAT_COUNT, plan), 0)


func test_reset_refunds_points_but_keeps_origin_bonus() -> void:
	var p := PlayerProgress.new()
	p.set_origin(&"blade")
	var str_base := p.stat(PlayerProgress.Stat.STR)
	assert_eq(str_base, PlayerProgress.BASE_STAT + 2)
	p.unspent_points = 3
	p.allocate(PlayerProgress.Stat.STR, 3)
	assert_eq(p.reset_allocation(), 3)
	assert_eq(p.unspent_points, 3)
	assert_eq(p.stat(PlayerProgress.Stat.STR), str_base)


func test_effects_are_modest() -> void:
	# 기획서 §10.1: 공격력은 레벨·능력치만으로 크게 늘지 않는다.
	var p := PlayerProgress.new()
	p.unspent_points = 30
	p.allocate(PlayerProgress.Stat.STR, 30)
	assert_lt(p.melee_damage_mult(), 1.5)
	p.unspent_points = 30
	p.allocate(PlayerProgress.Stat.AGI, 30)
	assert_le(p.move_speed_mult(), 1.15)


func test_save_round_trip() -> void:
	var p := PlayerProgress.new()
	p.character_name = "시험"
	p.set_origin(&"resonant")
	p.add_xp(PlayerProgress.xp_to_next(1) + PlayerProgress.xp_to_next(2) + 3)
	p.allocate(PlayerProgress.Stat.RES, 2)
	var q := PlayerProgress.new()
	q.from_dict(p.to_dict())
	assert_eq(q.character_name, "시험")
	assert_eq(q.origin, &"resonant")
	assert_eq(q.level, 3)
	assert_eq(q.xp, 3)
	assert_eq(q.unspent_points, p.unspent_points)
	assert_eq(q.stat(PlayerProgress.Stat.RES), p.stat(PlayerProgress.Stat.RES))


func test_kill_grants_xp_through_game_state() -> void:
	GameState.reset_session()
	var before := GameState.progress.total_xp
	GameState.grant_xp(14, "시험")
	assert_eq(GameState.progress.total_xp, before + 14)
	assert_true(GameState.discover_area(&"test_area", "시험 지역"))
	assert_false(GameState.discover_area(&"test_area", "시험 지역"), "두 번째 발견은 보상이 없다")
	GameState.reset_session()


## 발견 경험치는 그 지역의 경험치 배수를 곱한다(1지역 장소 108 … 5지역 새 지역 7,440).
func test_discovery_xp_follows_region_scale() -> void:
	GameState.reset_session()
	var before := GameState.progress.total_xp
	assert_true(GameState.discover_area(&"test_area_scale", "시험 지역"))
	assert_eq(GameState.progress.total_xp - before, roundi(GameState.AREA_XP * RegionDB.xp_scale(RegionDB.PERCY)))
	before = GameState.progress.total_xp
	assert_true(GameState.discover_region(RegionDB.PAREGO))
	assert_eq(GameState.progress.total_xp - before, roundi(GameState.REGION_XP * RegionDB.xp_scale(RegionDB.PAREGO)))
	before = GameState.progress.total_xp
	assert_true(GameState.discover_region(RegionDB.SIKCITY))
	assert_eq(GameState.progress.total_xp - before, roundi(GameState.REGION_XP * RegionDB.xp_scale(RegionDB.SIKCITY)))
	assert_eq(RegionDB.xp_scale(RegionDB.CITADEL), RegionDB.xp_scale(RegionDB.CITY), "실내 구역은 바깥 지역 값")
	assert_lt(RegionDB.xp_scale(RegionDB.PERCY), RegionDB.xp_scale(RegionDB.SEDIA))
	GameState.reset_session()


## 최고 레벨은 없다(사장님 결정: "플레이어 레벨은 무한정으로 올라갈 수 있어"). 레벨 하나가 주는 HP·포인트는 예전 그대로다
## (사장님 결정: 포인트 3, HP +6). Lv 120을 넘어도 경험치 곡선이 같은 식으로 이어진다.
func test_level_has_no_cap() -> void:
	assert_eq(PlayerProgress.POINTS_PER_LEVEL, 3)
	assert_near(PlayerProgress.HP_PER_LEVEL, 6.0)
	var p := PlayerProgress.new()
	assert_eq(p.add_xp(PlayerProgress.total_xp_to(110)), 109, "Lv 110까지 오른다")
	assert_eq(p.level, 110)
	assert_near(p.max_hp(), PlayerProgress.BASE_HP + 109 * PlayerProgress.HP_PER_LEVEL)
	# 예전 최고 레벨(120)을 넘어 계속 오른다.
	var gained := p.add_xp(PlayerProgress.total_xp_to(160) - PlayerProgress.total_xp_to(110))
	assert_eq(gained, 50)
	assert_eq(p.level, 160, "Lv 120을 넘는다")
	assert_eq(p.unspent_points, 159 * 3, "레벨마다 포인트 3")
	assert_near(p.max_hp(), PlayerProgress.BASE_HP + 159 * PlayerProgress.HP_PER_LEVEL, 0.001, "레벨마다 HP +6")
	# 곡선은 자연스럽게 이어진다: 다음 레벨 경험치가 늘 늘고, 늘어나는 비율이 갑자기 튀지 않는다.
	for l in range(100, 400):
		var a := PlayerProgress.xp_to_next(l)
		var b := PlayerProgress.xp_to_next(l + 1)
		assert_gt(b, a, "Lv %d → %d 경험치가 는다" % [l, l + 1])
		assert_lt(float(b) / float(a), 1.03, "Lv %d 곡선이 튀지 않는다" % l)
	# 경험치를 더 받아도 멈추지 않는다(예전에는 Lv 120에서 경험치를 버렸다).
	var lv := p.level
	p.add_xp(PlayerProgress.xp_to_next(lv))
	assert_eq(p.level, lv + 1)


## 숫자가 아주 커져도 정수가 넘치지 않는다: 경험치 합과 다음 레벨 경험치는 INT_SAFE 안에 머문다.
func test_huge_xp_does_not_overflow() -> void:
	var p := PlayerProgress.new()
	p.level = 5_000_000
	assert_gt(PlayerProgress.xp_to_next(p.level), 0, "Lv 500만에서도 다음 레벨 경험치가 양수")
	assert_lt(PlayerProgress.xp_to_next(2_000_000_000), PlayerProgress.INT_SAFE + 1, "Lv 20억도 넘치지 않는다")
	assert_gt(PlayerProgress.xp_to_next(2_000_000_000), 0)
	p.total_xp = PlayerProgress.INT_SAFE - 5
	p.xp = 0
	var need := PlayerProgress.xp_to_next(p.level)
	assert_ge(p.add_xp(need * 3), 2, "Lv 500만에서도 오른다")
	assert_eq(p.total_xp, PlayerProgress.INT_SAFE, "누적은 상한에서 멈춘다")
	assert_gt(p.total_xp, 0, "음수로 넘어가지 않는다")
	assert_ge(p.xp, 0)
	var q := PlayerProgress.new()
	q.level = 2_000_000_000
	assert_gt(q.add_xp(9_000_000_000_000_000_000), 0, "아주 큰 경험치 한 번도 받아 레벨이 오른다")
	assert_ge(q.xp, 0, "넘쳐서 음수가 되지 않는다")
	assert_gt(q.level, 2_000_000_000)
	assert_eq(q.total_xp, PlayerProgress.INT_SAFE)
	# 저장·불러오기: 큰 레벨이 그대로 남는다.
	var r := PlayerProgress.new()
	r.from_dict(p.to_dict())
	assert_eq(r.level, p.level)
	assert_eq(r.total_xp, p.total_xp)


## 판 2(최고 Lv 120이던 때)의 저장: 곡선이 같아 옮기지 않는다. Lv 120 저장은 Lv 120에서 계속 오른다.
func test_curve2_save_loads_unchanged_and_keeps_rising() -> void:
	var r := PlayerProgress.new()
	r.from_dict({"level": 120, "xp": 0, "total_xp": PlayerProgress.total_xp_to(120), "unspent": 12,
		"allocated": [10, 0, 0, 0, 0, 0, 0], "curve": 2})
	assert_eq(r.level, 120, "옮기지 않는다")
	assert_eq(r.unspent_points, 12)
	assert_eq(r.allocated[0], 10)
	r.add_xp(PlayerProgress.xp_to_next(120))
	assert_eq(r.level, 121, "예전 최고 레벨을 넘어 오른다")
	assert_eq(int(r.to_dict().curve), PlayerProgress.CURVE_VERSION)


## 지역마다 보통으로 돌면(야외 몬스터를 인구 비율대로 잡으면) 보스 앞에서 보스 레벨 조금 아래에 닿는다.
## 처치 수는 지역 하나에 수천 마리가 아니라 백 마리 안팎이다(docs/design/몬스터_카탈로그.md 「레벨과 경험치」).
## 비율은 야외 무리의 낮 구성(희귀·정예 하나씩인 것은 뺐다). 장소 발견 경험치는 넣지 않았다(조금 더 빨라진다).
func test_normal_play_reaches_boss_level() -> void:
	# [지역, 보스 전 목표 레벨, 보스, 처치 수 범위]. 1지역 의뢰 경험치(구조 신호·토끼·약초 바구니)도 보스 전에 받는다.
	var plan := [
		[&"percy_outskirts", 18, &"mire_maw", 120, 260],
		[&"sedia", 37, &"sphinx", 90, 220],
		[&"jungle", 47, &"beast_kingdom", 50, 160],
		[&"city", 76, &"ruined_robot", 80, 180],
		[&"parego", 104, &"giant_reko", 80, 180],
	]
	var mix := {
		&"percy_outskirts": {&"killer_rabbit": 287, &"horn_rabbit": 200, &"thorn_boar": 144, &"ash_wolf": 133, &"cave_spider": 68,
			&"bloat_pod": 58, &"cave_bat": 57, &"bog_toad": 52, &"spore_spitter": 44, &"goblin_scout": 41, &"mossback_calf": 41,
			&"goblin_gunner": 31, &"goblin_thrower": 23, &"bark_mantis": 23, &"goblin_brute": 16, &"rock_charger": 14},
		&"sedia": {&"needle_cactus": 123, &"venom_scorpion": 96, &"barrel_cactus": 67, &"dune_vulture": 54, &"sand_worm": 18,
			&"desert_goblin": 13, &"sand_scarab": 10, &"bandage_mummy": 7},
		&"jungle": {&"jungle_monkey": 150, &"vine_snake": 50, &"great_beak": 44, &"dart_frog": 42, &"rhino_beetle": 32,
			&"shadow_jaguar": 16, &"gulp_trap": 8},
		&"city": {&"robot_spider": 123, &"glitch_robot": 96, &"patrol_drone": 30, &"sentry_turret": 18, &"guard_robot": 14,
			&"scrap_golem": 5},
		&"parego": {&"brick_bit": 134, &"brick_hound": 90, &"brick_soldier": 62, &"brick_bird": 52, &"brick_thrower": 31,
			&"brick_tower": 14},
	}
	var total := 0
	var quests_before := 0
	for q: StringName in [&"main_signal", &"rabbit_trouble", &"herb_basket"]:
		quests_before += int(QuestDB.get_quest(q).reward.xp)
	for row: Array in plan:
		var rid: StringName = row[0]
		var target: int = row[1]
		var m: Dictionary = mix[rid]
		var n := 0
		var sum := 0
		for id: StringName in m:
			n += int(m[id])
			sum += GameDB.enemy(id).xp_reward * int(m[id])
		var avg := float(sum) / float(n)
		if rid == &"percy_outskirts":
			total += quests_before
		var kills := float(PlayerProgress.total_xp_to(target) - total) / avg
		_assert_between(kills, float(row[3]), float(row[4]), "%s: Lv %d까지 %d마리" % [rid, target, int(kills)])
		total = PlayerProgress.total_xp_to(target) + GameDB.enemy(row[2]).xp_reward
		if rid == &"percy_outskirts":
			total += int(QuestDB.get_quest(&"mire_maw_hunt").reward.xp)
		var p := PlayerProgress.new()
		p.add_xp(total)
		var boss_lv := GameDB.enemy(row[2]).level
		# 보스가 부른 소환수의 경험치(본래의 1/3)는 넣지 않았다. 그것까지 받으면 보스 레벨쯤에 닿는다.
		assert_lt(p.level, boss_lv, "%s: 보스 경험치까지 받아도 보스 레벨(%d)보다는 낮다(Lv %d)" % [rid, boss_lv, p.level])
		assert_ge(p.level, boss_lv - 4, "%s: 보스를 잡으면 보스 레벨 근처(Lv %d)" % [rid, p.level])


func _assert_between(v: float, lo: float, hi: float, message: String) -> void:
	assert_ge(v, lo, message)
	assert_le(v, hi, message)


## 예전 레벨 곡선(최고 Lv 30, 레벨마다 포인트 3)의 저장은 불러올 때 레벨을 지역 보스 레벨끼리 맞춰 옮긴다.
func test_legacy_save_moves_level_to_new_scale() -> void:
	# 예전 Lv 20(3지역 보스 레벨) → Lv 50, 나눈 포인트 57은 그대로 두고 남은 포인트는 0
	var q := PlayerProgress.new()
	q.from_dict({"name": "예전", "origin": "blade", "level": 20, "xp": 0, "total_xp": 35026, "unspent": 0,
		"allocated": [20, 10, 27, 0, 0, 0, 0]})
	assert_eq(q.level, 50)
	assert_eq(q.xp, 0)
	assert_eq(q.total_xp, PlayerProgress.total_xp_to(50))
	assert_eq(q.allocated, [20, 10, 27, 0, 0, 0, 0], "나눈 포인트는 되돌리지 않는다")
	assert_eq(q.unspent_points, 49 * PlayerProgress.POINTS_PER_LEVEL - 57, "Lv 50까지 얻었을 포인트 − 나눈 57")
	assert_near(q.max_hp(), PlayerProgress.BASE_HP + 49 * PlayerProgress.HP_PER_LEVEL + 20 * 4.0)
	# 예전 Lv 9 → 20, 남은 포인트는 지금 레벨까지 얻었을 포인트에서 나눈 것을 뺀 만큼
	var r := PlayerProgress.new()
	r.from_dict({"level": 9, "xp": 0, "unspent": 24, "allocated": [0, 0, 0, 0, 0, 0, 0]})
	assert_eq(r.level, 20)
	assert_eq(r.unspent_points, 19 * PlayerProgress.POINTS_PER_LEVEL)
	# 다음 레벨까지 모은 비율도 이어 간다: 예전 Lv 12의 절반 → 12.5 → 지금 Lv 31.67
	var s := PlayerProgress.new()
	s.from_dict({"level": 12, "xp": PlayerProgress.xp_to_next(12) / 2, "allocated": [0, 0, 0, 0, 0, 0, 0]})
	assert_eq(s.level, 31)
	_assert_between(float(s.xp) / float(PlayerProgress.xp_to_next(31)), 0.6, 0.72, "Lv 31의 약 2/3")
	# 예전 최고 레벨 30 → 지금 Lv 96
	var t := PlayerProgress.new()
	t.from_dict({"level": 30, "xp": 0})
	assert_eq(t.level, 96)
	# 지금 곡선의 저장은 그대로 읽는다(curve가 있으면 옮기지 않는다)
	var u := PlayerProgress.new()
	u.from_dict(q.to_dict())
	assert_eq(u.level, 50)
	assert_eq(int(u.to_dict().curve), PlayerProgress.CURVE_VERSION)
	assert_false(PlayerProgress.is_legacy(u.to_dict()))
	assert_true(PlayerProgress.is_legacy({"level": 3}))
	assert_false(PlayerProgress.is_legacy({}), "빈 진행(새 게임)은 옮길 것이 없다")


## 예전 저장 파일 전체를 불러와도 깨지지 않고, 저장 목록에도 옮긴 레벨이 보인다.
func test_legacy_save_document_loads() -> void:
	var old_game := {"progress": {"name": "예전 탐사자", "origin": "survivor", "level": 25, "xp": 100, "total_xp": 50000,
		"unspent": 6, "allocated": [30, 20, 0, 10, 0, 0, 6]}, "silver": 1200, "economy": Money.ECONOMY_VERSION,
		"bosses": {"mire_maw": {"seen": true, "defeated": true, "attempts": 1, "loot": true}}}
	# 저장 파일의 꼴(SaveSystem.write · Game): {"summary": ..., "game": {"state": GameState.to_dict(), "player": ..., ...}}
	var doc := {"version": SaveSystem.VERSION, "saved_at": 0, "summary": {"name": "예전 탐사자", "level": 25},
		"game": {"state": old_game, "region": "city"}}
	assert_eq(SaveSystem.progress_of(doc).level, 25)
	assert_true(SaveSystem.describe(doc).contains("Lv 75"), SaveSystem.describe(doc))
	var fresh := {"version": SaveSystem.VERSION, "saved_at": 0, "summary": {"name": "지금", "level": 12},
		"game": {"state": {"progress": PlayerProgress.new().to_dict()}}}
	assert_true(SaveSystem.describe(fresh).contains("Lv 12"), "지금 곡선의 저장은 적힌 레벨 그대로")
	GameState.from_dict(JSON.parse_string(JSON.stringify(old_game)))
	var pr := GameState.progress
	assert_eq(pr.level, 75, "예전 Lv 25 → Lv 75")
	assert_eq(pr.unspent_points, 74 * PlayerProgress.POINTS_PER_LEVEL - 66, "Lv 75까지 얻었을 포인트 − 나눈 66")
	assert_eq(pr.stat(PlayerProgress.Stat.VIT), PlayerProgress.BASE_STAT + 2 + 30)
	var again: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	assert_eq(int(again.progress.curve), PlayerProgress.CURVE_VERSION, "다시 저장하면 지금 곡선의 저장")
	GameState.reset_session()


## 게임 이름은 「퍼스트 라이팅」(영어 First Lighting)이고, 저장 위치(user://)는 예전 이름의 폴더 그대로다.
func test_game_name_and_save_folder() -> void:
	assert_eq(GameState.GAME_NAME, "퍼스트 라이팅")
	assert_eq(GameState.GAME_NAME_EN, "First Lighting")
	assert_eq(String(ProjectSettings.get_setting("application/config/name")), GameState.GAME_NAME)
	assert_true(GameState.window_title().contains("퍼스트 라이팅") and GameState.window_title().contains("First Lighting"))
	assert_true(bool(ProjectSettings.get_setting("application/config/use_custom_user_dir")))
	assert_true(OS.get_user_data_dir().replace("\\", "/").ends_with("app_userdata/Percy Frontier"), OS.get_user_data_dir())


## 사장님 결정("밸런스 맞춰"): 총도 능력치(기교)로 세지고, 근접(근력)과 같은 곡선을 쓴다.
## 처음에는 천천히, 보스 레벨에서 크게 오르고, 아주 많이 쌓으면 느는 폭이 준다(능력치 상한이 없으니).
func test_weapon_stat_curve_is_shared_and_bounded() -> void:
	var p := PlayerProgress.new()
	p.unspent_points = 600
	assert_near(p.gun_damage_mult(), 1.0, 0.001, "기교를 안 올리면 총 피해는 그대로")
	p.allocate(PlayerProgress.Stat.DEX, 100)
	p.allocate(PlayerProgress.Stat.STR, 100)
	assert_near(p.gun_damage_mult(), p.melee_damage_mult(), 0.0001, "총(기교)과 근접(근력)이 같은 곡선")
	assert_gt(p.gun_damage_mult(), 1.8)
	assert_true(p.stat_effect_text(PlayerProgress.Stat.DEX).begins_with("총 피해 +"), "기교 설명에 총 피해")
	assert_true(PlayerProgress.STAT_DESCRIPTIONS[PlayerProgress.Stat.DEX].begins_with("총 피해"))
	# 그 지역 도전 레벨에 포인트 절반: Lv 150 ×4 안팎, Lv 190 ×5.5 안팎
	var lv150 := PlayerProgress.weapon_stat_mult(int(1.5 * 149))
	var lv190 := PlayerProgress.weapon_stat_mult(int(1.5 * 189))
	assert_true(lv150 >= 3.8 and lv150 <= 4.5, "Lv 150 절반 ×%.2f" % lv150)
	assert_true(lv190 >= 5.0 and lv190 <= 6.0, "Lv 190 절반 ×%.2f" % lv190)
	# 오르기만 하고(줄지 않는다), 꺾이는 곳에서 이어지며, 아주 많이 쌓아도 터무니없이 크지 않다.
	var prev := 0.0
	for n in [0, 10, 50, 100, 200, 299, 300, 301, 400, 1000, 3000, 30000]:
		var m := PlayerProgress.weapon_stat_mult(n)
		assert_gt(m, prev, "포인트 %d" % n)
		prev = m
	assert_near(PlayerProgress.weapon_stat_mult(301), PlayerProgress.weapon_stat_mult(300), 0.05, "꺾이는 곳에서 이어진다")
	assert_lt(PlayerProgress.weapon_stat_mult(3000), 40.0, "포인트 3000(Lv 1000 전부)도 ×40 아래")
	assert_lt(PlayerProgress.weapon_stat_mult(3000), 1.0 + 3000 * 0.015, "예전 근력 직선(1.5%/포인트)보다 작다")
