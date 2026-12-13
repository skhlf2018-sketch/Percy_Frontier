extends TestCase
## 화면 색 보정표(GradeLut): 아주 약하게만 바꿔 등급 색·어두운 곳이 그대로 읽히는지


func test_black_and_white_stay() -> void:
	assert_lt(GradeLut.grade(Vector3.ZERO).length(), 0.03)
	assert_gt(GradeLut.grade(Vector3.ONE).x, 0.97)


func test_shadows_are_not_crushed() -> void:
	# 그늘 속(0.1~0.2)은 거의 그대로 남는다.
	for v: float in [0.08, 0.15, 0.22]:
		var g := GradeLut.grade(Vector3(v, v, v))
		assert_gt(g.y, v * 0.85, "어두운 회색 %.2f" % v)


func test_rarity_colors_keep_their_hue() -> void:
	for tier in ItemRarity.TABLE.size():
		var c := ItemRarity.tier_color(tier)
		var g := GradeLut.grade(Vector3(c.r, c.g, c.b))
		var d := Vector3(c.r, c.g, c.b).distance_to(g)
		assert_lt(d, 0.12, "등급 %d 색이 너무 바뀜" % tier)


func test_texture_is_built() -> void:
	var t := GradeLut.texture()
	assert_eq(t.get_width(), GradeLut.SIZE)
	assert_eq(t.get_depth(), GradeLut.SIZE)
