extends TestCase
## 3지역 써디 정글 몬스터: 데이터·몸·모델·드롭·카탈로그, 정글투숭이는 늘 짝(협공·분노), 종마다 다른 패턴과 약점
## (독개구리 울음주머니, 덩굴흉내 뱀·파리지옥의 위장, 표범의 그늘 숨기, 철갑충 뒤집힘, 거북 숨기),
## 보스가 부르는 정글 고블린(나무 가면·독 박·바람총·재주넘기)과 왕의 분신.

const SPECIES: Array[StringName] = [&"jungle_monkey", &"dart_frog", &"vine_snake", &"shadow_jaguar", &"great_beak",
	&"gulp_trap", &"rhino_beetle", &"moss_tortoise", &"beast_kingdom", &"jungle_goblin"]

var world: TestWorld


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_jungle_monsters.cfg")
	world = TestWorld.create(runner, 120.0)


func after_each() -> void:
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	TimeFx.reset()
	await wait_frames(2)
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_jungle_monsters.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func _hold(p: Player, frames: int) -> void:
	for i in frames:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp


# --- 등록 ---

func test_registration_data_and_catalog() -> void:
	for id in SPECIES:
		var data := GameDB.enemy(id)
		assert_not_null(data, "%s: 데이터" % id)
		assert_true(EnemyBody.has_plan(id), "%s: 몸 설계" % id)
		assert_eq(MonsterCatalog.region_of(data), RegionDB.JUNGLE, "%s: 사는 지역" % id)
		assert_true(ItemDB.DROPS.has(id), "%s: 재료 드롭" % id)
		assert_true(ItemDB.SILVER.has(id), "%s: 은화" % id)
		for d: Array in ItemDB.DROPS[id]:
			assert_true(ItemDB.has_item(d[0]), "%s: 재료 %s" % [id, d[0]])
		assert_ge(data.level, 37, "%s: 써디 정글 레벨대(Lv 37~48, 사장님 결정)" % id)
		assert_le(data.level, BeastKingdom.FIXED_LEVEL)
		assert_gt(data.level, GameDB.enemy(&"mummy_priest").level, "%s: 세디아의 가장 센 몬스터보다 높다" % id)
		assert_true(data.description.length() > 40, "%s: 도감 설명" % id)
	var prog := MonsterCatalog.region_progress(RegionDB.JUNGLE)
	assert_eq(int(prog[&"normal"].made), 8, "3지역 일반 8(정글투숭이 + 야외 6종 + 정글 고블린)")
	assert_eq(int(prog[&"rare"].made), 1, "3지역 희귀 1(이끼섬 거북)")
	assert_eq(int(prog[&"boss"].made), 1, "동물의 왕-국")
	assert_eq(GameDB.enemy(&"jungle_monkey").display_name, "정글투숭이", "사장님 지정 이름")
	assert_eq(GameDB.enemy(&"beast_kingdom").display_name, "동물의 왕-국", "사장님 지정 이름")
	assert_eq(GameDB.enemy(&"beast_kingdom").threat_tier, EnemyData.ThreatTier.BOSS)
	assert_eq(RegionDB.boss_of(RegionDB.JUNGLE), &"beast_kingdom")
	# 레벨 고정(사장님 결정, 처음 Lv 20 → 지금 Lv 50): 왕과 분신은 데이터가 Lv 50이다. 불려 온 밀림의 생물과 정글 고블린은
	# 개체만 Lv 50으로 맞춘다(정글 고블린의 데이터는 이 지역 몬스터 범위의 꼭대기 Lv 48, 덩굴 신전 둘레에 조금 나온다).
	for id: StringName in [&"beast_kingdom", &"beast_kingdom_clone"]:
		assert_eq(GameDB.enemy(id).level, 50, "%s: Lv 50" % id)
	assert_eq(GameDB.enemy(&"jungle_goblin").level, 48, "정글 고블린 데이터: Lv 48")
	assert_eq(GameDB.enemy(&"jungle_goblin").display_name, "정글 고블린")
	# 사장님 결정: 정글 고블린은 왕이 부를 때 말고는 덩굴 신전 둘레(ruins 구역)에만 조금 나온다.
	assert_eq(JungleSpecies.SUBJECTS.size(), 8)
	var goblin_groups := 0
	for spec: Array in JungleLayout.new().encounter_specs():
		for m: Array in spec[2]:
			if m[0] == &"jungle_goblin":
				goblin_groups += 1
	assert_gt(goblin_groups, 0, "신전 둘레에 정글 고블린 무리가 있다")
	for zone: StringName in JungleLayout.ZONE_TABLES:
		for row: Array in JungleLayout.ZONE_TABLES[zone]:
			for m: Array in row[0]:
				if zone != &"ruins":
					assert_ne(m[0], &"jungle_goblin", "신전 둘레 말고는 구역 표에 없다")
	# 희귀 몬스터의 이름 있는 무기는 처음 쓰러뜨리면 반드시 떨어진다.
	var first := WeaponDrops.roll(&"moss_tortoise", 1.0, true, RandomNumberGenerator.new())
	assert_eq(first.size(), 1)
	assert_eq(first[0].custom_name, "거북섬의 작살")


