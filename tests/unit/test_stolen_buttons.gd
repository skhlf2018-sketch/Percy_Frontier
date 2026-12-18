extends TestCase
## 8지역 보스 「오류」의 버튼 훔치기 규칙(StolenButtons, 사장님 결정):
## 훔칠 수 있는 것은 덜 중요한 것(총 쏘기·정조준·가방 열기)뿐이고, 진짜 중요한 것(움직이기·구르기·점프·ESC·근접 공격 등)은 못 훔친다.
## ESC 메뉴를 열면 막힌 버튼이 무조건 다시 된다. 돌아오면 다시 막힌다(사장님 확정, RESUME_KEEPS_STEAL = true).
## 남겨 둔 다른 방식(false)도 시험한다.


func test_only_minor_buttons_can_be_stolen() -> void:
	var allowed: Array[StringName] = [StolenButtons.SHOOT, StolenButtons.AIM, StolenButtons.BAG]
	assert_eq(StolenButtons.STEALABLE.size(), 3, "총 쏘기·정조준·가방 열기 셋뿐")
	for b in allowed:
		assert_true(StolenButtons.can_steal(b), "%s는 훔칠 수 있다" % b)
		var sb := StolenButtons.new()
		assert_true(sb.steal(b, 5.0))
		assert_true(sb.is_blocked(b))
	assert_eq(StolenButtons.button_name(StolenButtons.SHOOT), "총 쏘기")
	assert_eq(StolenButtons.button_name(StolenButtons.AIM), "정조준(조준경)")
	assert_eq(StolenButtons.button_name(StolenButtons.BAG), "가방 열기")


func test_important_buttons_can_never_be_stolen() -> void:
	var sb := StolenButtons.new()
	for b: StringName in StolenButtons.NEVER:
		assert_false(StolenButtons.can_steal(b), "%s는 못 훔친다" % b)
		assert_false(sb.steal(b, 30.0), "%s 훔치기 실패" % b)
		assert_false(sb.is_blocked(b))
	for need: StringName in [&"move", &"dodge", &"jump", &"pause", &"melee", &"melee_quick", &"sprint", &"interact"]:
		assert_true(StolenButtons.NEVER.has(need), "금지 목록에 %s" % need)
	# 게임 입력 이름: 움직이기·구르기·점프·ESC·빠른 근접·상호작용·무기 바꾸기·스킬·재장전은 어떤 경우에도 막히지 않는다.
	for b: StringName in StolenButtons.STEALABLE:
		sb.steal(b, 30.0)
	for action: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"sprint", &"jump", &"crouch", &"dodge",
			&"pause", &"melee_quick", &"interact", &"weapon_1", &"weapon_2", &"weapon_3", &"weapon_next", &"weapon_prev",
			&"skill_1", &"skill_quick", &"reload", &"consumable_1"]:
		assert_false(sb.is_action_blocked(action), "%s는 막히지 않는다" % action)
	# 훔친 셋은 해당 입력이 막힌다(가방은 공명 장치 창을 여는 세 키)
	for action: StringName in [&"fire", &"aim", &"status_window", &"map", &"journal"]:
		assert_true(sb.is_action_blocked(action), "%s는 막힌다" % action)


func test_steal_expires_and_reports_returned() -> void:
	var sb := StolenButtons.new()
	assert_true(sb.steal(StolenButtons.SHOOT, 2.0))
	assert_true(sb.steal(StolenButtons.SHOOT, 1.0), "다시 훔치면 더 긴 쪽으로")
	assert_near(sb.time_left(StolenButtons.SHOOT), 2.0)
	assert_false(sb.steal(StolenButtons.AIM, 0.0), "0초는 훔치지 않는다")
	assert_eq(sb.stolen(), [StolenButtons.SHOOT] as Array[StringName])
	assert_eq(sb.free_buttons().size(), 2)
	assert_true(sb.tick(1.5).is_empty())
	assert_true(sb.is_blocked(StolenButtons.SHOOT))
	var back := sb.tick(0.6)
	assert_eq(back, [StolenButtons.SHOOT] as Array[StringName], "시간이 다 되면 돌아온다")
	assert_false(sb.is_blocked(StolenButtons.SHOOT))
	sb.steal(StolenButtons.BAG, 9.0)
	sb.steal(StolenButtons.AIM, 9.0)
	assert_eq(sb.clear().size(), 2, "싸움이 끝나면 모두 돌려준다")
	assert_true(sb.stolen().is_empty())


