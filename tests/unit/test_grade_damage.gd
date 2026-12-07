extends TestCase
## 등급별 피해 배수(사장님 결정: 일반과 전설의 피해 차이가 아주 크게 난다, 등급이 높을수록 훨씬 세다).
## 일반은 예전 피해 그대로(×1), 전설은 ×3, 그 위는 더 가파르게 오른다. 시장가치와 저장(등급만 남는다)은 그대로다.
## meme 위의 ROYAL ×60 · GOD ×100은 사장님이 정한 값이다(곡선보다 크게 뛴다).

const ORDER: Array[String] = ["일반", "초일반", "레어", "에픽", "전설", "신화", "유니크", "울트라", "슈퍼", "개발자", "해커", "meme",
	"ROYAL", "GOD"]


func after_each() -> void:
	GameState.reset_session()


## 모든 기본 무기 id(총기와 근접)
func _all_bases() -> Array[StringName]:
	var out: Array[StringName] = []
	for w: WeaponData in GameDB.WEAPONS:
		out.append(w.id)
	for m: MeleeData in GameDB.MELEE:
		out.append(m.id)
	return out


## 무기 한 자루의 대표 피해(총: 한 번 쏠 때 모든 산탄 합, 근접: 강공격)
func _damage_of(it: WeaponItem) -> float:
	var g := it.gun_data()
	if g:
		return g.damage * g.pellets * it.damage_mult()
	return it.melee_data().heavy_damage * it.damage_mult()


func test_damage_rises_with_every_grade() -> void:
	for t in range(1, ItemRarity.COUNT):
		assert_gt(ItemRarity.damage_mult(t), ItemRarity.damage_mult(t - 1), "%s는 %s보다 세다" % [ORDER[t], ORDER[t - 1]])
	# 모든 무기에서 등급이 오르면 피해가 반드시 오른다.
	for base in _all_bases():
		var last := 0.0
		for t in ItemRarity.COUNT:
			var d := _damage_of(WeaponItem.create(base, t))
			assert_gt(d, last, "%s %s" % [base, ORDER[t]])
			last = d


func test_common_keeps_old_damage() -> void:
	assert_eq(ItemRarity.damage_mult(ItemRarity.Tier.STANDARD), 1.0, "일반 ×1")
	for base in _all_bases():
		var it := WeaponItem.create(base)
		assert_eq(it.damage_mult(), 1.0, "%s 일반은 예전 피해 그대로" % base)
		assert_false(it.stat_line().contains("등급 피해"), "일반은 등급 배수를 적지 않는다")
	# 시작 장비(일반)의 피해 숫자는 데이터 그대로다.
	assert_true(WeaponItem.create(&"rifle_bfa3").stat_line().begins_with("피해 14 ·"), "시작 소총 14")
	assert_true(WeaponItem.create(&"sword_survey").stat_line().begins_with("약공격 24 · 강공격 60"), "시작 도검 24/60")


func test_legendary_hits_three_times_harder_than_common() -> void:
	var ratio := ItemRarity.damage_mult(ItemRarity.Tier.LEGENDARY) / ItemRarity.damage_mult(ItemRarity.Tier.STANDARD)
	assert_near(ratio, 3.0, 0.001, "전설 = 일반의 3배")
	assert_ge(ratio, 2.5, "차이가 아주 크다")
	for base in _all_bases():
		var common := _damage_of(WeaponItem.create(base, ItemRarity.Tier.STANDARD))
		var legend := _damage_of(WeaponItem.create(base, ItemRarity.Tier.LEGENDARY))
		assert_near(legend / common, 3.0, 0.001, "%s: 같은 무기라도 전설은 3배" % base)


func test_grades_above_legendary_climb_steeper() -> void:
	# 전설까지는 등급마다 약 1.3배, 그 위 meme까지는 약 1.4배씩.
	for t in range(1, ItemRarity.Tier.LEGENDARY + 1):
		var step := ItemRarity.damage_mult(t) / ItemRarity.damage_mult(t - 1)
		assert_true(step >= 1.25 and step <= 1.4, "%s: 한 등급에 %.2f배" % [ORDER[t], step])
	for t in range(ItemRarity.Tier.LEGENDARY + 1, ItemRarity.Tier.MEME + 1):
		var step := ItemRarity.damage_mult(t) / ItemRarity.damage_mult(t - 1)
		assert_true(step >= 1.38 and step <= 1.45, "%s: 한 등급에 %.2f배(더 가파르다)" % [ORDER[t], step])
	assert_near(ItemRarity.damage_mult(ItemRarity.Tier.UNIQUE), 6.0, 0.001, "유니크 ×6")
	assert_near(ItemRarity.damage_mult(ItemRarity.Tier.MEME), 34.0, 0.001, "meme ×34")


func test_royal_and_god_damage_are_boss_numbers() -> void:
	# 사장님 지시: "ROYAL 등급 추가하고 60배, GOD 등급 추가 후 100배"
	assert_near(ItemRarity.damage_mult(ItemRarity.Tier.ROYAL), 60.0, 0.001, "ROYAL ×60")
	assert_near(ItemRarity.damage_mult(ItemRarity.Tier.GOD), 100.0, 0.001, "GOD ×100")
	assert_eq(ItemRarity.damage_text(ItemRarity.Tier.ROYAL), "×60")
	assert_eq(ItemRarity.damage_text(ItemRarity.Tier.GOD), "×100")
	var rifle := WeaponItem.create(&"rifle_bfa3", ItemRarity.Tier.GOD)
	assert_true(rifle.stat_line().begins_with("피해 1400 ·"), "GOD 소총 14 × 100: %s" % rifle.stat_line())
	assert_true(rifle.stat_line().ends_with("등급 피해 ×100"))
	var sword := WeaponItem.create(&"sword_survey", ItemRarity.Tier.ROYAL)
	assert_true(sword.stat_line().begins_with("약공격 1440 · 강공격 3600"), "ROYAL 도검 24·60 × 60: %s" % sword.stat_line())
	# 강화·예리함은 그 위에 곱한다.
	var keen := WeaponItem.create(&"rifle_bfa3", ItemRarity.Tier.GOD, [&"keen"] as Array[StringName])
	keen.upgrade = 3
	assert_near(keen.damage_mult(), 100.0 * (1.0 + 3.0 * WeaponItem.UPGRADE_STEP) * 1.1, 0.0001, "GOD × 강화 × 예리함")