## 같은 족이나 닮은 종끼리도 모델·공격 구성이 다르다(색·능력치만 바꾼 종이 아니다, §14.1~14.2).
func test_species_differ_from_relatives() -> void:
	var pairs := [[&"gulp_trap", &"snap_vine"], [&"rhino_beetle", &"sand_scarab"], [&"shadow_jaguar", &"ash_wolf"],
		[&"great_beak", &"dune_vulture"], [&"dart_frog", &"bog_toad"], [&"vine_snake", &"mire_maw"],
		[&"jungle_monkey", &"goblin_scout"], [&"jungle_goblin", &"desert_goblin"], [&"jungle_goblin", &"goblin_thrower"],
		[&"jungle_goblin", &"goblin_gunner"], [&"jungle_goblin", &"goblin_scout"]]
	for pair: Array in pairs:
		var a := GameDB.enemy(pair[0])
		var b := GameDB.enemy(pair[1])
		assert_ne(a.model_id, b.model_id, "%s/%s: 실루엣(모델)" % pair)
		var ids_a := a.attacks.map(func(x: EnemyAttackData) -> StringName: return x.id)
		var ids_b := b.attacks.map(func(x: EnemyAttackData) -> StringName: return x.id)
		assert_ne(ids_a, ids_b, "%s/%s: 패턴" % pair)
	# 출현 조건도 고르다: 낮(개구리·새), 밤(표범), 한 자리(거북)
	assert_eq(GameDB.enemy(&"dart_frog").appears, "day")
	assert_eq(GameDB.enemy(&"great_beak").appears, "day")
	assert_eq(GameDB.enemy(&"shadow_jaguar").appears, "night")
	var tortoise := 0
	for spec: Array in JungleLayout.new().encounter_specs():
		for m: Array in spec[2]:
			if m[0] == &"moss_tortoise":
				tortoise += int(m[1])
				assert_lt(Vector2(float(spec[0]), float(spec[1])).distance_to(JungleLayout.falls_pool()), 50.0, "거북은 폭포 웅덩이 가에만")
	assert_eq(tortoise, 1, "이끼섬 거북은 한 마리")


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
		var e := world.spawn_species(id, Vector3(4, 0, -7), 0.0)
		await wait_physics_frames(2)
		if e is BeastKingdom:
			(e as BeastKingdom).awaken(p)
		else:
			e.alert(p)
		await _hold(p, 150)
		assert_true(e.is_alive() or e.state == Enemy.State.DEAD)
		if e is BeastKingdom:
			assert_eq((e as BeastKingdom).waves, 1, "보스가 깨어나 백성을 부른다")
			(e as BeastKingdom).despawn_minions(false)
		e.queue_free()
		await wait_frames(2)


# --- 정글투숭이: 무조건 둘 ---

