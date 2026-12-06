extends Node
## 필드 화면 확인 도구: 퍼시 외곽권의 주요 장소를 여러 시간대에 찍어 PNG로 저장한다.
##   xvfb-run -a godot --path . --resolution 1600x900 res://tools/field_tour.tscn -- --out=/절대/경로 [--only=이름]

const GAME := preload("res://src/main/game.tscn")

var out_dir := "user://field_tour"
var only := ""
## 그래픽 품질(-1이면 설정 파일 그대로)
var quality := -1
var game: Game


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--only="):
			only = arg.substr(7)
		elif arg.begins_with("--quality="):
			quality = int(arg.substr(10))
	DirAccess.make_dir_recursive_absolute(out_dir if out_dir.is_absolute_path() else ProjectSettings.globalize_path(out_dir))
	# 화면 확인 중의 자동 저장이 실제 저장 칸을 덮지 않게 한다.
	SaveSystem.directory = "user://tool_saves"
	Settings.load_settings("user://field_tour_settings.cfg")
	if quality >= 0:
		Settings.set_value(&"graphics_quality", quality, false)
	await _run()
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := out_dir.path_join(shot_name + ".png")
	img.save_png(path)
	print("저장: ", path)


## 장소 p(x, z)에 서서 target(x, z)을 바라본다. 높이는 지면 기준.
func _view(shot_name: String, p: Vector2, target: Vector2, hour: float, pitch_deg: float = 0.0, lift: float = 0.0) -> void:
	if only != "" and not _matches(shot_name):
		return
	var f := game.field
	f.day_night.advance_to(hour)
	var pos := f.terrain.point_at(p) + Vector3.UP * (0.05 + lift)
	var pl := game.player
	pl.global_position = pos
	pl.velocity = Vector3.ZERO
	var d := Vector3(target.x, 0, target.y) - Vector3(p.x, 0, p.y)
	pl.yaw = atan2(-d.x, -d.z)
	pl.pitch = deg_to_rad(pitch_deg)
	pl.reset_physics_interpolation()
	# 넓은 지도라 둘레의 풀·가까운 나무·무리를 그 자리에서 채운다.
	f.fill_surroundings()
	await _frames(12)
	await _shot(shot_name)


## --only=01,07,13 처럼 쉼표로 여러 장을 고를 수 있다.
func _matches(shot_name: String) -> bool:
	for part in only.split(","):
		if part != "" and shot_name.contains(part):
			return true
	return false


func _menu_shots() -> void:
	var title: Control = load("res://src/ui/menus/title_screen.tscn").instantiate()
	add_child(title)
	await _frames(40)
	await _shot("30_title")
	title._open_creation()
	await _frames(30)
	await _shot("31_character_creation")
	title._creation._step("hair_style", HumanoidModel.HAIR_STYLES.size(), 1)
	title._creation._step("outfit", HumanoidModel.OUTFIT_COLORS.size(), 3)
	title._creation._step("gear", HumanoidModel.GEAR_NAMES.size(), 2)
	await _frames(10)
	await _shot("32_character_creation_changed")
	title.queue_free()
	await _frames(3)
	var g: Game = GAME.instantiate()
	g.new_game_config = {"name": "하람", "origin": &"blade", "appearance": {}}
	add_child(g)
	await _frames(90)
	await _shot("33_intro")
	if g.intro:
		g.intro.skip()
	await _frames(120)
	await _shot("34_after_intro")
	g.queue_free()
	await _frames(3)


