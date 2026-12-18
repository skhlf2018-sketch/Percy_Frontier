extends TestCase
## 5지역 파레고 보스 「거대 렉오」(사장님이 지은 이름)와 블록성:
## - 보스는 성 안(블록성 안뜰)에 있고 레벨은 4지역 보스(Lv 80)보다 높은 Lv 109다. 나침반 해골 표식이 있고, 다음 지역(6지역 식시티)
##   포탈은 안뜰 왕좌 옆에 있지만 보스를 쓰러뜨린 캐릭터에게만 보인다.
## - 안뜰에 들어서면 성문이 블록 창살로 잠기고, 안뜰의 몬스터는 보스전이 시작되자마자 사라지며, 성 밖에서 쏜 공격은 무효다.
## - 때리면 몸의 갑옷 블록이 떨어져(체력이 깎일수록 눈에 띄게 줄어든다) 꼬마 블록이로 깨어난다(한꺼번에 6마리까지, 넘으면 부서진다).
## - 한 방에 다음 단계를 건너뛰지 못한다(65%·30% 문턱). 2단계에 가슴 블록이 떨어져 핵 블록(약점)이 드러난다.
## - 처음 쓰러뜨리면 보상 무기(전설~유니크)·핵·칭호를 주고, 쓰러지거나 떠나면 싸움이 처음으로 돌아간다(블록이 다시 붙는다).

const GAME := preload("res://src/main/game.tscn")
const TEST_DIR := "user://test_saves_parego_boss"
const FOUR: Array[StringName] = [&"mire_maw", &"sphinx", &"beast_kingdom", &"ruined_robot"]

var game: Game
var _prev_dir := ""


func before_each() -> void:
	Settings.load_settings("user://test_parego_boss.cfg")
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_parego_boss.cfg"))
	Settings.load_settings(Settings.DEFAULT_PATH)
	GameState.reset_session()


func _start(checkpoint: String = "Supply_castle_site") -> void:
	var doc := preload("res://tests/integration/test_city.gd").doc_with(FOUR, RegionDB.PAREGO, checkpoint)
	game = GAME.instantiate()
	game.mode = Game.Mode.FIELD
	game.load_doc = doc
	runner.add_child(game)
	await wait_physics_frames(6)


func _place(p: Player, at: Vector3, look := Vector3.INF) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	if look != Vector3.INF:
		p.yaw = atan2(-(look.x - at.x), -(look.z - at.z))
	p.reset_physics_interpolation()


func _hold(frames: int) -> void:
	for i in frames:
		await wait_physics_frames(1)
		if game.player.alive:
			game.player.stats.hp = game.player.stats.max_hp


func _hold_until(cond: Callable, frames: int) -> bool:
	for i in frames:
		if cond.call():
			return true
		await wait_physics_frames(1)
		if game.player.alive:
			game.player.stats.hp = game.player.stats.max_hp
	return bool(cond.call())


func _enter_courtyard() -> GiantRekoArena:
	var arena := game.parego.arena
	_place(game.player, arena.center + Vector3(0, 0.3, 18.0), arena.boss.global_position)
	await _hold_until(func() -> bool: return arena.fighting, 120)
	return arena


func _hit(boss: GiantReko, amount: float, zone: int = Hurtbox.Zone.NORMAL) -> void:
	boss._apply_damage(amount, DamageInfo.create(amount, DamageInfo.Kind.GUN, game.player), zone)


func _kill(e: Enemy) -> void:
	e._apply_damage(e.hp * 100.0 + 100.0, DamageInfo.create(1.0, DamageInfo.Kind.GUN, game.player), Hurtbox.Zone.NORMAL)


func _visible_armor(boss: GiantReko) -> int:
	var n := 0
	for i in ParegoModels.REKO_ARMOR.size():
		if boss.armor_visible(i):
			n += 1
	return n


# --- 등록·레벨·성 ---

