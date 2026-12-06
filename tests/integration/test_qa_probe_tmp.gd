extends TestCase
## (주임 임시 탐침 — 끝나면 지운다)

const GAME := preload("res://src/main/game.tscn")
var game: Game


func before_each() -> void:
	Settings.load_settings("user://test_qa_probe.cfg")
	GameState.reset_session()


func after_each() -> void:
	if is_instance_valid(game):
		game.queue_free()
	game = null
	runner.get_tree().paused = false
	await wait_frames(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_qa_probe.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _doc(region: StringName, checkpoint: String, bosses: Array) -> Dictionary:
	GameState.reset_session()
	GameState.progress.character_name = "초록"
	for b in bosses:
		GameState.record_boss(b, "seen")
		GameState.record_boss(b, "defeated")
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": String(region),
		"state": GameState.to_dict(), "player": {}, "checkpoint": checkpoint, "time": 10.0}}
	GameState.reset_session()
	return doc


func _start_jungle() -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = _doc(RegionDB.JUNGLE, "Supply_jungle_gate", [&"mire_maw", &"sphinx"])
	runner.add_child(game)
	await wait_physics_frames(6)


func _hold(frames: int) -> void:
	for i in frames:
		await wait_physics_frames(1)
		game.player.stats.hp = game.player.stats.max_hp


func test_probe_summoned_states_and_far_minion() -> void:
	await _start_jungle()
	var arena := game.jungle.arena
	var p := game.player
	p.global_position = arena.center + Vector3(0, 0.5, 12.0)
	p.reset_physics_interpolation()
	for i in 300:
		await wait_physics_frames(1)
		p.stats.hp = p.stats.max_hp
		if arena.boss.minions_alive() > 0:
			break
	await _hold(60)
	var boss := arena.boss
	for m in boss.minions:
		var dis := ""
		if "disguised" in m:
			dis = " disguised=%s" % str(m.disguised)
		if "faded" in m:
			dis += " faded=%s" % str(m.faded)
		var d := Vector2(m.global_position.x - arena.center.x, m.global_position.z - arena.center.z).length()
		print("[PROBE] %s state=%d hidden_hud=%s label='%s' dist_center=%.1f y=%.1f%s" % [m.data.id, m.state, str(m.hidden_from_hud()), m.display_label(), d, m.global_position.y, dis])
	# 한 마리만 남기고 쓰러뜨린 뒤, 그 한 마리를 광장에서 멀리 옮긴다.
	var keep: Enemy = null
	for m in boss.minions.duplicate():
		if m.data.id == &"moss_tortoise":
			keep = m
	for m in boss.minions.duplicate():
		if m != keep and is_instance_valid(m) and m.is_alive():
			m._apply_damage(m.hp * 100.0 + 100.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, p), Hurtbox.Zone.NORMAL)
	await _hold(10)
	print("[PROBE] left=%d guarded=%s" % [boss.minions_alive(), str(boss.guarded)])
	keep.global_position = arena.center + Vector3(60, 3.0, 0)
	keep.velocity = Vector3.ZERO
	print("[PROBE] far minion placed at dist %.1f" % Vector2(keep.global_position.x - arena.center.x, keep.global_position.z - arena.center.z).length())
	for sec in 6:
		await _hold(300)
		var dd := Vector2(keep.global_position.x - arena.center.x, keep.global_position.z - arena.center.z).length()
		print("[PROBE] t=%ds far minion dist=%.1f state=%d target=%s guarded=%s fighting=%s" % [(sec + 1) * 5, dd, keep.state, str(keep.target != null), str(boss.guarded), str(arena.fighting)])
	assert_true(true)


