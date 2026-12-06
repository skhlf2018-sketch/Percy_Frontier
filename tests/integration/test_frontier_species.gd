extends TestCase
## 새 종 10종(세디아: 보물상자 미믹·사막 고블린·모래 풍뎅이·석상 수호자·미라 사제·모래 도마뱀·사막 여우,
## 퍼시 외곽권: 그늘 올빼미·강 가재·덩굴 아귀꽃): 모델·약점·데이터·드롭과 종마다 다른 패턴,
## 그리고 야외 배치(지역 크기에 대한 비율 좌표)를 확인한다.

const SPECIES: Array[StringName] = [
	&"chest_mimic", &"desert_goblin", &"sand_scarab", &"stone_guardian", &"mummy_priest", &"sand_lizard", &"dune_fox",
	&"gloom_owl", &"river_crayfish", &"snap_vine",
]

var world: TestWorld


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_frontier_species.cfg")
	world = TestWorld.create(runner, 120.0)


func after_each() -> void:
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	TimeFx.reset()
	await wait_frames(2)
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_frontier_species.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func _hold(p: Player, frames: int) -> void:
	for i in frames:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp


func _attack(e: Enemy, id: StringName) -> EnemyAttackData:
	for a in e.data.attacks:
		if a.id == id:
			return a
	return null


func test_every_new_species_is_complete() -> void:
	for id in SPECIES:
		var e := world.spawn_species(id, Vector3(0, 0, -8), 0.0)
		await wait_physics_frames(2)
		assert_not_null(e.rig(), "%s: 절차적 모델" % id)
		var weak := false
		for hb in e.find_children("*", "Hurtbox", true, false):
			if (hb as Hurtbox).zone == Hurtbox.Zone.WEAK_POINT:
				weak = true
		assert_true(weak, "%s: 약점 부위" % id)
		assert_not_null(e.get_node_or_null(^"CollisionShape3D"), "%s: 이동 충돌체" % id)
		assert_true(e.data.in_catalog, "%s: 도감" % id)
		assert_true(ItemDB.DROPS.has(id), "%s: 재료 드롭" % id)
		assert_true(ItemDB.SILVER.has(id), "%s: 은화" % id)
		assert_ne(MonsterCatalog.region_of(e.data), &"", "%s: 사는 지역" % id)
		for d: Array in ItemDB.DROPS[id]:
			assert_true(ItemDB.has_item(d[0]), "%s: 재료 %s" % [id, d[0]])
		e.queue_free()
		await wait_frames(1)


func test_new_species_fight_without_errors() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	world.bake()
	await wait_physics_frames(3)
	for id in SPECIES:
		var e := world.spawn_species(id, Vector3(3, 0, -6), 0.0)
		await wait_physics_frames(2)
		if e.has_method("wake"):
			e.call("wake", p)
		else:
			e.alert(p)
		await _hold(p, 150)
		assert_true(e.is_alive() or e.state == Enemy.State.DEAD)
		e.queue_free()
		await wait_frames(2)


func test_desert_goblin_has_turban_scimitar_and_sand_toss() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var g := world.spawn_species(&"desert_goblin", Vector3(0, 0, -3.5), 0.0)
	await wait_physics_frames(3)
	assert_false(g.find_children("Scimitar", "", true, false).is_empty(), "곡도를 쥐었다")
	assert_ne(g.data.model_id, &"goblin_scout", "1지역 고블린과 다른 모습(터번)")
	g.target = p
	g._attack_dir = (p.global_position - g.global_position).normalized()
	var toss := _attack(g, &"sand_toss")
	assert_not_null(toss)
	assert_true(g._try_hit_target(toss), "모래 뿌리기가 닿는다")
	assert_true(p.status.is_snared(), "모래가 눈에 들어가 둔화")
	var whirl := _attack(g, &"whirl_slash")
	assert_eq(whirl.hit_angle_deg, 360.0, "회전 베기는 둘레를 벤다")
	assert_false(whirl.parryable, "회전 베기는 막을 수 없다")
	# 가끔 옆으로 구른다(밀림이 아니라 구르기 동작).
	var dg := g as DesertGoblin
	assert_true(dg.start_roll(Vector3(0, 0, 1)), "옆으로 구른다")
	assert_true(dg.is_rolling())
	assert_lt(dg.knockback_speed(), 0.01, "밀려나는 것이 아니다")


