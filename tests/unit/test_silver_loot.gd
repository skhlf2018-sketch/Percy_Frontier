extends TestCase
## 몬스터가 떨어뜨린 은화의 모양(사장님 결정, SilverLoot): 양에 따라 실제처럼 다른 모양.
##   1 은화 한 닢 · 2~10 쌓아 놓은 은화 · 11~20 은화 주머니 · 21~100 은화 보물상자 · 101~1000 회색 지폐 · 1001~ 무지개 동전

const S := SilverLoot.Shape


func test_shape_boundaries() -> void:
	var table := [
		[1, S.COIN], [2, S.STACK], [10, S.STACK], [11, S.POUCH], [20, S.POUCH], [21, S.CHEST], [100, S.CHEST],
		[101, S.NOTE], [1000, S.NOTE], [1001, S.RAINBOW],
		# 경계 사이와 아주 큰 양
		[5, S.STACK], [15, S.POUCH], [57, S.CHEST], [640, S.NOTE], [1500, S.RAINBOW], [9_999_999, S.RAINBOW],
	]
	for row: Array in table:
		assert_eq(SilverLoot.shape_for(int(row[0])), int(row[1]), "은화 %d → %s" % [row[0], SilverLoot.shape_name(int(row[1]))])
	assert_eq(SilverLoot.shape_name(S.COIN), "은화 한 닢")
	assert_eq(SilverLoot.shape_name(S.STACK), "쌓아 놓은 은화")
	assert_eq(SilverLoot.shape_name(S.POUCH), "은화 주머니")
	assert_eq(SilverLoot.shape_name(S.CHEST), "은화 보물상자")
	assert_eq(SilverLoot.shape_name(S.NOTE), "회색 지폐")
	assert_eq(SilverLoot.shape_name(S.RAINBOW), "무지개 동전")


## 쌓아 놓은 은화는 정말 그 개수만큼 보이고(쌓은 닢 + 옆의 한두 닢), 양이 많을수록 더미가 높다.
func test_stack_shows_every_coin_and_grows() -> void:
	var prev := 0
	for n in range(2, SilverLoot.STACK_MAX + 1):
		var c := SilverLoot.stack_counts(n)
		assert_eq(c.x + c.y, n, "%d닢: 쌓은 닢 %d + 옆 %d" % [n, c.x, c.y])
		assert_true(c.y >= 1 and c.y <= 2, "옆에 한두 닢")
		assert_ge(c.x, 1)
		assert_ge(c.x, prev, "많을수록 더미가 높다(줄지 않는다)")
		prev = c.x
	assert_gt(SilverLoot.stack_counts(10).x, SilverLoot.stack_counts(3).x, "10닢 더미가 3닢 더미보다 높다")


## 여섯 모양이 서로 다른 메시로 만들어지고(종류별로 한 번 만들어 나눠 쓴다), 쌓은 은화의 높이가 양에 따라 높아진다.
func test_models_build_and_differ() -> void:
	var amounts := [1, 6, 15, 57, 640, 1500]
	var seen := {}
	for amount: int in amounts:
		var model := SilverLoot.build_model(amount)
		add_to_tree(model)
		var meshes := model.find_children("*", "MeshInstance3D", true, false)
		assert_gt(meshes.size(), 0, "은화 %d: 모양이 있다" % amount)
		for mi: Node in meshes:
			var m := (mi as MeshInstance3D).mesh
			assert_not_null(m)
			assert_gt(m.get_surface_count(), 0, "은화 %d: 메시가 비어 있지 않다" % amount)
			assert_not_null((mi as MeshInstance3D).material_override, "재질")
			assert_false(seen.has(m), "모양마다 다른 메시(은화 %d)" % amount)
			seen[m] = true
		model.queue_free()
	for row: Array in [[1, "Coin"], [6, "Stack"], [15, "Pouch"], [57, "ChestWood"], [640, "Note"], [1500, "RainbowCoin"]]:
		var model := SilverLoot.build_model(int(row[0]))
		assert_eq(String(model.get_child(0).name), String(row[1]), "은화 %d의 모양" % row[0])
		model.free()
	# 같은 모양은 메시를 나눠 쓴다.
	assert_eq(SilverLoot.mesh_of(&"pouch"), SilverLoot.mesh_of(&"pouch"))
	# 더미는 양이 많을수록 높다.
	var low := SilverLoot.mesh_of(&"stack_1", SilverLoot.stack_counts(2)).get_aabb()
	var high := SilverLoot.mesh_of(&"stack_8", SilverLoot.stack_counts(10)).get_aabb()
	assert_gt(high.end.y, low.end.y + SilverLoot.COIN_T * 5.0, "10닢 더미가 2닢보다 높다")
	# 모양은 땅 위에 놓인다(바닥 아래로 많이 묻히지 않는다).
	for key: StringName in [&"coin", &"pouch", &"chest_wood", &"note", &"rainbow"]:
		assert_gt(SilverLoot.mesh_of(key).get_aabb().position.y, -0.01, "%s는 땅 위" % key)
	# 무지개 동전이 은화 한 닢보다 크다.
	assert_gt(SilverLoot.mesh_of(&"rainbow").get_aabb().size.x, SilverLoot.mesh_of(&"coin").get_aabb().size.x * 1.4)


func test_view_has_beam_and_amount_label() -> void:
	var v := SilverLoot.build(1500)
	add_to_tree(v)
	assert_eq(v.shape, S.RAINBOW)
	assert_not_null(v.beam, "옅은 빛기둥")
	assert_eq(v.label.text, "은화 1,500", "모두 은화로 적는다")
	assert_not_null(v.light, "무지개 동전은 빛을 낸다")
	var c := SilverLoot.build(3)
	add_to_tree(c)
	assert_null(c.light, "작은 은화는 빛(조명)을 달지 않는다")
	assert_lt((c.beam.mesh as CylinderMesh).height, (v.beam.mesh as CylinderMesh).height, "많을수록 빛기둥이 높다")
	# 땅의 기울기에 맞춰 눕는다(빛기둥은 곧게 선다).
	c.rest_on(Vector3(0.3, 1.0, 0.0).normalized())
	assert_gt(c.model.global_basis.y.dot(Vector3(0.3, 1.0, 0.0).normalized()), 0.99, "모양이 비탈에 눕는다")
	assert_near(c.beam.global_basis.y.dot(Vector3.UP), 1.0, 0.001, "빛기둥은 곧다")
	v.queue_free()
	c.queue_free()