func test_probe_ruins_goblins() -> void:
	await _start_jungle()
	var j := game.jungle
	var p := game.player
	var enc := j.encounters_node
	var gs: Array[EncounterGroup] = []
	for g in enc.groups:
		for m: Array in g.mix:
			if StringName(m[0]) == &"jungle_goblin":
				gs.append(g)
	print("[PROBE] goblin groups: %d" % gs.size())
	for g in gs:
		var d := Vector2(g.global_position.x, g.global_position.z).distance_to(JungleLayout.RUINS)
		print("[PROBE]   at (%.0f, %.0f) dist to ruins %.1f mix=%s" % [g.global_position.x, g.global_position.z, d, str(g.mix)])
	if gs.is_empty():
		return
	var g := gs[0]
	p.global_position = g.global_position + Vector3(20, 3, 0)
	p.reset_physics_interpolation()
	enc.fill_now()
	await _hold(40)
	print("[PROBE] spawned=%s members=%d" % [str(g.spawned), g.members.size()])
	for m in g.members:
		print("[PROBE]   %s lv=%d hp=%.0f summoned=%s label='%s' xp=%d" % [m.data.id, m.data.level, m.hp, str(m.summoned), m.display_label(), m.data.xp_reward])
	var before := runner.get_tree().get_nodes_in_group(&"pickups").size()
	for m in g.members.duplicate():
		if is_instance_valid(m):
			m._apply_damage(m.hp * 100.0 + 100.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, p), Hurtbox.Zone.NORMAL)
	await _hold(90)
	var after := runner.get_tree().get_nodes_in_group(&"pickups")
	print("[PROBE] pickups before=%d after=%d" % [before, after.size()])
	for n in after:
		print("[PROBE]   pickup %s %s" % [n.name, str(n.get("item_id")) if "item_id" in n else ""])
	assert_true(true)


func _dump_menu(label: String) -> void:
	var m := game.menus.choice_menu
	print("[MENU] ===== %s =====  제목: %s" % [label, m._title_label.text if "_title_label" in m else ""])
	print("[MENU] 부제: %s" % m._subtitle.text)
	for c in m._list.get_children():
		if c is Button:
			print("[MENU]   [%s] %s" % ["x" if c.disabled else "o", c.text])
		elif c is Label:
			print("[MENU]  ## %s" % c.text)


func _press(part: String) -> bool:
	for c in game.menus.choice_menu._list.get_children():
		if c is Button and not c.disabled and c.text.contains(part):
			c.pressed.emit()
			return true
	return false


func test_probe_dump_forge_and_changer_menus() -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	runner.add_child(game)
	await wait_physics_frames(6)
	GameState.add_item(&"rabbit_fur", 12)
	GameState.add_item(&"wolf_fang", 2)
	GameState.add_item(&"stone_scale", 3)
	GameState.add_silver(1250)
	var smith: TownNpc = game.field.npcs[&"smith"]
	game.services.talk(smith)
	_dump_menu("대장장이 대화")
	_press("무기를 만든다")
	_dump_menu("대장간(처음)")
	var first := ""
	for c in game.menus.choice_menu._list.get_children():
		if c is Button and not c.disabled and c.text.contains("·") and not c.text.contains("다른 무기"):
			first = c.text
			break
	# 무기를 고르는 화면이면 첫 무기를 고른다
	if game.services.forge_base == &"":
		for c in game.menus.choice_menu._list.get_children():
			if c is Button and not c.disabled:
				c.pressed.emit()
				break
	_dump_menu("대장간(무기 고른 뒤)")
	for i in 3:
		_press("넣기:  " + ItemDB.name_of(&"rabbit_fur"))
	_dump_menu("재료 3개 넣은 뒤")
	_press("넣기:  " + ItemDB.name_of(&"wolf_fang"))
	_press("넣기:  " + ItemDB.name_of(&"wolf_fang"))
	for i in 9:
		_press("넣기:  " + ItemDB.name_of(&"rabbit_fur"))
	_dump_menu("재료 많이 넣은 뒤")
	_press("만들기!")
	_dump_menu("완성 화면")
	game.menus.close_all()
	var changer: TownNpc = game.field.npcs[&"changer"]
	game.services.talk(changer)
	_dump_menu("금전점 대화")
	_press("돈을 바꾼다")
	_dump_menu("금전점 바꾸기")
	assert_true(true)
