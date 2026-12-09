class_name GochujangArena
extends Node3D
## 6지역 보스 싸움터 「고인돌 제단」: 식시티 북쪽. 높은 선돌을 빈틈없이 세운 네모 울(64m) 안쪽 바닥에, 북쪽으로 거대한 고인돌 제단이 있다.
## 남쪽 문 위에는 선돌 둘에 가로 돌을 얹은 문(세 돌 문)이 있고, 문은 통나무 창살(LogGate)로 잠긴다.
## 진행(사장님 결정 + 본부장 기본값):
##  1. 제단 앞에 부하 보스 「추장추장 고~추장」(Lv 140, 진짜 보스 아님)이 항아리를 끌어안고 쭈그려 앉아 있다.
##     울 안으로 들어서면(INSIDE_INSET 넘어서면) 깨어나 싸움이 시작되고 문이 통나무 창살로 잠긴다. 안에 있던 몬스터는 곧바로 흩어져 사라지고,
##     싸우는 동안 안으로 들어온 몬스터도 사라진다(2~5지역 보스방과 같은 규칙). 울 밖에서 한 공격은 무효다(BossRoom).
##  2. 고~추장이 쓰러지면 연출 한 박자(ENTRANCE_DELAY) 뒤 같은 싸움터에 진짜 보스 「고추장고추장 초~고추장」(Lv 150)이 고인돌 위에서
##     뛰어내려 곧바로 싸운다. 문은 그대로 잠겨 있다.
##  3. 초~고추장을 쓰러뜨리면 문이 열리고, 지역 보스 처치 기록·보상(무기 둘·핵·초고추장·은화·칭호 둘)은 초~고추장 기준이다.
##  - 상대가 쓰러지거나 울을 떠나 LEAVE_TIME이 지나면 싸움이 처음으로 돌아간다: 초~고추장은 사라지고 고~추장부터 다시
##    (고~추장만 잡고 나가도 다시 고~추장부터). 처치 기록은 저장되고, 쓰러뜨린 뒤에는 둘 다 다시 나타나지 않는다.
##  - 7지역이 아직 없어 다음 지역 포탈은 없다.

signal fight_started
signal fight_reset
signal chief_defeated
signal boss_arrived
signal boss_defeated(first: bool)

const CHIEF_ID := &"gochu_chief"
const BOSS_ID := &"cho_gochujang"
const INSIDE_INSET := 1.2
const LEAVE_MARGIN := 4.0
const LEAVE_TIME := 6.0
## 고~추장이 쓰러지고 초~고추장이 나타나기까지(초)
const ENTRANCE_DELAY := 3.0
## 첫 처치 은화(거대 렉오 5,500보다 높게)
const FIRST_KILL_SILVER := 7000
const TITLE := &"cho_emptier"
const TITLE_DIPLOMA := &"chapter6_diploma"
## 싸움 단계: 고~추장 · 초~고추장을 기다림 · 초~고추장
enum Stage { CHIEF, ENTRANCE, BOSS }

var world: RegionWorld
var player: Player
var chief: GochujangBoss
var boss: GochujangBoss
var rect := Rect2()
var center := Vector3.ZERO
var altar_at := Vector3.ZERO
var gate: LogGate = null
var gate_center := Vector3.ZERO
var fighting: bool = false
var stage: int = Stage.CHIEF
var cleared_at_start: int = 0
var cleared_intruders: int = 0

var _leave_timer: float = 0.0
var _sweep: float = 0.0
var _entrance: float = 0.0


func setup(w: SikWorld) -> void:
	world = w
	name = "GochujangArena"
	rect = SikLayout.ARENA_FLOOR
	center = w.ground_point(SikLayout.ARENA.get_center())
	altar_at = w.ground_point(SikLayout.ALTAR)
	gate_center = w.ground_point(SikLayout.ARENA_GATE)
	gate = LogGate.new()
	gate.setup(gate_center, Vector3.BACK, SikLayout.ARENA_GATE_W, SikLayout.ARENA_GATE_H)
	_build_site(w)


func _ready() -> void:
	if gate and gate.get_parent() == null:
		add_child(gate)
	if world == null:
		return
	if not GameState.boss_defeated(BOSS_ID):
		spawn_chief()
	elif GameState.boss_loot_pending(BOSS_ID):
		_place_loot.call_deferred(Vector2(center.x, center.z))


# --- 싸움터 모습: 선돌 울, 세 돌 문, 거대 고인돌 제단, 네 귀퉁이 화톳불 ---

