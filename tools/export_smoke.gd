extends Node
## 내보낸 빌드 점검. 배포용 엔진으로 모든 스크립트·장면·리소스를 불러오고, 실제 게임을 잠깐 자동으로 돌린다.
##   tools/export.sh 가 Linux 빌드를 만든 뒤 실행한다:
##   build/smoke/FirstLightingSmoke.x86_64 --headless --fixed-fps 60 res://tools/export_smoke.tscn
## 편집기·테스트에서는 통과해도 배포용 엔진에서만 실패하는 코드를 잡기 위한 것이다.
## (예: 노드가 자기 자신을 free()로 지우는 코드는 배포용 엔진에서 컴파일 에러가 난다)
## Linux 점검 빌드에만 포함되고 Windows 배포본에는 들어가지 않는다.
## 불러오기 점검 전에 컴파일되지 않도록 게임 클래스를 이름으로 직접 참조하지 않는다.

const SIM_FRAMES := 60 * 25
const LOAD_ROOTS := ["res://src", "res://data", "res://assets"]


class ErrorCatcher extends Logger:
	var _mutex := Mutex.new()
	var errors: Array[String] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var text := rationale if rationale != "" else code
		_mutex.lock()
		errors.append("%s (%s:%d %s)" % [text, file, line, function])
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


var _catcher := ErrorCatcher.new()
var _failures: Array[String] = []


func _ready() -> void:
	OS.add_logger(_catcher)
	_run.call_deferred()


func _run() -> void:
	var counts := {"scripts": 0, "resources": 0}
	for root_dir in LOAD_ROOTS:
		_load_all(root_dir, counts)
	print("불러오기: 스크립트 %d개, 리소스 %d개" % [counts.scripts, counts.resources])

	var title: Node = (load("res://src/ui/menus/title_screen.tscn") as PackedScene).instantiate()
	add_child(title)
	await _frames(10)
	title.queue_free()
	await _frames(2)

	var stats := await _play_game()
	print("자동 플레이 %d초: 처치 %d, 사망 %d" % [SIM_FRAMES / 60, stats.kills, stats.deaths])
	if stats.kills == 0:
		_failures.append("자동 플레이에서 적을 한 마리도 처치하지 못했습니다")
	await _play_field()

	for e in _catcher.errors:
		_failures.append("엔진·스크립트 에러: " + e)
	if _failures.is_empty():
		print("내보낸 빌드 점검 통과")
		get_tree().quit(0)
	else:
		for f in _failures:
			printerr("실패: ", f)
		get_tree().quit(1)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _load_all(dir: String, counts: Dictionary) -> void:
	for entry in ResourceLoader.list_directory(dir):
		var path := dir.path_join(entry)
		if entry.ends_with("/"):
			_load_all(path.trim_suffix("/"), counts)
			continue
		var ext := entry.get_extension()
		if ext == "gd":
			var script := load(path) as GDScript
			if script == null or not script.can_instantiate() and not script.is_abstract():
				_failures.append("스크립트를 불러오지 못함: " + path)
			counts.scripts += 1
		elif ext in ["tscn", "tres", "gdshader", "woff2", "svg"]:
			if load(path) == null:
				_failures.append("리소스를 불러오지 못함: " + path)
			counts.resources += 1


## 실제 게임 장면을 띄우고 무기·스킬·근접·소모품·회피·메뉴를 섞어 쓰는 간단한 자동 조작.
func _play_game() -> Dictionary:
	var game: Node = (load("res://src/main/game.tscn") as PackedScene).instantiate()
	game.mode = 1  # 훈련장(자동 교전에 시험 단말기의 무리 부르기를 쓴다)
	add_child(game)
	await _frames(6)
	var p: Node3D = game.player
	var game_state: Node = get_node("/root/GameState")
	var events: Node = get_node("/root/GameEvents")
	game_state.complete_all_analysis()
	var stats := {"kills": 0, "deaths": 0}
	events.enemy_killed.connect(func(_e: Node) -> void: stats.kills += 1)
	p.died.connect(func() -> void: stats.deaths += 1)
	p.global_position = Vector3(0, 0, 26)
	p.reset_physics_interpolation()
	var waves: Array[StringName] = [&"rabbits", &"charger", &"spitters", &"mixed"]
	for f in SIM_FRAMES:
		if f % 240 == 0 and game.arena.active_test_count() < 3:
			game.arena.spawn_test_wave(waves[(f / 240) % waves.size()])
		if p.alive:
			var target := _nearest_enemy(p)
			if target:
				var aim_point: Vector3 = target.global_position + Vector3.UP * float(target.eye_height) * 0.8
				var dir: Vector3 = aim_point - (p.get_eye_position() as Vector3)
				p.yaw = atan2(-dir.x, -dir.z)
				p.pitch = atan2(dir.y, Vector2(dir.x, dir.z).length())
				if p.global_position.distance_to(target.global_position) < 2.5 and f % 40 == 0:
					p.weapons.try_quick_melee()
				elif f % 5 == 0:
					p.weapons.press_trigger()
			if f % 17 == 0:
				p.weapons.release_trigger()
			if f % 300 == 150:
				p.weapons.cycle(1)
			if f % 240 == 120:
				p.stats.add_resonance(40.0)
				p.skills.cast_slot((f / 240) % 4)
			if f % 400 == 200:
				p.skills.cast_heal()
			if f % 350 == 30:
				p.try_dodge()
		if f == SIM_FRAMES / 2:
			game.menus.open_pause()
			game.menus.pause_menu.settings_requested.emit()
			await _frames(3)
			game.menus.close_all()
			game._open_test_terminal(p)
			await _frames(3)
			game.menus.close_all()
		await get_tree().physics_frame
	game.queue_free()
	await _frames(2)
	return stats


