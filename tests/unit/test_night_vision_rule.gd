extends TestCase
## 야간투시가 켜지는 규칙(NightVisionRule, 화면 없음). 사장님 결정: 밤의 써디 정글·포르스 시티에서 저절로 켜진다.


func test_only_jungle_and_city_outdoors() -> void:
	assert_true(NightVisionRule.applies_to(RegionDB.JUNGLE), "써디 정글")
	assert_true(NightVisionRule.applies_to(RegionDB.CITY), "포르스 시티")
	for rid: StringName in [RegionDB.PERCY, RegionDB.SEDIA, RegionDB.PYRAMID, RegionDB.CITADEL, RegionDB.PAREGO, &""]:
		assert_false(NightVisionRule.applies_to(rid), "다른 지역·실내 구역은 쓰지 않는다: %s" % rid)


func test_dark_hours() -> void:
	for h: float in [19.25, 20.0, 22.5, 23.99, 0.0, 2.0, 5.0, 5.7]:
		assert_true(NightVisionRule.is_dark_hour(h), "밤 %.2f시" % h)
	for h: float in [5.75, 6.0, 9.0, 12.0, 15.0, 18.0, 19.0, 19.2]:
		assert_false(NightVisionRule.is_dark_hour(h), "낮·해 질 녘 %.2f시" % h)
	assert_true(NightVisionRule.is_dark_hour(46.0), "24시를 넘긴 값도 하루 안으로 접는다(22시)")
	assert_false(NightVisionRule.is_dark_hour(-12.0), "음수도 접는다(12시)")


## 켜지는 시각은 DayNight의 해 높이와 맞는다: 켜질 때는 이미 빛이 거의 없고, 꺼질 때는 땅이 꽤 밝다.
func test_hours_follow_the_sun() -> void:
	var dn := DayNight.new()
	dn.hour = NightVisionRule.ON_HOUR
	assert_lt(dn.daylight(), 0.01, "켜질 때는 해가 다 졌다")
	dn.hour = NightVisionRule.OFF_HOUR
	assert_gt(dn.daylight(), 0.3, "꺼질 때는 해가 떠서 밝아졌다")
	dn.hour = 12.0
	assert_false(NightVisionRule.wanted(RegionDB.JUNGLE, dn.hour, true))
	dn.free()


func test_wanted_needs_region_night_and_setting() -> void:
	assert_true(NightVisionRule.wanted(RegionDB.JUNGLE, 22.0, true))
	assert_true(NightVisionRule.wanted(RegionDB.CITY, 3.0, true))
	assert_false(NightVisionRule.wanted(RegionDB.JUNGLE, 22.0, false), "설정을 끄면 켜지지 않는다")
	assert_false(NightVisionRule.wanted(RegionDB.CITY, 13.0, true), "낮에는 꺼진다")
	assert_false(NightVisionRule.wanted(RegionDB.PERCY, 22.0, true), "퍼시 외곽권의 밤은 그대로")
	assert_false(NightVisionRule.wanted(RegionDB.SEDIA, 22.0, true), "세디아의 밤은 그대로")
	assert_false(NightVisionRule.wanted(RegionDB.PAREGO, 22.0, true), "파레고의 밤은 그대로")
	assert_false(NightVisionRule.wanted(RegionDB.CITADEL, 22.0, true), "기계성 안은 따로 밝다")


func test_fade_is_smooth_and_bounded() -> void:
	var a := 0.0
	a = NightVisionRule.step(a, true, NightVisionRule.FADE_TIME * 0.5)
	assert_near(a, 0.5, 0.001, "반쯤 켜졌다")
	a = NightVisionRule.step(a, true, NightVisionRule.FADE_TIME)
	assert_eq(a, 1.0, "1을 넘지 않는다")
	a = NightVisionRule.step(a, false, NightVisionRule.FADE_TIME * 0.25)
	assert_near(a, 0.75, 0.001, "서서히 꺼진다")
	a = NightVisionRule.step(a, false, 100.0)
	assert_eq(a, 0.0, "0 밑으로 내려가지 않는다")
	assert_eq(NightVisionRule.step(0.3, true, -1.0), 0.3, "음수 시간은 무시")
	assert_gt(NightVisionRule.FADE_TIME, 0.5, "번쩍 바뀌지 않는다")


func test_setting_defaults_on() -> void:
	assert_true(Settings.DEFAULTS.has(&"night_vision_auto"))
	assert_eq(Settings.DEFAULTS[&"night_vision_auto"], true, "기본은 켬")


## 저격 조준경 야간투시: 밤에는 모든 지역, 감옥 세비는 늘. 「야간투시 자동」 설정과 상관없다.
func test_scope_night_vision_rule() -> void:
	assert_true(NightVisionRule.scope_wanted(RegionDB.PERCY, 22.0), "밤의 퍼시 외곽권")
	assert_true(NightVisionRule.scope_wanted(RegionDB.SEDIA, 3.0), "새벽의 세디아")
	assert_false(NightVisionRule.scope_wanted(RegionDB.PERCY, 12.0), "낮에는 검은 조준경")
	assert_true(NightVisionRule.scope_wanted(RegionDB.PRISON, 12.0), "세비는 늘")


## 화면 전체 야간투시와 조준경 야간투시가 겹치면 큰 값 하나만 쓴다(초록이 두 번 먹지 않게).
func test_scope_and_full_night_vision_do_not_stack() -> void:
	var nv := NightVision.new()
	nv.amount = 1.0
	nv.scope_amount = 1.0
	nv._apply()
	assert_true(nv.quad.visible)
	assert_near(float(nv._mat.get_shader_parameter(&"amount")), 1.0, 0.0001, "겹쳐도 세기 1")
	nv.amount = 0.0
	nv.scope_amount = 0.0
	nv._apply()
	assert_false(nv.quad.visible, "둘 다 꺼지면 숨긴다")
	nv.free()
