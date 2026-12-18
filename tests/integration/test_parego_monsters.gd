extends TestCase
## 5지역 파레고 블록 몬스터: 데이터·몸·모델·드롭·카탈로그, 종마다 다른 패턴과 약점
## (조립 병정의 흩어졌다 다시 조립, 꼬마 블록이의 합체 → 합체 블록 거인, 거인의 꼬마 던지기, 블록 투척꾼의 밟으면 아픈 블록,
## 블록 멍멍이의 굴러 돌진·부딪힘, 태엽 블록새의 태엽 감기, 흔들 블록탑의 장식인 척·넘어지기·주춧돌, 무지개 블록 용의 숨결·가슴 블록),
## 그리고 전투를 해도 에러가 없는지.

const SPECIES: Array[StringName] = [&"brick_soldier", &"brick_bit", &"brick_titan", &"brick_thrower", &"brick_hound", &"brick_bird",
	&"brick_tower", &"rainbow_dragon", &"giant_reko"]

var world: TestWorld


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_parego_monsters.cfg")
	world = TestWorld.create(runner, 120.0)


func after_each() -> void:
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	TimeFx.reset()
	await wait_frames(2)
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_parego_monsters.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func _hold(p: Player, frames: int) -> void:
	for i in frames:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp


func _hold_until(p: Player, cond: Callable, frames: int) -> bool:
	for i in frames:
		if cond.call():
			return true
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
	return bool(cond.call())


func _attack(e: Enemy, id: StringName) -> EnemyAttackData:
	for a in e.data.attacks:
		if a.id == id:
			return a
	return null


func _hurtbox(e: Enemy, hb_name: String) -> Hurtbox:
	for hb in e.find_children(hb_name, "Hurtbox", true, false):
		return hb
	return null


# --- 등록 ---

func test_registration_data_and_catalog() -> void:
	for id in SPECIES:
		var data := GameDB.enemy(id)
		assert_not_null(data, "%s: 데이터" % id)
		assert_true(EnemyBody.has_plan(id), "%s: 몸 설계" % id)
		assert_eq(MonsterCatalog.region_of(data), RegionDB.PAREGO, "%s: 사는 지역" % id)
		assert_true(ItemDB.DROPS.has(id), "%s: 재료 드롭" % id)
		assert_true(ItemDB.SILVER.has(id), "%s: 은화" % id)
		for d: Array in ItemDB.DROPS[id]:
			assert_true(ItemDB.has_item(d[0]), "%s: 재료 %s" % [id, d[0]])
		assert_gt(data.level, GameDB.enemy(&"scrap_golem").level, "%s: 4지역(Lv 45~73) 다음 레벨대" % id)
		assert_true(data.description.length() > 40, "%s: 도감 설명" % id)
		assert_true(ParegoModels.has_model(data.model_id), "%s: 블록 모델" % id)
	# 일반 7(일반 5 + 강화 + 정예) · 희귀 1 · 보스 1
	var counts := {}
	for id in SPECIES:
		var k := MonsterCatalog.category_of(GameDB.enemy(id))
		counts[k] = int(counts.get(k, 0)) + 1
	assert_eq(int(counts.get(&"normal", 0)), 7, "일반 7종(강화·정예 포함)")
	assert_eq(int(counts.get(&"rare", 0)), 1, "희귀 1종")
	assert_eq(int(counts.get(&"boss", 0)), 1, "보스 1종")
	var tiers := {}
	for id in ParegoSpecies.ALL:
		tiers[GameDB.enemy(id).threat_tier] = true
	for t: int in [EnemyData.ThreatTier.NORMAL, EnemyData.ThreatTier.ENHANCED, EnemyData.ThreatTier.ELITE, EnemyData.ThreatTier.RARE]:
		assert_true(tiers.has(t), "위협 등급 %s" % EnemyData.TIER_NAMES[t])
	# 재료 값은 14등급 규칙에 맞는다(값으로 등급이 정해진다).
	for id: StringName in ParegoItems.ITEMS:
		var t := ItemDB.tier_of(id)
		var r := ItemRarity.material_value_range(t)
		assert_ge(ItemDB.value_of(id), r[0], "%s 값과 등급" % id)
	assert_true(ItemDB.is_trophy(&"rainbow_scale"), "희귀 몬스터의 증표")
	assert_ge(ItemDB.tier_of(&"reko_core"), ItemRarity.Tier.MYTHIC, "보스 핵은 신화 이상")
	# 희귀 몬스터의 이름 있는 무기는 처음 쓰러뜨리면 반드시 떨어진다.
	var first := WeaponDrops.roll(&"rainbow_dragon", 1.0, true, RandomNumberGenerator.new())
	assert_eq(first.size(), 1)
	assert_eq(first[0].custom_name, "무지개 블록 도끼")
	assert_eq(first[0].rarity, ItemRarity.Tier.UNIQUE, "4지역 희귀(신화)보다 한 등급 위")
	assert_true(WeaponDrops.sources_of(&"bone_spear").has(&"brick_soldier"))