## 필드: 주민 대화·시설 메뉴·공명 장치 창·몬스터 스킬 전부·피의 단검 합치기를 배포용 엔진으로 한 번씩 거친다.
func _play_field() -> void:
	var game: Node = (load("res://src/main/game.tscn") as PackedScene).instantiate()
	game.mode = 0  # 필드
	add_child(game)
	await _frames(10)
	var field: Node = game.field
	var p: Node3D = game.player
	var game_state: Node = get_node("/root/GameState")
	for id in field.npcs:
		game.services.talk(field.npcs[id])
		await _frames(2)
		game.menus.close_all()
	var merchant: Node = field.npcs[&"merchant"]
	game.services.open_shop(merchant)
	game.services.open_sell(merchant)
	game.services.open_upgrade(field.npcs[&"smith"])
	await _frames(2)
	game.menus.close_all()
	game.open_rest_menu(p, field.supply_point_by_name("Supply_inn"))
	await _frames(2)
	game.menus.close_all()
	for tab in 7:
		game.menus.open_status(tab)
		await _frames(2)
	game.menus.close_all()
	# 몬스터 스킬: 모든 분석을 마치고 스킬마다 한 번씩 시전한다(끌어올 적이 없는 등 쓸 수 없는 스킬은 건너뛴다).
	game_state.complete_all_analysis()
	var cast := 0
	for sid: StringName in game_state.unlocked_skills:
		game_state.assign_skill(sid, 0)
		p.skills.reset_cooldowns()
		p.stats.add_resonance(100.0)
		if p.skills.cast_slot(0):
			cast += 1
		await _frames(30)
	# 드롭 무기: 주운 무기는 가방으로 가고, 피의 단검 두 자루를 차례로 주우면 쌍검으로 합쳐진다.
	var item_script: GDScript = load("res://src/core/data/weapon_item.gd")
	var pickup_script: GDScript = load("res://src/world/pickups/weapon_pickup.gd")
	for i in 2:
		var pk: Node = pickup_script.drop(p, item_script.create(&"blood_dagger"), p.global_position + Vector3(1.2, 0, 0))
		await _frames(2)
		if pk:
			pk.interact(p)
		await _frames(2)
	var twin: bool = game_state.melee_weapon == &"blood_dagger_twin"
	for it: Object in game_state.bag:
		if it.get("base_id") == &"blood_dagger_twin":
			twin = true
	if not twin:
		_failures.append("피의 단검 두 자루가 합쳐지지 않았습니다")
	elif cast < 8:
		_failures.append("몬스터 스킬을 %d종밖에 시전하지 못했습니다" % cast)
	else:
		print("필드 점검: 주민 %d명, 몬스터 스킬 %d종 시전, 피의 단검 합치기" % [field.npcs.size(), cast])
	# 2지역 세디아: 늪턱 구렁을 쓰러뜨린 캐릭터로 포탈을 타고 건너가, 대피라미드 안 미로를 지나
	# 보물상자 방의 미믹(철창)과 스핑크스의 방(소환 → 결계 → 퀴즈타임)을 거친다.
	game_state.record_boss(&"mire_maw", "defeated")
	game.change_region(&"sedia")
	await _frames(30)
	var desert: Node = game.desert
	if desert == null:
		_failures.append("세디아로 옮기지 못했습니다")
	else:
		for tab in 7:
			game.menus.open_status(tab)
			await _frames(2)
		game.menus.close_all()
		if desert.get("pyramid") == null:
			_failures.append("세디아에 대피라미드가 없습니다")
		else:
			# 피라미드 입구 문으로 들어간다.
			var door: Node = desert.pyramid.door
			if not game.use_portal(p, door):
				_failures.append("피라미드 입구 문을 탈 수 없습니다")
			await _frames(30)
	var pyramid: Node = game.pyramid
	if pyramid == null:
		_failures.append("대피라미드 안으로 들어가지 못했습니다")
	else:
		game.menus.open_status(1)
		await _frames(3)
		game.menus.close_all()
		# 보물상자 방: 다가가면 미믹이 깨어나 문이 잠기고, 쓰러뜨리면 열린다.
		var room: Node = pyramid.rooms[0]
		for i in 10:
			await _frames(1)
			if room.mimic:
				break
		var locked_ok := false
		if room.mimic:
			var inside: Vector3 = room.door_center - room.door_normal * 3.0
			var to_chest: Vector3 = (room.mimic.global_position - inside).normalized()
			p.global_position = room.mimic.global_position - to_chest * 2.4 + Vector3.UP * 0.2
			p.reset_physics_interpolation()
			for i in 20:
				await _frames(1)
				p.stats.hp = p.stats.max_hp
			var was_locked: bool = room.is_locked
			room.mimic.call("_apply_damage", float(room.mimic.hp) + 10.0, null, 0)
			for i in 6:
				await _frames(1)
			locked_ok = was_locked and not room.is_locked
		if not locked_ok:
			_failures.append("보물상자 방의 철창이 잠기고 열리지 않았습니다")
		# 스핑크스의 방
		var arena: Node = pyramid.arena
		var rect: Rect2 = arena.rect
		p.global_position = Vector3(rect.get_center().x, 0.2, rect.end.y - 6.0)
		p.reset_physics_interpolation()
		var answered := false
		var guarded_seen := false
		if arena.boss:
			for i in 240:
				await _frames(1)
				p.stats.hp = p.stats.max_hp
				if arena.boss.guarded:
					guarded_seen = true
					break
			arena.boss._quiz_clock = 30.0
			for m: Node in arena.boss.minions:
				if is_instance_valid(m):
					m.call("_apply_damage", float(m.hp) + 10.0, null, 0)
			for i in 400:
				await _frames(1)
				p.stats.hp = p.stats.max_hp
				if p.is_answering_quiz():
					game.hud.quiz_panel.choose(p.quiz.problem.answer_index)
					answered = true
					break
		if not guarded_seen:
			_failures.append("스핑크스가 소환수를 부르지 않았습니다")
		elif not answered:
			_failures.append("스핑크스의 퀴즈타임이 열리지 않았습니다")
		else:
			print("세디아 점검: 지역 이동, 공명 장치 창, 대피라미드(미믹 철창·소환 결계·퀴즈타임)")
		await _check_jungle(game, p)
	game.queue_free()
	await _frames(2)


