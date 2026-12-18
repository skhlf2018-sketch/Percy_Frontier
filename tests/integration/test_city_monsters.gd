extends TestCase
## 4지역 포르스 시티 로봇: 데이터·몸·모델·드롭·카탈로그, 종마다 다른 패턴과 약점
## (오류 로봇의 끊김 이동, 로봇 거미의 전기 거미줄, 감시 드론의 경보, 파수 포탑의 숨기·세 발 끊어 쏘기, 경비 로봇의 방패,
## 고철 거인의 자석 코어, 황금 배달 로봇의 도주·과열), 그리고 전투를 해도 에러가 없는지.

const SPECIES: Array[StringName] = [&"glitch_robot", &"robot_spider", &"patrol_drone", &"sentry_turret", &"guard_robot",
	&"scrap_golem", &"gold_courier", &"ruined_robot"]

var world: TestWorld


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_city_monsters.cfg")
	world = TestWorld.create(runner, 120.0)


func after_each() -> void:
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	TimeFx.reset()
	await wait_frames(2)
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_city_monsters.cfg"))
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


# --- 등록 ---

func test_registration_data_and_catalog() -> void:
	for id in SPECIES:
		var data := GameDB.enemy(id)
		assert_not_null(data, "%s: 데이터" % id)
		assert_true(EnemyBody.has_plan(id), "%s: 몸 설계" % id)
		assert_eq(MonsterCatalog.region_of(data), RegionDB.CITY, "%s: 사는 지역" % id)
		assert_true(ItemDB.DROPS.has(id), "%s: 재료 드롭" % id)
		assert_true(ItemDB.SILVER.has(id), "%s: 은화" % id)
		for d: Array in ItemDB.DROPS[id]:
			assert_true(ItemDB.has_item(d[0]), "%s: 재료 %s" % [id, d[0]])
		assert_ge(data.level, 45, "%s: 포르스 시티 레벨대(Lv 45~73, 사장님 결정)" % id)
		assert_le(data.level, 80)
		assert_gt(data.level, GameDB.enemy(&"dart_frog").level, "%s: 써디 정글의 가장 약한 종보다 높다" % id)
		assert_true(data.description.length() > 40, "%s: 도감 설명" % id)
	# 일반·강화·정예·희귀가 섞여 있다.
	var tiers := {}
	for id in CitySpecies.OUTDOOR:
		tiers[GameDB.enemy(id).threat_tier] = true
	for t: int in [EnemyData.ThreatTier.NORMAL, EnemyData.ThreatTier.ENHANCED, EnemyData.ThreatTier.ELITE, EnemyData.ThreatTier.RARE]:
		assert_true(tiers.has(t), "위협 등급 %s" % EnemyData.TIER_NAMES[t])
	assert_eq(GameDB.enemy(&"gold_courier").appears, "night", "황금 배달 로봇은 밤에만")
	# 재료 값은 14등급 규칙에 맞는다(값으로 등급이 정해진다).
	for id: StringName in CityItems.ITEMS:
		var t := ItemDB.tier_of(id)
		var r := ItemRarity.material_value_range(t)
		assert_ge(ItemDB.value_of(id), r[0], "%s 값과 등급" % id)
	assert_true(ItemDB.is_trophy(&"golden_parcel"), "희귀 로봇의 증표")
	assert_true(ItemDB.is_core(&"ruin_core"), "보스 핵")
	assert_ge(ItemDB.tier_of(&"ruin_core"), ItemRarity.Tier.MYTHIC, "보스 핵은 신화 이상")
	# 희귀 몬스터의 이름 있는 무기는 처음 쓰러뜨리면 반드시 떨어진다.
	var first := WeaponDrops.roll(&"gold_courier", 1.0, true, RandomNumberGenerator.new())
	assert_eq(first.size(), 1)
	assert_eq(first[0].custom_name, "번개 배송")
	assert_eq(first[0].rarity, ItemRarity.Tier.MYTHIC, "들고 오는 유니크(×6)를 생각해 신화(×4.2)")
	assert_eq(WeaponDrops.boss_first_kill(&"ruined_robot").custom_name, "파멸의 레일건")
	# 사장님 결정: 보스 보상 무기는 전설~유니크 가운데 하나로 나온다.
	for i in 40:
		var r := WeaponDrops.boss_first_kill(&"ruined_robot").rarity
		assert_true(r >= ItemRarity.Tier.LEGENDARY and r <= ItemRarity.Tier.UNIQUE, "전설~유니크")
	var stored := CityDrops.boss_stored(&"ruined_robot")
	assert_true(stored.rarity >= ItemRarity.Tier.LEGENDARY and stored.rarity <= ItemRarity.Tier.UNIQUE, "전설~유니크")
	# 같은 유니크끼리 견주면 가벼운 도검이라 대도보다 약하다(더 빠르다): 강공격이 그 55% 이상.
	var blade := WeaponDrops.named_item(&"stopped_heart_blade", ItemRarity.Tier.UNIQUE)
	# 들고 오는 「짐승왕의 송곳니」(유니크 대도)와 견줄 만하다: 강공격이 그 90% 이상.
	var fang := WeaponDrops.named_item(&"beast_king_fang", ItemRarity.Tier.UNIQUE)
	assert_ge(blade.melee_data().heavy_damage * blade.damage_mult(), fang.melee_data().heavy_damage * fang.damage_mult() * 0.55)
	assert_true(WeaponDrops.sources_of(&"sniper_l14").has(&"ruined_robot"), "얻는 곳에 보스가 적힌다")
	assert_true(WeaponDrops.sources_of(&"energy_re2").has(&"patrol_drone"))