func test_chest_mimic_pretends_then_reveals_tongue() -> void:
	var p := world.spawn_player(Vector3(0, 0, 10))
	var m := world.spawn_species(&"chest_mimic", Vector3(0, 0, 0), 0.0) as ChestMimic
	await wait_physics_frames(5)
	var revealed: Array[Player] = []
	m.revealed.connect(func(who: Player) -> void: revealed.append(who))
	assert_true(m.disguised)
	assert_false(m._tongue.is_enabled(), "혀가 숨어 있다")
	TestWorld.aim_at(p, m.global_position + Vector3.UP * 0.5)
	await _hold(p, 20)
	assert_false(GameState.bestiary.is_discovered(&"chest_mimic"), "상자인 척할 때는 관찰되지 않는다")
	p.global_position = Vector3(0, 0, 2.8)
	p.reset_physics_interpolation()
	await _hold(p, 12)
	assert_false(m.disguised, "다가가면 깨어난다")
	assert_eq(revealed, [p] as Array[Player], "조우 신호(방이 문을 잠근다)")
	assert_true(m._tongue.is_enabled(), "혀(약점)가 드러난다")
	assert_eq(m._tongue.zone, Hurtbox.Zone.WEAK_POINT)


func test_stone_guardian_statue_and_core_exposure() -> void:
	var p := world.spawn_player(Vector3(0, 0, 12))
	var s := world.spawn_species(&"stone_guardian", Vector3(0, 0, 0), 0.0) as StoneGuardian
	world.bake()
	await _hold(p, 20)
	assert_true(s.dormant, "석상인 척한다")
	assert_false(s.core_exposed())
	p.global_position = Vector3(0, 0, 4.0)
	p.reset_physics_interpolation()
	await _hold(p, 10)
	assert_false(s.dormant, "가까이 가면 걸어 나온다")
	s._start_attack(_attack(s, &"quake_slam"))
	await _hold(p, 2)
	assert_true(s.core_exposed(), "땅 내리치기 전조(팔을 쳐들 때) 가슴의 청금석이 드러난다")


func test_sand_lizard_frill_is_weak_only_while_displaying() -> void:
	var p := world.spawn_player(Vector3(0, 0, 8))
	var l := world.spawn_species(&"sand_lizard", Vector3(0, 0, 0), PI) as SandLizard
	await wait_physics_frames(3)
	l.alert(p)
	var frill: Hurtbox = l.find_children("FrillHurtbox", "Hurtbox", true, false)[0]
	await wait_physics_frames(2)
	assert_false(frill.is_enabled(), "목도리를 접고 있으면 약점이 아니다")
	l._start_attack(_attack(l, &"frill_spit"))
	await wait_physics_frames(2)
	assert_true(frill.is_enabled(), "목도리를 펼치면 약점")


func test_dune_fox_hits_and_runs() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var f := world.spawn_species(&"dune_fox", Vector3(0, 0, -1.6), 0.0) as DuneFox
	world.bake()
	await wait_physics_frames(3)
	f.alert(p)
	f.target = p
	f._attack = _attack(f, &"nip")
	f._set_state(Enemy.State.ATTACK)
	f._end_attack(true)
	assert_gt(f._retreat_left, 0.0, "물고 나면 물러난다")
	var before := f.flat_distance_to(p.global_position)
	await _hold(p, 30)
	assert_gt(f.flat_distance_to(p.global_position), before + 0.8, "뒤로 물러났다")


func test_gloom_owl_dives_only_from_behind() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var o := world.spawn_species(&"gloom_owl", Vector3(0, 0, -5), 0.0) as GloomOwl
	await wait_physics_frames(3)
	o.target = p
	var dive := _attack(o, &"silent_dive")
	TestWorld.aim_at(p, o.global_position)
	assert_false(o._attack_allowed(dive), "마주 보고 있으면 덮치지 않는다")
	TestWorld.aim_at(p, p.global_position + Vector3(0, 1.5, 10))
	assert_true(o._attack_allowed(dive), "등을 보이면 내리꽂힌다")
	assert_true(o.flying, "날아다닌다")