## 몸통 한 방 피해로 쓰러뜨리는 데 드는 방 수(방어를 뺀 값)
func _hits(id: StringName, one_hit: float, hp_mult: float = 1.0) -> float:
	var d := GameDB.enemy(id)
	# 기준 체력(사장님 배율 EnemyPower.HP_MULT를 곱하기 전)으로 본다 — 지역 체력 곡선 점검이고, 게임 안에서는 배율만큼(2배) 더 맞아야 한다.
	return d.max_hp / EnemyPower.HP_MULT * hp_mult / (one_hit * (1.0 - d.defense))


## 체력은 여기 오는 플레이어가 들고 오는 무기(4지역 보스의 유니크 레일건, 앞 보스의 유니크 볼트 소총)를 생각해 정했다.
func test_hp_fits_weapons_brought_in() -> void:
	var rail := WeaponDrops.named_item(&"ruin_railgun", ItemRarity.Tier.UNIQUE)
	var eye := WeaponDrops.named_item(&"riddle_eye", ItemRarity.Tier.UNIQUE)
	var shot := rail.gun_data().damage * rail.damage_mult()
	var bolt := eye.gun_data().damage * eye.damage_mult()
	for id: StringName in [&"brick_soldier", &"brick_thrower", &"brick_hound"]:
		assert_between(_hits(id, shot), 1.5, 4.5, "%s: 레일건 몸통 2~4방" % id)
		assert_between(_hits(id, bolt), 3.0, 8.0, "%s: 볼트 소총 4~7발" % id)
	# 날아다니는 태엽 블록새는 맞히기 어려운 만큼 조금 무르다.
	assert_between(_hits(&"brick_bird", shot), 1.2, 3.0, "태엽 블록새: 레일건")
	assert_between(_hits(&"brick_bird", bolt), 2.5, 5.0, "태엽 블록새: 볼트 소총 3~5발")
	assert_between(_hits(&"brick_bit", shot), 1.0, 2.0, "꼬마 블록이(떼): 레일건 한두 방")
	# 강화 < 정예 < 보스, 희귀는 강화보다 단단하다.
	assert_gt(_hits(&"brick_tower", shot), _hits(&"brick_soldier", shot))
	assert_gt(_hits(&"brick_titan", shot), _hits(&"brick_tower", shot))
	assert_gt(_hits(&"rainbow_dragon", shot), _hits(&"brick_tower", shot))
	assert_gt(_hits(&"giant_reko", shot), _hits(&"brick_titan", shot) * 2.0, "보스")
	# 보스가 떨어뜨린 블록에서 깨어난 꼬마(Lv 109, 체력 55%)도 레일건 한두 방이다.
	var minion := EnemyLevel.hp_scale(GameDB.enemy(&"brick_bit").level, GiantReko.FIXED_LEVEL) * GiantReko.MINION_HP_MULT
	assert_between(_hits(&"brick_bit", shot, minion), 0.8, 2.0, "보스의 꼬마")


## 같은 족이나 닮은 종끼리도 모델·공격 구성이 다르다(색·능력치만 바꾼 종이 아니다, §14.1~14.2).
func test_species_differ() -> void:
	var ids := SPECIES
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a := GameDB.enemy(ids[i])
			var b := GameDB.enemy(ids[j])
			assert_ne(a.model_id, b.model_id, "%s/%s: 실루엣(모델)" % [a.id, b.id])
			var ids_a := a.attacks.map(func(x: EnemyAttackData) -> StringName: return x.id)
			var ids_b := b.attacks.map(func(x: EnemyAttackData) -> StringName: return x.id)
			assert_ne(ids_a, ids_b, "%s/%s: 패턴(공격)" % [a.id, b.id])
	# 약점 부위도 종마다 다르다.
	var weak_names := {}
	for id in SPECIES:
		var plan := ParegoSpecies.plan(id)
		var names: Array[String] = []
		for hb: Array in plan.hurtboxes:
			if int(hb[1]) == Hurtbox.Zone.WEAK_POINT:
				names.append(String(hb[3]))
		assert_false(names.is_empty(), "%s: 약점" % id)
		var key := ",".join(names)
		assert_false(weak_names.has(key), "%s: 다른 종과 약점이 다르다(%s)" % [id, key])
		weak_names[key] = true


