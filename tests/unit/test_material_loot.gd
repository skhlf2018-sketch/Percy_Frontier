extends TestCase
## 바닥 전리품의 실제 물건 모양(사장님 결정: 은화 말고 다른 전리품도 실제 물건처럼).
## 재료는 형태군(MaterialLoot.Form)마다 메시 하나를 나눠 쓰고 재료 색으로 물들인다. 탄약은 탄 종류마다, 회복품은 종류마다 모양이 다르다.

const F := MaterialLoot.Form
## 전리품 하나의 삼각형 상한(여러 개가 깔려도 가볍게)
const MAX_TRIS := 3000


## 모든 재료에 형태군이 있고, 표에는 없는 재료가 없다(새 재료를 넣으면 MaterialLoot.FORMS에도 적는다).
func test_every_material_has_a_form() -> void:
	var missing: Array[String] = []
	for id: StringName in ItemDB.ITEMS:
		if MaterialLoot.form_of(id) < 0:
			missing.append(String(id))
	assert_true(missing.is_empty(), "형태군이 없는 재료: %s" % ", ".join(missing))
	var stale: Array[String] = []
	for id: StringName in MaterialLoot.FORMS:
		if not ItemDB.has_item(id):
			stale.append(String(id))
	assert_true(stale.is_empty(), "없는 재료가 표에 있다: %s" % ", ".join(stale))
	assert_eq(MaterialLoot.form_of(&"not_an_item"), -1)


## 형태군은 10~14개이고, 모든 형태군에 재료가 하나 이상 있으며 이름이 있다.
func test_forms_are_used_and_named() -> void:
	var count := F.size()
	assert_true(count >= 10 and count <= 14, "형태군 %d개" % count)
	assert_eq(MaterialLoot.FORM_NAMES.size(), count)
	assert_eq(MaterialLoot.LABEL_Y.size(), count)
	var used := {}
	for id: StringName in MaterialLoot.FORMS:
		used[int(MaterialLoot.FORMS[id])] = true
	for f in count:
		assert_true(used.has(f), "형태군 %s에 재료가 있다" % MaterialLoot.form_name(f))
		assert_ne(MaterialLoot.form_name(f), "")
	# 몇 가지는 뜻에 맞는 형태군이다.
	assert_eq(MaterialLoot.form_of(&"rabbit_fur"), F.FUR, "살인토끼 털 → 털가죽 뭉치")
	assert_eq(MaterialLoot.form_of(&"maw_scale"), F.SCALE, "늪턱 비늘판 → 비늘·껍질 판")
	assert_eq(MaterialLoot.form_of(&"wolf_fang"), F.BONE)
	assert_eq(MaterialLoot.form_of(&"venom_sac"), F.FLESH)
	assert_eq(MaterialLoot.form_of(&"vulture_feather"), F.FEATHER)
	assert_eq(MaterialLoot.form_of(&"jungle_fruit"), F.PLANT)
	assert_eq(MaterialLoot.form_of(&"guardian_rubble"), F.STONE)
	assert_eq(MaterialLoot.form_of(&"old_bandage"), F.CLOTH)
	assert_eq(MaterialLoot.form_of(&"ruin_gear"), F.GEAR)
	assert_eq(MaterialLoot.form_of(&"broken_circuit"), F.CIRCUIT)
	assert_eq(MaterialLoot.form_of(&"shock_cell"), F.CELL)
	assert_eq(MaterialLoot.form_of(&"big_brick"), F.BLOCK)
	assert_eq(MaterialLoot.form_of(&"chief_seal"), F.TRINKET)
	# 보스 핵은 모두 핵 모양(속에서 빛나며 뛴다)
	for id: StringName in ItemDB.ITEMS:
		if ItemDB.is_core(id):
			assert_eq(MaterialLoot.form_of(id), F.CORE, "%s: 보스 핵 → 핵" % ItemDB.name_of(id))


