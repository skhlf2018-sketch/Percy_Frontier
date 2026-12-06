extends TestCase
## 수석 고장 수정(사장님 지시) — 시험 세계에서 확인한다.
## - 밀림(넉백)이 프레임마다 쌓이지 않는다(맞은 사막 고블린이 옆으로 수십 m 미끄러져 날아가던 버그).
## - 사막 고블린: 맞은 탄의 피해는 그대로 들어가고, 가끔 옆으로 짧게(약 2m) 구른다.
## - 공중에서 쓰러진 날짐승의 전리품(무기·은화·재료)과 시체가 땅에 놓인다. 낮은 천장 위로 올라가 놓이지 않는다.
## - 보물상자 미믹: 상자인 척하는 동안 HUD에 아무것도 드러나지 않고, 깨어난 뒤에도 이름표 없이 체력바만 보인다.
##   깨어나면 실제로 플레이어를 물고(덥석 물기) 혀로 휘감는다(붙은 채로도 문다).

const RABBIT := preload("res://src/enemies/killer_rabbit.tscn")

var world: TestWorld


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_combat_fixes.cfg")
	world = TestWorld.create(runner, 120.0)


func after_each() -> void:
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	for n in runner.get_tree().get_nodes_in_group(&"pickups"):
		n.queue_free()
	for n in runner.get_tree().root.find_children("WeaponPickup_*", "", true, false):
		n.queue_free()
	TimeFx.reset()
	await wait_frames(2)
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_combat_fixes.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


# --- 밀림 ---

func test_knockback_does_not_pile_up_into_a_long_slide() -> void:
	world.spawn_player(Vector3(0, 0, 30))
	var r := world.spawn(RABBIT, Vector3(0, 0, 0), 0.0)
	world.bake()
	await wait_physics_frames(10)
	var start := r.global_position
	# 플레이어가 아닌 것의 큰 밀림(쫓아오지 않게 플레이어 공격이 아닌 피해로 민다)
	var info := DamageInfo.create(0.0, DamageInfo.Kind.ENEMY_MELEE, null)
	info.knockback = 6.0
	info.direction = Vector3.RIGHT
	r.receive_hit(info, null)
	var top := 0.0
	for i in 60:
		await wait_physics_frames(1)
		top = maxf(top, Vector2(r.velocity.x, r.velocity.z).length())
	var moved := _flat(r.global_position).distance_to(_flat(start))
	assert_lt(top, 10.0, "밀리는 속도가 쌓이지 않는다(최고 %.1f m/s)" % top)
	assert_lt(moved, 2.0, "한 번 밀리면 1m 남짓만 밀린다(%.2f m)" % moved)
	assert_gt(moved, 0.3, "밀리기는 한다")


func test_desert_goblin_shot_takes_damage_and_rolls_only_briefly() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var g := world.spawn_species(&"desert_goblin", Vector3(0, 0, -8), 0.0) as DesertGoblin
	world.bake()
	await wait_physics_frames(10)
	g.alert(p)
	await wait_physics_frames(30)
	var body: Hurtbox = null
	for hb in g.find_children("*", "Hurtbox", true, false):
		if (hb as Hurtbox).zone != Hurtbox.Zone.WEAK_POINT:
			body = hb
	assert_not_null(body)
	# 맞을 때마다 피해가 들어간다. 구르기는 가끔(맞은 뒤 ROLL_CHANCE)만 나온다.
	var rolled := false
	var shots := 0
	for i in 120:
		g._roll_cd = 0.0
		var hp := g.hp
		var info := DamageInfo.create(0.5, DamageInfo.Kind.GUN, p)
		info.direction = Vector3.FORWARD
		info.hit_position = body.global_position
		var res := body.hit(info)
		assert_not_null(res, "맞았다")
		assert_lt(g.hp, hp, "맞은 탄의 피해가 들어간다")
		shots += 1
		if g.is_rolling():
			rolled = true
			break
	assert_true(rolled, "가끔 구른다")
	assert_lt(float(shots), 120.0)
	# 구르는 동안: 2m 남짓 옆으로, 사람이 구르는 빠르기(초속 7m 아래)로. 밀림은 없다.
	var start := g.global_position
	var top := 0.0
	for i in int(DesertGoblin.ROLL_TIME * 60.0) + 2:
		await wait_physics_frames(1)
		top = maxf(top, Vector2(g.velocity.x, g.velocity.z).length())
		assert_lt(g.knockback_speed(), 0.01, "밀림이 아니라 구르기")
	var moved := _flat(g.global_position).distance_to(_flat(start))
	assert_lt(top, 7.0, "구르는 빠르기 %.1f m/s" % top)
	assert_gt(moved, 1.2, "옆으로 구른다(%.2f m)" % moved)
	assert_lt(moved, 3.0, "멀리 튕겨 나가지 않는다(%.2f m)" % moved)
	assert_false(g.is_rolling(), "짧게 끝난다")
	# 가끔만: 확률과 재사용 대기
	assert_le(DesertGoblin.ROLL_CHANCE, 0.2, "자주 구르지 않는다")
	assert_ge(DesertGoblin.ROLL_COOLDOWN, 5.0)