func _run() -> void:
	if only == "menus":
		await _menu_shots()
		return
	if only == "desert" or only.begins_with("desert:"):
		await _desert_shots()
		return
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	add_child(game)
	await _frames(10)
	game.menus.close_all()
	game.hud.visible = false
	if only == "town" or only.begins_with("town:"):
		await _town_shots()
		return
	if only == "skills":
		await _skill_shots()
		return
	if only == "boss":
		await _boss_shots()
		return
	if only == "melee":
		await _melee_shots()
		return
	if only == "wide" or only.begins_with("wide:"):
		await _wide_shots()
		return
	var t := game.field.landmarks.spots["new_game"] as Transform3D
	var start := Vector2(t.origin.x, t.origin.z)
	await _view("01_start_morning", start, FieldLayout.DROP_SITE + Vector2(-2, -4), 8.5, -4.0)
	await _view("02_start_toward_road", start, start + Vector2(30, 6), 10.0, -2.0)
	await _view("03_bridge", FieldLayout.BRIDGE + Vector2(-26, 2), FieldLayout.BRIDGE + Vector2(10, -1), 11.0, -3.0)
	await _view("04_percy_gate_afternoon", FieldLayout.TOWN_GATE + Vector2(-26, 0), FieldLayout.TOWN_CENTER, 15.5, 2.0)
	await _view("05_percy_plaza_noon", FieldLayout.TOWN_CENTER + Vector2(-20, 3), FieldLayout.TOWN_CENTER + Vector2(10, -4), 12.5, 1.0)
	await _view("06_percy_night", FieldLayout.TOWN_CENTER + Vector2(-30, 2), FieldLayout.TOWN_CENTER + Vector2(5, 0), 22.0, 2.0)
	await _view("07_shade_forest_day", FieldLayout.SHADE_CENTER + Vector2(20, 30), FieldLayout.SHADE_CENTER, 14.0, 0.0)
	await _view("08_meadow_dusk", FieldLayout.MEADOW_CENTER + Vector2(-40, 20), FieldLayout.MEADOW_CENTER + Vector2(30, -10), 18.7, 1.0)
	await _view("08b_meadow_night", FieldLayout.MEADOW_CENTER + Vector2(-40, 20), FieldLayout.MEADOW_CENTER + Vector2(30, -10), 23.0, 1.0)
	await _view("09_watchtower_view", FieldLayout.WATCHTOWER, FieldLayout.TOWN_CENTER, 13.0, -6.0, 4.1)
	await _view("10_night_forest", FieldLayout.OLD_TREE + Vector2(-30, 25), FieldLayout.OLD_TREE, 0.5, 6.0)
	await _view("11_old_tree", FieldLayout.OLD_TREE + Vector2(0, 26), FieldLayout.OLD_TREE, 9.5, 12.0)
	await _view("12_camp_evening", FieldLayout.CAMP + Vector2(-10, 12), FieldLayout.CAMP, 19.5, -3.0)
	await _view("13_pond", FieldLayout.POND_CENTER + Vector2(30, -12), FieldLayout.POND_CENTER, 10.0, -3.0)
	await _ui_shots()


func _ui_shots() -> void:
	if only != "" and only != "ui":
		return
	only = ""
	game.hud.visible = true
	await _view("20_hud_start", start_point(), FieldLayout.DROP_SITE + Vector2(40, 8), 9.0, -2.0)
	GameState.grant_xp(PlayerProgress.xp_to_next(1) + 10, "시험")
	await _frames(20)
	await _shot("21_hud_levelup_banner")
	game.menus.open_status()
	await _frames(6)
	await _shot("22_status_window")
	game.menus.status_window._tabs.current_tab = StatusWindow.TAB_GEAR
	await _frames(4)
	await _shot("23_status_gear")
	GameState.complete_all_analysis()
	game.menus.status_window._tabs.current_tab = StatusWindow.TAB_SKILLS
	await _frames(4)
	await _shot("24_status_skills")
	game.menus.status_window._tabs.current_tab = StatusWindow.TAB_BESTIARY
	await _frames(4)
	await _shot("25_status_bestiary")
	game.menus.close_all()
	# 쌍검 1인칭: 기본 자세, 좌우 베기, 회전 베기, 방어
	GameState.set_melee_weapon(&"twin_moon")
	game.player.weapons.select_slot(WeaponManager.Slot.MELEE)
	await _frames(40)
	await _shot("26_twin_idle")
	game.player.weapons.press_trigger()
	await _frames(3)
	game.player.weapons.release_trigger()
	await _frames(4)
	await _shot("27_twin_slash")
	await _frames(30)
	game.player.weapons.simulate_aim(true)
	await _frames(20)
	await _shot("28_twin_block")
	game.player.weapons.simulate_aim(false)


func start_point() -> Vector2:
	var t := game.field.landmarks.spots["new_game"] as Transform3D
	return Vector2(t.origin.x, t.origin.z)


func _menu_shot(shot_name: String, frames: int = 6) -> void:
	if only != "" and not _matches(shot_name):
		game.menus.close_all()
		await _frames(2)
		return
	await _frames(frames)
	await _shot(shot_name)
	game.menus.close_all()
	await _frames(2)


