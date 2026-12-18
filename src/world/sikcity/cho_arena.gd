class_name ChoArena
extends Node3D
## 제단 밑 「식#@싯2347..?티」 북쪽 끝 「초~고추장의 둥지」: 6지역 진짜 보스 「고추장고추장 초~고추장」(Lv 150, 체력 250,000)과 싸우는 곳.
## 사장님 결정(새 흐름): 고~추장을 잡고 고추장 무기를 가방에 넣으면 바닥이 꺼져 제단 밑으로 떨어지고(유령이 무기를 가져간다),
## 길을 찾아 이곳에서 초~고추장과 싸운다. 이기면 포탈(식시티 고인돌 제단으로)이 생기고 초고추장 무기가 그 자리에 떨어진다.
##  - 초~고추장은 둥지 가운데에 쭈그려 앉아 기다린다. 둥지 안으로 들어서면 깨어나 싸움이 시작되고 문이 통나무 창살로 잠긴다.
##    안에 있던 몬스터는 곧바로 흩어져 사라지고, 싸우는 동안 들어온 몬스터도 사라진다. 둥지 밖에서 한 공격은 무효다(BossRoom).
##  - 쓰러지거나 둥지를 떠나 LEAVE_TIME이 지나면 싸움이 처음으로 돌아간다(체력 가득, 빨간 얼굴도 되돌아간다).
##  - 되살아나기(사장님 결정): 아직 초~고추장을 깨지 못한 캐릭터가 처음 체력 250,000을 다 깎으면 죽지 않고, 고추장 무기를 훔쳐 갔던
##    유령이 마법으로 되살린다(ChoRevive 연출 약 3.6초, 조작 막고 무적). 체력 revive_hp()(기준 300,000 × 보스 체력 배율 = 600,000)로 다시 일어나고, 스포츠카
##    CAR_COUNT(3)대가 둥지로 달려 들어온다(체력 5,000, 한 번에 30). 본부장 기본값(사장님 확인 필요): 되살아난 초~고추장은 필살기를
##    먹은 상태 그대로 싸운다 / 스포츠카는 되살아날 때 한 번만 나오고 남아 있어도 초~고추장을 때릴 수 있다 / 초~고추장이 쓰러지면
##    남은 스포츠카는 사라진다 / 싸움이 처음으로 돌아가면 다시 250,000부터이고 되살아나기도 다시 한다.
##    되살아난 뒤 쓰러뜨려야 처치 기록·보상·포탈·무기가 나온다.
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
## 되살아난 초~고추장의 체력과 같이 나오는 스포츠카 수(사장님 결정)
## 되살아날 때 체력의 기준값(사장님 결정 300,000). 실제 값은 보스 체력 배율을 곱한 revive_hp()(EnemyPower).
const REVIVE_HP := 300000.0
const CAR_COUNT := 3
const CAR_ID := &"sports_car"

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
## 7지역 「세비(감옥)」으로 가는 포탈(돌아가는 포탈 옆, 초~고추장을 쓰러뜨린 캐릭터에게만 보인다)
var prison_portal: RegionPortal

## 되살아날 때 나온 스포츠카 / 되살리기 연출 / 되살아난 횟수(테스트용)
var cars: Array[Enemy] = []
var revive_scene: ChoRevive = null
var revive_count: int = 0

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
	prison_portal = RegionPortal.new()
	prison_portal.name = "PrisonPortal"
	prison_portal.required_boss = BOSS_ID
	prison_portal.destination = RegionDB.PRISON
	prison_portal.position = Vector3(center.x + 12.0, 0.0, rect.position.y + 7.0)
	prison_portal.rotation.y = 0.0


func _ready() -> void:
	if gate and gate.get_parent() == null:
		add_child(gate)
	if portal and portal.get_parent() == null:
		add_child(portal)
	if prison_portal and prison_portal.get_parent() == null:
		add_child(prison_portal)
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
	boss.revive_armed = revive_allowed()
	boss.died.connect(_on_boss_died)
	boss.awakened.connect(_on_awakened)
	boss.revive_requested.connect(_on_revive_requested)


## 이번 싸움에서 한 번 되살아나는지: 아직 초~고추장을 깨지 못한 캐릭터만(처음 잡을 때).
func revive_allowed() -> bool:
	return not GameState.boss_defeated(BOSS_ID)


func is_reviving() -> bool:
	return revive_scene != null and is_instance_valid(revive_scene) and revive_scene.is_playing()


## 살아 있는 스포츠카 수
func cars_alive() -> int:
	var n := 0
	for c in cars:
		if is_instance_valid(c) and c.is_alive():
			n += 1
	return n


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
	if b.reviving:
		return {"name": b.data.display_name, "ratio": b.health_ratio(), "phase": 2,
			"thresholds": [] as Array[float], "hint": "유령이 쓰러진 초~고추장에게 마법을 건다…!", "hot": true}
	if b.revived:
		var left := cars_alive()
		hint = "유령의 마법으로 되살아났다! 체력 %s%s" % [_num(revive_hp()), " · 스포츠카 %d대가 달린다 — 들이받기를 비켜라" % left if left > 0 else ""]
		return {"name": b.data.display_name, "ratio": b.health_ratio(), "phase": 3,
			"thresholds": [] as Array[float], "hint": hint, "hot": true}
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


