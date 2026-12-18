class_name ErrorArena
extends Node3D
## 8지역 보스 싸움터 「오류의 방」: 「에#$이21^티*&!」 북쪽의 64m 네모 방. 보스 「오류」(이름 임시)가 가운데에서 등을 돌리고 기다린다.
## 2~7지역 보스방과 같은 규칙:
##  - 방 안으로 들어서면(벽 안쪽에서 INSIDE_INSET 넘어서면) 깨어나 싸움이 시작되고, 남쪽 문이 철창으로 잠긴다(IronGate).
##    밖의 몬스터는 들어오지 못한다(싸우는 동안 방에 들어온 몬스터는 곧바로 흩어져 사라진다).
##  - 방에 남아 있던 몬스터는 보스전이 시작되자마자 모두 사라진다(드랍·경험치 없음).
##  - 방 밖에서 한 공격은 무효다(BossRoom). 보스는 벽에 부딪혀 기절하지 않고, 방에 기둥은 없다.
##  - 철창은 보스를 쓰러뜨리거나 플레이어가 쓰러지면 열린다. 싸움이 아닐 때는 늘 열려 있다.
##  - 상대가 쓰러지거나 방을 떠나 LEAVE_TIME이 지나면 싸움이 처음으로 돌아간다(체력·거짓 체력바 시계가 처음으로, 훔친 버튼은 돌려준다).
##  - 처음 쓰러뜨리면: 처치 기록·칭호 둘(「챕터 8 수료증」·「버그를 잡은 자」)·오류의 핵·되찾은 버튼·은화, 공방 창고로 두 번째 무기,
##    그 자리에 무기 하나(보스 보상 무기는 전설~유니크 가운데 하나). 처치 기록은 저장되고 다시 나타나지 않는다.
##  - 9지역이 아직 없어 다음 지역 포탈은 없다.

signal fight_started
signal fight_reset
signal boss_defeated(first: bool)

const BOSS_ID := &"glitch_error"
const INSIDE_INSET := 1.2
const LEAVE_MARGIN := 4.0
const LEAVE_TIME := 6.0
## 첫 처치 은화(교도관 대표 9,000보다 높게)
const FIRST_KILL_SILVER := 11000
const TITLE := &"bug_catcher"
const TITLE_DIPLOMA := &"chapter8_diploma"

var world: RegionWorld
var player: Player
var boss: ErrorBoss
var rect := Rect2()
var center := Vector3.ZERO
var gate: IronGate = null
var fighting: bool = false
var cleared_at_start: int = 0
var cleared_intruders: int = 0

var _leave_timer: float = 0.0
var _sweep: float = 0.0


func setup(w: RegionWorld) -> void:
	world = w
	name = "ErrorArena"
	var half := BugLayout.ARENA_WALL * 0.5
	rect = BugLayout.ARENA.grow(-half)
	var c := rect.get_center()
	center = w.ground_point(c)
	gate = IronGate.new()
	var g := BugLayout.ARENA_GATE
	gate.setup(w.ground_point(g), Vector3.BACK)


func _ready() -> void:
	if gate and gate.get_parent() == null:
		add_child(gate)
	if world == null:
		return
	if not GameState.boss_defeated(BOSS_ID):
		spawn_boss()
	elif GameState.boss_loot_pending(BOSS_ID):
		_place_loot.call_deferred(Vector2(center.x, center.z))


func spawn_boss() -> void:
	if boss and is_instance_valid(boss):
		return
	boss = EnemyBody.create(BOSS_ID) as ErrorBoss
	if boss == null:
		return
	boss.room_rect = rect.grow(-INSIDE_INSET)
	boss.sealed_rects = sealed_area()
	add_child(boss)
	# 방 가운데에서 북쪽을 보고 서서, 들어오는 사람에게 등을 보인다.
	boss.global_position = center + Vector3(0, 0.1, -4.0)
	boss.rotation.y = 0.0
	boss.home_position = boss.global_position
	boss.home_yaw = boss.rotation.y
	boss.reset_physics_interpolation()
	boss.died.connect(_on_boss_died)
	boss.awakened.connect(_on_boss_awakened)


func active_boss() -> ErrorBoss:
	return boss if boss and is_instance_valid(boss) else null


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


