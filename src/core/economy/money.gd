class_name Money
extends RefCounted
## 게임 화폐(실제 돈이 아니다). 표: docs/design/아이템_등급_화폐_시장가치.md
## 값(가격·시장가치)은 은화 정수 하나로 세고, 보여 줄 때만 큰 단위부터 나눠 적는다.
##   은화 100 = 금화 1, 금화 10 = 플레탄화 1, 플레탄화 10 = 다이화 1  (다이화 1 = 은화 10,000)
##   예: 은화 35,082 → "다이화 3 · 플레탄화 5 · 금화 0 · 은화 82"
## 가진 돈은 지갑(Wallet)이 화폐 네 가지를 따로 센다(금전점에서 서로 바꾼다). 지갑을 적을 때는 wallet_text.
## 시장가치는 은화 1 = 100원으로 세어 한국식 억·만 단위로 적는다. 예: 은화 3,508,200 → "3억 5082만 원"
## 돈을 화면에 적을 때는 늘 이 파일의 함수를 쓴다(단위를 바꾸면 여기만 고친다).

const GOLD := 100
const PLETAN := 1_000
const DAI := 10_000
## 큰 단위부터: [이름, 은화로 얼마]
const UNITS := [["다이화", DAI], ["플레탄화", PLETAN], ["금화", GOLD], ["은화", 1]]
## UNITS(와 지갑 칸)의 순서: 큰 단위부터
const DAI_UNIT := 0
const PLETAN_UNIT := 1
const GOLD_UNIT := 2
const SILVER_UNIT := 3
const UNIT_COUNT := 4
## 화폐 글자색(UNITS 순서, sRGB): 다이화 하늘빛 · 플레탄화 백금빛 · 금화 금빛 · 은화 은빛
const UNIT_COLORS: Array[Color] = [Color(0.55, 0.85, 1.0), Color(0.82, 0.9, 0.92), Color(1.0, 0.8, 0.3), Color(0.8, 0.82, 0.86)]
## 은화 1의 시장가치(원)
const WON_PER_SILVER := 100
## 가게가 사 가는 값: 시장가치의 절반(재료·무기 모두). 가게에서 살 때는 시장가치 그대로 낸다.
const SELL_RATIO := 0.5

## 저장 문서의 경제 판. 1: 은화가 지금의 1/5 값이던 예전 경제(0.6.0까지) · 2: 지금
const ECONOMY_VERSION := 2
## 예전 경제의 은화를 지금 경제로 옮길 때 곱하는 수(상점 값·몬스터 은화·의뢰 보상을 모두 5배로 올렸다)
const LEGACY_SILVER_SCALE := 5


## 은화를 [다이화, 플레탄화, 금화, 은화]로 나눈다(음수면 크기만 나눈다).
static func split(silver: int) -> Array[int]:
	var rest := absi(silver)
	var out: Array[int] = []
	for u: Array in UNITS:
		var size := int(u[1])
		out.append(rest / size)
		rest = rest % size
	return out


## 큰 단위부터 나눠 적는다. 가장 큰 단위부터 은화까지 0도 빠뜨리지 않는다.
## 0 → "은화 0", 82 → "은화 82", 35,082 → "다이화 3 · 플레탄화 5 · 금화 0 · 은화 82"
static func text(silver: int) -> String:
	return ("-" if silver < 0 else "") + _coins_text(split(silver))


## 지갑(화폐별 개수, 큰 단위부터 [다이화, 플레탄화, 금화, 은화])을 적는다. 적는 법은 text와 같다:
## 가진 것 가운데 가장 큰 단위부터 은화까지 0도 적는다. [0, 0, 5, 1350] → "금화 5 · 은화 1,350"
static func wallet_text(coins: Array[int]) -> String:
	return _coins_text(coins)


static func _coins_text(parts: Array[int]) -> String:
	var out: Array[String] = []
	for i in parts.size():
		if out.is_empty() and parts[i] == 0 and i < parts.size() - 1:
			continue
		out.append("%s %s" % [UNITS[i][0], _grouped(parts[i])])
	return " · ".join(out)


## 화폐 이름(UNITS 순서)
static func unit_name(unit: int) -> String:
	return String(UNITS[clampi(unit, 0, UNIT_COUNT - 1)][0])


## 화폐 하나가 은화 몇 개인지(UNITS 순서)
static func unit_size(unit: int) -> int:
	return int(UNITS[clampi(unit, 0, UNIT_COUNT - 1)][1])


## 한 단계 큰 화폐 하나로 바꾸려면 이 화폐가 몇 개 필요한지(은화 100 · 금화 10 · 플레탄화 10). 맨 위(다이화)는 0.
static func up_ratio(unit: int) -> int:
	if unit <= 0 or unit >= UNIT_COUNT:
		return 0
	return unit_size(unit - 1) / unit_size(unit)


## 짧게 적는다(바닥 이름표처럼 좁은 곳): 0인 단위는 뺀다. 35,082 → "다이화 3 · 플레탄화 5 · 은화 82"
static func short_text(silver: int) -> String:
	var parts := split(silver)
	var out: Array[String] = []
	for i in parts.size():
		if parts[i] != 0:
			out.append("%s %s" % [UNITS[i][0], _grouped(parts[i])])
	if out.is_empty():
		return "은화 0"
	return ("-" if silver < 0 else "") + " · ".join(out)


## 은화의 시장가치(원)
static func won(silver: int) -> int:
	return silver * WON_PER_SILVER


## 원을 한국식 억·만 단위로 적는다. 3,508,200 은화 → "3억 5082만 원", 82 은화 → "8200원", 123 은화 → "1만 2300원"
static func won_text(silver: int) -> String:
	return korean_won(won(silver))


## 원 금액을 조·억·만 단위로 적는다. 끝자리가 비면 "원" 앞에 띄어 쓴다("1만 원"), 아니면 붙인다("8200원").
static func korean_won(amount: int) -> String:
	var n := absi(amount)
	if n == 0:
		return "0원"
	var parts: Array[String] = []
	for u: Array in [["조", 1_000_000_000_000], ["억", 100_000_000], ["만", 10_000]]:
		var size := int(u[1])
		if n >= size:
			parts.append("%d%s" % [n / size, u[0]])
			n = n % size
	var minus := "-" if amount < 0 else ""
	if n > 0:
		parts.append("%d" % n)
		return minus + " ".join(parts) + "원"
	return minus + " ".join(parts) + " 원"


## "시장가치 3억 5082만 원"
static func market_text(silver: int) -> String:
	return "시장가치 %s" % won_text(silver)


## 화폐와 원을 함께: "다이화 3 · 플레탄화 5 · 금화 0 · 은화 82 (350만 8200원)"
static func full_text(silver: int) -> String:
	return "%s (%s)" % [text(silver), won_text(silver)]


## 가게가 사 가는 값(시장가치의 절반, 시장가치가 있으면 적어도 은화 1)
static func sell_price(market_value: int) -> int:
	if market_value <= 0:
		return 0
	return maxi(1, int(floor(float(market_value) * SELL_RATIO)))


## 세 자리마다 쉼표: 1234567 → "1,234,567"
static func grouped(n: int) -> String:
	return _grouped(n)


static func _grouped(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if n < 0 else "") + out
