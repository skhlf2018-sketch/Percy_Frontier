extends TestCase
## 스태미나 규칙(레벨당 1, 지구력으로 최대치가 안 오름)이 1지역 초반에 예전과 크게 달라지지 않았는지, 예전 저장을 불러오면 어떻게 되는지(주임 QA).
## 구르기는 22, 달리기는 초당 11(바뀌지 않았다). 예전 규칙은 레벨마다 +3(그리고 지구력 +3).

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_stamina_qa"

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_stamina_qa.cfg")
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_stamina_qa.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func test_qa_early_levels_budget_old_vs_new() -> void:
	assert_eq(Player.DODGE_COST, 22.0, "구르기 22")
	assert_eq(Player.SPRINT_DRAIN, 11.0, "달리기 초당 11")
	var lines: Array[String] = []
	for lv in [1, 5, 10, 14, 20]:
		var new_max := PlayerProgress.BASE_STAMINA + float(lv - 1) * PlayerProgress.STAMINA_PER_LEVEL
		var old_max := PlayerProgress.BASE_STAMINA + float(lv - 1) * 3.0
		lines.append("Lv %d: 스태미나 %.0f(예전 %.0f) → 연속 구르기 %d번(예전 %d번), 달리기 %.1f초(예전 %.1f초)" % [lv, new_max, old_max,
			int(new_max / Player.DODGE_COST), int(old_max / Player.DODGE_COST), new_max / Player.SPRINT_DRAIN, old_max / Player.SPRINT_DRAIN])
	print("[스태미나QA]\n", "\n".join(lines))
	var lv1 := PlayerProgress.new()
	assert_near(lv1.max_stamina(), 100.0, 0.001, "Lv 1은 예전과 같은 100")


func test_qa_old_save_with_big_stamina_is_clamped() -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = preload("res://tests/integration/test_city.gd").doc_with([], RegionDB.PERCY, "")
	runner.add_child(game)
	await wait_physics_frames(6)
	GameState.progress.level = 50
	GameState.progress.stats_changed.emit()
	await wait_physics_frames(2)
	game.player._last_combat = -1000.0
	assert_true(game.save_to("1"), "저장된다 (%s)" % game.save_block_reason())
	var doc := SaveSystem.read("1")
	# 예전 규칙(레벨당 +3)으로 쌓은 스태미나가 저장에 남아 있는 것처럼 만든다.
	var pd: Dictionary = doc.game.player
	var old_max := PlayerProgress.BASE_STAMINA + 49.0 * 3.0
	pd["stamina"] = old_max
	doc.game["player"] = pd
	game.queue_free()
	await wait_frames(3)
	GameState.reset_session()
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(6)
	var now_max := 100.0 + 49.0
	print("[스태미나QA] 예전 저장(Lv 50, 스태미나 %.0f)을 불러옴 → 최대 %.0f, 지금 %.0f" % [old_max, game.player.stats.max_stamina, game.player.stats.stamina])
	assert_near(game.player.stats.max_stamina, now_max, 0.01, "최대 스태미나는 새 규칙(149)")
	assert_le(game.player.stats.stamina, now_max + 0.01, "예전에 쌓인 스태미나가 새 최대를 넘지 않는다")
	assert_gt(game.player.stats.stamina, 0.0, "0으로 깎이지 않는다")
