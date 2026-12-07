class_name ItemRarity
extends RefCounted
## 아이템 등급 14단계(사장님 결정, 표: docs/design/아이템_등급_화폐_시장가치.md). 몬스터 위협 등급과는 별개의 체계다.
## 등급마다 이름·색·움직임·빛기둥·UI 테두리·시장가치 범위를 이 파일의 표(TABLE) 한 곳에서 정한다.
## 위 등급일수록 화려하다: 전설부터 은은히 숨 쉬고, 울트라·슈퍼는 반짝이며, 개발자·해커·meme는 장난스럽게 움직이고,
## 맨 위 ROYAL·GOD는 눈부시게 빛난다(사장님이 나중에 추가: ROYAL 피해 ×60, GOD 피해 ×100).
## 코드의 이름은 예전 6단계 때 이름을 그대로 쓴다(STANDARD = 일반, IMPROVED = 초일반). 다른 코드가 깨지지 않게 하려는 것.
## 저장에는 등급 번호(0부터)가 남는다. 새 등급은 늘 enum 끝에 덧붙여 예전 번호가 바뀌지 않게 한다(meme = 11 그대로).

enum Tier { STANDARD, IMPROVED, RARE, EPIC, LEGENDARY, MYTHIC, UNIQUE, ULTRA, SUPER, DEVELOPER, HACKER, MEME, ROYAL, GOD }

## 색의 움직임
## PULSE 숨 쉬듯 밝아졌다 어두워짐 · SHIMMER 두 색 사이를 물결치듯 · SPARKLE 흰빛으로 반짝 ·
## BLINK 깜빡임(개발자: 아직 색을 안 칠한 것처럼 흰색↔분홍 체크) · GLITCH 초록 화면이 지직거림 · RAINBOW 무지개 ·
## RADIANT 눈부심(두 색 사이를 천천히 오가다 이따금 흰빛으로 번쩍: ROYAL 진보라↔금빛, GOD 흰 금빛↔흰빛)
enum Fx { NONE, PULSE, SHIMMER, SPARKLE, BLINK, GLITCH, RAINBOW, RADIANT }

const COUNT := 14
const TOP := Tier.GOD

## 가장 비싼 GOD 무기의 시장가치(원, 사장님 결정): 1조 2003억 8226만 7344원 — 게임 전체에서 가장 비싼 무기(「창세의 새벽」).
## 은화 1 = 100원이라 은화로는 12,003,822,673.44개로 정수가 아니다. 그래서 GOD 범위의 꼭대기는 원(int64)으로 따로 둔다
## (표의 "top_won"). 은화로 셀 때는 100원 아래를 버린 12,003,822,673이다.
const GOD_TOP_WON := 1_200_382_267_344

