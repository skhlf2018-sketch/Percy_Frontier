extends TestCase
## 세비(감옥) 부하 어림(주임 QA, 출력용): 빛의 수와 그림자를 만드는 빛, 모든 교도관이 쫓아오는 경보 중 프레임당 CPU 시간(렌더링 제외).

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_prison_perf"
const SIX: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko", &"cho_gochujang"]

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_prison_perf.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	if is_instance_valid(game):
		game.queue_free()
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_prison_perf.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func test_print_prison_load() -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = preload("res://tests/integration/test_city.gd").doc_with(SIX, RegionDB.PRISON, "Supply_prison_drain")
	runner.add_child(game)
	await wait_physics_frames(30)
	var omni := 0
	var spot := 0
	var dir := 0
	var shadows := 0
	for n in game.prison.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if l is OmniLight3D:
			omni += 1
		elif l is SpotLight3D:
			spot += 1
		elif l is DirectionalLight3D:
			dir += 1
		if l.shadow_enabled:
			shadows += 1
	print("[부하] 빛: 점 %d, 스포트 %d, 방향 %d (그림자를 만드는 빛 %d)" % [omni, spot, dir, shadows])
	_put_player_in_yard()
	await wait_physics_frames(5)
	for i in 3:
		await _sample("조용할 때" if i == 0 else "")
		break
	# 모든 교도관 경보
	game.prison.alarm.raise(game.player.global_position, "시험")
	await wait_physics_frames(120)
	await _sample("경보·전원 추격")
	assert_true(true)


func _put_player_in_yard() -> void:
	var c := PrisonLayout.cell_center(Vector2i(7, 10))
	game.player.global_position = Vector3(c.x, 0.1, c.y)
	game.player.reset_physics_interpolation()
	game.player.stats.max_hp = 10000000.0
	game.player.stats.hp = 10000000.0


func _sample(tag: String) -> void:
	var t0 := Time.get_ticks_usec()
	var n := 240
	for i in n:
		await wait_physics_frames(1)
	var per := float(Time.get_ticks_usec() - t0) / float(n) / 1000.0
	var engaged := 0
	for g in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if g is PrisonGuard and (g as PrisonGuard).is_engaged():
			engaged += 1
	print("[부하] %s: 프레임당 %.2fms(헤드리스, 렌더링 제외), 쫓는 교도관 %d" % [tag, per, engaged])