func test_screen_numbers_differ_by_grade() -> void:
	var common := WeaponItem.create(&"rifle_bfa3")
	var legend := WeaponItem.create(&"rifle_bfa3", ItemRarity.Tier.LEGENDARY)
	assert_true(legend.stat_line().begins_with("피해 42 ·"), "전설 소총은 피해 42: %s" % legend.stat_line())
	assert_true(legend.stat_line().ends_with("등급 피해 ×3"), "등급 배수를 적는다")
	var shotgun := WeaponItem.create(&"pipe_shotgun", ItemRarity.Tier.RARE)
	assert_true(shotgun.stat_line().begins_with("피해 14×8 ·"), "레어 파이프 산탄총 8×1.7 = 14: %s" % shotgun.stat_line())
	assert_true(shotgun.stat_line().ends_with("등급 피해 ×1.7"))
	var sword := WeaponItem.create(&"sword_survey", ItemRarity.Tier.EPIC)
	assert_true(sword.stat_line().begins_with("약공격 55 · 강공격 138"), "에픽 도검 24·60 × 2.3: %s" % sword.stat_line())
	# HUD 비교 글(바닥의 무기 ↔ 든 무기)에도 피해 차이가 보인다.
	var delta := Hud.compare_deltas(legend, common)
	assert_true(delta.contains("한 번 쏠 때 피해 ▲+28"), "전설과 일반의 차이: %s" % delta)
	assert_eq(ItemRarity.damage_text(ItemRarity.Tier.STANDARD), "×1")
	assert_eq(ItemRarity.damage_text(ItemRarity.Tier.IMPROVED), "×1.3")
	assert_eq(ItemRarity.damage_text(ItemRarity.Tier.LEGENDARY), "×3")
	assert_eq(ItemRarity.damage_text(ItemRarity.Tier.MEME), "×34")


func test_upgrade_and_keen_stack_on_grade() -> void:
	var it := WeaponItem.create(&"rifle_bfa3", ItemRarity.Tier.LEGENDARY, [&"keen"] as Array[StringName])
	it.upgrade = 2
	assert_near(it.damage_mult(), 3.0 * (1.0 + 2.0 * WeaponItem.UPGRADE_STEP) * 1.1, 0.0001, "등급 × 강화 × 예리함")
	assert_near(it.grade_damage_mult(), 3.0, 0.0001)
	# 보스가 주는 「늪턱의 송곳」(예리함)이 유니크로 나왔을 때(보스 보상은 전설~유니크 가운데 하나라 등급을 정해 만든다)
	var awl := WeaponDrops.named_item(&"maw_awl", ItemRarity.Tier.UNIQUE)
	assert_near(awl.damage_mult(), 6.0 * 1.1, 0.0001, "유니크 ×6, 예리함 +10%")


func test_damage_does_not_change_market_value() -> void:
	# 피해만 바뀐다: 시장가치는 등급 표 그대로(전설 소총 11,136 · 가장 비싼 무기 3억 5082만 원).
	assert_eq(WeaponItem.value_of(&"rifle_bfa3", ItemRarity.Tier.LEGENDARY), 11_136)
	assert_eq(WeaponItem.value_of(&"rifle_bfa3", ItemRarity.Tier.STANDARD), 580)
	assert_eq(WeaponDrops.named_item(&"rainbow_mallet").market_value(), 3_508_200)
	var it := WeaponItem.create(&"rifle_bfa3", ItemRarity.Tier.LEGENDARY)
	it.upgrade = 3
	assert_eq(it.market_value(), 11_136, "강화해도 시장가치는 그대로")


func test_old_saves_follow_new_multiplier() -> void:
	# 저장에는 등급만 남는다(피해는 늘 계산한다).
	var it := WeaponItem.create(&"sniper_l14", ItemRarity.Tier.EPIC)
	var d := it.to_dict()
	assert_false(d.has("damage"), "피해는 저장하지 않는다")
	assert_eq(WeaponItem.from_dict(d).damage_mult(), ItemRarity.damage_mult(ItemRarity.Tier.EPIC))
	# 예전 6단계 저장(희귀도 4 = 전설)도 새 배수를 따른다.
	var legacy := WeaponItem.from_dict({"base": "rifle_bfa3", "rarity": 4, "perks": [], "upgrade": 1})
	assert_eq(legacy.rarity, ItemRarity.Tier.LEGENDARY)
	assert_near(legacy.damage_mult(), 3.0 * (1.0 + WeaponItem.UPGRADE_STEP), 0.0001)
	# 12단계 저장(grade)
	var unique := WeaponItem.from_dict({"base": "pistol_bf9", "grade": ItemRarity.Tier.UNIQUE})
	assert_near(unique.damage_mult(), 6.0, 0.0001, "유니크 ×6")