## 등급 표. color는 sRGB. alt는 움직일 때 섞는 두 번째 색. beam은 바닥에 떨어진 아이템의 빛기둥 높이(m),
## glow는 그 빛의 세기, border는 UI 테두리 두께(px). value는 강화하지 않은 무기의 시장가치 범위(은화).
## top_won이 있으면 그 등급 범위의 꼭대기를 원으로 정확히 적은 값이다(은화로 나누어떨어지지 않을 때. 지금은 GOD만).
## 범위는 등급마다 약 2.1배씩 오르고, meme의 최고값은 정확히 은화 3,508,200(= 3억 5082만 원)이다(지금 얻을 수 있는 가장 비싼 무기).
## ROYAL 범위는 같은 곡선으로 그 위에 이었다(meme 바로 위에서 시작한다). GOD는 ROYAL 바로 위에서 시작하고,
## 꼭대기는 사장님이 정한 가장 비싼 GOD 무기의 값(GOD_TOP_WON)이다.
## damage는 무기 피해 배수(사장님 결정: 등급에 따라 피해가 크게 다르다). 같은 무기라도 일반 ×1 → 전설 ×3이고,
## 전설까지는 등급마다 약 1.3배, 그 위는 약 1.4배씩 더 가파르게 오른다(meme ×34). 일반은 예전 피해 그대로다.
## ROYAL ×60 · GOD ×100은 사장님이 정한 값이다(곡선보다 더 크게 뛴다).
## 시장가치(value)와 대장간 규칙(Forge)은 이 배수와 상관없다. 저장에는 등급만 남으므로 예전 무기도 이 배수를 따른다.
const TABLE := [
	{"name": "일반", "color": Color(0.71, 0.73, 0.76), "alt": Color(0.71, 0.73, 0.76), "fx": Fx.NONE,
		"beam": 1.1, "glow": 0.5, "border": 1, "value": [500, 999], "damage": 1.0},
	{"name": "초일반", "color": Color(0.37, 0.82, 0.41), "alt": Color(0.37, 0.82, 0.41), "fx": Fx.NONE,
		"beam": 1.4, "glow": 0.62, "border": 1, "value": [1_000, 2_199], "damage": 1.3},
	{"name": "레어", "color": Color(0.25, 0.55, 1.0), "alt": Color(0.25, 0.55, 1.0), "fx": Fx.NONE,
		"beam": 1.7, "glow": 0.74, "border": 2, "value": [2_200, 4_599], "damage": 1.7},
	{"name": "에픽", "color": Color(0.66, 0.33, 0.97), "alt": Color(0.66, 0.33, 0.97), "fx": Fx.NONE,
		"beam": 2.0, "glow": 0.86, "border": 2, "value": [4_600, 9_599], "damage": 2.3},
	{"name": "전설", "color": Color(1.0, 0.6, 0.1), "alt": Color(1.0, 0.82, 0.45), "fx": Fx.PULSE,
		"beam": 2.3, "glow": 1.0, "border": 2, "value": [9_600, 19_999], "damage": 3.0},
	{"name": "신화", "color": Color(1.0, 0.2, 0.27), "alt": Color(1.0, 0.55, 0.5), "fx": Fx.PULSE,
		"beam": 2.6, "glow": 1.12, "border": 3, "value": [20_000, 41_999], "damage": 4.2},
	{"name": "유니크", "color": Color(0.12, 0.88, 0.82), "alt": Color(0.7, 1.0, 0.96), "fx": Fx.PULSE,
		"beam": 2.9, "glow": 1.24, "border": 3, "value": [42_000, 87_999], "damage": 6.0},
	{"name": "울트라", "color": Color(1.0, 0.37, 0.79), "alt": Color(0.62, 0.42, 1.0), "fx": Fx.SHIMMER,
		"beam": 3.2, "glow": 1.36, "border": 3, "value": [88_000, 179_999], "damage": 8.5},
	{"name": "슈퍼", "color": Color(1.0, 0.91, 0.29), "alt": Color(1.0, 1.0, 1.0), "fx": Fx.SPARKLE,
		"beam": 3.5, "glow": 1.5, "border": 4, "value": [180_000, 379_999], "damage": 12.0},
	{"name": "개발자", "color": Color(0.95, 0.95, 0.95), "alt": Color(1.0, 0.0, 1.0), "fx": Fx.BLINK,
		"beam": 3.8, "glow": 1.62, "border": 4, "value": [380_000, 799_999], "damage": 17.0},
	{"name": "해커", "color": Color(0.13, 1.0, 0.33), "alt": Color(0.02, 0.3, 0.08), "fx": Fx.GLITCH,
		"beam": 4.1, "glow": 1.76, "border": 4, "value": [800_000, 1_699_999], "damage": 24.0},
	# meme는 늘 무지개로 돈다. color는 움직일 수 없는 곳(목록 글자·칩)에 쓰는 라임빛.
	{"name": "meme", "color": Color(0.72, 1.0, 0.16), "alt": Color(1.0, 0.3, 0.85), "fx": Fx.RAINBOW,
		"beam": 4.6, "glow": 2.0, "border": 5, "value": [1_700_000, 3_508_200], "damage": 34.0},
	# ROYAL: 왕관 같은 진보라에 금빛이 번진다. GOD: 흰 금빛이 흰빛으로 눈부시게 번쩍인다.
	{"name": "ROYAL", "color": Color(0.52, 0.1, 0.92), "alt": Color(1.0, 0.8, 0.28), "fx": Fx.RADIANT,
		"beam": 5.2, "glow": 2.3, "border": 5, "value": [3_508_201, 7_399_999], "damage": 60.0},
	{"name": "GOD", "color": Color(1.0, 0.86, 0.6), "alt": Color(1.0, 1.0, 1.0), "fx": Fx.RADIANT,
		"beam": 6.0, "glow": 2.7, "border": 6, "value": [7_400_000, 12_003_822_673], "top_won": GOD_TOP_WON, "damage": 100.0},
]

