class_name WardenArena
extends Node3D
## 감옥(7지역) 정문 앞 광장: 보스 「교도관 대표」와 싸우는 곳(사장님 결정: 교도관 대표와 싸워 이겨야 밖으로 나간다).
##  - 대표는 광장 가운데에서 정문을 보고 서 있다. 광장 안으로 들어서면 돌아서며 싸움이 시작되고 들어온 철문이 철창으로 잠긴다.
##    안에 있던 몬스터는 곧바로 흩어져 사라지고, 싸우는 동안 들어온 몬스터도 사라진다(대표가 호루라기로 부른 교도관은 빼고).
##    광장 밖에서 한 공격은 무효다(BossRoom). 경보(PrisonAlarm)는 광장에 들어서면 그친다 — 이제부터는 대표와의 싸움이다.
##  - 쓰러지거나 광장을 떠나 LEAVE_TIME이 지나면 싸움이 처음으로 돌아간다(체력 가득, 부른 교도관은 사라진다).
##  - 쓰러뜨리면: 처치 기록·칭호 둘·핵·은화(처음 한 번), 그 자리에 무기 하나(전설~유니크), 정문이 열리고 정문 앞에 식시티로
##    돌아가는 포탈이 생긴다(대표를 쓰러뜨린 캐릭터에게만 보인다). 탈옥 성공!

signal fight_started
signal fight_reset
signal boss_defeated(first: bool)

const BOSS_ID := &"warden_chief"
const INSIDE_INSET := 1.2
const LEAVE_MARGIN := 4.0
const LEAVE_TIME := 6.0
## 첫 처치 은화(초~고추장 7,000보다 높게)
const FIRST_KILL_SILVER := 9000
const TITLE := &"prison_breaker"
const TITLE_DIPLOMA := &"chapter7_diploma"

var world: RegionWorld
var player: Player
var boss: WardenBoss
var rect := Rect2()
var center := Vector3.ZERO
var gate: IronGate = null
var fighting: bool = false
var cleared_at_start: int = 0
var cleared_intruders: int = 0
## 정문 밖으로 나가는 포탈(대표를 쓰러뜨린 캐릭터에게만 보인다)
var portal: RegionPortal
## 정문 문짝(쓰러뜨리면 열린다)
var main_doors: Node3D

var _leave_timer: float = 0.0
var _sweep: float = 0.0


func setup(w: RegionWorld, floor_rect: Rect2, gate_at: Vector3) -> void:
	world = w
	name = "WardenArena"
	rect = floor_rect
	center = Vector3(rect.get_center().x, 0.0, rect.get_center().y)
	gate = IronGate.new()
	gate.setup(gate_at, Vector3.BACK)
	portal = RegionPortal.new()
	portal.name = "PrisonExitPortal"
	portal.required_boss = BOSS_ID
	portal.destination = RegionDB.SIKCITY
	portal.position = Vector3(center.x, 0.0, rect.position.y + 4.5)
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
	_open_main_doors(GameState.boss_defeated(BOSS_ID))


func spawn_boss() -> void:
	if boss and is_instance_valid(boss) and boss.is_alive():
		return
	boss = EnemyBody.create(BOSS_ID) as WardenBoss
	if boss == null:
		return
	boss.room_rect = rect.grow(-INSIDE_INSET)
	boss.sealed_rects = sealed_area()
	add_child(boss)
	boss.global_position = center + Vector3(0, 0.1, -2.0)
	# 정문(북쪽)을 보고 서서, 들어오는 사람에게 등을 보인다.
	boss.rotation.y = 0.0
	boss.home_position = boss.global_position
	boss.home_yaw = boss.rotation.y
	boss.reset_physics_interpolation()
	boss.died.connect(_on_boss_died)
	boss.awakened.connect(_on_awakened)


func active_boss() -> WardenBoss:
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
		var passage := BossRoom.inner_passage(rect, gate.door_center, gate.door_normal, PyramidLayout.DOOR_W)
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
	var hint := "수갑 던지기는 붉은 줄을 보고 옆으로 · 탐조등이 비추면 빛 밖으로 달아나거나 기둥 뒤에 숨어라 · 가슴의 호루라기가 약점"
	var left := b.summons_alive()
	if left > 0:
		hint = "호루라기로 부른 교도관 %d명 — 대표를 계속 때릴 수 있다 · %s" % [left, hint]
	if b.enraged:
		hint = "비상 사태! 더 세고 빠르다 · " + hint
	return {"name": b.data.display_name, "ratio": b.health_ratio(), "phase": 2 if b.enraged else 1,
		"thresholds": [WardenBoss.ENRAGE_RATIO] as Array[float], "hint": hint, "hot": b.enraged or b.is_lighting()}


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
			GameEvents.notify("교도관 대표가 광장 가운데로 돌아갔다", GameEvents.NoticeKind.INFO)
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
		GameEvents.notify("광장 안에 있던 몬스터 %d마리가 흩어져 사라졌다" % cleared_at_start, GameEvents.NoticeKind.INFO)
	var al := get_tree().get_first_node_in_group(&"prison_alarm") as PrisonAlarm
	if al:
		al.calm(true)
	var sub := "감옥의 모든 교도관을 거느리는 대표 · 쓰러뜨려야 정문이 열린다" if first_sight \
		else "%s 보스 · Lv %d" % [RegionDB.region_name(RegionDB.PRISON), boss.data.level]
	GameEvents.announce("보스 · %s" % boss.data.display_name, sub, GameEvents.AnnounceKind.SYSTEM)
	Sfx.play_ui(&"boss_sting")
	if player_inside(player):
		_close_gate()
	_sync_room()
	fight_started.emit()


