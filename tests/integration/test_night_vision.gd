extends TestCase
## 야간투시 화면(NightVision)이 실제 게임에서 맞게 켜지고 꺼지는지: 밤의 포르스 시티에서 불러오면 곧바로 켜져 있고,
## 낮이 되면 서서히 꺼지며, 설정을 끄면 꺼진다. 저장·불러오기 뒤에도, 지역을 옮긴 뒤에도(기계성 안·다른 지역은 꺼짐) 맞다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_night_vision"
const THREE: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom"]

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_night_vision.cfg")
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_night_vision.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(doc: Dictionary) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(4)


static func _doc(region: StringName, checkpoint: String, hour: float) -> Dictionary:
	GameState.reset_session()
	GameState.progress.character_name = "밤눈"
	GameState.tutorial = TutorialFlow.DONE
	for b in THREE:
		GameState.record_boss(b, "seen")
		GameState.record_boss(b, "defeated")
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": String(region), "state": GameState.to_dict(),
		"player": {}, "checkpoint": checkpoint, "time": hour}}
	GameState.reset_session()
	return doc


func _notice_texts() -> Array[String]:
	var out: Array[String] = []
	for l in game.hud._notices.get_children():
		if l is Label:
			out.append((l as Label).text)
	return out


func _has_notice(part: String) -> bool:
	for t in _notice_texts():
		if t.contains(part):
			return true
	return false


func test_city_night_on_after_load_fades_with_day_and_setting() -> void:
	await _start(_doc(RegionDB.CITY, "Supply_holo_village", 22.0))
	var nv := game.night_vision
	assert_not_null(nv, "필드에는 야간투시가 있다")
	assert_true(nv.active, "밤의 포르스 시티에서 불러오면 켜진다")
	assert_eq(nv.amount, 1.0, "불러온 직후는 곧바로 다 켜져 있다")
	assert_true(nv.quad.visible)
	assert_true(_has_notice("야간투시"), "공명 장치 알림 한 줄")
	assert_eq(nv.get_parent(), game, "지역 장면 밖(Game)에 있다")
	# 낮이 되면 서서히 꺼진다.
	game.city.day_night.advance_to(9.0)
	await wait_frames(3)
	assert_false(nv.active, "낮이 되면 꺼진다")
	assert_gt(nv.amount, 0.0, "한 번에 꺼지지 않는다(부드럽게)")
	assert_lt(nv.amount, 1.0)
	await wait_seconds(NightVisionRule.FADE_TIME + 0.3)
	assert_eq(nv.amount, 0.0, "다 꺼졌다")
	assert_false(nv.quad.visible, "꺼지면 그리지 않는다(낮에는 아무 변화 없음)")
	# 다시 밤 → 서서히 켜진다.
	game.city.day_night.advance_to(21.0)
	await wait_seconds(NightVisionRule.FADE_TIME + 0.3)
	assert_eq(nv.amount, 1.0)
	# 설정을 끄면 밤이어도 꺼진다.
	Settings.set_value(&"night_vision_auto", false, false)
	await wait_seconds(NightVisionRule.FADE_TIME + 0.3)
	assert_false(nv.active, "설정 「야간투시 자동」을 끄면 꺼진다")
	assert_eq(nv.amount, 0.0)
	Settings.set_value(&"night_vision_auto", true, false)
	await wait_seconds(NightVisionRule.FADE_TIME + 0.3)
	assert_eq(nv.amount, 1.0, "다시 켜면 켜진다")


func test_save_load_and_region_change() -> void:
	await _start(_doc(RegionDB.CITY, "Supply_holo_village", 12.0))
	var nv := game.night_vision
	assert_false(nv.active, "낮에는 꺼져 있다")
	assert_false(nv.quad.visible)
	# 밤에 저장하고 다시 불러온다.
	game.city.day_night.advance_to(23.0)
	await wait_physics_frames(30)
	assert_true(nv.active)
	assert_true(game.save_to("1"), "저장")
	var doc := SaveSystem.read("1")
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start(doc)
	nv = game.night_vision
	assert_true(nv.active, "밤에 저장한 것을 불러오면 켜져 있다")
	assert_eq(nv.amount, 1.0)
	# 기계성 안: 따로 밝은 실내라 꺼진다(같은 밤 시각).
	game.change_region(RegionDB.CITADEL)
	await wait_frames(2)
	assert_not_null(game.citadel)
	assert_true(is_instance_valid(nv) and nv == game.night_vision, "지역을 옮겨도 같은 화면 효과가 남는다")
	assert_false(nv.active, "기계성 안에서는 꺼진다")
	assert_eq(nv.amount, 0.0, "지역을 옮기면 곧바로 맞춘다")
	# 다시 도시로: 밤이면 곧바로 켜진다.
	game.change_region(RegionDB.CITY)
	await wait_frames(2)
	assert_true(nv.active, "밤의 도시로 나오면 다시 켜진다")
	assert_eq(nv.amount, 1.0)
	# 다른 지역(파레고)의 밤은 그대로
	game.change_region(RegionDB.PAREGO)
	await wait_frames(2)
	assert_false(nv.active, "파레고의 밤에는 켜지지 않는다")
	assert_false(nv.quad.visible)


func test_percy_night_is_unchanged() -> void:
	await _start(_doc(RegionDB.PERCY, "Supply_drop_site", 22.0))
	var nv := game.night_vision
	assert_not_null(nv)
	assert_false(nv.active, "퍼시 외곽권의 밤은 그대로")
	assert_false(nv.quad.visible)
	await wait_physics_frames(10)
	assert_eq(nv.amount, 0.0)
	assert_false(_has_notice("야간투시"))