func test_monkeys_always_come_in_pairs() -> void:
	# 지역의 모든 무리: 투숭이 수는 늘 짝수이고, 짝이 붙어 서게 퍼짐이 작다.
	var specs := JungleLayout.new().encounter_specs()
	var groups := 0
	for spec: Array in specs:
		var n := 0
		for m: Array in spec[2]:
			if m[0] == &"jungle_monkey":
				n += int(m[1])
		if n > 0:
			groups += 1
			assert_eq(n % 2, 0, "투숭이 무리는 짝수: %s" % [spec])
			assert_le(float((spec[3] as Dictionary).get("spread", 3.0)), 1.6, "짝이 붙어 선다")
	assert_gt(groups, 10, "투숭이 무리가 여럿")
	for zone: StringName in JungleLayout.ZONE_TABLES:
		for row: Array in JungleLayout.ZONE_TABLES[zone]:
			for m: Array in row[0]:
				if m[0] == &"jungle_monkey":
					assert_eq(int(m[1]) % 2, 0, "구역 표 %s도 짝수" % zone)
	# 실제 무리: 0-1, 2-3이 서로 짝이고 곁에 붙어 있다.
	var g := EncounterGroup.new()
	g.mix = [[&"jungle_monkey", 4]]
	g.spread = 1.6
	g.position = Vector3(0, 0, -10)
	world.root.add_child(g)
	await wait_physics_frames(4)
	assert_eq(g.members.size(), 4)
	for i in 4:
		var m := g.members[i] as JungleMonkey
		assert_not_null(m.partner, "짝이 있다")
		assert_eq(m.partner, g.members[i ^ 1], "무리 순서로 짝짓는다")
		assert_lt(m.global_position.distance_to(m.partner.global_position), 3.5, "짝 곁에 있다")


func test_monkey_pair_flanks_and_survivor_rages() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	world.bake()
	var g := EncounterGroup.new()
	g.mix = [[&"jungle_monkey", 2]]
	g.spread = 1.1
	g.position = Vector3(0, 0, -9)
	world.root.add_child(g)
	await wait_physics_frames(4)
	var a := g.members[0] as JungleMonkey
	var b := g.members[1] as JungleMonkey
	assert_eq(a.partner, b)
	# 하나를 건드리면 짝도 함께 싸움에 끌린다.
	TestWorld.aim_at(p, a.global_position + Vector3.UP)
	a.alert(p)
	await wait_physics_frames(2)
	assert_true(b.is_engaged(), "짝도 끌린다")
	# 협공: 하나는 미끼(앞), 하나는 뒤잡이. 뒤잡이는 플레이어 등 뒤로 돌아간다.
	await _hold(p, 200)
	assert_ne(a.is_bait(), b.is_bait(), "역할이 갈린다(미끼 하나, 뒤잡이 하나)")
	var flanker := a if not a.is_bait() else b
	assert_gt(flanker._view_angle(flanker), 70.0, "뒤잡이는 플레이어 시야 밖(옆·뒤)으로 돌아간다")
	# 등 뒤 덮치기는 등 뒤에서만, 미끼는 쓰지 않는다.
	var pounce: EnemyAttackData = null
	for at in a.data.attacks:
		if at.id == &"back_pounce":
			pounce = at
	assert_false(pounce.parryable, "등 뒤 덮치기는 막을 수 없다")
	var bait := a if a.is_bait() else b
	assert_false(bait._attack_allowed(pounce), "미끼는 덮치지 않는다")
	# 짝이 쓰러지면 남은 하나가 분노한다.
	var dmg := bait.damage_mult
	flanker._apply_damage(flanker.hp + 10.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, p), Hurtbox.Zone.NORMAL)
	await wait_physics_frames(2)
	assert_true(bait.enraged, "짝을 잃고 분노")
	assert_near(bait.damage_mult, dmg * JungleMonkey.RAGE_DAMAGE, 0.001, "피해가 커진다")
	assert_false(bait.has_partner())
	assert_true(bait.is_engaged(), "곧바로 덤빈다")


# --- 종별 패턴과 약점 ---

func _attack(e: Enemy, id: StringName) -> EnemyAttackData:
	for a in e.data.attacks:
		if a.id == id:
			return a
	return null


func test_frog_throat_is_weak_only_when_puffed() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var f := world.spawn_species(&"dart_frog", Vector3(0, 0, -8), 0.0) as DartFrog
	await wait_physics_frames(3)
	assert_false(f.throat_exposed(), "평소에는 울음주머니를 맞힐 수 없다")
	f.alert(p)
	await wait_physics_frames(2)
	f._start_attack(_attack(f, &"poison_spit"))
	await wait_physics_frames(2)
	assert_true(f.throat_exposed(), "독 점액을 뱉기 전에 부풀어 드러난다")
	assert_eq(f.data.poison_mult, 0.0, "독이 듣지 않는다")