## 광장 안의 몬스터를 없앤다(대표와 대표가 부른 교도관은 빼고). 드랍·경험치 없이 사라진다. 없앤 수를 돌려준다.
func clear_room_monsters() -> int:
	if not is_inside_tree():
		return 0
	var n := 0
	var keep: Array[Enemy] = boss.summons if boss and is_instance_valid(boss) else []
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var en := e as Enemy
		if en == null or en == boss or keep.has(en) or en.is_queued_for_deletion() or not en.is_alive():
			continue
		if not contains(en.global_position, -0.5):
			continue
		CombatFx.impact(en, en.global_position + Vector3.UP, Color(0.7, 0.75, 0.85), 0.6, 0.4)
		en.queue_free()
		n += 1
	return n


func _close_gate() -> void:
	if gate and gate.lock():
		Sfx.play_at(&"cell_clang", gate.door_center + Vector3.UP * 2.0, 6.0, 0.7)
		GameEvents.notify("뒤에서 철창이 쾅 내려왔다! 밖의 교도관은 들어오지 못한다 — 교도관 대표를 쓰러뜨려야 나갈 수 있다(쓰러지면 열린다)",
			GameEvents.NoticeKind.WARNING)
	_sync_room()


func _open_gate() -> void:
	if gate:
		gate.unlock()
	_sync_room()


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
	if boss and is_instance_valid(boss):
		boss.clear_summons()
	_open_gate()
	var first := GameState.record_boss(BOSS_ID, "defeated")
	if first:
		_grant_first_kill()
		var at := boss.global_position + Vector3(0, 0, -4.0) if is_instance_valid(boss) else center
		GameState.set_boss_loot(BOSS_ID, true)
		_place_loot(Vector2(at.x, at.z))
		GameEvents.notify("정문이 열렸다! 정문 앞에 포탈이 생겼다 — 탈옥 성공(E로 타면 식시티로 돌아간다)", GameEvents.NoticeKind.INFO)
	_open_main_doors(true)
	boss_defeated.emit(first)


## 정문 문짝을 연다(위로 올라간다).
func _open_main_doors(open: bool) -> void:
	if main_doors == null:
		return
	if open:
		if main_doors.is_inside_tree():
			Sfx.play_at(&"cell_clang", main_doors.global_position + Vector3.UP * 3.0, 6.0, 0.5)
		main_doors.visible = false
		for c in main_doors.get_children():
			if c is StaticBody3D:
				(c as StaticBody3D).collision_layer = 0


func _place_loot(at: Vector2) -> WeaponPickup:
	var item := PrisonDrops.boss_first_kill(BOSS_ID)
	if item == null or world == null or not is_inside_tree():
		return null
	var p := WeaponPickup.drop(self, item, world.ground_point(at) + Vector3.UP * 0.05)
	if p:
		p.boss_loot = BOSS_ID
		GameEvents.notify("%s이(가) %s [%s]을(를) 떨어뜨렸다" % [GameDB.enemy(BOSS_ID).display_name, item.display_name(),
			item.rarity_name()], GameEvents.NoticeKind.PICKUP)
	return p


## 최초 처치 확정 보상: 교도관 대표의 핵, 금빛 호루라기, 은화, 칭호 둘, 두 번째 무기는 공방 창고로(무기 하나는 그 자리에 떨어진다)
func _grant_first_kill() -> void:
	GameState.add_item(&"warden_core", 1)
	GameState.add_item(&"golden_whistle", 1)
	GameState.add_silver(FIRST_KILL_SILVER)
	GameState.grant_title(TITLE_DIPLOMA)
	GameState.grant_title(TITLE)
	var stored := PrisonDrops.boss_stored(BOSS_ID)
	var stored_text := ""
	if stored:
		GameState.store_reward(stored)
		stored_text = " · %s 「%s」(무기 공방 창고)" % [stored.rarity_name(), stored.display_name()]
	GameEvents.announce("보스 처치 · %s" % GameDB.enemy(BOSS_ID).display_name,
		"교도관 대표의 핵 · 금빛 호루라기 · %s · 칭호 「%s」·「%s」%s" % [Money.text(FIRST_KILL_SILVER),
			TitleDB.title_name(TITLE_DIPLOMA), TitleDB.title_name(TITLE), stored_text], GameEvents.AnnounceKind.DISCOVERY)
	Sfx.play_ui(&"unlock")
