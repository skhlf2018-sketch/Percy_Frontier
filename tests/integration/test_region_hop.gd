extends TestCase
## 지역 이동·저장·불러오기를 여러 곳에 걸쳐 이어서 해 봐도 멈추거나 이상한 자리에 서지 않는다(주임 검사 0.10.0).
## 여덟 지역(퍼시 외곽권·세디아·대피라미드·써디 정글·포르스 시티·기계성·파레고·식시티)을 차례로 오가며
## 매번 살아 있고, 좌표가 이상하지 않고, 땅 밑이나 지역 밖에 서 있지 않은지 본다. 중간에 저장하고 불러와도 같은 지역·같은 레벨이다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_region_hop"
const FOUR: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot"]
const SIX: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko", &"cho_gochujang"]

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_region_hop.cfg")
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_region_hop.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(doc: Dictionary) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(8)


## 이 자리에 서 있어도 되는지(살아 있고, 좌표가 멀쩡하고, 지역 안이며, 땅 밑이 아니다)
func _assert_sane(tag: String) -> void:
	var p := game.player
	var rid := game.region.region_id()
	assert_true(p.alive, "%s: 살아 있다" % tag)
	assert_true(p.global_position.is_finite(), "%s: 좌표가 멀쩡하다" % tag)
	var half := RegionDB.half_extent(rid)
	assert_true(absf(p.global_position.x) <= half + 5.0 and absf(p.global_position.z) <= half + 5.0, "%s: 지역 안이다 %s" % [tag, p.global_position])
	assert_gt(p.global_position.y, -30.0, "%s: 허공으로 떨어지지 않았다" % tag)
	if not RegionDB.is_interior(rid):
		var ground: Vector3 = game.region.ground_point(Vector2(p.global_position.x, p.global_position.z))
		assert_gt(p.global_position.y, ground.y - 3.0, "%s: 땅 밑이 아니다" % tag)


func test_hop_through_all_regions_with_saves() -> void:
	var doc := preload("res://tests/integration/test_city.gd").doc_with(FOUR, RegionDB.PERCY, "")
	await _start(doc)
	GameState.progress.level = 60
	var route: Array[StringName] = [RegionDB.SEDIA, RegionDB.PYRAMID, RegionDB.SEDIA, RegionDB.JUNGLE, RegionDB.CITY,
		RegionDB.CITADEL, RegionDB.CITY, RegionDB.PAREGO, RegionDB.SIKCITY, RegionDB.PRISON, RegionDB.SIKCITY, RegionDB.PERCY]
	for rid in route:
		game.change_region(rid)
		await wait_physics_frames(24)
		assert_not_null(game.region, "지역이 있다")
		assert_eq(game.region.region_id(), rid, "옮겨 갔다: %s" % rid)
		assert_eq(GameState.current_region, rid, "저장 상태에도 지금 지역이 남는다")
		_assert_sane("→ %s" % rid)
		# 도착 지점에서 깨어난 적이 있으면 정리하고 전투 표시가 풀리길 기다린 뒤 저장한다(전투 중에는 저장할 수 없다).
		if rid in [RegionDB.PYRAMID, RegionDB.CITADEL, RegionDB.PAREGO, RegionDB.SIKCITY, RegionDB.PRISON]:
			for n in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
				if is_instance_valid(n) and not (n is TrainingDummy):
					(n as Node).queue_free()
			await wait_seconds(Player.COMBAT_LINGER + 0.5)
			game.player.stats.hp = game.player.stats.max_hp
			# 새 지역을 처음 발견하면 경험치가 들어와 레벨이 오를 수 있으니, 저장하기 직전의 레벨과 견준다.
			var level := GameState.progress.level
			assert_true(game.save_to("1"), "%s에서 저장 (%s)" % [rid, game.save_block_reason()])
			var saved := SaveSystem.read("1")
			assert_eq(String(saved.game.region), String(rid), "어느 지역인지 저장된다")
			game.queue_free()
			await wait_frames(2)
			GameState.reset_session()
			await _start(saved)
			await wait_physics_frames(16)
			assert_eq(game.region.region_id(), rid, "불러오면 같은 지역에서 시작한다: %s" % rid)
			assert_eq(GameState.progress.level, level, "레벨이 그대로다(두 번 옮겨지지 않는다)")
			_assert_sane("불러온 뒤 %s" % rid)