func _build_site(w: SikWorld) -> void:
	var decor := w.decor
	var r := SikLayout.ARENA
	var y := center.y
	var step := 1.25
	var k := 0
	for side in 4:
		var a := r.position
		var b := Vector2(r.end.x, r.position.y)
		match side:
			1:
				a = Vector2(r.end.x, r.position.y)
				b = r.end
			2:
				a = r.end
				b = Vector2(r.position.x, r.end.y)
			3:
				a = Vector2(r.position.x, r.end.y)
				b = r.position
		var length := a.distance_to(b)
		var n := int(length / step)
		for i in n:
			var p := a.lerp(b, (float(i) + 0.5) / float(n))
			if side == 2 and absf(p.x - SikLayout.ARENA_GATE.x) < SikLayout.ARENA_GATE_W * 0.5 + 0.9:
				continue
			var xf := Transform3D(Basis(Vector3.UP, float(k) * 1.7), Vector3(p.x, y - 0.3, p.y)).scaled_local(Vector3(1.25, 1.85, 1.25))
			decor._add("menhir:%d" % (k % 6), SikKit.menhir(k % 6), xf, null, SikDecor.ROCK_END + 200.0)
			k += 1
		# 충돌: 벽 한 면(문 자리는 비운다)
		var mid := (a + b) * 0.5
		var along_x := absf(a.y - b.y) < 0.01
		if side == 2:
			var gx := SikLayout.ARENA_GATE.x
			var hw := SikLayout.ARENA_GATE_W * 0.5
			var left := Rect2(Vector2(r.position.x, r.end.y), Vector2(gx - hw - r.position.x, 0))
			var right := Rect2(Vector2(gx + hw, r.end.y), Vector2(r.end.x - gx - hw, 0))
			for seg: Rect2 in [left, right]:
				decor._box(Vector3(seg.get_center().x, y + 3.5, r.end.y), Vector3(seg.size.x, 8.0, SikLayout.ARENA_WALL))
		else:
			decor._box(Vector3(mid.x, y + 3.5, mid.y), Vector3(length if along_x else SikLayout.ARENA_WALL, 8.0,
				SikLayout.ARENA_WALL if along_x else length))
	# 세 돌 문: 문 양옆의 큰 선돌 둘과 그 위 가로 돌
	var g := SikLayout.ARENA_GATE
	for sx: float in [-1.0, 1.0]:
		var at := Vector3(g.x + sx * (SikLayout.ARENA_GATE_W * 0.5 + 0.9), y - 0.3, g.y)
		decor._add("menhir:2", SikKit.menhir(2), Transform3D(Basis(), at).scaled_local(Vector3(1.6, 2.1, 1.6)), null,
			SikDecor.ROCK_END + 200.0)
	decor._add("dolmen:0:2", SikKit.dolmen(0, 2), Transform3D(Basis(), Vector3(g.x, y + SikLayout.ARENA_GATE_H + 0.9, g.y))
		.scaled_local(Vector3(2.4, 0.9, 0.9)), null, SikDecor.ROCK_END + 200.0)
	# 거대 고인돌 제단(북쪽, 남쪽을 본다)
	decor._add("dolmen:3:0", SikKit.dolmen(3, 0), Transform3D(Basis(), altar_at), null, SikDecor.ROCK_END + 300.0)
	var half := SikKit.dolmen_half(3)
	var top := SikKit.dolmen_top(3)
	var th := float((SikKit.DOLMEN_SIZES[3] as Array)[3])
	decor._box(altar_at + Vector3(0, top - th * 0.5, 0), Vector3(half.x * 2.0, th, half.y * 2.0))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			decor._box(altar_at + Vector3(sx * half.x * 0.6, (top - th) * 0.5, sz * half.y * 0.5), Vector3(1.0, top - th, 1.2))
	# 네 귀퉁이 화톳불
	for c: Vector2 in [Vector2(r.position.x + 5, r.position.y + 5), Vector2(r.end.x - 5, r.position.y + 5),
			Vector2(r.position.x + 5, r.end.y - 5), Vector2(r.end.x - 5, r.end.y - 5)]:
		decor._solid("fire_pit", SikKit.fire_pit(), c, 0.0)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.55, 0.22)
		l.light_energy = 1.6
		l.omni_range = 12.0
		l.shadow_enabled = false
		l.position = Vector3(c.x, y + 1.2, c.y)
		add_child(l)


# --- 보스 ---

func _make(id: StringName) -> GochujangBoss:
	var e := EnemyBody.create(id) as GochujangBoss
	if e == null:
		return null
	e.room_rect = rect.grow(-INSIDE_INSET)
	e.sealed_rects = sealed_area()
	return e


func spawn_chief() -> void:
	if chief and is_instance_valid(chief) and chief.is_alive():
		return
	chief = _make(CHIEF_ID)
	if chief == null:
		return
	add_child(chief)
	chief.global_position = altar_at + Vector3(0, 0.1, SikKit.dolmen_half(3).y + 4.0)
	chief.rotation.y = 0.0
	chief.home_position = chief.global_position
	chief.home_yaw = chief.rotation.y
	chief.reset_physics_interpolation()
	chief.died.connect(_on_chief_died)
	chief.awakened.connect(_on_awakened)
	stage = Stage.CHIEF


