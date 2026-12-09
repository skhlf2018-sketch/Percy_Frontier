class_name PlayerProgress
extends RefCounted
## 플레이어 성장(기획서 §10.1): 레벨, 경험치, 능력치.
## 레벨업은 HP·스태미나와 능력 포인트를 준다. 공격력은 레벨만으로 크게 늘지 않고(무기·빌드·약점 활용이 중심),
## 능력치 효과도 작게 잡아 플레이 방식을 조금씩 바꾸는 정도로 둔다.
## 지역 레벨(사장님 결정: 1지역 몬스터 Lv 1~14·보스 20 … 5지역 Lv 75~98·보스 109)은 예전의 약 3배로 넓다.
## 최고 레벨은 없다(사장님 결정: "플레이어 레벨은 무한정으로 올라갈 수 있어", 예전 최고 Lv 120을 없앴다).
## 경험치 곡선(xp_to_next)은 같은 식으로 끝없이 이어지고, 레벨업 보상은 한 번에 능력 포인트 3·최대 HP +6·최대 스태미나 +1이다
## (사장님 결정: 한때 1/3로 줄였던 것을 되돌렸다. 레벨이 많아진 만큼 캐릭터가 훨씬 세진다).
## 최대 스태미나는 레벨이 오를 때만 1씩 오른다(사장님 결정: "스테미나는 레벨 업되면 1씩 오르고 레벨업으로는 못올리게").
## 능력 포인트(지구력)로는 최대 스태미나를 못 올린다. 지구력은 스태미나 회복 속도만 늘린다.
## 정수가 넘치지 않게: 경험치 합은 INT_SAFE에서 멈추고(그 너머는 Lv 수백만이라 실제로는 닿지 않는다), 다음 레벨 경험치도 그 안에 둔다.
## 능력 포인트는 공명 장치 창에서 나눈다(+ 한 번에 1, Shift를 누른 채 +는 10씩, 누르고 있으면 계속 오른다: room_for).
## 레벨업 경험치 곡선(xp_to_next)은 예전 식 그대로다. 몬스터 경험치를 지역마다 키워 보스 앞에서 보스 레벨 조금 아래에 닿게 했다
## (docs/design/몬스터_카탈로그.md 「레벨과 경험치」).
## 예전 곡선의 저장(curve가 없는 저장)은 불러올 때 레벨을 새 지역 레벨에 맞춰 옮긴다(_migrate_legacy).
## 능력치 이름과 분배 방식은 공명 장치의 "사용자 정보" 화면(VRMMO식 상태창)으로 보여 준다.

signal xp_changed
signal leveled_up(level: int, points: int)
signal stats_changed

enum Stat { VIT, END, STR, AGI, DEX, RES, LUC }

