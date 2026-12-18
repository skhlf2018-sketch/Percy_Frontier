extends TestCase
## 8지역 보스 「오류」의 거짓말하는 체력바(LyingBar, 사장님 결정): 보이는 수치만 틀리고, 진짜를 알아챌 단서가 있다.


func test_truthful_window_each_cycle() -> void:
	for cycle in 8:
		var t0 := float(cycle) * LyingBar.PERIOD
		assert_true(LyingBar.is_truthful(t0 + 0.1), "구간 %d 맨 앞은 정직" % cycle)
		assert_true(LyingBar.is_truthful(t0 + LyingBar.TRUTH_TIME - 0.05))
		assert_false(LyingBar.is_truthful(t0 + LyingBar.TRUTH_TIME + 0.1), "그 뒤는 거짓말")
		for r: float in [1.0, 0.73, 0.4, 0.05]:
			assert_near(LyingBar.shown_ratio(r, t0 + 0.5), r, 0.0001, "정직한 순간에는 진짜(%s)" % r)


func test_every_mode_lies_somewhere() -> void:
	var modes := {}
	for cycle in LyingBar.MODES:
		var t := float(cycle) * LyingBar.PERIOD + LyingBar.TRUTH_TIME + 1.3
		modes[LyingBar.mode_at(t)] = true
		var lied := false
		for r: float in [0.9, 0.6, 0.3, 0.1]:
			if absf(LyingBar.shown_ratio(r, t) - r) > 0.05:
				lied = true
		assert_true(lied, "방식 %d(%s)은 거짓말을 한다" % [LyingBar.mode_at(t), LyingBar.mode_name(t)])
	assert_eq(modes.size(), LyingBar.MODES, "구간마다 방식이 차례로 바뀐다")
	# 방식별 모양: 부풀림은 진짜보다 많게, 거꾸로는 깎일수록 차오르고, 멈춤은 99%
	var t_inflate := LyingBar.TRUTH_TIME + 1.0
	assert_eq(LyingBar.mode_at(t_inflate), 0)
	assert_near(LyingBar.shown_ratio(0.4, t_inflate), 0.4 + LyingBar.INFLATE, 0.0001)
	var t_rev := LyingBar.PERIOD + LyingBar.TRUTH_TIME + 1.0
	assert_gt(LyingBar.shown_ratio(0.2, t_rev), LyingBar.shown_ratio(0.8, t_rev), "거꾸로: 깎일수록 차오른다")
	var t_frozen := LyingBar.PERIOD * 2.0 + LyingBar.TRUTH_TIME + 1.0
	assert_near(LyingBar.shown_ratio(0.12, t_frozen), LyingBar.FROZEN, 0.0001)


## 보이는 값은 늘 0~1이고, 살아 있으면 빈 체력바(0)를 보이지 않으며, 쓰러지면 0이다. 천천히만 움직인다(깜빡임 없음).
func test_shown_ratio_bounds_and_smooth() -> void:
	var t := 0.0
	var last := LyingBar.shown_ratio(0.5, 0.0)
	while t < LyingBar.PERIOD * LyingBar.MODES * 2.0:
		for r: float in [1.0, 0.5, 0.01]:
			var v := LyingBar.shown_ratio(r, t)
			if LyingBar.is_truthful(t):
				assert_near(v, r, 0.0001, "정직한 순간에는 진짜")
			else:
				assert_ge(v, LyingBar.MIN_SHOWN, "거짓말이라도 빈 체력바는 보이지 않는다")
			assert_le(v, 1.0)
		assert_eq(LyingBar.shown_ratio(0.0, t), 0.0, "쓰러지면 0")
		var now := LyingBar.shown_ratio(0.5, t)
		# 구간이 바뀌는 순간 말고는 한 프레임(1/60초)에 크게 뛰지 않는다.
		if fmod(t, LyingBar.PERIOD) > 0.05 and absf(fmod(t, LyingBar.PERIOD) - LyingBar.TRUTH_TIME) > 0.05:
			assert_lt(absf(now - last), 0.02, "t=%.2f 깜빡이지 않는다" % t)
		last = now
		t += 1.0 / 60.0


func test_name_glitches_only_while_lying() -> void:
	assert_eq(LyingBar.shown_name("오류", 0.5), "오류", "정직한 순간에는 그대로")
	var lying := LyingBar.shown_name("오류", LyingBar.TRUTH_TIME + 1.0)
	assert_ne(lying, "오류")
	assert_true(lying.contains("#"), "거짓말하는 동안은 이름이 깨진다")
	assert_eq(LyingBar.mode_name(0.5), "정직")


func test_shards_follow_true_health() -> void:
	assert_eq(LyingBar.shards_left(1.0), LyingBar.SHARDS)
	assert_eq(LyingBar.shards_left(0.5), LyingBar.SHARDS / 2)
	assert_eq(LyingBar.shards_left(0.51), LyingBar.SHARDS / 2 + 1)
	assert_eq(LyingBar.shards_left(0.001), 1, "조금이라도 남으면 한 조각")
	assert_eq(LyingBar.shards_left(0.0), 0)
	var prev := LyingBar.SHARDS
	for i in 101:
		var n := LyingBar.shards_left(1.0 - float(i) / 100.0)
		assert_le(n, prev, "진짜 체력이 줄면 조각도 준다(늘지 않는다)")
		prev = n