func test_boss_registered_and_stronger_than_region_four() -> void:
	assert_eq(RegionDB.boss_of(RegionDB.PAREGO), &"giant_reko", "파레고의 보스")
	var d := GameDB.enemy(&"giant_reko")
	assert_not_null(d)
	assert_eq(d.display_name, "거대 렉오", "사장님이 지은 이름")
	assert_eq(d.threat_tier, EnemyData.ThreatTier.BOSS)
	assert_true(d.boss_status_rules, "보스 상태이상 규칙")
	assert_eq(MonsterCatalog.SPECIES_REGION.get(&"giant_reko", &""), RegionDB.PAREGO)
	assert_gt(d.level, GameDB.enemy(&"ruined_robot").level, "4지역 보스(Lv 80)보다 높다")
	for id: StringName in ParegoSpecies.ALL:
		assert_gt(d.level, GameDB.enemy(id).level, "이 지역 몬스터(%s)보다 높다" % id)
	# 사장님 결정(2026-12): 「거대 렉오」 체력은 38,000(4지역 보스 27,000보다 세다).
	# 그래서 지금은 4지역 보스(9,000 × 3 = 27,000)보다 체력이 적다(사장님께 여쭐 일로 보고했다).
	assert_eq(d.max_hp, 100500.0 * EnemyPower.HP_MULT, "사장님 결정: 거대 렉오 체력 100,500 × 체력 2배")
	assert_gt(d.max_hp, GameDB.enemy(&"ruined_robot").max_hp / 3.0, "3배로 올리기 전의 4지역 보스(9,000)보다는 질기다")
	assert_eq(ParegoModels.REKO_ARMOR.size(), 24, "갑옷 블록 24개")
	# 상표 이름을 쓰지 않는다.
	for t: String in [d.display_name, d.description, TitleDB.title_name(GiantRekoArena.TITLE),
			String(ParegoDrops.NAMED[&"reko_stud_rifle"].name), String(ParegoDrops.NAMED[&"reko_brick_spear"].name),
			String(ParegoItems.ITEMS[&"reko_core"].name), String(ParegoItems.ITEMS[&"reko_core"].desc),
			String(ParegoItems.ITEMS[&"giant_brick"].desc)]:
		for bad: String in preload("res://tests/integration/test_parego.gd").brand_words():
			assert_false(t.replace("파레고", "").contains(bad), "상표 이름이 없다: %s" % t)
	# 이 보스는 6지역 식시티 하나만 연다.
	for rid: StringName in RegionDB.ORDER:
		if rid == RegionDB.SIKCITY:
			assert_eq(RegionDB.unlock_boss(rid), &"giant_reko", "식시티를 여는 보스")
		else:
			assert_ne(RegionDB.unlock_boss(rid), &"giant_reko", "%s를 여는 보스가 아니다" % rid)


## 보스 보상 무기는 전설~유니크 가운데 하나로 나온다(사장님 결정).
func test_boss_reward_weapons_are_legendary_to_unique() -> void:
	for id: StringName in [&"reko_stud_rifle", &"reko_brick_spear"]:
		assert_true(WeaponDrops.BOSS_REWARDS.has(id), "%s는 보스 보상" % id)
		var tiers := {}
		for i in 40:
			var item := WeaponDrops.named_item(id)
			assert_not_null(item)
			assert_true(WeaponDrops.BOSS_REWARD_TIERS.has(item.rarity), "%s 등급 %d" % [id, item.rarity])
			tiers[item.rarity] = true
		assert_gt(tiers.size(), 1, "%s: 늘 같은 등급이 아니다" % id)
	assert_eq(ParegoDrops.boss_first_kill(&"giant_reko").custom_name, "렉오의 돌격 소총")
	assert_eq(ParegoDrops.boss_stored(&"giant_reko").custom_name, "렉오의 블록 창")
	assert_eq(WeaponDrops.boss_first_kill(&"giant_reko").custom_name, "렉오의 돌격 소총", "WeaponDrops도 찾는다")
	assert_true(WeaponDrops.sources_of(&"rifle_bfa3").has(&"giant_reko"), "얻는 곳에 보스가 적힌다")
	assert_true(WeaponDrops.sources_of(&"bone_spear").has(&"giant_reko"))
	assert_true(ItemDB.is_core(&"reko_core"), "렉오의 핵은 보스 핵(대장간)")


