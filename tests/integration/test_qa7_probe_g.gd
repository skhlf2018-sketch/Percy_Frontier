extends TestCase
## (임시 점검, 커밋하지 않음) 지역을 여러 번 오갈 때 시간·메모리·에러, 의뢰 표식

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_qa7g"

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_qa7g.cfg")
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_qa7g.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _doc(region: StringName, checkpoint: String, new_char: bool = false) -> Dictionary:
	GameState.reset_session()
	GameState.progress.character_name = "초록"
	if not new_char:
		for b in [&"mire_maw", &"sphinx"]:
			GameState.record_boss(b, "seen")
			GameState.record_boss(b, "defeated")
	else:
		# 새 캐릭터(보스 기록 없음)가 저장 문서만 고쳐서 정글에 있다고 본다.
		pass
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": String(region), "state": GameState.to_dict(),
		"player": {}, "checkpoint": checkpoint, "time": 10.0}}
	GameState.reset_session()
	return doc


func _start(doc: Dictionary) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(6)


func _rss_mb() -> float:
	var out: Array = []
	OS.execute("cat", ["/proc/%d/status" % OS.get_process_id()], out)
	for line in String(out[0]).split("\n"):
		if line.begins_with("VmRSS:") or line.begins_with("VmHWM:"):
			return float(line.split(" ", false)[1]) / 1024.0
	return -1.0


func _snap(label: String) -> void:
	print("QA MEM %-24s rss=%.0fMB nodes=%d objects=%d orphans=%d static=%.0fMB tex=%.0fMB" % [label, _rss_mb(),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), OS.get_static_memory_usage() / 1048576.0,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])


func test_region_cycling() -> void:
	await _start(_doc(RegionDB.PYRAMID, "Supply_sphinx_door"))
	await wait_physics_frames(10)
	_snap("start pyramid")
	var seq: Array[StringName] = [RegionDB.JUNGLE, RegionDB.PYRAMID, RegionDB.JUNGLE, RegionDB.SEDIA, RegionDB.JUNGLE, RegionDB.PYRAMID,
		RegionDB.JUNGLE, RegionDB.PYRAMID, RegionDB.JUNGLE, RegionDB.PYRAMID, RegionDB.JUNGLE, RegionDB.SEDIA, RegionDB.JUNGLE]
	var i := 0
	for r in seq:
		var t0 := Time.get_ticks_msec()
		game.change_region(r)
		await wait_physics_frames(3)
		var t1 := Time.get_ticks_msec()
		await wait_seconds(3.0)
		print("QA TIME change_region(%s): %d ms (+3s settle)" % [r, t1 - t0])
		i += 1
		_snap("after %d -> %s" % [i, r])
	assert_true(true)


func test_new_character_quest_marker_in_other_regions() -> void:
	# 새 캐릭터: 보스를 깨지 않은 채 저장 문서만 정글·세디아에 있다.
	for region in [RegionDB.JUNGLE, RegionDB.SEDIA]:
		GameState.reset_session()
		await _start(_doc(region, "", true))
		await wait_physics_frames(20)
		var q := GameState.quests
		print("QA quest: region=%s tracked=%s active=%s" % [region, q.tracked, q.is_active(q.tracked) if q.tracked != &"" else false])
		var markers: Array = game.hud._compass.markers
		for m: Dictionary in markers:
			print("QA   marker kind=%s text=%s bearing=%.0f" % [m.kind, m.get("text", ""), float(m.bearing)])
		print("QA   tracker visible=%s dist='%s'" % [game.hud._tracker.visible, game.hud._tracker_dist.text])
		game.queue_free()
		await wait_frames(3)
		GameState.reset_session()


