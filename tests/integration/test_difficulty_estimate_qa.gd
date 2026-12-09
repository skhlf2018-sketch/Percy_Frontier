extends TestCase
## 난이도 어림(주임 QA): 식시티 두 추장과 공룡을 잡는 데 걸리는 시간과 맞는 횟수를 숫자로 어림한다. 규칙이 아니라 출력용이다.
## 가정: 명중률 60%(총)·근접은 약공격 연타 70% 명중, 약점·방어력·강화는 보지 않는다. 플레이어 HP는 Lv 130 · 체력 능력치 5 기준.

const TIERS := [ItemRarity.Tier.STANDARD, ItemRarity.Tier.RARE, ItemRarity.Tier.LEGENDARY, ItemRarity.Tier.UNIQUE]


func _gun_dps(g: WeaponData, mult: float) -> float:
	var shots_per_sec := g.rounds_per_minute / 60.0
	if g.fire_mode == WeaponData.FireMode.SEMI:
		shots_per_sec = minf(shots_per_sec, 3.0)  # 사람이 누르는 속도 어림
	var per_shot := g.damage * float(maxi(g.pellets, 1)) * mult
	var mag := float(maxi(g.magazine_size, 1))
	var cycle := mag / shots_per_sec + g.reload_time
	return per_shot * mag / cycle


func _melee_dps(m: MeleeData, mult: float) -> float:
	return m.light_damage * mult / maxf(m.light_windup + m.light_recovery, 0.1)


func test_print_difficulty_estimates() -> void:
	var lines: Array[String] = []
	var hp130 := PlayerProgress.BASE_HP + 129.0 * PlayerProgress.HP_PER_LEVEL
	lines.append("플레이어 최대 HP: Lv 120 %d / Lv 130 %d / Lv 140 %d (체력 능력치 5 기준, 체력 60이면 +220)" % [
		int(PlayerProgress.BASE_HP + 119.0 * 6.0), int(hp130), int(PlayerProgress.BASE_HP + 139.0 * 6.0)])
	var targets := {&"gochu_chief": 1.0, &"cho_gochujang": 1.0, &"tri_horn": 1.0, &"club_tail": 1.0, &"long_neck": 1.0}
	for id: StringName in targets:
		var d := GameDB.enemy(id)
		var worst := 0.0
		var atk_text: Array[String] = []
		for a in d.attacks:
			worst = maxf(worst, float(a.damage))
			atk_text.append("%s %d" % [a.display_name, a.damage])
		lines.append("%s Lv %d 체력 %d | 공격: %s" % [d.display_name, d.level, int(d.max_hp), ", ".join(atk_text)])
		var buff := 1.0
		if id == &"gochu_chief":
			buff = 1.75
		elif id == &"cho_gochujang":
			buff = 2.25
		lines.append("   맞는 횟수(Lv 130, HP %d): 가장 센 공격 %d → %d번, 필살기 중 %d → %d번" % [
			int(hp130), int(worst), ceili(hp130 / worst), int(worst * buff), ceili(hp130 / (worst * buff))])
	lines.append("-- 무기별 초당 피해(DPS) 어림 --")
	for tier: int in TIERS:
		var mult := ItemRarity.damage_mult(tier)
		var row: Array[String] = []
		for slot in [WeaponData.Slot.PRIMARY, WeaponData.Slot.SECONDARY]:
			for g in GameDB.weapons_for_slot(slot):
				row.append("%s %d" % [g.display_name, int(_gun_dps(g, mult) * 0.6)])
		for m in GameDB.all_melee():
			row.append("%s %d" % [m.display_name, int(_melee_dps(m, mult) * 0.7)])
		lines.append("%s ×%.1f: %s" % [ItemRarity.tier_name(tier), mult, " / ".join(row)])
	lines.append("-- 잡는 데 걸리는 시간(초) = 체력 ÷ DPS --")
	var picks: Array[Array] = []
	for tier: int in TIERS:
		var mult2 := ItemRarity.damage_mult(tier)
		var best := 0.0
		var best_name := ""
		var low := 1e9
		var low_name := ""
		for slot in [WeaponData.Slot.PRIMARY, WeaponData.Slot.SECONDARY]:
			for g in GameDB.weapons_for_slot(slot):
				var v := _gun_dps(g, mult2) * 0.6
				if v > best:
					best = v
					best_name = g.display_name
				if v < low:
					low = v
					low_name = g.display_name
		for m in GameDB.all_melee():
			var v2 := _melee_dps(m, mult2) * 0.7
			if v2 > best:
				best = v2
				best_name = m.display_name
			if v2 < low:
				low = v2
				low_name = m.display_name
		picks.append([tier, best, best_name, low, low_name])
	for pk in picks:
		var tn := ItemRarity.tier_name(int(pk[0]))
		var s := "%s: 가장 센 무기(%s, DPS %d)" % [tn, pk[2], int(pk[1])]
		for id: StringName in targets:
			var d2 := GameDB.enemy(id)
			s += " | %s %d초" % [d2.display_name, int(d2.max_hp / maxf(float(pk[1]), 1.0))]
		lines.append(s)
		var s2 := "      가장 약한 무기(%s, DPS %d)" % [pk[4], int(pk[3])]
		for id: StringName in targets:
			var d3 := GameDB.enemy(id)
			s2 += " | %s %d초" % [d3.display_name, int(d3.max_hp / maxf(float(pk[3]), 1.0))]
		lines.append(s2)
	print("[QA-난이도]\n", "\n".join(lines))
	assert_true(true)
