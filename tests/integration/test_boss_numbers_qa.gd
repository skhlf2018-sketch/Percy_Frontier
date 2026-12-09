extends TestCase
## 보스 체력·공격력(사장님이 보스마다 정한 숫자)이 데이터에 그대로 들어 있는지 보고, 난이도 어림을 출력한다(주임 QA).
## 어림 가정: 명중률 60%(총)·근접은 약공격 연타 70% 명중, 약점·방어력·강화는 보지 않는다. 플레이어 HP는 보스 레벨과 같은 레벨 · 체력 능력치 기본.

const BOSSES := [
	# [id, 체력, 가장 약한 공격, 가장 센 공격(필살기 배율 전), 도전 레벨]
	[&"mire_maw", 18000, 0, 120, 20],
	[&"sphinx", 30000, 50, 100, 40],
	[&"beast_kingdom", 53000, 100, 150, 50],
	[&"ruined_robot", 82000, 0, 0, 80],
	[&"giant_reko", 100500, 200, 350, 109],
	[&"gochu_chief", 250000, 150, 200, 140],
	[&"cho_gochujang", 250000, 230, 300, 150],
	[&"warden_chief", 500000, 350, 500, 190],
]
## 필살기(공격력 증가) 배율: 고~추장 1.75, 초~고추장 2.25, 교도관 대표 비상 사태 1.25
const BUFF := {&"gochu_chief": 1.75, &"cho_gochujang": 2.25, &"warden_chief": 1.25}


func _gun_dps(g: WeaponData, mult: float) -> float:
	var shots_per_sec := g.rounds_per_minute / 60.0
	if g.fire_mode == WeaponData.FireMode.SEMI:
		shots_per_sec = minf(shots_per_sec, 3.0)
	var per_shot := g.damage * float(maxi(g.pellets, 1)) * mult
	var mag := float(maxi(g.magazine_size, 1))
	return per_shot * mag / (mag / shots_per_sec + g.reload_time)


func _melee_dps(m: MeleeData, mult: float) -> float:
	return m.light_damage * mult / maxf(m.light_windup + m.light_recovery, 0.1)


## 무기 DPS 목록(모든 총·근접). 정렬해서 돌려준다.
func _all_dps(tier: int) -> Array[float]:
	var mult := ItemRarity.damage_mult(tier)
	var out: Array[float] = []
	for slot in [WeaponData.Slot.PRIMARY, WeaponData.Slot.SECONDARY]:
		for g in GameDB.weapons_for_slot(slot):
			out.append(_gun_dps(g, mult) * 0.6)
	for m in GameDB.all_melee():
		out.append(_melee_dps(m, mult) * 0.7)
	out.sort()
	return out


func test_boss_numbers_match_boss_owner_decisions() -> void:
	var lines: Array[String] = []
	var leg := _all_dps(ItemRarity.Tier.LEGENDARY)
	var uni := _all_dps(ItemRarity.Tier.UNIQUE)
	lines.append("무기 DPS 어림(가장 약한/중간/가장 센): 전설 %d/%d/%d, 유니크 %d/%d/%d" % [int(leg[0]), int(leg[leg.size() / 2]), int(leg[-1]),
		int(uni[0]), int(uni[uni.size() / 2]), int(uni[-1])])
	for spec: Array in BOSSES:
		var id: StringName = spec[0]
		var d := GameDB.enemy(id)
		assert_not_null(d, String(id))
		if d == null:
			continue
		assert_eq(int(d.max_hp), int(spec[1]), "%s 체력" % id)
		var lo := 99999.0
		var hi := 0.0
		var texts: Array[String] = []
		for a in d.attacks:
			# 포효·퀴즈타임·호루라기처럼 피해가 아닌 표시용 공격(10 이하)은 센 공격·약한 공격에서 뺀다.
			if a.damage > 10.0:
				lo = minf(lo, a.damage)
				hi = maxf(hi, a.damage)
			texts.append("%s %d" % [a.display_name, int(a.damage)])
		if int(spec[3]) == 0:
			assert_eq(hi, 0.0, "%s 공격 없음" % id)
			lo = 0.0
		else:
			assert_eq(int(hi), int(spec[3]), "%s 가장 센 공격" % id)
			if int(spec[2]) > 0:
				assert_eq(int(lo), int(spec[2]), "%s 가장 약한 공격" % id)
		var lvl: int = spec[4]
		var php := PlayerProgress.BASE_HP + float(lvl - 1) * PlayerProgress.HP_PER_LEVEL
		var buff: float = BUFF.get(id, 1.0)
		var worst := hi * buff
		var hits := "공격 없음"
		if worst > 0.0:
			hits = "가장 센 공격 %d번" % ceili(php / hi)
			if buff > 1.0:
				hits += " · 필살기 중 %d번(한 방 %d)" % [ceili(php / worst), int(worst)]
		var kill := ""
		for pair: Array in [["전설", leg], ["유니크", uni]]:
			var arr: Array[float] = pair[1]
			var mid: float = arr[arr.size() / 2]
			kill += " | %s 중간 무기 %.1f분 · 가장 센 무기 %.1f분" % [pair[0], d.max_hp / mid / 60.0, d.max_hp / arr[-1] / 60.0]
		lines.append("%s Lv %d 체력 %d (공격: %s) — 보스 레벨 캐릭터 HP %d: %s%s" % [d.display_name, d.level, int(d.max_hp), ", ".join(texts), int(php), hits, kill])
	# 스핑크스: 퀴즈를 틀리면 돌진(덮치기)의 2배 = 200(코드에서 곱한다), 돌진에 맞으면 1초 기절
	var sph := GameDB.enemy(&"sphinx")
	for a in sph.attacks:
		if a.id == Sphinx.PENALTY_ATTACK:
			assert_eq(int(a.damage), 100, "스핑크스 돌진 100")
			assert_eq(int(a.damage * Sphinx.PENALTY_NORMAL_MULT), 200, "퀴즈 오답 200")
	assert_eq(Sphinx.POUNCE_STUN, 1.0, "돌진 기절 1초")
	print("[QA-보스숫자]\n", "\n".join(lines))