## 무기의 기준값(데이터의 price)은 일반 등급일 때의 시장가치로 500~999 은화다. 등급 배수는 그 등급 범위의 최저값 ÷ 500.
const BASE_VALUE_MIN := 500
const BASE_VALUE_MAX := 999

## 재료 등급(사장님 결정: 재료도 무기와 같은 등급, 지금 14등급): 재료의 시장가치(은화)가 이 값 이상이면 그 등급이다.
## 재료는 무기보다 싸므로 범위가 따로 있다. 등급마다 2배씩 오른다(일반 ~99 · 초일반 100~ · 레어 200~ · 에픽 400~ ·
## 전설 800~ · 신화 1,600~ · 유니크 3,200~ … ROYAL 204,800~ · GOD 409,600~). 희귀 전리품은 전설, 보스 핵은 신화·유니크가 된다.
const MATERIAL_VALUE_MIN: Array[int] = [0, 100, 200, 400, 800, 1_600, 3_200, 6_400, 12_800, 25_600, 51_200, 102_400,
	204_800, 409_600]

## 예전 6단계(표준·개량·희귀·에픽·전설·유니크)의 값 → 지금 등급. 예전 유니크는 지금 유니크(6)로 옮긴다.
const LEGACY_TIERS: Array[int] = [Tier.STANDARD, Tier.IMPROVED, Tier.RARE, Tier.EPIC, Tier.LEGENDARY, Tier.UNIQUE]


static func clamp_tier(tier: int) -> int:
	return clampi(tier, 0, COUNT - 1)


static func _row(tier: int) -> Dictionary:
	return TABLE[clamp_tier(tier)]


static func tier_name(tier: int) -> String:
	return String(_row(tier).name)


## 등급의 바탕색(움직이지 않는 곳: 목록 글자, 칩)
static func tier_color(tier: int) -> Color:
	return _row(tier).color


static func fx_of(tier: int) -> int:
	return int(_row(tier).fx)


## 예전 저장의 희귀도 값(0~5)을 지금 등급으로 옮긴다.
static func from_legacy(old_tier: int) -> int:
	return LEGACY_TIERS[clampi(old_tier, 0, LEGACY_TIERS.size() - 1)]


# --- 시장가치 범위 ---

## 이 등급의 무기 시장가치 범위 [최저, 최고](은화, 강화 전)
static func value_range(tier: int) -> Array[int]:
	var r: Array = _row(tier).value
	return [int(r[0]), int(r[1])]


## 등급 배수: 일반 등급 값에 곱하는 수(일반 1, 초일반 2, 레어 4.4, … meme 3400, ROYAL 약 7016, GOD 14800)
static func value_mult(tier: int) -> float:
	return float(value_range(tier)[0]) / float(BASE_VALUE_MIN)


## 이 등급의 무기 시장가치 범위 [최저, 최고](원, int64). 은화 범위 × 100이고, top_won이 있는 등급(GOD)은
## 꼭대기가 그 값이다(은화로 나누어떨어지지 않는다).
static func value_range_won(tier: int) -> Array[int]:
	var r := value_range(tier)
	var row := _row(tier)
	return [r[0] * Money.WON_PER_SILVER, int(row.get("top_won", r[1] * Money.WON_PER_SILVER))]