## HUD 보스 체력바: 보이는 비율은 거짓말(LyingBar)이다. 진짜는 "true_ratio"에 따로 둔다(시험·주임 검사용, HUD는 쓰지 않는다).
## 안내 줄에 단서를 적는다: 정직한 순간에는 「정직」, 그 밖에는 몸 둘레 조각 수를 세라는 말. 훔친 버튼과 남은 시간도 보인다.
func boss_bar_state() -> Dictionary:
	if not shows_boss_bar():
		return {}
	var hint := ""
	if boss.is_truthful():
		hint = "【정직】 지금 체력바는 진짜다 · "
	else:
		hint = "거짓말 중(%s) — 진짜 체력은 몸 둘레 깨진 조각 %d/%d개 · " % [LyingBar.mode_name(boss.fight_time),
			boss.shards_shown(), LyingBar.SHARDS]
	var p := player if player and is_instance_valid(player) else null
	if p:
		var parts: Array[String] = []
		for b in p.stolen_buttons.stolen():
			parts.append("%s %d초" % [StolenButtons.button_name(b), ceili(p.stolen_buttons.time_left(b))])
		if not parts.is_empty():
			hint += "도둑맞은 버튼: %s · " % ", ".join(PackedStringArray(parts))
	if boss.is_warp_warning():
		hint += "회색 네모 밖으로! · "
	hint += "약점: 가슴의 깨진 핵"
	# 화면(BossBar·StolenButtonsHud)이 쓰는 값: 정직한 순간이 얼마나 남았는지(0..1), 버튼 훔치기 전조가 얼마나 찼는지(-1 없음),
	# 이번 전조가 시작된 뒤 굴러서 지켰는지(reach_guarded — 화면이 그 순간 「지켰다!」로 바꾼다)
	var truth_left := 0.0
	if boss.is_truthful():
		truth_left = 1.0 - fmod(maxf(boss.fight_time, 0.0), LyingBar.PERIOD) / LyingBar.TRUTH_TIME
	return {"name": boss.shown_name(), "ratio": boss.shown_ratio(), "true_ratio": boss.health_ratio(), "lying": not boss.is_truthful(),
		"phase": 2 if boss.enraged else 1, "thresholds": [ErrorBoss.ENRAGE_RATIO] as Array[float], "hint": hint,
		"hot": boss.enraged, "truth_left": truth_left, "lie_cycle": LyingBar.cycle_of(boss.fight_time),
		"reach": boss.reach_progress(), "reach_guarded": p != null and boss.rolled_since_reach(p), "steal_fight": true}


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
	_sweep -= delta
	if _sweep <= 0.0:
		_sweep = 0.5
		cleared_intruders += clear_room_monsters()
	if not contains(player.global_position, -LEAVE_MARGIN):
		_leave_timer += delta
		if _leave_timer > LEAVE_TIME:
			GameEvents.notify("%s이(가) 방 가운데로 돌아가 다시 멈췄다" % boss.data.display_name, GameEvents.NoticeKind.INFO)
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
	cleared_at_start = clear_room_monsters()
	if cleared_at_start > 0:
		GameEvents.notify("방 안에 있던 몬스터 %d마리가 깨진 조각으로 흩어져 사라졌다" % cleared_at_start, GameEvents.NoticeKind.INFO)
	var sub := "체력바가 거짓말을 한다 — 몸 둘레 조각을 세라 · 총 쏘기·정조준·가방 열기 버튼을 훔쳐 간다(ESC를 누르면 그동안은 된다)" \
		if first_sight else "%s 보스 · Lv %d" % [RegionDB.region_name(RegionDB.BUG), boss.data.level]
	GameEvents.announce("보스 · %s" % boss.data.display_name, sub, GameEvents.AnnounceKind.SYSTEM)
	Sfx.play_ui(&"boss_sting")
	if player_inside(player):
		_close_gate()
	_sync_room()
	fight_started.emit()


## 방 안의 몬스터를 없앤다(보스는 빼고). 드랍·경험치 없이 사라진다. 없앤 수를 돌려준다.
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
		CombatFx.impact(en, en.global_position + Vector3.UP, Color(0.85, 0.4, 0.85), 0.6, 0.4)
		en.queue_free()
		n += 1
	return n


func _close_gate() -> void:
	if gate and gate.lock():
		Sfx.play_at(&"cell_clang", gate.door_center + Vector3.UP * 2.0, 6.0, 0.9)
		GameEvents.notify("뒤에서 철창이 쾅 내려왔다! 밖의 몬스터는 들어오지 못한다 — %s을(를) 쓰러뜨려야 나갈 수 있다(쓰러지면 열린다)" %
			boss.data.display_name, GameEvents.NoticeKind.WARNING)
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
		var at := boss.global_position + Vector3(0, 0, 6.0) if is_instance_valid(boss) else center
		GameState.set_boss_loot(BOSS_ID, true)
		_place_loot(Vector2(at.x, at.z))
	boss_defeated.emit(first)


func _place_loot(at: Vector2) -> WeaponPickup:
	var item := BugDrops.boss_first_kill(BOSS_ID)
	if item == null or world == null or not is_inside_tree():
		return null
	var p := WeaponPickup.drop(self, item, world.ground_point(at) + Vector3.UP * 0.05)
	if p:
		p.boss_loot = BOSS_ID
		GameEvents.notify("%s이(가) %s [%s]을(를) 떨어뜨렸다" % [GameDB.enemy(BOSS_ID).display_name, item.display_name(),
			item.rarity_name()], GameEvents.NoticeKind.PICKUP)
	return p


## 최초 처치 확정 보상: 오류의 핵, 되찾은 버튼, 은화, 칭호 둘, 두 번째 무기는 공방 창고로(무기 하나는 그 자리에 떨어진다)
func _grant_first_kill() -> void:
	GameState.add_item(&"error_core", 1)
	GameState.add_item(&"stolen_button", 1)
	GameState.add_silver(FIRST_KILL_SILVER)
	GameState.grant_title(TITLE_DIPLOMA)
	GameState.grant_title(TITLE)
	var stored := BugDrops.boss_stored(BOSS_ID)
	var stored_text := ""
	if stored:
		GameState.store_reward(stored)
		stored_text = " · %s 「%s」(무기 공방 창고)" % [stored.rarity_name(), stored.display_name()]
	GameEvents.announce("보스 처치 · %s" % GameDB.enemy(BOSS_ID).display_name,
		"오류의 핵 · 되찾은 버튼 · %s · 칭호 「%s」·「%s」%s" % [Money.text(FIRST_KILL_SILVER),
			TitleDB.title_name(TITLE_DIPLOMA), TitleDB.title_name(TITLE), stored_text], GameEvents.AnnounceKind.DISCOVERY)
	Sfx.play_ui(&"unlock")
