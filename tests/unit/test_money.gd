extends TestCase
## 화폐: 은화 100 = 금화 1, 금화 10 = 플레탄화 1, 플레탄화 10 = 다이화 1. 큰 단위부터 나눠 적기, 원(조·억·만) 표기, 판매가.
## 원 정수(int64)로 다루는 시장가치(은화로 나누어떨어지지 않는 가장 비싼 GOD 무기: 1조 2003억 8226만 7344원).


func test_unit_conversion() -> void:
	assert_eq(Money.GOLD, 100, "금화 1 = 은화 100")
	assert_eq(Money.PLETAN, Money.GOLD * 10, "플레탄화 1 = 금화 10")
	assert_eq(Money.DAI, Money.PLETAN * 10, "다이화 1 = 플레탄화 10")
	assert_eq(Money.DAI, 10_000, "다이화 1 = 은화 10,000")
	assert_eq(Money.split(0), [0, 0, 0, 0] as Array[int])
	assert_eq(Money.split(10_000), [1, 0, 0, 0] as Array[int])
	assert_eq(Money.split(35_082), [3, 5, 0, 82] as Array[int])
	assert_eq(Money.split(3_508_200), [350, 8, 2, 0] as Array[int])
	# 나눈 값을 다시 합치면 처음 은화가 된다.
	for v in [0, 1, 99, 100, 999, 1_000, 9_999, 10_000, 123_456, 3_508_200, 987_654_321]:
		var p := Money.split(v)
		assert_eq(p[0] * Money.DAI + p[1] * Money.PLETAN + p[2] * Money.GOLD + p[3], v, "다시 합치면 %d" % v)
		assert_true(p[1] < 10 and p[2] < 10 and p[3] < 100, "작은 단위는 다음 단위를 넘지 않는다 (%d)" % v)


func test_text_from_biggest_unit() -> void:
	assert_eq(Money.text(0), "은화 0")
	assert_eq(Money.text(82), "은화 82")
	assert_eq(Money.text(100), "금화 1 · 은화 0")
	assert_eq(Money.text(1_005), "플레탄화 1 · 금화 0 · 은화 5")
	assert_eq(Money.text(35_082), "다이화 3 · 플레탄화 5 · 금화 0 · 은화 82", "사장님 예시와 같다")
	assert_eq(Money.text(3_508_200), "다이화 350 · 플레탄화 8 · 금화 2 · 은화 0")
	assert_eq(Money.text(12_345_678), "다이화 1,234 · 플레탄화 5 · 금화 6 · 은화 78", "큰 다이화는 세 자리마다 쉼표")


func test_short_text_skips_zero_units() -> void:
	assert_eq(Money.short_text(0), "은화 0")
	assert_eq(Money.short_text(35_082), "다이화 3 · 플레탄화 5 · 은화 82")
	assert_eq(Money.short_text(1_700_000), "다이화 170")


func test_won_text_korean_units() -> void:
	assert_eq(Money.WON_PER_SILVER, 100, "은화 1 = 100원")
	assert_eq(Money.won(3_508_200), 350_820_000)
	assert_eq(Money.won_text(3_508_200), "3억 5082만 원", "지금 얻을 수 있는 가장 비싼 무기")
	assert_eq(Money.market_text(3_508_200), "시장가치 3억 5082만 원")
	assert_eq(Money.won_text(0), "0원")
	assert_eq(Money.won_text(82), "8200원")
	assert_eq(Money.won_text(100), "1만 원")
	assert_eq(Money.won_text(123), "1만 2300원")
	assert_eq(Money.won_text(1_000_000), "1억 원")
	assert_eq(Money.won_text(1_000_050), "1억 5000원", "비어 있는 만 단위는 건너뛴다")
	assert_eq(Money.won_text(10_000_000_000), "1조 원")
	assert_eq(Money.full_text(35_082), "다이화 3 · 플레탄화 5 · 금화 0 · 은화 82 (350만 8200원)")


