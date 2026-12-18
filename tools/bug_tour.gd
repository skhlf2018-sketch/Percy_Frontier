extends RefCounted
## 8지역 「에#$이21^티*&!」 화면 확인(field_tour.gd --only=bugworld, 몇 장만: --only=bugworld:301_,305_).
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
	await _view(tour, "312_broken_plain_night", BugLayout.PLAINS + Vector2(-20, 60), BugLayout.PLAINS + Vector2(10, -20), 23.5, -6.0)
	if _want(tour, "313_"):
		await _void_edge(tour, game)
	if _want(tour, "303_"):
		await _lineup(tour, game, "303_grey_monsters", 13.0)
	if _want(tour, "314_"):
		await _lineup(tour, game, "314_grey_monsters_night", 23.5)
	if _want(tour, "315_"):
		await _hit_cubes(tour, game)
	await _view(tour, "304_glyph_falls", BugLayout.GLYPH_FALLS + Vector2(-30, 16), BugLayout.GLYPH_FALLS + Vector2(5, 8), 16.5, 4.0)
	await _view(tour, "305_clip_maze", Vector2(-174, -146), Vector2(-178, -200), 13.0, -2.0)
	await _view(tour, "306_hop_pads", Vector2(118, -150), Vector2(150, -182), 12.0, 8.0)
	if _want(tour, "317_"):
		await _hop_wait(tour, game)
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
	await _glitch_shot(tour, bw, shot_name)


## 글리치를 몇 개 한꺼번에 띄워 놓고 찍는다(평소에는 1초에 한두 번, 0.12~0.26초씩 — 사진 한 장에 보이게 모아 띄운다).
static func _glitch_shot(tour: Variant, bw: BugWorld, shot_name: String, count: int = 4) -> void:
	if bw.glitch:
		bw.glitch.clear_all()
		bw.glitch.debug_force(count)
	await tour._frames(2)
	await tour._shot(shot_name)
	if bw.glitch:
		bw.glitch.clear_all()


## 몬스터 일곱 종을 한 줄로 세워 찍는다(가만히 서 있게 깨우지 않는다).
static func _lineup(tour: Variant, game: Game, shot_name: String, hour: float) -> void:
	var bw := game.bugworld
	var pl := game.player
	for n in tour.get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if not (n is ErrorBoss):
			(n as Node).queue_free()
	await tour._frames(2)
	bw.day_night.advance_to(hour)
	bw._update_night()
	var base := Vector2(60, 150)
	var ids: Array[StringName] = [&"grey_wolf", &"tpose_dummy", &"missing_cube", &"clone_goblin", &"lag_spider", &"lod_mammoth",
		&"wire_ghost"]
	var x := -13.5
	for id in ids:
		var e := EnemyBody.create(id)
		bw.add_child(e)
		var at := base + Vector2(x, -12.0 if id != &"lod_mammoth" else -16.0)
		e.global_position = bw.ground_point(at) + Vector3.UP * 0.1
		e.rotation.y = 0.0
		e.home_position = e.global_position
		e.process_mode = Node.PROCESS_MODE_DISABLED
		x += 4.2 if id != &"missing_cube" and id != &"lag_spider" else 5.6
	pl.global_position = bw.ground_point(base + Vector2(0, 3)) + Vector3.UP * 0.05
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
	if shot_name != "":
		await _glitch_shot(tour, bw, shot_name)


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
	await _glitch_shot(tour, bw, "307_error_boss_lying_bar", 3)
	if boss == null:
		return
	# 정직한 2초 + 훔친 버튼 둘(총 쏘기·정조준)
	boss.process_mode = Node.PROCESS_MODE_INHERIT
	boss.fight_time = LyingBar.PERIOD * 2.0 + 0.6
	boss.try_steal(pl, StolenButtons.AIM)
	if boss._attack:
		boss._end_attack(false)
	boss._clear_overlay()
	boss.process_mode = Node.PROCESS_MODE_DISABLED
	await tour._frames(8)
	await tour._shot("308_error_boss_truthful_bar")
	# 버튼 훔치기 전조(1.1초): 손을 뻗는다 — 구르면 지킨다
	boss.process_mode = Node.PROCESS_MODE_INHERIT
	boss.fight_time = LyingBar.PERIOD * 3.0 + 3.0
	for a: EnemyAttackData in boss.data.attacks:
		if a.id == ErrorBoss.STEAL_ID:
			boss._start_attack(a)
	# 렌더가 느려 프레임마다 시간이 많이 흐르므로 몇 프레임만 돌리고 멈춘다(전조가 끝나기 전에 찍는다).
	await tour._frames(3)
	boss.process_mode = Node.PROCESS_MODE_DISABLED
	await tour._frames(3)
	await tour._shot("309_error_boss_steal_telegraph")
	# 전조 중에 굴렀다: 그 순간 「지켰다!」로 바뀐다(ErrorBoss.rolled_since_reach)
	pl.dodge_count += 1
	await tour._frames(3)
	await tour._shot("316_error_boss_steal_guarded")
	# 보스 모습(앞에서, 화면 표시 없이)
	game.hud.visible = false
	pl.stolen_buttons.clear()
	boss.process_mode = Node.PROCESS_MODE_INHERIT
	if boss._attack:
		boss._end_attack(false)
	boss._clear_overlay()
	boss.global_position = boss.home_position
	boss.rotation.y = PI
	boss._update_shards(0.0)
	boss.process_mode = Node.PROCESS_MODE_DISABLED
	pl.global_position = boss.global_position + Vector3(2.5, 0, 8.5)
	var tb := boss.global_position + Vector3.UP * 2.2 - (pl.global_position + Vector3.UP * 1.6)
	pl.yaw = atan2(-tb.x, -tb.z)
	pl.pitch = atan2(tb.y, Vector2(tb.x, tb.z).length())
	pl.reset_physics_interpolation()
	await tour._frames(10)
	await tour._shot("310_error_boss_model")


