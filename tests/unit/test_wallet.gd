extends TestCase
## 지갑과 금전점(사장님 결정): 은화·금화·플레탄화·다이화를 따로 세고, 금전점에서 수수료 없이 위·아래로 바꾼다.
## 값을 치를 때는 작은 돈부터 알아서 모아 내고 거슬러 받는다. 저장·예전 저장(은화 합만 있는 것) 옮기기.

const S := Money.SILVER_UNIT
const G := Money.GOLD_UNIT
const P := Money.PLETAN_UNIT
const D := Money.DAI_UNIT


func after_each() -> void:
	GameState.reset_session()


func _wallet(dai: int, pletan: int, gold: int, silver: int) -> Wallet:
	var w := Wallet.new()
	w.coins = [dai, pletan, gold, silver]
	return w


func test_rates_and_total() -> void:
	assert_eq(Money.up_ratio(S), 100, "은화 100 = 금화 1")
	assert_eq(Money.up_ratio(G), 10, "금화 10 = 플레탄화 1")
	assert_eq(Money.up_ratio(P), 10, "플레탄화 10 = 다이화 1")
	assert_eq(Money.up_ratio(D), 0, "다이화가 가장 크다")
	var w := _wallet(1, 2, 3, 45)
	assert_eq(w.total(), 10_000 + 2_000 + 300 + 45)
	assert_eq(Money.wallet_text(w.coins), "다이화 1 · 플레탄화 2 · 금화 3 · 은화 45")
	assert_eq(Money.wallet_text(_wallet(0, 0, 5, 1350).coins), "금화 5 · 은화 1,350", "가진 것 가운데 가장 큰 단위부터")
	assert_eq(Money.wallet_text(Wallet.new().coins), "은화 0")


func test_exchange_up_and_down_keeps_total() -> void:
	var w := _wallet(0, 0, 0, 250)
	assert_true(w.can_exchange_up(S))
	assert_true(w.exchange_up(S), "은화 100개 → 금화 1개")
	assert_eq(w.coins, [0, 0, 1, 150] as Array[int])
	assert_true(w.exchange_up(S))
	assert_false(w.exchange_up(S), "은화 50개로는 금화로 못 바꾼다")
	assert_eq(w.coins, [0, 0, 2, 50] as Array[int])
	assert_false(w.exchange_up(G), "금화 2개로는 플레탄화로 못 바꾼다")
	assert_eq(w.total(), 250, "수수료 없음: 합이 그대로")
	assert_true(w.exchange_down(G), "금화 1개 → 은화 100개")
	assert_eq(w.coins, [0, 0, 1, 150] as Array[int])
	assert_false(w.exchange_down(S), "은화보다 작은 돈은 없다")
	assert_false(w.exchange_up(D), "다이화보다 큰 돈은 없다")
	var big := _wallet(2, 0, 0, 0)
	assert_true(big.exchange_down(D), "다이화 1 → 플레탄화 10")
	assert_true(big.exchange_down(P, 3), "플레탄화 3 → 금화 30")
	assert_eq(big.coins, [1, 7, 30, 0] as Array[int])
	assert_true(big.exchange_up(G, 3), "금화 30 → 플레탄화 3")
	assert_true(big.exchange_up(P))
	assert_eq(big.coins, [2, 0, 0, 0] as Array[int])
	assert_eq(big.total(), 20_000)


func test_tidy_up_uses_fewest_coins() -> void:
	var w := _wallet(0, 0, 3, 12_345)
	assert_true(w.tidy_up())
	assert_eq(w.coins, [1, 2, 6, 45] as Array[int], "은화 12,645 = 다이화 1 · 플레탄화 2 · 금화 6 · 은화 45")
	assert_false(w.tidy_up(), "이미 정리되어 있으면 바뀌지 않는다")


func test_pay_collects_small_coins_first_and_gives_change() -> void:
	var w := _wallet(0, 0, 3, 50)
	assert_true(w.pay(175), "합 350으로 175를 낸다")
	assert_eq(w.total(), 175)
	assert_eq(w.coins, [0, 0, 1, 75] as Array[int], "은화 50 + 금화 2를 내고 은화 75를 거슬러 받는다")
	var rich := _wallet(1, 0, 0, 0)
	assert_true(rich.pay(175), "다이화 하나로 내면 큰 돈부터 거슬러 받는다")
	assert_eq(rich.coins, [0, 9, 8, 25] as Array[int])
	assert_eq(rich.total(), 10_000 - 175)
	var poor := _wallet(0, 0, 1, 20)
	assert_false(poor.pay(121), "모자라면 못 낸다")
	assert_eq(poor.coins, [0, 0, 1, 20] as Array[int], "못 내면 그대로")
	assert_true(poor.pay(120))
	assert_eq(poor.total(), 0)
	assert_false(_wallet(0, 0, 0, 5).pay(-1), "음수는 안 된다")
	# 아무렇게나 섞인 지갑에서 여러 값을 내도 합은 늘 정확히 줄고, 개수는 음수가 되지 않는다.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 300:
		var r := _wallet(rng.randi_range(0, 3), rng.randi_range(0, 12), rng.randi_range(0, 25), rng.randi_range(0, 900))
		var before := r.total()
		var price := rng.randi_range(0, before + 50)
		var ok := r.pay(price)
		assert_eq(ok, price <= before)
		assert_eq(r.total(), before - price if ok else before)
		for c in r.coins:
			assert_ge(c, 0)


