extends TestCase
## 보스 방의 길찾기(주임 검사 0.10.0: 보스전을 봇으로 끝까지 해 보다 찾은 고장).
## 대피라미드(스핑크스의 방)와 기계성(왕좌의 방)은 구운 내비게이션 메시를 지도에 넣는 계산을 백그라운드로 두어, 메시는
## 만들어졌는데 지도에는 들어오지 않았다. 길이 비어 소환수(미라·사막 고블린·로봇)가 목표로 곧장 걸어가다 기둥·왕좌에 걸려
## 몇 초~몇 분씩 멈췄고, 남은 소환수 하나 때문에 결계·방벽이 풀리지 않는 싸움이 길어졌다.
## 지금은 RegionEncounters와 같이 주 스레드에서 지도에 넣는다(NavigationServer3D.region_set_use_async_iterations).
## 시험 실행기에서는 백그라운드 갱신이어도 길이 바로 들어오는 때가 있어(봇 장면에서는 1500프레임이 지나도 비어 있었다),
## 길 시험은 길이 계속 있는지만 지키고, 고장을 막는 것은 첫 시험(주 스레드 갱신 설정)이다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_boss_room_nav"
const THREE: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom"]

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_boss_room_nav.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_boss_room_nav.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(bosses: Array[StringName], region: StringName, checkpoint: String) -> void:
	var doc := preload("res://tests/integration/test_city.gd").doc_with(bosses, region, checkpoint)
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(6)


## 길이 지도에 들어올 때까지 기다린다(굽기가 끝난 뒤 몇 프레임). 못 찾으면 빈 길.
func _find_path(map: RID, from: Vector3, to: Vector3, max_frames: int = 600) -> PackedVector3Array:
	var path := PackedVector3Array()
	for i in max_frames:
		path = NavigationServer3D.map_get_path(map, from, to, true)
		if path.size() > 1:
			break
		await wait_physics_frames(1)
	return path


static func _length(path: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i].distance_to(path[i - 1])
	return total


func test_boss_room_regions_update_on_the_main_thread() -> void:
	await _start([&"mire_maw"] as Array[StringName], RegionDB.PYRAMID, "Supply_sphinx_door")
	assert_false(NavigationServer3D.region_get_use_async_iterations(game.pyramid.nav_region.get_region_rid()),
		"대피라미드: 구운 메시를 지도에 넣는 계산을 주 스레드에서 한다(백그라운드면 길이 비어 소환수가 기둥에 걸린다)")
	game.queue_free()
	await wait_frames(2)
	await _start(THREE, RegionDB.CITADEL, "Supply_citadel_gate")
	assert_false(NavigationServer3D.region_get_use_async_iterations(game.citadel.nav_region.get_region_rid()),
		"기계성: 구운 메시를 지도에 넣는 계산을 주 스레드에서 한다")


## 사장님 결정(2026-12): 보스방에 기둥이 없다. 스핑크스의 방 바닥에는 기둥이 없고(천장을 받치던 돌기둥은 벽에 반쯤 묻은
## 벽기둥으로 바꿨다), 방을 가로지르는 길은 곧장 간다.
func test_sphinx_room_has_no_pillars_and_open_navigation() -> void:
	await _start([&"mire_maw"] as Array[StringName], RegionDB.PYRAMID, "Supply_sphinx_door")
	var py := game.pyramid
	for i in 600:
		if py.is_baked():
			break
		await wait_physics_frames(1)
	assert_true(py.is_baked(), "대피라미드 길찾기를 구웠다")
	var arena := py.arena
	assert_eq(arena.pillars.size(), 0, "스핑크스의 방 바닥에는 기둥이 없다")
	assert_null(arena.find_child("PillarColliders", true, false), "기둥 충돌체가 없다")
	assert_gt(arena.wall_pilasters.size(), 0, "천장을 받치는 벽기둥은 벽에 있다")
	for wp in arena.wall_pilasters:
		assert_false(arena.rect.grow(-0.05).has_point(Vector2(wp.x, wp.z)), "벽기둥 %s의 가운데는 벽 줄 위나 벽 속에 있다" % wp)
		# 벽 안쪽 면(rect + 벽 두께 절반)에서 PILASTER_OUT 넘게 튀어나오지 않는다.
		var face_in := arena.rect.grow(-PyramidLayout.WALL_T * 0.5 - SphinxArena.PILASTER_OUT - 0.05)
		var nearest := Vector2(clampf(wp.x, face_in.position.x, face_in.end.x), clampf(wp.z, face_in.position.y, face_in.end.y))
		assert_ge(nearest.distance_to(Vector2(wp.x, wp.z)), SphinxArena.PILASTER_RADIUS, "벽기둥은 방으로 조금만 튀어나온다")
	var map := game.player.get_world_3d().navigation_map
	var c := arena.center
	for off: Vector2 in [Vector2(-11, -6), Vector2(-11, 6), Vector2(0, 0)]:
		var from := Vector3(c.x + off.x, 0.5, c.z + off.y)
		var to := Vector3(c.x - off.x + (8.0 if off == Vector2.ZERO else 0.0), 0.5, c.z + off.y)
		var path: PackedVector3Array = await _find_path(map, from, to)
		assert_gt(path.size(), 1, "방을 가로지르는 길이 있다")
		var direct := Vector2(from.x, from.z).distance_to(Vector2(to.x, to.z))
		assert_lt(_length(path), direct + 1.0, "기둥이 없으니 곧장 간다(%.1fm / %.1fm)" % [_length(path), direct])