func test_snake_and_trap_pretend_then_wake() -> void:
	var p := world.spawn_player(Vector3(0, 0, 20))
	var s := world.spawn_species(&"vine_snake", Vector3(-3, 0, 0), 0.0) as VineSnake
	var t := world.spawn_species(&"gulp_trap", Vector3(3, 0, 0), 0.0) as GulpTrap
	world.bake()
	await wait_physics_frames(10)
	assert_true(s.disguised and t.disguised, "덩굴·풀숲인 척한다")
	assert_eq(s.display_label(), "덩굴")
	assert_eq(t.display_label(), "풀숲")
	assert_false(s.shows_overhead_health() or t.shows_overhead_health(), "체력바가 없다")
	p.global_position = Vector3(3, 0, 2.2)
	p.reset_physics_interpolation()
	await _hold(p, 12)
	assert_false(t.disguised, "덫 곁을 밟으면 깨어난다")
	assert_true(s.disguised, "멀리 있는 뱀은 그대로")
	s.receive_hit(DamageInfo.create(5.0, DamageInfo.Kind.GUN, p), null)
	await wait_physics_frames(2)
	assert_false(s.disguised, "맞으면 뱀도 깨어난다")
	# 덫: 닫은 뒤 다시 벌리는 동안 속살(약점)이 드러난다.
	t._start_attack(_attack(t, &"trap_snap"))
	for i in 120:
		await wait_physics_frames(1)
		if t._attack_phase == Enemy.AttackPhase.RECOVERY:
			break
	assert_true(t.maw_exposed(), "덫을 다시 벌리는 동안 붉은 속살이 드러난다")


func test_jaguar_fades_and_cannot_be_hit() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var j := world.spawn_species(&"shadow_jaguar", Vector3(0, 0, -10), 0.0) as ShadowJaguar
	world.bake()
	await wait_physics_frames(3)
	j.alert(p)
	await wait_physics_frames(30)
	j._start_attack(_attack(j, &"fade"))
	for i in 60:
		await wait_physics_frames(1)
		if j.faded:
			break
	assert_true(j.faded, "그늘 속으로 사라진다")
	var hp := j.hp
	assert_null(j.receive_hit(DamageInfo.create(50.0, DamageInfo.Kind.GUN, p), null), "숨은 동안은 맞지 않는다")
	assert_eq(j.hp, hp)
	await _hold(p, int(ShadowJaguar.FADE_TIME * 60.0) + 30)
	assert_false(j.faded, "다시 나타난다")


func test_beetle_flips_on_crash_and_exposes_belly() -> void:
	var b := world.spawn_species(&"rhino_beetle", Vector3(0, 0, -6), 0.0) as RhinoBeetle
	await wait_physics_frames(3)
	var belly := b.find_children("BellyHurtbox", "Hurtbox", true, false)[0] as Hurtbox
	assert_false(belly.is_enabled(), "평소 배는 숨어 있다")
	b._crash(3.0)
	await wait_physics_frames(2)
	assert_true(b.flipped(), "부딪혀 뒤집혔다")
	assert_true(belly.is_enabled(), "배(약점)가 드러난다")
	var head := b.find_children("HeadHurtbox", "Hurtbox", true, false)[0] as Hurtbox
	assert_eq(head.zone, Hurtbox.Zone.ARMOR, "뿔 머리는 장갑")


func test_tortoise_withdraws_and_hides_head() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var t := world.spawn_species(&"moss_tortoise", Vector3(0, 0, -9), 0.0) as MossTortoise
	await wait_physics_frames(3)
	t.alert(p)
	t._set_hidden(true)
	await wait_physics_frames(2)
	var head := t.find_children("HeadHurtbox", "Hurtbox", true, false)[0] as Hurtbox
	assert_false(head.is_enabled(), "숨으면 머리를 맞힐 수 없다")
	var before := t.hp
	t._apply_damage(100.0, null, Hurtbox.Zone.NORMAL)
	assert_near(before - t.hp, 100.0 * MossTortoise.HIDE_DAMAGE_MULT, 0.5, "숨은 동안 받는 피해가 준다")
	assert_eq(t.data.threat_tier, EnemyData.ThreatTier.RARE, "희귀 몬스터")
	assert_not_null(t.rig().find_child("ShellGarden", true, false), "등딱지 위의 풀")


# --- 보스가 부르는 것: 정글 고블린, 왕의 분신 ---

