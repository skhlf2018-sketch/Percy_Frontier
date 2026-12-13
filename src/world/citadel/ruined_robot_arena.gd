class_name RuinedRobotArena
extends Node3D
## 4지역 보스 전장 「왕좌의 방」: 기계성 안(실내 구역 CitadelWorld) 북쪽 끝의 큰 방(35m × 30m, 천장 14m).
## 방 북쪽 무너진 왕좌 앞에 「파멸된 로봇」이 무릎 꿇고 잠들어 있다. 방 규칙(사장님 결정):
##  - 방 안으로 들어서면(문턱을 INSIDE_INSET 넘어서면) 깨어나 싸움이 시작되고, 들어온 문이 철창으로 잠긴다(IronGate).
##    밖의 몬스터는 들어오지 못한다(철창이 막고, 싸우는 동안 방 안에 들어온 몬스터는 곧바로 꺼진다).
##  - 방 안에 남아 있던 몬스터(왕좌를 지키던 로봇 등)는 보스전이 시작되자마자 모두 꺼져 사라진다(드랍·경험치 없음).
##  - 방 밖(문 밖 통로)에서 한 공격은 무효다(RuinedRobot.room_rect, 스핑크스의 방 규칙과 같다). 싸움이 시작되는 선(INSIDE_INSET)과
##    공격이 유효한 범위는 다르다(BossRoom): 철창이 잠긴 뒤에는 잠긴 문 안쪽 어디서든(벽에 바짝 붙어도) 들어간다.
##  - 보스는 공격하지 않고 로봇 15마리를 부른다(RuinedRobot). 15마리를 다 쓰러뜨리면 정예 「고철 거인」 하나가 나오고,
##    그것까지 쓰러뜨리면 방벽이 꺼지고 「멈춘 심장」이 드러난다(그 뒤로는 더 부르지 않는다).
##  - 철창은 보스를 쓰러뜨리거나 플레이어가 쓰러지면 열린다. 싸움이 아닐 때는 늘 열려 있다(갇혀 못 나가는 일이 없게).
##  - 상대가 쓰러지거나 방을 떠나 6초가 지나면 싸움이 처음으로 돌아간다(부른 로봇도 사라지고 왕좌 지킴이가 다시 선다).
##  - 처음 쓰러뜨리면 전용 보상(탐사 도검 「멈춘 심장의 칼날」은 공방 창고로, 파멸된 핵, 파멸의 톱니, 은화, 칭호)을
##    확정으로 주고(도검과 아래 저격총의 등급은 전설~유니크 가운데 하나), 그 자리에 저격총 「파멸의 레일건」을 떨어뜨린다. 처치 기록은 저장되고 다시 나타나지 않는다.
##  - 왕좌 옆(next_portal_spot)에 5지역 파레고로 가는 포탈이 있다(CitadelWorld가 세운다. 보스를 쓰러뜨린 캐릭터에게만 보인다).

signal fight_started
signal fight_reset
signal boss_defeated(first: bool)

const BOSS_ID := &"ruined_robot"
const INSIDE_INSET := 0.9
const LEAVE_MARGIN := 4.0
const LEAVE_TIME := 6.0
const FIRST_KILL_SILVER := 4500
const TITLE := &"ruin_stopper"

var world: RegionWorld
var player: Player
var boss: RuinedRobot
var rect := Rect2()
var center := Vector3.ZERO
var throne_at := Vector3.ZERO
var gate: IronGate = null
var door_center := Vector3.INF
var door_normal := Vector3.BACK
var fighting: bool = false
## 왕좌를 지키던 로봇(보스전이 시작되면 꺼진다)
var guards: EncounterGroup
## 보스전이 시작될 때 없앤 몬스터 수(테스트용)
var cleared_at_start: int = 0
## 싸우는 동안 방에 들어와 꺼진 몬스터 수(테스트용)
var cleared_intruders: int = 0
## 다음 지역(5지역 파레고) 포탈 자리
var next_portal_spot := Vector3.ZERO

var _leave_timer: float = 0.0
var _sweep: float = 0.0