## 몸통 한 방 피해로 쓰러뜨리는 데 드는 방 수(방어를 뺀 값)
func _hits(id: StringName, one_hit: float, hp_mult: float = 1.0) -> float:
	var d := GameDB.enemy(id)
	# 기준 체력(사장님 배율 EnemyPower.HP_MULT를 곱하기 전)으로 본다 — 지역 체력 곡선 점검이고, 게임 안에서는 배율만큼(2배) 더 맞아야 한다.
	return d.max_hp / EnemyPower.HP_MULT * hp_mult / (one_hit * (1.0 - d.defense))


## 체력은 등급 피해 배수를 생각해 정했다: 여기 오는 플레이어는 앞 보스들의 유니크 무기(×6)를 들고 온다.
## 일반 몬스터는 그런 유니크 무기로 몸통 3~4방쯤(떼로 오는 거미는 2~3방, 날아다니는 드론은 권총으로 4방쯤).
func test_hp_fits_unique_weapons_brought_in() -> void:
	var eye := WeaponDrops.named_item(&"riddle_eye", ItemRarity.Tier.UNIQUE)   # 스핑크스 첫 처치: 유니크 볼트 소총
	var fang := WeaponDrops.named_item(&"beast_king_fang", ItemRarity.Tier.UNIQUE)   # 동물의 왕-국 첫 처치: 유니크 대도
	var awl := WeaponDrops.named_item(&"maw_awl", ItemRarity.Tier.UNIQUE)   # 늪턱 구렁 첫 처치: 유니크 권총
	assert_eq(eye.rarity, ItemRarity.Tier.UNIQUE)
	var bolt := eye.gun_data().damage * eye.damage_mult()
	var light := fang.melee_data().light_damage * fang.damage_mult()
	var pistol := awl.gun_data().damage * awl.damage_mult()
	assert_between(_hits(&"glitch_robot", bolt), 3.0, 4.0, "오류 로봇: 볼트 소총 3~4발")
	assert_between(_hits(&"glitch_robot", light), 3.0, 5.0, "오류 로봇: 대도 약공격 3~5번")
	assert_between(_hits(&"sentry_turret", bolt), 3.0, 4.5, "파수 포탑(몸통)")
	assert_between(_hits(&"robot_spider", bolt), 2.0, 3.5, "로봇 거미(셋씩 떼)")
	assert_between(_hits(&"patrol_drone", pistol), 3.0, 5.0, "감시 드론: 권총 3~5발")
	# 강화 < 정예 < 희귀 순으로 단단하고, 일반의 두 배가 넘는다.
	assert_gt(_hits(&"guard_robot", bolt), _hits(&"glitch_robot", bolt) * 2.0)
	assert_gt(_hits(&"scrap_golem", bolt), _hits(&"guard_robot", bolt))
	assert_gt(_hits(&"gold_courier", bolt), _hits(&"guard_robot", bolt))
	# 「파멸된 로봇」이 부르는 로봇(Lv 80, 체력 60%)도 유니크로 3~4방쯤이다.
	var glitch_minion := EnemyLevel.hp_scale(GameDB.enemy(&"glitch_robot").level, RuinedRobot.FIXED_LEVEL) * RuinedRobot.SUMMON_HP_MULT
	var spider_minion := EnemyLevel.hp_scale(GameDB.enemy(&"robot_spider").level, RuinedRobot.FIXED_LEVEL) * RuinedRobot.SUMMON_HP_MULT
	assert_between(_hits(&"glitch_robot", bolt, glitch_minion), 3.0, 4.5, "부른 오류 로봇")
	assert_between(_hits(&"robot_spider", bolt, spider_minion), 2.0, 3.5, "부른 로봇 거미")