## 근접 무기 1인칭(반달 단검 한 쌍과 방어 자세, 카람빗, 피의 단검과 합쳐진 쌍검)과 바닥에 떨어진 모습
func _melee_shots() -> void:
	only = ""
	var t := game.field.landmarks.spots["new_game"] as Transform3D
	var start := Vector2(t.origin.x, t.origin.z)
	var pl := game.player
	var look := start + Vector2(30, 6)
	GameState.equip_item(WeaponItem.create(&"twin_moon"))
	await _frames(3)
	pl.weapons.select_slot(WeaponManager.Slot.MELEE)
	await _view("70_melee_twin_moon", start, look, 10.0, -2.0)
	await _frames(30)
	await _shot("70_melee_twin_moon")
	pl.weapons.simulate_aim(true)
	await _frames(20)
	await _shot("71_melee_twin_block")
	pl.weapons.simulate_aim(false)
	GameState.equip_item(WeaponItem.create(&"karambit_hook"))
	await _frames(3)
	pl.weapons.select_slot(WeaponManager.Slot.MELEE)
	await _frames(40)
	await _shot("72_melee_karambit")
	GameState.equip_item(WeaponItem.create(&"blood_dagger"))
	await _frames(3)
	pl.weapons.select_slot(WeaponManager.Slot.MELEE)
	await _frames(40)
	await _shot("74_melee_blood_dagger")
	GameState.equip_item(WeaponItem.create(&"blood_dagger_twin"))
	await _frames(3)
	pl.weapons.select_slot(WeaponManager.Slot.MELEE)
	await _frames(40)
	await _shot("75_melee_blood_twin")
	# 바닥에 떨어진 무기(희귀도 빛기둥과 함께)
	var fwd := pl.look_basis() * Vector3.FORWARD
	var base := pl.global_position + Vector3(fwd.x, 0.0, fwd.z).normalized() * 2.2
	var right := Vector3(-fwd.z, 0.0, fwd.x).normalized()
	WeaponPickup.drop(game.field, WeaponItem.create(&"twin_moon", ItemRarity.Tier.RARE), base - right * 0.5)
	WeaponPickup.drop(game.field, WeaponItem.create(&"karambit_hook", ItemRarity.Tier.EPIC), base + right * 0.5)
	pl.pitch = deg_to_rad(-40.0)
	pl.reset_physics_interpolation()
	await _frames(20)
	await _shot("73_melee_drops")


## 넓어진 퍼시 외곽권(8배)의 새 장소와 먼 풍경, 모두 드러낸 지도(--only=wide, 몇 장만: --only=wide:60_,67_)
func _wide_shots() -> void:
	only = only.substr(5) if only.begins_with("wide:") else ""
	var lake_beacon: Vector2 = FieldLayout.BEACONS[&"reed_lake"]
	await _view("60_stone_circle", FieldLayout.STONE_HILLS + Vector2(-30, -12), FieldLayout.STONE_HILLS + Vector2(-10, -24), 15.0, -4.0)
	await _view("61_reed_lake", lake_beacon + Vector2(-4, -6), FieldLayout.REED_LAKE, 17.5, -3.0)
	await _view("62_wind_hill", FieldLayout.WIND_HILL + Vector2(26, 40), FieldLayout.WIND_HILL, 10.0, 5.0)
	await _view("63_wind_hill_view", FieldLayout.WIND_HILL + Vector2(4, 4), FieldLayout.SHADE_CENTER, 9.0, -3.0, 1.5)
	await _view("64_goblin_camp", FieldLayout.GOBLIN_CAMP + Vector2(-16, -44), FieldLayout.GOBLIN_CAMP, 11.0, -4.0)
	await _view("65_cave_mouth", FieldLayout.CAVE_MOUTH + Vector2(4, -2), FieldLayout.CAVE_MOUTH + Vector2(0, -26), 13.0, 4.0)
	await _view("66_long_view", FieldLayout.WATCHTOWER, FieldLayout.MEADOW_CENTER, 16.5, -2.0, 4.1)
	# 지도: 모두 드러내고 모든 장소를 발견한 상태
	if only == "" or _matches("67_"):
		var step := 40.0
		var y := -FieldLayout.HALF_SIZE
		while y <= FieldLayout.HALF_SIZE:
			var x := -FieldLayout.HALF_SIZE
			while x <= FieldLayout.HALF_SIZE:
				GameState.reveal_map(Vector2(x, y), 60.0)
				x += step
			y += step
		for area: StringName in FieldWorld.AREAS:
			if not GameState.discovered_areas.has(area):
				GameState.discovered_areas.append(area)
		game.menus.open_status(StatusWindow.TAB_MAP)
		await _menu_shot("67_full_map", 10)