func setup_chamber(w: RegionWorld, chamber: Rect2, door_at := Vector3.INF, door_out := Vector3.BACK) -> void:
	world = w
	name = "RuinedRobotArena"
	rect = chamber
	door_center = door_at
	door_normal = door_out.normalized()
	center = Vector3(rect.get_center().x, 0.0, rect.get_center().y)
	throne_at = Vector3(center.x, 0.0, rect.position.y + 7.5)
	next_portal_spot = Vector3(center.x + 11.0, 0.0, rect.position.y + 3.0)


func _ready() -> void:
	if world == null:
		return
	_build_throne()
	if door_center != Vector3.INF:
		gate = IronGate.new()
		gate.setup(door_center, door_normal)
		add_child(gate)
	if not GameState.boss_defeated(BOSS_ID):
		spawn_boss()
		guards = EncounterGroup.new()
		guards.name = "ThroneGuards"
		guards.mix = CitadelLayout.THRONE_GUARDS
		guards.spread = 3.0
		guards.drop_height = 1.5
		guards.position = center + Vector3(0, 0, 3.0)
		add_child(guards)
	elif GameState.boss_loot_pending(BOSS_ID):
		_place_loot.call_deferred(Vector2(center.x, center.z))


func spawn_boss() -> void:
	if boss and is_instance_valid(boss):
		return
	boss = EnemyBody.create(BOSS_ID) as RuinedRobot
	if boss == null:
		return
	boss.room_rect = rect.grow(-INSIDE_INSET)
	boss.sealed_rects = sealed_area()
	for k in 10:
		var a := lerpf(-1.25, 1.25, float(k) / 9.0)
		var r := 9.0 + float(k % 2) * 3.5
		boss.spawn_points.append(throne_at + Vector3(sin(a) * r, 0.0, cos(a) * r))
	# 정예는 방 가운데(왕좌와 문 사이)에 나온다.
	boss.elite_point = Vector3(center.x, 0.0, center.z)
	add_child(boss)
	# 왕좌 앞에서 문(남쪽)을 보고 무릎 꿇고 있다.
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


## 철창이 잠긴 동안 방 안으로 치는 자리: 벽 가운데 줄까지의 방 전체(벽에 바짝 붙은 자리, 철창 바로 앞 문턱 안쪽 포함).
func sealed_area() -> Array[Rect2]:
	var out: Array[Rect2] = [rect]
	if door_center != Vector3.INF:
		var passage := BossRoom.inner_passage(rect, door_center, door_normal, CitadelLayout.DOOR_W)
		if passage.has_area():
			out.append(passage)
	return out


## 보스에게 문이 잠겼는지 알린다(잠긴 동안은 잠긴 문 안쪽 어디서든 공격이 들어간다). 문이 없는 방이면 싸우는 동안.
func _sync_room() -> void:
	if is_boss_alive():
		boss.room_sealed = is_gate_locked() or (gate == null and fighting)


func boss_bar_state() -> Dictionary:
	if not shows_boss_bar():
		return {}
	var hint := ""
	var hot := false
	if boss.guarded:
		hint = boss.guard_hint()
	else:
		hint = "방벽이 꺼졌다 — 가슴의 「멈춘 심장」을 노려라"
		hot = true
	return {"name": boss.data.display_name, "ratio": boss.health_ratio(), "phase": 1, "thresholds": [] as Array[float],
		"hint": hint, "hot": hot}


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
	# 싸우는 동안 방에 들어온 몬스터(부른 로봇 말고)는 곧바로 꺼진다.
	_sweep -= delta
	if _sweep <= 0.0:
		_sweep = 0.5
		cleared_intruders += clear_room_monsters()
	if not contains(player.global_position, -LEAVE_MARGIN):
		_leave_timer += delta
		if _leave_timer > LEAVE_TIME:
			GameEvents.notify("파멸된 로봇이 다시 고개를 떨구었다", GameEvents.NoticeKind.INFO)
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
	# 방 안에 남은 몬스터는 보스전이 시작되자마자 사라진다(사장님 결정).
	cleared_at_start = clear_room_monsters()
	if cleared_at_start > 0:
		GameEvents.notify("왕좌의 방에 있던 로봇 %d마리가 전원이 꺼져 사라졌다" % cleared_at_start, GameEvents.NoticeKind.INFO)
	var sub := "공격하지 않는 대신 로봇 15마리와 정예 하나를 부른다 · 모두 쓰러뜨리면 방벽이 꺼진다" if first_sight \
		else "%s 보스 · Lv %d" % [RegionDB.region_name(RegionDB.CITY), RuinedRobot.FIXED_LEVEL]
	GameEvents.announce("보스 · %s" % boss.data.display_name, sub, GameEvents.AnnounceKind.SYSTEM)
	Sfx.play_ui(&"boss_sting")
	if player_inside(player):
		_close_gate()
	_sync_room()
	fight_started.emit()


