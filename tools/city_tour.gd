extends RefCounted
## 4지역 포르스 시티 화면 확인(field_tour.gd --only=city, 몇 장만: --only=city:141_,150_).
## 「동물의 왕-국」을 쓰러뜨린 캐릭터로 짐승왕의 광장에서 시작해 시티 포탈을 보고, 포르스 시티로 건너가
## 홀로그램 마을·네온 거리(낮·밤)·중앙 광장·고철 야적장·발전소·빛의 공원·마천루 지구·기계성(바깥)을 찍고,
## 기계성 안의 톱니 홀·화살 복도·꺼지는 바닥의 방·왕좌의 방(보스와 소환)을 찍는다. 로봇 일곱 종과 보스도 찍는다.

const GAME := preload("res://src/main/game.tscn")


static func run(tour: Variant) -> void:
	tour.only = String(tour.only).substr(5) if String(tour.only).begins_with("city:") else ""
	GameState.reset_session()
	GameState.progress.character_name = "하람"
	for boss: StringName in [&"mire_maw", &"sphinx", &"beast_kingdom"]:
		GameState.record_boss(boss, "seen")
		GameState.record_boss(boss, "defeated")
	var doc := {"game": {"mode": "field", "region": String(RegionDB.JUNGLE), "state": GameState.to_dict(), "player": {},
		"checkpoint": "Supply_beast_plaza", "time": 12.0}}
	var game: Game = GAME.instantiate()
	game.load_doc = doc
	tour.add_child(game)
	tour.game = game
	await tour._frames(20)
	game.menus.close_all()
	var pl := game.player
	if _want(tour, "140_"):
		var portal := game.jungle.city_portal
		game.hud.visible = true
		var t := portal.exit_transform()
		pl.global_position = t.origin - t.basis.z * 4.0 + Vector3.UP * 0.1
		pl.yaw = _yaw_to(pl, portal.global_position + Vector3.UP * 2.0)
		pl.pitch = deg_to_rad(6.0)
		pl.reset_physics_interpolation()
		await tour._frames(16)
		await tour._shot("140_city_portal_in_jungle")
	game.change_region(RegionDB.CITY)
	await tour._frames(30)
	var c := game.city
	pl = game.player
	game.hud.visible = true
	await _view(tour, "141_holo_village_arrival", CityLayout.VILLAGE + Vector2(0, 22), CityLayout.VILLAGE + Vector2(0, -10), 11.0, 4.0)
	game.hud.visible = false
	await _view(tour, "142_holo_village_night", CityLayout.VILLAGE + Vector2(-8, 18), CityLayout.VILLAGE + Vector2(6, -14), 21.5, 6.0)
	await _view(tour, "143_neon_street_day", Vector2(-150, 292), Vector2(0, 288), 13.0, 3.0)
	await _view(tour, "144_neon_street_night", Vector2(-150, 292), Vector2(0, 288), 22.0, 3.0)
	await _view(tour, "145_avenue_to_castle", Vector2(4, 120), Vector2(0, -300), 16.0, 6.0)
	await _view(tour, "146_central_plaza_night", Vector2(36, 70), CityLayout.PLAZA, 21.0, 18.0)
	await _view(tour, "147_scrapyard", Vector2(-194, 6), Vector2(-300, -24), 15.5, 2.0)
	await _view(tour, "148_power_plant_dusk", Vector2(190, 70), Vector2(280, 0), 18.7, 8.0)
	await _view(tour, "149_light_park_night", Vector2(200, 210), Vector2(192, 290), 22.5, 4.0)
	await _view(tour, "150_tower_district", Vector2(90, -170), Vector2(130, -380), 10.0, 16.0)
	await _view(tour, "151_castle_front", Vector2(-5, -262), CityLayout.CASTLE_DOOR, 20.5, 12.0)
	if _want(tour, "152_") or _want(tour, "153_"):
		await _lineup(tour, game)
	# 지도
	if _want(tour, "154_"):
		for x in range(-400, 401, 40):
			for z in range(-400, 401, 40):
				GameState.reveal_map(Vector2(x, z), 30.0)
		for area: StringName in CityLayout.AREAS:
			if not GameState.discovered_areas.has(area):
				GameState.discovered_areas.append(area)
		game.menus.open_status(StatusWindow.TAB_MAP)
		await tour._menu_shot("154_city_map")
		game.menus.close_all()
	# 기계성 안
	if not _want_any(tour, ["160_", "161_", "162_", "163_", "164_", "165_", "166_"]):
		return
	game.change_region(RegionDB.CITADEL)
	await tour._frames(30)
	var cd := game.citadel
	pl = game.player
	game.hud.visible = false
	var gh := CitadelLayout.world_rect(CitadelLayout.GEAR_HALL)
	await _cview(tour, "160_gear_hall", Vector3(gh.get_center().x + 6, 0, gh.end.y - 2), Vector3(gh.get_center().x, 1.5, gh.position.y), 0.0)
	var g1 := CitadelLayout.world_rect(CitadelLayout.GALLERY1)
	await _cview(tour, "161_arrow_gallery", Vector3(g1.get_center().x, 0, g1.end.y + 3.0), Vector3(g1.get_center().x, 1.5, g1.position.y), 0.0)
	if _want(tour, "162_"):
		var trap: ArrowTrap = cd.arrow_traps[3]
		pl.global_position = trap.global_position + trap.fire_dir * 3.5 + trap.fire_dir.cross(Vector3.UP) * 6.0 + Vector3.UP * 0.1
		pl.yaw = _yaw_to(pl, trap.global_position + trap.fire_dir * 2.0 + Vector3.UP * 1.2)
		pl.pitch = 0.0
		pl.reset_physics_interpolation()
		await tour._frames(8)
		trap.fire()
		await tour._frames(5)
		await tour._shot("162_arrow_volley")
	var pit := CitadelLayout.world_rect(CitadelLayout.PIT_HALL)
	await _cview(tour, "163_pit_hall_looks_safe", Vector3(pit.get_center().x, 0, pit.end.y + 2.0), Vector3(pit.get_center().x, 0.0, pit.position.y), -14.0)
	# 꺼지는 바닥의 빨간 반짝임(1.5초마다): 모두 반짝이는 순간 / 모두 꺼진 순간
	if _want(tour, "163_"):
		_freeze_sparkles(cd, 0.06)
		await _cview(tour, "163_pit_hall_sparkle_on", Vector3(pit.get_center().x, 0, pit.end.y + 2.0), Vector3(pit.get_center().x, 0.0, pit.position.y), -14.0)
		_freeze_sparkles(cd, 0.9)
		await _cview(tour, "163_pit_hall_sparkle_off", Vector3(pit.get_center().x, 0, pit.end.y + 2.0), Vector3(pit.get_center().x, 0.0, pit.position.y), -14.0)
		_freeze_sparkles(cd, -1.0)
	if _want(tour, "164_"):
		# 꺼지는 바닥의 방의 함정 하나. 둘레의 로봇은 치운다(방패가 화면을 가리지 않게).
		var ft: FallTrap = cd.fall_traps[0]
		for f: FallTrap in cd.fall_traps:
			if cd.layout.area_at(Vector2(f.global_position.x, f.global_position.z)) == &"pit_hall":
				ft = f
				break
		for n in tour.get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
			var en := n as Enemy
			if en and en.global_position.distance_to(ft.global_position) < 30.0:
				en.queue_free()
		# 두 판(5m) 떨어진 안전한 판(함정이 아니고 벽 속이 아닌 판의 가운데)에 서서 내려다본다.
		var pos := ft.global_position + Vector3(0, 0, 5.0)
		for off: Vector2i in [Vector2i(0, 2), Vector2i(0, -2), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(1, 2), Vector2i(-1, 2)]:
			var t := ft.tile + off
			var flat := CitadelLayout.tile_center(t)
			if cd.layout.kind(CitadelLayout.cell_at(flat)) != CitadelLayout.Kind.SOLID and not cd.layout.is_trap(t) \
					and not cd.layout.is_trap(t - off / 2):
				pos = Vector3(flat.x, 0.0, flat.y)
				break
		pl.global_position = pos + Vector3.UP * 0.1
		pl.yaw = _yaw_to(pl, ft.global_position)
		pl.pitch = deg_to_rad(-35.0)
		pl.reset_physics_interpolation()
		await tour._frames(6)
		# 가까이에서: 반짝이는 순간과 아닌 순간
		_freeze_sparkles(cd, 0.06)
		await tour._frames(3)
		await tour._shot("164_trap_sparkle_on")
		_freeze_sparkles(cd, 0.9)
		await tour._frames(3)
		await tour._shot("164_trap_sparkle_off")
		_freeze_sparkles(cd, -1.0)
		ft.collapse()
		# 느린 화면(소프트웨어 렌더러)에서는 한 장 그리는 사이 물리가 여러 번 돌아 2초 뒤 문이 다시 닫힌다: 찍는 동안은 열어 둔다.
		ft._reset_timer = 99.0
		await tour._frames(20)
		await tour._shot("164_floor_collapsed")
		ft.rearm()
	var arena := cd.arena
	await _cview(tour, "165_throne_room", arena.center + Vector3(0, 0, 12.0), arena.boss.global_position + Vector3.UP * 3.0, 4.0)
	if _want(tour, "166_") and arena.is_boss_alive():
		game.hud.visible = true
		pl.global_position = arena.center + Vector3(0, 0.3, 8.0)
		pl.reset_physics_interpolation()
		for i in 300:
			await tour.get_tree().physics_frame
			pl.stats.hp = pl.stats.max_hp
			if arena.boss.minions_alive() > 0:
				break
		for i in 40:
			await tour.get_tree().physics_frame
			pl.stats.hp = pl.stats.max_hp
		pl.global_position = arena.center + Vector3(2.0, 0.3, 13.0)
		pl.yaw = _yaw_to(pl, arena.boss.global_position + Vector3.UP * 3.0)
		pl.pitch = deg_to_rad(6.0)
		pl.reset_physics_interpolation()
		await tour._frames(8)
		await tour._shot("166_ruined_robot_summons")
		arena.reset_fight()


