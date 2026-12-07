extends RefCounted
## 5지역 파레고 화면 확인(field_tour.gd --only=parego, 몇 장만: --only=parego:171_,175_).
## 「파멸된 로봇」을 쓰러뜨린 캐릭터로 기계성 왕좌의 방에서 시작해 파레고 포탈을 보고, 파레고로 건너가
## 블록 마을(낮·밤)·꽃 블록 들판과 무지개 다리·브릭 숲·블록 바위 언덕·파란 판 호수·무지개 탑 언덕·장난감 공사장·블록 성을 찍는다.
## 블록 몬스터 여덟 종과 보스 「거대 렉오」(앉아 잠든 모습, 블록이 떨어지는 모습, 핵 블록이 드러난 모습)와 블록성 성문도 찍는다.

const GAME := preload("res://src/main/game.tscn")


static func run(tour: Variant) -> void:
	tour.only = String(tour.only).substr(7) if String(tour.only).begins_with("parego:") else ""
	GameState.reset_session()
	GameState.progress.character_name = "하람"
	for boss: StringName in [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot"]:
		GameState.record_boss(boss, "seen")
		GameState.record_boss(boss, "defeated")
	var doc := {"game": {"mode": "field", "region": String(RegionDB.CITADEL), "state": GameState.to_dict(), "player": {},
		"checkpoint": "Supply_throne_ante", "time": 12.0}}
	var game: Game = GAME.instantiate()
	game.load_doc = doc
	tour.add_child(game)
	tour.game = game
	await tour._frames(20)
	game.menus.close_all()
	var pl := game.player
	if _want(tour, "170_"):
		var portal := game.citadel.parego_portal
		game.hud.visible = true
		var t := portal.exit_transform()
		pl.global_position = t.origin - t.basis.z * 3.0 + Vector3.UP * 0.1
		pl.yaw = _yaw_to(pl, portal.global_position + Vector3.UP * 2.0)
		pl.pitch = deg_to_rad(8.0)
		pl.reset_physics_interpolation()
		await tour._frames(16)
		await tour._shot("170_parego_portal_in_citadel")
	game.change_region(RegionDB.PAREGO)
	await tour._frames(30)
	pl = game.player
	game.hud.visible = true
	await _view(tour, "171_brick_village_arrival", ParegoLayout.VILLAGE + Vector2(0, 21), ParegoLayout.VILLAGE + Vector2(0, -10), 10.5, 4.0)
	game.hud.visible = false
	await _view(tour, "172_brick_village_house", ParegoLayout.VILLAGE + Vector2(-14, -6), ParegoLayout.VILLAGE + Vector2(-28.8, -22.4), 15.0, 6.0)
	await _view(tour, "173_brick_village_night", ParegoLayout.VILLAGE + Vector2(8, 16), ParegoLayout.VILLAGE + Vector2(-4, -12), 21.5, 6.0)
	await _view(tour, "174_rainbow_arch_meadow", ParegoLayout.ARCH + Vector2(4, 30), ParegoLayout.ARCH, 11.0, 6.0)
	await _view(tour, "175_flower_meadow", ParegoLayout.MEADOW + Vector2(-40, 30), ParegoLayout.MEADOW + Vector2(10, -10), 16.5, -4.0)
	await _view(tour, "176_brick_forest", Vector2(-188, -50), Vector2(-260, -80), 13.0, 4.0)
	await _view(tour, "177_block_hills", Vector2(150, 8), Vector2(260, -20), 15.0, 8.0)
	await _view(tour, "178_plate_lake", ParegoLayout.LAKE + Vector2(-80, -30), ParegoLayout.LAKE, 9.5, -4.0)
	await _view(tour, "179_rainbow_towers", Vector2(196, -222), Vector2(250, -320), 12.0, 10.0)
	await _view(tour, "180_toy_yard", Vector2(-28, -40), Vector2(10, -110), 14.0, 8.0)
	await _view(tour, "181_castle", ParegoLayout.CASTLE_FRONT + Vector2(-1.5, 36), ParegoLayout.CASTLE.get_center(), 16.0, 6.0)
	await _view(tour, "187_castle_gate", ParegoLayout.CASTLE_GATE + Vector2(5, 24), ParegoLayout.CASTLE_GATE, 10.0, 8.0)
	if _want(tour, "182_") or _want(tour, "183_"):
		await _lineup(tour, game)
	# 지도
	if _want(tour, "184_"):
		for x in range(-400, 401, 40):
			for z in range(-400, 401, 40):
				GameState.reveal_map(Vector2(x, z), 30.0)
		for area: StringName in ParegoLayout.AREAS:
			if not GameState.discovered_areas.has(area):
				GameState.discovered_areas.append(area)
		game.menus.open_status(StatusWindow.TAB_MAP)
		await tour._menu_shot("184_parego_map")
		game.menus.close_all()
	if _want(tour, "185_") or _want(tour, "186_") or _want(tour, "188_"):
		await _boss(tour, game)


static func _want(tour: Variant, prefix: String) -> bool:
	return String(tour.only) == "" or tour._matches(prefix)


static func _yaw_to(pl: Player, at: Vector3) -> float:
	var dir := at - pl.global_position
	return atan2(-dir.x, -dir.z)


## 파레고에서 p(x, z)에 서서 target(x, z)을 바라본다.
static func _view(tour: Variant, shot_name: String, p: Vector2, target: Vector2, hour: float, pitch_deg: float = 0.0,
		lift: float = 0.0) -> void:
	if not _want(tour, shot_name.substr(0, 4)):
		return
	var game: Game = tour.game
	var pg := game.parego
	pg.day_night.advance_to(hour)
	var pl := game.player
	pl.global_position = pg.terrain.point_at(p) + Vector3.UP * (0.05 + lift)
	pl.velocity = Vector3.ZERO
	var dir := Vector3(target.x, 0, target.y) - Vector3(p.x, 0, p.y)
	pl.yaw = atan2(-dir.x, -dir.z)
	pl.pitch = deg_to_rad(pitch_deg)
	pl.reset_physics_interpolation()
	pg.track_player(pl)
	pg._update_night()
	pg.fill_surroundings()
	await tour._frames(14)
	await tour._shot(shot_name)


static func _lineup(tour: Variant, game: Game) -> void:
	var pg := game.parego
	var pl := game.player
	# 마을 북쪽의 평평한 길 위(장식이 없는 곳)
	var base := Vector2(-150, 200)
	pg.day_night.advance_to(11.0)
	pg._update_night()
	for n in tour.get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var en := n as Enemy
		if en and Vector2(en.global_position.x, en.global_position.z).distance_to(base) < 45.0:
			en.queue_free()
	var ids: Array[StringName] = [&"brick_bit", &"brick_hound", &"brick_soldier", &"brick_thrower", &"brick_bird", &"brick_tower",
		&"brick_titan", &"rainbow_dragon"]
	var gaps: Array[float] = [0.0, 2.6, 5.6, 8.4, 11.2, 14.4, 18.2, 24.5]
	var made: Array[Enemy] = []
	for i in ids.size():
		var at := base + Vector2(-13.0 + gaps[i], 0)
		var e := EnemyBody.create(ids[i])
		pg.add_child(e)
		e.global_position = pg.terrain.point_at(at) + Vector3.UP * (1.6 if ids[i] == &"brick_bird" else 0.05)
		e.rotation.y = 0.0
		e.reset_physics_interpolation()
		e.process_mode = Node.PROCESS_MODE_DISABLED
		made.append(e)
	await tour._frames(4)
	for e in made:
		e.process_mode = Node.PROCESS_MODE_INHERIT
		e.set_physics_process(false)
		if e is BrickTower:
			(e as BrickTower).dormant = false
	pl.global_position = pg.terrain.point_at(base + Vector2(0, -15)) + Vector3.UP * 0.1
	pl.yaw = _yaw_to(pl, pg.terrain.point_at(base) + Vector3.UP * 1.5)
	pl.pitch = deg_to_rad(2.0)
	pl.reset_physics_interpolation()
	pg.track_player(pl)
	await tour._frames(16)
	await tour._shot("182_parego_monsters_lineup")
	for k in 4:
		var a := gaps[mini(k * 2, gaps.size() - 1)]
		var b := gaps[mini(k * 2 + 1, gaps.size() - 1)]
		var mid := base + Vector2(-13.0 + (a + b) * 0.5, 0)
		pl.global_position = pg.terrain.point_at(mid + Vector2(0, -5.5 - k * 1.4)) + Vector3.UP * 0.1
		pl.yaw = _yaw_to(pl, pg.terrain.point_at(mid) + Vector3.UP * (0.8 + k * 0.4))
		pl.pitch = deg_to_rad(-4.0)
		pl.reset_physics_interpolation()
		await tour._frames(8)
		await tour._shot("183_parego_monsters_close_%d" % k)
	for e in made:
		e.queue_free()


## 보스: 블록 성의 왕좌 홀에서 「거대 렉오」를 바라본다(싸우기 전, 싸우는 중 블록이 떨어져 줄어든 모습).
static func _boss(tour: Variant, game: Game) -> void:
	var pg := game.parego
	var pl := game.player
	var arena: Variant = pg.get("arena")
	if arena == null:
		return
	pg.day_night.advance_to(13.0)
	var c: Vector3 = arena.center
	var boss: Node3D = arena.boss
	if boss == null:
		return
	if _want(tour, "185_"):
		# 싸우기 전: 왕좌에 앉아 잠든 모습(찍는 동안 전장이 깨우지 않게 잠시 멈춘다)
		arena.set_process(false)
		pl.global_position = c + Vector3(-4.0, 0.2, 2.0)
		pl.yaw = _yaw_to(pl, boss.global_position + Vector3.UP * 3.5)
		pl.pitch = deg_to_rad(10.0)
		pl.reset_physics_interpolation()
		pg.track_player(pl)
		await tour._frames(20)
		await tour._shot("185_giant_brick_boss")
		arena.set_process(true)
	if _want(tour, "186_"):
		game.hud.visible = true
		pl.global_position = c + Vector3(3.0, 0.2, 14.0)
		pl.reset_physics_interpolation()
		for i in 240:
			await tour.get_tree().physics_frame
			pl.stats.hp = pl.stats.max_hp
			if arena.fighting:
				break
		boss.call("_apply_damage", float(boss.get("data").max_hp) * 0.25, null, 0)
		for i in 30:
			await tour.get_tree().physics_frame
			pl.stats.hp = pl.stats.max_hp
		pl.global_position = c + Vector3(4.0, 0.2, 16.0)
		pl.yaw = _yaw_to(pl, boss.global_position + Vector3.UP * 4.0)
		pl.pitch = deg_to_rad(10.0)
		pl.reset_physics_interpolation()
		await tour._frames(8)
		await tour._shot("186_giant_brick_boss_crumbling")
	if _want(tour, "188_"):
		# 2·3단계: 가슴 블록이 떨어져 핵 블록이 드러나고, 몸의 블록이 눈에 띄게 줄었다(비스듬히 옆에서).
		game.hud.visible = false
		pl.global_position = c + Vector3(3.0, 0.2, 14.0)
		pl.reset_physics_interpolation()
		for i in 240:
			await tour.get_tree().physics_frame
			pl.stats.hp = pl.stats.max_hp
			if arena.fighting:
				break
		for k in 2:
			boss.call("_apply_damage", float(boss.get("data").max_hp) * 0.4, null, 0)
		boss.call("finish_falling")
		for i in 40:
			await tour.get_tree().physics_frame
			pl.stats.hp = pl.stats.max_hp
		pl.global_position = boss.global_position + Vector3(-9.0, 0.2, 9.0)
		pl.yaw = _yaw_to(pl, boss.global_position + Vector3.UP * 4.5)
		pl.pitch = deg_to_rad(16.0)
		pl.reset_physics_interpolation()
		await tour._frames(8)
		await tour._shot("188_giant_brick_boss_core")
	if arena.fighting or not boss.get("dormant"):
		arena.reset_fight()
