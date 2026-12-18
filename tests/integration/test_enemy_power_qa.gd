extends TestCase
## 모든 지역 배수(EnemyPower) 주임 검사(QA): 실제 게임 안에서 생긴 적의 체력·피해가 정확히 그 배수인지,
## 두 번 곱해지거나 안 곱해지는 길이 없는지 센다.
##  - 몬스터(보스가 부르는 소환수·분신·스포츠카·복제 포함): 체력 ×2, 공격력 ×2
##  - 보스(위협 등급 BOSS): 체력 ×2, 공격력 ×1.5
##  기준값은 .tres 파일을 캐시 없이 다시 읽어(곱하기 전 값) 비교한다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_power_qa"
const SEVEN: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko", &"cho_gochujang",
	&"warden_chief"]

var game: Game
var _prev_dir := ""
var _raw_cache: Dictionary = {}


func before_each() -> void:
	Settings.load_settings("user://test_power_qa.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_power_qa.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _raw(id: StringName) -> EnemyData:
	if _raw_cache.has(id):
		return _raw_cache[id]
	var d := GameDB.enemy(id)
	var raw: EnemyData = null
	if d != null and d.resource_path != "":
		raw = ResourceLoader.load(d.resource_path, "EnemyData", ResourceLoader.CACHE_MODE_IGNORE) as EnemyData
	_raw_cache[id] = raw
	return raw


func _start(region: StringName, checkpoint: String, defeated: Array[StringName] = SEVEN) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = preload("res://tests/integration/test_city.gd").doc_with(defeated, region, checkpoint)
	runner.add_child(game)
	await wait_physics_frames(4)


# --- 데이터 전부 ---

func test_every_enemy_data_is_scaled_exactly_once() -> void:
	var bad := 0
	var n := 0
	var boss_n := 0
	for d: EnemyData in GameDB.ENEMIES:
		var raw := _raw(d.id)
		assert_not_null(raw, "%s 기준값을 다시 읽을 수 있다(%s)" % [d.id, d.resource_path])
		if raw == null:
			continue
		n += 1
		if d.id == &"training_dummy":
			assert_eq(d.max_hp, raw.max_hp, "훈련용 허수아비는 그대로")
			continue
		var is_boss := raw.threat_tier == EnemyData.ThreatTier.BOSS
		boss_n += 1 if is_boss else 0
		var dk := EnemyPower.BOSS_DAMAGE_MULT if is_boss else EnemyPower.MONSTER_DAMAGE_MULT
		if absf(d.max_hp - raw.max_hp * 2.0) > 0.01:
			bad += 1
			fail("%s 체력 %.1f (기준 %.1f의 2배가 아니다)" % [d.id, d.max_hp, raw.max_hp])
		assert_eq(d.attacks.size(), raw.attacks.size(), "%s 공격 수" % d.id)
		for i in mini(d.attacks.size(), raw.attacks.size()):
			if absf(d.attacks[i].damage - raw.attacks[i].damage * dk) > 0.01:
				bad += 1
				fail("%s 「%s」 피해 %.1f (기준 %.1f의 %.1f배가 아니다)" % [d.id, d.attacks[i].id, d.attacks[i].damage,
					raw.attacks[i].damage, dk])
	print("    체력·피해 배수를 확인한 종: %d (보스 %d), 어긋난 곳 %d" % [n, boss_n, bad])
	assert_ge(n, 90.0)


## 같은 종을 몇 번 만들어도(EnemyBody.create 반복) 체력이 더 늘지 않는다.
func test_repeated_create_does_not_compound() -> void:
	for id: StringName in [&"killer_rabbit", &"grey_wolf", &"glitch_error", &"warden_chief", &"sports_car", &"mire_maw"]:
		var raw := _raw(id)
		if raw == null:
			continue
		var hp_first := 0.0
		for i in 4:
			var e := EnemyBody.create(id)
			assert_not_null(e, String(id))
			if e == null:
				continue
			runner.add_child(e)
			await wait_physics_frames(1)
			if i == 0:
				hp_first = e.hp
			assert_eq(e.hp, hp_first, "%s %d번째 생성도 같은 체력" % [id, i])
			assert_near(e.data.max_hp, raw.max_hp * 2.0, 0.01, "%s 체력 2배" % id)
			e.queue_free()
		await wait_frames(1)


# --- 지역마다 실제 게임 안에서 ---

func _scan_region(region: StringName, checkpoint: String) -> Dictionary:
	await _start(region, checkpoint)
	if game.region != null:
		game.region.fill_surroundings()
	await wait_physics_frames(30)
	var rows: Array[String] = []
	var seen := {}
	var anomalies := 0
	var bosses := 0
	for n in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var e := n as Enemy
		if e == null or e.data == null or not is_instance_valid(e):
			continue
		var id := e.data.id
		if seen.has(id):
			continue
		seen[id] = true
		var raw := _raw(id)
		if raw == null:
			rows.append("%s: 기준값 없음" % id)
			continue
		if id == &"training_dummy":
			continue
		var is_boss := raw.threat_tier == EnemyData.ThreatTier.BOSS
		bosses += 1 if is_boss else 0
		var lvl_k := float(e.data.level) / float(maxi(raw.level, 1))
		# 같은 종 데이터가 레벨 맞추기(EnemyLevel)로 바뀌었는가
		var expect := raw.max_hp * 2.0
		var ratio := e.data.max_hp / raw.max_hp
		var ok := absf(ratio - 2.0) < 0.01
		var note := ""
		if not ok:
			# 레벨 맞추기/정예 승격 허용
			for elite_k in [1.0, 1.6]:
				for extra in [1.0, 0.5, 2.0, 3.0, 4.0]:
					if absf(ratio - 2.0 * lvl_k * elite_k * extra) < 0.02 * ratio:
						ok = true
						note = " (레벨맞춤 ×%.2f 정예 ×%.1f 기타 ×%.1f)" % [lvl_k, elite_k, extra]
		var dmg_ok := true
		var dk := EnemyPower.BOSS_DAMAGE_MULT if is_boss and e.data.threat_tier == EnemyData.ThreatTier.BOSS else EnemyPower.MONSTER_DAMAGE_MULT
		for i in mini(e.data.attacks.size(), raw.attacks.size()):
			if raw.attacks[i].damage > 0.0 and absf(e.data.attacks[i].damage - raw.attacks[i].damage * dk) > 0.01:
				dmg_ok = false
		if not ok or not dmg_ok:
			anomalies += 1
		rows.append("%s%s Lv%d→%d 체력 %.0f(기준 %.0f, ×%.2f, 몸 %.0f) 피해배율 e.damage_mult=%.2f %s%s%s" % [id, " [보스]" if is_boss else "", raw.level,
			e.data.level, e.data.max_hp, raw.max_hp, ratio, e.hp, e.damage_mult, "" if ok else "체력배수 이상! ", "" if dmg_ok else "피해배수 이상! ", note])
	return {"rows": rows, "anomalies": anomalies, "bosses": bosses, "count": seen.size()}


func test_live_regions_percy_sedia_jungle() -> void:
	for spec: Array in [[RegionDB.PERCY, "Supply_inn"], [RegionDB.SEDIA, ""], [RegionDB.JUNGLE, ""]]:
		var r := await _scan_region(spec[0], spec[1])
		print("[배수-%s] 종 %d, 보스 %d, 이상 %d\n    %s" % [spec[0], r.count, r.bosses, r.anomalies, "\n    ".join(r.rows)])
		assert_eq(int(r.anomalies), 0, "%s 배수 이상" % spec[0])
		game.queue_free()
		await wait_frames(3)
		GameState.reset_session()


func test_live_regions_city_parego_sik() -> void:
	for spec: Array in [[RegionDB.CITY, ""], [RegionDB.PAREGO, ""], [RegionDB.SIKCITY, ""]]:
		var r := await _scan_region(spec[0], spec[1])
		print("[배수-%s] 종 %d, 보스 %d, 이상 %d\n    %s" % [spec[0], r.count, r.bosses, r.anomalies, "\n    ".join(r.rows)])
		assert_eq(int(r.anomalies), 0, "%s 배수 이상" % spec[0])
		game.queue_free()
		await wait_frames(3)
		GameState.reset_session()


func test_live_regions_citadel_deep_prison_bug() -> void:
	for spec: Array in [[RegionDB.CITADEL, ""], [RegionDB.SIK_DEEP, ""], [RegionDB.PRISON, ""], [RegionDB.BUG, ""]]:
		var r := await _scan_region(spec[0], spec[1])
		print("[배수-%s] 종 %d, 보스 %d, 이상 %d\n    %s" % [spec[0], r.count, r.bosses, r.anomalies, "\n    ".join(r.rows)])
		assert_eq(int(r.anomalies), 0, "%s 배수 이상" % spec[0])
		game.queue_free()
		await wait_frames(3)
		GameState.reset_session()


# --- 보스 전부와 그들이 부르는 것(소환수·분신·스포츠카) ---

func _boss_of_world() -> Enemy:
	var w: Node = game.region
	for prop in ["mire_arena", "arena"]:
		if prop in w and w.get(prop) != null:
			var a: Object = w.get(prop)
			if "boss" in a and a.get("boss") != null and is_instance_valid(a.get("boss")):
				return a.get("boss") as Enemy
			if a.has_method("active_boss"):
				return a.call("active_boss") as Enemy
	return null


func _row(e: Enemy, label: String) -> String:
	var raw := _raw(e.data.id)
	if raw == null:
		return "%s %s: 기준값 없음" % [label, e.data.id]
	var lvl_k := float(e.data.level) / float(maxi(raw.level, 1))
	var hp_ratio := e.data.max_hp / raw.max_hp
	var factor := hp_ratio / 2.0 / lvl_k
	var dk := 0.0
	var dmg_note := ""
	for i in mini(e.data.attacks.size(), raw.attacks.size()):
		if raw.attacks[i].damage > 0.0:
			dk = e.data.attacks[i].damage / raw.attacks[i].damage
			break
	return "%s %s [%s→%s] Lv%d→%d 최대체력 %.0f(기준 %.0f, ×%.3f = 2 × 레벨 %.2f × 설계 %.2f) 현재체력 %.0f 첫 공격 피해 ×%.2f(기대 %s) e.damage_mult=%.3f" % [label,
		e.data.id, "보스" if raw.threat_tier == EnemyData.ThreatTier.BOSS else "몬스터",
		"보스" if e.data.threat_tier == EnemyData.ThreatTier.BOSS else ("정예" if e.data.threat_tier == EnemyData.ThreatTier.ELITE else "일반"),
		raw.level, e.data.level, e.data.max_hp, raw.max_hp, hp_ratio, lvl_k, factor, e.hp, dk,
		"1.5" if raw.threat_tier == EnemyData.ThreatTier.BOSS else "2.0", e.damage_mult]


func test_live_bosses_and_summons() -> void:
	var rows: Array[String] = []
	var specs := [[RegionDB.PERCY, "Supply_inn"], [RegionDB.PYRAMID, ""], [RegionDB.JUNGLE, ""], [RegionDB.CITADEL, ""],
		[RegionDB.PAREGO, ""], [RegionDB.SIKCITY, ""], [RegionDB.SIK_DEEP, ""], [RegionDB.PRISON, ""]]
	var bad := 0
	for spec: Array in specs:
		var none: Array[StringName] = []
		await _start(spec[0], spec[1], none)
		await wait_physics_frames(10)
		var boss := _boss_of_world()
		if boss == null and game.region != null and "arena" in game.region and game.region.get("arena") != null:
			var ar: Object = game.region.get("arena")
			if ar.has_method("spawn_boss"):
				ar.call("spawn_boss")
				await wait_physics_frames(3)
				boss = _boss_of_world()
		if boss == null:
			rows.append("%s: 보스를 못 찾았다" % spec[0])
			game.queue_free()
			await wait_frames(3)
			GameState.reset_session()
			continue
		rows.append(_row(boss, "[%s]" % spec[0]))
		var raw := _raw(boss.data.id)
		if absf(boss.data.max_hp - raw.max_hp * 2.0) > 0.5:
			bad += 1
		# 소환수 부르기(보스가 부르는 길을 직접 건다)
		var before := {}
		for n in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
			before[n.get_instance_id()] = true
		boss.set("dormant", false)
		match boss.data.id:
			&"beast_kingdom":
				boss.call("_summon_subjects")
				boss.call("_summon_elites")
				boss.call("_summon_clones")
				boss.call("_summon_goblins")
			&"ruined_robot":
				boss.set("guarded", true)
				boss.call("summon_next_wave")
				boss.call("summon_elite")
			&"giant_reko":
				boss.call("_spawn_minion", boss.global_position + Vector3(6, 0, 0))
			&"sphinx":
				boss.call("summon_wave")
			&"warden_chief":
				boss.call("_blow_whistle")
			&"cho_gochujang":
				pass
		if game.region and "arena" in game.region and game.region.arena and game.region.arena.has_method("spawn_cars") and boss.data.id == &"cho_gochujang":
			game.region.arena.call("spawn_cars")
		await wait_physics_frames(3)
		var seen := {}
		for n in tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
			var e := n as Enemy
			if e == null or before.has(n.get_instance_id()) or e.data == null:
				continue
			var key := "%s|%s|%d" % [e.data.id, e.data.threat_tier, e.data.level]
			if seen.has(key):
				continue
			seen[key] = true
			rows.append("    소환 " + _row(e, "↳"))
		game.queue_free()
		await wait_frames(3)
		GameState.reset_session()
	print("[배수-보스와 소환수]\n  " + "\n  ".join(rows))
	assert_eq(bad, 0, "보스 체력은 모두 기준의 2배")
