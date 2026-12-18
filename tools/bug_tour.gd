extends RefCounted
## 8지역 「에#$이21^티*&!야」 화면 확인(field_tour.gd --only=bugworld, 몇 장만: --only=bugworld:301_,305_).
## 「교도관 대표」를 쓰러뜨린 캐릭터로 저장 마을에서 시작해, 네모로 깨진 평원·회색 숲과 몬스터들·깨진 글자 폭포·
## 뚫리는 벽 미로·좌표가 튀는 발판·오류의 방(보스 「오류」와 몸 둘레 조각, 거짓 체력바와 훔친 버튼 안내)을 찍는다.

const GAME := preload("res://src/main/game.tscn")


static func run(tour: Variant) -> void:
	tour.only = String(tour.only).substr(9) if String(tour.only).begins_with("bugworld:") else ""
	GameState.reset_session()
	GameState.progress.character_name = "하람"
	for boss: StringName in [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot", &"giant_reko", &"cho_gochujang",
			&"warden_chief"]:
		GameState.record_boss(boss, "seen")
		GameState.record_boss(boss, "defeated")
	var doc := {"game": {"mode": "field", "region": String(RegionDB.BUG), "state": GameState.to_dict(), "player": {},
		"checkpoint": "Supply_save_village", "time": 11.0}}
	var game: Game = GAME.instantiate()
	game.load_doc = doc
	tour.add_child(game)
	tour.game = game
	await tour._frames(30)
	game.menus.close_all()
	game.hud.visible = true
	await _view(tour, "301_save_village", BugLayout.VILLAGE + Vector2(0, 22), BugLayout.VILLAGE + Vector2(0, -10), 10.5, 4.0)
	game.hud.visible = false
	await _view(tour, "302_broken_plain", BugLayout.PLAINS + Vector2(-20, 60), BugLayout.PLAINS + Vector2(10, -20), 15.0, -6.0)
	if _want(tour, "303_"):
		await _lineup(tour, game)
	await _view(tour, "304_glyph_falls", BugLayout.GLYPH_FALLS + Vector2(-30, 16), BugLayout.GLYPH_FALLS + Vector2(5, 8), 16.5, 4.0)
	await _view(tour, "305_clip_maze", Vector2(-174, -146), Vector2(-178, -200), 13.0, -2.0)
	await _view(tour, "306_hop_pads", Vector2(118, -150), Vector2(150, -182), 12.0, 8.0)
	if _want(tour, "307_"):
		await _boss(tour, game)


static func _want(tour: Variant, prefix: String) -> bool:
	return tour.only == "" or String(tour.only).split(",").has(prefix)


static func _view(tour: Variant, shot_name: String, p: Vector2, target: Vector2, hour: float, pitch_deg: float = 0.0) -> void:
	if not _want(tour, shot_name.substr(0, 4)):
		return
	var game: Game = tour.game
	var bw := game.bugworld
	bw.day_night.advance_to(hour)
	var pl := game.player
	pl.global_position = bw.terrain.point_at(p) + Vector3.UP * 0.05
	pl.velocity = Vector3.ZERO
	var dir := Vector3(target.x, 0, target.y) - Vector3(p.x, 0, p.y)
	pl.yaw = atan2(-dir.x, -dir.z)
	pl.pitch = deg_to_rad(pitch_deg)
	pl.reset_physics_interpolation()
	bw.track_player(pl)
	bw._update_night()
	bw.fill_surroundings()
	await tour._frames(14)
	await tour._shot(shot_name)


## 몬스터 일곱 종을 한 줄로 세워 찍는다(가만히 서 있게 깨우지 않는다).
static func _lineup(tour: Variant, game: Game) -> void:
	var bw := game.bugworld
	var pl := game.player
	for n in tour.get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if not (n is ErrorBoss):
			(n as Node).queue_free()
	await tour._frames(2)
	bw.day_night.advance_to(13.0)
	var base := Vector2(60, 150)
	var ids: Array[StringName] = [&"grey_wolf", &"tpose_dummy", &"missing_cube", &"clone_goblin", &"lag_spider", &"lod_mammoth",
		&"wire_ghost"]
	var x := -15.0
	for id in ids:
		var e := EnemyBody.create(id)
		bw.add_child(e)
		var at := base + Vector2(x, -12.0 if id != &"lod_mammoth" else -16.0)
		e.global_position = bw.ground_point(at) + Vector3.UP * 0.1
		e.rotation.y = 0.0
		e.home_position = e.global_position
		e.process_mode = Node.PROCESS_MODE_DISABLED
		x += 5.0 if id != &"missing_cube" else 6.0
	pl.global_position = bw.ground_point(base + Vector2(0, 2)) + Vector3.UP * 0.05
	pl.yaw = 0.0
	pl.pitch = deg_to_rad(2.0)
	pl.reset_physics_interpolation()
	await tour._frames(10)
	# 멈춰 둔 채로 한 번만 자세를 잡는다(T자 자세·떠 있는 상자).
	for e in tour.get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if e is BugMonster:
			(e as BugMonster)._animate(0.016)
	for e in tour.get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if e is BugMonster and (e as BugMonster).data.id == &"wire_ghost":
			(e as BugMonster).global_position = pl.global_position + Vector3(10, 0, -11)
			var vis: Node3D = (e as BugMonster).get_node_or_null(^"Visual")
			if vis:
				vis.visible = true
	await tour._frames(4)
	await tour._shot("303_grey_monsters")


static func _boss(tour: Variant, game: Game) -> void:
	var bw := game.bugworld
	var ar := bw.arena
	var pl := game.player
	pl.stats.max_hp = 1000000.0
	pl.stats.hp = pl.stats.max_hp
	bw.day_night.advance_to(15.0)
	pl.global_position = Vector3(ar.center.x, ar.center.y + 0.05, ar.center.z + 12.0)
	pl.yaw = 0.0
	pl.reset_physics_interpolation()
	await tour._frames(30)
	var boss := ar.active_boss()
	if boss:
		boss._apply_damage(boss.data.max_hp * 0.42, null, Hurtbox.Zone.NORMAL)
		boss.fight_time = LyingBar.PERIOD + LyingBar.TRUTH_TIME + 1.0
		boss.try_steal(pl, StolenButtons.SHOOT)
		boss._update_shards(0.0)
		boss.process_mode = Node.PROCESS_MODE_DISABLED
		var to := boss.global_position - pl.global_position
		pl.yaw = atan2(-to.x, -to.z)
		pl.pitch = deg_to_rad(10.0)
		pl.global_position = boss.global_position + Vector3(0, 0, 11.0)
		pl.yaw = 0.0
		pl.reset_physics_interpolation()
	game.hud.visible = true
	await tour._frames(16)
	await tour._shot("307_error_boss_lying_bar")
