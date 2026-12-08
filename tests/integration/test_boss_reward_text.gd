extends TestCase
## 보스를 처음 쓰러뜨렸을 때 뜨는 알림 글(주임 보스전 검사 0.10.0): 공방 창고로 가는 확정 무기의 등급을 글로 못 박아 두어
## 실제로는 전설·신화인데 "유니크 대검"이라고 떴다(기계성은 쓰이지 않는 "울트라"). 보스 보상 무기는 전설~유니크 가운데
## 하나로 나오므로(WeaponDrops.BOSS_REWARD_TIERS), 글은 창고에 들어간 그 무기의 등급을 따라야 한다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_boss_reward_text"
const GRADE_WORDS: Array[String] = ["전설", "신화", "유니크", "울트라"]

var game: Game
var _prev_dir := ""
var _banner := ""


func before_each() -> void:
	Settings.load_settings("user://test_boss_reward_text.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()
	_banner = ""


func after_each() -> void:
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for n in runner.get_tree().root.find_children("*", "WeaponPickup", true, false):
		n.free()
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_boss_reward_text.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(bosses: Array[StringName], region: StringName, checkpoint: String) -> void:
	var doc := preload("res://tests/integration/test_city.gd").doc_with(bosses, region, checkpoint)
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(6)


func _on_banner(_title: String, subtitle: String, _kind: int) -> void:
	_banner = subtitle


## 확정 보상을 열두 번 받아(등급이 그때그때 다르게 나온다) 알림의 등급이 창고에 들어간 무기와 늘 같은지 본다.
func _check(arena: Node, label: String) -> void:
	GameEvents.announcement.connect(_on_banner)
	var seen := {}
	for i in 12:
		_banner = ""
		arena._grant_first_kill()
		var item: WeaponItem = GameState.warehouse[GameState.warehouse.size() - 1]
		seen[item.rarity_name()] = true
		assert_true(_banner.contains("%s " % item.rarity_name()), "%s: 알림에 창고 무기의 등급(%s)이 적힌다: %s" % [label, item.rarity_name(), _banner])
		assert_true(_banner.contains("「%s」" % item.display_name()), "%s: 알림에 창고 무기 이름(%s)이 적힌다" % [label, item.display_name()])
		for w in GRADE_WORDS:
			if w != item.rarity_name():
				assert_false(_banner.contains("%s " % w), "%s: 다른 등급 글자(%s)가 없다: %s" % [label, w, _banner])
	GameEvents.announcement.disconnect(_on_banner)
	assert_ge(seen.size(), 2, "%s: 열두 번에 등급이 여러 가지 나온다(%s)" % [label, seen.keys()])


func test_maw_banner_names_the_real_grade() -> void:
	await _start([] as Array[StringName], RegionDB.PERCY, "Supply_maw")
	await _check(game.field.mire_arena, "늪턱 구렁")


func test_sphinx_banner_names_the_real_grade() -> void:
	await _start([&"mire_maw"] as Array[StringName], RegionDB.PYRAMID, "Supply_sphinx_door")
	await _check(game.pyramid.arena, "스핑크스")


func test_beast_king_banner_names_the_real_grade() -> void:
	await _start([&"mire_maw", &"sphinx"] as Array[StringName], RegionDB.JUNGLE, "Supply_jungle_gate")
	await _check(game.jungle.arena, "동물의 왕-국")


func test_ruined_robot_banner_names_the_real_grade() -> void:
	await _start([&"mire_maw", &"sphinx", &"beast_kingdom"] as Array[StringName], RegionDB.CITADEL, "Supply_citadel_gate")
	await _check(game.citadel.arena, "파멸된 로봇")
