extends TestCase
## 어그로 규칙(사장님 결정, 모든 몬스터 같음): 한번 어그로가 끌리면 시간이 지나도, 보이지 않아도, 처음 자리에서 멀어져도
## 포기하지 않고 쫓는다. 플레이어가 30걸음(1걸음 0.75m → 22.5m)보다 멀리 떨어질 때만 풀린다.
## 멀리서 알아챈 경우(넓은 시야·저격)는 처음 거리 + 3m까지 유지하다가, 다가올수록 22.5m까지 줄어든다.
## 날아다니는 적(모래 독수리·동굴 박쥐·그늘 올빼미)은 얇은 높이 지도 지형에서도 땅에 끼지 않고 떠오른다.

var world: TestWorld


func before_each() -> void:
	GameState.reset_session()
	Settings.load_settings("user://test_aggro_rule.cfg")
	world = TestWorld.create(runner, 160.0)


func after_each() -> void:
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_aggro_rule.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)


func _hold(p: Player, frames: int) -> void:
	for i in frames:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp


func _move_player(p: Player, at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()


func test_release_distance_is_30_steps_of_75cm() -> void:
	assert_eq(Enemy.AGGRO_RELEASE_STEPS, 30, "30걸음")
	assert_near(Enemy.STEP_LENGTH, 0.75, 0.0001, "1걸음 0.75m")
	assert_near(Enemy.aggro_release_distance(), 22.5, 0.0001, "22.5m")


## 모든 종이 같은 규칙(보스만 싸움터 규칙)
func test_every_species_uses_same_rule() -> void:
	for id: StringName in EnemyBody.PLANS:
		var data := GameDB.enemy(id)
		assert_not_null(data, "%s: 데이터" % id)
		var e := EnemyBody.create(id)
		e.data = data
		var boss := data.threat_tier == EnemyData.ThreatTier.BOSS
		assert_eq(e.releases_aggro_by_distance(), not boss, "%s: 거리 규칙" % id)
		e.free()


## 보이지 않는 곳에 숨어도, 처음 자리에서 멀리 끌려 나와도, 시간이 지나도 포기하지 않는다.
func test_keeps_chasing_without_giving_up() -> void:
	# 플레이어는 사방이 막힌 작은 방 안(적의 눈에 보이지 않는다)
	var p := world.spawn_player(Vector3(0, 0, 14))
	world.add_box(Vector3(0, 1.5, 11.5), Vector3(6, 3, 0.5))
	world.add_box(Vector3(0, 1.5, 16.5), Vector3(6, 3, 0.5))
	world.add_box(Vector3(-2.75, 1.5, 14), Vector3(0.5, 3, 5))
	world.add_box(Vector3(2.75, 1.5, 14), Vector3(0.5, 3, 5))
	world.add_box(Vector3(0, 3.2, 14), Vector3(6, 0.4, 5.5))
	var e := world.spawn_species(&"goblin_brute", Vector3(0, 0, 0), 0.0)
	world.bake()
	await wait_physics_frames(3)
	# 처음 자리가 아주 먼 곳이었던 것처럼(예전 규칙이면 끈이 끊겨 돌아갔다)
	e.home_position = Vector3(0, 0, -120)
	e.alert(p)
	await _hold(p, int(9.0 * 60.0))
	assert_false(e.can_see(p), "방 안은 보이지 않는다")
	assert_eq(e.target, p, "9초가 지나도 대상을 놓지 않는다")
	assert_true(e.is_engaged(), "계속 쫓는다(제자리로 돌아가지 않는다): 상태 %d" % e.state)
	assert_lt(e.flat_distance_to(p.global_position), 12.0, "방 쪽으로 다가왔다")


func test_releases_only_beyond_30_steps() -> void:
	var p := world.spawn_player(Vector3(0, 0, 6))
	var e := world.spawn_species(&"goblin_scout", Vector3(0, 0, 0), 0.0)
	world.bake()
	await wait_physics_frames(3)
	e.alert(p)
	await _hold(p, 20)
	assert_near(e.aggro_limit(), 22.5, 0.01, "가까이서 알아채면 22.5m")
	# 22m(30걸음 안): 그대로 쫓는다
	_move_player(p, e.global_position + Vector3(0, 0, 22.0))
	await _hold(p, 12)
	assert_eq(e.target, p, "22m에서는 풀리지 않는다")
	# 24m(30걸음 밖): 풀린다
	_move_player(p, e.global_position + Vector3(0, 0, 24.5))
	await _hold(p, 12)
	assert_null(e.target, "30걸음 넘게 떨어지면 어그로가 풀린다")
	assert_true(e.state == Enemy.State.RETURN or e.state == Enemy.State.IDLE, "제자리로 돌아간다: 상태 %d" % e.state)


## 넓은 시야·총소리로 멀리서 알아챈 적: 처음 거리에서는 풀리지 않고 다가오며, 가까워진 뒤에는 22.5m 규칙을 따른다.
func test_far_detection_keeps_aggro_then_shrinks_to_30_steps() -> void:
	var p := world.spawn_player(Vector3(0, 0, 32))
	var e := world.spawn_species(&"goblin_scout", Vector3(0, 0, 0), 0.0)
	world.bake()
	await wait_physics_frames(3)
	e.alert(p)
	await _hold(p, 20)
	assert_eq(e.target, p, "32m에서 알아채도 바로 풀리지 않는다")
	assert_gt(e.aggro_limit(), 32.0, "처음 거리 + 여유")
	# 가까이 다가오면 한도가 22.5m까지 준다.
	_move_player(p, e.global_position + Vector3(0, 0, 8.0))
	await _hold(p, 12)
	assert_near(e.aggro_limit(), 22.5, 0.01)
	_move_player(p, e.global_position + Vector3(0, 0, 26.0))
	await _hold(p, 12)
	assert_null(e.target, "가까워진 뒤 30걸음 넘게 떨어지면 풀린다")


## 크게 다친 늑대는 잠깐 물러났다가 다시 쫓는다(포기하지 않는다).
func test_fleeing_wolf_comes_back() -> void:
	var p := world.spawn_player(Vector3(0, 0, 6))
	var w := world.spawn_species(&"ash_wolf", Vector3(0, 0, 0), 0.0)
	world.bake()
	await wait_physics_frames(3)
	w.alert(p)
	await _hold(p, 30)
	w.hp = w.data.max_hp * 0.2
	await _hold(p, 30)
	assert_eq(w.state, Enemy.State.FLEE, "물러난다")
	await _hold(p, int(4.0 * 60.0))
	assert_eq(w.target, p, "대상을 놓지 않는다")
	assert_true(w.is_engaged(), "다시 쫓는다: 상태 %d" % w.state)


func test_boss_keeps_arena_rule() -> void:
	var p := world.spawn_player(Vector3(0, 0, 40))
	var sx := world.spawn_species(&"sphinx", Vector3(0, 0, 0), 0.0) as Sphinx
	await wait_physics_frames(3)
	sx.set_arena(sx.global_position, 22.0, 60.0)
	sx.awaken(p)
	await _hold(p, 20)
	assert_false(sx.releases_aggro_by_distance())
	assert_eq(sx.target, p, "보스는 30걸음 밖이어도 싸움터 규칙을 따른다")


# --- 날아다니는 적: 얇은 지형(높이 지도) 위에서 땅에 끼지 않는다 ---

## 높이 지도 바닥(두께 없는 면)만 있는 세계: 사막·필드 지형과 같은 충돌.
## 시험 세계의 상자 바닥(두께 있음)과 겹치지 않게 멀리(x = 400) 둔다.
const HM_ORIGIN := Vector3(400, 0, 0)


func _heightmap_world() -> Node3D:
	var root := Node3D.new()
	root.name = "HeightWorld"
	root.position = HM_ORIGIN
	runner.add_child(root)
	var body := StaticBody3D.new()
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	var shape := HeightMapShape3D.new()
	var n := 65
	shape.map_width = n
	shape.map_depth = n
	var heights := PackedFloat32Array()
	heights.resize(n * n)
	for z in n:
		for x in n:
			heights[z * n + x] = 1.5 * sin(x * 0.2) * cos(z * 0.15)
	shape.map_data = heights
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	root.add_child(body)
	return root


func _ground_y(root: Node3D, x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 40, z), Vector3(x, -40, z), CombatLayers.WORLD)
	var hit := root.get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else 0.0


