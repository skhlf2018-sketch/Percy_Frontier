class_name GiantRekoArena
extends Node3D
## 5지역 보스 전장 「블록성 안뜰」: 파레고 북쪽 블록성(ParegoCastle) 안의 73.6m 네모 안뜰. 북쪽 블록 왕좌에 「거대 렉오」(Lv 109)가
## 무너진 블록 더미처럼 앉아 잠들어 있다. 2~4지역 보스 방과 같은 규칙(사장님 결정: 보스는 성 안에 둔다):
##  - 안뜰로 들어서면(성벽 안쪽에서 INSIDE_INSET 넘어서면) 깨어나 싸움이 시작되고, 성문이 블록 창살로 잠긴다(BrickGate).
##    밖의 몬스터는 들어오지 못한다(창살이 막고, 싸우는 동안 안뜰에 들어온 몬스터는 곧바로 흩어져 사라진다).
##  - 안뜰에 남아 있던 몬스터는 보스전이 시작되자마자 모두 사라진다(드랍·경험치 없음). 보스가 떨어뜨린 블록에서 깨어난 꼬마 블록이는 남는다.
##  - 성 밖에서 한 공격은 무효다(GiantReko.room_rect). 싸움이 시작되는 선(INSIDE_INSET)과 공격이 유효한 범위는 다르다(BossRoom):
##    창살이 잠긴 뒤에는 잠긴 창살 안쪽 어디서든(성벽에 바짝 붙어도, 창살 바로 앞 성문 통로에서도) 들어간다.
##  - 창살은 보스를 쓰러뜨리거나 플레이어가 쓰러지면 열린다. 싸움이 아닐 때는 늘 열려 있다(갇혀 못 나가는 일이 없게).
##  - 상대가 쓰러지거나 안뜰을 떠나 6초가 지나면 싸움이 처음으로 돌아간다(떨어진 블록이 다시 붙고 깨어난 꼬마도 사라진다).
##  - 처음 쓰러뜨리면 전용 보상(유니크 블록 창 「렉오의 블록 창」은 공방 창고로, 렉오의 핵, 거대 블록, 은화, 칭호)을 확정으로 주고,
##    그 자리에 유니크 돌기 소총 「렉오의 돌격 소총」을 떨어뜨린다(보스 보상 무기는 전설~유니크 가운데 하나로 나온다).
##    처치 기록은 저장되고 다시 나타나지 않는다.
##  - 쓰러뜨리면 왕좌 옆에 6지역 「식시티」로 가는 포탈이 열린다(SikWorld.place_entry_portal, 쓰러뜨린 캐릭터에게만).

signal fight_started
signal fight_reset
signal boss_defeated(first: bool)

const BOSS_ID := &"giant_reko"
const INSIDE_INSET := 1.2
const LEAVE_MARGIN := 4.0
const LEAVE_TIME := 6.0
## 첫 처치 은화(파멸된 로봇 4,500보다 높게)
const FIRST_KILL_SILVER := 5500
const TITLE := &"reko_breaker"
## 사장님이 정한 두 번째 칭호(첫 처치 때 함께 준다).
const TITLE_DIPLOMA := &"chapter5_diploma"

var world: RegionWorld
var castle: ParegoCastle
var player: Player
var boss: GiantReko
var rect := Rect2()
var center := Vector3.ZERO
var throne_at := Vector3.ZERO
var gate: BrickGate = null
var fighting: bool = false
## 보스전이 시작될 때 없앤 몬스터 수 / 싸우는 동안 안뜰에 들어와 없앤 몬스터 수(테스트용)
var cleared_at_start: int = 0
var cleared_intruders: int = 0

var _leave_timer: float = 0.0
var _sweep: float = 0.0


func setup(w: RegionWorld, c: ParegoCastle) -> void:
	world = w
	castle = c
	name = "GiantRekoArena"
	rect = c.courtyard()
	center = c.courtyard_center
	throne_at = c.throne_at
	gate = c.gate


func _ready() -> void:
	if world == null:
		return
	if not GameState.boss_defeated(BOSS_ID):
		spawn_boss()
	elif GameState.boss_loot_pending(BOSS_ID):
		_place_loot.call_deferred(Vector2(center.x, center.z))


