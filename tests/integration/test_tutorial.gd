extends TestCase
## 조작 튜토리얼(사장님 결정): 실제 게임 장면에서 입력을 넣어 처음부터 끝까지 통과하고,
## 건너뛰기·저장/불러오기·옛 저장·다시 하기가 맞게 동작하는지 본다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_tutorial"

var game: Game
var _prev_dir := ""
var _held: Array[StringName] = []


func before_each() -> void:
	Settings.load_settings("user://test_tutorial.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)


func after_each() -> void:
	for a in _held.duplicate():
		_release(a)
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	await wait_frames(2)
	TimeFx.reset()
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	Game.next_new_game = {}
	Game.next_load = {}
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_tutorial.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(config := {}, doc := {}) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.new_game_config = config
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(4)


func _new_character() -> void:
	await _start({"name": "하람", "origin": &"marksman", "appearance": {}})
	game.intro.skip()
	await wait_seconds(IntroSequence.FADE_TIME + 0.3)


# --- 입력 넣기 ---

func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	ev.strength = 1.0
	Input.parse_input_event(ev)
	if not _held.has(action):
		_held.append(action)


func _release(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = false
	Input.parse_input_event(ev)
	_held.erase(action)


func _tap(action: StringName) -> void:
	_press(action)
	await wait_physics_frames(3)
	_release(action)
	await wait_physics_frames(2)


func _guide() -> TutorialGuide:
	return game.tutorial


func _step() -> StringName:
	return _guide().flow.current_id() if game.is_tutorial_running() else &""


## 지금 단계를 통과해 다음 단계가 보일 때까지(확인 표시 시간 포함) 기다린다.
func _wait_next(from: StringName, timeout: float = 8.0) -> bool:
	var t := 0.0
	while _step() == from and t < timeout:
		await wait_physics_frames(1)
		t += 1.0 / 60.0
	if _step() == from:
		return false
	await wait_seconds(TutorialGuide.CHEER_TIME + 0.15)
	return true


## 플레이어를 허수아비에서 dist만큼 떨어진 곳에 세우고 허수아비의 몸통(높이 h)을 보게 한다.
func _face_dummy(dist: float, h: float = 1.25) -> void:
	var p := game.player
	var d := _guide().dummy
	var away := p.global_position - d.global_position
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3.BACK
	var spot := d.global_position + away.normalized() * dist
	p.global_position = Pickup.ground_below(p, spot + Vector3.UP * 2.0, 20.0) + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	await wait_physics_frames(3)
	_look_at(d.global_position + Vector3.UP * h)


func _look_at(point: Vector3) -> void:
	var p := game.player
	var eye := p.get_eye_position()
	var to := point - eye
	p.yaw = atan2(-to.x, -to.z)
	p.pitch = atan2(to.y, Vector2(to.x, to.z).length())


## 허수아비의 전조가 progress 이상 진행될 때까지 기다린다(전조가 뜨면 true).
func _wait_telegraph(progress: float, timeout: float = 6.0) -> bool:
	var t := 0.0
	while t < timeout:
		var info := _guide().dummy.telegraph_info()
		if not info.is_empty() and float(info.progress) >= progress:
			return true
		await wait_physics_frames(1)
		t += 1.0 / 60.0
	return false


func test_full_run_with_real_inputs() -> void:
	await _new_character()
	assert_true(game.is_tutorial_running(), "새 캐릭터는 도입부 뒤에 튜토리얼이 나온다")
	assert_eq(GameState.tutorial, TutorialFlow.PENDING)
	var p := game.player
	var panel := _guide().panel
	assert_true(panel.step_text().contains("둘러봐요"), "첫 할 일: %s" % panel.step_text())
	assert_true(panel.key_texts().has(Settings.binding_text(&"move_forward")), "키 이름은 키 설정에서 읽는다: %s" % [panel.key_texts()])

	# 1. 걷기·둘러보기
	_press(&"move_forward")
	for i in 60:
		p.yaw += 0.03
		await wait_physics_frames(1)
	_release(&"move_forward")
	assert_true(await _wait_next(&"move"), "걷고 둘러보면 통과")
	assert_eq(_step(), &"sprint")
	assert_eq(panel.cheer_text(), "", "확인 표시는 잠깐만")

	# 2. 달리기
	_press(&"move_forward")
	_press(&"sprint")
	await wait_seconds(2.2)
	_release(&"sprint")
	_release(&"move_forward")
	assert_true(await _wait_next(&"sprint"), "달리면 통과")

	# 3. 점프 2번
	await _tap(&"jump")
	await wait_seconds(1.0)
	await _tap(&"jump")
	assert_true(await _wait_next(&"jump"), "두 번 뛰면 통과")

	# 4. 구르기 2번
	await _tap(&"dodge")
	await wait_seconds(0.8)
	await _tap(&"dodge")
	assert_true(await _wait_next(&"dodge"), "두 번 구르면 통과")

	# 5. 빨간 ▲ 공격을 굴러서 피하기 2번(가만히 있으면 맞고 통과하지 못한다)
	assert_eq(_step(), &"evade")
	assert_not_null(_guide().dummy, "연습 허수아비가 선다")
	assert_eq(_guide().dummy.mode, PracticeDummy.Mode.HEAVY)
	await _face_dummy(2.5)
	assert_true(await _wait_telegraph(0.2), "가까이 가면 공격한다")
	assert_false(_guide().dummy.parry_skill_works(), "빨간 ▲: 패리가 통하지 않는다")
	var hp_before := p.stats.hp
	await wait_seconds(1.2)
	assert_lt(p.stats.hp, hp_before, "가만히 있으면 맞는다")
	assert_eq(_step(), &"evade", "맞으면 통과가 아니다")
	assert_gt(p.stats.hp, p.stats.max_hp * 0.3, "피해는 아주 작다")
	for i in 2:
		await _face_dummy(2.5)
		assert_true(await _wait_telegraph(0.72), "전조")
		await _tap(&"dodge")
		await wait_seconds(0.9)
	assert_true(await _wait_next(&"evade"), "두 번 굴러 피하면 통과")

	# 6. 쏘기 3번
	assert_eq(_step(), &"shoot")
	assert_false(p.weapons.is_melee_equipped(), "총을 든다")
	await _face_dummy(5.0)
	_press(&"fire")
	await wait_seconds(1.0)
	_release(&"fire")
	assert_true(await _wait_next(&"shoot"), "세 번 맞히면 통과")

	# 7. 정조준해서 2번
	assert_eq(_step(), &"aim")
	await _face_dummy(5.0)
	_press(&"aim")
	await wait_seconds(0.6)
	assert_true(p.weapons.is_aiming(), "정조준")
	_press(&"fire")
	await wait_seconds(0.8)
	_release(&"fire")
	_release(&"aim")
	assert_true(await _wait_next(&"aim"), "정조준한 채 맞히면 통과")

	# 8. 재장전
	assert_eq(_step(), &"reload")
	var gun := p.weapons.current_gun()
	assert_lt(gun.mag, gun.capacity, "재장전할 수 있게 탄창이 비어 있다")
	await _tap(&"reload")
	assert_true(await _wait_next(&"reload"), "재장전하면 통과")

	# 9. 근접 2번
	assert_eq(_step(), &"melee")
	await wait_seconds(gun.reload_total)
	await _tap(&"weapon_3")
	await wait_seconds(0.6)
	assert_true(p.weapons.is_melee_equipped())
	for i in 3:
		if _step() != &"melee":
			break
		await _face_dummy(1.4, 1.1)
		await _tap(&"fire")
		await wait_seconds(0.9)
	assert_true(await _wait_next(&"melee"), "두 번 베면 통과")

	# 10. 막기
	assert_eq(_step(), &"block")
	assert_eq(_guide().dummy.mode, PracticeDummy.Mode.LIGHT)
	await _face_dummy(2.5)
	_press(&"aim")
	var t := 0.0
	while _step() == &"block" and t < 8.0:
		await wait_physics_frames(1)
		_look_at(_guide().dummy.global_position + Vector3.UP * 1.25)
		t += 1.0 / 60.0
	_release(&"aim")
	assert_true(await _wait_next(&"block"), "공격을 막으면 통과")

	# 11. 패리(공명은 튜토리얼이 채워 준다)
	assert_eq(_step(), &"parry")
	await wait_physics_frames(2)
	assert_ge(p.stats.resonance, 50.0, "공명이 모자라 못 쓰는 일이 없다")
	var slot := GameState.skill_slots.find(GameState.PARRY_SKILL)
	assert_ge(slot, 0)
	await _face_dummy(2.5)
	assert_true(await _wait_telegraph(0.72), "노란 ◇ 전조")
	assert_true(_guide().dummy.parry_skill_works(), "노란 ◇: 패리가 통한다")
	var dummy_hp := _guide().dummy.hp
	var player_hp := p.stats.hp
	await _tap(StringName("skill_%d" % (slot + 1)))
	t = 0.0
	while _step() == &"parry" and t < 3.0:
		await wait_physics_frames(1)
		t += 1.0 / 60.0
	assert_ne(_step(), &"parry", "받아치면 통과")
	assert_near(p.stats.hp, player_hp, 0.01, "받아치면 피해 0")
	assert_lt(_guide().dummy.hp, dummy_hp - 0.01, "20%를 되돌려 준다")
	await wait_seconds(TutorialGuide.CHEER_TIME + 0.15)

	# 12. 회복약
	assert_eq(_step(), &"heal")
	assert_null(_guide().dummy, "더 쓰지 않는 허수아비는 치운다")
	assert_lt(p.stats.hp, p.stats.max_hp, "회복약을 쓸 수 있게 조금 다쳐 있다")
	await _tap(&"consumable_1")
	assert_true(await _wait_next(&"heal"), "회복약을 쓰면 통과")

	# 13. 은화 줍기(걸어가서)
	assert_eq(_step(), &"loot")
	var loot := _guide()._loot
	assert_not_null(loot, "연습용 은화가 떨어져 있다")
	await wait_seconds(1.0)
	assert_eq(_step(), &"loot", "멀리 있어서 저절로 주워지지 않는다")
	var silver := GameState.silver
	_look_at(loot.global_position)
	p.pitch = 0.0
	_press(&"move_forward")
	t = 0.0
	while _step() == &"loot" and t < 8.0:
		await wait_physics_frames(1)
		if is_instance_valid(loot):
			_look_at(loot.global_position)
			p.pitch = 0.0
		t += 1.0 / 60.0
	_release(&"move_forward")
	assert_true(await _wait_next(&"loot"), "주우면 통과")
	assert_eq(GameState.silver, silver + TutorialGuide.LOOT_SILVER)

	# 14. 공명 장치 열기
	assert_eq(_step(), &"device")
	await _tap(&"status_window")
	assert_true(game.menus.status_window.visible, "Tab으로 공명 장치가 열린다")
	game.menus.close_all()
	await wait_physics_frames(3)
	assert_false(game.is_tutorial_running(), "끝")
	assert_eq(GameState.tutorial, TutorialFlow.DONE, "끝낸 것이 저장 상태에 남는다")
	assert_true(panel.step_text().contains("보스"), "마무리 한 줄: %s" % panel.step_text())
	assert_null(_guide().dummy, "허수아비를 치운다")
	await wait_seconds(TutorialGuide.FINISH_SHOW + 0.3)
	assert_false(is_instance_valid(game.tutorial), "마무리 화면도 사라진다")

	# 저장했다가 불러오면 다시 나오지 않는다.
	assert_true(game.save_to("2"), "저장")
	var doc := SaveSystem.read("2")
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start({}, doc)
	await wait_physics_frames(10)
	assert_false(game.is_tutorial_running(), "끝낸 캐릭터에는 다시 나오지 않는다")


func test_hold_skip_key_and_never_again() -> void:
	await _new_character()
	assert_true(game.is_tutorial_running())
	_press(&"tutorial_skip")
	await wait_seconds(TutorialFlow.SKIP_HOLD * 0.5)
	assert_true(game.is_tutorial_running(), "잠깐 누르면 건너뛰지 않는다")
	await wait_seconds(TutorialFlow.SKIP_HOLD * 0.7)
	_release(&"tutorial_skip")
	await wait_frames(2)
	assert_false(game.is_tutorial_running(), "길게 누르면 건너뛴다")
	assert_eq(GameState.tutorial, TutorialFlow.SKIPPED)
	assert_true(game.save_to("1"))
	var doc := SaveSystem.read("1")
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start({}, doc)
	await wait_physics_frames(10)
	assert_false(game.is_tutorial_running(), "건너뛴 캐릭터에는 다시 나오지 않는다")
	# 일시정지 메뉴 → 다시 하기
	game.open_pause()
	assert_true(game.menus.pause_menu._tutorial_button.visible)
	assert_eq(game.menus.pause_menu._tutorial_button.text, "튜토리얼 다시 하기")
	game.menus.pause_menu._tutorial_button.pressed.emit()
	await wait_frames(2)
	assert_false(runner.get_tree().paused, "메뉴를 닫고 시작한다")
	assert_true(game.is_tutorial_running(), "다시 할 수 있다")
	assert_eq(_step(), &"move", "처음부터")
	game.open_pause()
	assert_eq(game.menus.pause_menu._tutorial_button.text, "튜토리얼 건너뛰기", "하는 중에는 건너뛰기")
	game.menus.pause_menu._tutorial_button.pressed.emit()
	await wait_frames(2)
	assert_false(game.is_tutorial_running())
	assert_eq(GameState.tutorial, TutorialFlow.SKIPPED)


func test_save_midway_resumes_and_old_save_never_shows() -> void:
	await _new_character()
	_guide().flow.feed(&"move", 10.0)
	_guide().flow.feed(&"look", 10.0)
	await wait_seconds(TutorialGuide.CHEER_TIME + 0.2)
	assert_eq(_step(), &"sprint")
	assert_eq(GameState.tutorial_step, 1)
	assert_true(game.save_to("1"), "튜토리얼 중에도 저장할 수 있다")
	var doc := SaveSystem.read("1")
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start({}, doc)
	await wait_physics_frames(5)
	assert_true(game.is_tutorial_running(), "도중에 저장한 캐릭터는 이어 한다")
	assert_eq(_step(), &"sprint", "저장한 단계부터")
	# 튜토리얼이 생기기 전의 저장(튜토리얼 기록이 없다)
	game.queue_free()
	await wait_frames(2)
	var old: Dictionary = doc.duplicate(true)
	(old.game.state as Dictionary).erase("tutorial")
	(old.game.state as Dictionary).erase("tutorial_step")
	GameState.reset_session()
	await _start({}, old)
	await wait_physics_frames(5)
	assert_false(game.is_tutorial_running(), "이미 진행한 옛 캐릭터에는 나오지 않는다")
	assert_eq(GameState.tutorial, TutorialFlow.DONE)


func test_training_and_plain_field_have_no_tutorial() -> void:
	GameState.reset_session()
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	runner.add_child(game)
	await wait_physics_frames(5)
	assert_false(game.is_tutorial_running(), "캐릭터 없이 연 필드(자동 점검·스크린샷)에는 나오지 않는다")
	game.queue_free()
	await wait_frames(2)
	game = GAME.instantiate()
	game.mode = Game.Mode.TRAINING
	runner.add_child(game)
	await wait_physics_frames(5)
	assert_false(game.is_tutorial_running(), "훈련장에는 나오지 않는다")
	game.open_pause()
	assert_false(game.menus.pause_menu._tutorial_button.visible, "훈련장에서는 다시 하기도 없다")


## 주임 검사(QA 12): 퀴즈 창(세디아)이 뜨면 가운데가 겹치므로 튜토리얼 창과 표시를 숨기고, 닫히면 다시 보인다.
func test_panel_hides_while_quiz_is_open() -> void:
	await _new_character()
	assert_true(game.is_tutorial_running())
	var panel := _guide().panel
	await wait_physics_frames(3)
	assert_true(panel.visible, "퀴즈가 없으면 튜토리얼 창이 보인다")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var session := QuizSession.create(MathQuiz.make(MathQuiz.Level.EASY, rng), 30.0, "시험")
	assert_true(game.player.pose_quiz(session), "퀴즈를 낸다")
	await wait_frames(3)
	assert_true(game.hud.quiz_panel.visible, "퀴즈 창이 뜬다")
	assert_false(panel.visible, "퀴즈 창이 떠 있는 동안 튜토리얼 창은 숨는다(보기를 가리지 않게)")
	game.player.cancel_quiz()
	await wait_seconds(QuizPanel.RESULT_TIME + 0.4)
	assert_false(game.hud.quiz_panel.visible, "퀴즈가 끝나면 퀴즈 창이 닫힌다")
	assert_true(panel.visible, "퀴즈가 끝나면 튜토리얼 창이 다시 보인다")
	assert_true(game.is_tutorial_running(), "튜토리얼은 그대로 이어진다")


## 단계 번호로 바로 가서 시작한다(저장에서 이어 하는 것과 같은 길).
func _restart_at(step: int) -> void:
	if game.is_tutorial_running():
		game.skip_tutorial()
	await wait_frames(3)
	if is_instance_valid(game.tutorial):
		game.tutorial.queue_free()
	game.tutorial = null
	await wait_frames(3)
	game.start_tutorial(step)
	await wait_physics_frames(4)


## 주임 검사(QA 12): 튜토리얼에서 남은 연습 물건(허수아비·은화·창)이 있는지 센다.
func _leftovers() -> Dictionary:
	var dummies := 0
	for n in runner.get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if n is PracticeDummy and not n.is_queued_for_deletion():
			dummies += 1
	var silver := 0
	for n in runner.get_tree().get_nodes_in_group(&"pickups"):
		if n is Pickup and (n as Pickup).kind == Pickup.Kind.SILVER and not n.is_queued_for_deletion():
			silver += 1
	var panels := 0
	for n in game.find_children("*", "TutorialPanel", true, false):
		if not n.is_queued_for_deletion():
			panels += 1
	return {"dummy": dummies, "silver": silver, "panel": panels}


func test_skip_leaves_no_dummy_silver_or_panel_behind() -> void:
	await _new_character()
	for step in [4, 10, 12]:
		await _restart_at(step)
		await wait_seconds(1.0)
		var running := _leftovers()
		assert_eq(running.panel, 1, "단계 %d: 하는 중에는 창이 하나" % step)
		if step == 4 or step == 10:
			assert_eq(running.dummy, 1, "단계 %d: 허수아비가 있다" % step)
		if step == 12:
			assert_eq(running.silver, 1, "은화 단계: 은화가 있다")
		game.skip_tutorial()
		await wait_seconds(0.5)
		var left := _leftovers()
		assert_eq(left.dummy, 0, "단계 %d를 건너뛰면 허수아비가 남지 않는다" % step)
		assert_eq(left.silver, 0, "단계 %d를 건너뛰면 은화가 남지 않는다" % step)
		assert_eq(left.panel, 0, "단계 %d를 건너뛰면 창이 남지 않는다" % step)
		assert_eq(GameState.tutorial, TutorialFlow.SKIPPED)


func test_dummy_is_put_back_in_front_when_player_runs_far() -> void:
	await _new_character()
	await _restart_at(5)
	await wait_seconds(0.5)
	var d := _guide().dummy
	assert_not_null(d, "허수아비가 선다")
	var p := game.player
	var far := d.global_position + Vector3(70.0, 0.0, 0.0)
	p.global_position = Pickup.ground_below(p, far + Vector3.UP * 3.0, 60.0) + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	await wait_seconds(1.0)
	var d2 := _guide().dummy
	assert_not_null(d2, "멀리 도망쳐도 허수아비가 있다")
	if d2:
		var dist := Vector2(d2.global_position.x - p.global_position.x, d2.global_position.z - p.global_position.z).length()
		assert_lt(dist, 12.0, "멀리 가면 허수아비가 앞에 다시 선다 (%.1f m)" % dist)
	assert_true(game.is_tutorial_running())