## 방 한쪽에 선 소환수가 걸리지 않고 방을 가로질러 플레이어에게 온다(예전 기둥 자리 둘레).
func test_summoned_minion_crosses_room_to_player() -> void:
	await _start([&"mire_maw"] as Array[StringName], RegionDB.PYRAMID, "Supply_sphinx_door")
	var py := game.pyramid
	for i in 600:
		if py.is_baked():
			break
		await wait_physics_frames(1)
	var arena := py.arena
	var c := arena.center
	var start := Vector3(c.x - 14.0, 0.1, c.z + 4.0)
	var goal := Vector3(c.x + 9.0, 0.2, c.z - 4.0)
	var p := game.player
	p.global_position = goal
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	var map := p.get_world_3d().navigation_map
	var probe: PackedVector3Array = await _find_path(map, start + Vector3.UP * 0.4, goal + Vector3.UP * 0.3)
	assert_gt(probe.size(), 1, "길이 지도에 들어왔다")
	var e := EnemyBody.create(&"desert_goblin")
	e.damage_mult = 0.0
	arena.add_child(e)
	e.global_position = start
	await wait_physics_frames(5)
	e.alert(p)
	var reached := false
	for i in 60 * 14:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		p.global_position = Vector3(goal.x, p.global_position.y, goal.z)
		p.velocity = Vector3.ZERO
		if e.is_alive() and e.global_position.distance_to(p.global_position) < 3.0:
			reached = true
			break
	assert_true(reached, "방을 가로질러 플레이어 곁까지 온다(남은 거리 %.1fm)" % e.global_position.distance_to(p.global_position))


func test_citadel_throne_room_navigation_goes_around_the_throne() -> void:
	await _start(THREE, RegionDB.CITADEL, "Supply_citadel_gate")
	var cd := game.citadel
	for i in 600:
		if cd.is_baked():
			break
		await wait_physics_frames(1)
	assert_true(cd.is_baked(), "기계성 길찾기를 구웠다")
	var arena := cd.arena
	var map := game.player.get_world_3d().navigation_map
	# 문 안쪽에서 왕좌 앞까지
	var door_in: Vector3 = arena.door_center - arena.door_normal * 3.0
	door_in.y = 0.5
	var front := Vector3(arena.throne_at.x, 0.5, arena.throne_at.z + 8.0)
	var path: PackedVector3Array = await _find_path(map, door_in, front)
	assert_gt(path.size(), 1, "문에서 왕좌 앞까지 길이 있다(%d점)" % path.size())
	if path.size() > 1:
		var end := path[path.size() - 1]
		assert_lt(Vector2(end.x, end.z).distance_to(Vector2(front.x, front.z)), 2.0, "왕좌 앞까지 닿는다")
	# 왕좌 양옆
	var left := Vector3(arena.throne_at.x - 9.0, 0.5, arena.throne_at.z + 3.0)
	var right := Vector3(arena.throne_at.x + 9.0, 0.5, arena.throne_at.z + 3.0)
	var side: PackedVector3Array = await _find_path(map, left, right)
	assert_gt(side.size(), 1, "왕좌 한쪽에서 반대쪽으로 가는 길이 있다(%d점)" % side.size())