func test_sell_price_is_half_of_market_value() -> void:
	assert_eq(Money.sell_price(0), 0)
	assert_eq(Money.sell_price(1), 1, "값이 있으면 적어도 은화 1")
	assert_eq(Money.sell_price(60), 30)
	assert_eq(Money.sell_price(175), 87)
	for id: StringName in ItemDB.ITEMS:
		if ItemDB.is_quest_item(id):
			assert_eq(ItemDB.sell_price_of(id), 0, "의뢰 물품은 팔지 않는다")
		else:
			assert_gt(ItemDB.value_of(id), 0, "%s: 재료는 시장가치가 있다" % id)
			assert_eq(ItemDB.sell_price_of(id), Money.sell_price(ItemDB.value_of(id)))
	for c: ConsumableData in GameDB.CONSUMABLES:
		assert_gt(c.value, 0, "%s: 소모품은 시장가치가 있다" % c.id)


func test_hud_money_text_stays_short() -> void:
	# HUD 칸(520px, 17px 글씨)을 넘지 않게: 아주 큰 돈도 40자 안쪽이다.
	assert_lt(Money.text(99_999_999).length(), 40)
	assert_lt(Money.text(3_508_200).length(), 40)


## 사장님 결정: 가장 비싼 GOD 무기의 시장가치는 1조 2003억 8226만 7344원(= 은화 12,003,822,673.44, 은화로는 정수가 아니다).
func test_won_amounts_with_jo_unit() -> void:
	assert_eq(Money.korean_won(1_200_382_267_344), "1조 2003억 8226만 7344원", "가장 비싼 GOD 무기")
	assert_eq(Money.market_text_won(1_200_382_267_344), "시장가치 1조 2003억 8226만 7344원")
	assert_eq(Money.korean_won(-1_200_382_267_344), "-1조 2003억 8226만 7344원")
	assert_eq(Money.korean_won(1_000_000_000_000), "1조 원")
	assert_eq(Money.korean_won(1_000_000_005_000), "1조 5000원", "비어 있는 억·만 단위는 건너뛴다")
	assert_eq(Money.korean_won(1_000_100_000_000), "1조 1억 원")
	assert_eq(Money.korean_won(12_000_000_070_000), "12조 7만 원")
	assert_eq(Money.korean_won(9_999_999_999_999), "9조 9999억 9999만 9999원")
	assert_eq(Money.korean_won(44), "44원", "100원 아래(은화 1보다 작은 값)도 적는다")
	# 원 → 은화(100원 아래는 버린다. 가게·지갑은 은화 정수만 센다)
	assert_eq(Money.silver_of_won(1_200_382_267_344), 12_003_822_673)
	assert_eq(Money.silver_of_won(350_820_000), 3_508_200)
	assert_eq(Money.silver_of_won(99), 0)
	# 화폐와 원을 함께: 은화로 나누어떨어지지 않으면 은화에 소수 두 자리
	assert_eq(Money.full_text_won(1_200_382_267_344),
		"다이화 1,200,382 · 플레탄화 2 · 금화 6 · 은화 73.44 (1조 2003억 8226만 7344원)")
	assert_eq(Money.full_text_won(1_200_382_267_305), "다이화 1,200,382 · 플레탄화 2 · 금화 6 · 은화 73.05 (1조 2003억 8226만 7305원)")
	# 나누어떨어지면 은화로 적는 예전 함수와 똑같다(상점·지갑·예전 화면이 그대로다).
	for silver: int in [0, 82, 35_082, 3_508_200, 12_003_822_673]:
		assert_eq(Money.full_text_won(Money.won(silver)), Money.full_text(silver), "은화 %d" % silver)
		assert_eq(Money.market_text_won(Money.won(silver)), Money.market_text(silver))
	assert_eq(Money.won_text(3_508_200), "3억 5082만 원", "은화로 적는 예전 함수는 그대로")