func spawn_boss() -> void:
	if boss and is_instance_valid(boss):
		return
	boss = EnemyBody.create(BOSS_ID) as GiantReko
	if boss == null:
		return
	boss.room_rect = rect.grow(-INSIDE_INSET)
	boss.sealed_rects = sealed_area()
	add_child(boss)
	# 왕좌 앞에서 성문(남쪽)을 보고 앉아 있다.
	boss.global_position = throne_at + Vector3.UP * 0.1
	boss.rotation.y = PI
	boss.home_position = boss.global_position
	boss.home_yaw = boss.rotation.y
	boss.reset_physics_interpolation()
	boss.died.connect(_on_boss_died)
	boss.awakened.connect(_on_boss_awakened)


func is_boss_alive() -> bool:
	return boss != null and is_instance_valid(boss) and boss.is_alive()


func shows_boss_bar() -> bool:
	return fighting and is_boss_alive()


func contains(p: Vector3, inset: float = 0.0) -> bool:
	return rect.grow(-inset).has_point(Vector2(p.x, p.z))


func player_inside(p: Node3D) -> bool:
	return p != null and is_instance_valid(p) and contains(p.global_position, INSIDE_INSET)


func is_gate_locked() -> bool:
	return gate != null and gate.is_locked


## 창살이 잠긴 동안 성 안으로 치는 자리: 안뜰 전체(성벽 안쪽 면까지)와 잠긴 창살 안쪽의 성문 통로.
## 창살은 성벽 두께 가운데에 있으므로 창살 밖(성문 바깥 절반·성 밖)은 들지 않는다.
func sealed_area() -> Array[Rect2]:
	var out: Array[Rect2] = [rect]
	if gate:
		var passage := BossRoom.inner_passage(rect, gate.door_center, gate.door_normal, gate.width)
		if passage.has_area():
			out.append(passage)
	return out


## 보스에게 창살이 잠겼는지 알린다(잠긴 동안은 잠긴 창살 안쪽 어디서든 공격이 들어간다). 창살이 없으면 싸우는 동안.
func _sync_room() -> void:
	if is_boss_alive():
		boss.room_sealed = is_gate_locked() or (gate == null and fighting)


func boss_bar_state() -> Dictionary:
	if not shows_boss_bar():
		return {}
	var hint := ""
	var hot := false
	if boss.core_exposed():
		hint = "가슴의 「핵 블록」이 드러났다 — 가슴을 노려라 · 남은 블록 %d" % boss.armor_left()
		hot = true
	else:
		hint = "때릴 때마다 블록이 떨어진다(꼬마 블록이 %d/%d) · 남은 블록 %d · 머리 꼭대기 금빛 돌기를 노려라" % [
			boss.minions_alive(), GiantReko.MAX_MINIONS, boss.armor_left()]
	return {"name": boss.data.display_name, "ratio": boss.health_ratio(), "phase": boss.phase,
		"thresholds": [GiantReko.PHASE2_RATIO, GiantReko.PHASE3_RATIO] as Array[float], "hint": hint, "hot": hot}


func _process(delta: float) -> void:
	if is_gate_locked() and (not fighting or not is_boss_alive()):
		_open_gate()
	_sync_room()
	if not is_boss_alive() or player == null or not is_instance_valid(player):
		return
	if not fighting:
		if player.alive and boss.dormant and player_inside(player):
			boss.awaken(player)
		return
	if not player.alive:
		reset_fight()
		return
	if not is_gate_locked() and player_inside(player):
		_close_gate()
	# 싸우는 동안 안뜰에 들어온 몬스터(보스가 떨어뜨린 꼬마 말고)는 곧바로 흩어져 사라진다.
	_sweep -= delta
	if _sweep <= 0.0:
		_sweep = 0.5
		cleared_intruders += clear_room_monsters()
	if not contains(player.global_position, -LEAVE_MARGIN):
		_leave_timer += delta
		if _leave_timer > LEAVE_TIME:
			GameEvents.notify("%s이(가) 다시 왕좌에 무너져 앉았다" % boss.data.display_name, GameEvents.NoticeKind.INFO)
			reset_fight()
	else:
		_leave_timer = 0.0