func test_castle_skull_marker_and_no_next_portal() -> void:
	await _start()
	var pg := game.parego
	assert_not_null(pg.castle, "블록성")
	assert_not_null(pg.arena, "보스 전장")
	var castle := pg.castle
	assert_eq(castle.towers, 6, "모서리 탑 넷과 문탑 둘")
	assert_gt(castle.merlons, 60, "성벽 위 흉벽 블록")
	assert_gt(castle.wall_boxes, 20, "블록을 쌓은 성벽")
	assert_true(castle.is_in_group(RegionEncounters.NAV_SOURCE_GROUP), "성벽은 길찾기에 들어간다")
	# 보스는 성 안(안뜰) 왕좌 앞에 앉아 잠들어 있다.
	var arena := pg.arena
	var boss := arena.boss
	assert_not_null(boss)
	assert_true(boss.dormant, "잠들어 있다")
	var bp := Vector2(boss.global_position.x, boss.global_position.z)
	assert_true(ParegoLayout.in_courtyard(bp, 2.0), "보스는 성 안뜰에 있다")
	assert_true(ParegoLayout.in_castle(bp), "성 안")
	assert_eq(boss.data.level, 109, "사장님 결정: 거대 렉오 Lv 109")
	assert_eq(boss.room_rect, ParegoLayout.COURTYARD.grow(-GiantRekoArena.INSIDE_INSET))
	assert_false(arena.is_gate_locked(), "싸움이 아닐 때 성문은 열려 있다")
	assert_eq(pg.area_at(bp), &"reko_castle", "장소 이름: 블록성")
	assert_eq(String(ParegoLayout.AREAS[&"reko_castle"]), "블록성")
	# 성벽은 막혀 있고 성문으로만 드나든다.
	var space := pg.get_world_3d().direct_space_state
	var wall_ray := PhysicsRayQueryParameters3D.create(Vector3(20, 2.0, -310), Vector3(20, 2.0, -326), CombatLayers.WORLD)
	assert_false(space.intersect_ray(wall_ray).is_empty(), "성벽이 막는다")
	var gate_ray := PhysicsRayQueryParameters3D.create(Vector3(0, 2.0, -310), Vector3(0, 2.0, -326), CombatLayers.WORLD)
	assert_true(space.intersect_ray(gate_ray).is_empty(), "열린 성문으로 지나간다")
	# 나침반 해골: 보스가 있는 곳을 가리킨다.
	var marker := pg.boss_marker()
	assert_ne(marker, Vector2.INF, "해골 표식")
	assert_lt(marker.distance_to(bp), 1.0, "보스 자리")
	await wait_frames(3)
	var skulls := 0
	for m: Dictionary in game.hud._compass.markers:
		if m.get("kind", &"") == &"boss":
			skulls += 1
	assert_eq(skulls, 1, "나침반에 해골 표식")
	# 포탈은 기계성으로 돌아가는 것과 6지역 식시티로 가는 것(안뜰 왕좌 옆, 「거대 렉오」를 쓰러뜨린 캐릭터에게만 보인다) 둘.
	var portals := pg.find_children("*", "RegionPortal", true, false)
	assert_eq(portals.size(), 2, "돌아가는 포탈과 식시티 포탈")
	var dests: Array[StringName] = []
	for pt: Node in portals:
		dests.append((pt as RegionPortal).destination)
	assert_true(dests.has(RegionDB.CITADEL) and dests.has(RegionDB.SIKCITY))
	assert_false(pg.sik_portal.is_open_for(game.player), "렉오를 쓰러뜨리기 전에는 식시티 포탈이 닫혀 있다")
	assert_true(ParegoLayout.in_courtyard(Vector2(pg.sik_portal.global_position.x, pg.sik_portal.global_position.z), 1.0),
		"식시티 포탈은 안뜰 안에 있다")
	# 보스를 쓰러뜨린 기록이 있으면 해골이 사라진다.
	GameState.record_boss(&"giant_reko", "defeated")
	assert_eq(pg.boss_marker(), Vector2.INF, "쓰러뜨리면 해골이 사라진다")


# --- 방 규칙 ---