func test_default_esc_rule_is_resume_keeps_steal() -> void:
	assert_true(StolenButtons.RESUME_KEEPS_STEAL, "사장님 확정: ESC 메뉴에서는 전부 되고, 돌아오면 다시 막힌다")
	assert_eq(StolenButtons.new().resume_keeps, StolenButtons.RESUME_KEEPS_STEAL, "새로 만들면 상수를 따른다")


## 방식 1(RESUME_KEEPS_STEAL = true): ESC 메뉴가 열린 동안은 전부 되고, 돌아가면 남은 시간만큼 다시 막힌다.
func test_esc_unblocks_while_menu_open_then_blocks_again() -> void:
	var sb := StolenButtons.new()
	sb.resume_keeps = true
	sb.steal(StolenButtons.SHOOT, 6.0)
	sb.steal(StolenButtons.BAG, 6.0)
	sb.tick(1.0)
	var was := sb.on_menu_opened()
	assert_eq(was.size(), 2, "ESC를 누를 때 막혀 있던 버튼")
	assert_false(sb.is_blocked(StolenButtons.SHOOT), "ESC 메뉴가 열린 동안은 된다")
	assert_false(sb.is_blocked(StolenButtons.BAG))
	assert_false(sb.is_action_blocked(&"fire"))
	assert_true(sb.is_stolen(StolenButtons.SHOOT), "훔친 기록은 남아 있다")
	assert_near(sb.time_left(StolenButtons.SHOOT), 5.0, 0.001, "메뉴가 열린 동안(게임이 멈춤)은 시간이 줄지 않는다")
	# 게임으로 돌아가 첫 프레임이 돌면 그때부터 다시 막힌다(남은 시간만큼).
	sb.tick(0.016)
	assert_false(sb.menu_open)
	assert_true(sb.is_blocked(StolenButtons.SHOOT), "돌아가면 다시 막힌다")
	assert_near(sb.time_left(StolenButtons.SHOOT), 5.0 - 0.016, 0.001)
	sb.tick(5.0)
	assert_false(sb.is_blocked(StolenButtons.SHOOT), "남은 시간이 지나면 돌아온다")


## 방식 2(RESUME_KEEPS_STEAL = false): ESC를 누르면 풀린 채로 계속되고, 보스가 다음에 훔칠 때 다시 막힌다.
func test_esc_clears_when_resume_does_not_keep() -> void:
	var sb := StolenButtons.new()
	sb.resume_keeps = false
	sb.steal(StolenButtons.SHOOT, 6.0)
	sb.steal(StolenButtons.AIM, 6.0)
	assert_eq(sb.on_menu_opened().size(), 2)
	assert_false(sb.is_blocked(StolenButtons.SHOOT))
	sb.tick(0.016)
	assert_false(sb.is_blocked(StolenButtons.SHOOT), "돌아가도 풀린 채로 계속")
	assert_false(sb.is_blocked(StolenButtons.AIM))
	assert_true(sb.stolen().is_empty())
	assert_true(sb.steal(StolenButtons.AIM, 6.0), "보스가 다음에 훔치면")
	assert_true(sb.is_blocked(StolenButtons.AIM), "그때부터 다시 막힌다")


func test_blocked_text_mentions_esc_rule() -> void:
	var sb := StolenButtons.new()
	sb.steal(StolenButtons.SHOOT, 8.6)
	sb.resume_keeps = true
	assert_true(sb.blocked_text(StolenButtons.SHOOT).contains("9초"))
	assert_true(sb.blocked_text(StolenButtons.SHOOT).contains("ESC 메뉴가 열린 동안은 된다"))
	sb.resume_keeps = false
	assert_true(sb.blocked_text(StolenButtons.SHOOT).contains("ESC를 누르면 되찾는다"))