func test_flyers_rise_above_heightmap_ground() -> void:
	var root := _heightmap_world()
	await wait_physics_frames(2)
	var flyers: Array[Enemy] = []
	var spots := [Vector3(-8, 0, 4), Vector3(8, 0, -5), Vector3(0, 0, 10)]
	var ids: Array[StringName] = [&"dune_vulture", &"cave_bat", &"gloom_owl"]
	for i in ids.size():
		var at: Vector3 = HM_ORIGIN + (spots[i] as Vector3)
		at.y = _ground_y(root, at.x, at.z)
		var e := EnemyBody.create(ids[i])
		e.position = at - HM_ORIGIN
		root.add_child(e)
		flyers.append(e)
	for i in 120:
		await wait_physics_frames(1)
	for e in flyers:
		var g := _ground_y(root, e.global_position.x, e.global_position.z)
		var want := 3.0 if e.data.id == &"dune_vulture" else 1.5
		assert_gt(e.global_position.y - g, want, "%s: 땅 위로 떠 있다(%.2f m)" % [e.data.id, e.global_position.y - g])
	root.queue_free()


## 이미 땅속으로 빠진 새도 꺼내서 다시 난다.
func test_buried_flyer_is_pulled_out() -> void:
	var root := _heightmap_world()
	await wait_physics_frames(2)
	var v := EnemyBody.create(&"dune_vulture")
	root.add_child(v)
	await wait_physics_frames(1)
	var g := _ground_y(root, HM_ORIGIN.x + 3.0, 3.0)
	v.global_position = Vector3(HM_ORIGIN.x + 3.0, g - 1.2, 3.0)
	v.reset_physics_interpolation()
	for i in 90:
		await wait_physics_frames(1)
	assert_gt(v.global_position.y, _ground_y(root, v.global_position.x, v.global_position.z) + 2.0, "땅속에서 빠져나와 날아오른다")
	root.queue_free()