func test_courtyard_locks_clears_and_nullifies_outside_attacks() -> void:
	await _start()
	var pg := game.parego
	var arena := pg.arena
	await _hold(10)
	# 안뜰 안과 성 밖에 몬스터 하나씩
	var inside := EnemyBody.create(&"brick_soldier")
	pg.add_child(inside)
	inside.global_position = arena.center + Vector3(-12, 0.3, 6)
	inside.reset_physics_interpolation()
	var outside := EnemyBody.create(&"brick_hound")
	pg.add_child(outside)
	outside.global_position = arena.castle.gate_center + Vector3(6, 0.3, 14)
	outside.reset_physics_interpolation()
	await _hold(3)
	arena = await _enter_courtyard()
	assert_true(arena.fighting, "안뜰에 들어서자 보스전이 시작된다")
	assert_false(arena.boss.dormant, "깨어난다")
	assert_true(arena.is_gate_locked(), "성문이 블록 창살로 잠긴다")
	await wait_frames(2)
	assert_ge(arena.cleared_at_start, 1, "안뜰의 몬스터가 사라졌다")
	assert_false(is_instance_valid(inside) and not inside.is_queued_for_deletion(), "안뜰 몬스터가 사라졌다")
	assert_true(is_instance_valid(outside) and not outside.is_queued_for_deletion(), "성 밖 몬스터는 그대로")
	# 창살이 성문을 막는다.
	await _hold(40)
	var gc := arena.castle.gate_center
	var q := PhysicsRayQueryParameters3D.create(gc + Vector3(0, 1.5, 3.0), gc + Vector3(0, 1.5, -3.0), CombatLayers.WORLD)
	assert_false(pg.get_world_3d().direct_space_state.intersect_ray(q).is_empty(), "창살이 문을 막는다")
	assert_gt(arena.gate.closed_amount(), 0.9, "창살이 솟아올랐다")
	# 어떻게든 들어온 몬스터는 곧 사라진다.
	outside.global_position = arena.center + Vector3(8, 0.3, 10)
	outside.reset_physics_interpolation()
	await _hold(40)
	assert_false(is_instance_valid(outside) and not outside.is_queued_for_deletion(), "싸우는 중 들어온 몬스터는 사라진다")
	assert_gt(arena.cleared_intruders, 0)
	# 성 밖에서 쏜 공격은 무효
	var boss := arena.boss
	var hp0 := boss.hp
	_place(game.player, gc + Vector3(0, 0.3, 6.0))
	var info := DamageInfo.create(500.0, DamageInfo.Kind.GUN, game.player)
	assert_true(boss.attack_from_outside(info), "성 밖에 서 있으면")
	assert_null(boss.receive_hit(info, null), "공격이 닿지 않는다")
	boss._apply_damage(500.0, info, Hurtbox.Zone.WEAK_POINT)
	assert_eq(boss.hp, hp0, "피해 0(무효)")
	assert_gt(boss.nullified_hits, 0)
	assert_eq(boss.armor_left(), 24, "블록도 떨어지지 않는다")
	# 안뜰 안에서는 맞는다.
	_place(game.player, arena.center + Vector3(0, 0.3, 14.0))
	var info2 := DamageInfo.create(500.0, DamageInfo.Kind.GUN, game.player)
	assert_false(boss.attack_from_outside(info2))
	_hit(boss, 1200.0)
	assert_lt(boss.hp, hp0, "안에서는 들어간다")


## from에 서서 dir 쪽(수평)으로 seconds초 걸어가 성벽·창살에 바짝 붙는다.
func _hug(p: Player, from: Vector3, dir: Vector3, seconds: float = 1.2) -> void:
	_place(p, from + Vector3.UP * 0.3)
	p.yaw = atan2(-dir.x, -dir.z)
	p.pitch = 0.0
	Input.action_press(&"move_forward")
	await _hold(int(seconds * 60.0))
	Input.action_release(&"move_forward")
	await _hold(2)