## 3지역 써디 정글: 스핑크스를 쓰러뜨린 캐릭터로 스핑크스의 방의 정글 포탈을 타고 건너가,
## 공명 장치 창을 거치고 「동물의 왕-국」(Lv 50)이 밀림의 생물 여덟 종을 Lv 50으로 부르는지,
## 부른 것이 남아 있는 동안 방벽이 피해를 0으로 막고 다 쓰러뜨리면 풀리는지 본다.
func _check_jungle(game: Node, p: Node3D) -> void:
	var game_state: Node = get_node("/root/GameState")
	game_state.record_boss(&"sphinx", "defeated")
	var portal: Node = game.pyramid.get("jungle_portal") if game.pyramid else null
	if portal == null or not game.use_portal(p, portal):
		_failures.append("스핑크스의 방의 정글 포탈을 탈 수 없습니다")
		game.change_region(&"jungle")
	await _frames(30)
	var jungle: Node = game.get("jungle")
	if jungle == null:
		_failures.append("정글로 옮기지 못했습니다")
		return
	p = game.player
	for tab in 7:
		game.menus.open_status(tab)
		await _frames(2)
	game.menus.close_all()
	var arena: Node = jungle.arena
	p.global_position = arena.center + Vector3(0, 0.5, 14.0)
	p.reset_physics_interpolation()
	var species := {}
	for i in 300:
		await _frames(1)
		p.stats.hp = p.stats.max_hp
		if arena.boss and arena.boss.minions_alive() > 0:
			for m: Node in arena.boss.minions:
				species[m.get("data").id] = true
			break
	if jungle.region_name() != "써디 정글":
		_failures.append("3지역 이름이 「써디 정글」이 아닙니다(%s)" % jungle.region_name())
	if species.size() != 8:
		_failures.append("「동물의 왕-국」이 밀림의 생물 여덟 종을 부르지 않았습니다(%d종)" % species.size())
		return
	var boss: Node = arena.boss
	for m: Node in boss.minions:
		if int(m.get("data").level) != 50 or int(boss.get("data").level) != 50:
			_failures.append("「동물의 왕-국」과 부른 것이 Lv 50이 아닙니다(%s Lv %d)" % [m.get("data").id, m.get("data").level])
			break
	var hp_before := float(boss.hp)
	boss.call("_apply_damage", 500.0, null, 0)
	if not boss.guarded or float(boss.hp) != hp_before:
		_failures.append("부른 것이 남아 있는데 방벽이 피해를 막지 않았습니다")
	for m: Node in boss.minions.duplicate():
		if is_instance_valid(m) and m.is_alive():
			m.call("_apply_damage", float(m.hp) * 100.0 + 100.0, null, 0)
	await _frames(4)
	boss.call("_apply_damage", 100.0, null, 0)
	if boss.guarded or float(boss.hp) >= hp_before:
		_failures.append("부른 것을 다 쓰러뜨렸는데 방벽이 풀리지 않았습니다")
	else:
		arena.reset_fight()
		await _frames(4)
		print("정글 점검: 써디 정글 포탈, 공명 장치 창, 「동물의 왕-국」의 소환(%d종, Lv 50)과 방벽" % species.size())
	await _check_city(game)


## 4지역 포르스 시티: 「동물의 왕-국」을 쓰러뜨린 캐릭터로 짐승왕의 광장의 시티 포탈을 타고 건너가, 공명 장치 창을 거치고
## 홀로그램 마을(대장간·금전점)을 확인한 뒤 기계성 성문으로 들어가, 꺼지는 바닥이 밟은 플레이어를 가두는지,
## 화살 함정이 쏘는지, 「파멸된 로봇」이 공격하지 않고 로봇을 부르며 부른 것이 남아 있으면 방벽이 피해를 막는지 본다.
func _check_city(game: Node) -> void:
	var game_state: Node = get_node("/root/GameState")
	game_state.record_boss(&"beast_kingdom", "defeated")
	var jungle: Node = game.get("jungle")
	var portal: Node = jungle.get("city_portal") if jungle else null
	if portal == null or not game.use_portal(game.player, portal):
		_failures.append("짐승왕의 광장의 시티 포탈을 탈 수 없습니다")
		game.change_region(&"city")
	await _frames(30)
	var city: Node = game.get("city")
	if city == null:
		_failures.append("포르스 시티로 옮기지 못했습니다")
		return
	var p: Node3D = game.player
	for tab in 7:
		game.menus.open_status(tab)
		await _frames(2)
	game.menus.close_all()
	if city.region_name() != "포르스 시티":
		_failures.append("4지역 이름이 「포르스 시티」가 아닙니다(%s)" % city.region_name())
	var village: Node = city.get("village")
	if village == null or village.npc_for(&"forge") == null or village.npc_for(&"changer") == null:
		_failures.append("홀로그램 마을에 대장간·금전점이 없습니다")
	game.change_region(&"city_citadel")
	await _frames(30)
	var citadel: Node = game.get("citadel")
	if citadel == null:
		_failures.append("기계성 안으로 들어가지 못했습니다")
		return
	p = game.player
	# 꺼지는 바닥: 밟은 플레이어가 갇혀 쓰러진다.
	var trap: Node3D = citadel.fall_traps[0]
	p.global_position = trap.global_position + Vector3.UP * 0.3
	p.reset_physics_interpolation()
	for i in 120:
		await _frames(1)
		if not p.alive:
			break
	if p.alive or int(trap.catch_count) != 1:
		_failures.append("꺼지는 바닥이 플레이어를 가두지 않았습니다")
	for i in 60 * 5:
		await _frames(1)
		if p.alive:
			break
	var arrow: Node = citadel.arrow_traps[0]
	if int(arrow.fire()) < 3:
		_failures.append("화살 함정이 여러 발을 쏘지 않았습니다")
	var arena: Node = citadel.arena
	p.global_position = arena.center + Vector3(0, 0.3, 8.0)
	p.reset_physics_interpolation()
	var boss: Node = null
	for i in 400:
		await _frames(1)
		p.stats.hp = p.stats.max_hp
		boss = arena.boss
		if boss and int(boss.minions_alive()) > 0:
			break
	if boss == null or int(boss.minions_alive()) == 0:
		_failures.append("「파멸된 로봇」이 로봇을 부르지 않았습니다")
		return
	if not arena.is_gate_locked():
		_failures.append("왕좌의 방 철창이 잠기지 않았습니다")
	var hp_before := float(boss.hp)
	boss.call("_apply_damage", 500.0, null, 0)
	if not boss.guarded or float(boss.hp) != hp_before:
		_failures.append("부른 로봇이 남아 있는데 방벽이 피해를 막지 않았습니다")
	arena.reset_fight()
	await _frames(4)
	print("포르스 시티 점검: 시티 포탈, 공명 장치 창, 홀로그램 마을, 기계성(꺼지는 바닥·화살 함정), 「파멸된 로봇」의 소환과 방벽")
	await _check_parego(game)


