extends TestCase
## 플레이어 상태이상 규칙(사장님 결정): 출혈·독·화상은 걸려 있는 동안 일정 간격으로 최대 HP의 %씩 꾸준히 피해,
## 시간이 지나면 저절로 풀리고, 또 걸리면 겹친다. 빙결·감전은 지속 피해가 없다. 적은 예전 규칙 그대로.

const T := StatusEffects.Type
const DT := 1.0 / 60.0


func _player_status(max_hp: float = 100.0) -> StatusEffects:
	var s := StatusEffects.new()
	s.player_rules = true
	s.max_hp = max_hp
	return s


## 걸린 뒤 seconds초 동안 받은 피해와 피해가 들어온 번 수
func _run(s: StatusEffects, seconds: float, moving: bool = false) -> Array:
	var total := 0.0
	var ticks := [0]
	var on_tick := func(_t: int, _a: float) -> void: ticks[0] += 1
	s.dot_ticked.connect(on_tick)
	for i in roundi(seconds / DT):
		total += s.tick(DT, moving)
	s.dot_ticked.disconnect(on_tick)
	return [total, ticks[0]]


func test_poison_ticks_steadily_and_wears_off() -> void:
	var s := _player_status()
	var ended: Array[int] = []
	s.ended.connect(func(t: int) -> void: ended.append(t))
	s.force_trigger(T.POISON)
	var row: Dictionary = StatusEffects.PLAYER_DOT[T.POISON]
	assert_near(s.get_remaining(T.POISON), row.duration)
	var first := _run(s, 1.05)
	assert_eq(first[1], 1, "1초마다 한 번")
	assert_near(first[0], 100.0 * row.ratio, 0.001, "최대 HP의 %")
	var rest := _run(s, row.duration)
	assert_false(s.is_active(T.POISON), "시간이 지나면 저절로 풀린다")
	assert_eq(ended, [T.POISON] as Array[int])
	var total: float = first[0] + rest[0]
	assert_near(total, 100.0 * row.ratio * row.duration / row.interval, 0.01, "모두 %.1f" % total)
	assert_eq(int(first[1]) + int(rest[1]), roundi(row.duration / row.interval))


## Lv 1(HP 100)에서 한 번 걸린 것으로는 죽지 않는다(방치하면 위험할 만큼은 아프다).
func test_single_status_does_not_kill_at_level_one() -> void:
	for type in StatusEffects.PLAYER_DOT:
		var s := _player_status(100.0)
		s.force_trigger(type)
		var total: float = _run(s, 20.0, true)[0]
		assert_lt(total, 40.0, "%s 한 번: %.1f" % [StatusEffects.type_name(type), total])
		assert_gt(total, 10.0, "%s 한 번도 꽤 아프다: %.1f" % [StatusEffects.type_name(type), total])


func test_reapply_stacks_up_to_three_and_refreshes() -> void:
	var s := _player_status()
	s.force_trigger(T.POISON)
	_run(s, 5.0)
	assert_true(s.add_buildup(T.POISON, 100.0), "걸려 있어도 다시 쌓여 발동한다")
	assert_eq(s.stack_count(T.POISON), 2, "겹친다")
	assert_near(s.get_remaining(T.POISON), StatusEffects.PLAYER_DOT[T.POISON].duration, 0.001, "남은 시간이 처음으로")
	s.force_trigger(T.POISON)
	s.force_trigger(T.POISON)
	assert_eq(s.stack_count(T.POISON), StatusEffects.MAX_STACKS, "최대 3겹")
	assert_near(s.dot_tick_damage(T.POISON), 100.0 * StatusEffects.PLAYER_DOT[T.POISON].ratio * 3.0, 0.001)
	_run(s, 13.0)
	assert_eq(s.stack_count(T.POISON), 0, "풀리면 겹침도 사라진다")


func test_damage_scales_with_max_hp() -> void:
	var s := _player_status(600.0)
	s.force_trigger(T.BURN)
	var row: Dictionary = StatusEffects.PLAYER_DOT[T.BURN]
	var r := _run(s, row.interval + 0.01)
	assert_near(r[0], 600.0 * row.ratio, 0.001)


func test_bleed_hurts_more_when_moving_and_acting() -> void:
	var s := _player_status()
	s.force_trigger(T.BLEED)
	var still: float = _run(s, 1.01, false)[0]
	var moving: float = _run(s, 1.0, true)[0]
	assert_near(moving, still * StatusEffects.PLAYER_DOT[T.BLEED].moving_mult, 0.001)
	assert_near(s.on_action(), 100.0 * StatusEffects.PLAYER_DOT[T.BLEED].action_ratio)


func test_chill_and_shock_have_no_damage_over_time() -> void:
	var s := _player_status()
	s.force_trigger(T.CHILL)
	s.force_trigger(T.SHOCK)
	assert_eq(_run(s, 3.0)[0], 0.0, "빙결·감전은 지속 피해가 없다")
	assert_near(s.shock_burst_damage(), maxf(StatusEffects.SHOCK_BURST, 100.0 * StatusEffects.PLAYER_SHOCK_BURST_RATIO))


func test_enemy_rules_unchanged() -> void:
	var s := StatusEffects.new()
	s.add_buildup(T.POISON, 100.0)
	assert_false(s.add_buildup(T.POISON, 100.0), "적은 걸려 있는 동안 다시 쌓이지 않는다")
	assert_near(s.tick(0.5, false), StatusEffects.POISON_DPS * 0.5, 0.0001, "적은 매 프레임 지속 피해")
	assert_eq(s.stack_count(T.POISON), 1)