## 주임 검사: 안뜰 안인데도 성벽에서 1.2m 안쪽(싸움이 시작되는 선 밖)에 바짝 붙어 쏘면 무효였다.
## 창살이 잠긴 뒤에는 잠긴 창살 안쪽 어디서든(성벽에 바짝 붙은 자리, 창살 바로 앞 성문 통로) 공격이 들어가고,
## 창살 밖은 여전히 무효다. (거대 렉오의 다른 것은 바꾸지 않았다.)
func test_courtyard_hits_count_when_hugging_walls() -> void:
	await _start()
	var arena := await _enter_courtyard()
	assert_true(arena.fighting, "안뜰에 들어서자 보스전이 시작된다")
	await _hold_until(func() -> bool: return arena.is_gate_locked(), 30)
	assert_true(arena.is_gate_locked(), "성문이 잠긴다")
	var boss := arena.boss
	assert_true(boss.room_sealed, "보스도 성문이 잠긴 것을 안다")
	boss.set_physics_process(false)
	var p := game.player
	var r := arena.rect
	var gc := arena.castle.gate_center
	var spots: Array = [
		["서쪽 성벽", Vector3(r.position.x + 2.0, 0.0, arena.center.z), Vector3.LEFT],
		["동쪽 성벽", Vector3(r.end.x - 2.0, 0.0, arena.center.z), Vector3.RIGHT],
		# 성문 양옆의 문탑(x ±3.2~9.6)은 안뜰 쪽으로 1.6m 나와 있어 그 너머의 성벽에 붙는다.
		["성문 옆 남쪽 성벽", Vector3(gc.x + 14.0, 0.0, r.end.y - 2.0), Vector3.BACK],
		["잠긴 창살 바로 앞(성문 통로)", Vector3(gc.x + 0.5, 0.0, r.end.y - 2.0), Vector3.BACK],
	]
	for s: Array in spots:
		await _hug(p, s[1], s[2], 1.6)
		var at := Vector2(p.global_position.x, p.global_position.z)
		var gap := minf(minf(at.x - r.position.x, r.end.x - at.x), minf(at.y - r.position.y, r.end.y - at.y))
		assert_lt(gap, GiantRekoArena.INSIDE_INSET, "%s에 바짝 붙었다(안뜰 가장자리에서 %.2fm, 예전에는 무효였던 자리)" % [s[0], gap])
		assert_false(arena.player_inside(p), "%s: 싸움이 시작되는 선 밖" % s[0])
		var hp := boss.hp
		var info := DamageInfo.create(30.0, DamageInfo.Kind.GUN, p)
		assert_false(boss.attack_from_outside(info), "%s: 성 안에서 한 공격" % s[0])
		assert_not_null(boss.receive_hit(info, null), "%s에서 쏜 공격이 들어간다" % s[0])
		assert_lt(boss.hp, hp, "%s: 피해가 들어간다" % s[0])
	assert_gt(p.global_position.z, r.end.y, "창살 바로 앞은 안뜰 사각형 밖(성문 통로)이다")
	# 잠긴 창살 바깥은 여전히 무효
	_place(p, gc + Vector3(0, 0.3, 1.2))
	await _hold(2)
	var hp_out := boss.hp
	assert_true(boss.attack_from_outside(DamageInfo.create(30.0, DamageInfo.Kind.GUN, p)), "창살 밖")
	assert_null(boss.receive_hit(DamageInfo.create(30.0, DamageInfo.Kind.GUN, p), null), "창살 밖에서 쏜 공격은 무효")
	assert_eq(boss.hp, hp_out)
	boss.set_physics_process(true)


# --- 블록이 떨어져 꼬마 블록이가 된다 ---