## 타격 정육면체(8지역은 보라·검정): 앞의 회색 몬스터를 실제로 때려 조각이 튀고(처치 한 번 포함),
## 내가 맞을 때 화면 가장자리 조각도 함께 찍는다. 315_ 바로 뒤(314_)의 줄 세운 몬스터를 그대로 쓴다.
static func _hit_cubes(tour: Variant, game: Game) -> void:
	var bw := game.bugworld
	var pl := game.player
	if not _want(tour, "314_"):
		await _lineup(tour, game, "", 13.0)
	bw.day_night.advance_to(13.0)
	bw._update_night()
	# 가운데 몬스터들 앞 6m쯤으로 다가선다.
	pl.global_position = bw.ground_point(Vector2(60, 150) + Vector2(-1.0, -8.0)) + Vector3.UP * 0.05
	pl.yaw = 0.0
	pl.pitch = deg_to_rad(-4.0)
	pl.reset_physics_interpolation()
	await tour._frames(3)
	var targets: Array[BugMonster] = []
	for e in tour.get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if e is BugMonster:
			targets.append(e as BugMonster)
	targets.sort_custom(func(a: BugMonster, b: BugMonster) -> bool:
		return a.global_position.distance_to(pl.global_position) < b.global_position.distance_to(pl.global_position))
	game.hud.visible = true
	for i in mini(3, targets.size()):
		var t := targets[i]
		var at := t.global_position + Vector3.UP * t.eye_height * 0.6
		var dir := (at - pl.get_eye_position()).normalized()
		var side := dir.cross(Vector3.UP).normalized()
		HoloShards.burst(t, at, (dir * 0.45 + side * 0.8 + Vector3.UP * 0.25).normalized(), 7, 0.15, 4.0, 0.45)
		HoloShards.burst(t, at, (dir * 0.45 - side * 0.8 + Vector3.UP * 0.25).normalized(), 7, 0.15, 4.0, 0.45)
		if i == 0:
			HoloShards.burst(t, at, dir * 0.6 + Vector3.UP * 0.4, 18, 0.13, 3.6, 1.0)
	game.hud._hit_shards.add(pl.global_position + Vector3(-6, 0, 0), 60.0)
	await tour._frames(5)
	await _glitch_shot(tour, bw, "315_hit_cubes", 2)
	game.hud.visible = false


## 기다려 주는 발판: 발판 위에 선 채 박자가 바뀌면 초록 틀과 「한 박자 기다림」이 보인다(내려다본다).
static func _hop_wait(tour: Variant, game: Game) -> void:
	var bw := game.bugworld
	var pl := game.player
	bw.day_night.advance_to(12.0)
	bw._update_night()
	var pad: HopPad = bw.decor.hop_pads[0]
	var p := BugLayout.HOP_PERIOD
	bw.hop_clock = (floorf(bw.hop_clock / p) + 1.0) * p - 0.25
	await tour._frames(2)
	pl.global_position = pad.global_position + Vector3(0.0, 0.05, 0.6)
	pl.velocity = Vector3.ZERO
	pl.yaw = 0.0
	pl.pitch = deg_to_rad(-42.0)
	pl.reset_physics_interpolation()
	await tour._frames(30)
	await tour._shot("317_hop_pad_waiting")


## 텅 빈 판의 경계(2m 번짐이 없는지)를 가까이서 내려다본다.
static func _void_edge(tour: Variant, game: Game) -> void:
	var bw := game.bugworld
	var found := Vector2.INF
	for r in range(0, 60):
		for k in 24:
			var a := TAU * float(k) / 24.0
			var q := BugLayout.PLAINS + Vector2(cos(a), sin(a)) * float(r) * 2.0
			var t := BugLayout.tile_of(q)
			var c := (Vector2(t) + Vector2(0.5, 0.5)) * BugLayout.TILE
			if BugLayout.is_void_tile(c) and not BugLayout.is_void_tile(c + Vector2(BugLayout.TILE, 0)):
				found = c
				break
		if found != Vector2.INF:
			break
	if found == Vector2.INF:
		return
	await _view(tour, "313_void_edge", found + Vector2(BugLayout.TILE * 1.2, 7.0), found + Vector2(BugLayout.TILE * 0.5, 0), 12.0, -38.0)
