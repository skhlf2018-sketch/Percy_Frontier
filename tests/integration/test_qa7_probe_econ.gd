extends TestCase
## (임시 점검, 커밋하지 않음) 등급·화폐·시장가치 일관성 덤프

func test_dump_econ() -> void:
	print("=== 정글 재료 ===")
	for id in JungleItems.ITEMS:
		var d: Dictionary = JungleItems.ITEMS[id]
		print("%s | %s | value=%d | sell=%d | %s | trophy=%s core=%s" % [id, d.name, ItemDB.value_of(id), ItemDB.sell_price_of(id),
			ItemDB.value_line(id), d.get("trophy", false), d.get("core", false)])
	print("=== 정글 몬스터 은화/위협 ===")
	for id in JungleItems.SILVER:
		var e := GameDB.enemy(id)
		print("%s | tier=%s lv=%d | silver=%s" % [id, e.tier_label() if e else "?", e.level if e else -1, JungleItems.SILVER[id]])
	print("=== 이름 있는 무기 ===")
	for id in WeaponDrops.NAMED:
		var it := WeaponDrops.named_item(id)
		print("%s | %s | %s | value=%d | %s | sell=%d | %s" % [id, it.display_name(), it.rarity_name(), it.market_value(),
			Money.won_text(it.market_value()), it.sell_value(), it.value_line()])
	for id in JungleDrops.NAMED:
		var it := WeaponDrops.named_item(id)
		print("J %s | %s | %s | value=%d | %s | sell=%d | has_named=%s" % [id, it.display_name() if it else "null", it.rarity_name() if it else "?",
			it.market_value() if it else -1, Money.won_text(it.market_value()) if it else "?", it.sell_value() if it else -1,
			WeaponDrops.NAMED.has(id)])
	print("=== 모든 아이템 시장가치/판매가 ===")
	var bad := 0
	for id in ItemDB.ITEMS:
		var d: Dictionary = ItemDB.ITEMS[id]
		if int(d.value) <= 0 and not bool(d.get("quest", false)):
			print("값 0인 비의뢰 아이템: ", id)
			bad += 1
	print("bad=", bad)
	assert_eq(bad, 0)


func test_income_per_kill() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var rows := []
	for id in ItemDB.SILVER:
		var e := GameDB.enemy(id)
		if e == null:
			continue
		var n := 3000
		var silver := 0.0
		var mats := 0.0
		var wpn := 0.0
		for i in n:
			silver += ItemDB.roll_silver(id, rng)
			for d in ItemDB.roll_drops(id, 1.0, rng):
				mats += ItemDB.sell_price_of(d[0]) * int(d[1])
			for w in WeaponDrops.roll(id, 1.0, false, rng):
				wpn += w.sell_value()
		rows.append([id, e.level, e.tier_label(), silver / n, mats / n, wpn / n, (silver + mats + wpn) / n])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	for r in rows:
		print("INCOME %-18s lv%2d %-4s silver=%7.1f mats=%7.1f weapons=%7.1f total=%7.1f" % r)