func test_receive_uses_big_coins() -> void:
	var w := Wallet.new()
	w.receive(1_754_100)
	assert_eq(w.coins, [175, 4, 1, 0] as Array[int], "무지개 뿅망치 판 값은 큰 돈으로")
	w.add_coins(S, 30)
	assert_eq(w.count(S), 30, "몬스터 은화는 은화 그대로")
	assert_eq(w.total(), 1_754_130)


func test_game_state_money_and_shop_flow() -> void:
	GameState.add_silver(250)
	assert_eq(GameState.wallet.coins, [0, 0, 0, 250] as Array[int], "주운 은화는 은화로 쌓인다")
	assert_eq(GameState.silver, 250, "silver는 모두 합친 값")
	GameState.receive_money(1_500)
	assert_eq(GameState.wallet.coins, [0, 1, 5, 250] as Array[int], "가게·의뢰 돈은 큰 돈으로")
	assert_eq(GameState.money_text(), "플레탄화 1 · 금화 5 · 은화 250")
	assert_true(GameState.spend_silver(1_200))
	assert_eq(GameState.silver, 550)
	assert_eq(GameState.wallet.coins, [0, 0, 5, 50] as Array[int], "은화·금화·플레탄화를 내고 거슬러 받았다")
	assert_false(GameState.spend_silver(551), "모자라면 못 산다")
	assert_true(GameState.exchange_down(G, 2), "금화 2 → 은화 200")
	assert_eq(GameState.wallet.coins, [0, 0, 3, 250] as Array[int])
	assert_true(GameState.exchange_up(S))
	assert_true(GameState.tidy_money())
	assert_eq(GameState.wallet.coins, [0, 0, 5, 50] as Array[int])
	assert_false(GameState.tidy_money(), "이미 정리됨")
	assert_eq(GameState.silver, 550, "바꿔도 합은 그대로")


func test_wallet_saves_and_old_saves_convert() -> void:
	GameState.add_silver(1_234)
	GameState.receive_money(20_000)
	var doc := GameState.to_dict()
	assert_eq(doc.wallet, [2, 0, 0, 1_234] as Array[int])
	assert_eq(int(doc.silver), 21_234, "예전 판이 읽는 은화 합도 남긴다")
	# JSON을 거치면 숫자가 실수가 된다.
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(doc))
	GameState.reset_session()
	GameState.from_dict(parsed)
	assert_eq(GameState.wallet.coins, [2, 0, 0, 1_234] as Array[int], "화폐별 개수가 그대로")
	# 지갑이 없는 예전 저장: 은화 합을 예전 화면 그대로(큰 돈부터) 채운다.
	var old := GameState.to_dict()
	old.erase("wallet")
	old["silver"] = 35_082
	GameState.from_dict(old)
	assert_eq(GameState.wallet.coins, [3, 5, 0, 82] as Array[int], "다이화 3 · 플레탄화 5 · 금화 0 · 은화 82")
	# 경제 판이 없는 더 예전 저장은 5배로 옮긴 뒤 채운다.
	old.erase("economy")
	old["silver"] = 260
	GameState.from_dict(old)
	assert_eq(GameState.silver, 260 * Money.LEGACY_SILVER_SCALE)
	assert_eq(GameState.wallet.coins, [0, 1, 3, 0] as Array[int])
	# 깨진 지갑은 버리고 은화 합을 쓴다.
	old["economy"] = Money.ECONOMY_VERSION
	old["wallet"] = [1, 2]
	old["silver"] = 500
	GameState.from_dict(old)
	assert_eq(GameState.silver, 500)
	# 지갑 합과 은화 합이 다르면(손으로 고친 저장) 은화 합을 믿는다.
	old["wallet"] = [0, 0, 0, 0]
	old["silver"] = 700
	GameState.from_dict(old)
	assert_eq(GameState.wallet.coins, [0, 0, 7, 0] as Array[int])


## 가장 비싼 GOD 무기(시장가치 1조 2003억 8226만 7344원)를 공방에 팔아도 지갑의 은화 정수가 깨지지 않는다(int64).
func test_wallet_holds_god_weapon_sale() -> void:
	var it := WeaponDrops.named_item(&"genesis_dawn")
	var price := it.sell_value()
	assert_eq(price, 6_001_911_336, "시장가치(은화 12,003,822,673)의 절반")
	var w := _wallet(0, 0, 0, 25)
	w.receive(price)
	assert_eq(w.total(), price + 25, "합이 정확하다")
	assert_true(w.can_pay(price))
	assert_true(w.pay(price))
	assert_eq(w.total(), 25)