## 형태군마다 메시가 만들어지고(가볍다), 한 번 만든 메시를 나눠 쓴다. 같은 형태군의 재료는 메시가 같고 색만 다르다.
func test_form_meshes_build_light_and_shared() -> void:
	var meshes := {}
	for f in F.size():
		var sh := MaterialLoot.shape(f)
		assert_not_null(sh.mesh, MaterialLoot.form_name(f))
		assert_gt(sh.mesh.get_surface_count(), 0, "%s: 면이 있다" % MaterialLoot.form_name(f))
		var tris := sh.triangle_count()
		assert_gt(tris, 40, "%s: 모양이 있다(%d)" % [MaterialLoot.form_name(f), tris])
		assert_lt(tris, MAX_TRIS, "%s: 삼각형 %d개(가볍게)" % [MaterialLoot.form_name(f), tris])
		assert_true(sh.tinted.has(true), "%s: 재료 색으로 물드는 부분이 있다" % MaterialLoot.form_name(f))
		assert_true(MaterialLoot.shape(f) == sh, "%s: 메시를 다시 만들지 않는다" % MaterialLoot.form_name(f))
		assert_false(meshes.has(sh.mesh), "형태군마다 다른 메시")
		meshes[sh.mesh] = true
		var aabb := sh.mesh.get_aabb()
		assert_gt(aabb.position.y, -0.01, "%s: 땅 아래로 묻히지 않는다(%.3f)" % [MaterialLoot.form_name(f), aabb.position.y])
		assert_lt(aabb.position.y, 0.01, "%s: 땅에 닿는다(%.3f)" % [MaterialLoot.form_name(f), aabb.position.y])
		var span := maxf(aabb.size.x, aabb.size.z)
		assert_true(span > 0.14 and span < 0.45, "%s: 3~5m에서 알아볼 크기(%.2fm)" % [MaterialLoot.form_name(f), span])
	# 털(살인토끼 털)과 갈기(늑대 우두머리)는 같은 메시, 다른 색
	var a := MaterialLoot.build_model(&"rabbit_fur")
	var b := MaterialLoot.build_model(&"alpha_mane")
	var ma := a.get_child(0) as MeshInstance3D
	var mb := b.get_child(0) as MeshInstance3D
	assert_true(ma.mesh == mb.mesh, "같은 형태군은 메시를 나눠 쓴다")
	var tinted := MaterialLoot.shape(F.FUR).tinted.find(true)
	var ca := (ma.get_surface_override_material(tinted) as StandardMaterial3D).albedo_color
	var cb := (mb.get_surface_override_material(tinted) as StandardMaterial3D).albedo_color
	assert_true(ca.is_equal_approx(ItemDB.color_of(&"rabbit_fur")), "재료 고유 색(sRGB 그대로)")
	assert_false(ca.is_equal_approx(cb), "재료마다 색이 다르다")
	var a2 := MaterialLoot.build_model(&"rabbit_fur")
	assert_true(ma.get_surface_override_material(tinted) == (a2.get_child(0) as MeshInstance3D).get_surface_override_material(tinted),
		"같은 색 재질은 나눠 쓴다")
	a.free()
	a2.free()
	b.free()


## 바닥 모습: 이름표는 "이름 ×개수", 빛기둥·이름표는 등급 색, 핵은 빛과 함께 뛴다.
func test_view_label_and_tier_color() -> void:
	assert_eq(MaterialLoot.label_text(&"rabbit_fur", 1), "살인토끼 털")
	assert_eq(MaterialLoot.label_text(&"rabbit_fur", 3), "살인토끼 털 ×3")
	var v := MaterialLoot.build(&"wolf_fang", 2)
	assert_eq(v.form, F.BONE)
	assert_eq(v.label.text, "늑대 송곳니 ×2")
	assert_eq(v.tier, ItemDB.tier_of(&"wolf_fang"))
	assert_true(v.label.modulate.is_equal_approx(ItemDB.tier_color_of(&"wolf_fang").lightened(0.15)), "이름표는 등급 색")
	assert_null(v.light, "보통 재료는 빛을 달지 않는다")
	assert_false(v.pulse)
	v.free()
	var core := MaterialLoot.build(&"maw_core", 1)
	assert_true(core.pulse, "핵은 심장처럼 뛴다")
	assert_not_null(core.light, "핵은 속에서 빛난다")
	var low := MaterialLoot.build(&"rabbit_fur", 1)
	assert_gt(core.beam.mesh.get_aabb().size.y, low.beam.mesh.get_aabb().size.y, "높은 등급일수록 빛기둥이 높다")
	low.free()
	assert_lt(core.beam.mesh.get_aabb().size.y, ItemRarity.beam_height(ItemRarity.Tier.STANDARD), "무기 빛기둥보다 낮다")
	core.free()


