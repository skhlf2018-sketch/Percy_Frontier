extends TestCase
## 보스 체력·공격력(사장님이 보스마다 정한 숫자)이 데이터에 그대로 들어 있는지 보고, 난이도 어림을 출력한다(주임 QA).
## 어림 가정: 명중률 60%(총)·근접은 약공격 연타 70% 명중, 약점·방어력·강화는 보지 않는다. 플레이어 HP는 보스 레벨과 같은 레벨 · 체력 능력치 기본.
## 「능력치 없음」은 무기 능력치에 포인트를 안 쓴 캐릭터(예전 총은 늘 이랬다), 「무기 능력치 절반」은 도전 레벨의 능력 포인트 절반을
## 무기 능력치(근접은 근력, 총은 기교 — 같은 곡선 PlayerProgress.weapon_stat_mult)에 쓴 캐릭터다(사장님 결정 "밸런스 맞춰").
## 목표(본부장): 전설 무기 기준 앞쪽 보스 3~6분, 뒤쪽 보스(렉오·고~추장·초~고추장·교도관 대표) 8~15분, 유니크는 그 절반쯤.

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
	[&"glitch_error", 700000, 400, 600, 230],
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
		# 표는 사장님이 정한 기준값이고, 게임 안 값은 사장님 배율(EnemyPower: 보스 체력 2배·공격력 1.5배)을 곱한 것이다.
		assert_eq(int(d.max_hp), int(float(spec[1]) * EnemyPower.HP_MULT), "%s 체력" % id)
		var lo := 99999.0
		var hi := 0.0
		var texts: Array[String] = []
		for a in d.attacks:
			# 포효·퀴즈타임·호루라기처럼 피해가 아닌 표시용 공격(10 이하)은 센 공격·약한 공격에서 뺀다.
			if a.damage > 10.0 * EnemyPower.BOSS_DAMAGE_MULT:
				lo = minf(lo, a.damage)
				hi = maxf(hi, a.damage)
			texts.append("%s %d" % [a.display_name, int(a.damage)])
		if int(spec[3]) == 0:
			assert_eq(hi, 0.0, "%s 공격 없음" % id)
			lo = 0.0
		else:
			assert_eq(int(hi), int(float(spec[3]) * EnemyPower.BOSS_DAMAGE_MULT), "%s 가장 센 공격" % id)
			if int(spec[2]) > 0:
				assert_eq(int(lo), int(float(spec[2]) * EnemyPower.BOSS_DAMAGE_MULT), "%s 가장 약한 공격" % id)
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
		var stat := PlayerProgress.weapon_stat_mult(int(1.5 * float(lvl - 1)))
		for pair: Array in [["전설", leg], ["유니크", uni]]:
			var arr: Array[float] = pair[1]
			var mid: float = arr[arr.size() / 2]
			kill += " | %s 중간 무기 %.1f분 · 가장 센 무기 %.1f분" % [pair[0], d.max_hp / mid / 60.0, d.max_hp / arr[-1] / 60.0]
		var with_stat := " | 무기 능력치 절반(×%.2f): 전설 중간 %.1f분 · 유니크 중간 %.1f분" % [stat,
			d.max_hp / (leg[leg.size() / 2] * stat) / 60.0, d.max_hp / (uni[uni.size() / 2] * stat) / 60.0]
		lines.append("%s Lv %d 체력 %d (공격: %s) — 보스 레벨 캐릭터 HP %d: %s | 능력치 없음%s%s" % [d.display_name, d.level,
			int(d.max_hp), ", ".join(texts), int(php), hits, kill, with_stat])
	lines.append(_one_shot_line())
	# 스핑크스: 퀴즈를 틀리면 돌진(덮치기)의 2배 = 200(코드에서 곱한다), 돌진에 맞으면 1초 기절
	var sph := GameDB.enemy(&"sphinx")
	for a in sph.attacks:
		if a.id == Sphinx.PENALTY_ATTACK:
			# 사장님 숫자(돌진 100, 오답 200)에 보스 공격력 1.5배(EnemyPower)
			assert_eq(int(a.damage), int(100 * EnemyPower.BOSS_DAMAGE_MULT), "스핑크스 돌진 100 × 1.5")
			assert_eq(int(a.damage * Sphinx.PENALTY_NORMAL_MULT), int(200 * EnemyPower.BOSS_DAMAGE_MULT), "퀴즈 오답 200 × 1.5 = 300")
	assert_eq(Sphinx.POUNCE_STUN, 1.0, "돌진 기절 1초")
	print("[QA-보스숫자]\n", "\n".join(lines))


## 일반 몬스터가 전설 중간 총의 몸통 한 발(무기 능력치 절반, 그 몬스터 레벨의 캐릭터)에 죽는지 센다.
func _one_shot_line() -> String:
	var shots: Array[float] = []
	for slot in [WeaponData.Slot.PRIMARY, WeaponData.Slot.SECONDARY]:
		for g in GameDB.weapons_for_slot(slot):
			shots.append(g.damage * float(maxi(g.pellets, 1)) * ItemRarity.damage_mult(ItemRarity.Tier.LEGENDARY))
	shots.sort()
	var mid: float = shots[shots.size() / 2]
	var strong: float = shots[-1]
	var total := 0
	var one_mid := 0
	var one_strong := 0
	var one_before := 0
	for d: EnemyData in GameDB.ENEMIES:
		if d.threat_tier != EnemyData.ThreatTier.NORMAL or not d.in_catalog:
			continue
		total += 1
		var m := PlayerProgress.weapon_stat_mult(int(1.5 * float(maxi(d.level, 1) - 1)))
		if mid * m >= d.max_hp:
			one_mid += 1
		if mid >= d.max_hp:
			one_before += 1
		if strong * m >= d.max_hp:
			one_strong += 1
	return "일반 몬스터 한 발에 죽는 수(전설·몸통, 한 발 중간 %d · 가장 셈 %d): 능력치 없음 중간 총 %d/%d종 → 무기 능력치 절반 중간 총 %d/%d종, 한 발이 가장 센 총 %d/%d종" % [
		int(mid), int(strong), one_before, total, one_mid, total, one_strong, total]