## 둥지 안의 몬스터를 없앤다(초~고추장과 되살아날 때 나온 스포츠카는 빼고). 드랍·경험치 없이 흩어져 사라진다. 없앤 수를 돌려준다.
func clear_room_monsters() -> int:
	if not is_inside_tree():
		return 0
	var n := 0
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var en := e as Enemy
		if en == null or en == boss or cars.has(en) or en.is_queued_for_deletion() or not en.is_alive():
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
	_end_revive_scene()
	remove_cars()
	if boss and is_instance_valid(boss):
		boss.revive_armed = revive_allowed()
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
	_end_revive_scene()
	remove_cars()
	_open_gate()
	var first := GameState.record_boss(BOSS_ID, "defeated")
	if first:
		_grant_first_kill()
		var at := boss.global_position + Vector3(0, 0, 6.0) if is_instance_valid(boss) else center
		GameState.set_boss_loot(BOSS_ID, true)
		_place_loot(Vector2(at.x, at.z))
		GameEvents.notify("둥지 북쪽에 포탈 둘이 열렸다 — 식시티 고인돌 제단으로 돌아가는 길, 그리고 7지역 「%s」로 가는 길(E로 탄다)" %
			RegionDB.region_name(RegionDB.PRISON), GameEvents.NoticeKind.INFO)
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


# --- 되살아나기(처음 잡을 때 한 번) ---

func _on_revive_requested() -> void:
	if revive_scene and is_instance_valid(revive_scene):
		return
	GameEvents.notify("초~고추장이 쓰러졌다…? 아니, 무언가 다가온다!", GameEvents.NoticeKind.WARNING)
	revive_scene = ChoRevive.new()
	revive_scene.start(self, boss, player if player and is_instance_valid(player) else null)
	revive_scene.revived.connect(revive_now)
	add_child(revive_scene)


## 유령의 마법이 닿는 순간: 체력 300,000으로 일으키고 스포츠카를 부른다. 연출이 남은 동안은 공격하지 않는다.
func revive_now() -> void:
	var b := active_boss()
	if b == null or not b.reviving:
		return
	var left := ChoRevive.DURATION - ChoRevive.REVIVE_AT + 0.6
	b.revive(revive_hp(), left)
	revive_count += 1
	spawn_cars(left)
	GameEvents.announce("되살아났다! · %s" % b.data.display_name,
		"유령의 마법 · 체력 %s · 어디선가 스포츠카 %d대가 달려왔다!" % [_num(revive_hp()), CAR_COUNT], GameEvents.AnnounceKind.SYSTEM)


## 스포츠카를 둥지 네 귀퉁이 쪽에서 가운데를 보게 세운다(레벨은 보스와 같은 150).
func spawn_cars(grace: float = 0.0) -> void:
	remove_cars()
	var r := rect.grow(-INSIDE_INSET - 3.0)
	var spots: Array[Vector2] = [Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y),
		Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y)]
	for i in CAR_COUNT:
		var car := EnemyBody.create(CAR_ID)
		if car == null:
			continue
		if car is SportsCar:
			(car as SportsCar).room_rect = rect.grow(-INSIDE_INSET)
		add_child(car)
		var at := spots[i % spots.size()]
		var pos := Vector3(at.x, center.y, at.y)
		if world:
			pos = world.ground_point(at) + Vector3.UP * 0.1
		car.global_position = pos
		var to := center - pos
		car.rotation.y = atan2(-to.x, -to.z)
		car.home_position = pos
		car.home_yaw = car.rotation.y
		car.reset_physics_interpolation()
		car._spawn_grace = maxf(car._spawn_grace, grace)
		if player and is_instance_valid(player) and player.alive:
			car.alert(player)
		cars.append(car)
		CombatFx.impact(car, pos + Vector3.UP, Color(1.0, 0.4, 0.2), 0.8, 0.5)
	Sfx.play_at(&"overheat", center + Vector3.UP, 6.0, 1.5)


## 남은 스포츠카를 없앤다(드랍·경험치 없이).
func remove_cars() -> void:
	for c in cars:
		if is_instance_valid(c) and not c.is_queued_for_deletion():
			if c.is_alive() and c.is_inside_tree():
				CombatFx.impact(c, c.global_position + Vector3.UP, Color(0.8, 0.75, 0.6), 0.6, 0.4)
			c.queue_free()
	cars.clear()


func _end_revive_scene() -> void:
	if revive_scene and is_instance_valid(revive_scene):
		revive_scene._finish()
	revive_scene = null


static func _num(v: float) -> String:
	var s := str(roundi(v))
	var out := ""
	var n := s.length()
	for i in n:
		out += s[i]
		if (n - i - 1) % 3 == 0 and i < n - 1:
			out += ","
	return out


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


## 초~고추장이 되살아날 때의 체력: 기준 300,000에 보스 체력 배율(EnemyPower.HP_MULT)을 곱한 값(지금 600,000).
static func revive_hp() -> float:
	return EnemyPower.boss_hp(REVIVE_HP)