## 탄약: 탄 종류마다 다른 모양(종이 상자·탄창·산탄·클립), 탄을 쓰는 총이 없으면 탄약통.
func test_ammo_shapes_per_type() -> void:
	var seen := {}
	for type: StringName in AmmoInventory.TYPES:
		var s := SupplyLoot.ammo_shape_of(type)
		assert_ne(s, SupplyLoot.Ammo.CAN, "%s: 제 모양이 있다" % AmmoInventory.type_name(type))
		assert_false(seen.has(s), "%s: 다른 탄과 모양이 다르다" % AmmoInventory.type_name(type))
		seen[s] = true
	var none: Array[StringName] = []
	assert_eq(SupplyLoot.ammo_shapes_for(none), [SupplyLoot.Ammo.CAN] as Array[int], "탄을 쓰는 총이 없으면 탄약통")
	assert_eq(SupplyLoot.ammo_label(none), "탄약")
	var two: Array[StringName] = [&"pistol", &"rifle"]
	assert_eq(SupplyLoot.ammo_shapes_for(two), [SupplyLoot.Ammo.PISTOL, SupplyLoot.Ammo.RIFLE] as Array[int])
	assert_eq(SupplyLoot.ammo_label(two), "권총탄 · 소총탄")
	var meshes := {}
	for s in SupplyLoot.Ammo.size():
		var sh := SupplyLoot.ammo_shape(s)
		var tris := sh.triangle_count()
		assert_gt(tris, 40, "%s: 모양이 있다" % SupplyLoot.ammo_name(s))
		assert_lt(tris, MAX_TRIS, "%s: 삼각형 %d개(가볍게)" % [SupplyLoot.ammo_name(s), tris])
		assert_true(SupplyLoot.ammo_shape(s) == sh, "메시를 나눠 쓴다")
		assert_false(meshes.has(sh.mesh))
		meshes[sh.mesh] = true
		var aabb := sh.mesh.get_aabb()
		assert_gt(aabb.position.y, -0.01, "%s: 땅 아래로 묻히지 않는다(%.3f)" % [SupplyLoot.ammo_name(s), aabb.position.y])
		assert_lt(aabb.position.y, 0.01, "%s: 땅에 닿는다" % SupplyLoot.ammo_name(s))
	var v := SupplyLoot.build_ammo(two)
	assert_eq(v.shapes, [SupplyLoot.Ammo.PISTOL, SupplyLoot.Ammo.RIFLE] as Array[int])
	assert_eq(v.model.get_child_count(), 2, "탄 종류마다 하나씩 나란히")
	v.free()


## 회복품: 종류마다 실제 물건(봉합제 튜브와 붕대, 정화 앰플). 이름표는 소모품 이름.
func test_consumable_shapes() -> void:
	var meshes := {}
	for c: ConsumableData in GameDB.CONSUMABLES:
		var sh := SupplyLoot.consumable_shape(c.id)
		var tris := sh.triangle_count()
		assert_gt(tris, 40, "%s: 모양이 있다" % c.display_name)
		assert_lt(tris, MAX_TRIS, "%s: 삼각형 %d개" % [c.display_name, tris])
		assert_false(meshes.has(sh.mesh), "%s: 종류마다 다른 모양" % c.display_name)
		meshes[sh.mesh] = true
		assert_true(SupplyLoot.consumable_shape(c.id) == sh, "메시를 나눠 쓴다")
		var v := SupplyLoot.build_consumable(c.id)
		assert_eq(v.label.text, c.display_name)
		v.free()