## 능력 포인트를 모두 무기 능력치(총은 기교, 근접은 근력)에 쏟은 캐릭터가 얼마나 빨리 잡는지(주임 QA, 숫자 출력용).
## 포인트 = 3 × (레벨 − 1) 전부. 도전 레벨 캐릭터는 "무기 능력치 절반"의 두 배 쏟은 셈이다.
func test_qa_all_points_in_weapon_stat() -> void:
	var leg := _all_dps(ItemRarity.Tier.LEGENDARY)
	var uni := _all_dps(ItemRarity.Tier.UNIQUE)
	var leg_mid: float = leg[leg.size() / 2]
	var uni_mid: float = uni[uni.size() / 2]
	var lines: Array[String] = []
	var mults: Dictionary = {}
	for lv in [20, 40, 50, 80, 109, 140, 150, 190]:
		var pr := PlayerProgress.new()
		pr.level = lv
		pr.unspent_points = PlayerProgress.POINTS_PER_LEVEL * (lv - 1)
		pr.allocate(PlayerProgress.Stat.DEX, pr.unspent_points)
		mults[lv] = pr.gun_damage_mult()
		var half := PlayerProgress.weapon_stat_mult(int(1.5 * float(lv - 1)))
		var old_melee := 1.0 + 0.015 * 1.5 * float(lv - 1)
		lines.append("Lv %d: 전부 쏟으면 ×%.2f (절반 ×%.2f, 예전 근력 절반 ×%.2f)" % [lv, mults[lv], half, old_melee])
	for lv in [150, 190]:
		lines.append("--- Lv %d 캐릭터가 모든 보스를 잡는 시간(전설 중간 / 유니크 중간, 분) ---" % lv)
		for spec: Array in BOSSES:
			var d := GameDB.enemy(spec[0])
			lines.append("  %s(체력 %d): 전설 %.1f / 유니크 %.1f (한 번 만에 쓰는 힘: 전설 중간 %d DPS × %.2f)" % [d.display_name, int(d.max_hp),
				d.max_hp / (leg_mid * float(mults[lv])) / 60.0, d.max_hp / (uni_mid * float(mults[lv])) / 60.0, int(leg_mid), float(mults[lv])])
	# 도전 레벨 캐릭터가 전부 쏟았을 때의 보스 시간
	lines.append("--- 도전 레벨 캐릭터(전부 쏟음) 보스 시간: 전설 중간 / 유니크 중간(분) vs 절반 쏟음 ---")
	for spec: Array in BOSSES:
		var lvl: int = spec[4]
		var d := GameDB.enemy(spec[0])
		var pr := PlayerProgress.new()
		pr.level = lvl
		pr.unspent_points = PlayerProgress.POINTS_PER_LEVEL * (lvl - 1)
		pr.allocate(PlayerProgress.Stat.DEX, pr.unspent_points)
		var all_in := pr.gun_damage_mult()
		var half := PlayerProgress.weapon_stat_mult(int(1.5 * float(lvl - 1)))
		lines.append("  %s Lv %d: 전부 ×%.2f → 전설 %.1f / 유니크 %.1f, 절반 ×%.2f → 전설 %.1f / 유니크 %.1f" % [d.display_name, lvl, all_in,
			d.max_hp / (leg_mid * all_in) / 60.0, d.max_hp / (uni_mid * all_in) / 60.0, half,
			d.max_hp / (leg_mid * half) / 60.0, d.max_hp / (uni_mid * half) / 60.0])
	# 일반 몬스터: Lv 150·190 캐릭터(전부 쏟음)가 전설 중간 총 한 발·1초 안에 잡는 수
	var shots: Array[float] = []
	for slot in [WeaponData.Slot.PRIMARY, WeaponData.Slot.SECONDARY]:
		for g in GameDB.weapons_for_slot(slot):
			shots.append(g.damage * float(maxi(g.pellets, 1)) * ItemRarity.damage_mult(ItemRarity.Tier.LEGENDARY))
	shots.sort()
	var shot_mid: float = shots[shots.size() / 2]
	for lv in [50, 150, 190]:
		var total := 0
		var one := 0
		var sec := 0
		for d: EnemyData in GameDB.ENEMIES:
			if d.threat_tier != EnemyData.ThreatTier.NORMAL or not d.in_catalog:
				continue
			total += 1
			var m: float = float(mults.get(lv, 1.0))
			if lv == 50:
				m = float(mults[50])
			if shot_mid * m >= d.max_hp:
				one += 1
			if d.max_hp <= leg_mid * m:
				sec += 1
		lines.append("일반 몬스터 %d종 중 Lv %d 전부-쏟음 캐릭터가 전설 중간 총 한 발에 잡는 수 %d, 1초 안에 잡는 수 %d" % [total, lv, one, sec])
	print("[QA-전부쏟음]\n", "\n".join(lines))
	assert_gt(float(mults[190]), float(mults[150]), "레벨이 높을수록 센 것은 이어진다")