## 무기 시장가치: 기준값(일반 등급 값) × 등급 배수. 늘 그 등급 범위 안에 든다.
## fixed가 0보다 크면 그 값을 쓴다(값이 정해진 무기). 이때도 등급 범위를 넘지 않는다.
static func weapon_value(base_value: int, tier: int, fixed: int = 0) -> int:
	var r := value_range(tier)
	var v := fixed if fixed > 0 else int(round(float(clampi(base_value, BASE_VALUE_MIN, BASE_VALUE_MAX)) * value_mult(tier)))
	return clampi(v, r[0], r[1])


## 무기 시장가치(원, int64). fixed_won이 0보다 크면 그 값을 쓴다(원으로 값이 정해진 무기, 등급 범위 안으로).
## 아니면 은화 시장가치(weapon_value) × 100이다.
static func weapon_value_won(base_value: int, tier: int, fixed_won: int = 0) -> int:
	if fixed_won <= 0:
		return weapon_value(base_value, tier) * Money.WON_PER_SILVER
	var r := value_range_won(tier)
	return clampi(fixed_won, r[0], r[1])


## 재료의 등급: 시장가치(은화)로 정한다(MATERIAL_VALUE_MIN).
static func material_tier(value: int) -> int:
	var tier := 0
	for i in COUNT:
		if value >= MATERIAL_VALUE_MIN[i]:
			tier = i
	return tier


## 이 등급 재료의 시장가치 범위 [최저, 최고](은화). 맨 위는 최고가 없다(-1).
static func material_value_range(tier: int) -> Array[int]:
	var t := clamp_tier(tier)
	return [MATERIAL_VALUE_MIN[t], MATERIAL_VALUE_MIN[t + 1] - 1 if t + 1 < COUNT else -1]


# --- 피해 배수 ---

## 이 등급 무기의 피해 배수(일반 1, 초일반 1.3, 레어 1.7, 에픽 2.3, 전설 3, 신화 4.2, 유니크 6, … meme 34, ROYAL 60, GOD 100)
static func damage_mult(tier: int) -> float:
	return float(_row(tier).damage)


## 피해 배수를 짧게 적는다: "×3", "×1.3"
static func damage_text(tier: int) -> String:
	var m := damage_mult(tier)
	return "×%d" % int(m) if is_equal_approx(m, roundf(m)) else "×%.1f" % m


# --- 빛기둥·테두리 ---

static func beam_height(tier: int) -> float:
	return float(_row(tier).beam)


static func glow(tier: int) -> float:
	return float(_row(tier).glow)


static func border_width(tier: int) -> int:
	return int(_row(tier).border)


## 0~1: 등급이 높을수록 1에 가깝다(빛기둥 굵기·투명도 같은 부드러운 값에 쓴다).
static func level(tier: int) -> float:
	return float(clamp_tier(tier)) / float(COUNT - 1)


# --- 움직이는 색 ---

## t초일 때의 색(움직이는 등급은 시간에 따라 바뀐다). 빛기둥·바닥 이름표·HUD 무기 이름에 쓴다.
static func animated_color(tier: int, t: float) -> Color:
	var row := _row(tier)
	var c: Color = row.color
	var alt: Color = row.alt
	match int(row.fx):
		Fx.PULSE:
			return c.lerp(alt, 0.35 * (0.5 + 0.5 * sin(t * 2.4)))
		Fx.SHIMMER:
			return c.lerp(alt, 0.5 + 0.5 * sin(t * 3.0))
		Fx.SPARKLE:
			return c.lerp(alt, pow(0.5 + 0.5 * sin(t * 7.0), 6.0))
		Fx.BLINK:
			return alt if int(floor(t * 2.5)) % 2 == 1 else c
		Fx.GLITCH:
			# 대부분은 형광 초록, 가끔 몇 프레임씩 어둡게 끊기거나 하얗게 튄다.
			var k := int(floor(t * 14.0))
			var r := float(((k * 1103515245 + 12345) >> 8) & 0xFFFF) / 65535.0
			if r > 0.9:
				return alt
			if r > 0.82:
				return c.lerp(Color(1, 1, 1), 0.7)
			return c
		Fx.RAINBOW:
			return Color.from_hsv(fposmod(t * 0.35, 1.0), 0.8, 1.0)
		Fx.RADIANT:
			# 두 색 사이를 천천히 오가다가(빠르기가 다른 두 물결이 겹쳐) 이따금 흰빛으로 번쩍인다.
			var base := c.lerp(alt, 0.5 + 0.5 * sin(t * 1.8))
			var flare := pow(0.5 + 0.5 * sin(t * 4.3), 12.0)
			return base.lerp(Color(1, 1, 1), 0.8 * flare)
	return c