func test_river_crayfish_guards_front_and_counters() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var c := world.spawn_species(&"river_crayfish", Vector3(0, 0, -4), 0.0) as RiverCrayfish
	await wait_physics_frames(3)
	c.alert(p)
	await wait_physics_frames(30)
	if c._attack:
		c._end_attack(false)
	c._set_state(Enemy.State.CHASE)
	# 플레이어(+Z 쪽)를 마주 본다.
	c.rotation.y = PI
	assert_true(c.guarding(), "정면이면 집게로 막는다")
	var claw: Hurtbox = c.find_children("ClawLHurtbox", "Hurtbox", true, false)[0]
	assert_eq(claw.zone, Hurtbox.Zone.ARMOR, "집게는 단단하다")
	c._cooldowns[&"pincer_snap"] = 5.0
	var r := c.receive_hit(DamageInfo.create(10.0, DamageInfo.Kind.GUN, p), claw)
	assert_not_null(r)
	assert_false(c._cooldowns.has(&"pincer_snap"), "막자마자 되받아친다(집게 찝기 준비)")
	var tail: Hurtbox = c.find_children("TailHurtbox", "Hurtbox", true, false)[0]
	assert_eq(tail.zone, Hurtbox.Zone.WEAK_POINT, "꼬리 마디가 약점")


func test_snap_vine_is_rooted_and_hides_as_flower() -> void:
	var p := world.spawn_player(Vector3(0, 0, 12))
	var v := world.spawn_species(&"snap_vine", Vector3(0, 0, 0), 0.0) as SnapVine
	world.bake()
	await _hold(p, 10)
	assert_true(v.disguised, "꽃인 척한다")
	var home := v.global_position
	p.global_position = Vector3(0, 0, 4.0)
	p.reset_physics_interpolation()
	await _hold(p, 120)
	assert_false(v.disguised, "가까이 오면 고개를 든다")
	assert_true(v.is_engaged())
	assert_lt(Vector2(v.global_position.x - home.x, v.global_position.z - home.z).length(), 0.3, "움직이지 못한다")
	assert_gt(_attack(v, &"vine_bite").reach, 4.0, "꽃머리가 멀리 닿는다")


func test_mummy_priest_calls_scarabs_and_heals_mummies() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var pr := world.spawn_species(&"mummy_priest", Vector3(0, 0, -10), 0.0) as MummyPriest
	var mummy := world.spawn_species(&"bandage_mummy", Vector3(3, 0, -10), 0.0)
	await wait_physics_frames(3)
	pr.target = p
	pr._call_scarabs()
	await wait_physics_frames(2)
	assert_eq(pr._alive_scarabs(), 2, "모래 풍뎅이 둘을 불러낸다")
	mummy.hp = mummy.data.max_hp * 0.3
	assert_eq(pr._hurt_mummy(), mummy, "다친 미라를 찾는다")
	pr._on_attack_active(_attack(pr, &"embalm"))
	assert_gt(mummy.hp, mummy.data.max_hp * 0.6, "방부의 기도로 치유한다")
	assert_eq(pr.data.threat_tier, EnemyData.ThreatTier.RARE, "희귀 몬스터")
	var first := WeaponDrops.roll(&"mummy_priest", 1.0, true, RandomNumberGenerator.new())
	assert_eq(first.size(), 1, "처음 쓰러뜨리면 이름 있는 무기")
	assert_eq(first[0].custom_name, "태양 사제의 빛")


# --- 야외 배치: 지역 크기에 대한 비율 좌표 ---