## 5지역 파레고: 「파멸된 로봇」을 쓰러뜨린 캐릭터로 왕좌의 방의 파레고 포탈을 타고 건너가, 공명 장치 창을 거치고
## 블록 마을(대장간·금전점)을 확인한 뒤 블록성 안뜰로 들어가, 보스 「거대 렉오」(Lv 109)가 깨어나 성문이 잠기는지,
## 때리면 몸의 블록이 떨어져 꼬마 블록이(Lv 109, 상한 6)로 깨어나는지, 큰 한 방으로 단계를 건너뛰지 못하는지,
## 싸움이 처음으로 돌아가면 블록이 다시 붙는지 본다.
func _check_parego(game: Node) -> void:
	var game_state: Node = get_node("/root/GameState")
	game_state.record_boss(&"ruined_robot", "defeated")
	var citadel: Node = game.get("citadel")
	var portal: Node = citadel.get("parego_portal") if citadel else null
	if portal == null or not game.use_portal(game.player, portal):
		_failures.append("왕좌의 방의 파레고 포탈을 탈 수 없습니다")
		game.change_region(&"parego")
	await _frames(30)
	var pg: Node = game.get("parego")
	if pg == null:
		_failures.append("파레고로 옮기지 못했습니다")
		return
	var p: Node3D = game.player
	for tab in 7:
		game.menus.open_status(tab)
		await _frames(2)
	game.menus.close_all()
	if pg.region_name() != "파레고":
		_failures.append("5지역 이름이 「파레고」가 아닙니다(%s)" % pg.region_name())
	var village: Node = pg.get("village")
	if village == null or village.npc_for(&"forge") == null or village.npc_for(&"changer") == null:
		_failures.append("블록 마을에 대장간·금전점이 없습니다")
	var arena: Node = pg.get("arena")
	if arena == null or arena.boss == null:
		_failures.append("블록성에 보스 「거대 렉오」가 없습니다")
		return
	var boss: Node = arena.boss
	if pg.boss_marker() == Vector2.INF:
		_failures.append("파레고에 보스 해골 표식이 없습니다")
	p.global_position = arena.center + Vector3(0, 0.3, 18.0)
	p.reset_physics_interpolation()
	for i in 120:
		await _frames(1)
		p.stats.hp = p.stats.max_hp
		if arena.fighting:
			break
	if not arena.fighting:
		_failures.append("블록성 안뜰에 들어가도 「거대 렉오」와의 싸움이 시작되지 않았습니다")
		return
	if not arena.is_gate_locked():
		_failures.append("블록성 성문이 잠기지 않았습니다")
	if int(boss.get("data").level) != 109:
		_failures.append("「거대 렉오」가 Lv 109가 아닙니다(Lv %d)" % boss.get("data").level)
	var max_hp := float(boss.get("data").max_hp)
	boss.call("_apply_damage", max_hp * 0.06, null, 0)
	if int(boss.armor_left()) >= 24:
		_failures.append("「거대 렉오」를 때려도 몸의 블록이 떨어지지 않았습니다")
	boss.call("finish_falling")
	await _frames(2)
	var minions: Array = boss.call("alive_minions")
	if minions.is_empty() or int(minions[0].get("data").level) != 109:
		_failures.append("떨어진 블록이 Lv 109 꼬마 블록이로 깨어나지 않았습니다")
	boss.call("_apply_damage", max_hp * 50.0, null, 0)
	if not boss.is_alive() or absf(float(boss.health_ratio()) - 0.65) > 0.01:
		_failures.append("큰 한 방에 「거대 렉오」의 단계를 건너뛰었습니다(체력 %.2f)" % float(boss.health_ratio()))
	boss.call("finish_falling")
	await _frames(2)
	if int(boss.minions_alive()) > 6:
		_failures.append("「거대 렉오」의 꼬마 블록이가 상한(6)을 넘었습니다(%d)" % boss.minions_alive())
	# 성 밖으로 나가 싸움을 처음으로 되돌린다(안에 있으면 곧바로 다시 깨어난다).
	p.global_position = arena.castle.gate_center + Vector3(0, 0.3, 20.0)
	p.reset_physics_interpolation()
	arena.reset_fight()
	await _frames(4)
	if int(boss.armor_left()) != 24 or int(boss.minions_alive()) != 0 or arena.is_gate_locked():
		_failures.append("싸움이 처음으로 돌아갔는데 블록·꼬마·성문이 되돌아가지 않았습니다")
	else:
		print("파레고 점검: 파레고 포탈, 공명 장치 창, 블록 마을, 블록성(성문 잠김), 「거대 렉오」의 블록 떨어짐·꼬마 상한·단계 문턱·되돌리기")
	await _check_sikcity(game)