func test_every_species_builds_body() -> void:
	for id in SPECIES:
		var e := world.spawn_species(id, Vector3(0, 0, -8), 0.0)
		await wait_physics_frames(2)
		assert_not_null(e.rig(), "%s: 절차적 모델" % id)
		assert_gt(SpeciesModels.template(e.data.model_id).vertex_count, 300, "%s: 모델 정점" % id)
		assert_true(_hurtbox(e, "*") != null, "%s: 피격 부위" % id)
		assert_true(e.get_node_or_null(^"CollisionShape3D") != null, "%s: 이동 충돌체" % id)
		var boss := e.data.threat_tier == EnemyData.ThreatTier.BOSS
		assert_eq(e.releases_aggro_by_distance(), not boss, "%s: 어그로 규칙(30걸음)" % id)
		e.queue_free()
		await wait_frames(1)


func test_species_fight_without_errors() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	world.bake()
	await wait_physics_frames(3)
	for id in SPECIES:
		var e := world.spawn_species(id, Vector3(4, 0, -9), 0.0)
		await wait_physics_frames(2)
		if e is GiantReko:
			(e as GiantReko).awaken(p)
		elif e is BrickTower:
			(e as BrickTower).wake(p)
		else:
			e.alert(p)
		await _hold(p, 180)
		assert_true(e.is_alive() or e.state == Enemy.State.DEAD)
		if e is GiantReko:
			(e as GiantReko).despawn_minions(false)
		e.queue_free()
		await wait_frames(2)


# --- 조립 병정: 흩어졌다 다시 조립 ---

func test_soldier_scatters_and_rebuilds_core_only() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var s := world.spawn_species(&"brick_soldier", Vector3(0, 0, -6), 0.0) as BrickSoldier
	await wait_physics_frames(3)
	s.alert(p)
	assert_false(s.core_exposed(), "처음에는 조립 핵이 숨어 있다")
	s._apply_damage(s.data.max_hp * 0.7, DamageInfo.create(1.0, DamageInfo.Kind.GUN, p), Hurtbox.Zone.NORMAL)
	assert_true(s.scattered, "체력 40% 아래에서 와르르 흩어진다")
	assert_true(s.core_exposed(), "조립 핵만 드러난다")
	var hp0 := s.hp
	assert_null(s.receive_hit(DamageInfo.create(50.0, DamageInfo.Kind.GUN, p), _hurtbox(s, "BodyHurtbox")), "다른 곳은 맞지 않는다")
	s._apply_damage(50.0, DamageInfo.create(50.0, DamageInfo.Kind.GUN, p), Hurtbox.Zone.NORMAL)
	assert_eq(s.hp, hp0, "피해 0")
	assert_true(await _hold_until(p, func() -> bool: return not s.scattered, int((BrickSoldier.SCATTER_TIME + 1.0) * 60.0)),
		"3초 뒤 다시 조립된다")
	assert_eq(s.rebuild_count, 1)
	assert_gt(s.hp, hp0, "체력이 조금 찬다")
	s._apply_damage(s.hp * 0.9, DamageInfo.create(1.0, DamageInfo.Kind.GUN, p), Hurtbox.Zone.NORMAL)
	assert_false(s.scattered, "흩어지는 것은 한 번뿐")


# --- 꼬마 블록이: 합체 → 합체 블록 거인, 거인은 꼬마를 던진다 ---

