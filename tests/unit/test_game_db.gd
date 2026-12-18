extends TestCase
## 데이터 무결성: id 중복, 참조 대상 존재, 기획 규칙 위반 여부를 검사한다.


func _assert_unique_ids(list: Array, label: String) -> void:
	var seen := {}
	for item in list:
		assert_ne(item.id, &"", "%s id 비어 있음" % label)
		assert_false(seen.has(item.id), "%s id 중복: %s" % [label, item.id])
		seen[item.id] = true


func test_ids_are_unique() -> void:
	_assert_unique_ids(GameDB.WEAPONS, "총기")
	_assert_unique_ids(GameDB.MELEE, "근접")
	_assert_unique_ids(GameDB.SKILLS, "스킬")
	_assert_unique_ids(GameDB.ENEMIES, "적")


func test_lookup_by_id() -> void:
	assert_not_null(GameDB.weapon(&"rifle_bfa3"))
	assert_not_null(GameDB.melee(&"karambit_hook"))
	assert_not_null(GameDB.skill(&"frost_pulse"))
	assert_not_null(GameDB.enemy(&"spore_spitter"))
	assert_not_null(GameDB.skill(GameState.HEAL_SKILL), "치유 스킬")
	assert_false(ResourceLoader.exists("res://data/consumables/field_suture.tres"), "봉합은 없앴다")
	assert_false(ResourceLoader.exists("res://data/consumables/purge_ampoule.tres"), "정화는 없앴다")
	assert_null(GameDB.weapon(&"missing"))


func test_analysis_skills_exist_and_point_back() -> void:
	for data in GameDB.analyzable_enemies():
		var skill := GameDB.skill(data.analysis_skill)
		assert_not_null(skill, "%s의 분석 스킬" % data.id)
		if skill:
			assert_eq(skill.source_enemy, data.id, "%s 출처 몬스터" % skill.id)


func test_every_skill_is_obtainable() -> void:
	# 핵심 스킬을 확률 드롭에만 의존시키지 않는다(기획서 §10.3): 모든 스킬은 기본 기록이거나 분석으로 확정 해금된다.
	for skill: SkillData in GameDB.SKILLS:
		if skill.source_enemy == &"":
			assert_true(GameState.BASE_SKILLS.has(skill.id), "기본 기록 스킬(%s)은 처음부터 가진다" % skill.id)
		else:
			var enemy := GameDB.enemy(skill.source_enemy)
			assert_not_null(enemy, "%s 출처" % skill.id)
			if enemy:
				assert_eq(enemy.analysis_skill, skill.id)


func test_slots_have_weapons() -> void:
	assert_gt(GameDB.weapons_for_slot(WeaponData.Slot.PRIMARY).size(), 1)
	assert_gt(GameDB.weapons_for_slot(WeaponData.Slot.SECONDARY).size(), 0)
	assert_gt(GameDB.all_melee().size(), 1)


func test_weapon_sounds_exist() -> void:
	for w: WeaponData in GameDB.WEAPONS:
		assert_true(Sfx.has_sound(w.sound), "%s 발사음 %s" % [w.id, w.sound])


func test_attack_windups_are_readable() -> void:
	# 강한 공격은 충분한 전조를 가진다(기획서 §8.7).
	for e: EnemyData in GameDB.ENEMIES:
		for a in e.attacks:
			assert_ge(a.windup, 0.4, "%s/%s 전조" % [e.id, a.id])
			if not a.parryable:
				assert_ge(a.windup, 0.8, "%s/%s 강한 공격은 더 긴 전조" % [e.id, a.id])


## 사장님 결정(2026-12): 보스는 기둥·벽 같은 데 부딪혀서 기절하지 않는다. 모든 보스 공격에 벽 충돌 기절(wall_stun)이 없다.
## 보스가 부르는 정예·소환수(분신·스포츠카 등)와 일반 몬스터(멧돼지 돌진 등)의 벽 기절은 그대로 둔다.
func test_bosses_never_get_wall_stunned() -> void:
	var bosses := 0
	for e: EnemyData in GameDB.ENEMIES:
		if e.threat_tier != EnemyData.ThreatTier.BOSS:
			continue
		bosses += 1
		for a in e.attacks:
			assert_eq(a.wall_stun, 0.0, "%s/%s: 보스는 부딪혀도 기절하지 않는다" % [e.id, a.id])
	assert_ge(bosses, 8, "보스 여덟(늪턱 구렁~교도관 대표)")
	assert_gt(GameDB.enemy(&"thorn_boar").attacks.filter(func(a: EnemyAttackData) -> bool: return a.wall_stun > 0.0).size(), 0,
		"일반 몬스터(가시등 멧돼지)의 벽 기절은 그대로")


