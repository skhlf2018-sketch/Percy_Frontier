class_name ChoArena
extends Node3D
## 제단 밑 「식#@싯2347..?티」 북쪽 끝 「초~고추장의 둥지」: 6지역 진짜 보스 「고추장고추장 초~고추장」(Lv 150, 체력 52,000)과 싸우는 곳.
## 사장님 결정(새 흐름): 고~추장을 잡고 고추장 무기를 가방에 넣으면 바닥이 꺼져 제단 밑으로 떨어지고(유령이 무기를 가져간다),
## 길을 찾아 이곳에서 초~고추장과 싸운다. 이기면 포탈(식시티 고인돌 제단으로)이 생기고 초고추장 무기가 그 자리에 떨어진다.
##  - 초~고추장은 둥지 가운데에 쭈그려 앉아 기다린다. 둥지 안으로 들어서면 깨어나 싸움이 시작되고 문이 통나무 창살로 잠긴다.
##    안에 있던 몬스터는 곧바로 흩어져 사라지고, 싸우는 동안 들어온 몬스터도 사라진다. 둥지 밖에서 한 공격은 무효다(BossRoom).
##  - 쓰러지거나 둥지를 떠나 LEAVE_TIME이 지나면 싸움이 처음으로 돌아간다(체력 가득, 빨간 얼굴도 되돌아간다).
##  - 쓰러뜨리면: 처치 기록·칭호 둘·핵·초고추장·은화(지역 보스 기준, 처음 한 번), 그 자리에 「초~고추장의 고추 대검」,
##    둥지 북쪽에 식시티로 돌아가는 포탈(초~고추장을 쓰러뜨린 캐릭터에게만 보인다).

signal fight_started
signal fight_reset
signal boss_defeated(first: bool)

const BOSS_ID := &"cho_gochujang"
const INSIDE_INSET := 1.2
const LEAVE_MARGIN := 4.0
const LEAVE_TIME := 6.0
## 첫 처치 은화(거대 렉오 5,500보다 높게)
const FIRST_KILL_SILVER := 7000
const TITLE := &"cho_emptier"
const TITLE_DIPLOMA := &"chapter6_diploma"

var world: RegionWorld
var player: Player
var boss: GochujangBoss
var rect := Rect2()
var center := Vector3.ZERO
var gate: LogGate = null
var gate_center := Vector3.ZERO
var fighting: bool = false
var cleared_at_start: int = 0
var cleared_intruders: int = 0
## 식시티로 돌아가는 포탈(초~고추장을 쓰러뜨린 캐릭터에게만 보인다)
var portal: RegionPortal

var _leave_timer: float = 0.0
var _sweep: float = 0.0


func setup(w: RegionWorld, floor_rect: Rect2, gate_at: Vector3, gate_w: float, gate_h: float) -> void:
	world = w
	name = "ChoArena"
	rect = floor_rect
	center = Vector3(rect.get_center().x, 0.0, rect.get_center().y)
	gate_center = gate_at
	gate = LogGate.new()
	gate.setup(gate_center, Vector3.BACK, gate_w, gate_h)
	portal = RegionPortal.new()
	portal.name = "SikCityReturnPortal"
	portal.required_boss = BOSS_ID
	portal.destination = RegionDB.SIKCITY
	portal.frame_style = &"brick"
	portal.position = Vector3(center.x, 0.0, rect.position.y + 7.0)
	# 앞(+Z)이 둥지 가운데(남쪽)를 본다.
	portal.rotation.y = 0.0


func _ready() -> void:
	if gate and gate.get_parent() == null:
		add_child(gate)
	if portal and portal.get_parent() == null:
		add_child(portal)
	if world == null:
		return
	if not GameState.boss_defeated(BOSS_ID):
		spawn_boss()
	elif GameState.boss_loot_pending(BOSS_ID):
		_place_loot.call_deferred(Vector2(center.x, center.z))