const STAT_COUNT := 7
const STAT_NAMES: Array[String] = ["체력", "지구력", "근력", "민첩", "기교", "공명", "행운"]
const STAT_KEYS: Array[String] = ["VIT", "END", "STR", "AGI", "DEX", "RES", "LUC"]
const STAT_DESCRIPTIONS: Array[String] = [
	"최대 HP가 늘어난다.",
	"스태미나 회복 속도가 빨라진다(최대 스태미나는 레벨이 오를 때만 1씩 는다).",
	"근접 피해가 늘고, 방어할 때 스태미나를 덜 쓴다(포인트가 쌓일수록 크게 는다).",
	"이동이 빨라지고 회피 거리가 늘어난다.",
	"총 피해가 늘고(포인트가 쌓일수록 크게 는다), 반동이 줄고 재장전이 빨라진다.",
	"최대 공명과 몬스터 스킬 위력, 공명 획득량이 늘어난다.",
	"재료·보급품이 더 잘 떨어지고 스킬 핵을 얻을 확률이 조금 오른다.",
]
const BASE_STAT := 5
## 정수 계산이 넘치지 않게 잡아 둔 상한(경험치 합·다음 레벨 경험치). 64비트 정수 최댓값의 약 1/9.
const INT_SAFE := 1_000_000_000_000_000_000
## 예전(판 2)의 최고 레벨. 지금은 최고 레벨이 없다(저장 옮기기·문서용으로만 남긴다).
const OLD_MAX_LEVEL := 120
const POINTS_PER_LEVEL := 3
const BASE_HP := 100.0
const BASE_STAMINA := 100.0
const BASE_RESONANCE := 100.0
const HP_PER_LEVEL := 6.0
## 무기 능력치 곡선(사장님 결정 "밸런스 맞춰"): 근접은 근력, 총은 기교가 같은 곡선으로 피해를 올린다(예전에는 근력만 근접 피해를 올렸다).
## 배수 = 1 + (포인트 / WEAPON_STAT_SCALE)^1.5 — 처음에는 천천히, 보스 레벨에서 크게 오른다. 그 지역 도전 레벨에서 포인트 절반을
## 쏟으면 Lv 20 ×1.2 · Lv 50 ×1.6 · Lv 109 ×2.9 · Lv 150 ×4.2 · Lv 190 ×5.5(예전 근력 1.5%/포인트: Lv 150 ×4.4).
## 능력치 상한이 없으니 WEAPON_STAT_KNEE 포인트를 넘으면 느는 폭이 점점 준다(제곱근 곡선, 기울기는 이어진다).
const WEAPON_STAT_SCALE := 104.0
const WEAPON_STAT_KNEE := 300.0
## 레벨마다 최대 스태미나 +1(사장님 결정, 예전 +3). 지구력은 최대 스태미나를 올리지 않는다.
const STAMINA_PER_LEVEL := 1.0

## 레벨 곡선 판: 1 = 최고 Lv 30·레벨마다 포인트 3(지역 레벨이 Lv 2~33이던 때), 2 = 최고 Lv 120, 3 = 지금(최고 레벨 없음).
## 판 2와 3은 곡선이 같아 옮길 것이 없다(판 2의 Lv 120 저장은 그대로 Lv 120에서 계속 오른다). 저장에 남긴다.
const CURVE_VERSION := 3
## 판 1(예전 곡선)의 저장만 옮긴다
const LEGACY_CURVE := 1
## 판 1의 최고 레벨
const LEGACY_MAX_LEVEL := 30
## 판 1의 저장을 옮길 때 쓰는 레벨 짝 [예전 레벨, 지금 레벨]: 지역 보스 레벨끼리 맞춘다
## (1지역 9 → 20, 2지역 15 → 40, 3지역 20 → 50, 4지역 26 → 80, 5지역 33 → 109). 사이는 곧게 잇는다.
const LEGACY_LEVEL_MAP: Array[Vector2] = [Vector2(1, 1), Vector2(9, 20), Vector2(15, 40), Vector2(20, 50),
	Vector2(26, 80), Vector2(33, 109)]

## 시작 성향(캐릭터 생성에서 고른다). 능력치 보너스와 짧은 설명.
const ORIGINS := {
	&"marksman": {"name": "사격 탐사자", "bonus": {Stat.DEX: 2, Stat.AGI: 1},
		"desc": "총기 다루기에 익숙하다. 반동 제어와 재장전이 빠르다."},
	&"blade": {"name": "근접 탐사자", "bonus": {Stat.STR: 2, Stat.AGI: 1},
		"desc": "칼을 먼저 뽑는다. 근접 피해와 기동이 좋다."},
	&"resonant": {"name": "공명 탐사자", "bonus": {Stat.RES: 2, Stat.LUC: 1},
		"desc": "공명 장치와 잘 맞는다. 몬스터 스킬을 자주, 세게 쓴다."},
	&"survivor": {"name": "생존 탐사자", "bonus": {Stat.VIT: 2, Stat.END: 1},
		"desc": "쉽게 쓰러지지 않는다. HP가 넉넉하고 스태미나가 빨리 찬다."},
}

var character_name: String = "탐사자"
## 시작 성향(캐릭터 생성에서 고른다). 비어 있으면 보너스 없음
var origin: StringName = &""
var level: int = 1
## 현재 레벨 안에서 모은 경험치
var xp: int = 0
var total_xp: int = 0
var unspent_points: int = 0
## 분배한 포인트(성향 보너스와 기본값 제외)
var allocated: Array[int] = [0, 0, 0, 0, 0, 0, 0]