## 방 안의 몬스터를 없앤다(보스와 보스가 부른 로봇은 빼고). 드랍·경험치 없이 꺼져 사라진다. 없앤 수를 돌려준다.
func clear_room_monsters() -> int:
	if not is_inside_tree():
		return 0
	var n := 0
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var en := e as Enemy
		if en == null or en == boss or en.is_queued_for_deletion() or not en.is_alive():
			continue
		if boss and boss.minions.has(en):
			continue
		if not contains(en.global_position, -0.5):
			continue
		CombatFx.explosion(en, en.global_position + Vector3.UP * 0.8, 0.9, Color(0.6, 0.7, 1.0, 0.5))
		en.queue_free()
		n += 1
	return n


func _close_gate() -> void:
	if gate and gate.lock():
		GameEvents.notify("철창이 내려왔다! 밖의 몬스터는 들어오지 못한다 — 파멸된 로봇을 쓰러뜨려야 나갈 수 있다(쓰러지면 열린다)",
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
		if guards and is_instance_valid(guards):
			guards.reset()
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
	if guards and is_instance_valid(guards):
		guards.queue_free()
		guards = null
	var first := GameState.record_boss(BOSS_ID, "defeated")
	if first:
		_grant_first_kill()
		var at := boss.global_position + Vector3(0, 0, 6.0) if is_instance_valid(boss) else center
		GameState.set_boss_loot(BOSS_ID, true)
		_place_loot(Vector2(at.x, at.z))
	boss_defeated.emit(first)


func _place_loot(at: Vector2) -> WeaponPickup:
	var item := CityDrops.boss_first_kill(BOSS_ID)
	if item == null or world == null or not is_inside_tree():
		return null
	var p := WeaponPickup.drop(self, item, world.ground_point(at) + Vector3.UP * 0.05)
	if p:
		p.boss_loot = BOSS_ID
		GameEvents.notify("%s이(가) %s [%s]을(를) 떨어뜨렸다" % [GameDB.enemy(BOSS_ID).display_name, item.display_name(),
			item.rarity_name()], GameEvents.NoticeKind.PICKUP)
	return p


## 최초 처치 확정 보상: 탐사 도검(창고, 전설~유니크 가운데 하나 — 알림에는 실제 등급을 쓴다), 파멸된 핵, 파멸의 톱니, 은화, 칭호
func _grant_first_kill() -> void:
	var stored := CityDrops.boss_stored(BOSS_ID)
	if stored:
		GameState.store_reward(stored)
	GameState.add_item(&"ruin_core", 1)
	GameState.add_item(&"ruin_gear", 3)
	GameState.add_silver(FIRST_KILL_SILVER)
	GameState.grant_title(TITLE)
	GameEvents.announce("보스 처치 · %s" % GameDB.enemy(BOSS_ID).display_name,
		"%s 탐사 도검 「%s」(무기 공방 창고) · 파멸된 핵 · 파멸의 톱니 3 · %s · 칭호 「%s」" % [stored.rarity_name() if stored else "", stored.display_name() if stored else "",
			Money.text(FIRST_KILL_SILVER), TitleDB.title_name(TITLE)], GameEvents.AnnounceKind.DISCOVERY)
	Sfx.play_ui(&"unlock")


## 톱니바퀴 벽기둥 자리(밑면 가운데). 모두 방 바닥 밖(동서 벽 속)에 있다. 문과 겹치는 것은 뺀다.
func wall_pilasters() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var inset := CitadelLayout.WALL_T * 0.5 + 0.5 - 1.1
	for sx: float in [-1.0, 1.0]:
		for sz: float in [0.32, 0.78]:
			var p := Vector3(center.x + sx * (rect.size.x * 0.5 - inset), 0.0, rect.position.y + rect.size.y * sz)
			if door_center != Vector3.INF and Vector2(p.x - door_center.x, p.z - door_center.z).length() < 3.5:
				continue
			out.append(p)
	return out


# --- 무대 ---

## 무너진 왕좌(계단 셋과 높은 등받이, 금 간 붉은 등), 동서 벽에 반쯤 묻은 거대한 톱니바퀴 벽기둥 넷.
## 사장님 결정(2026-12): 보스방 안에는 기둥이 없다. 예전에 벽에서 4m 떨어져 서 있던 톱니바퀴 기둥을 벽 속으로 옮겼다
## (방으로 0.5m만 튀어나온다, wall_pilasters).
func _build_throne() -> void:
	var body := StaticBody3D.new()
	body.name = "ThroneColliders"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	var b := MeshKit.Builder.new()
	b.tangents = true
	b.grain = false
	b.default_bevel = 0.06
	var neon := MeshKit.Builder.new()
	var steel := Color(0.2, 0.21, 0.24)
	var back := Vector3(center.x, 0.0, rect.position.y + 1.6)
	for k in 3:
		b.box(back + Vector3(0, 0.25 + k * 0.5, 2.4 - k * 0.6), Vector3(12.0 - k * 2.0, 0.5, 3.0), steel.lightened(0.04 * k))
	b.box(back + Vector3(0, 5.5, 0.4), Vector3(7.0, 11.0, 1.2), steel)
	b.box(back + Vector3(-2.0, 9.6, 0.5), Vector3(3.0, 2.2, 1.3), steel.lightened(0.05), Basis(Vector3.BACK, 0.35))
	neon.box(back + Vector3(0, 6.0, 1.02), Vector3(0.2, 8.0, 0.05), Color(1.0, 0.15, 0.1))
	neon.box(back + Vector3(-1.4, 7.5, 1.02), Vector3(1.6, 0.15, 0.05), Color(1.0, 0.15, 0.1), Basis(Vector3.BACK, 0.6))
	_shape(body, back + Vector3(0, 0.75, 2.0), Vector3(12.0, 1.5, 3.0))
	_shape(body, back + Vector3(0, 5.5, 0.4), Vector3(7.0, 11.0, 1.2))
	# 거대한 톱니바퀴 벽기둥 넷(멈춰 있다): 벽 속에 반쯤 묻혀 방으로 0.5m만 튀어나온다.
	for p in wall_pilasters():
		var sx := signf(p.x - center.x)
		b.frustum(p, p + Vector3.UP * 14.0, 1.1, 1.1, 12, steel.darkened(0.1))
		_cyl(body, p + Vector3.UP * 7.0, 1.2, 14.0)
		var g := p + Vector3(-sx * 1.2, 6.0, 0)
		b.frustum(g - Vector3(0.25, 0, 0), g + Vector3(0.25, 0, 0), 3.2, 3.2, 20, steel.lightened(0.06))
		for t in 14:
			var a := TAU * float(t) / 14.0
			b.box(g + Vector3(0, cos(a) * 3.4, sin(a) * 3.4), Vector3(0.5, 0.5, 0.6), steel.lightened(0.06), Basis(Vector3.RIGHT, a))
		neon.frustum(p + Vector3.UP * 12.5, p + Vector3.UP * 12.8, 1.15, 1.15, 12, Color(1.0, 0.2, 0.15))
	var mi := MeshInstance3D.new()
	mi.name = "Throne"
	mi.mesh = b.commit()
	mi.material_override = CityKit.metal_material()
	add_child(mi)
	var ni := MeshInstance3D.new()
	ni.name = "ThroneNeon"
	ni.mesh = neon.commit()
	ni.material_override = CityKit.neon_material()
	ni.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ni)
	for sx: float in [-1.0, 1.0]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.25, 0.18)
		l.light_energy = 2.4
		l.omni_range = 18.0
		l.position = center + Vector3(sx * 10.0, 10.0, -4.0)
		add_child(l)
	var l2 := OmniLight3D.new()
	l2.light_color = Color(0.6, 0.75, 1.0)
	l2.light_energy = 1.4
	l2.omni_range = 22.0
	l2.position = center + Vector3(0, 9.0, 8.0)
	add_child(l2)


func _shape(body: StaticBody3D, c: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = c
	body.add_child(cs)


func _cyl(body: StaticBody3D, c: Vector3, radius: float, height: float) -> void:
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	cs.position = c
	body.add_child(cs)