func test_bricks_fall_off_and_wake_as_capped_minions() -> void:
	await _start()
	var arena := await _enter_courtyard()
	var boss := arena.boss
	assert_eq(boss.armor_left(), 24, "처음에는 블록 24개")
	assert_eq(_visible_armor(boss), 24, "몸에 블록 24개가 보인다")
	# 잠든 동안(성 안이라도 깨어나기 전)에는 블록이 떨어지지 않는다: 이미 깨어 있으니 바로 맞힌다.
	_hit(boss, boss.data.max_hp * 0.05)
	assert_eq(boss.armor_left(), 23, "맞으면 블록이 떨어진다")
	assert_false(boss.armor_visible(0), "어깨 블록이 몸에서 사라졌다")
	assert_eq(boss.bricks_falling(), 1, "떨어지는 블록")
	assert_true(await _hold_until(func() -> bool: return boss.bricks_falling() == 0, 120), "땅에 닿는다")
	assert_eq(boss.minions_alive(), 1, "떨어진 블록이 꼬마 블록이로 깨어났다")
	var bit: Enemy = boss.alive_minions()[0]
	assert_eq(bit.data.id, &"brick_bit", "꼬마 블록이")
	assert_eq(bit.data.level, GiantReko.FIXED_LEVEL, "Lv 109")
	assert_true(bit.summoned, "소환수(경험치만, 합체하지 않는다)")
	assert_true(arena.contains(bit.global_position), "안뜰 안에 떨어진다")
	assert_lt(bit.data.max_hp, GameDB.enemy(&"brick_bit").max_hp * 1.2, "약하게 깨어난다")
	# 체력이 깎일수록 블록이 눈에 띄게 줄어든다(남은 체력만큼만 남는다).
	var last := boss.armor_left()
	for step in 6:
		_hit(boss, boss.data.max_hp * 0.045)
		assert_eq(boss.armor_left(), boss.armor_target(), "체력에 맞는 블록 수")
		assert_le(boss.armor_left(), last, "블록은 다시 붙지 않는다")
		last = boss.armor_left()
		boss.finish_falling()
		assert_le(boss.minions_alive(), GiantReko.MAX_MINIONS, "꼬마는 한꺼번에 %d마리까지" % GiantReko.MAX_MINIONS)
	assert_eq(_visible_armor(boss), boss.armor_left(), "보이는 블록 = 남은 블록")
	assert_lt(boss.armor_left(), 24 - 4, "몸의 블록이 눈에 띄게 줄었다")
	# 상한: 꼬마가 6마리면 더 떨어지는 블록은 부서진다.
	assert_eq(boss.minions_alive(), GiantReko.MAX_MINIONS, "상한까지 깨어났다")
	assert_eq(boss.minion_room(), 0)
	var shattered0 := boss.shattered
	var woken0 := boss.woken
	_hit(boss, boss.data.max_hp * 0.05)
	boss.finish_falling()
	assert_gt(boss.shattered, shattered0, "상한을 넘는 블록은 부서진다")
	assert_eq(boss.woken, woken0, "더 깨어나지 않는다")
	assert_eq(boss.minions_alive(), GiantReko.MAX_MINIONS)
	# 꼬마를 쓰러뜨리면 다시 자리가 난다.
	for m in boss.alive_minions().slice(0, 2):
		_kill(m)
	await wait_physics_frames(2)
	assert_eq(boss.minion_room(), 2, "자리가 둘 났다")
	# (2단계 문턱에서 가슴 블록 넷이 한꺼번에 떨어졌으면 블록 수가 체력보다 적으니, 블록이 하나 더 떨어질 때까지 때린다)
	var before := boss.armor_left()
	for k in 30:
		_hit(boss, boss.data.max_hp * 0.02)
		if boss.armor_left() < before:
			break
	assert_lt(boss.armor_left(), before, "블록이 더 떨어진다")
	boss.finish_falling()
	assert_gt(boss.woken, woken0, "다시 깨어난다")
	assert_le(boss.minions_alive(), GiantReko.MAX_MINIONS)
	# 보스가 떨어뜨린 꼬마는 안뜰 청소에 지워지지 않는다.
	var kept := boss.minions_alive()
	await _hold(20)
	assert_eq(boss.minions_alive(), kept, "보스의 꼬마는 남는다")


# --- 단계: 한 방에 건너뛰지 못한다, 핵 블록 ---