## 다음 레벨까지 모을 경험치. 레벨이 아무리 커도 같은 식으로 이어진다(정수가 넘치지 않게 INT_SAFE에서 멈춘다).
static func xp_to_next(for_level: int) -> int:
	var v := 45.0 * pow(float(maxi(for_level, 1)), 1.55)
	if v >= float(INT_SAFE):
		return INT_SAFE
	return int(round(v)) + 35


## 넘치지 않는 더하기(둘 다 0 이상일 때, 합은 INT_SAFE에서 멈춘다)
static func safe_add(a: int, b: int) -> int:
	if b > INT_SAFE - a:
		return INT_SAFE
	return a + b


func set_origin(id: StringName) -> void:
	if ORIGINS.has(id):
		origin = id
		stats_changed.emit()


func origin_name() -> String:
	return ORIGINS[origin].name if ORIGINS.has(origin) else ""


## 기본값 + 성향 보너스 + 분배한 포인트
func stat(s: int) -> int:
	var bonus: Dictionary = ORIGINS[origin].bonus if ORIGINS.has(origin) else {}
	return BASE_STAT + int(bonus.get(s, 0)) + allocated[s]


func _above_base(s: int) -> int:
	return stat(s) - BASE_STAT


## 경험치를 더한다. 오른 레벨 수를 돌려준다.
## 최고 레벨은 없다. 아주 큰 경험치도 넘치지 않는다(합은 INT_SAFE에서 멈춘다).
func add_xp(amount: int) -> int:
	if amount <= 0:
		return 0
	xp = safe_add(xp, amount)
	total_xp = safe_add(total_xp, amount)
	var gained := 0
	while xp >= xp_to_next(level) and xp_to_next(level) < INT_SAFE:
		xp -= xp_to_next(level)
		level += 1
		unspent_points = safe_add(unspent_points, POINTS_PER_LEVEL)
		gained += 1
		leveled_up.emit(level, POINTS_PER_LEVEL)
	xp_changed.emit()
	if gained > 0:
		stats_changed.emit()
	return gained


## 능력 포인트를 쓴다(여러 개를 한꺼번에 확정할 때는 apply_allocation을 쓴다).
func allocate(s: int, points: int = 1) -> bool:
	if points <= 0 or points > unspent_points:
		return false
	allocated[s] += points
	unspent_points -= points
	stats_changed.emit()
	return true


## 분배 계획(pending: 능력치별로 아직 확정하지 않은 포인트)에 능력치 s를 몇 포인트 더 올릴 수 있는지:
## 남은 포인트만큼(사장님 결정: 능력치 상한은 없다). 공명 장치 창의 +(Shift+는 10씩, 누르고 있으면 계속)가 쓴다.
func room_for(s: int, pending: Array) -> int:
	if s < 0 or s >= STAT_COUNT:
		return 0
	var planned := 0
	for i in STAT_COUNT:
		planned += int(pending[i]) if i < pending.size() else 0
	var mine := int(pending[s]) if s < pending.size() else 0
	return maxi(unspent_points - planned, 0)


## 분배 계획(능력치별 포인트 배열)을 한 번에 확정한다.
func apply_allocation(plan: Array) -> bool:
	var total := 0
	for i in STAT_COUNT:
		var n := int(plan[i]) if i < plan.size() else 0
		if n < 0:
			return false
		total += n
	if total > unspent_points:
		return false
	for i in STAT_COUNT:
		allocated[i] += int(plan[i]) if i < plan.size() else 0
	unspent_points -= total
	stats_changed.emit()
	return true


## 분배를 되돌린다(퍼시에서 성장 선택 재설정, 기획서 §9.6). 돌려받은 포인트 수를 돌려준다.
func reset_allocation() -> int:
	var refunded := 0
	for i in STAT_COUNT:
		refunded += allocated[i]
		allocated[i] = 0
	unspent_points += refunded
	stats_changed.emit()
	return refunded


# --- 능력치 효과 ---

func max_hp() -> float:
	return BASE_HP + (level - 1) * HP_PER_LEVEL + _above_base(Stat.VIT) * 4.0


func max_stamina() -> float:
	return BASE_STAMINA + (level - 1) * STAMINA_PER_LEVEL