## 진짜 보스가 고인돌 위에서 뛰어내려 곧바로 싸운다.
func spawn_boss() -> void:
	if boss and is_instance_valid(boss) and boss.is_alive():
		return
	boss = _make(BOSS_ID)
	if boss == null:
		return
	add_child(boss)
	boss.global_position = altar_at + Vector3(0, 0.1, SikKit.dolmen_half(3).y + 3.0)
	boss.rotation.y = 0.0
	boss.home_position = boss.global_position
	boss.home_yaw = boss.rotation.y
	boss.reset_physics_interpolation()
	boss.died.connect(_on_boss_died)
	boss.drop_in(SikKit.dolmen_top(3) + 0.5)
	stage = Stage.BOSS
	GameState.record_boss(BOSS_ID, "attempts")
	var first_sight := GameState.record_boss(BOSS_ID, "seen")
	var sub := "고~추장이 쓰러지자 고인돌 위에서 뛰어내렸다 · 체력 절반에 초고추장을 들이켠다" if first_sight \
		else "%s 보스 · Lv %d" % [RegionDB.region_name(RegionDB.SIKCITY), boss.data.level]
	GameEvents.announce("보스 · %s" % boss.data.display_name, sub, GameEvents.AnnounceKind.SYSTEM)
	Sfx.play_ui(&"boss_sting")
	if player and is_instance_valid(player) and player.alive:
		boss.awaken(player)
	_sync_room()
	boss_arrived.emit()


## 지금 싸우는(또는 기다리는) 보스: 고~추장 또는 초~고추장
func active_boss() -> GochujangBoss:
	if stage == Stage.BOSS:
		return boss if boss and is_instance_valid(boss) else null
	return chief if chief and is_instance_valid(chief) else null


func is_boss_alive() -> bool:
	if stage == Stage.ENTRANCE:
		return true
	var b := active_boss()
	return b != null and b.is_alive()


func shows_boss_bar() -> bool:
	var b := active_boss()
	return fighting and stage != Stage.ENTRANCE and b != null and b.is_alive()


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
	# 쓰러져 사라진 추장이 남아 있을 수 있으니 형을 정하지 않은 배열로 돌며 살아 있는지 먼저 본다.
	var list: Array = [chief, boss]
	for n: Variant in list:
		if n != null and is_instance_valid(n) and (n as GochujangBoss).is_alive():
			(n as GochujangBoss).room_sealed = is_gate_locked() or (gate == null and fighting)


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
		hint = "고추장을 먹는 중 — 지금이 빈틈이다!"
		hot = true
	else:
		hint = "박치기(돌진)는 막을 수 없다 — 옆으로 비켜라 · 체력 절반에 %s" % (
			"항아리의 고추장을 먹는다" if b.data.id == CHIEF_ID else "초고추장을 들이켠다")
	return {"name": b.data.display_name, "ratio": b.health_ratio(), "phase": 2 if b.enraged else 1,
		"thresholds": [GochujangBoss.FEAST_RATIO] as Array[float], "hint": hint, "hot": hot}


func _process(delta: float) -> void:
	if is_gate_locked() and (not fighting or not is_boss_alive()):
		_open_gate()
	_sync_room()
	if player == null or not is_instance_valid(player):
		return
	if not fighting:
		var c := active_boss()
		if c and c.is_alive() and player.alive and c.dormant and player_inside(player):
			c.awaken(player)
		return
	if not player.alive:
		reset_fight()
		return
	if stage == Stage.ENTRANCE:
		_entrance -= delta
		if _entrance <= 0.0:
			spawn_boss()
	if not is_gate_locked() and player_inside(player):
		_close_gate()
	_sweep -= delta
	if _sweep <= 0.0:
		_sweep = 0.5
		cleared_intruders += clear_room_monsters()
	if not contains(player.global_position, -LEAVE_MARGIN):
		_leave_timer += delta
		if _leave_timer > LEAVE_TIME:
			GameEvents.notify("추장들이 고인돌 제단으로 돌아갔다 — 다시 「추장추장 고~추장」부터다", GameEvents.NoticeKind.INFO)
			reset_fight()
	else:
		_leave_timer = 0.0