## 꺼지는 바닥의 빨간 반짝임을 주기의 phase초 자리에 멈춘다(찍는 동안 시간이 흘러 바뀌지 않게). phase < 0이면 다시 흐르게 한다.
static func _freeze_sparkles(cd: CitadelWorld, phase: float) -> void:
	for f: FallTrap in cd.fall_traps:
		f.set_process(phase < 0.0)
		if phase >= 0.0:
			f._sparkle_clock = phase - f.sparkle_offset
			f._update_sparkle(0.0)


static func _want(tour: Variant, prefix: String) -> bool:
	return String(tour.only) == "" or tour._matches(prefix)


static func _want_any(tour: Variant, prefixes: Array) -> bool:
	for p: String in prefixes:
		if _want(tour, p):
			return true
	return false


static func _yaw_to(pl: Player, at: Vector3) -> float:
	var dir := at - pl.global_position
	return atan2(-dir.x, -dir.z)


## 도시에서 p(x, z)에 서서 target(x, z)을 바라본다.
static func _view(tour: Variant, shot_name: String, p: Vector2, target: Vector2, hour: float, pitch_deg: float = 0.0,
		lift: float = 0.0) -> void:
	if not _want(tour, shot_name.substr(0, 4)):
		return
	var game: Game = tour.game
	var c := game.city
	c.day_night.advance_to(hour)
	var pl := game.player
	pl.global_position = c.terrain.point_at(p) + Vector3.UP * (0.05 + lift)
	pl.velocity = Vector3.ZERO
	var dir := Vector3(target.x, 0, target.y) - Vector3(p.x, 0, p.y)
	pl.yaw = atan2(-dir.x, -dir.z)
	pl.pitch = deg_to_rad(pitch_deg)
	pl.reset_physics_interpolation()
	c.track_player(pl)
	c._update_night()
	c.fill_surroundings()
	await tour._frames(14)
	await tour._shot(shot_name)


