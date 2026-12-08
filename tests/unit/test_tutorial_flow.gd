extends TestCase
## 조작 튜토리얼의 진행 규칙(TutorialFlow, 화면 없음)과 저장 상태(사장님 결정: 처음 시작할 때 구르기 등을 배운다).


func after_each() -> void:
	GameState.reset_session()


## 단계를 통과시키는 사건들(테스트용)
static func _pass_events(step: Dictionary) -> Dictionary:
	return step.get("need", {})


func test_steps_cover_what_the_boss_needs() -> void:
	var ids: Array[StringName] = []
	for s in TutorialFlow.STEPS:
		ids.append(s.id as StringName)
	for want: StringName in [&"move", &"sprint", &"jump", &"dodge", &"evade", &"shoot", &"aim", &"reload", &"melee",
			&"block", &"parry", &"heal", &"loot", &"device"]:
		assert_true(ids.has(want), "단계 %s" % want)
	assert_true(ids.find(&"dodge") < ids.find(&"evade"), "구르기를 배운 뒤 빨간 공격을 피한다")
	assert_eq(TutorialFlow.STEPS[ids.find(&"evade")].dummy, &"heavy", "구르기 연습은 빨간 ▲ 공격")
	assert_eq(TutorialFlow.STEPS[ids.find(&"parry")].dummy, &"light", "패리 연습은 노란 ◇ 공격")
	assert_true(String(TutorialFlow.STEPS[ids.find(&"parry")].text).contains("보스"), "보스에게는 안 통한다고 알린다")
	assert_true(TutorialFlow.FINISH_TEXT.contains("보스") and TutorialFlow.FINISH_TEXT.contains("굴러"), "마무리 한 줄")
	for s in TutorialFlow.STEPS:
		assert_false((s.need as Dictionary).is_empty(), "글만 읽고 넘기는 단계는 없다: %s" % s.id)
		assert_false((s.keys as Array).is_empty(), "키 표시: %s" % s.id)
		assert_lt(String(s.text).length(), 70, "짧은 글: %s" % s.id)


func test_each_step_passes_only_with_its_own_events() -> void:
	var f := TutorialFlow.new()
	f.start()
	var passed: Array[int] = []
	f.step_passed.connect(func(i: int) -> void: passed.append(i))
	for i in TutorialFlow.step_count():
		assert_eq(f.index, i)
		# 다른 단계의 사건은 무시한다.
		assert_false(f.feed(&"nothing_here", 99.0))
		var need := _pass_events(f.current())
		var keys := need.keys()
		for j in keys.size():
			var k: StringName = keys[j]
			var amount: float = need[k]
			if amount > 1.0:
				assert_false(f.feed(k, amount * 0.5), "반만 하면 아직: %s" % k)
				assert_eq(f.index, i)
			var last := j == keys.size() - 1
			assert_eq(f.feed(k, amount), last, "다 하면 통과: %s" % k)
	assert_eq(passed.size(), TutorialFlow.step_count())
	assert_true(f.is_finished)
	assert_false(f.was_skipped)
	assert_eq(f.saved_state(), TutorialFlow.DONE)
	assert_false(f.feed(&"move", 10.0), "끝난 뒤에는 무시")


func test_move_step_needs_both_walk_and_look() -> void:
	var f := TutorialFlow.new()
	f.start()
	assert_eq(f.current_id(), &"move")
	assert_false(f.feed(&"move", 50.0), "걷기만으로는 안 된다")
	assert_near(f.step_ratio(), 0.5, 0.001)
	assert_true(f.feed(&"look", 2.0), "둘러보면 통과")
	assert_eq(f.current_id(), &"sprint")
	assert_near(f.step_ratio(), 0.0, 0.001, "새 단계는 처음부터 센다")


func test_counts_and_progress_text() -> void:
	var f := TutorialFlow.new()
	f.start(2)
	assert_eq(f.current_id(), &"jump")
	assert_eq(f.progress_text(), "3 / %d" % TutorialFlow.step_count())
	assert_eq(f.count_text(), "0/2")
	f.feed(&"jump")
	assert_eq(f.count_text(), "1/2")
	f.feed(&"jump")
	assert_eq(f.current_id(), &"dodge")