func spawn_boss() -> void:
	if boss and is_instance_valid(boss) and boss.is_alive():
		return
	boss = EnemyBody.create(BOSS_ID) as GochujangBoss
	if boss == null:
		return
	boss.room_rect = rect.grow(-INSIDE_INSET)
	boss.sealed_rects = sealed_area()
	add_child(boss)
	boss.global_position = center + Vector3(0, 0.1, -4.0)
	boss.rotation.y = 0.0
	boss.home_position = boss.global_position
	boss.home_yaw = boss.rotation.y
	boss.reset_physics_interpolation()
	boss.died.connect(_on_boss_died)
	boss.awakened.connect(_on_awakened)


func active_boss() -> GochujangBoss:
	return boss if boss and is_instance_valid(boss) else null


func is_boss_alive() -> bool:
	var b := active_boss()
	return b != null and b.is_alive()


func shows_boss_bar() -> bool:
	return fighting and is_boss_alive()


func contains(p: Vector3, inset: float = 0.0) -> bool:
	return rect.grow(-inset).has_point(Vector2(p.x, p.z))


func player_inside(p: Node3D) -> bool:
	return p != null and is_instance_valid(p) and contains(p.global_position, INSIDE_INSET)


func is_gate_locked() -> bool:
	return gate != null and gate.is_locked


func sealed_area() -> Array[Rect2]:
	var out: Array[Rect2] = [rect]
	if gate:
		var passage := BossRoom.inner_passage(rect, gate.door_center, gate.door_normal, gate.width)
		if passage.has_area():
			out.append(passage)
	return out


func _sync_room() -> void:
	if is_boss_alive():
		boss.room_sealed = is_gate_locked() or (gate == null and fighting)


func boss_bar_state() -> Dictionary:
	if not shows_boss_bar():
		return {}
	var b := active_boss()
	var hint := ""
	var hot := false
	if b.enraged:
		var d: Dictionary = GochujangBoss.BUFFS[b.data.id]
		hint = "얼굴이 새빨개졌다! 공격력 +%d%% · 공격속도 +%d%% · 이동속도와 박치기 +%d%% · 머리 위 고추 장식을 노려라" % [
			roundi(float(d.attack) * 100.0), roundi(float(d.attack_speed) * 100.0), roundi(float(d.move) * 100.0)]
		hot = true
	elif b.is_feasting():
		hint = "초고추장을 들이켜는 중 — 지금이 빈틈이다!"
		hot = true
	else:
		hint = "박치기(돌진)는 막을 수 없다 — 옆으로 비켜라 · 체력 절반에 초고추장을 들이켠다"
	return {"name": b.data.display_name, "ratio": b.health_ratio(), "phase": 2 if b.enraged else 1,
		"thresholds": [GochujangBoss.FEAST_RATIO] as Array[float], "hint": hint, "hot": hot}


func _process(delta: float) -> void:
	if is_gate_locked() and (not fighting or not is_boss_alive()):
		_open_gate()
	_sync_room()
	if player == null or not is_instance_valid(player):
		return
	if not fighting:
		var b := active_boss()
		if b and b.is_alive() and player.alive and b.dormant and player_inside(player):
			b.awaken(player)
		return
	if not player.alive:
		reset_fight()
		return
	if not is_gate_locked() and player_inside(player):
		_close_gate()
	_sweep -= delta
	if _sweep <= 0.0:
		_sweep = 0.5
		cleared_intruders += clear_room_monsters()
	if not contains(player.global_position, -LEAVE_MARGIN):
		_leave_timer += delta
		if _leave_timer > LEAVE_TIME:
			GameEvents.notify("초~고추장이 둥지 가운데로 돌아갔다", GameEvents.NoticeKind.INFO)
			reset_fight()
	else:
		_leave_timer = 0.0


func _on_awakened() -> void:
	if fighting:
		return
	fighting = true
	_leave_timer = 0.0
	GameState.record_boss(BOSS_ID, "attempts")
	var first_sight := GameState.record_boss(BOSS_ID, "seen")
	cleared_at_start = clear_room_monsters()
	if cleared_at_start > 0:
		GameEvents.notify("둥지 안에 있던 몬스터 %d마리가 흩어져 사라졌다" % cleared_at_start, GameEvents.NoticeKind.INFO)
	var sub := "초고추장 병을 든 큰 추장 · 체력 절반에 초고추장을 들이켜고 얼굴이 빨개진다" if first_sight \
		else "%s 보스 · Lv %d" % [RegionDB.region_name(RegionDB.SIKCITY), boss.data.level]
	GameEvents.announce("보스 · %s" % boss.data.display_name, sub, GameEvents.AnnounceKind.SYSTEM)
	Sfx.play_ui(&"boss_sting")
	if player_inside(player):
		_close_gate()
	_sync_room()
	fight_started.emit()


