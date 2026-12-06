extends TestCase
## 의뢰 기록(QuestLog), 재료 드롭 표(ItemDB), 보관함과 지도 기록의 저장.


func after_each() -> void:
	GameState.reset_session()


func test_item_step_counts_items_already_owned() -> void:
	GameState.add_item(&"stone_scale", 5)
	var q := GameState.quests
	q.start(&"main_signal")
	q.notify(&"area", &"percy")
	assert_true(q.try_talk_step(&"main_signal", &"clerk"))
	assert_eq(q.step_of(&"main_signal"), 3, "이미 가진 재료는 받자마자 인정한다(§17.2)")


func test_talk_step_needs_items_to_consume() -> void:
	var q := GameState.quests
	q.start(&"herb_basket")
	GameState.add_item(&"herb_basket")
	assert_eq(q.step_of(&"herb_basket"), 1)
	GameState.remove_item(&"herb_basket")
	assert_false(q.try_talk_step(&"herb_basket", &"innkeeper"), "건넬 물건이 없으면 넘어가지 않는다")
	assert_false(q.try_talk_step(&"herb_basket", &"clerk"), "다른 주민과는 넘어가지 않는다")
	GameState.add_item(&"herb_basket")
	assert_true(q.try_talk_step(&"herb_basket", &"innkeeper"))
	assert_true(q.is_done(&"herb_basket"))


func test_wrong_kill_target_does_not_count() -> void:
	var q := GameState.quests
	q.start(&"rabbit_trouble")
	q.notify(&"kill", &"rock_charger")
	assert_eq(q.count_of(&"rabbit_trouble"), 0)
	q.notify(&"kill", &"killer_rabbit")
	assert_eq(q.count_of(&"rabbit_trouble"), 1)


func test_unique_tracking_quest_is_gone() -> void:
	assert_false(QuestDB.has(&"night_silence"), "유니크 추적 의뢰는 없앴다")
	var q := GameState.quests
	assert_false(q.start(&"night_silence"))
	for id: StringName in QuestDB.QUESTS:
		for step: Dictionary in QuestDB.steps(id):
			assert_true(step.type in [&"area", &"talk", &"kill", &"item", &"boss"], "%s: 단계 종류 %s" % [id, step.type])


func test_boss_step_counts_defeat_before_accepting() -> void:
	GameState.record_boss(&"mire_maw", "defeated")
	var q := GameState.quests
	q.start(&"mire_maw_hunt")
	assert_true(q.try_talk_step(&"mire_maw_hunt", &"hunter"))
	assert_eq(q.step_of(&"mire_maw_hunt"), 2, "먼저 쓰러뜨린 보스는 단계에 들어서자마자 인정한다")


func test_completion_grants_rewards_once() -> void:
	var q := GameState.quests
	q.start(&"rabbit_trouble")
	for i in 6:
		q.notify(&"kill", &"killer_rabbit")
	assert_true(q.try_talk_step(&"rabbit_trouble", &"clerk"))
	assert_eq(GameState.silver, 400)
	assert_false(q.start(&"rabbit_trouble"), "끝난 의뢰는 다시 받지 않는다")
	assert_false(q.try_talk_step(&"rabbit_trouble", &"clerk"))
	assert_eq(GameState.silver, 400, "보상은 한 번만")