func test_extra_spawn_ratios_scale_with_region_size() -> void:
	assert_eq(ExtraSpawns.to_world(Vector2(0.5, -0.25), 160.0), Vector2(80, -40))
	assert_eq(ExtraSpawns.to_world(Vector2(0.5, -0.25), 160.0 * 2.83), Vector2(0.5, -0.25) * 160.0 * 2.83,
		"지역을 넓혀도 같은 비율 자리")
	var placed := {}
	for region_id: StringName in ExtraSpawns.SPAWNS:
		assert_true(RegionDB.has_region(region_id), "지역 id %s" % region_id)
		for spec: Array in ExtraSpawns.SPAWNS[region_id]:
			assert_between(float(spec[0]), -1.0, 1.0, "비율 x")
			assert_between(float(spec[1]), -1.0, 1.0, "비율 z")
			for m: Array in spec[2]:
				assert_true(EnemyBody.has_plan(m[0]), "종 %s" % m[0])
				placed[m[0]] = true
	# 미믹(피라미드 안 보물상자 방)을 뺀 새 종은 모두 야외 어딘가에 산다.
	for id in SPECIES:
		if id != &"chest_mimic":
			assert_true(placed.has(id), "%s의 야외 자리" % id)


## 처치·드롭의 주인(멀티플레이 대비): 쓰러뜨린 플레이어가 주인으로 적히고, 주인이 아니면 보이지도 주워지지도 않는다.
func test_drops_carry_owner_for_future_multiplayer() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var e := world.spawn_species(&"desert_goblin", Vector3(0, 0, -3), 0.0)
	await wait_physics_frames(3)
	e.receive_hit(DamageInfo.create(e.hp * 4.0, DamageInfo.Kind.GUN, p), null)
	await wait_frames(2)
	assert_eq(e.killed_by, p, "쓰러뜨린 플레이어")
	var mine := 0
	for n in runner.get_tree().get_nodes_in_group(&"pickups"):
		var pk := n as Pickup
		if pk.global_position.distance_to(e.global_position) < 3.0:
			assert_eq(pk.loot_owner, p.loot_owner_id(), "드롭의 주인")
			assert_true(pk.is_for(p))
			mine += 1
	assert_gt(mine, 0, "은화가 떨어졌다")
	# 다른 사람의 전리품(멀티플레이가 되면 생긴다)은 보이지도 주워지지도 않는다.
	var other := WeaponPickup.drop(p, WeaponItem.create(&"hand_axe"), p.global_position + Vector3(1.5, 0, 0))
	other.loot_owner = &"someone_else"
	await wait_frames(2)
	assert_false(other.visible, "남의 무기는 보이지 않는다")
	assert_ne(other.get_block_reason(p), "", "남의 무기는 주울 수 없다")
	var bag := GameState.bag.size()
	other.interact(p)
	assert_eq(GameState.bag.size(), bag)
	other.queue_free()


## 지역이 시작할 때 비율 좌표가 실제 자리로 바뀌어 무리가 생기고, 휴식·사망 규칙(GameWorld)에 들어간다.
func test_extra_spawns_built_in_field_and_desert() -> void:
	GameState.record_boss(&"mire_maw", "defeated")
	var g: Game = load("res://src/main/game.tscn").instantiate()
	g.mode = Game.Mode.FIELD
	runner.add_child(g)
	await wait_physics_frames(6)
	GameState.record_boss(&"mire_maw", "defeated")
	for step in 2:
		var region: RegionWorld = g.region
		var es := region.extra_spawns
		assert_not_null(es, "%s: 새 종 무리" % region.region_id())
		assert_eq(es.groups.size(), (ExtraSpawns.SPAWNS[region.region_id()] as Array).size())
		var half := region.map_half_size()
		for i in es.groups.size():
			var grp := es.groups[i]
			var p2 := Vector2(grp.global_position.x, grp.global_position.z)
			var spec: Array = ExtraSpawns.SPAWNS[region.region_id()][i]
			var want := ExtraSpawns.to_world(Vector2(float(spec[0]), float(spec[1])), half)
			assert_lt(p2.distance_to(want), 27.0, "비율 자리 근처(%s)" % grp.name)
			assert_true(region.is_spawnable(p2), "물속이 아니다(%s)" % grp.name)
			assert_true(region.encounters.has(grp), "휴식·사망 규칙에 들어간다")
		if step == 0:
			g.change_region(RegionDB.SEDIA)
			await wait_physics_frames(8)
	g.queue_free()
	await wait_frames(2)


func assert_between(v: float, lo: float, hi: float, message: String = "") -> void:
	assert_ge(v, lo, message)
	assert_le(v, hi, message)