## 보스 체력 3배(사장님 결정 2026-12): 늪턱 구렁·스핑크스·동물의 왕-국·파멸된 로봇. 「거대 렉오」는 그대로.
## 보스가 부르는 것(분신·정예·소환수 종)의 체력은 바꾸지 않았다.
func test_boss_hp_and_attacks_set_by_owner() -> void:
	# 사장님이 보스마다 직접 정한 체력과 공격력(2026-12). 식시티 두 보스는 test_sikcity_boss가 본다.
	var hp := {&"mire_maw": 18000, &"sphinx": 30000, &"beast_kingdom": 53000, &"ruined_robot": 82000, &"giant_reko": 100500}
	for id: StringName in hp:
		# 사장님 배율(EnemyPower, 모든 지역): 보스 체력 2배·보스 공격력 1.5배를 곱한 게임 안 값
		assert_eq(GameDB.enemy(id).max_hp, float(int(hp[id])) * EnemyPower.HP_MULT, "%s 체력" % id)
	# [가장 약한 공격, 가장 센 공격](포효처럼 피해가 없는 것은 뺀다)
	var dmg := {&"sphinx": [50, 100], &"beast_kingdom": [100, 150], &"giant_reko": [200, 350]}
	for id: StringName in dmg:
		var lo := INF
		var hi := 0.0
		for a in GameDB.enemy(id).attacks:
			if a.weight <= 0.0:
				continue
			lo = minf(lo, a.damage)
			hi = maxf(hi, a.damage)
		assert_eq(lo, float(int(dmg[id][0])) * EnemyPower.BOSS_DAMAGE_MULT, "%s 약한 공격" % id)
		assert_eq(hi, float(int(dmg[id][1])) * EnemyPower.BOSS_DAMAGE_MULT, "%s 센 공격" % id)
	var submerge := 0.0
	for a in GameDB.enemy(&"mire_maw").attacks:
		if a.id == &"submerge":
			submerge = a.damage
	assert_eq(submerge, 120.0 * EnemyPower.BOSS_DAMAGE_MULT, "늪턱 구렁의 가장 센 공격 「진흙 속으로」(120 × 1.5)")
	# 보스가 부르는 것: 미라·사막 고블린(스핑크스), 분신·정글 고블린(동물의 왕-국), 오류 로봇·로봇 거미·고철 거인(파멸된 로봇)
	var summons := {&"bandage_mummy": 150, &"desert_goblin": 120, &"beast_kingdom_clone": 650, &"jungle_goblin": 170,
		&"glitch_robot": 850, &"robot_spider": 600, &"scrap_golem": 4200}
	for id: StringName in summons:
		assert_eq(GameDB.enemy(id).max_hp, float(int(summons[id])) * EnemyPower.HP_MULT, "%s(보스가 부르는 것)는 몬스터로 센다(체력 2배)" % id)


func test_moving_attacks_can_reach_their_max_range() -> void:
	# 뛰어들기·돌진은 최대 사거리에서 시작해도 판정이 닿아야 한다(헛공격만 하는 패턴 방지).
	for e: EnemyData in GameDB.ENEMIES:
		for a in e.attacks:
			if a.kind == EnemyAttackData.Kind.LUNGE or a.kind == EnemyAttackData.Kind.CHARGE:
				var reach := a.move_speed * a.active_time + a.reach + Player.RADIUS
				assert_le(a.max_range, reach, "%s/%s" % [e.id, a.id])


func test_default_loadout_exists() -> void:
	assert_not_null(GameDB.weapon(GameState.primary_weapon))
	assert_not_null(GameDB.weapon(GameState.secondary_weapon))
	assert_not_null(GameDB.melee(GameState.melee_weapon))