## 같은 족이나 닮은 종끼리도 모델·공격 구성이 다르다(색·능력치만 바꾼 종이 아니다, §14.1~14.2).
func test_species_differ() -> void:
	var ids := CitySpecies.OUTDOOR
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a := GameDB.enemy(ids[i])
			var b := GameDB.enemy(ids[j])
			assert_ne(a.model_id, b.model_id, "%s/%s: 실루엣(모델)" % [a.id, b.id])
			var ids_a := a.attacks.map(func(x: EnemyAttackData) -> StringName: return x.id)
			var ids_b := b.attacks.map(func(x: EnemyAttackData) -> StringName: return x.id)
			assert_ne(ids_a, ids_b, "%s/%s: 패턴(공격)" % [a.id, b.id])


func test_every_species_builds_body() -> void:
	for id in SPECIES:
		var e := world.spawn_species(id, Vector3(0, 0, -8), 0.0)
		await wait_physics_frames(2)
		assert_not_null(e.rig(), "%s: 절차적 모델" % id)
		assert_gt(SpeciesModels.template(e.data.model_id).vertex_count, 300, "%s: 모델 정점" % id)
		var weak := false
		for hb in e.find_children("*", "Hurtbox", true, false):
			if (hb as Hurtbox).zone == Hurtbox.Zone.WEAK_POINT:
				weak = true
		assert_true(weak, "%s: 약점 부위" % id)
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
		if e is RuinedRobot:
			(e as RuinedRobot).awaken(p)
		elif e is SentryTurret:
			(e as SentryTurret).wake(p)
		else:
			e.alert(p)
		await _hold(p, 180)
		assert_true(e.is_alive() or e.state == Enemy.State.DEAD)
		if e is RuinedRobot:
			(e as RuinedRobot).despawn_minions(false)
		e.queue_free()
		await wait_frames(2)


# --- 「오)?,<류]난 로#@봇」 ---

func test_glitch_robot_name_and_glitch_moves() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	world.bake()
	var e := world.spawn_species(&"glitch_robot", Vector3(0, 0, -16), 0.0) as GlitchRobot
	await wait_physics_frames(3)
	assert_true(e.display_label().begins_with("오)?,<류]난 로#@봇"), "깨진 글자 이름 그대로: %s" % e.display_label())
	# 끊김 이동: 상대 쪽으로 몇 걸음 순간이동한다(벽이 없으면).
	e.alert(p)
	await wait_physics_frames(2)
	var before := e.global_position
	assert_true(e.glitch_step(), "끊겨 순간이동한다")
	var moved := Vector2(e.global_position.x - before.x, e.global_position.z - before.z).length()
	assert_between(moved, GlitchRobot.BLINK_DIST.x * 0.5, GlitchRobot.BLINK_DIST.y + 1.0, "몇 걸음(%.1fm)" % moved)
	assert_lt(e.global_position.distance_to(p.global_position), before.distance_to(p.global_position), "상대 쪽으로")
	# 벽 너머로는 순간이동하지 않는다.
	var e2 := world.spawn_species(&"glitch_robot", Vector3(10, 0, -16), 0.0) as GlitchRobot
	world.add_box(Vector3(10, 1.5, -13.5), Vector3(6, 3, 0.5))
	await wait_physics_frames(3)
	e2.target = p
	var p2 := Vector3(10, 0, -6)
	p.global_position = p2
	p.reset_physics_interpolation()
	await wait_physics_frames(2)
	var at := e2.global_position
	e2.glitch_step()
	assert_true(e2.global_position.z <= -13.4 or e2.global_position.distance_to(at) < 0.01, "벽을 뚫고 가지 않는다")
	# 지지직 순간 베기: 멀리서 전조 뒤 바로 앞에 나타나 벤다(막을 수 없다).
	p.global_position = Vector3(0, 0, 0)
	p.reset_physics_interpolation()
	e.global_position = Vector3(0, 0, -7)
	e.reset_physics_interpolation()
	await wait_physics_frames(2)
	var slash: EnemyAttackData = null
	for a in e.data.attacks:
		if a.id == &"glitch_slash":
			slash = a
	assert_false(slash.parryable, "순간 베기는 막을 수 없다")
	var hp0 := p.stats.hp
	e._start_attack(slash)
	await wait_seconds(slash.windup * 1.6 + 0.2)
	assert_lt(e.global_position.distance_to(p.global_position), 2.6, "상대 바로 앞에 나타났다")
	assert_lt(p.stats.hp, hp0, "베였다")