func test_quest_log_round_trip() -> void:
	var q := GameState.quests
	q.start(&"rabbit_trouble")
	q.notify(&"kill", &"killer_rabbit", 2)
	q.start(&"herb_basket")
	q.tracked = &"rabbit_trouble"
	GameState.add_item(&"rabbit_fur", 4)
	GameState.add_silver(33)
	GameState.reveal_map(Vector2(10, 10), 30.0)
	GameState.grant_title(&"maw_hunter")
	var d := GameState.to_dict()
	var json := JSON.stringify(d)
	GameState.reset_session()
	var parsed: Dictionary = JSON.parse_string(json)
	GameState.from_dict(parsed)
	q = GameState.quests
	assert_true(q.is_active(&"rabbit_trouble"))
	assert_eq(q.count_of(&"rabbit_trouble"), 2)
	assert_eq(q.tracked, &"rabbit_trouble")
	assert_eq(GameState.item_count(&"rabbit_fur"), 4)
	assert_eq(GameState.silver, 33)
	assert_true(GameState.is_map_revealed(Vector2(10, 10)), "지도 기록이 저장된다")
	assert_false(GameState.is_map_revealed(Vector2(200, -200)))
	assert_true(GameState.titles.has(&"maw_hunter"), "칭호가 저장된다")
	assert_false(d.has("clues") or d.has("unique_log") or d.has("marks"), "유니크 기록은 더 저장하지 않는다")


func test_old_save_with_unique_records_loads_cleanly() -> void:
	# 유니크 사건이 있던 시절의 저장: 단서·유니크 기록·각인·없어진 칭호·추적 의뢰가 들어 있다.
	var old := GameState.to_dict()
	old["clues"] = ["claw_marks", "explorer_journal", "night_glimpse"]
	old["unique_log"] = {"night_predator": {"sighted": true, "survived": true, "defeated": false, "encounters": 3}}
	old["marks"] = ["predator_mark"]
	old["titles"] = ["night_survivor", "maw_hunter"]
	old["quests"] = {"quests": {"night_silence": {"state": 1, "step": 1, "count": 0},
		"rabbit_trouble": {"state": 1, "step": 0, "count": 2}}, "tracked": "night_silence"}
	old["bestiary"] = {"night_predator": {"discovered": true, "kills": 0, "analysis": 0.0, "skill": false, "events": {}},
		"killer_rabbit": {"discovered": true, "kills": 4, "analysis": 30.0, "skill": false, "events": {}}}
	var json := JSON.stringify(old)
	GameState.reset_session()
	GameState.from_dict(JSON.parse_string(json))
	assert_eq(GameState.titles, [&"maw_hunter"] as Array[StringName], "없어진 칭호는 버리고 보스 칭호는 남긴다")
	var q := GameState.quests
	assert_false(q.is_active(&"night_silence"), "없어진 의뢰는 읽지 않는다")
	assert_true(q.is_active(&"rabbit_trouble"))
	assert_eq(q.tracked, &"rabbit_trouble", "추적하던 의뢰가 없어졌으면 다른 의뢰를 추적한다")
	assert_false(GameState.bestiary.is_discovered(&"night_predator"))
	assert_true(GameState.bestiary.is_discovered(&"killer_rabbit"))
	var again := GameState.to_dict()
	assert_false(again.has("clues") or again.has("unique_log") or again.has("marks"), "다시 저장하면 옛 기록이 사라진다")


func test_charger_always_drops_stone_scales() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 20:
		var drops := ItemDB.roll_drops(&"rock_charger", 1.0, rng)
		var scales := 0
		for d in drops:
			if d[0] == &"stone_scale":
				scales += int(d[1])
		assert_true(scales >= 2 and scales <= 3, "돌격수는 돌비늘 조각을 2~3개 남긴다")
	assert_eq(ItemDB.roll_drops(&"training_dummy", 1.0, rng).size(), 0, "표에 없는 적은 재료가 없다")


func test_reveal_map_marks_nearby_cells_only() -> void:
	assert_eq(GameState.map_explored_ratio(), 0.0)
	assert_true(GameState.reveal_map(Vector2(-182, 28), 44.0))
	assert_false(GameState.reveal_map(Vector2(-182, 28), 44.0), "이미 드러난 곳은 새로 드러나지 않는다")
	assert_true(GameState.is_map_revealed(Vector2(-182, 28)))
	assert_false(GameState.is_map_revealed(Vector2(-182, 100)))
	assert_gt(GameState.map_explored_ratio(), 0.0)