func stamina_regen_mult() -> float:
	return 1.0 + _above_base(Stat.END) * 0.02


## 무기 능력치 포인트(기본값 위)에 따른 피해 배수. 근접(근력)과 총(기교)이 같은 곡선을 쓴다.
static func weapon_stat_mult(points: int) -> float:
	var n := maxf(float(points), 0.0)
	if n <= WEAPON_STAT_KNEE:
		return 1.0 + pow(n / WEAPON_STAT_SCALE, 1.5)
	var at_knee := pow(WEAPON_STAT_KNEE / WEAPON_STAT_SCALE, 1.5)
	var slope := 1.5 * sqrt(WEAPON_STAT_KNEE / WEAPON_STAT_SCALE) / WEAPON_STAT_SCALE
	return 1.0 + at_knee + slope * 2.0 * sqrt(WEAPON_STAT_KNEE) * (sqrt(n) - sqrt(WEAPON_STAT_KNEE))


func melee_damage_mult() -> float:
	return weapon_stat_mult(_above_base(Stat.STR))


## 총 피해 배수(기교). 근접의 근력과 같은 곡선(사장님 결정: 총도 능력치로 세진다).
func gun_damage_mult() -> float:
	return weapon_stat_mult(_above_base(Stat.DEX))


func guard_cost_mult() -> float:
	return maxf(1.0 - _above_base(Stat.STR) * 0.01, 0.7)


func move_speed_mult() -> float:
	return minf(1.0 + _above_base(Stat.AGI) * 0.006, 1.15)


func dodge_distance_mult() -> float:
	return minf(1.0 + _above_base(Stat.AGI) * 0.01, 1.3)


func recoil_mult() -> float:
	return maxf(1.0 - _above_base(Stat.DEX) * 0.015, 0.6)


func reload_speed_mult() -> float:
	return minf(1.0 + _above_base(Stat.DEX) * 0.012, 1.4)


func max_resonance() -> float:
	return BASE_RESONANCE + _above_base(Stat.RES) * 3.0


func skill_power_mult() -> float:
	return 1.0 + _above_base(Stat.RES) * 0.015


func resonance_gain_mult() -> float:
	return 1.0 + _above_base(Stat.RES) * 0.01


func drop_chance_mult() -> float:
	return 1.0 + _above_base(Stat.LUC) * 0.02


func core_chance_bonus() -> float:
	return _above_base(Stat.LUC) * 0.0025


## 능력치 한 칸의 효과를 사람이 읽을 수 있는 짧은 글로
func stat_effect_text(s: int) -> String:
	var n := _above_base(s)
	match s:
		Stat.VIT:
			return "최대 HP +%d" % int(n * 4)
		Stat.END:
			return "스태미나 회복 +%d%%" % int(n * 2)
		Stat.STR:
			return "근접 피해 +%.1f%% · 방어 소모 -%d%%" % [(melee_damage_mult() - 1.0) * 100.0, int(round((1.0 - guard_cost_mult()) * 100.0))]
		Stat.AGI:
			return "이동 +%.1f%% · 회피 거리 +%d%%" % [(move_speed_mult() - 1.0) * 100.0, int(round((dodge_distance_mult() - 1.0) * 100.0))]
		Stat.DEX:
			return "총 피해 +%.1f%% · 반동 -%d%% · 재장전 +%d%%" % [(gun_damage_mult() - 1.0) * 100.0,
				int(round((1.0 - recoil_mult()) * 100.0)), int(round((reload_speed_mult() - 1.0) * 100.0))]
		Stat.RES:
			return "최대 공명 +%d · 스킬 위력 +%.1f%%" % [int(n * 3), n * 1.5]
		Stat.LUC:
			return "드롭 +%d%% · 스킬 핵 +%.2f%%p" % [int(n * 2), core_chance_bonus() * 100.0]
	return ""


# --- 저장 ---

func to_dict() -> Dictionary:
	return {
		"name": character_name, "origin": String(origin), "level": level, "xp": xp,
		"total_xp": total_xp, "unspent": unspent_points, "allocated": allocated.duplicate(),
		"curve": CURVE_VERSION,
	}