# --- 로봇 거미 ---

func test_robot_spider_web_and_battery_weakpoint() -> void:
	var e := world.spawn_species(&"robot_spider", Vector3(0, 0, -8), 0.0)
	await wait_physics_frames(2)
	assert_true(e is CaveSpider, "거미처럼 거미줄을 쏘고 뛰어 문다")
	var web: EnemyAttackData = null
	for a in e.data.attacks:
		if a.id == &"web_shot":
			web = a
	assert_gt(web.chill_buildup, 0.0, "굼뜸")
	assert_gt(web.shock_buildup, 0.0, "동굴 거미와 달리 감전이 쌓인다")
	var battery: Hurtbox = null
	for hb in e.find_children("BatteryHurtbox", "Hurtbox", true, false):
		battery = hb
	assert_not_null(battery)
	assert_eq(battery.zone, Hurtbox.Zone.WEAK_POINT)
	assert_gt(battery.global_position.y, e.global_position.y + 0.5, "등 위에 있다")


# --- 감시 드론 ---

func test_patrol_drone_flies_and_alarm_calls_robots() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	world.bake()
	var d := world.spawn_species(&"patrol_drone", Vector3(0, 0, -10), 0.0) as PatrolDrone
	var others: Array[Enemy] = []
	for k in 3:
		others.append(world.spawn_species(&"glitch_robot", Vector3(-12 + k * 4, 0, -24), 0.0))
	await wait_physics_frames(30)
	assert_true(d.flying, "날아다닌다")
	assert_gt(d.global_position.y, 2.5, "공중에 떠 있다")
	for o in others:
		assert_false(o.is_engaged(), "아직 아무도 모른다")
	d.alert(p)
	var n := d.sound_alarm()
	assert_ge(n, 3, "경보가 둘레의 로봇을 깨운다")
	for o in others:
		assert_eq(o.target, p, "로봇이 상대에게 온다")
	var laser: EnemyAttackData = null
	for a in d.data.attacks:
		if a.id == &"laser_shot":
			laser = a
	assert_eq(laser.kind, EnemyAttackData.Kind.SHOT, "조준선 전조 뒤 레이저")


# --- 파수 포탑 ---

func test_sentry_turret_hides_rises_and_bursts() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	world.bake()
	var t := world.spawn_species(&"sentry_turret", Vector3(0, 0, -24), 0.0) as SentryTurret
	await wait_physics_frames(10)
	assert_true(t.hidden, "덮개 속에 숨어 있다")
	assert_false(t.shows_name_tag(), "이름표가 없다")
	assert_eq(t.display_label(), "길바닥 덮개")
	assert_false(t.is_raised())
	p.global_position = Vector3(0, 0, -24 + SentryTurret.WAKE_RANGE - 2.0)
	p.reset_physics_interpolation()
	assert_true(await _hold_until(p, func() -> bool: return t.is_raised(), 120), "가까이 오면 솟아오른다")
	assert_false(t.hidden)
	var burst: EnemyAttackData = null
	for a in t.data.attacks:
		if a.id == &"burst_fire":
			burst = a
	var hp0 := p.stats.hp
	TestWorld.aim_at(p, t.global_position)
	t._aim_point = p.get_chest_position()
	t._fire_shot(burst)
	await wait_physics_frames(int(SentryTurret.BURST_GAP * 60.0 * 3.0) + 4)
	assert_lt(p.stats.hp, hp0 - burst.damage * 1.5, "세 발 끊어 쏘기(같은 선)")
	# 앞 덮개는 장갑, 등의 냉각 핀은 약점
	var fins: Hurtbox = null
	var shield: Hurtbox = null
	for hb in t.find_children("*", "Hurtbox", true, false):
		if hb.name == "FinsHurtbox":
			fins = hb
		elif hb.name == "ShieldHurtbox":
			shield = hb
	assert_eq(fins.zone, Hurtbox.Zone.WEAK_POINT)
	assert_eq(shield.zone, Hurtbox.Zone.ARMOR)
	var front := -t.global_basis.z
	assert_gt((shield.global_position - t.global_position).dot(front), 0.0, "덮개는 앞")
	assert_lt((fins.global_position - t.global_position).dot(front), 0.0, "냉각 핀은 뒤")