func test_phase_thresholds_cannot_be_skipped_and_core_opens() -> void:
	await _start()
	var arena := await _enter_courtyard()
	var boss := arena.boss
	assert_eq(boss.phase, 1)
	assert_false(boss.core_exposed(), "처음에는 핵 블록이 가려져 있다")
	assert_false(boss.chest_open())
	# 가장 센 무기(meme 무지개 뿅망치 강공격)도 한 방에 2단계 문턱 아래로 가지 못한다.
	var mallet := WeaponDrops.named_item(&"rainbow_mallet")
	var smash := mallet.melee_data().heavy_damage * mallet.damage_mult()
	_hit(boss, smash * 50.0, Hurtbox.Zone.WEAK_POINT)
	assert_true(boss.is_alive(), "한 방에 쓰러지지 않는다")
	assert_eq(boss.phase, 2, "2단계")
	assert_near(boss.health_ratio(), GiantReko.PHASE2_RATIO, 0.001, "65% 문턱에서 멈춘다")
	assert_true(boss.chest_open(), "가슴 블록이 떨어졌다")
	for i in ParegoModels.REKO_CHEST:
		assert_false(boss.armor_visible(i), "가슴 블록 %d" % i)
	await _hold(3)
	assert_true(boss.core_exposed(), "핵 블록(약점)이 드러난다")
	assert_true(arena.boss_bar_state().hot, "보스 체력바 안내")
	assert_true(String(arena.boss_bar_state().hint).contains("핵 블록"))
	assert_eq(arena.boss_bar_state().phase, 2)
	_hit(boss, 999999.0)
	assert_true(boss.is_alive())
	assert_eq(boss.phase, 3, "3단계")
	assert_near(boss.health_ratio(), GiantReko.PHASE3_RATIO, 0.001, "30% 문턱에서 멈춘다")
	assert_le(boss.armor_left(), ceili(24.0 * 0.3), "블록이 많이 줄었다")
	# 지속 피해(info 없음)도 문턱 규칙을 따른다(3단계는 끝까지).
	_hit(boss, 999999.0)
	await wait_physics_frames(3)
	assert_false(boss.is_alive(), "3단계에서는 쓰러진다")
	assert_eq(boss.armor_left(), 0, "쓰러지면 남은 블록이 모두 떨어진다")
	assert_eq(boss.minions_alive(), 0, "꼬마도 사라진다")


# --- 공격 ---

func test_boss_attacks_and_brick_rain() -> void:
	await _start()
	var arena := await _enter_courtyard()
	var boss := arena.boss
	assert_true(await _hold_until(func() -> bool: return boss._rise >= 1.0, 240), "왕좌에서 일어선다")
	# 곁에 서 있으면 공격한다(주먹·발 구르기·팔 휩쓸기).
	var p := game.player
	# 렉오의 한 방이 200~350이라(사장님 결정) 시험 캐릭터의 체력을 넉넉히 둔다.
	p.stats.max_hp = 5000.0
	p.stats.hp = 5000.0
	var hurt := false
	_place(p, boss.global_position + boss.global_basis.z * -5.0 + Vector3.UP * 0.3, boss.global_position)
	for i in 900:
		await wait_physics_frames(1)
		if p.stats.hp < p.stats.max_hp - 0.5:
			hurt = true
			break
		if not p.alive:
			break
	assert_true(hurt, "보스가 공격한다")
	p.stats.hp = p.stats.max_hp
	# 2단계의 블록 비: 상대 둘레 다섯 곳에 빨간 고리, 전조가 끝나면 고리 안의 상대가 맞는다.
	_hit(boss, boss.data.max_hp * 0.4)
	assert_eq(boss.phase, 2)
	await _hold_until(func() -> bool: return boss.state != Enemy.State.ATTACK, 300)
	_place(p, boss.global_position + Vector3(0, 0.3, 14.0))
	p.stats.hp = p.stats.max_hp
	boss._cooldowns.clear()
	boss._force_attack(&"brick_rain")
	var pts := boss.rain_points()
	assert_eq(pts.size(), GiantReko.RAIN_COUNT, "다섯 곳")
	assert_lt(Vector2(pts[0].x - p.global_position.x, pts[0].z - p.global_position.z).length(), 2.0, "하나는 상대 발밑")
	var hp0 := p.stats.hp
	for i in 120:
		await wait_physics_frames(1)
		if p.stats.hp < hp0 - 0.5:
			break
	assert_lt(p.stats.hp, hp0, "블록 비에 맞는다")
	assert_true(boss.rain_points().is_empty(), "떨어진 뒤 고리가 사라진다")


# --- 처음으로 돌아가기·첫 처치 보상 ---

