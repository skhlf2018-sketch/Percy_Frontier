extends TestCase
## 주임 점검(합친 뒤 실제 플레이)에서 찾은 고장을 못 박아 둔 테스트. 고쳐지기 전에는 실패한다.
## - 지역 내비게이션 칸 굽기가 멈춘다(피라미드에서 나온 뒤·멀리서 저장한 곳을 불러온 뒤 길찾기가 영영 안 구워진다)
## - 대피라미드 안 지도 탐사율이 칸 전체를 돌아도 2%대에 머문다(지역 반쪽 크기를 몰라 512m 기준으로 센다)
## - 부푼 포자낭이 스스로 터질 때 스크립트 에러가 난다
## - 퍼시 외곽권 나무다리 입구의 턱을 걸어서 올라가지 못한다(점프해야 한다, v0.5.0부터 있던 것)

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_qa"

var game: Game
var world: TestWorld
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_qa.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	Input.action_release(&"move_forward")
	if is_instance_valid(game):
		game.queue_free()
	if world and is_instance_valid(world.root):
		world.root.queue_free()
	world = null
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_qa.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


## 늪턱 구렁을 쓰러뜨린 캐릭터의 저장(세디아로 갈 수 있다). region·player를 정할 수 있다.
func _doc(region: StringName, player_pos := Vector3.INF) -> Dictionary:
	GameState.reset_session()
	GameState.record_boss(&"mire_maw", "seen")
	GameState.record_boss(&"mire_maw", "defeated")
	var player_doc := {}
	if player_pos != Vector3.INF:
		player_doc = {"pos": [player_pos.x, player_pos.y, player_pos.z], "yaw": 0.0}
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": String(region),
		"state": GameState.to_dict(), "player": player_doc, "checkpoint": "", "time": 10.0,
		"layout": RegionDB.LAYOUT_VERSION}}
	GameState.reset_session()
	return doc


func _start(doc: Dictionary) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(4)


## 플레이어 둘레의 내비게이션 칸이 구워질 때까지 최대 seconds초 기다린다. 구웠으면 true.
func _wait_nav_baked(enc: RegionEncounters, seconds: float) -> bool:
	for i in int(seconds * 4.0):
		await wait_seconds(0.25)
		if enc.is_baked() and enc.baked_count() > 0:
			return true
	return false


# --- 내비게이션 칸 굽기 ---

func test_nav_tiles_bake_again_after_leaving_the_pyramid() -> void:
	await _start(_doc(RegionDB.SEDIA))
	await wait_seconds(1.0)
	game.change_region(RegionDB.PYRAMID)
	await wait_seconds(1.5)
	game.change_region(RegionDB.SEDIA)
	var ok := await _wait_nav_baked(game.desert.encounters_node, 40.0)
	assert_true(ok, "피라미드에서 나온 사막의 길찾기 칸이 구워진다(굽는 중 표시가 영영 남는다)")


func test_nav_tiles_bake_after_loading_far_from_the_default_start() -> void:
	# 마을 가운데(시작 강하 지점에서 900m 넘게 떨어진 곳)에서 저장한 것을 불러온다.
	var at := Vector3(FieldLayout.TOWN_CENTER.x, 14.0, FieldLayout.TOWN_CENTER.y + 20.0)
	await _start(_doc(RegionDB.PERCY, at))
	var ok := await _wait_nav_baked(game.field.encounters_node, 40.0)
	assert_true(ok, "멀리서 불러온 1지역의 길찾기 칸이 구워진다")


# --- 대피라미드 지도 탐사율 ---

func test_pyramid_explored_ratio_reaches_high_after_visiting_every_cell() -> void:
	await _start(_doc(RegionDB.SEDIA))
	game.change_region(RegionDB.PYRAMID)
	await wait_seconds(1.0)
	var lay := game.pyramid.layout
	for z in PyramidLayout.ROWS:
		for x in PyramidLayout.COLS:
			var c := Vector2i(x, z)
			if lay.kind(c) != PyramidLayout.Kind.SOLID:
				GameState.reveal_map(PyramidLayout.cell_center(c), PyramidWorld.MAP_REVEAL_RADIUS)
	assert_gt(GameState.map_explored_ratio(), 0.5,
		"피라미드 안을 다 돌았는데 탐사율 %d%%(지역 반쪽 크기를 256m로 세어서 늘 2%%대)" % int(GameState.map_explored_ratio() * 100.0))


# --- 부푼 포자낭 ---

func test_bloat_pod_bursts_by_itself_without_script_error() -> void:
	world = TestWorld.create(runner, 80.0)
	var p := world.spawn_player(Vector3(0, 0, 3.0))
	var pod := world.spawn_species(&"bloat_pod", Vector3(0, 0, 0), 0.0)
	world.bake()
	await wait_physics_frames(3)
	pod.alert(p)
	for i in 60 * 6:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		if not pod.is_alive():
			break
	assert_false(pod.is_alive(), "가까이 오면 부풀어 터진다")
	# 터지는 공격 도중 자기 자신이 죽으면서 _attack이 비는데 그 뒤에도 읽어서 스크립트 에러가 난다.
	# (에러는 이 테스트의 실패로 기록된다)


# --- 나무다리 입구 ---

func test_bridge_west_end_can_be_walked_onto_without_jumping() -> void:
	await _start({})
	var f := game.field
	var enc := f.encounters_node
	enc.set_process(false)
	for g in enc.groups:
		g.despawn_all()
	await wait_physics_frames(2)
	var spot: Transform3D = f.landmarks.spots["bridge"]
	var d := -spot.basis.z
	d.y = 0.0
	d = d.normalized()
	var start := spot.origin - d * 26.0
	var p := game.player
	p.global_position = f.terrain.point_at(Vector2(start.x, start.z)) + Vector3.UP * 0.1
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	await wait_seconds(0.5)
	Input.action_press(&"move_forward")
	var reached := false
	for i in 60 * 10:
		p.yaw = atan2(-d.x, -d.z)
		p.stats.stamina = p.stats.max_stamina
		await wait_physics_frames(1)
		if p.global_position.distance_to(spot.origin) < 3.0:
			reached = true
			break
	Input.action_release(&"move_forward")
	assert_true(reached, "다리 서쪽 입구에서 걸어 다리 가운데까지 간다(막힌 자리 %s)" % str(p.global_position))