## 6지역 식시티: 「거대 렉오」를 쓰러뜨린 캐릭터로 블록성 안뜰의 식시티 포탈을 타고 건너가, 공명 장치 창을 거치고
## 움집 마을(대장간·금전점)을 확인한 뒤 고인돌 제단 싸움터로 들어가, 부하 보스 「추장추장 고~추장」(Lv 140)이 깨어나 문이 잠기는지,
## 큰 한 방으로 필살기(체력 절반)를 건너뛰지 못하는지, 고추장을 먹으면 공격력 +75%·공격속도 +25%·이동속도와 박치기 +30%가 되는지,
## 고~추장이 쓰러지면 고추장 무기가 떨어지고 그것을 가방에 넣으면 바닥이 꺼져(유령 연출) 제단 밑 「식#@싯2347..?티」로 떨어지는지,
## 공룡이 Lv 130~135인지, 둥지의 진짜 보스 「고추장고추장 초~고추장」(Lv 150)과 싸움이 시작되고 처음으로 돌아가는지 본다.
func _check_sikcity(game: Node) -> void:
	var game_state: Node = get_node("/root/GameState")
	game_state.record_boss(&"giant_reko", "defeated")
	# 고인돌 제단은 Lv 120부터 열린다.
	game_state.progress.level = maxi(int(game_state.progress.level), 120)
	var pg: Node = game.get("parego")
	var portal: Node = pg.get("sik_portal") if pg else null
	if portal == null or not game.use_portal(game.player, portal):
		_failures.append("블록성 안뜰의 식시티 포탈을 탈 수 없습니다")
		game.change_region(&"sikcity")
	await _frames(30)
	var sk: Node = game.get("sikcity")
	if sk == null:
		_failures.append("식시티로 옮기지 못했습니다")
		return
	var p: Node3D = game.player
	for tab in 7:
		game.menus.open_status(tab)
		await _frames(2)
	game.menus.close_all()
	if sk.region_name() != "식시티":
		_failures.append("6지역 이름이 「식시티」가 아닙니다(%s)" % sk.region_name())
	var village: Node = sk.get("village")
	if village == null or village.npc_for(&"forge") == null or village.npc_for(&"changer") == null:
		_failures.append("움집 마을에 대장간·금전점이 없습니다")
	var arena: Node = sk.get("arena")
	if arena == null or arena.chief == null:
		_failures.append("고인돌 제단에 「추장추장 고~추장」이 없습니다")
		return
	if sk.boss_marker() == Vector2.INF:
		_failures.append("식시티에 보스 해골 표식이 없습니다")
	var chief: Node = arena.chief
	p.global_position = arena.center + Vector3(0, 0.3, 20.0)
	p.reset_physics_interpolation()
	for i in 120:
		await _frames(1)
		p.stats.hp = p.stats.max_hp
		if arena.fighting:
			break
	if not arena.fighting:
		_failures.append("고인돌 제단에 들어가도 싸움이 시작되지 않았습니다")
		return
	if not arena.is_gate_locked():
		_failures.append("고인돌 제단 문이 잠기지 않았습니다")
	if int(chief.get("data").level) != 140:
		_failures.append("「추장추장 고~추장」이 Lv 140이 아닙니다(Lv %d)" % chief.get("data").level)
	var max_hp := float(chief.get("data").max_hp)
	chief.call("_apply_damage", max_hp * 50.0, null, 0)
	if not chief.is_alive() or absf(float(chief.health_ratio()) - 0.5) > 0.01:
		_failures.append("큰 한 방에 고~추장의 필살기를 건너뛰었습니다(체력 %.2f)" % float(chief.health_ratio()))
	for i in 600:
		await _frames(1)
		p.stats.hp = p.stats.max_hp
		if p.global_position.distance_to(arena.center) > 26.0:
			p.global_position = arena.center + Vector3(0, 0.3, 20.0)
			p.reset_physics_interpolation()
		if chief.get("enraged"):
			break
	if not chief.get("enraged"):
		_failures.append("고~추장이 고추장을 먹지 않았습니다(필살기)")
	elif absf(float(chief.attack_mult()) - 1.75) > 0.001 or absf(float(chief.attack_speed_mult()) - 1.25) > 0.001 \
			or absf(float(chief.move_mult()) - 1.3) > 0.001 or absf(float(chief.headbutt_mult()) - 1.3) > 0.001:
		_failures.append("고~추장 필살기 수치가 틀립니다")
	chief.set("feast_started", true)
	chief.call("_apply_damage", max_hp * 2.0, null, 0)
	await _frames(3)
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		if e.get("data") != null and e.get("data").id == &"cho_gochujang":
			_failures.append("고~추장이 쓰러진 뒤 초~고추장이 고인돌 위에 나왔습니다(새 흐름에서는 제단 밑에 있다)")
	var lure: Node = arena.get("lure")
	if lure == null or lure.get("item") == null or lure.get("item").custom_name != "고추장 항아리 산탄총":
		_failures.append("고~추장이 쓰러진 자리에 「고추장 항아리 산탄총」이 없습니다")
		return
	if arena.is_gate_locked():
		_failures.append("고~추장이 쓰러졌는데 문이 잠겨 있습니다")
	# 고추장 무기를 가방에 넣으면 바닥이 꺼지고(유령 연출) 제단 밑 「식#@싯2347..?티」로 떨어진다.
	lure.interact(p)
	if not game.is_story_playing():
		_failures.append("고추장 무기를 가방에 넣었는데 바닥이 꺼지지 않았습니다")
		return
	var deep: Node = null
	for i in 600:
		await _frames(1)
		deep = game.get("sikdeep")
		if deep != null and not game.is_story_playing():
			break
	if deep == null:
		_failures.append("유령 연출 뒤 제단 밑 지역으로 떨어지지 않았습니다")
		return
	if game_state.owns_named("고추장 항아리 산탄총"):
		_failures.append("유령이 고추장 무기를 가져가지 않았습니다")
	if not game_state.story_flag(&"gochu_ghost_seen"):
		_failures.append("유령 연출을 본 것이 남지 않았습니다")
	if deep.region_name() != "식#@싯2347..?티":
		_failures.append("제단 밑 지역 이름이 사장님이 지은 이름이 아닙니다(%s)" % deep.region_name())
	if not p.input_enabled:
		_failures.append("연출이 끝났는데 조작이 막혀 있습니다")
	await _frames(20)
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		var d: Resource = e.get("data")
		if d == null or d.id == &"cho_gochujang":
			continue
		if d.level < 130 or d.level > 135:
			_failures.append("제단 밑 공룡 %s가 Lv 130~135가 아닙니다(Lv %d)" % [d.id, d.level])
	var den: Node = deep.get("arena")
	var cho: Node = den.get("boss") if den else null
	if cho == null or int(cho.get("data").level) != 150 or absf(float(cho.get("data").max_hp) - 500000.0) > 0.5:
		_failures.append("제단 밑 둥지에 「고추장고추장 초~고추장」(Lv 150, 체력 500,000)이 없습니다")
		return
	if deep.boss_marker() == Vector2.INF:
		_failures.append("제단 밑에서 해골 표식이 초~고추장을 가리키지 않습니다")
	p.global_position = den.center + Vector3(0, 0.3, 12.0)
	p.reset_physics_interpolation()
	for i in 120:
		await _frames(1)
		p.stats.hp = p.stats.max_hp
		if den.fighting:
			break
	if not den.fighting or not den.is_gate_locked():
		_failures.append("둥지에 들어가도 초~고추장과의 싸움이 시작되지 않았거나 문이 잠기지 않았습니다")
	# 처음 잡을 때: 체력을 다 깎으면 유령이 되살린다(체력 600,000 + 스포츠카 3대, 체력 10,000·한 번에 60 — 사장님 배율 EnemyPower).
	cho.set("feast_started", true)
	var big := float(cho.get("data").max_hp) * 2.0
	var dmg_script: GDScript = load("res://src/core/combat/damage_info.gd")
	var hb_script: GDScript = load("res://src/core/combat/hurtbox.gd")
	var gun_kind: int = int((dmg_script.get_script_constant_map()["Kind"] as Dictionary)["GUN"])
	var normal_zone: int = int((hb_script.get_script_constant_map()["Zone"] as Dictionary)["NORMAL"])
	cho.call("_apply_damage", big, dmg_script.call("create", big, gun_kind, p), normal_zone)
	if not cho.is_alive() or not bool(cho.get("reviving")):
		_failures.append("초~고추장을 처음 쓰러뜨렸는데 되살아나기(유령 연출)가 시작되지 않았습니다")
	else:
		for i in 300:
			await _frames(1)
			p.stats.hp = p.stats.max_hp
			if bool(cho.get("revived")) and not bool(p.get("story_lock")):
				break
		var cars: Array = den.get("cars")
		if not bool(cho.get("revived")) or absf(float(cho.get("data").max_hp) - 600000.0) > 0.5 or absf(cho.health_ratio() - 1.0) > 0.001:
			_failures.append("유령이 초~고추장을 체력 600,000으로 되살리지 않았습니다")
		elif int(den.cars_alive()) != 3:
			_failures.append("되살아날 때 스포츠카 3대가 나오지 않았습니다(%d)" % int(den.cars_alive()))
		elif bool(p.get("story_lock")) or not p.input_enabled:
			_failures.append("되살리기 연출이 끝났는데 조작이 막혀 있습니다")
		else:
			for c: Node in cars:
				var cd: Resource = c.get("data")
				if absf(float(cd.max_hp) - 10000.0) > 0.5:
					_failures.append("스포츠카 체력이 10,000이 아닙니다(%s)" % cd.max_hp)
				for a: Resource in cd.attacks:
					if absf(float(a.damage) * float(c.get("damage_mult")) - 60.0) > 0.01:
						_failures.append("스포츠카 공격이 한 번에 60이 아닙니다(%s)" % a.id)
	p.global_position = den.gate_center + Vector3(0, 0.3, 20.0)
	p.reset_physics_interpolation()
	den.reset_fight()
	await _frames(4)
	if den.fighting or den.is_gate_locked() or not cho.is_alive():
		_failures.append("둥지 싸움이 처음으로 돌아가지 않았습니다")
	elif absf(float(cho.get("data").max_hp) - 500000.0) > 0.5 or int(den.cars_alive()) != 0 or not bool(cho.get("revive_armed")):
		_failures.append("둥지 싸움을 되돌렸는데 초~고추장이 500,000·되살아나기 전으로 돌아가지 않았거나 스포츠카가 남았습니다")
	else:
		print("식시티 점검: 식시티 포탈, 공명 장치 창, 움집 마을, 고인돌 제단(문 잠김), 고~추장 필살기 수치·문턱, 고추장 무기 → 꺼지는 바닥·유령,",
			" 제단 밑 공룡 Lv 130~135, 둥지의 초~고추장 싸움(500,000)·유령의 되살리기(600,000·스포츠카 3대)·되돌리기")
	await _check_prison(game, den)
	await _check_bug(game)


## 7지역 세비(감옥): 「초~고추장」을 쓰러뜨린 캐릭터로 둥지의 감옥 포탈을 타고 건너가, 감방에서 눈을 뜨는지(도입),
## 교도관이 Lv 145~180인지, 손전등 불빛 안은 보고 등 뒤 어둠은 못 보는지, 경보가 울리고 지원 교도관이 상한까지만 들어오는지,
## 정문 길에서 경보가 풀리지 않는지, 정문 앞 광장의 「교도관 대표」(Lv 190, 체력 1,000,000)와 싸움이 시작되고 철문이 잠기며
## 처음으로 돌아가는지 본다.
func _check_prison(game: Node, den: Node) -> void:
	var game_state: Node = get_node("/root/GameState")
	game_state.record_boss(&"cho_gochujang", "defeated")
	var portal: Node = den.get("prison_portal") if den else null
	await _frames(3)
	if portal == null or not game.use_portal(game.player, portal):
		_failures.append("둥지의 감옥(세비) 포탈을 탈 수 없습니다")
		game.change_region(&"prison")
	await _frames(30)
	var pr: Node = game.get("prison")
	if pr == null:
		_failures.append("세비(감옥)로 옮기지 못했습니다")
		return
	var p: Node3D = game.player
	if pr.region_name() != "세비":
		_failures.append("7지역 이름이 「세비」가 아닙니다(%s)" % pr.region_name())
	if not bool(pr.is_intro_playing()):
		_failures.append("감옥에 처음 들어왔는데 붙잡혀 깨어나는 도입이 없습니다")
	for tab in 7:
		game.menus.open_status(tab)
		await _frames(2)
	game.menus.close_all()
	var guards: Array = []
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		var d: Resource = e.get("data")
		if d == null or d.id == &"warden_chief":
			continue
		guards.append(e)
		if d.level < 145 or d.level > 180:
			_failures.append("교도관 %s가 Lv 145~180이 아닙니다(Lv %d)" % [d.id, d.level])
	if guards.size() < 8:
		_failures.append("감옥에 교도관이 너무 적습니다(%d)" % guards.size())
	for e: Node in guards:
		e.queue_free()
	await _frames(3)
	# 손전등: 어두운 작업장에서 앞(불빛 안)은 보고 등 뒤는 못 본다.
	var layout: Script = load("res://src/world/prison/prison_layout.gd")
	var dark: Vector2 = layout.call("cell_center", Vector2i(11, 15))
	var g: Node3D = load("res://src/enemies/enemy_body.gd").call("create", &"patrol_guard")
	pr.add_child(g)
	g.global_position = Vector3(dark.x, 0.1, dark.y)
	g.rotation.y = 0.0
	await _frames(3)
	p.global_position = Vector3(dark.x, 0.1, dark.y - 8.0)
	p.reset_physics_interpolation()
	await _frames(2)
	var seen_front := bool(g.can_see(p))
	p.global_position = Vector3(dark.x, 0.1, dark.y + 3.5)
	p.reset_physics_interpolation()
	await _frames(2)
	var seen_back := bool(g.can_see(p))
	if not seen_front or seen_back:
		_failures.append("손전등 시야가 틀립니다(앞 %s, 등 뒤 %s)" % [seen_front, seen_back])
	g.queue_free()
	var alarm: Node = pr.get("alarm")
	alarm.raise(p.global_position, "점검")
	var made := 0
	for i in 12:
		if alarm.reinforce() != null:
			made += 1
	if not alarm.is_active() or made != 3:
		_failures.append("경보·지원 교도관 상한이 틀립니다(울림 %s, 지원 %d)" % [alarm.is_active(), made])
	alarm.calm(true)
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		var d: Resource = e.get("data")
		if d != null and d.id != &"warden_chief":
			e.queue_free()
	await _frames(3)
	# 곧은 정문 길(마지막 달리기, 들어서면 모든 교도관이 뒤에서 몰려온다)
	var road: Vector2 = layout.call("cell_center", Vector2i(7, 8))
	p.global_position = Vector3(road.x, 0.1, road.y)
	p.reset_physics_interpolation()
	await _frames(4)
	if not alarm.is_active() or not bool(alarm.get("forced")):
		_failures.append("정문 길에서 경보가 울리지 않습니다(마지막 달리기)")
	var rush: Node = pr.get("rush")
	if rush == null or not bool(rush.get("triggered")):
		_failures.append("곧은 정문 길에 들어섰는데 전원 추격이 걸리지 않았습니다")
	var arena: Node = pr.get("arena")
	if arena == null or arena.call("active_boss") != null:
		_failures.append("정문 앞 광장에 처음부터 교도관 대표가 서 있습니다(들어가 철문이 닫힌 뒤 나타나야 합니다)")
		return
	if pr.boss_marker() == Vector2.INF:
		_failures.append("감옥에서 해골 표식이 정문 앞 광장을 가리키지 않습니다")
	p.global_position = arena.center + Vector3(0, 0.3, 6.0)
	p.reset_physics_interpolation()
	for i in 480:
		await _frames(1)
		p.stats.hp = p.stats.max_hp
		if arena.fighting:
			break
	var boss: Node = arena.call("active_boss")
	if boss == null or int(boss.get("data").level) != 190 or absf(float(boss.get("data").max_hp) - 1000000.0) > 0.5:
		_failures.append("광장에 들어가 철문이 닫혀도 「교도관 대표」(Lv 190, 체력 1,000,000)가 나타나지 않습니다")
		return
	if not arena.fighting or not arena.is_gate_locked():
		_failures.append("광장에 들어가도 교도관 대표와의 싸움이 시작되지 않았거나 철문이 잠기지 않았습니다")
	if alarm.is_active():
		_failures.append("광장 싸움이 시작됐는데 경보가 그치지 않았습니다")
	for i in 90:
		await _frames(1)
		p.stats.hp = p.stats.max_hp
	var yard: Vector2 = layout.call("cell_center", Vector2i(4, 10))
	p.global_position = Vector3(yard.x, 0.3, yard.y)
	p.reset_physics_interpolation()
	arena.reset_fight()
	await _frames(4)
	if arena.fighting or arena.is_gate_locked() or arena.call("active_boss") != null:
		_failures.append("광장 싸움이 처음으로 돌아가지 않았습니다(대표가 사라지고 철문이 열려야 합니다)")
	else:
		print("세비 점검: 둥지의 감옥 포탈, 감방 도입, 교도관 Lv 145~180, 손전등 시야, 경보·지원 상한, 곧은 정문 길 경보·전원 추격, 철문 연출 뒤 교도관 대표(1,000,000) 싸움·되돌리기")


## 8지역 「에#$이21^티*&!」(사장님이 지은 이름): 「교도관 대표」를 쓰러뜨린 캐릭터로 세비 광장의 포탈을 타고 건너가, 지역 이름이
## 깨진 글자 그대로인지, 몬스터가 Lv 185~215인지, 「오류의 방」에서 보스 「오류」(Lv 230, 체력 1,400,000)와 싸움이 시작되고 철창이
## 잠기는지, 거짓 체력바가 진짜와 다른 값을 보이는지, 버튼 훔치기가 덜 중요한 버튼만 막고 ESC 메뉴에서는 되며 돌아오면 다시 막히는지,
## 싸움이 처음으로 돌아가면 버튼을 돌려주는지 본다.
func _check_bug(game: Node) -> void:
	var game_state: Node = get_node("/root/GameState")
	game_state.record_boss(&"warden_chief", "defeated")
	var pr: Node = game.get("prison")
	var portal: Node = pr.get("bug_portal") if pr else null
	await _frames(3)
	if portal == null or not game.use_portal(game.player, portal):
		_failures.append("세비 광장의 8지역 포탈을 탈 수 없습니다")
		game.change_region(&"bugworld")
	await _frames(30)
	var bw: Node = game.get("bugworld")
	if bw == null:
		_failures.append("8지역으로 옮기지 못했습니다")
		return
	var p: Node3D = game.player
	if bw.region_name() != "에#$이21^티*&!":
		_failures.append("8지역 이름이 사장님이 지은 「에#$이21^티*&!」가 아닙니다(%s)" % bw.region_name())
	for tab in 7:
		game.menus.open_status(tab)
		await _frames(2)
	game.menus.close_all()
	await _frames(20)
	var monsters := 0
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		var d: Resource = e.get("data")
		if d == null or d.id == &"glitch_error":
			continue
		monsters += 1
		if d.level < 185 or d.level > 215:
			_failures.append("8지역 몬스터 %s가 Lv 185~215가 아닙니다(Lv %d)" % [d.id, d.level])
	if monsters < 3:
		_failures.append("8지역 마을 둘레에 몬스터가 너무 적습니다(%d)" % monsters)
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		var d: Resource = e.get("data")
		if d != null and d.id != &"glitch_error":
			e.queue_free()
	await _frames(3)
	var arena: Node = bw.get("arena")
	var boss: Node = arena.call("active_boss") if arena else null
	if boss == null or int(boss.get("data").level) != 230 or absf(float(boss.get("data").max_hp) - 1400000.0) > 0.5:
		_failures.append("오류의 방에 보스 「오류」(Lv 230, 체력 1,400,000)가 없습니다")
		return
	if bw.boss_marker() == Vector2.INF:
		_failures.append("8지역에서 해골 표식이 오류의 방을 가리키지 않습니다")
	p.global_position = arena.center + Vector3(0, 0.4, 10.0)
	p.reset_physics_interpolation()
	for i in 120:
		await _frames(1)
		p.stats.hp = p.stats.max_hp
		if arena.fighting:
			break
	if not arena.fighting or not arena.is_gate_locked():
		_failures.append("오류의 방에 들어가도 싸움이 시작되지 않았거나 철창이 잠기지 않았습니다")
		return
	boss.call("_apply_damage", float(boss.get("data").max_hp) * 0.3, null, 0)
	boss.set("fight_time", 3.0)
	var st: Dictionary = arena.boss_bar_state()
	if not bool(st.get("lying", false)) or absf(float(st.get("ratio", 0.0)) - float(st.get("true_ratio", 0.0))) < 0.05:
		_failures.append("오류의 체력바가 거짓말을 하지 않습니다(%s)" % st)
	var sb: RefCounted = p.get("stolen_buttons")
	if boss.call("try_steal", p, &"dodge") != &"" or boss.call("try_steal", p, &"move") != &"":
		_failures.append("오류가 구르기·움직이기를 훔쳤습니다")
	if boss.call("try_steal", p, &"shoot") != &"shoot" or not sb.call("is_blocked", &"shoot"):
		_failures.append("오류가 총 쏘기 버튼을 훔치지 못했습니다")
	game.open_pause()
	if sb.call("is_blocked", &"shoot"):
		_failures.append("ESC 메뉴를 열었는데 훔친 버튼이 다시 되지 않습니다")
	game.menus.close_all()
	await _frames(3)
	if not sb.call("is_blocked", &"shoot"):
		_failures.append("ESC 메뉴에서 게임으로 돌아왔는데 훔친 버튼이 다시 막히지 않습니다")
	p.global_position = arena.center + Vector3(0, 0.4, 60.0)
	p.reset_physics_interpolation()
	await _frames(2)
	arena.reset_fight()
	await _frames(4)
	if arena.fighting or arena.is_gate_locked() or not (sb.call("stolen") as Array).is_empty():
		_failures.append("오류의 방 싸움이 처음으로 돌아가지 않았거나 훔친 버튼을 돌려주지 않았습니다")
	else:
		print("8지역 점검: 세비 광장 포탈, 이름 「에#$이21^티*&!」, 몬스터 Lv 185~215, 오류(1,400,000) 싸움·철창, 거짓 체력바,",
			" 버튼 훔치기(구르기·움직이기는 못 훔침)·ESC 메뉴에서는 됨·돌아오면 다시 막힘, 되돌리기")


func _nearest_enemy(p: Node3D) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		if e.has_method("is_alive") and e.is_alive() and e.get_script().get_global_name() != &"TrainingDummy":
			var d := p.global_position.distance_to((e as Node3D).global_position)
			if d < best_d:
				best_d = d
				best = e
	return best