## 퍼시 주민·시설·의뢰·지도 화면
## --only=town:40_,41_ 처럼 마을 장면 가운데 몇 장만 고를 수 있다.
func _town_shots() -> void:
	only = only.substr(5) if only.begins_with("town:") else ""
	var tc := FieldLayout.TOWN_CENTER
	await _view("40_town_npcs_day", tc + Vector2(-8, 12), tc + Vector2(-16, 4), 10.5, -4.0)
	await _view("41_hunter_corner", tc + Vector2(-28, 2), tc + Vector2(-36, -8), 16.0, -6.0)
	await _view("42_smith_and_store", tc + Vector2(6, 0), tc + Vector2(20, 0), 13.0, -4.0)
	await _view("43_town_aerial", tc + Vector2(-2, 30), tc, 12.0, -62.0, 38.0)
	# 대화와 시설 메뉴
	var npcs := game.field.npcs
	game.hud.visible = true
	await _view("44_clerk_front", tc + Vector2(-12.5, 7.0), tc + Vector2(-15, 7.4), 11.0, -8.0)
	game.field.area_entered.emit(&"percy", "퍼시")
	await _frames(4)
	game.services.talk(npcs[&"clerk"])
	await _menu_shot("45_dialogue_clerk")
	GameState.add_silver(260)
	game.player.consumable_counts[&"field_suture"] = 1
	game.services.open_shop(npcs[&"merchant"])
	await _menu_shot("46_shop_buy")
	GameState.add_item(&"rabbit_fur", 7)
	GameState.add_item(&"rabbit_fang", 3)
	GameState.add_item(&"stone_scale", 2)
	GameState.add_item(&"fire_spore", 4)
	game.services.open_upgrade(npcs[&"smith"])
	await _menu_shot("47_workshop_upgrade")
	var inn := game.field.supply_point_by_name("Supply_inn")
	game.open_rest_menu(game.player, inn)
	await _menu_shot("48_rest_menu")
	GameState.quests.start(&"rabbit_trouble")
	GameState.quests.notify(&"kill", &"killer_rabbit", 2)
	GameState.quests.start(&"herb_basket")
	# 지도: 길을 따라 걸은 것처럼 드러낸다.
	for i in 60:
		var t := float(i) / 59.0
		var idx := t * (FieldLayout.ROAD.size() - 1)
		var a := FieldLayout.ROAD[int(floor(idx))]
		var b := FieldLayout.ROAD[mini(int(floor(idx)) + 1, FieldLayout.ROAD.size() - 1)]
		GameState.reveal_map(a.lerp(b, idx - floor(idx)), FieldWorld.MAP_REVEAL_RADIUS)
	for area in [&"drop_site", &"border_forest", &"river", &"percy"]:
		if not GameState.discovered_areas.has(area):
			GameState.discovered_areas.append(area)
	game.menus.open_status(StatusWindow.TAB_MAP)
	await _menu_shot("49_map")
	game.menus.open_status(StatusWindow.TAB_QUESTS)
	await _menu_shot("50_journal")
	game.menus.open_status(StatusWindow.TAB_ITEMS)
	await _menu_shot("51_items")
	# 의뢰 추적과 나침반
	GameState.quests.tracked = &"herb_basket"
	await _view("52_hud_tracker", tc + Vector2(-60, -2), tc + Vector2(-120, 20), 9.5, -2.0)
	await _view("53_herb_basket", FieldLayout.POND_CENTER + Vector2(34, -22), FieldLayout.POND_CENTER + Vector2(18, -15), 10.0, -12.0)
	game.hud.visible = false
	game.field.town.fix_tower()
	await _view("54_tower_fixed_night", tc + Vector2(-20, 8), tc + Vector2(31, -2), 22.5, 14.0)