func test_skip_by_holding_key() -> void:
	var f := TutorialFlow.new()
	f.start()
	var ended: Array[bool] = []
	f.finished.connect(func(skipped: bool) -> void: ended.append(skipped))
	assert_false(f.hold_skip(true, TutorialFlow.SKIP_HOLD * 0.6))
	assert_false(f.hold_skip(false, 0.1), "손을 떼면 처음부터 다시 센다")
	assert_near(f.skip_ratio(), 0.0, 0.001)
	assert_false(f.hold_skip(true, TutorialFlow.SKIP_HOLD * 0.6))
	assert_true(f.hold_skip(true, TutorialFlow.SKIP_HOLD * 0.6), "길게 누르면 건너뛴다")
	assert_true(f.is_finished and f.was_skipped)
	assert_eq(ended, [true] as Array[bool])
	assert_eq(f.saved_state(), TutorialFlow.SKIPPED)
	assert_false(f.feed(&"move", 10.0))


func test_should_run_only_when_pending() -> void:
	assert_true(TutorialFlow.should_run(TutorialFlow.PENDING))
	assert_false(TutorialFlow.should_run(TutorialFlow.DONE))
	assert_false(TutorialFlow.should_run(TutorialFlow.SKIPPED))
	assert_false(TutorialFlow.should_run(&""))


func test_new_character_pending_and_saved() -> void:
	GameState.reset_session()
	assert_eq(GameState.tutorial, TutorialFlow.DONE, "캐릭터 없는 세션(훈련장·시험)에는 나오지 않는다")
	GameState.start_new_character({"name": "하람", "origin": &"blade"})
	assert_eq(GameState.tutorial, TutorialFlow.PENDING, "새 캐릭터는 한다")
	GameState.tutorial_step = 4
	var d := GameState.to_dict()
	GameState.reset_session()
	GameState.from_dict(d)
	assert_eq(GameState.tutorial, TutorialFlow.PENDING, "도중에 저장하면 이어 한다")
	assert_eq(GameState.tutorial_step, 4)
	GameState.tutorial = TutorialFlow.SKIPPED
	d = GameState.to_dict()
	GameState.from_dict(d)
	assert_eq(GameState.tutorial, TutorialFlow.SKIPPED, "건너뛴 것도 남는다")


func test_old_save_never_shows_tutorial() -> void:
	GameState.start_new_character({"name": "예전"})
	var d := GameState.to_dict()
	d.erase("tutorial")
	d.erase("tutorial_step")
	GameState.from_dict(d)
	assert_eq(GameState.tutorial, TutorialFlow.DONE, "튜토리얼이 생기기 전에 진행한 캐릭터")
	d["tutorial"] = "이상한 값"
	GameState.from_dict(d)
	assert_eq(GameState.tutorial, TutorialFlow.DONE)
	d["tutorial"] = "pending"
	d["tutorial_step"] = 999
	GameState.from_dict(d)
	assert_eq(GameState.tutorial_step, TutorialFlow.step_count() - 1, "단계 번호는 범위 안으로")


func test_skip_key_is_rebindable_and_named() -> void:
	assert_true(InputMap.has_action(&"tutorial_skip"))
	assert_ne(Settings.binding_text(&"tutorial_skip"), "지정 안 됨")
	var found := false
	for entry in Settings.REBINDABLE:
		found = found or entry[0] == &"tutorial_skip"
	assert_true(found, "설정에서 바꿀 수 있다")


## 화면의 할 일 글은 직접 나눈 줄 그대로 들어간다(한글이 낱말 가운데서 끊기지 않게).
func test_panel_text_fits_without_extra_wrapping() -> void:
	var layer := CanvasLayer.new()
	add_to_tree(layer)
	var p := TutorialPanel.new()
	layer.add_child(p)
	await wait_frames(1)
	var texts: Array[String] = []
	for s in TutorialFlow.STEPS:
		texts.append(String(s.text).replace("{heal}", "응급 봉합제"))
	texts.append(TutorialFlow.FINISH_TEXT)
	for t in texts:
		p.show_step("1 / 14", t, ["Alt"] as Array[String], 0.5, "1/2", "건너뛰기: Enter 길게 누르기", 0.0)
		await wait_frames(2)
		assert_eq(p._text.get_line_count(), t.count("\n") + 1, "줄 수: %s" % t)
	layer.queue_free()
