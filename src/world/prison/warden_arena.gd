class_name WardenArena
extends Node3D
## 감옥(7지역) 정문 앞 광장: 보스 「교도관 대표」와 싸우는 곳(사장님 결정: 교도관 대표와 싸워 이겨야 밖으로 나간다).
##  - 사장님 말: "보스방들어가면 일단 보스 없고 뒤에 경비원들계속 쫒아오고 철문이 조금씩 닫히는게 보여 긴장감 조성이야
##    경비원들 문중간쯤 왔을때 철문이 쾅 하고 닫혀 경비원들 다 죽고 아이템은 안나와".
##    광장에 들어서면 처음엔 아무도 없고(대표는 아직 없다) 들어온 철문이 조금씩 내려온다(CLOSE_TIME초, 눈으로만 보인다).
##    쫓아온 교도관이 철문 한가운데(SLAM_REACH m 안)에 오거나 다 내려오면, 플레이어가 광장 안에 완전히 들어와 있을 때
##    철문이 쾅 닫히고 쫓아온 교도관은 모두 깔려 쓰러진다(전리품·경험치 없음, PrisonGuard.crush). 잠깐 뒤 대표가 나타나 싸움이 시작된다.
##    철문이 다 닫히기 전에 플레이어가 광장 밖으로 되돌아 나가면 철문이 다시 올라간다(문에 끼거나 밖에 갇히지 않는다).
##    안에 있던 몬스터는 곧바로 흩어져 사라지고, 싸우는 동안 들어온 몬스터도 사라진다(대표가 호루라기로 부른 교도관은 빼고).
##    광장 밖에서 한 공격은 무효다(BossRoom). 경보(PrisonAlarm)는 광장에 들어서면 그친다 — 이제부터는 대표와의 싸움이다.
##  - 쓰러지거나 광장을 떠나 LEAVE_TIME이 지나면 싸움이 처음으로 돌아간다(대표는 사라지고, 다음에 들어오면 철문 연출부터 다시).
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
## 철문이 천천히 내려오는 시간(이만큼 지나면 쫓아오는 교도관이 없어도 쾅 닫힌다)과 그동안 내려오는 정도(끝까지는 쾅에서)
const CLOSE_TIME := 4.0
const CREEP_MAX := 0.7
## 철문이 CREEP_MAX까지 내려오는 시간(처음에 눈에 띄게 내려오고, 그 뒤 쾅을 기다린다)
const CREEP_TIME := 2.0
## 교도관이 철문 한가운데에서 이만큼 안에 오면 쾅(m)
const SLAM_REACH := 2.4
## 쾅 하려면 플레이어가 광장 안쪽으로 이만큼 들어와 있어야 한다(m, 철문에 끼지 않게)
const SLAM_INSET := 2.5
## 쾅 하고 대표가 나타나기까지(초)
const BOSS_DELAY := 1.4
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
## 철문 연출 단계: 0 기다림 · 1 철문이 천천히 내려오는 중 · 2 쾅(대표가 나타나기를 기다림) · 3 싸움
var phase: int = 0
var _close_t: float = 0.0
var _intro_left: float = 0.0
## 마지막 쾅에 깔린 교도관 수(시험용)
var crushed_count: int = 0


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
	# 대표는 처음부터 서 있지 않다: 광장에 들어와 철문이 쾅 닫힌 뒤 나타난다(slam_gate).
	if GameState.boss_defeated(BOSS_ID) and GameState.boss_loot_pending(BOSS_ID):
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
	var hint := "수갑 던지기는 붉은 줄을 보고 옆으로 · 탐조등이 비추면 달려서 빛 밖으로 달아나거나 굴러서 빠져나가라 · 가슴의 호루라기가 약점"
	var left := b.summons_alive()
	if left > 0:
		hint = "호루라기로 부른 교도관 %d명 — 대표를 계속 때릴 수 있다 · %s" % [left, hint]
	if b.enraged:
		hint = "비상 사태! 더 세고 빠르다 · " + hint
	return {"name": b.data.display_name, "ratio": b.health_ratio(), "phase": 2 if b.enraged else 1,
		"thresholds": [WardenBoss.ENRAGE_RATIO] as Array[float], "hint": hint, "hot": b.enraged or b.is_lighting()}


func _process(delta: float) -> void:
	if is_gate_locked() and phase != 2 and (not fighting or not is_boss_alive()):
		_open_gate()
	_sync_room()
	if player == null or not is_instance_valid(player):
		return
	if phase == 2:
		_intro_left -= delta
		if not player.alive:
			reset_fight()
		elif _intro_left <= 0.0:
			_boss_enters()
		return
	if not fighting:
		_run_closing(delta)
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