func test_desert_goblin_does_not_roll_into_a_wall() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var g := world.spawn_species(&"desert_goblin", Vector3(0, 0, -8), 0.0) as DesertGoblin
	# 양옆을 벽으로 막는다.
	world.add_box(Vector3(1.4, 1.5, -8), Vector3(0.4, 3.0, 6.0))
	world.add_box(Vector3(-1.4, 1.5, -8), Vector3(0.4, 3.0, 6.0))
	world.bake()
	await wait_physics_frames(10)
	g.alert(p)
	assert_false(g.start_roll(Vector3.FORWARD), "양옆이 막히면 구르지 않는다")
	assert_false(g.is_rolling())


# --- 공중에서 쓰러진 날짐승의 전리품 ---

func _wait_airborne(e: Enemy, height: float) -> void:
	for i in 240:
		await wait_physics_frames(1)
		if e.global_position.y > height:
			return


func test_bird_killed_in_the_air_drops_loot_on_the_ground() -> void:
	var p := world.spawn_player(Vector3(0, 0, 12))
	var v := world.spawn_species(&"dune_vulture", Vector3(0, 0, -4), 0.0)
	world.bake()
	await _wait_airborne(v, 4.0)
	assert_gt(v.global_position.y, 4.0, "모래 독수리가 높이 난다(%.1f m)" % v.global_position.y)
	var air := v.global_position
	# 공중의 자리에서 무기를 떨어뜨리고(높이 7m 넘게도), 쓰러뜨린다(은화·재료가 공중에서 쏟아진다).
	var wp := v._drop_weapon(WeaponItem.create(&"hand_axe"), air)
	var high := WeaponPickup.drop(v, WeaponItem.create(&"hand_axe"), air + Vector3(1.0, 9.0, 0.0))
	v.receive_hit(DamageInfo.create(v.hp * 5.0, DamageInfo.Kind.GUN, p), null)
	assert_false(v.is_alive())
	assert_not_null(wp)
	assert_lt(absf(wp.global_position.y), 0.1, "무기는 땅에 놓인다(%.2f)" % wp.global_position.y)
	assert_lt(absf(high.global_position.y), 0.1, "아주 높은 곳에서 떨어뜨려도 땅에 놓인다(%.2f)" % high.global_position.y)
	await wait_seconds(1.5)
	var near := 0
	for n in runner.get_tree().get_nodes_in_group(&"pickups"):
		var pk := n as Pickup
		if _flat(pk.global_position).distance_to(_flat(air)) < 4.0:
			near += 1
			assert_lt(pk.global_position.y, 0.5, "은화·재료도 땅에 떨어진다(%.2f)" % pk.global_position.y)
			assert_true(pk.is_grounded(), "땅에 놓였다")
	assert_gt(near, 0, "은화가 떨어졌다")
	# 시체도 공중에 떠 있지 않다(사라지기 전에 땅에 떨어진다).
	if is_instance_valid(v):
		assert_lt(v.global_position.y, 0.8, "시체가 땅에 떨어졌다(%.2f)" % v.global_position.y)