## RichTextLabel(BBCode)에 넣는 등급 글자: 움직이는 등급은 BBCode 효과로 움직인다.
static func bbcode(tier: int, text: String) -> String:
	var row := _row(tier)
	var hex := (row.color as Color).to_html(false)
	var alt := (row.alt as Color).to_html(false)
	match int(row.fx):
		Fx.PULSE:
			return "[pulse freq=0.4 color=#%s ease=-2.0][color=#%s]%s[/color][/pulse]" % [alt, hex, text]
		Fx.SHIMMER:
			return "[wave amp=12 freq=3][pulse freq=0.5 color=#%s ease=-1.0][color=#%s]%s[/color][/pulse][/wave]" % [alt, hex, text]
		Fx.SPARKLE:
			return "[pulse freq=1.6 color=#ffffff ease=-6.0][color=#%s]%s[/color][/pulse]" % [hex, text]
		Fx.BLINK:
			return "[pulse freq=1.25 color=#%s ease=-12.0][color=#%s]%s[/color][/pulse]" % [alt, hex, text]
		Fx.GLITCH:
			return "[shake rate=22 level=6 connected=0][color=#%s]%s[/color][/shake]" % [hex, text]
		Fx.RAINBOW:
			return "[rainbow freq=0.4 sat=0.8 val=1.0][wave amp=18 freq=4]%s[/wave][/rainbow]" % text
		Fx.RADIANT:
			# [pulse]는 글자 색에 그 색을 곱한다(어둡게만 바꾼다). 두 색의 가운데 색을 곱해 제 빛깔 안에서 숨 쉬게 한다.
			var mid := (row.color as Color).lerp(row.alt as Color, 0.5).to_html(false)
			return "[wave amp=10 freq=2.5][pulse freq=0.9 color=#%s ease=-3.0][color=#%s]%s[/color][/pulse][/wave]" % [mid, hex, text]
	return "[color=#%s]%s[/color]" % [hex, text]


## 등급 테두리(가방·비교 창): 등급 색 테두리. 위 등급일수록 두껍고, 유니크부터는 등급 색으로 은은히 번진다.
## 눈부신 등급(ROYAL·GOD)은 두 번째 색으로 번진다(ROYAL 금빛, GOD 흰빛).
static func frame_style(tier: int) -> StyleBoxFlat:
	var c := tier_color(tier)
	var w := border_width(tier)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(c.darkened(0.85), 0.55)
	sb.border_color = Color(c, 0.9)
	sb.border_width_left = w + 2
	sb.border_width_top = w
	sb.border_width_right = w
	sb.border_width_bottom = w
	sb.corner_radius_top_left = 3
	sb.corner_radius_top_right = 3
	sb.corner_radius_bottom_left = 3
	sb.corner_radius_bottom_right = 3
	if tier >= Tier.UNIQUE:
		var halo: Color = _row(tier).alt if fx_of(tier) == Fx.RADIANT else c
		sb.shadow_color = Color(halo, 0.35)
		sb.shadow_size = 4 + 2 * (clamp_tier(tier) - Tier.UNIQUE)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb
