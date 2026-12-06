extends TestCase
## (임시 점검, 커밋하지 않음) 봇으로 보스·종 난이도 수치 재기. 같은 봇이 스핑크스와 동물의 왕-국을 상대한다.

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_qa7f"
const RUNS := 3
const MAX_SIM := 360.0   # 초
const DEBUG := false

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_qa7f.cfg")
	_prev_dir = SaveSystem.directory
	SaveSystem.directory = TEST_DIR
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	GameState.reset_session()


func after_each() -> void:
	for a in [&"move_forward", &"move_back", &"move_left", &"move_right"]:
		Input.action_release(a)
	if is_instance_valid(game):
		game.queue_free()
	runner.get_tree().paused = false
	TimeFx.reset()
	await wait_frames(2)
	for slot in SaveSystem.all_slots():
		SaveSystem.delete(slot)
	SaveSystem.directory = _prev_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_qa7f.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


## 레벨 lv에 능력치를 고루 나눈 캐릭터와 장비를 담은 저장 문서
func _doc(region: StringName, checkpoint: String, lv: int, bosses: Array, gun_tier: int, upgrade: int) -> Dictionary:
	GameState.reset_session()
	GameState.progress.character_name = "봇"
	GameState.progress.level = lv
	GameState.progress.unspent_points = 3 * (lv - 1)
	var pts := 3 * (lv - 1)
	# 체력 36% · 지구력 14% · 근력 0 · 민첩 14% · 기교 24% · 공명 12%
	var plan := [int(pts * 0.36), int(pts * 0.14), 0, int(pts * 0.14), int(pts * 0.24), int(pts * 0.12), 0]
	GameState.progress.apply_allocation(plan)
	for b in bosses:
		GameState.record_boss(b, "seen")
		GameState.record_boss(b, "defeated")
	var perks: Array[StringName] = []
	if gun_tier >= ItemRarity.Tier.RARE:
		perks.append(&"keen")
		perks.append(&"steady")
	var rifle := WeaponItem.create(&"rifle_bfa3", gun_tier, perks)
	rifle.upgrade = upgrade
	GameState.equip_item(rifle)
	GameState.complete_all_analysis()
	var doc := {"version": SaveSystem.VERSION, "game": {"mode": "field", "region": String(region), "state": GameState.to_dict(),
		"player": {}, "checkpoint": checkpoint, "time": 10.0}}
	GameState.reset_session()
	return doc


func _start(doc: Dictionary) -> void:
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(8)


func _place(p: Player, at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()


func _enemies_alive() -> Array[Enemy]:
	var out: Array[Enemy] = []
	for e in runner.get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if e is Enemy and e.is_alive() and not (e as Enemy).hidden_from_hud() and not e.is_queued_for_deletion():
			out.append(e)
	return out


## 봇 한 프레임. 가까운 소환수(막는 것)를 먼저, 없으면 보스를 쏜다. 거리를 두고 옆걸음, 전조가 보이면 구른다.
class Bot:
	var p: Player
	var boss: Enemy
	var t := 0.0
	var dodge_cd := 0.0
	var heal_cd := 0.0
	var strafe := 1.0
	var strafe_left := 1.0
	var quiz_wait := 0.0
	var wrong_prob := 0.2
	var dodges := 0
	var heals := 0
	var minions_killed := 0
	var quizzes := 0
	var cur: Enemy = null
	var cur_hp := 0.0
	var cur_since := 0.0
	var banned := {}
	var log_target := ""

	func step(runner_tree: SceneTree, delta: float, enemies: Array[Enemy]) -> void:
		t += delta
		dodge_cd -= delta
		heal_cd -= delta
		strafe_left -= delta
		if strafe_left <= 0.0:
			strafe = -strafe
			strafe_left = randf_range(0.8, 1.8)
		if not p.alive:
			return
		# 퀴즈
		if p.is_answering_quiz() and boss and "quiz" in boss and boss.quiz != null:
			quiz_wait += delta
			if quiz_wait > 2.5:
				var q: QuizSession = boss.quiz
				var idx: int = q.problem.answer_index
				if randf() < wrong_prob:
					idx = (idx + 1) % q.problem.choices.size()
				q.answer(idx)
				quizzes += 1
				quiz_wait = 0.0
			return
		quiz_wait = 0.0
		var target: Enemy = null
		var best := INF
		var nearest: Enemy = null
		var nd := INF
		for e in enemies:
			var d := p.global_position.distance_to(e.global_position)
			if d < nd:
				nd = d
				nearest = e
			if e == boss:
				continue
			if banned.has(e) and float(banned[e]) > t:
				continue
			if d < best:
				best = d
				target = e
		# 같은 목표를 4초 쏴도 체력이 안 닳으면 8초 동안 제쳐 둔다(맞지 않는 상태의 목표에 매달리지 않게).
		if target != cur:
			cur = target
			cur_since = t
			cur_hp = target.hp if target else 0.0
		elif cur != null and is_instance_valid(cur) and t - cur_since > 4.0:
			if cur.hp >= cur_hp - 0.5:
				banned[cur] = t + 8.0
			cur_since = t
			cur_hp = cur.hp
		if target == null or best > 40.0:
			target = boss if (boss and is_instance_valid(boss) and boss.is_alive()) else nearest
		if target == null:
			Input.action_release(&"move_forward")
			Input.action_release(&"move_back")
			return
		var aim_at := target.global_position + Vector3.UP * (target.eye_height * 0.75)
		# 심장·보석이 드러나면 그곳을 노린다(실제 사람처럼 약점 사격).
		if target == boss and boss and boss.has_method("gem_exposed") and boss.call("gem_exposed"):
			aim_at = target.global_position + Vector3.UP * (target.eye_height * 0.9)
		TestWorld.aim_at(p, aim_at)
		p.weapons.press_trigger()
		# 이동: 목표 둘레로 옆걸음 + 가까운 적에게서 물러나기 + 싸움터 가운데로 당기기(싸움터 밖으로 나가면 보스가 아문다)
		var dist := p.global_position.distance_to(target.global_position)
		var to_t := target.global_position - p.global_position
		to_t.y = 0.0
		var dir_t := to_t.normalized() if to_t.length() > 0.01 else Vector3.FORWARD
		var side := Vector3(-dir_t.z, 0.0, dir_t.x) * strafe
		var want := side * 0.8
		if nd < 7.0 and nearest:
			var away := p.global_position - nearest.global_position
			away.y = 0.0
			want += away.normalized() * 1.2
		elif dist > 16.0:
			want += dir_t * 0.8
		var center: Vector3 = boss.get("arena_center") if boss else p.global_position
		var off := center - p.global_position
		off.y = 0.0
		if off.length() > 14.0:
			want += off.normalized() * clampf((off.length() - 14.0) / 4.0, 0.0, 2.0) * 1.5
		var local := Basis(Vector3.UP, p.yaw).inverse() * want
		for a in [&"move_forward", &"move_back", &"move_left", &"move_right"]:
			Input.action_release(a)
		if local.z < -0.25:
			Input.action_press(&"move_forward")
		elif local.z > 0.25:
			Input.action_press(&"move_back")
		if local.x > 0.25:
			Input.action_press(&"move_right")
		elif local.x < -0.25:
			Input.action_press(&"move_left")
		# 회피: 가까운 곳(8m 안)에서 전조 중인 적이 있으면
		if dodge_cd <= 0.0:
			for e in enemies:
				if e.telegraph_info().is_empty():
					continue
				if p.global_position.distance_to(e.global_position) < 8.5:
					if p.try_dodge():
						dodges += 1
						dodge_cd = 0.9
					break
		# 회복
		if heal_cd <= 0.0 and p.stats.hp < p.stats.max_hp * 0.45:
			if p.use_consumable(0):
				heals += 1
				heal_cd = 4.0


## 한 판: 보스가 쓰러지면 승리, 플레이어가 쓰러지면 패배. 결과 사전을 돌려준다.
func _fight(boss: Enemy, arena_ready: Callable) -> Dictionary:
	var p := game.player
	var bot := Bot.new()
	bot.p = p
	bot.boss = boss
	p.consumable_counts[&"field_suture"] = 5
	var hp_lost := 0.0
	var last_hp := p.stats.hp
	var result := "시간 초과"
	var t0 := 0.0
	var peak_minions := 0
	var rounds := [0]
	p.weapons.fired.connect(func(_d: WeaponData) -> void: rounds[0] += 1)
	var hits := [0, 0.0]
	GameEvents.hit_confirmed.connect(func(r: HitResult) -> void:
		hits[0] += 1
		hits[1] += r.damage)
	var refilled := 0
	var min_ratio := 1.0
	var max_waves := 0
	var max_phase := 1
	var frames := int(MAX_SIM * 60.0)
	var started := false
	for f in frames:
		await runner.get_tree().physics_frame
		var enemies: Array[Enemy] = []
		for e in _enemies_alive():
			if e == boss or e.global_position.distance_to(boss.global_position) < 34.0:
				enemies.append(e)
		if not started and boss.has_method("is_dormant") and false:
			pass
		bot.step(runner.get_tree(), 1.0 / 60.0, enemies)
		if p.ammo.get_count(&"rifle") < 40:
			p.ammo.counts[&"rifle"] = 300
			refilled += 1
		if f % 450 == 0 and DEBUG:
			var names: Array[String] = []
			for e in enemies:
				names.append("%s:%d" % [e.data.id, int(e.hp)])
			var extra := ""
			if boss.has_method("heart_time_left"):
				extra = " heart=%.1f phase=%d waves=%d guarded=%s dist_center=%.1f bosshp=%.0f" % [boss.call("heart_time_left"), boss.phase, boss.waves, boss.guarded, p.global_position.distance_to(boss.arena_center), boss.hp]
			print("QA who t=%.0f hits=%d dmg=%d rounds=%d%s | %s" % [bot.t, hits[0], int(hits[1]), rounds[0], extra, ", ".join(names)])
		if f % 300 == 0 and DEBUG and false:
			var gs := p.weapons.current_gun()
			print("QA dbg t=%.0f hp=%.0f/%.0f enemies=%d minions=%s boss_hp=%.2f guarded=%s pos=%s mag=%s reloading=%s slot=%d reload_left=%.2f/%.2f speed=%.2f reserve=%d ts=%.2f" % [bot.t, p.stats.hp, p.stats.max_hp, enemies.size(),
				boss.call("minions_alive") if boss.has_method("minions_alive") else -1, boss.health_ratio(), boss.get("guarded"), p.global_position, gs.mag if gs else -1, gs.reloading if gs else false, p.weapons.current_slot, gs.reload_left if gs else -1.0, gs.reload_total if gs else -1.0, gs.reload_speed if gs else -1.0, p.ammo.get_count(gs.data.ammo_type) if gs else -1, Engine.time_scale])
		if p.stats.hp < last_hp:
			hp_lost += last_hp - p.stats.hp
		last_hp = p.stats.hp
		if "minions" in boss:
			peak_minions = maxi(peak_minions, boss.call("minions_alive") if boss.has_method("minions_alive") else 0)
		if boss.is_alive() and p.alive:
			min_ratio = minf(min_ratio, boss.health_ratio())
			if "waves" in boss:
				max_waves = maxi(max_waves, int(boss.get("waves")))
			if "phase" in boss:
				max_phase = maxi(max_phase, int(boss.get("phase")))
		if not boss.is_alive():
			result = "승리"
			t0 = bot.t
			break
		if not p.alive:
			result = "패배(사망)"
			t0 = bot.t
			break
	if t0 == 0.0:
		t0 = bot.t
	for a in [&"move_forward", &"move_back", &"move_left", &"move_right"]:
		Input.action_release(a)
	p.weapons.release_trigger()
	return {"result": result, "time": t0, "hp_lost": hp_lost, "max_hp": p.stats.max_hp, "dodges": bot.dodges, "heals": bot.heals,
		"quizzes": bot.quizzes, "rounds": rounds[0], "hits": hits[0], "dmg": int(hits[1]), "refills": refilled, "boss_min_ratio": snappedf(min_ratio, 0.01), "phase": max_phase, "waves": max_waves, "peak_minions": peak_minions}


func test_bot_vs_jungle_boss() -> void:
	var rows := []
	for run in RUNS:
		await _start(_doc(RegionDB.JUNGLE, "Supply_jungle_gate", 19, [&"mire_maw", &"sphinx"], ItemRarity.Tier.RARE, 2))
		var arena := game.jungle.arena
		var p := game.player
		await wait_physics_frames(10)
		_place(p, arena.center + Vector3(0, 0.5, 21.0))
		var boss := arena.boss
		var r: Dictionary = await _fight(boss, func() -> void: pass)
		print("QA 정글 보스 run %d: %s" % [run, JSON.stringify(r)])
		rows.append(r)
		game.queue_free()
		await wait_frames(3)
		GameState.reset_session()
	_summarize("동물의 왕-국(Lv19 봇, 소총 레어+2)", rows)


func test_bot_vs_sphinx() -> void:
	var rows := []
	for run in RUNS:
		await _start(_doc(RegionDB.PYRAMID, "Supply_sphinx_door", 15, [&"mire_maw"], ItemRarity.Tier.RARE, 2))
		var arena := game.pyramid.arena
		var p := game.player
		await wait_physics_frames(10)
		_place(p, arena.door_center - arena.door_normal * 3.0 + Vector3.UP * 0.2)
		await wait_physics_frames(20)
		var boss := arena.boss
		var r: Dictionary = await _fight(boss, func() -> void: pass)
		print("QA 스핑크스 run %d: %s" % [run, JSON.stringify(r)])
		rows.append(r)
		game.queue_free()
		await wait_frames(3)
		GameState.reset_session()
	_summarize("스핑크스(Lv15 봇, 소총 레어+2)", rows)


func _summarize(label: String, rows: Array) -> void:
	var wins := 0
	var tsum := 0.0
	var lost := 0.0
	for r: Dictionary in rows:
		if r.result == "승리":
			wins += 1
		tsum += float(r.time)
		lost += float(r.hp_lost) / float(r.max_hp)
	var rsum := 0.0
	var dsum := 0.0
	for r: Dictionary in rows:
		rsum += float(r.rounds)
		dsum += float(r.dodges)
	print("QA SUMMARY %s: 승 %d/%d, 평균 %.0f초, 평균 받은 피해 = 최대 HP의 %.0f%%, 쏜 탄 평균 %.0f발, 회피 평균 %.0f번" % [label, wins, rows.size(), tsum / rows.size(), 100.0 * lost / rows.size(), rsum / rows.size(), dsum / rows.size()])


# --- 종별 1대1(무리) 교전: 같은 봇이 같은 자리에서 맞선다 ---

func _setup_character(lv: int, tier: int, upgrade: int) -> void:
	GameState.reset_session()
	GameState.progress.level = lv
	GameState.progress.unspent_points = 3 * (lv - 1)
	var pts := 3 * (lv - 1)
	GameState.progress.apply_allocation([int(pts * 0.36), int(pts * 0.14), 0, int(pts * 0.14), int(pts * 0.24), int(pts * 0.12), 0])
	var perks: Array[StringName] = []
	if tier >= ItemRarity.Tier.RARE:
		perks.append(&"keen")
		perks.append(&"steady")
	var rifle := WeaponItem.create(&"rifle_bfa3", tier, perks)
	rifle.upgrade = upgrade
	GameState.equip_item(rifle)
	GameState.complete_all_analysis()


func _duel(species: StringName, count: int, lv: int, tier: int, upgrade: int) -> Dictionary:
	_setup_character(lv, tier, upgrade)
	var world := TestWorld.create(runner, 200.0)
	var p := world.spawn_player(Vector3(0, 0, 0))
	var foes: Array[Enemy] = []
	for i in count:
		var e := world.spawn_species(species, Vector3(-1.5 + 3.0 * i, 0, -22), 0.0)
		foes.append(e)
	world.bake()
	await wait_physics_frames(30)
	var bot := Bot.new()
	bot.p = p
	p.consumable_counts[&"field_suture"] = 3
	var rounds := [0]
	p.weapons.fired.connect(func(_d: WeaponData) -> void: rounds[0] += 1)
	for e in foes:
		e.alert(p)
	var hp_lost := 0.0
	var last_hp := p.stats.hp
	var result := "시간 초과"
	var t_end := 0.0
	for f in int(120.0 * 60.0):
		await runner.get_tree().physics_frame
		var enemies: Array[Enemy] = []
		for e in foes:
			if is_instance_valid(e) and e.is_alive():
				enemies.append(e)
		if enemies.is_empty():
			result = "승리"
			t_end = bot.t
			break
		bot.step(runner.get_tree(), 1.0 / 60.0, enemies)
		if p.ammo.get_count(&"rifle") < 40:
			p.ammo.counts[&"rifle"] = 300
		if p.stats.hp < last_hp:
			hp_lost += last_hp - p.stats.hp
		last_hp = p.stats.hp
		if not p.alive:
			result = "패배(사망)"
			t_end = bot.t
			break
	if t_end == 0.0:
		t_end = bot.t
	for a in [&"move_forward", &"move_back", &"move_left", &"move_right"]:
		Input.action_release(a)
	p.weapons.release_trigger()
	var out := {"result": result, "time": snappedf(t_end, 0.1), "hp_lost_pct": int(100.0 * hp_lost / p.stats.max_hp), "rounds": rounds[0], "max_hp": int(p.stats.max_hp)}
	world.root.queue_free()
	await wait_frames(3)
	GameState.reset_session()
	return out


func test_bot_duels_by_species() -> void:
	var cases := [
		# [종, 수, 봇 레벨, 소총 등급, 강화]
		[&"killer_rabbit", 3, 3, ItemRarity.Tier.STANDARD, 0],
		[&"wolf_alpha", 1, 6, ItemRarity.Tier.STANDARD, 0],
		[&"rock_charger", 1, 5, ItemRarity.Tier.STANDARD, 0],
		[&"goblin_chief", 1, 7, ItemRarity.Tier.STANDARD, 0],
		[&"desert_goblin", 3, 12, ItemRarity.Tier.IMPROVED, 1],
		[&"bandage_mummy", 2, 12, ItemRarity.Tier.IMPROVED, 1],
		[&"cactus_giant", 1, 13, ItemRarity.Tier.IMPROVED, 1],
		[&"mummy_priest", 1, 14, ItemRarity.Tier.IMPROVED, 1],
		[&"jungle_monkey", 2, 17, ItemRarity.Tier.RARE, 2],
		[&"dart_frog", 2, 17, ItemRarity.Tier.RARE, 2],
		[&"vine_snake", 1, 17, ItemRarity.Tier.RARE, 2],
		[&"shadow_jaguar", 1, 18, ItemRarity.Tier.RARE, 2],
		[&"great_beak", 2, 17, ItemRarity.Tier.RARE, 2],
		[&"gulp_trap", 1, 17, ItemRarity.Tier.RARE, 2],
		[&"rhino_beetle", 1, 18, ItemRarity.Tier.RARE, 2],
		[&"moss_tortoise", 1, 19, ItemRarity.Tier.RARE, 2],
	]
	for c: Array in cases:
		var runs: Array[Dictionary] = []
		for i in 3:
			runs.append(await _duel(c[0], c[1], c[2], c[3], c[4]))
		var wins := 0
		var tt := 0.0
		var hl := 0.0
		var rr := 0.0
		for r in runs:
			if r.result == "승리":
				wins += 1
			tt += float(r.time)
			hl += float(r.hp_lost_pct)
			rr += float(r.rounds)
		print("QA DUEL %-14s x%d botLv%2d(HP%3d): 승 %d/3 · 평균 %.0f초 · 받은 피해 %d%% · 쏜 탄 %d발" % [c[0], c[1], c[2], runs[0].max_hp, wins, tt / 3.0, int(hl / 3.0), int(rr / 3.0)])