## 몬스터 스킬(1지역 분석 스킬): 스킬 칸, 거미줄 덫과 포자낭, 음파 탐지로 드러난 적, 스킬 창
func _skill_shots() -> void:
	only = ""
	var f := game.field
	var pl := game.player
	GameState.complete_all_analysis()
	game.hud.visible = true
	var t := f.landmarks.spots["new_game"] as Transform3D
	var start := Vector2(t.origin.x, t.origin.z)
	var look := start + Vector2(30, 6)
	await _view("80_skills_hud", start, look, 10.0, -2.0)
	var fwd := pl.look_basis() * Vector3.FORWARD
	var flat := Vector3(fwd.x, 0.0, fwd.z).normalized()
	var side := Vector3(-flat.z, 0.0, flat.x)
	pl.skills.place_zone(SkillZone.Mode.WEB, GameDB.skill(&"web_snare"), pl.global_position + flat * 6.0)
	var mine := pl.skills.place_zone(SkillZone.Mode.MINE, GameDB.skill(&"spore_mine"), pl.global_position + flat * 3.0 + side * 1.6)
	pl.pitch = deg_to_rad(-24.0)
	pl.reset_physics_interpolation()
	# 소프트웨어 렌더링에서는 한 장면이 느려 물리 시간이 빨리 흐르므로(덫은 6초) 오래 기다리지 않는다.
	await _frames(10)
	await _shot("81_skill_web_and_mine")
	if mine and is_instance_valid(mine):
		mine.queue_free()
	# 음파 탐지: 바위 너머(멀리) 늑대 무리를 드러낸다.
	pl.pitch = deg_to_rad(-2.0)
	var wolves: Array[Enemy] = []
	for i in 3:
		var w := EnemyBody.create(&"ash_wolf")
		f.add_child(w)
		var at := pl.global_position + flat * (16.0 + 2.0 * i) + side * (-3.0 + 3.0 * i)
		w.global_position = f.terrain.point_at(Vector2(at.x, at.z)) + Vector3.UP * 0.1
		w.reset_physics_interpolation()
		wolves.append(w)
	await _frames(10)
	for w in wolves:
		w.status.expose(30.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for w in wolves:
		w.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(8)
	await _shot("82_skill_sonar_exposed")
	for w in wolves:
		w.queue_free()
	game.hud.visible = false
	game.menus.open_status(StatusWindow.TAB_SKILLS)
	await _menu_shot("83_skill_window")


## 보스 전장 「늪턱 구렁」: 둔덕의 거점에서 내려다본 구렁, 잠든 보스의 거품, 깨어난 보스와 보스 체력바, 기절한 보스
func _boss_shots() -> void:
	only = ""
	var c := FieldLayout.MAW_CENTER
	var arena := game.field.mire_arena
	await _view("50_maw_overview", MireArena.REST_SPOT + Vector2(-4, 0), c, 11.0, -14.0)
	await _view("51_maw_inside_dusk", c + Vector2(20, -12), c, 18.6, -4.0)
	# 깨어난 보스(체력바가 보이게 HUD를 켠다)
	game.hud.visible = true
	await _view("52_maw_approach", c + Vector2(15, -8), c, 10.5, -6.0)
	var boss := arena.boss
	if boss == null:
		return
	boss.awaken(game.player)
	for i in 50:
		await get_tree().physics_frame
	await _shot("53_maw_roar")
	for i in 90:
		await get_tree().physics_frame
		game.player.stats.hp = game.player.stats.max_hp
	await _shot("54_maw_fight")
	boss._apply_damage(boss.data.max_hp * 0.4, null, Hurtbox.Zone.NORMAL)
	if boss._attack:
		boss._end_attack(false)
	boss._state_timer = 6.0
	boss._set_state(Enemy.State.STUNNED)
	var head := boss.rig().bone_global_position(&"head")
	var eye := Vector2(head.x, head.z) + Vector2(boss.global_basis.z.x, boss.global_basis.z.z) * -5.0 \
		+ Vector2(boss.global_basis.x.x, boss.global_basis.x.z) * 2.5
	var pl := game.player
	pl.global_position = game.field.terrain.point_at(eye) + Vector3.UP * 0.05
	var d := head - pl.global_position
	pl.yaw = atan2(-d.x, -d.z)
	pl.pitch = deg_to_rad(-8.0)
	pl.reset_physics_interpolation()
	for i in 40:
		await get_tree().physics_frame
	await _shot("55_maw_stunned_throat")


# --- 2지역 세디아(--only=desert, 몇 장만: --only=desert:91_,96_) ---

## 늪턱 구렁을 쓰러뜨린 캐릭터로 시작해 구렁의 포탈을 보고, 세디아로 건너가 도착 지점·선인장 괴물·독전갈·
## 습힝킁승의 퀴즈·스핑크스의 뜰과 「퀴즈타임」 화면·지도를 찍는다.
func _desert_shots() -> void:
	only = only.substr(7) if only.begins_with("desert:") else ""
	GameState.reset_session()
	GameState.progress.character_name = "하람"
	GameState.record_boss(&"mire_maw", "seen")
	GameState.record_boss(&"mire_maw", "defeated")
	var doc := {"game": {"mode": "field", "state": GameState.to_dict(), "player": {}, "checkpoint": "Supply_maw", "time": 10.0}}
	game = GAME.instantiate()
	game.load_doc = doc
	add_child(game)
	await _frames(10)
	game.menus.close_all()
	game.hud.visible = false
	# 늪턱 구렁의 포탈(깬 캐릭터에게만 보인다)
	var portal := game.field.mire_arena.portal
	if portal and (only == "" or _matches("90_")):
		var c := FieldLayout.MAW_CENTER
		var pp := Vector2(portal.global_position.x, portal.global_position.z)
		await _view("90_maw_portal", c + (c - pp).normalized() * 6.0 + Vector2(3, 0), pp, 11.0, 2.0)
	game.change_region(RegionDB.SEDIA)
	await _frames(20)
	var d := game.desert
	var pl := game.player
	game.hud.visible = true
	var gate := DesertLayout.GATE
	await _dview("91_sedia_arrival", gate + Vector2(-6, 14), DesertLayout.DUNE_SEA, 10.0, 0.0)
	game.hud.visible = false
	await _dview("92_sedia_dunes_noon", DesertLayout.DUNE_SEA + Vector2(-30, 30), DesertLayout.DUNE_SEA + Vector2(20, -20), 13.0, 1.0, 1.5)
	await _dview("93_sedia_dusk_mesas", DesertLayout.MESAS + Vector2(50, 20), DesertLayout.MESAS, 18.7, 2.0, 1.5)
	# 선인장 괴물: 선인장인 척하는 모습과 깨어난 모습
	var cactus := _nearest_species(d, &"needle_cactus", DesertLayout.GATE + Vector2(28, -38))
	if cactus:
		var cp := Vector2(cactus.global_position.x, cactus.global_position.z)
		await _dview("94_cactus_pretending", cp + Vector2(0, 9), cp, 11.0, 4.0)
		game.hud.visible = true
		(cactus as CactusMimic).wake(pl)
		for i in 50:
			await get_tree().physics_frame
			pl.stats.hp = pl.stats.max_hp
		pl.yaw = _yaw_to(pl, cactus.global_position)
		await _frames(6)
		await _shot("95_cactus_awake")
		game.hud.visible = false
	await _dview("96_cactus_valley", DesertLayout.CACTUS_VALLEY + Vector2(-30, 26), DesertLayout.CACTUS_VALLEY, 15.0, 3.0, 1.0)
	# 독전갈(바위 대지)
	game.hud.visible = true
	var sp := DesertLayout.MESAS + Vector2(30, 30)
	await _dview("97_scorpion", sp, sp + Vector2(0, -8), 11.0, -8.0)
	var scorp := _spawn_near(d, &"venom_scorpion", pl, 5.0)
	for i in 30:
		await get_tree().physics_frame
	scorp.alert(pl)
	for i in 40:
		await get_tree().physics_frame
		pl.stats.hp = pl.stats.max_hp
	pl.yaw = _yaw_to(pl, scorp.global_position)
	pl.pitch = deg_to_rad(-14.0)
	await _frames(4)
	await _shot("97_scorpion")
	scorp.queue_free()
	# 습힝킁승의 퀴즈
	var tp := DesertLayout.RUINS + Vector2(-16, 18)
	await _dview("98_baby_sphinx_quiz", tp, DesertLayout.RUINS, 10.5, -6.0)
	var baby := _spawn_near(d, &"baby_sphinx", pl, 4.5) as BabySphinx
	for i in 20:
		await get_tree().physics_frame
	baby.alert(pl)
	for i in 300:
		await get_tree().physics_frame
		pl.stats.hp = pl.stats.max_hp
		if pl.is_answering_quiz():
			break
	pl.yaw = _yaw_to(pl, baby.global_position)
	pl.pitch = deg_to_rad(-10.0)
	await _frames(8)
	await _shot("98_baby_sphinx_quiz")
	if pl.is_answering_quiz():
		pl.answer_quiz(pl.quiz.problem.answer_index)
	await _frames(4)
	baby.queue_free()
	# 스핑크스의 뜰과 퀴즈타임
	game.hud.visible = false
	var sc := DesertLayout.SPHINX_CENTER
	await _dview("99_sphinx_court", DesertLayout.SPHINX_REST + Vector2(-6, 0), sc, 16.0, -6.0, 1.0)
	game.hud.visible = true
	var arena := d.arena
	pl.global_position = d.terrain.point_at(sc + Vector2(3, 14)) + Vector3.UP * 0.1
	pl.reset_physics_interpolation()
	for i in 40:
		await get_tree().physics_frame
		pl.stats.hp = pl.stats.max_hp
	if arena.boss:
		arena.boss._quiz_clock = Sphinx.QUIZ_INTERVAL
		for i in 600:
			await get_tree().physics_frame
			pl.stats.hp = pl.stats.max_hp
			if pl.is_answering_quiz():
				break
		pl.yaw = _yaw_to(pl, arena.boss.global_position)
		pl.pitch = deg_to_rad(4.0)
		await _frames(8)
		await _shot("100_sphinx_quiz_time")
		if pl.is_answering_quiz():
			pl.answer_quiz(pl.quiz.problem.answer_index)
		for i in 30:
			await get_tree().physics_frame
			pl.stats.hp = pl.stats.max_hp
		await _shot("101_sphinx_dazed")
	# 지도
	for i in 30:
		var t := float(i) / 29.0
		var idx := t * (DesertLayout.PATH.size() - 1)
		var a := DesertLayout.PATH[int(floor(idx))]
		var b := DesertLayout.PATH[mini(int(floor(idx)) + 1, DesertLayout.PATH.size() - 1)]
		GameState.reveal_map(a.lerp(b, idx - floor(idx)), DesertWorld.MAP_REVEAL_RADIUS)
	for area in [&"sedia_gate", &"dune_sea", &"sphinx_court"]:
		if not GameState.discovered_areas.has(area):
			GameState.discovered_areas.append(area)
	game.menus.open_status(StatusWindow.TAB_MAP)
	await _menu_shot("102_sedia_map")


## 세디아에서 p(x, z)에 서서 target(x, z)을 바라본다.
func _dview(shot_name: String, p: Vector2, target: Vector2, hour: float, pitch_deg: float = 0.0, lift: float = 0.0) -> void:
	if only != "" and not _matches(shot_name):
		return
	var d := game.desert
	d.day_night.advance_to(hour)
	var pl := game.player
	pl.global_position = d.terrain.point_at(p) + Vector3.UP * (0.05 + lift)
	pl.velocity = Vector3.ZERO
	var dir := Vector3(target.x, 0, target.y) - Vector3(p.x, 0, p.y)
	pl.yaw = atan2(-dir.x, -dir.z)
	pl.pitch = deg_to_rad(pitch_deg)
	pl.reset_physics_interpolation()
	await _frames(12)
	await _shot(shot_name)


func _yaw_to(pl: Player, at: Vector3) -> float:
	var dir := at - pl.global_position
	return atan2(-dir.x, -dir.z)


func _nearest_species(d: DesertWorld, id: StringName, near: Vector2) -> Enemy:
	var best: Enemy = null
	var best_d := INF
	for g in d.encounters_node.groups:
		for e in g.members:
			if is_instance_valid(e) and e.data.id == id:
				var dist := Vector2(e.global_position.x, e.global_position.z).distance_to(near)
				if dist < best_d:
					best_d = dist
					best = e
	return best


## 플레이어 앞 distance m에 그 종을 세운다.
func _spawn_near(d: DesertWorld, id: StringName, pl: Player, distance: float) -> Enemy:
	var e := EnemyBody.create(id)
	var fwd := pl.look_basis() * Vector3.FORWARD
	var at := pl.global_position + Vector3(fwd.x, 0.0, fwd.z).normalized() * distance
	d.add_child(e)
	e.global_position = d.terrain.point_at(Vector2(at.x, at.z)) + Vector3.UP * 0.1
	var back := pl.global_position - e.global_position
	e.rotation.y = atan2(-back.x, -back.z)
	e.reset_physics_interpolation()
	return e