func test_drop_under_low_ceiling_lands_on_floor_not_on_roof() -> void:
	world.spawn_player(Vector3(0, 0, 12))
	# 낮은 천장(피라미드 미로처럼 높이 4m)
	world.add_box(Vector3(0, 4.3, 0), Vector3(10, 0.6, 10))
	await wait_physics_frames(3)
	var at := Vector3(0.5, 3.2, 0.0)
	var wp := WeaponPickup.drop(world.root, WeaponItem.create(&"hand_axe"), at)
	assert_lt(absf(wp.global_position.y), 0.1, "천장 위가 아니라 바닥에 놓인다(%.2f)" % wp.global_position.y)
	assert_near(Pickup.ground_below(world.root, Vector3(3, -0.8, 3)).y, 0.0, 0.02, "땅속(바닥 안)이면 위의 바닥으로")


# --- 보물상자 미믹 ---

func test_mimic_shows_nothing_on_hud_until_it_wakes_then_only_health() -> void:
	var p := world.spawn_player(Vector3(0, 0, 10))
	var m := world.spawn_species(&"chest_mimic", Vector3(0, 0, 0), 0.0) as ChestMimic
	await wait_physics_frames(5)
	assert_true(m.disguised)
	assert_true(m.hidden_from_hud(), "상자인 척할 때는 HUD에 드러나지 않는다")
	assert_false(m.shows_overhead_health(), "체력바 없음")
	assert_false(m.shows_name_tag(), "이름표 없음")
	assert_eq(m.display_label(), "", "이름·레벨을 말하지 않는다")
	assert_true(m.telegraph_info().is_empty(), "전조도 없다")
	m.wake(p)
	assert_false(m.hidden_from_hud())
	assert_true(m.shows_overhead_health(), "깨어나면 체력바")
	assert_false(m.shows_name_tag(), "깨어난 뒤에도 머리 위 이름표는 없다")
	# 다른 적은 그대로 이름표가 있다.
	var g := world.spawn_species(&"desert_goblin", Vector3(6, 0, 0), 0.0)
	await wait_physics_frames(2)
	assert_true(g.shows_name_tag())
	assert_false(g.hidden_from_hud())


func _count_hits(p: Player, frames: int) -> int:
	var hits := 0
	for i in frames:
		var before := p.stats.hp
		await wait_physics_frames(1)
		if p.stats.hp < before:
			hits += 1
		p.stats.hp = p.stats.max_hp
	return hits


func test_mimic_actually_bites_the_player() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var m := world.spawn_species(&"chest_mimic", Vector3(0, 0, -6), 0.0) as ChestMimic
	world.bake()
	await wait_physics_frames(10)
	var used := {}
	m.state_changed.connect(func(_s: int) -> void:
		if m._attack:
			used[m._attack.id] = true)
	m.wake(p)
	var hits := await _count_hits(p, 600)
	assert_ge(float(hits), 3.0, "10초 동안 여러 번 문다(%d번)" % hits)
	assert_true(used.has(&"chomp") or used.has(&"tongue_lash"), "덥석 물기·혀 휘감기를 쓴다")
	# 바짝 붙어 있어도(칼로 싸울 때) 문다(예전에는 붙은 채 예고만 하고 공격하지 못했다).
	p.global_position = m.global_position + Vector3(0, 0, 0.9)
	p.reset_physics_interpolation()
	var close_hits := await _count_hits(p, 360)
	assert_ge(float(close_hits), 1.0, "붙은 채로도 문다(%d번)" % close_hits)


func test_mimic_tongue_lash_hits_and_pulls() -> void:
	var p := world.spawn_player(Vector3(0, 0, 0))
	var m := world.spawn_species(&"chest_mimic", Vector3(0, 0, -3), 0.0) as ChestMimic
	world.bake()
	await wait_physics_frames(10)
	m.wake(p)
	await wait_seconds(ChestMimic.WAKE_TIME + 0.1)
	if m._attack:
		m._end_attack(false)
	var lash: EnemyAttackData = null
	for a in m.data.attacks:
		if a.id == &"tongue_lash":
			lash = a
	assert_not_null(lash)
	m.target = p
	m._start_attack(lash)
	var hit := false
	for i in int((lash.windup * 2.0 + lash.active_time) * 60.0) + 10:
		var before := p.stats.hp
		await wait_physics_frames(1)
		if p.stats.hp < before:
			hit = true
			break
	assert_true(hit, "혀 휘감기가 맞는다")
	await wait_physics_frames(6)
	assert_lt(p.global_position.z, -0.05, "미믹 쪽으로 끌려간다(%.2f)" % p.global_position.z)