func test_bits_merge_into_titan_and_titan_tosses_bits() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	world.bake()
	var bits: Array[BrickBit] = []
	for k in 4:
		var b := world.spawn_species(&"brick_bit", Vector3(-3 + k * 2.0, 0, -10), 0.0) as BrickBit
		bits.append(b)
	await wait_physics_frames(3)
	for b in bits:
		b.alert(p)
	assert_false(bits[0].try_merge(), "싸운 지 얼마 안 되면 합체하지 않는다")
	assert_true(bits[0].try_merge(true), "셋 넘게 모이면 합체!")
	var got: Array[Enemy] = []
	bits[0].merged.connect(func(t: Enemy) -> void: got.append(t))
	assert_true(await _hold_until(p, func() -> bool: return not got.is_empty(), 120), "합체 블록 거인이 나온다")
	var titan: Enemy = got[0]
	assert_eq(titan.data.id, &"brick_titan")
	assert_eq(titan.data.threat_tier, EnemyData.ThreatTier.ELITE, "정예")
	for b in bits:
		assert_false(is_instance_valid(b) and not b.is_queued_for_deletion(), "꼬마들이 거인이 됐다")
	# 거인은 제 몸의 꼬마를 던진다(소환된 꼬마는 다시 합체하지 않는다, 셋까지).
	var bt := titan as BrickTitan
	var thrown := bt.spawn_tossed_bit(titan.global_position + Vector3(0, 0, 6))
	assert_not_null(thrown)
	assert_true(thrown.summoned, "던진 꼬마는 소환수")
	assert_false((thrown as BrickBit).try_merge(true), "던진 꼬마는 합체하지 않는다")
	for k in 4:
		bt.spawn_tossed_bit(titan.global_position + Vector3(k, 0, 6))
	assert_eq(bt.tossed_alive(), BrickTitan.MAX_TOSSED, "셋까지만")
	var seam := _hurtbox(titan, "SeamHurtbox")
	assert_eq(seam.zone, Hurtbox.Zone.WEAK_POINT, "등의 합체 이음새가 약점")
	assert_gt(titan.to_local(seam.global_position).z, 0.0, "등(뒤쪽)에 있다")


# --- 블록 투척꾼: 밟으면 아픈 블록 ---

func test_thrower_leaves_bricks_that_hurt_and_slow() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	world.bake()
	var t := world.spawn_species(&"brick_thrower", Vector3(0, 0, -12), 0.0) as BrickThrower
	await wait_physics_frames(3)
	assert_eq(_hurtbox(t, "BagHurtbox").zone, Hurtbox.Zone.WEAK_POINT, "등의 블록 가방이 약점")
	var sb := t.drop_step_brick(Vector3(0, 0.5, -3), ParegoKit.RED)
	assert_not_null(sb, "땅에 블록이 남는다")
	assert_eq(t.step_bricks.size(), 1)
	var hp0 := p.stats.hp
	p.global_position = Vector3(0, 0, -3)
	p.reset_physics_interpolation()
	await wait_physics_frames(4)
	assert_lt(p.stats.hp, hp0, "밟으면 아프다")
	assert_gt(p.status.get_buildup(StatusEffects.Type.CHILL), 0.0, "발이 굼떠진다(냉기)")
	assert_false(is_instance_valid(sb) and not sb.is_queued_for_deletion(), "밟힌 블록은 부서진다")
	# 거리를 둔다: 가까이 가면 물러난다.
	t.alert(p)
	p.global_position = t.global_position + Vector3(0, 0, 3)
	p.reset_physics_interpolation()
	var d0 := t.global_position.distance_to(p.global_position)
	await _hold(p, 40)
	assert_gt(t.global_position.distance_to(p.global_position), d0 + 0.5, "가까우면 뒤로 물러난다")


# --- 블록 멍멍이: 굴러 돌진, 부딪히면 어질어질 ---

func test_hound_roll_charge_crashes_into_wall() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	world.bake()
	var h := world.spawn_species(&"brick_hound", Vector3(0, 0, -12), 0.0) as BrickHound
	await wait_physics_frames(3)
	var roll := _attack(h, &"roll_charge")
	assert_false(roll.parryable, "굴러 돌진은 막을 수 없다")
	assert_gt(roll.wall_stun, 0.0, "벽에 부딪히면 어지러워한다")
	assert_eq(_hurtbox(h, "TailHurtbox").zone, Hurtbox.Zone.WEAK_POINT, "꼬리 끝 돌기가 약점")
	# 상대가 벽 뒤로 비키면 벽에 부딪혀 흐트러진다.
	world.add_box(Vector3(0, 1.0, -5.0), Vector3(6, 2, 0.6))
	h.alert(p)
	await wait_physics_frames(2)
	h._start_attack(roll)
	assert_true(await _hold_until(p, func() -> bool: return h.rolling, 120), "몸을 말아 구른다")
	assert_true(await _hold_until(p, func() -> bool: return h.crashes > 0, 180), "벽에 부딪혔다")
	assert_eq(h.state, Enemy.State.STUNNED, "어질어질")