## 기계성 안에서 at에 서서 look을 바라본다.
static func _cview(tour: Variant, shot_name: String, at: Vector3, look: Vector3, pitch_deg: float) -> void:
	if not _want(tour, shot_name.substr(0, 4)):
		return
	var game: Game = tour.game
	var pl := game.player
	pl.global_position = at + Vector3.UP * 0.1
	pl.velocity = Vector3.ZERO
	pl.yaw = _yaw_to(pl, look)
	pl.pitch = deg_to_rad(pitch_deg)
	pl.reset_physics_interpolation()
	await tour._frames(12)
	await tour._shot(shot_name)


static func _lineup(tour: Variant, game: Game) -> void:
	var c := game.city
	var pl := game.player
	var base := CityLayout.PLAZA + Vector2(-20, 40)
	c.day_night.advance_to(11.0)
	c._update_night()
	var ids: Array[StringName] = [&"glitch_robot", &"robot_spider", &"patrol_drone", &"sentry_turret", &"guard_robot",
		&"scrap_golem", &"gold_courier"]
	var gaps: Array[float] = [0.0, 3.0, 6.2, 9.4, 13.0, 17.6, 23.0]
	var made: Array[Enemy] = []
	for i in ids.size():
		var at := base + Vector2(-12.0 + gaps[i], 0)
		var e := EnemyBody.create(ids[i])
		c.add_child(e)
		e.global_position = c.terrain.point_at(at) + Vector3.UP * (1.6 if ids[i] == &"patrol_drone" else 0.05)
		e.rotation.y = 0.0
		e.reset_physics_interpolation()
		e.process_mode = Node.PROCESS_MODE_DISABLED
		made.append(e)
	await tour._frames(4)
	for e in made:
		e.process_mode = Node.PROCESS_MODE_INHERIT
		e.set_physics_process(false)
		if e is SentryTurret:
			(e as SentryTurret).hidden = false
			(e as SentryTurret)._rise = 1.0
	pl.global_position = c.terrain.point_at(base + Vector2(0, -13)) + Vector3.UP * 0.1
	pl.yaw = _yaw_to(pl, c.terrain.point_at(base))
	pl.pitch = deg_to_rad(-4.0)
	pl.reset_physics_interpolation()
	c.track_player(pl)
	await tour._frames(12)
	for e in made:
		e.rig().body.visible = false
	await tour._frames(1)
	for e in made:
		e.rig().body.visible = true
	await tour._frames(4)
	await tour._shot("152_city_robots_lineup")
	for k in 4:
		var a := gaps[mini(k * 2, gaps.size() - 1)]
		var b := gaps[mini(k * 2 + 1, gaps.size() - 1)]
		var mid := base + Vector2(-12.0 + (a + b) * 0.5, 0)
		pl.global_position = c.terrain.point_at(mid + Vector2(0, -5.5 - k * 0.8)) + Vector3.UP * 0.1
		pl.yaw = _yaw_to(pl, c.terrain.point_at(mid) + Vector3.UP * 0.8)
		pl.pitch = deg_to_rad(-8.0)
		pl.reset_physics_interpolation()
		await tour._frames(8)
		await tour._shot("153_city_robots_close_%d" % k)
	for e in made:
		e.queue_free()
