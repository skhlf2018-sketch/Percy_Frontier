extends TestCase
## 몬스터·보스 체력·공격력 배율(사장님 결정, 1~8지역 모든 지역, EnemyPower): 몬스터 체력 2배·공격력 2배, 보스 체력 2배·공격력 1.5배.
## 데이터 파일에는 기준값이 있고 게임이 쓸 때 한 번만 곱한다 — 두 번 곱해지지 않는지, 게임 안 숫자가 사장님 숫자와 같은지 본다.


func test_multipliers_set_by_owner() -> void:
	assert_eq(EnemyPower.HP_MULT, 2.0, "모든 몬스터·보스 체력 2배")
	assert_eq(EnemyPower.MONSTER_DAMAGE_MULT, 2.0, "몬스터 공격력 2배")
	assert_eq(EnemyPower.BOSS_DAMAGE_MULT, 1.5, "보스 공격력 1.5배(2배가 아니다)")


## 게임 안 값 = 파일의 기준값 × 배율(정확히 한 번). 훈련용 허수아비는 그대로.
func test_every_species_scaled_exactly_once() -> void:
	EnemyPower.ensure_all()
	for d: EnemyData in GameDB.ENEMIES:
		assert_true(d.power_scaled, "%s 배율을 곱했다" % d.id)
		var raw := ResourceLoader.load(d.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as EnemyData
		assert_not_null(raw, d.resource_path)
		if raw == null:
			continue
		assert_false(raw.power_scaled, "파일에는 기준값만 있다(%s)" % d.id)
		var hk := 1.0 if EnemyPower.EXEMPT.has(d.id) else EnemyPower.HP_MULT
		var dk := 1.0 if EnemyPower.EXEMPT.has(d.id) else \
			(EnemyPower.BOSS_DAMAGE_MULT if d.threat_tier == EnemyData.ThreatTier.BOSS else EnemyPower.MONSTER_DAMAGE_MULT)
		assert_near(d.max_hp, raw.max_hp * hk, 0.001, "%s 체력" % d.id)
		assert_eq(d.attacks.size(), raw.attacks.size())
		for i in mini(d.attacks.size(), raw.attacks.size()):
			assert_near(d.attacks[i].damage, raw.attacks[i].damage * dk, 0.001, "%s/%s 공격력" % [d.id, d.attacks[i].id])
	# 다시 불러도, 복사해도, 레벨을 맞춰도 두 번 곱하지 않는다.
	var wolf := GameDB.enemy(&"ash_wolf")
	var hp := wolf.max_hp
	var bite := wolf.attacks[0].damage
	EnemyPower.ensure(wolf)
	EnemyPower.ensure_all()
	assert_eq(wolf.max_hp, hp)
	assert_eq(wolf.attacks[0].damage, bite)
	var copy := wolf.duplicate() as EnemyData
	EnemyPower.ensure(copy)
	assert_eq(copy.max_hp, hp, "복사한 데이터는 표시를 물려받는다")
	var deep := wolf.duplicate(true) as EnemyData
	EnemyPower.ensure(deep)
	assert_eq(deep.max_hp, hp)
	assert_eq(deep.attacks[0].damage, bite, "깊은 복사의 공격도 그대로")
	assert_eq(GameDB.enemy(&"training_dummy").max_hp, 400.0, "훈련용 허수아비는 몬스터가 아니라 그대로")


## 몬스터를 실제로 만들어도(장면·몸 설계·레벨 맞추기) 한 번만 곱한다.
func test_spawned_enemies_not_scaled_twice() -> void:
	var e := EnemyBody.create(&"ash_wolf")
	add_to_tree(e)
	await wait_physics_frames(2)
	assert_eq(e.hp, GameDB.enemy(&"ash_wolf").max_hp, "만든 늑대의 체력 = 게임 안 값(두 번 곱하지 않는다)")
	var rabbit: Enemy = preload("res://src/enemies/killer_rabbit.tscn").instantiate()
	add_to_tree(rabbit)
	await wait_physics_frames(2)
	assert_eq(rabbit.hp, GameDB.enemy(&"killer_rabbit").max_hp, "장면으로 만든 살인토끼도 같다")
	var s := EnemyBody.create(&"bandage_mummy")
	EnemyLevel.apply(s, GameDB.enemy(&"bandage_mummy").level)
	assert_eq(s.data.max_hp, GameDB.enemy(&"bandage_mummy").max_hp, "같은 레벨로 맞추면 그대로(두 번 곱하지 않는다)")
	s.free()
	e.queue_free()
	rabbit.queue_free()


## 사장님이 정한 보스 숫자(기준값)에 배율을 곱한 게임 안 숫자: 체력 2배, 공격력 1.5배.
func test_boss_numbers_in_game() -> void:
	# 보스: [체력, 가장 약한 공격, 가장 센 공격](피해 없는 것은 뺀다, -1이면 보지 않는다)
	var want := {
		&"mire_maw": [36000.0, -1.0, -1.0],
		&"sphinx": [60000.0, 75.0, 150.0],
		&"beast_kingdom": [106000.0, 150.0, 225.0],
		&"ruined_robot": [164000.0, -1.0, -1.0],
		&"giant_reko": [201000.0, 300.0, 525.0],
		&"gochu_chief": [500000.0, -1.0, -1.0],
		&"cho_gochujang": [500000.0, -1.0, -1.0],
		&"warden_chief": [1000000.0, 525.0, 750.0],
		&"glitch_error": [1400000.0, 600.0, 900.0],
	}
	for id: StringName in want:
		var d := GameDB.enemy(id)
		var w: Array = want[id]
		assert_eq(d.max_hp, float(w[0]), "%s 체력" % id)
		if float(w[1]) < 0.0:
			continue
		var lo := INF
		var hi := 0.0
		for a in d.attacks:
			if a.weight <= 0.0 or a.damage <= 0.0:
				continue
			lo = minf(lo, a.damage)
			hi = maxf(hi, a.damage)
		assert_eq(lo, float(w[1]), "%s 약한 공격" % id)
		assert_eq(hi, float(w[2]), "%s 센 공격" % id)
	var submerge := 0.0
	for a in GameDB.enemy(&"mire_maw").attacks:
		if a.id == &"submerge":
			submerge = a.damage
	assert_eq(submerge, 180.0, "늪턱 「진흙 속으로」 120 → 180")
	# 고~추장: 박치기 150·일반 공격 200 → 225·300 / 초~고추장: 박치기 230·일반 300 → 345·450
	for pair: Array in [[&"gochu_chief", 225.0, 300.0], [&"cho_gochujang", 345.0, 450.0]]:
		var vals: Array[float] = []
		for a in GameDB.enemy(pair[0]).attacks:
			if a.damage > 0.0:
				vals.append(a.damage)
		assert_true(vals.has(float(pair[1])), "%s 박치기 %s (%s)" % [pair[0], pair[1], vals])
		assert_true(vals.has(float(pair[2])), "%s 일반 공격 %s (%s)" % [pair[0], pair[2], vals])
	assert_eq(ChoArena.revive_hp(), 600000.0, "초~고추장 부활 체력 300,000 → 600,000(보스로 센다)")
	# 스핑크스 퀴즈 벌: 돌진의 2배(사장님 결정) — 100 × 1.5 × 2 = 300
	var dash := 0.0
	for a in GameDB.enemy(&"sphinx").attacks:
		if a.id == Sphinx.PENALTY_ATTACK:
			dash = a.damage
	assert_eq(dash * Sphinx.PENALTY_NORMAL_MULT, 300.0, "스핑크스 퀴즈 벌 200 → 300")
	# 보스가 부르는 것·스포츠카·분신은 몬스터로 센다(체력·공격력 2배)
	var car := GameDB.enemy(&"sports_car")
	assert_eq(car.max_hp, 10000.0, "스포츠카 체력 5,000 → 10,000")
	for a in car.attacks:
		assert_eq(a.damage, 60.0, "스포츠카 공격 30 → 60")
	assert_ne(GameDB.enemy(&"beast_kingdom_clone").threat_tier, EnemyData.ThreatTier.BOSS, "분신은 몬스터로 센다")
	assert_eq(EnemyPower.monster_damage(8.0), 16.0, "코드의 몬스터 고정 피해도 2배")