# --- 태엽 블록새: 태엽이 풀리면 내려앉아 감는다 ---

func test_bird_flies_then_rewinds_on_ground() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	world.bake()
	var b := world.spawn_species(&"brick_bird", Vector3(0, 3, -10), 0.0) as BrickBird
	await wait_physics_frames(3)
	b.alert(p)
	await _hold(p, 60)
	assert_gt(b.global_position.y, 2.5, "높이 난다")
	assert_eq(_hurtbox(b, "KeyHurtbox").zone, Hurtbox.Zone.WEAK_POINT, "태엽 열쇠가 약점")
	b.wind_left = 0.05
	assert_true(await _hold_until(p, func() -> bool: return b.rewinding, 120), "태엽이 풀리면 내려앉는다")
	assert_false(b.flying)
	assert_false(b._try_start_attack(), "감는 동안은 공격하지 않는다")
	assert_true(await _hold_until(p, func() -> bool: return not b.rewinding, int((BrickBird.REWIND_TIME + 1.0) * 60.0)), "다 감으면 다시 난다")
	assert_true(b.flying)
	assert_near(b.wind_left, BrickBird.FLY_TIME, 0.5)


# --- 흔들 블록탑: 장식 탑인 척, 넘어지기, 주춧돌 ---

func test_tower_hides_as_decor_topples_and_exposes_base() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	world.bake()
	var t := world.spawn_species(&"brick_tower", Vector3(0, 0, -20), 0.0) as BrickTower
	await wait_physics_frames(3)
	assert_true(t.dormant, "장식 탑인 척 잠들어 있다")
	assert_true(t.hidden_from_hud(), "나침반·체력바에 없다")
	assert_false(t.shows_name_tag(), "이름표가 없다")
	assert_eq(t.display_label(), "알록달록 블록 탑")
	await _hold(p, 30)
	assert_true(t.dormant, "멀리 있으면 깨어나지 않는다")
	p.global_position = Vector3(0, 0, -20 + BrickTower.WAKE_RANGE - 1.5)
	p.reset_physics_interpolation()
	assert_true(await _hold_until(p, func() -> bool: return not t.dormant, 120), "가까이 가면 깨어난다")
	assert_false(t.base_exposed(), "서 있을 때는 주춧돌이 가려져 있다")
	# 와르르 넘어지기: 앞 띠 안의 상대가 깔린다(막을 수 없다).
	var top := _attack(t, &"topple")
	assert_false(top.parryable)
	t.rotation.y = atan2(-(p.global_position.x - t.global_position.x), -(p.global_position.z - t.global_position.z))
	var hp0 := p.stats.hp
	assert_true(t.topple(top), "앞에 선 상대가 깔린다")
	assert_lt(p.stats.hp, hp0)
	assert_true(t.toppled)
	assert_true(t.base_exposed(), "넘어지면 주춧돌(약점)이 드러난다")
	assert_true(await _hold_until(p, func() -> bool: return not t.toppled, int((BrickTower.LIE_TIME + BrickTower.REBUILD_TIME + 1.0) * 60.0)),
		"다시 쌓인다")
	assert_false(t.base_exposed())


# --- 무지개 블록 용: 숨결 동안 가슴 블록 ---

func test_rainbow_dragon_breath_exposes_gem() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	world.bake()
	var d := world.spawn_species(&"rainbow_dragon", Vector3(0, 0, -14), 0.0) as RainbowDragon
	await wait_physics_frames(3)
	assert_eq(d.data.appears, "day", "낮에만")
	assert_false(d.gem_exposed(), "가슴 블록은 숨어 있다")
	d.alert(p)
	await wait_physics_frames(2)
	d._start_attack(_attack(d, &"rainbow_breath"))
	await wait_physics_frames(3)
	assert_true(d.gem_exposed(), "숨을 들이쉬는 동안 가슴 블록이 드러난다")
	assert_true(await _hold_until(p, func() -> bool: return d.state != Enemy.State.ATTACK, 240), "숨결을 뿜었다")
	assert_true(d.gem_exposed(), "뿜은 뒤 잠깐 더 드러난다")
	await _hold(p, int((RainbowDragon.GEM_AFTER + 0.6) * 60.0))
	assert_false(d.gem_exposed(), "다시 숨는다")


func assert_between(x: float, lo: float, hi: float, message: String = "") -> void:
	assert_ge(x, lo, message)
	assert_le(x, hi, message)