func test_jungle_goblin_mask_gourd_blowgun_and_flip() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var g := world.spawn_species(&"jungle_goblin", Vector3(0, 0, -2.5), 0.0) as JungleGoblin
	world.bake()
	await wait_physics_frames(3)
	assert_not_null(g, "정글 고블린")
	# 실루엣: 나무 가면(장갑), 허리 뒤의 독 박(약점), 바람총
	var mask := g.find_children("MaskHurtbox", "Hurtbox", true, false)[0] as Hurtbox
	assert_eq(mask.zone, Hurtbox.Zone.ARMOR, "나무 가면은 장갑")
	assert_eq(mask.broken_zone, Hurtbox.Zone.WEAK_POINT, "가면을 부수면 맨얼굴이 약점")
	var gourd := g.find_children("GourdHurtbox", "Hurtbox", true, false)[0] as Hurtbox
	assert_eq(gourd.zone, Hurtbox.Zone.WEAK_POINT, "독 박이 약점")
	assert_gt(g.to_local(gourd.global_position).z, 0.1, "독 박은 등 뒤에 있다(옆·뒤로 돌아 노린다)")
	assert_not_null(g.find_child("Blowgun", true, false), "바람총")
	# 패턴: 독침 바람총(곧게 빠르게, 독), 독침 찌르기(막을 수 있다), 뒤로 재주넘기
	var dart := _attack(g, &"blow_dart")
	assert_eq(dart.kind, EnemyAttackData.Kind.PROJECTILE)
	assert_gt(dart.poison_buildup, 0.0, "독침")
	assert_gt(dart.projectile_speed, 25.0, "빠른 독침")
	assert_true(_attack(g, &"dart_stab").parryable, "찌르기는 막을 수 있다")
	assert_eq(g.data.burn_mult, 1.5, "잎 망토는 불에 약하다")
	assert_null(_attack(g, &"back_flip"), "재주넘기는 공격이 아니라 몸짓이다(전조 없음)")
	# 곁에 붙으면 뒤로 재주를 넘어 물러난다(재사용 대기가 있다).
	g.alert(p)
	var before := g.global_position.distance_to(p.global_position)
	for i in 60:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		if g.is_flipping():
			break
	assert_true(g.is_flipping(), "곁에 붙으면 재주를 넘는다")
	assert_true(g.telegraph_info().is_empty(), "재주넘기는 공격 전조가 없다")
	assert_false(g.start_flip(), "넘는 중에는 다시 넘지 않는다")
	await _hold(p, 40)
	assert_false(g.is_flipping())
	assert_gt(g.global_position.distance_to(p.global_position), before + 2.5, "뒤로 넘어 거리를 벌린다")
	assert_false(g.start_flip(), "재사용 대기")
	# 거리를 두고 싸운다(가까우면 물러난다).
	await _hold(p, 90)
	assert_gt(g.global_position.distance_to(p.global_position), 5.0, "사수처럼 거리를 둔다")


func test_beast_kingdom_clone_looks_like_king() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var c := world.spawn_species(&"beast_kingdom_clone", Vector3(0, 0, -9), 0.0) as BeastKingClone
	world.bake()
	await wait_physics_frames(3)
	assert_not_null(c, "분신")
	assert_false(c.data.in_catalog, "카탈로그에 세지 않는다")
	var king := GameDB.enemy(&"beast_kingdom")
	assert_lt(c.data.max_hp, king.max_hp * 0.2, "체력이 낮다")
	assert_ne(c.data.model_id, king.model_id, "따로 만든 작은 모델")
	# 본체를 닮았다: 같은 뼈대(뿔·왕부리새 머리·날개·뱀 꼬리·심장)를 가진다.
	for bone: StringName in [&"bird_head", &"wing_l", &"tail_head", &"head"]:
		assert_ne(c.rig().bone_global_position(bone), c.rig().global_position, "본체와 같은 부위: %s" % bone)
	var ids := c.data.attacks.map(func(x: EnemyAttackData) -> StringName: return x.id)
	for id: StringName in [&"lion_claw", &"horn_charge", &"serpent_tail"]:
		assert_true(ids.has(id), "본체의 공격 %s" % id)
	var heart := c.find_children("HeartHurtbox", "Hurtbox", true, false)[0] as Hurtbox
	assert_true(heart.is_enabled(), "심장이 늘 드러나 있다")
	assert_eq(heart.zone, Hurtbox.Zone.WEAK_POINT)
	assert_lt(SpeciesModels.template(c.data.model_id).custom_aabb.size.y, SpeciesModels.template(king.model_id).custom_aabb.size.y * 0.8,
		"본체보다 작다")
	c.alert(p)
	await _hold(p, 120)
	assert_true(c.is_alive() or c.state == Enemy.State.DEAD)