func test_legacy_060_save_loads_then_travels_to_jungle() -> void:
	GameState.reset_session()
	GameState.progress.character_name = "옛날"
	for b in [&"mire_maw", &"sphinx"]:
		GameState.record_boss(b, "seen")
		GameState.record_boss(b, "defeated")
	var state := GameState.to_dict()
	# 0.6.0 저장 흉내: 경제 판 없음, 은화는 옛 값, 무기는 6단계 희귀도 "rarity"
	state.erase("economy")
	state["silver"] = 1234
	state["bag"] = [{"base": "twin_moon", "rarity": 5, "perks": ["counter_edge"], "upgrade": 1, "name": "모래왕의 발톱"},
		{"base": "bolt_rifle", "rarity": 3, "perks": ["steady"], "upgrade": 0, "name": ""},
		{"base": "hand_axe", "rarity": 0, "perks": [], "upgrade": 3, "name": ""}]
	state["warehouse"] = [{"base": "maw_fang", "rarity": 5, "perks": ["butcher"], "upgrade": 0, "name": "늪턱 이빨"}]
	state["equipped"] = {"0": {"base": "rifle_bfa3", "rarity": 4, "perks": ["keen"], "upgrade": 2, "name": ""}, "2": {"base": "twin_moon", "rarity": 1, "perks": [], "upgrade": 0, "name": ""}}
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": String(RegionDB.PYRAMID), "state": JSON.parse_string(JSON.stringify(state)),
		"player": {}, "checkpoint": "Supply_sphinx_door", "time": 10.0}}
	GameState.reset_session()
	await _start(doc)
	await wait_physics_frames(10)
	print("QA legacy: silver=%d (기대 %d) bag=%s warehouse=%s equipped0=%s" % [GameState.silver, 1234 * 5,
		GameState.bag.map(func(it: WeaponItem) -> String: return "%s[%s]+%d" % [it.display_name(), it.rarity_name(), it.upgrade]),
		GameState.warehouse.map(func(it: WeaponItem) -> String: return "%s[%s]" % [it.display_name(), it.rarity_name()]),
		GameState.equipped_item(WeaponItem.Slot.PRIMARY).rarity_name()])
	assert_eq(GameState.silver, 1234 * 5)
	assert_eq(GameState.bag[0].rarity, ItemRarity.Tier.UNIQUE)
	assert_eq(GameState.bag[1].rarity, ItemRarity.Tier.EPIC)
	assert_eq(GameState.warehouse[0].rarity, ItemRarity.Tier.UNIQUE)
	assert_eq(GameState.equipped_item(WeaponItem.Slot.PRIMARY).rarity, ItemRarity.Tier.LEGENDARY)
	# 정글로 가서 포탈로 돌아오고 다시 저장·불러오기: 두 번 옮기지 않는다
	game.change_region(RegionDB.JUNGLE)
	await wait_seconds(2.0)
	GameState.add_silver(500)
	var silver := GameState.silver
	assert_true(game.save_to("1"))
	var doc2 := SaveSystem.read("1")
	game.queue_free()
	await wait_frames(2)
	GameState.reset_session()
	await _start(doc2)
	await wait_physics_frames(10)
	print("QA legacy after jungle save/load: silver=%d (기대 %d) region=%s" % [GameState.silver, silver, GameState.current_region])
	assert_eq(GameState.silver, silver, "두 번 옮기지 않는다")
	assert_eq(GameState.current_region, RegionDB.JUNGLE)
	assert_eq(GameState.bag[0].rarity, ItemRarity.Tier.UNIQUE)


func test_cold_jungle_first_generation() -> void:
	# 월드 캐시를 치우고(밖에서) 처음 만들 때의 시간과 메모리
	await _start(_doc(RegionDB.PYRAMID, "Supply_sphinx_door"))
	await wait_physics_frames(10)
	_snap("cold: pyramid")
	var t0 := Time.get_ticks_msec()
	game.change_region(RegionDB.JUNGLE)
	await wait_physics_frames(2)
	print("QA COLD jungle first change_region: %d ms" % (Time.get_ticks_msec() - t0))
	await wait_seconds(4.0)
	_snap("cold: jungle")
	var t1 := Time.get_ticks_msec()
	game.change_region(RegionDB.SEDIA)
	await wait_physics_frames(2)
	print("QA COLD sedia first change_region: %d ms" % (Time.get_ticks_msec() - t1))
	await wait_seconds(3.0)
	_snap("cold: sedia")
