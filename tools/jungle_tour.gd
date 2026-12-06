extends RefCounted
## 3지역 베르데온 밀림 화면 확인(field_tour.gd --only=jungle, 몇 장만: --only=jungle:121_,130_).
## 스핑크스를 쓰러뜨린 캐릭터로 대피라미드 스핑크스의 방에서 시작해 정글 포탈을 보고, 밀림으로 건너가
## 관문·깊은 밀림·투숭이 바위·천둥 폭포·강 여울·거목의 뿌리·고사리 골짜기·안개 늪·덩굴 신전·짐승왕의 광장(보스와 소환)·
## 새 종 여덟과 보스·지도·밤을 찍는다.

const GAME := preload("res://src/main/game.tscn")


static func run(tour: Variant) -> void:
	tour.only = String(tour.only).substr(7) if String(tour.only).begins_with("jungle:") else ""
	GameState.reset_session()
	GameState.progress.character_name = "하람"
	for boss: StringName in [&"mire_maw", &"sphinx"]:
		GameState.record_boss(boss, "seen")
		GameState.record_boss(boss, "defeated")
	var doc := {"game": {"mode": "field", "region": String(RegionDB.PYRAMID), "state": GameState.to_dict(), "player": {},
		"checkpoint": "Supply_sphinx_door", "time": 12.0}}
	var game: Game = GAME.instantiate()
	game.load_doc = doc
	tour.add_child(game)
	tour.game = game
	await tour._frames(20)
	game.menus.close_all()
	var pl := game.player
	# 스핑크스의 방의 정글 포탈(스핑크스를 쓰러뜨린 캐릭터에게만 보인다)
	var portal := game.pyramid.jungle_portal
	if _want(tour, "120_"):
		game.hud.visible = true
		var t := portal.exit_transform()
		pl.global_position = t.origin - t.basis.z * 5.0 + Vector3.UP * 0.1
		pl.yaw = _yaw_to(pl, portal.global_position + Vector3.UP * 2.0)
		pl.pitch = deg_to_rad(6.0)
		pl.reset_physics_interpolation()
		await tour._frames(16)
		await tour._shot("120_jungle_portal_in_pyramid")
	game.change_region(RegionDB.JUNGLE)
	await tour._frames(30)
	var j := game.jungle
	pl = game.player
	game.hud.visible = true
	await _view(tour, "121_jungle_arrival", JungleLayout.GATE + Vector2(6, 10), JungleLayout.PATH[1], 9.5, 2.0)
	game.hud.visible = false
	await _view(tour, "122_deep_jungle_path", Vector2(-160, 196) + Vector2(-8, 8), Vector2(-108, 168), 11.0, 4.0)
	await _view(tour, "123_monkey_rocks", JungleLayout.MONKEY_ROCKS + Vector2(28, 62), JungleLayout.MONKEY_ROCKS, 13.0, 6.0, 1.5)
	var pool := JungleLayout.falls_pool()
	var lip := JungleLayout.falls_lip()
	await _view(tour, "124_thunder_falls", pool + JungleLayout.FALLS_DIR.normalized() * 30.0 + Vector2(6, 10), lip, 10.5, 12.0, 0.5)
	await _view(tour, "125_river_ford", JungleLayout.FORD + Vector2(-20, 22), JungleLayout.FORD + Vector2(10, -10), 15.0, -4.0, 1.0)
	await _view(tour, "126_great_roots", JungleLayout.GREAT_TREE + Vector2(26, 30), JungleLayout.GREAT_TREE, 12.0, 18.0, 0.5)
	await _view(tour, "127_fern_valley", JungleLayout.FERN_VALLEY + Vector2(-30, -20), JungleLayout.FERN_VALLEY, 16.0, 0.0, 0.5)
	await _view(tour, "128_mist_swamp_dusk", JungleLayout.SWAMP + Vector2(-100, -50), JungleLayout.SWAMP, 18.6, 1.0, 0.5)
	await _view(tour, "129_vine_temple", JungleLayout.RUINS + Vector2(-20, 46), JungleLayout.RUINS, 14.5, 9.0, 0.5)
	# 짐승왕의 광장: 잠든 「동물의 왕-국」, 깨어나 「왕국의 부름」으로 밀림의 생물을 모두 부른 모습
	var arena := j.arena
	await _view(tour, "130_beast_plaza", JungleLayout.PLAZA_REST + Vector2(0, 4), JungleLayout.PLAZA, 15.0, 5.0, 0.5)
	if _want(tour, "131_") and arena.is_boss_alive():
		game.hud.visible = true
		pl.global_position = arena.center + Vector3(0, 0.5, 14.0)
		pl.reset_physics_interpolation()
		for i in 300:
			await tour.get_tree().physics_frame
			pl.stats.hp = pl.stats.max_hp
			if arena.boss.minions_alive() > 0:
				break
		for i in 50:
			await tour.get_tree().physics_frame
			pl.stats.hp = pl.stats.max_hp
		pl.global_position = arena.center + Vector3(2.0, 0.5, 21.0)
		pl.yaw = _yaw_to(pl, arena.boss.global_position)
		pl.pitch = deg_to_rad(8.0)
		pl.reset_physics_interpolation()
		await tour._frames(8)
		await tour._shot("131_beast_kingdom_summons")
		arena.reset_fight()
		game.hud.visible = false
		await tour._frames(4)
	# 새 종 여덟과 보스를 관문 빈터에 세워 찍는다(낮).
	if _want(tour, "132_") or _want(tour, "133_"):
		await _lineup(tour, game)
	# 밤의 밀림
	await _view(tour, "134_jungle_night", JungleLayout.GATE + Vector2(-10, 14), JungleLayout.GATE + Vector2(8, -8), 22.5, 2.0, 0.5)
	# 지도
	if _want(tour, "135_"):
		for i in 40:
			var t := float(i) / 39.0
			var idx := t * (JungleLayout.PATH.size() - 1)
			var a: Vector2 = JungleLayout.PATH[int(floor(idx))]
			var b: Vector2 = JungleLayout.PATH[mini(int(floor(idx)) + 1, JungleLayout.PATH.size() - 1)]
			GameState.reveal_map(a.lerp(b, idx - floor(idx)), JungleWorld.MAP_REVEAL_RADIUS)
		for area: StringName in JungleLayout.AREAS:
			if not GameState.discovered_areas.has(area):
				GameState.discovered_areas.append(area)
		game.menus.open_status(StatusWindow.TAB_MAP)
		await tour._menu_shot("135_jungle_map")
		game.menus.close_all()