## 둥지 안의 몬스터를 없앤다(초~고추장은 빼고). 드랍·경험치 없이 흩어져 사라진다. 없앤 수를 돌려준다.
func clear_room_monsters() -> int:
	if not is_inside_tree():
		return 0
	var n := 0
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var en := e as Enemy
		if en == null or en == boss or en.is_queued_for_deletion() or not en.is_alive():
			continue
		if not contains(en.global_position, -0.5):
			continue
		CombatFx.impact(en, en.global_position + Vector3.UP, Color(0.8, 0.75, 0.6), 0.6, 0.4)
		en.queue_free()
		n += 1
	return n


func _close_gate() -> void:
	if gate and gate.lock():
		GameEvents.notify("문에 통나무 창살이 솟았다! 밖의 몬스터는 들어오지 못한다 — 초~고추장을 쓰러뜨려야 나갈 수 있다(쓰러지면 열린다)",
			GameEvents.NoticeKind.WARNING)
	_sync_room()


func _open_gate() -> void:
	if gate:
		gate.unlock()
	_sync_room()


## 싸움을 처음으로: 초~고추장이 둥지 가운데로 돌아가 체력을 다 채운다.
func reset_fight() -> void:
	_leave_timer = 0.0
	if boss and is_instance_valid(boss) and boss.is_alive():
		boss.reset_fight()
	if fighting:
		fighting = false
		fight_reset.emit()
	_open_gate()


func reset_if_idle() -> void:
	if not fighting and boss and is_instance_valid(boss) and boss.is_alive() and not boss.dormant:
		boss.reset_fight()


func _on_boss_died(_e: Enemy) -> void:
	fighting = false
	_open_gate()
	var first := GameState.record_boss(BOSS_ID, "defeated")
	if first:
		_grant_first_kill()
		var at := boss.global_position + Vector3(0, 0, 6.0) if is_instance_valid(boss) else center
		GameState.set_boss_loot(BOSS_ID, true)
		_place_loot(Vector2(at.x, at.z))
		GameEvents.notify("둥지 북쪽에 포탈이 열렸다 — 식시티 고인돌 제단으로 돌아가는 길(E로 탄다)", GameEvents.NoticeKind.INFO)
	boss_defeated.emit(first)


func _place_loot(at: Vector2) -> WeaponPickup:
	var item := SikDrops.boss_first_kill(BOSS_ID)
	if item == null or world == null or not is_inside_tree():
		return null
	var p := WeaponPickup.drop(self, item, world.ground_point(at) + Vector3.UP * 0.05)
	if p:
		p.boss_loot = BOSS_ID
		GameEvents.notify("%s이(가) %s [%s]을(를) 떨어뜨렸다" % [GameDB.enemy(BOSS_ID).display_name, item.display_name(),
			item.rarity_name()], GameEvents.NoticeKind.PICKUP)
	return p


## 최초 처치 확정 보상: 초~고추장의 핵, 초고추장 세 병, 은화, 칭호 둘(무기는 그 자리에 떨어진다 — _place_loot)
func _grant_first_kill() -> void:
	GameState.add_item(&"cho_core", 1)
	GameState.add_item(&"vinegar_gochujang", 3)
	GameState.add_silver(FIRST_KILL_SILVER)
	GameState.grant_title(TITLE_DIPLOMA)
	GameState.grant_title(TITLE)
	GameEvents.announce("보스 처치 · %s" % GameDB.enemy(BOSS_ID).display_name,
		"초~고추장의 핵 · 초고추장 3 · %s · 칭호 「%s」·「%s」" % [Money.text(FIRST_KILL_SILVER),
			TitleDB.title_name(TITLE_DIPLOMA), TitleDB.title_name(TITLE)], GameEvents.AnnounceKind.DISCOVERY)
	Sfx.play_ui(&"unlock")