func from_dict(d: Dictionary) -> void:
	character_name = String(d.get("name", character_name))
	origin = StringName(d.get("origin", String(origin)))
	if not ORIGINS.has(origin):
		origin = &""
	level = maxi(int(d.get("level", 1)), 1)
	xp = maxi(int(d.get("xp", 0)), 0)
	total_xp = maxi(int(d.get("total_xp", 0)), 0)
	unspent_points = maxi(int(d.get("unspent", 0)), 0)
	var a: Array = d.get("allocated", [])
	for i in STAT_COUNT:
		allocated[i] = maxi(int(a[i]), 0) if i < a.size() else 0
	if is_legacy(d):
		_migrate_legacy(int(d.get("level", 1)), xp)
	xp_changed.emit()
	stats_changed.emit()


# --- 예전 곡선(판 1)의 저장 옮기기 ---

## 예전 곡선의 저장인지(레벨이 적혀 있는데 곡선 판이 없거나 낮다)
static func is_legacy(d: Dictionary) -> bool:
	return d.has("level") and int(d.get("curve", 1)) <= LEGACY_CURVE


## 예전 레벨(소수: 다음 레벨까지 모은 비율을 더한 값)을 지금 레벨(소수)로 옮긴다(LEGACY_LEVEL_MAP 사이를 곧게 잇는다).
static func legacy_to_level(old_level: float) -> float:
	var m := LEGACY_LEVEL_MAP
	if old_level <= m[0].x:
		return m[0].y
	for i in range(1, m.size()):
		if old_level <= m[i].x:
			return lerpf(m[i - 1].y, m[i].y, (old_level - m[i - 1].x) / (m[i].x - m[i - 1].x))
	# 마지막 짝 너머는 마지막 기울기로 잇는다(예전 최고 레벨 30은 그 안에 든다).
	var a := m[m.size() - 2]
	var b := m[m.size() - 1]
	return b.y + (old_level - b.x) * (b.y - a.y) / (b.x - a.x)


## 예전 곡선의 저장(레벨·그 레벨 안의 경험치)을 옮긴 지금 레벨(소수). 예전 최고 레벨은 30이었다.
static func legacy_progress_level(old_level: int, old_xp: int) -> float:
	var old := clampi(old_level, 1, LEGACY_MAX_LEVEL)
	var frac := 0.0 if old >= LEGACY_MAX_LEVEL else clampf(float(maxi(old_xp, 0)) / float(xp_to_next(old)), 0.0, 0.999)
	return maxf(legacy_to_level(float(old) + frac), 1.0)


## 예전 곡선의 저장 문서(progress)를 옮긴 지금 레벨(저장 목록에 보인다)
static func migrated_level_of(d: Dictionary) -> int:
	return maxi(int(floor(legacy_progress_level(int(d.get("level", 1)), int(d.get("xp", 0))) + 0.0001)), 1)


## 레벨 1에서 그 레벨까지 모아야 하는 경험치 합(INT_SAFE에서 멈춘다)
static func total_xp_to(for_level: int) -> int:
	var sum := 0
	for l in range(1, maxi(for_level, 1)):
		sum = safe_add(sum, xp_to_next(l))
		if sum >= INT_SAFE:
			break
	return sum


## 예전 곡선의 레벨·경험치를 지금 곡선으로 옮긴다. 다음 레벨까지 모은 비율도 이어 간다.
## 능력 포인트: 지금 레벨까지 얻었을 포인트에서 이미 나눈 포인트를 뺀 만큼이 남는다(나눈 것은 되돌리지 않는다,
## 이미 나눈 것이 더 많으면 남은 포인트 0).
func _migrate_legacy(old_level: int, old_xp: int) -> void:
	var lv := legacy_progress_level(old_level, old_xp)
	level = maxi(int(floor(lv + 0.0001)), 1)
	xp = int(floor(clampf(lv - float(level), 0.0, 0.999) * float(xp_to_next(level))))
	total_xp = total_xp_to(level) + xp
	var spent := 0
	for v in allocated:
		spent += v
	unspent_points = maxi(0, (level - 1) * POINTS_PER_LEVEL - spent)