func _on_boss_awakened() -> void:
	if fighting:
		return
	fighting = true
	_leave_timer = 0.0
	GameState.record_boss(BOSS_ID, "attempts")
	var first_sight := GameState.record_boss(BOSS_ID, "seen")
	# 안뜰에 남은 몬스터는 보스전이 시작되자마자 사라진다(4지역 보스방과 같은 규칙).
	cleared_at_start = clear_room_monsters()
	if cleared_at_start > 0:
		GameEvents.notify("안뜰에 있던 몬스터 %d마리가 블록으로 흩어져 사라졌다" % cleared_at_start, GameEvents.NoticeKind.INFO)
	var sub := "때릴 때마다 몸의 블록이 떨어져 꼬마 블록이로 깨어난다 · 65%%에 가슴의 핵 블록이 드러난다" if first_sight \
		else "%s 보스 · Lv %d" % [RegionDB.region_name(RegionDB.PAREGO), GiantReko.FIXED_LEVEL]
	GameEvents.announce("보스 · %s" % boss.data.display_name, sub, GameEvents.AnnounceKind.SYSTEM)
	Sfx.play_ui(&"boss_sting")
	if player_inside(player):
		_close_gate()
	_sync_room()
	fight_started.emit()


## 안뜰의 몬스터를 없앤다(보스와 보스가 떨어뜨린 꼬마는 빼고). 드랍·경험치 없이 흩어져 사라진다. 없앤 수를 돌려준다.
func clear_room_monsters() -> int:
	if not is_inside_tree():
		return 0
	var n := 0
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var en := e as Enemy
		if en == null or en == boss or en.is_queued_for_deletion() or not en.is_alive():
			continue
		if boss and is_instance_valid(boss) and boss.minions.has(en):
			continue
		if not contains(en.global_position, -0.5):
			continue
		BrickDebris.burst(en, en.global_position + Vector3.UP * 0.6, en.global_position.y, [ParegoKit.AZURE, ParegoKit.WHITE], 8,
			1.4, 0.3)
		en.queue_free()
		n += 1
	return n


func _close_gate() -> void:
	if gate and gate.lock():
		GameEvents.notify("성문에 블록 창살이 솟았다! 밖의 몬스터는 들어오지 못한다 — 거대 렉오를 쓰러뜨려야 나갈 수 있다(쓰러지면 열린다)",
			GameEvents.NoticeKind.WARNING)
	_sync_room()


func _open_gate() -> void:
	if gate:
		gate.unlock()
	_sync_room()


func reset_fight() -> void:
	_leave_timer = 0.0
	if is_boss_alive():
		boss.reset_fight()
	if fighting:
		fighting = false
		fight_reset.emit()
	_open_gate()


func reset_if_idle() -> void:
	if not fighting and is_boss_alive() and not boss.dormant:
		boss.reset_fight()


func _on_boss_died(_e: Enemy) -> void:
	fighting = false
	_open_gate()
	var first := GameState.record_boss(BOSS_ID, "defeated")
	if first:
		_grant_first_kill()
		var at := boss.global_position + Vector3(0, 0, 7.0) if is_instance_valid(boss) else center
		GameState.set_boss_loot(BOSS_ID, true)
		_place_loot(Vector2(at.x, at.z))
	boss_defeated.emit(first)


func _place_loot(at: Vector2) -> WeaponPickup:
	var item := ParegoDrops.boss_first_kill(BOSS_ID)
	if item == null or world == null or not is_inside_tree():
		return null
	var p := WeaponPickup.drop(self, item, world.ground_point(at) + Vector3.UP * 0.05)
	if p:
		p.boss_loot = BOSS_ID
		GameEvents.notify("%s이(가) %s [%s]을(를) 떨어뜨렸다" % [GameDB.enemy(BOSS_ID).display_name, item.display_name(),
			item.rarity_name()], GameEvents.NoticeKind.PICKUP)
	return p


## 최초 처치 확정 보상: 블록 창(창고), 렉오의 핵, 거대 블록, 은화, 칭호
func _grant_first_kill() -> void:
	var stored := ParegoDrops.boss_stored(BOSS_ID)
	if stored:
		GameState.store_reward(stored)
	GameState.add_item(&"reko_core", 1)
	GameState.add_item(&"giant_brick", 3)
	GameState.add_silver(FIRST_KILL_SILVER)
	GameState.grant_title(TITLE_DIPLOMA)
	GameState.grant_title(TITLE)
	var stored_text := "%s 「%s」(무기 공방 창고)" % [stored.rarity_name(), stored.display_name()] if stored else ""
	GameEvents.announce("보스 처치 · %s" % GameDB.enemy(BOSS_ID).display_name,
		"%s · 렉오의 핵 · 거대 블록 3 · %s · 칭호 「%s」·「%s」" % [stored_text, Money.text(FIRST_KILL_SILVER), TitleDB.title_name(TITLE_DIPLOMA), TitleDB.title_name(TITLE)],
		GameEvents.AnnounceKind.DISCOVERY)
	Sfx.play_ui(&"unlock")