## 철문 연출: 플레이어가 광장에 들어오면 철문이 천천히 내려오고, 쫓아온 교도관이 철문 한가운데에 오면(또는 다 내려오면) 쾅.
func _run_closing(delta: float) -> void:
	if GameState.boss_defeated(BOSS_ID) or not player.alive:
		_cancel_closing()
		return
	if phase == 0:
		if player_inside(player):
			_begin_closing()
		return
	# 철문이 다 닫히기 전에 되돌아 나갔다: 철문이 다시 올라간다.
	if not contains(player.global_position, 0.0):
		_cancel_closing()
		return
	_close_t += delta
	if gate:
		gate.creep = minf(_close_t / CREEP_TIME, 1.0) * CREEP_MAX
	var deep := contains(player.global_position, SLAM_INSET)
	if deep and (_close_t >= CLOSE_TIME or guard_at_gate()):
		slam_gate()


func _begin_closing() -> void:
	phase = 1
	_close_t = 0.0
	var n := clear_room_monsters()
	if n > 0:
		GameEvents.notify("광장 안에 있던 몬스터 %d마리가 흩어져 사라졌다" % n, GameEvents.NoticeKind.INFO)
	var al := get_tree().get_first_node_in_group(&"prison_alarm") as PrisonAlarm
	if al:
		al.calm(true)
	if gate:
		Sfx.play_at(&"cell_clang", gate.door_center + Vector3.UP * 3.0, 4.0, 0.45)
	GameEvents.notify("광장은 텅 비어 있다… 뒤에서 철문이 끼이익 내려온다! 교도관들이 문까지 쫓아온다 — 안쪽으로 더 들어가라",
		GameEvents.NoticeKind.WARNING)


func _cancel_closing() -> void:
	if phase != 1:
		return
	phase = 0
	_close_t = 0.0
	if gate:
		gate.creep = 0.0


## 쫓아온 교도관(대표가 부르지 않은 것)이 철문 한가운데 둘레(SLAM_REACH m)에 왔는지
func guard_at_gate() -> bool:
	if gate == null or not is_inside_tree():
		return false
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var g := e as PrisonGuard
		if g == null or not g.is_alive() or g.summoned or g.is_queued_for_deletion():
			continue
		if Vector2(g.global_position.x - gate.door_center.x, g.global_position.z - gate.door_center.z).length() <= SLAM_REACH:
			return true
	return false


## 철문이 쾅 닫힌다: 쫓아온 교도관(몰려온 교도관·플레이어를 쫓던 교도관·정문 길 위의 교도관)은 모두 깔려 쓰러진다
## (전리품·경험치 없음). 잠깐 뒤 대표가 나타난다. 깔린 수를 돌려준다.
func slam_gate() -> int:
	phase = 2
	_intro_left = BOSS_DELAY
	if gate:
		gate.creep = 0.0
		gate.lock()
		Sfx.play_at(&"cell_clang", gate.door_center + Vector3.UP * 2.0, 8.0, 0.55)
		Sfx.play_at(&"wall_crash", gate.door_center + Vector3.UP * 1.0, 6.0, 0.7)
	crushed_count = 0
	if is_inside_tree():
		for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
			var g := e as PrisonGuard
			if g == null or not g.is_alive() or g.summoned or g.is_queued_for_deletion() or g.is_tower():
				continue
			var at := Vector2(g.global_position.x, g.global_position.z)
			var k := PrisonLayout.kind_at(PrisonLayout.cell_at(at))
			if g.rushing or g.corner_chaser or (g.is_engaged() and g.target == player) or k == "R" or k == "G":
				g.crush()
				crushed_count += 1
	if player:
		player.camera_rig.add_trauma(0.45)
	GameEvents.notify("철문이 쾅 닫혔다!%s" % (" 쫓아오던 교도관 %d명이 철문에 깔렸다" % crushed_count if crushed_count > 0 else ""),
		GameEvents.NoticeKind.WARNING)
	return crushed_count


## 대표가 나타나 싸움이 시작된다(짧은 등장: 쾅 소리·먼지·이름).
func _boss_enters() -> void:
	phase = 3
	spawn_boss()
	var b := active_boss()
	if b == null:
		return
	CombatFx.impact(b, b.global_position + Vector3.UP * 1.2, Color(0.75, 0.75, 0.8), 1.4, 0.8)
	Sfx.play_at(&"wall_crash", b.global_position + Vector3.UP, 6.0, 0.5)
	b.awaken(player)


func _on_awakened() -> void:
	if fighting:
		return
	phase = 3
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
	var keep: Array[Enemy] = []
	if boss and is_instance_valid(boss):
		keep = boss.summons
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
	var was := fighting or phase != 0
	phase = 0
	_close_t = 0.0
	if gate:
		gate.creep = 0.0
	# 대표는 사라진다: 다음에 광장에 들어오면 철문 연출부터 다시 한다.
	if boss and is_instance_valid(boss) and boss.is_alive():
		boss.clear_summons()
		boss.queue_free()
	boss = null
	fighting = false
	if was:
		fight_reset.emit()
	_open_gate()


func reset_if_idle() -> void:
	if not fighting and phase != 2 and boss and is_instance_valid(boss) and boss.is_alive() and not boss.dormant:
		boss.reset_fight()
	if phase == 1:
		_cancel_closing()


func _on_boss_died(_e: Enemy) -> void:
	fighting = false
	phase = 0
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