func test_reset_restores_bricks_and_first_kill_rewards() -> void:
	await _start()
	var arena := await _enter_courtyard()
	var boss := arena.boss
	_hit(boss, boss.data.max_hp * 0.2)
	boss.finish_falling()
	assert_lt(boss.armor_left(), 24)
	var kept := boss.alive_minions()
	assert_gt(kept.size(), 0, "꼬마가 깨어났다")
	# 쓰러지면 싸움이 처음으로: 꼬마가 사라지고 블록이 다시 붙고 다시 앉아 잠들며 성문이 열린다.
	game.player.stats.take_damage(99999.0)
	await wait_physics_frames(4)
	for m in kept:
		assert_false(is_instance_valid(m) and not m.is_queued_for_deletion(), "깨어난 꼬마가 사라진다")
	assert_true(boss.dormant, "다시 잠든다")
	assert_eq(boss.armor_left(), 24, "블록이 모두 다시 붙는다")
	assert_eq(_visible_armor(boss), 24)
	assert_eq(boss.hp, boss.data.max_hp, "체력이 다시 찬다")
	assert_eq(boss.phase, 1)
	assert_false(arena.is_gate_locked(), "성문이 열린다")
	assert_false(arena.fighting)
	await wait_seconds(Game.RESPAWN_DELAY + 0.5)
	await _hold(10)
	# 성을 떠나 6초가 지나도 처음으로 돌아간다.
	arena = await _enter_courtyard()
	boss = arena.boss
	_hit(boss, boss.data.max_hp * 0.1)
	arena.gate.unlock()
	_place(game.player, arena.castle.gate_center + Vector3(0, 0.3, 30.0))
	assert_true(await _hold_until(func() -> bool: return not arena.fighting, int((GiantRekoArena.LEAVE_TIME + 2.0) * 60.0)),
		"떠나면 처음으로")
	assert_true(boss.dormant)
	assert_eq(boss.armor_left(), 24)
	# 첫 처치 보상
	arena = await _enter_courtyard()
	boss = arena.boss
	_hit(boss, 999999.0)
	_hit(boss, 999999.0)
	_hit(boss, 999999.0)
	await wait_physics_frames(3)
	assert_false(boss.is_alive(), "쓰러뜨렸다")
	assert_true(GameState.boss_defeated(&"giant_reko"), "처치 기록")
	assert_true(GameState.titles.has(GiantRekoArena.TITLE), "칭호")
	assert_true(GameState.titles.has(GiantRekoArena.TITLE_DIPLOMA), "수료증 칭호")
	assert_eq(TitleDB.title_name(GiantRekoArena.TITLE_DIPLOMA), "챕터 5 수료증")
	assert_eq(TitleDB.title_name(GiantRekoArena.TITLE), "렉오를 허문 자")
	assert_eq(GameState.item_count(&"reko_core"), 1, "렉오의 핵")
	assert_eq(GameState.item_count(&"giant_brick"), 3, "거대 블록")
	var stored: WeaponItem = null
	for it in GameState.warehouse:
		if it.custom_name == "렉오의 블록 창":
			stored = it
	assert_not_null(stored, "블록 창이 공방 창고로")
	if stored:
		assert_true(WeaponDrops.BOSS_REWARD_TIERS.has(stored.rarity), "전설~유니크")
	assert_true(GameState.boss_loot_pending(&"giant_reko"), "바닥에 「렉오의 돌격 소총」")
	var loot: WeaponPickup = null
	for n in runner.get_tree().root.find_children("*", "WeaponPickup", true, false):
		if (n as WeaponPickup).boss_loot == &"giant_reko":
			loot = n
	assert_not_null(loot, "쓰러진 자리에 무기 하나")
	if loot:
		assert_true(WeaponDrops.BOSS_REWARD_TIERS.has(loot.item.rarity), "전설~유니크")
		assert_true(ParegoLayout.in_courtyard(Vector2(loot.global_position.x, loot.global_position.z)), "안뜰 안")
	assert_false(arena.is_gate_locked(), "성문이 열린다")
	assert_eq(game.parego.boss_marker(), Vector2.INF, "해골 표식이 사라진다")
	assert_eq(game.parego.find_children("*", "RegionPortal", true, false).size(), 2, "돌아가는 포탈과 식시티 포탈")
	await wait_frames(2)
	assert_true(game.parego.sik_portal.is_open_for(game.player), "쓰러뜨리면 왕좌 옆 식시티 포탈이 열린다")