static func _want(tour: Variant, prefix: String) -> bool:
	return String(tour.only) == "" or tour._matches(prefix)


static func _yaw_to(pl: Player, at: Vector3) -> float:
	var dir := at - pl.global_position
	return atan2(-dir.x, -dir.z)


## 밀림에서 p(x, z)에 서서 target(x, z)을 바라본다.
static func _view(tour: Variant, shot_name: String, p: Vector2, target: Vector2, hour: float, pitch_deg: float = 0.0,
		lift: float = 0.0) -> void:
	if not _want(tour, shot_name.substr(0, 4)):
		return
	var game: Game = tour.game
	var j := game.jungle
	j.day_night.advance_to(hour)
	var pl := game.player
	pl.global_position = j.terrain.point_at(p) + Vector3.UP * (0.05 + lift)
	pl.velocity = Vector3.ZERO
	var dir := Vector3(target.x, 0, target.y) - Vector3(p.x, 0, p.y)
	pl.yaw = atan2(-dir.x, -dir.z)
	pl.pitch = deg_to_rad(pitch_deg)
	pl.reset_physics_interpolation()
	j.track_player(pl)
	j.fill_surroundings()
	await tour._frames(14)
	await tour._shot(shot_name)


static func _lineup(tour: Variant, game: Game) -> void:
	var j := game.jungle
	var pl := game.player
	var base := JungleLayout.GATE + Vector2(6, -16)
	j.day_night.advance_to(11.0)
	var ids: Array[StringName] = [&"jungle_monkey", &"dart_frog", &"vine_snake", &"shadow_jaguar", &"great_beak", &"gulp_trap",
		&"rhino_beetle", &"moss_tortoise"]
	var gaps: Array[float] = [0.0, 2.6, 5.2, 8.6, 12.0, 15.0, 18.6, 23.4]
	var made: Array[Enemy] = []
	for i in ids.size():
		var at := base + Vector2(-12.0 + gaps[i], 0)
		var e := EnemyBody.create(ids[i])
		j.add_child(e)
		e.global_position = j.terrain.point_at(at) + Vector3.UP * (1.8 if ids[i] == &"great_beak" else 0.05)
		e.rotation.y = 0.0
		e.reset_physics_interpolation()
		e.process_mode = Node.PROCESS_MODE_DISABLED
		made.append(e)
	await tour._frames(4)
	for e in made:
		e.process_mode = Node.PROCESS_MODE_INHERIT
		e.set_physics_process(false)
		if e is VineSnake:
			(e as VineSnake).disguised = false
		if e is GulpTrap:
			(e as GulpTrap).disguised = false
	pl.global_position = j.terrain.point_at(base + Vector2(0, -13)) + Vector3.UP * 0.1
	pl.yaw = _yaw_to(pl, j.terrain.point_at(base))
	pl.pitch = deg_to_rad(-6.0)
	pl.reset_physics_interpolation()
	j.track_player(pl)
	await tour._frames(12)
	# 둘러보기를 길게 돈 뒤에는 멈춰 세운 개체의 몸 메시가 가끔 그려지지 않는다(lavapipe, 원인 미확인).
	# 몸 메시를 한 번 숨겼다 보이면 다시 그려진다.
	for e in made:
		e.rig().body.visible = false
	await tour._frames(1)
	for e in made:
		e.rig().body.visible = true
	await tour._frames(4)
	await tour._shot("132_jungle_species_lineup")
	# 가까이서 둘씩
	for k in 4:
		var mid := base + Vector2(-12.0 + (gaps[k * 2] + gaps[k * 2 + 1]) * 0.5, 0)
		pl.global_position = j.terrain.point_at(mid + Vector2(0, -4.8 - k * 0.6)) + Vector3.UP * 0.1
		pl.yaw = _yaw_to(pl, j.terrain.point_at(mid))
		pl.pitch = deg_to_rad(-12.0)
		pl.reset_physics_interpolation()
		await tour._frames(8)
		await tour._shot("133_jungle_species_close_%d" % k)
	for e in made:
		e.queue_free()
	# 보스(잠든 모습을 정면에서)
	var arena := j.arena
	if arena.is_boss_alive():
		var b := arena.boss.global_position
		pl.global_position = b + Vector3(-3.0, 0.4, 11.0)
		pl.yaw = _yaw_to(pl, b + Vector3.UP * 2.0)
		pl.pitch = deg_to_rad(6.0)
		pl.reset_physics_interpolation()
		j.day_night.advance_to(13.0)
		j.track_player(pl)
		j.fill_surroundings()
		await tour._frames(14)
		await tour._shot("133_jungle_species_close_boss")
