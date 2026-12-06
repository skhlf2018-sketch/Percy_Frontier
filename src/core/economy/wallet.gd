class_name Wallet
extends RefCounted
## 지갑: 화폐 네 가지(다이화·플레탄화·금화·은화)를 따로 센다(사장님 결정: 금전점에서 위·아래로 바꾼다).
## 칸 순서는 Money.UNITS와 같다(큰 단위부터). 값은 은화로 센다(은화 100 = 금화 1, 금화 10 = 플레탄화 1,
## 플레탄화 10 = 다이화 1). 표: docs/design/아이템_등급_화폐_시장가치.md
##  - 돈을 받을 때: 몬스터가 떨어뜨린 은화는 은화로(add_coins), 가게·의뢰가 주는 돈은 큰 돈부터 섞어서(receive).
##  - 값을 치를 때(pay): 작은 돈부터 알아서 모아 내고, 더 냈으면 큰 돈부터 거슬러 받는다. 바꿀 필요가 없다.
##  - 금전점(exchange_up/exchange_down/tidy_up): 수수료 없이 한 단계 위·아래 화폐로 바꾼다. 합(은화)은 그대로다.
## 화면 없이 테스트한다(tests/unit/test_wallet.gd).

## 화폐별 개수, 큰 단위부터 [다이화, 플레탄화, 금화, 은화]
var coins: Array[int] = [0, 0, 0, 0]


## 은화로 센 모두의 값
func total() -> int:
	var sum := 0
	for i in Money.UNIT_COUNT:
		sum += coins[i] * Money.unit_size(i)
	return sum


func count(unit: int) -> int:
	return coins[unit] if unit >= 0 and unit < Money.UNIT_COUNT else 0


## 화폐를 그대로 받는다(몬스터가 떨어뜨린 은화 등).
func add_coins(unit: int, n: int) -> void:
	if n > 0 and unit >= 0 and unit < Money.UNIT_COUNT:
		coins[unit] += n


## 은화 amount만큼의 돈을 큰 돈부터 받는다(가게가 사 가는 값, 의뢰 보상, 거스름돈).
func receive(amount: int) -> void:
	if amount <= 0:
		return
	var parts := Money.split(amount)
	for i in Money.UNIT_COUNT:
		coins[i] += parts[i]


func can_pay(amount: int) -> bool:
	return amount >= 0 and total() >= amount


## 은화 amount만큼 치른다. 작은 돈부터 모아 내고(은화 → 금화 → …), 더 냈으면 큰 돈부터 거슬러 받는다.
## 모자라면 아무것도 바꾸지 않고 false.
func pay(amount: int) -> bool:
	if not can_pay(amount):
		return false
	var rest := amount
	for i in range(Money.UNIT_COUNT - 1, -1, -1):
		if rest <= 0:
			break
		var size := Money.unit_size(i)
		var use := mini(coins[i], (rest + size - 1) / size)
		coins[i] -= use
		rest -= use * size
	# 마지막에 낸 화폐 하나보다 적게 남는다: 그보다 작은 화폐로 거슬러 받는다.
	if rest < 0:
		receive(-rest)
	return true


## 금전점: 이 화폐를 한 단계 큰 화폐로 times번 바꿀 수 있는지(예: 은화 100개 → 금화 1개)
func can_exchange_up(unit: int, times: int = 1) -> bool:
	var ratio := Money.up_ratio(unit)
	return ratio > 0 and times > 0 and coins[unit] >= ratio * times


## 금전점: 이 화폐 (한 단계 위 비율)개를 한 단계 큰 화폐 1개로 times번 바꾼다.
func exchange_up(unit: int, times: int = 1) -> bool:
	if not can_exchange_up(unit, times):
		return false
	coins[unit] -= Money.up_ratio(unit) * times
	coins[unit - 1] += times
	return true


## 금전점: 이 화폐를 한 단계 작은 화폐로 바꿀 수 있는지(예: 금화 1개 → 은화 100개)
func can_exchange_down(unit: int, times: int = 1) -> bool:
	return unit >= 0 and unit < Money.UNIT_COUNT - 1 and times > 0 and coins[unit] >= times


## 금전점: 이 화폐 1개를 한 단계 작은 화폐 (비율)개로 times번 바꾼다.
func exchange_down(unit: int, times: int = 1) -> bool:
	if not can_exchange_down(unit, times):
		return false
	coins[unit] -= times
	coins[unit + 1] += Money.up_ratio(unit + 1) * times
	return true


## 금전점: 모두 큰 돈으로 정리한다(합은 그대로). 바뀐 것이 있으면 true.
func tidy_up() -> bool:
	var before := coins.duplicate()
	set_total(total())
	return coins != before


## 합이 amount가 되도록 큰 돈부터 채운다(예전 저장 옮기기, 시험용).
func set_total(amount: int) -> void:
	coins.assign(Money.split(maxi(amount, 0)))


## 저장: 큰 단위부터 [다이화, 플레탄화, 금화, 은화]
func to_array() -> Array[int]:
	return coins.duplicate()


## 저장 문서에서 되살린다. 형식이 틀리면 false(그대로 둔다).
func from_array(a: Variant) -> bool:
	if not (a is Array) or (a as Array).size() != Money.UNIT_COUNT:
		return false
	var out: Array[int] = []
	for v: Variant in a:
		if not (v is int or v is float):
			return false
		out.append(maxi(int(v), 0))
	coins = out
	return true