# --- 경비 로봇 ---

func test_guard_robot_shield_and_backup_call() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	world.bake()
	var g := world.spawn_species(&"guard_robot", Vector3(0, 0, -10), 0.0) as GuardRobot
	var buddy := world.spawn_species(&"robot_spider", Vector3(8, 0, -14), 0.0)
	await wait_physics_frames(3)
	var shield: Hurtbox = null
	var battery: Hurtbox = null
	for hb in g.find_children("*", "Hurtbox", true, false):
		if hb.name == "ShieldHurtbox":
			shield = hb
		elif hb.name == "BatteryHurtbox":
			battery = hb
	assert_eq(shield.zone, Hurtbox.Zone.ARMOR, "방패는 장갑")
	assert_eq(battery.zone, Hurtbox.Zone.WEAK_POINT, "등 배터리는 약점")
	var front := -g.global_basis.z
	assert_lt((battery.global_position - g.global_position).dot(front), 0.0, "배터리는 등에")
	g.alert(p)
	assert_ge(g.call_backup(), 1, "「정지!」 경고로 둘레의 로봇을 부른다")
	assert_eq(buddy.target, p)
	var charge: EnemyAttackData = null
	for a in g.data.attacks:
		if a.id == &"shield_charge":
			charge = a
	assert_gt(charge.wall_stun, 0.0, "방패 돌진은 벽에 부딪히면 멈춘다")


# --- 고철 거인 ---

func test_scrap_golem_core_exposed_by_pull() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	world.bake()
	var gm := world.spawn_species(&"scrap_golem", Vector3(0, 0, -12), 0.0) as ScrapGolem
	await wait_physics_frames(3)
	assert_false(gm.core_exposed(), "평소에는 코어가 고철에 덮여 있다")
	gm.alert(p)
	await wait_physics_frames(2)
	var pull: EnemyAttackData = null
	for a in gm.data.attacks:
		if a.id == &"magnet_pull":
			pull = a
	assert_lt(pull.knockback, 0.0, "끌어당긴다")
	gm._start_attack(pull)
	await wait_physics_frames(3)
	assert_true(gm.core_exposed(), "끌어당기는 동안 자석 코어가 드러난다")
	var d0 := Vector2(p.global_position.x, p.global_position.z).distance_to(Vector2(gm.global_position.x, gm.global_position.z))
	await _hold(p, int((pull.windup * 1.6 + pull.active_time) * 60.0) + 10)
	var d1 := Vector2(p.global_position.x, p.global_position.z).distance_to(Vector2(gm.global_position.x, gm.global_position.z))
	assert_lt(d1, d0 - 1.0, "자석에 끌려왔다(%.1f → %.1f)" % [d0, d1])


# --- 황금 배달 로봇 ---

func test_gold_courier_flees_and_overheats() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	world.bake()
	var c := world.spawn_species(&"gold_courier", Vector3(0, 0, -8), 0.0) as GoldCourier
	await wait_physics_frames(3)
	c.alert(p)
	var d0 := c.flat_distance_to(p.global_position)
	await _hold(p, 120)
	assert_gt(c.flat_distance_to(p.global_position), d0 + 2.0, "도망친다")
	assert_false(c.cargo_exposed(), "달리는 동안 짐칸은 닫혀 있다")
	c.overheat()
	await wait_physics_frames(2)
	assert_true(c.overheated)
	assert_true(c.cargo_exposed(), "과열되면 짐칸(약점)이 열린다")
	await wait_seconds(GoldCourier.OVERHEAT_TIME + 0.3)
	assert_false(c.overheated, "식으면 다시 달린다")
	assert_false(c.cargo_exposed())


func assert_between(x: float, lo: float, hi: float, message: String = "") -> void:
	assert_ge(x, lo, message)
	assert_le(x, hi, message)