func _on_awakened() -> void:
	if fighting:
		return
	fighting = true
	_leave_timer = 0.0
	var first_sight := GameState.record_boss(CHIEF_ID, "seen")
	cleared_at_start = clear_room_monsters()
	if cleared_at_start > 0:
		GameEvents.notify("제단 안에 있던 몬스터 %d마리가 흩어져 사라졌다" % cleared_at_start, GameEvents.NoticeKind.INFO)
	var sub := "고추장 항아리를 든 부족 추장 · 체력 절반에 고추장을 퍼먹고 얼굴이 빨개진다" if first_sight \
		else "부하 보스 · Lv %d" % chief.data.level
	GameEvents.announce("부하 보스 · %s" % chief.data.display_name, sub, GameEvents.AnnounceKind.SYSTEM)
	Sfx.play_ui(&"boss_sting")
	if player_inside(player):
		_close_gate()
	_sync_room()
	fight_started.emit()


## 울 안의 몬스터를 없앤다(두 추장은 빼고). 드랍·경험치 없이 흩어져 사라진다. 없앤 수를 돌려준다.
func clear_room_monsters() -> int:
	if not is_inside_tree():
		return 0
	var n := 0
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var en := e as Enemy
		if en == null or en == chief or en == boss or en.is_queued_for_deletion() or not en.is_alive():
			continue
		if not contains(en.global_position, -0.5):
			continue
		CombatFx.impact(en, en.global_position + Vector3.UP, Color(0.8, 0.75, 0.6), 0.6, 0.4)
		en.queue_free()
		n += 1
	return n


func _close_gate() -> void:
	if gate and gate.lock():
		GameEvents.notify("문에 통나무 창살이 솟았다! 밖의 몬스터는 들어오지 못한다 — 추장들을 쓰러뜨려야 나갈 수 있다(쓰러지면 열린다)",
			GameEvents.NoticeKind.WARNING)
	_sync_room()


func _open_gate() -> void:
	if gate:
		gate.unlock()
	_sync_room()


## 싸움을 처음으로: 초~고추장은 사라지고, 고~추장이 다시(쓰러졌으면 새로) 제단 앞에 앉는다.
func reset_fight() -> void:
	_leave_timer = 0.0
	if boss and is_instance_valid(boss):
		if boss.is_alive():
			boss.queue_free()
		boss = null
	if chief and is_instance_valid(chief) and chief.is_alive():
		chief.reset_fight()
	elif not GameState.boss_defeated(BOSS_ID):
		chief = null
		spawn_chief()
	stage = Stage.CHIEF
	if fighting:
		fighting = false
		fight_reset.emit()
	_open_gate()


func reset_if_idle() -> void:
	if not fighting and chief and is_instance_valid(chief) and chief.is_alive() and not chief.dormant:
		chief.reset_fight()


func _on_chief_died(_e: Enemy) -> void:
	if not fighting:
		return
	stage = Stage.ENTRANCE
	_entrance = ENTRANCE_DELAY
	GameEvents.announce("「%s」이(가) 쓰러졌다" % GameDB.enemy(CHIEF_ID).display_name, "고인돌 위에서 커다란 그림자가 일어선다…",
		GameEvents.AnnounceKind.SYSTEM)
	if player and is_instance_valid(player) and player.global_position.distance_to(center) < 60.0:
		player.camera_rig.add_trauma(0.2)
	chief_defeated.emit()


## 초~고추장이 나타날 때까지 기다리지 않고 바로 부른다(테스트용).
func skip_entrance() -> void:
	if stage == Stage.ENTRANCE:
		_entrance = 0.0
		spawn_boss()


func _on_boss_died(_e: Enemy) -> void:
	fighting = false
	stage = Stage.BOSS
	_open_gate()
	var first := GameState.record_boss(BOSS_ID, "defeated")
	if first:
		_grant_first_kill()
		var at := boss.global_position + Vector3(0, 0, 6.0) if is_instance_valid(boss) else center
		GameState.set_boss_loot(BOSS_ID, true)
		_place_loot(Vector2(at.x, at.z))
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


## 최초 처치 확정 보상: 고추 대검(창고), 초~고추장의 핵, 초고추장 세 병, 은화, 칭호 둘
func _grant_first_kill() -> void:
	var stored := SikDrops.boss_stored(BOSS_ID)
	if stored:
		GameState.store_reward(stored)
	GameState.add_item(&"cho_core", 1)
	GameState.add_item(&"vinegar_gochujang", 3)
	GameState.add_silver(FIRST_KILL_SILVER)
	GameState.grant_title(TITLE_DIPLOMA)
	GameState.grant_title(TITLE)
	var stored_text := "%s 「%s」(무기 공방 창고)" % [stored.rarity_name(), stored.display_name()] if stored else ""
	GameEvents.announce("보스 처치 · %s" % GameDB.enemy(BOSS_ID).display_name,
		"%s · 초~고추장의 핵 · 초고추장 3 · %s · 칭호 「%s」·「%s」" % [stored_text, Money.text(FIRST_KILL_SILVER),
			TitleDB.title_name(TITLE_DIPLOMA), TitleDB.title_name(TITLE)], GameEvents.AnnounceKind.DISCOVERY)
	Sfx.play_ui(&"unlock")
