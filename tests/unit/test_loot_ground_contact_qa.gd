extends TestCase
## 전리품 모양 1.6배(LootMesh.LOOT_SCALE) 점검(주임 QA): 모양의 원점이 바닥이라 키워도 땅에 파묻히거나 떠 보이지 않는지(모양 바닥 높이 × 1.6).


func _bottom_and_top(model: Node3D) -> Vector2:
	var lo := 1e9
	var hi := -1e9
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var box := mi.get_aabb()
		var xf := mi.transform
		var p: Node = mi.get_parent()
		while p != null and p != model:
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var tb := xf * box
		lo = minf(lo, tb.position.y)
		hi = maxf(hi, tb.end.y)
	return Vector2(lo, hi)


func test_material_models_rest_on_the_ground_when_scaled() -> void:
	var bad: Array[String] = []
	var worst_low := 0.0
	var worst_high := 0.0
	var count := 0
	for id: StringName in ItemDB.ITEMS:
		var m := MaterialLoot.build_model(id)
		var bt := _bottom_and_top(m)
		m.free()
		count += 1
		var bottom := bt.x * LootMesh.LOOT_SCALE
		worst_low = minf(worst_low, bottom)
		worst_high = maxf(worst_high, bottom)
		if bottom < -0.06 or bottom > 0.12:
			bad.append("%s 바닥 %.3f m" % [id, bottom])
	print("[QA-전리품] 재료 ", count, "종 중 가장 깊이 박힌 것 ", snappedf(worst_low, 0.001), " m, 가장 떠 있는 것 ", snappedf(worst_high, 0.001), " m")
	assert_true(bad.is_empty(), "땅에 박히거나 떠 있는 재료 모양: %s" % ", ".join(bad))


func test_silver_models_rest_on_the_ground_when_scaled() -> void:
	var bad: Array[String] = []
	for amount in [1, 2, 7, 10, 11, 15, 20, 21, 60, 100, 101, 500, 1000, 1001, 99999]:
		var m := SilverLoot.build_model(amount)
		var bt := _bottom_and_top(m)
		m.free()
		var bottom := bt.x * LootMesh.LOOT_SCALE
		if bottom < -0.06 or bottom > 0.12:
			bad.append("은화 %d 바닥 %.3f m" % [amount, bottom])
	assert_true(bad.is_empty(), "땅에 박히거나 떠 있는 은화 모양: %s" % ", ".join(bad))
