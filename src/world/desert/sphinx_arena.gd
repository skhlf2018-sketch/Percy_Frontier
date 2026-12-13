class_name SphinxArena
extends Node3D
## 2지역 보스 전장 「스핑크스의 방」: 대피라미드 안(실내 구역 PyramidWorld) 미로 북쪽 끝의 큰 방(45m × 30m).
## 늪턱 구렁과 같은 규칙(기획서 §16):
## - 방 북쪽에 스핑크스가 석상처럼 엎드려 잠들어 있다. 방 안으로 들어서면 깨어나 싸움이 시작된다(보스 체력바).
## - 깨어나자마자 미라 3마리와 사막 고블린 5마리를 불러낸다. 소환수가 남아 있는 동안 스핑크스는 금빛 결계 안에서
##   맞지 않는다. 소환수를 다 쓰러뜨리면 결계가 깨져 잠깐(12초) 공격할 수 있고, 그 뒤 다시 불러낸다(Sphinx).
## - 방 안에는 기둥이 없다(사장님 결정 2026-12: 보스는 부딪혀서 기절하지 않고, 보스방의 기둥도 없앤다).
##   천장을 받치던 돌기둥 넷은 남북 벽에 반쯤 묻힌 벽기둥(wall_pilasters)으로 바꿨다. 바닥 한가운데는 탁 트였다.
## - 방 규칙(사장님 결정):
##   · 방 밖(문 밖 통로)에서 한 공격은 무효다(피해 0, "무효" 표시). 싸우는 중이어도 방 밖이면 무효(Sphinx.room_rect).
##   · 방 안으로 들어서면(문턱을 INSIDE_INSET 넘어서면) 깨어나 싸움이 시작되고, 들어온 문이 철창으로 잠긴다(IronGate).
##   · "싸움이 시작되는 선"(INSIDE_INSET)과 "공격이 유효한 범위"는 다르다(BossRoom): 철창이 잠긴 뒤에는 잠긴 문 안쪽이면
##     어디서든(벽에 바짝 붙은 자리, 철창 바로 앞까지) 공격이 들어간다. 예전에는 벽에서 0.9m 안쪽에 서서 쏘면 무효였다.
##   · 철창은 스핑크스를 쓰러뜨리거나 플레이어가 쓰러지면 열린다. 싸움이 아닐 때는 언제나 열려 있다
##     (불러오기·부활 뒤에 갇혀 못 나가는 일이 없게. 철창은 저장하지 않는다).
## - 상대가 쓰러지면 싸움이 처음으로 돌아간다(소환수도 사라진다). 어떻게든 방 밖에 6초 넘게 있으면(순간이동 등)
##   마찬가지로 처음으로 돌아간다. 처치 기록은 저장되고 다시 나타나지 않는다.
## - 처음 쓰러뜨리면 전용 보상(유니크 반달 단검 「모래왕의 발톱」은 공방 창고로, 핵, 칭호)을 확정으로 주고,
##   그 자리에 유니크 볼트 소총 「수수께끼의 눈」을 떨어뜨린다. 줍지 않고 떠나도 다시 오면 방 가운데에 놓여 있다.

signal fight_started
signal fight_reset
signal boss_defeated(first: bool)

const BOSS_ID := &"sphinx"
## 싸움이 시작되는 선: 문턱(벽 가운데 줄)에서 이만큼 안쪽부터. 철창(두께 0.35m)과 몸(반지름 0.35m)이 겹치지 않는 거리.
## 여기 들어서면 깨어나 철창이 잠긴다. 철창이 열려 있는 동안은 여기 밖에서 한 공격이 무효이고,
## 철창이 잠긴 뒤에는 잠긴 문 안쪽 어디서든(벽에 바짝 붙어도) 공격이 들어간다(sealed_area).
const INSIDE_INSET := 0.9
## 방에서 이만큼 벗어난 채 LEAVE_TIME이 지나면 싸움이 처음으로 돌아간다.
const LEAVE_MARGIN := 4.0
const LEAVE_TIME := 6.0
## 바깥 거점·출입구가 싸움터에서 떨어져 있어야 하는 거리(예전 원형 뜰의 싸움 반경)
const FIGHT_RADIUS := 26.0
## 벽기둥: 굵기와 벽 안쪽 면에서 방으로 튀어나온 만큼(나머지는 벽 속에 묻힌다)
const PILASTER_RADIUS := 0.9
const PILASTER_OUT := 0.5
const FIRST_KILL_SILVER := 2250
const K := CreatureMaterials.Kind

var world: RegionWorld
var player: Player
var boss: Sphinx
## 방 바닥(x, z)
var rect := Rect2()
var center := Vector3.ZERO
## 스핑크스가 엎드린 자리
var lair := Vector3.ZERO
## 방 안(바닥)의 기둥 자리. 기둥을 없애 늘 비어 있다(테스트가 이것으로 "기둥이 없다"를 확인한다).
var pillars: Array[Vector3] = []
## 벽기둥 자리(밑면 가운데). 모두 방 바닥 밖(벽 속)에 있다.
var wall_pilasters: Array[Vector3] = []
## 소환수가 나오는 자리(미라는 석관, 고블린은 방 앞쪽)
var mummy_points: Array[Vector3] = []
var goblin_points: Array[Vector3] = []
var fighting: bool = false
## 들어온 문의 철창(문이 없는 방이면 null)
var gate: IronGate = null
## 문 가운데(벽 가운데, 바닥)와 방 안에서 바깥을 보는 방향
var door_center := Vector3.INF
var door_normal := Vector3.BACK

var _leave_timer: float = 0.0
var _stone: StandardMaterial3D


## chamber: 방 바닥(x, z). door_at·door_out을 주면 그 문에 철창을 단다.
func setup_chamber(w: RegionWorld, chamber: Rect2, door_at := Vector3.INF, door_out := Vector3.BACK) -> void:
	world = w
	name = "SphinxArena"
	rect = chamber
	door_center = door_at
	door_normal = door_out.normalized()
	center = Vector3(rect.get_center().x, 0.0, rect.get_center().y)
	lair = Vector3(center.x, 0.0, rect.position.y + 7.0)
	# 벽기둥: 북쪽 벽(해 문장 날개 바깥)과 남쪽 벽(문 양옆)에 둘씩. 문과 겹치는 것은 뺀다.
	var inset := PyramidLayout.WALL_T * 0.5 + PILASTER_OUT - PILASTER_RADIUS
	for s: float in [-1.0, 1.0]:
		for at: Vector3 in [Vector3(center.x + s * 14.0, 0.0, rect.position.y + inset),
				Vector3(center.x + s * 11.0, 0.0, rect.end.y - inset)]:
			if door_center != Vector3.INF and Vector2(at.x - door_center.x, at.z - door_center.z).length() < 3.5:
				continue
			wall_pilasters.append(at)
	mummy_points = [Vector3(rect.position.x + 2.2, 0.0, rect.position.y + 9.0),
		Vector3(rect.end.x - 2.2, 0.0, rect.position.y + 9.0), Vector3(center.x, 0.0, rect.position.y + 2.4)]
	for k in 5:
		var a := lerpf(-1.0, 1.0, float(k) / 4.0)
		goblin_points.append(Vector3(center.x + a * 12.0, 0.0, lair.z + 9.0 + absf(a) * 2.0))


func _ready() -> void:
	if world == null:
		return
	_stone = DesertDecor.stone_material(Color(0.8, 0.68, 0.5))
	_build_wall_pilasters()
	_build_decor()
	if door_center != Vector3.INF:
		gate = IronGate.new()
		gate.setup(door_center, door_normal)
		add_child(gate)
	if not GameState.boss_defeated(BOSS_ID):
		spawn_boss()
	elif GameState.boss_loot_pending(BOSS_ID):
		_place_loot.call_deferred(Vector2(center.x, center.z))


func spawn_boss() -> void:
	if boss and is_instance_valid(boss):
		return
	boss = EnemyBody.create(BOSS_ID) as Sphinx
	if boss == null:
		return
	boss.set_arena_rect(rect.grow(-2.5))
	# 문이 열려 있으면 싸움이 시작되는 선 안에서 한 공격만, 철창이 잠긴 뒤에는 잠긴 문 안쪽 어디서든 들어간다(방 밖은 무효).
	boss.room_rect = rect.grow(-INSIDE_INSET)
	boss.sealed_rects = sealed_area()
	boss.mummy_points = mummy_points.duplicate()
	boss.goblin_points = goblin_points.duplicate()
	add_child(boss)
	# 문(남쪽)을 바라보고 엎드려 있다.
	boss.global_position = lair + Vector3.UP * 0.1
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


## 점이 방 안에 있는지(inset만큼 안쪽부터)
func contains(p: Vector3, inset: float = 0.0) -> bool:
	return rect.grow(-inset).has_point(Vector2(p.x, p.z))


## 플레이어가 방 안에 들어섰는지(문턱을 INSIDE_INSET 넘었다: 싸움이 시작되는 선).
func player_inside(p: Node3D) -> bool:
	return p != null and is_instance_valid(p) and contains(p.global_position, INSIDE_INSET)


func is_gate_locked() -> bool:
	return gate != null and gate.is_locked


## 철창이 잠긴 동안 방 안으로 치는 자리: 벽 가운데 줄까지의 방 전체(벽에 바짝 붙은 자리, 철창 바로 앞 문턱 안쪽 포함).
## 철창은 벽 가운데 줄에 있으므로 철창 밖은 들지 않는다.
func sealed_area() -> Array[Rect2]:
	var out: Array[Rect2] = [rect]
	if door_center != Vector3.INF:
		var passage := BossRoom.inner_passage(rect, door_center, door_normal, PyramidLayout.DOOR_W)
		if passage.has_area():
			out.append(passage)
	return out


## 보스에게 문이 잠겼는지 알린다(잠긴 동안은 잠긴 문 안쪽 어디서든 공격이 들어간다). 문이 없는 방이면 싸우는 동안.
func _sync_room() -> void:
	if is_boss_alive():
		boss.room_sealed = is_gate_locked() or (gate == null and fighting)


## HUD 보스 체력바 정보(RegionWorld.boss_bar_state)
func boss_bar_state() -> Dictionary:
	if not shows_boss_bar():
		return {}
	var hint := ""
	var hot := false
	if boss.is_quizzing():
		hint = "퀴즈타임! 숫자 키 1·2·3 또는 보기를 눌러 답하라"
		hot = true
	elif boss.guarded and boss.resummon_pending():
		hint = "금빛 결계 — 다음 단계! 스핑크스가 다시 미라·사막 고블린을 부른다"
	elif boss.guarded:
		hint = "금빛 결계 — 소환된 미라·사막 고블린을 모두 쓰러뜨려라 (남은 %d)" % boss.minions_alive()
	elif boss.gem_exposed():
		hint = "이마의 보석이 드러났다 — 지금 노려라 (%d초)" % ceili(boss.window_left())
		hot = true
	elif boss.window_left() > 0.0:
		hint = "결계가 깨졌다 — 공격하라! 다시 부르기까지 %d초" % ceili(boss.window_left())
		hot = true
	return {"name": boss.data.display_name, "ratio": boss.health_ratio(), "phase": boss.phase,
		"thresholds": [Sphinx.PHASE2_RATIO, Sphinx.PHASE3_RATIO] as Array[float], "hint": hint, "hot": hot}


func _process(delta: float) -> void:
	# 철창은 싸우는 동안에만 잠겨 있다. 보스가 쓰러졌거나 사라졌거나 싸움이 끝났으면 늘 연다(갇히지 않게).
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
	# 싸우는 중에 방 안에 있으면 철창을 잠근다(깨어난 순간 문 쪽에 있었어도 들어서는 대로 잠긴다).
	if not is_gate_locked() and player_inside(player):
		_close_gate()
	if not contains(player.global_position, -LEAVE_MARGIN):
		_leave_timer += delta
		if _leave_timer > LEAVE_TIME:
			GameEvents.notify("스핑크스가 다시 석상처럼 엎드렸다", GameEvents.NoticeKind.INFO)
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
	var sub := "소환수를 모두 쓰러뜨리면 결계가 깨진다 · 30초마다 「퀴즈타임」" if first_sight else "세디아 보스"
	GameEvents.announce("보스 · %s" % boss.data.display_name, sub, GameEvents.AnnounceKind.SYSTEM)
	Sfx.play_ui(&"boss_sting")
	if player_inside(player):
		_close_gate()
	_sync_room()
	fight_started.emit()


func _close_gate() -> void:
	if gate and gate.lock():
		GameEvents.notify("철창이 내려왔다! 스핑크스를 쓰러뜨려야 방을 나갈 수 있다(쓰러지면 열린다)",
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
		var at := boss.global_position if is_instance_valid(boss) else center
		GameState.set_boss_loot(BOSS_ID, true)
		_place_loot(Vector2(at.x, at.z))
	boss_defeated.emit(first)


func _place_loot(at: Vector2) -> WeaponPickup:
	var item := WeaponDrops.boss_first_kill(BOSS_ID)
	if item == null or world == null or not is_inside_tree():
		return null
	var p := WeaponPickup.drop(self, item, world.ground_point(at) + Vector3.UP * 0.05)
	if p:
		p.boss_loot = BOSS_ID
		GameEvents.notify("스핑크스가 %s [%s]을(를) 떨어뜨렸다" % [item.display_name(), item.rarity_name()],
			GameEvents.NoticeKind.PICKUP)
	return p


## 최초 처치 확정 보상: 반달 단검(창고, 전설~유니크 가운데 하나 — 알림에는 실제 등급을 쓴다), 핵, 금빛 갈기, 은화, 칭호
func _grant_first_kill() -> void:
	var stored := WeaponDrops.named_item(WeaponDrops.BOSS_STORED[BOSS_ID])
	GameState.store_reward(stored)
	GameState.add_item(&"sphinx_core", 1)
	GameState.add_item(&"sphinx_mane", 3)
	GameState.add_silver(FIRST_KILL_SILVER)
	GameState.grant_title(&"riddle_solver")
	GameEvents.announce("보스 처치 · 스핑크스",
		"%s 반달 단검 「%s」(무기 공방 창고) · 스핑크스의 핵 · 금빛 갈기 3 · %s · 칭호 「%s」" % [stored.rarity_name(), stored.display_name(),
			Money.text(FIRST_KILL_SILVER), TitleDB.title_name(&"riddle_solver")], GameEvents.AnnounceKind.DISCOVERY)
	Sfx.play_ui(&"unlock")


# --- 무대 ---

## 벽기둥: 천장까지 닿는 연꽃 머리 기둥을 벽에 반쯤 묻었다(방으로 PILASTER_OUT만 튀어나온다).
func _build_wall_pilasters() -> void:
	if wall_pilasters.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "WallPilasterColliders"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	var b := DesertProps._builder()
	b.default_bevel = 0.05
	var k := 0
	for p in wall_pilasters:
		papyrus_column(b, p, 12.0, PILASTER_RADIUS, 7700 + k)
		k += 1
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = PILASTER_RADIUS
		cyl.height = 12.0
		cs.shape = cyl
		cs.position = p + Vector3.UP * 6.0
		body.add_child(cs)
	DesertProps.emit(b, &"carved", self, Transform3D.IDENTITY, 0.0, "WallPilasters")


## 파피루스 다발 기둥(원점 = 밑면 가운데, 높이 height): 두 단 받침돌, 여덟 줄기를 묶은 볼록한 골(아래가 살짝 오므라든다),
## 목 아래의 묶음 띠 다섯 줄, 활짝 핀 꽃 모양 기둥머리(종처럼 벌어진다)와 네모난 머릿돌.
## 줄기 사이에 옛 안료(청금석 파랑·황토 빨강·금빛) 띠를 칠했다. 충돌은 따로(원기둥) 둔다.
static func papyrus_column(b: MeshKit.Builder, base: Vector3, height: float, radius: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var stone := Color(0.84, 0.72, 0.53)
	var blue := Color(0.2, 0.34, 0.52)
	var red := Color(0.62, 0.26, 0.15)
	var gold := Color(0.86, 0.68, 0.32)
	b.box(base + Vector3.UP * 0.22, Vector3(radius * 2.9, 0.44, radius * 2.9), stone.darkened(0.08))
	b.frustum(base + Vector3.UP * 0.44, base + Vector3.UP * 0.62, radius * 1.22, radius * 1.12, 32, stone.darkened(0.03))
	var cap_y := height - 2.2
	var neck_y := cap_y - 0.9
	var sides := 64
	var lobes := 8.0
	# 몸통: 높이별 [y, 반지름 배율]
	var prof: Array[Vector2] = [Vector2(0.62, 0.86), Vector2(1.1, 0.98), Vector2(2.2, 1.0), Vector2(neck_y * 0.6, 0.97),
		Vector2(neck_y, 0.9)]
	var ring_at := func(y: float, rk: float, lobe_k: float) -> Array[Vector3]:
		var ring: Array[Vector3] = []
		for i in sides + 1:
			var a := TAU * float(i % sides) / sides
			var lobe := 1.0 - lobe_k * (1.0 - pow(absf(cos(a * lobes * 0.5)), 0.6))
			ring.append(base + Vector3(cos(a) * radius * rk * lobe, y, sin(a) * radius * rk * lobe))
		return ring
	var paint := func(y: float) -> Color:
		# 몸통 아래쪽과 위쪽에 칠한 띠
		for band: Vector2 in [Vector2(1.4, 0.35), Vector2(neck_y - 1.4, 0.3)]:
			if y >= band.x and y < band.x + band.y:
				return blue
		for band: Vector2 in [Vector2(1.75, 0.12), Vector2(neck_y - 1.55, 0.12)]:
			if y >= band.x and y < band.x + band.y:
				return red
		return stone * rng.randf_range(0.97, 1.03)
	var rings: Array = []
	var ys: Array[float] = []
	for j in prof.size() - 1:
		var steps := maxi(1, int((prof[j + 1].x - prof[j].x) / 0.35))
		for t in steps:
			var f := float(t) / steps
			ys.append(lerpf(prof[j].x, prof[j + 1].x, f))
			rings.append(ring_at.call(ys[-1], lerpf(prof[j].y, prof[j + 1].y, f), 0.1))
	ys.append(neck_y)
	rings.append(ring_at.call(neck_y, 0.9, 0.1))
	for j in rings.size() - 1:
		var ra: Array[Vector3] = rings[j]
		var rb: Array[Vector3] = rings[j + 1]
		var col: Color = paint.call((ys[j] + ys[j + 1]) * 0.5)
		for i in sides:
			var mid := (ra[i] + ra[i + 1] + rb[i] + rb[i + 1]) * 0.25
			var out := mid - Vector3(base.x, mid.y, base.z)
			b.tri(ra[i], ra[i + 1], rb[i], col, out)
			b.tri(ra[i + 1], rb[i + 1], rb[i], col, out)
	# 묶음 띠 다섯 줄(목)
	for k in 5:
		var y := neck_y + 0.04 + k * 0.17
		var col := gold if k % 2 == 0 else blue
		b.frustum(base + Vector3.UP * y, base + Vector3.UP * (y + 0.12), radius * 0.93, radius * 0.93, 32, col)
	# 꽃 기둥머리: 종처럼 벌어지는 여덟 골, 아래는 초록·파랑 꽃받침 잎을 칠했다.
	var bell: Array[Vector2] = [Vector2(cap_y - 0.05, 0.9), Vector2(cap_y + 0.5, 1.02), Vector2(cap_y + 1.1, 1.25),
		Vector2(cap_y + 1.55, 1.42), Vector2(cap_y + 1.75, 1.46)]
	for j in bell.size() - 1:
		var ra: Array[Vector3] = ring_at.call(bell[j].x, bell[j].y, 0.07)
		var rb: Array[Vector3] = ring_at.call(bell[j + 1].x, bell[j + 1].y, 0.07)
		for i in sides:
			var a := TAU * (float(i) + 0.5) / sides
			# 꽃받침 잎(뾰족한 세모꼴 무늬)이 아래에서 위로 솟는다.
			var leaf := absf(fposmod(a * lobes / TAU * 2.0, 1.0) - 0.5) * 2.0
			var t := float(j) / (bell.size() - 1)
			var col := stone
			if leaf > t * 1.3:
				col = blue.lerp(Color(0.3, 0.46, 0.36), float(i % 2)) if j < 2 else gold
			var mid := (ra[i] + ra[i + 1] + rb[i] + rb[i + 1]) * 0.25
			var out := mid - Vector3(base.x, mid.y, base.z)
			b.tri(ra[i], ra[i + 1], rb[i], col, out)
			b.tri(ra[i + 1], rb[i + 1], rb[i], col, out)
	var lip: Array[Vector3] = ring_at.call(cap_y + 1.75, 1.46, 0.07)
	var cc := base + Vector3.UP * (cap_y + 1.75)
	for i in sides:
		b.tri(cc, lip[i], lip[i + 1], stone, Vector3.UP)
	# 머릿돌(천장을 받친다)
	b.box(base + Vector3.UP * (cap_y + 2.0), Vector3(radius * 2.2, 0.5, radius * 2.2), stone.darkened(0.05))


## 북쪽 벽의 해 원반, 석관 셋, 화로 여섯, 스핑크스 자리의 금빛 바닥 무늬
func _build_decor() -> void:
	var b := MeshKit.Builder.new()
	# 석관: 미라가 나오는 자리 뒤에 벽을 등지고 선 사람 모양 관(금 가면, 칠한 띠). 받침돌 위에 선다.
	for p in mummy_points:
		var out := (Vector3(center.x, 0, center.z) - p)
		out.y = 0.0
		out = out.normalized()
		var at := p - out * 0.62
		b.box(at + Vector3.UP * 0.12, Vector3(1.3, 0.24, 0.9), Color(0.6, 0.5, 0.38), Basis(Vector3.UP, atan2(out.x, out.z)))
		var coffin := MeshInstance3D.new()
		coffin.name = "Sarcophagus"
		coffin.mesh = sarcophagus_mesh()
		coffin.transform = Transform3D(Basis(Vector3.UP, atan2(-out.x, -out.z)), at + Vector3.UP * 0.24)
		add_child(coffin)
	# 화로: 세 발 청동 받침과 넓은 그릇, 이글거리는 숯과 불꽃
	for s: float in [-1.0, 1.0]:
		for z: float in [rect.position.y + 4.0, rect.get_center().y, rect.end.y - 5.0]:
			var at := Vector3(center.x + s * (rect.size.x * 0.5 - 1.8), 0.0, z)
			_brazier(b, at)
			if world is PyramidWorld:
				(world as PyramidWorld)._flame(at + Vector3.UP * 1.95, 0.9, 15.0, 3.0)
			else:
				_fire(at + Vector3.UP * 2.0, 0.45, 15.0, 3.0)
	var mi := MeshInstance3D.new()
	mi.name = "ChamberDecor"
	mi.mesh = b.commit()
	mi.material_override = MeshKit.solid_material()
	add_child(mi)
	# 북쪽 벽의 금빛 해 문장: 볼록한 원반 + 테두리 고리 + 햇살 16가닥.
	# (예전의 큰 민무늬 원반은 스핑크스 뒤에서 주황색 덩어리처럼 보였다)
	var sun := MeshKit.Builder.new()
	var wall_z := rect.position.y + PyramidLayout.WALL_T * 0.5
	var sun_at := Vector3(center.x, 7.6, wall_z)
	var gold_col := Color(0.86, 0.66, 0.3)
	sun.frustum(sun_at, sun_at + Vector3(0, 0, 0.22), 1.5, 1.3, 32, gold_col)
	for k in 24:
		var a := TAU * float(k) / 24.0
		sun.box(sun_at + Vector3(cos(a), sin(a), 0.0) * 2.05 + Vector3(0, 0, 0.06),
			Vector3(0.58, 0.16, 0.12), gold_col * 0.9, Basis(Vector3.BACK, a + PI * 0.5))
	for k in 16:
		var a := TAU * (float(k) + 0.5) / 16.0
		var length := 1.2 if k % 2 == 0 else 0.75
		sun.box(sun_at + Vector3(cos(a), sin(a), 0.0) * (2.45 + length * 0.5) + Vector3(0, 0, 0.04),
			Vector3(length, 0.22, 0.08), gold_col * 0.82, Basis(Vector3.BACK, a))
	# 해 양옆으로 펼친 날개(깃 세 겹: 금·청금석·홍옥수 빛), 아래로 늘어진 코브라 둘
	for side: float in [-1.0, 1.0]:
		# 날개 윗변(깃이 돋는 굵은 띠): 해 옆에서 바깥으로 살짝 내려가며 가늘어진다.
		for k in 6:
			var f0 := float(k) / 6.0
			var x := sun_at.x + side * (2.7 + f0 * 5.6 + 0.47)
			sun.box(Vector3(x, sun_at.y + 0.75 - f0 * 0.5, sun_at.z + 0.07), Vector3(1.0, 0.36 - f0 * 0.12, 0.1), gold_col,
				Basis(Vector3.BACK, side * 0.09))
		# 깃 세 겹: 위 겹(금)은 짧고 촘촘하고, 아래 겹(청금석·홍옥수)으로 갈수록 길다. 깃끼리 겹친다.
		for row in 3:
			var n := 16 - row * 3
			var span := 5.8 - row * 1.3
			var len0 := 0.7 + row * 0.42
			for k in n:
				var f := float(k) / maxf(n - 1, 1)
				var x := sun_at.x + side * (2.8 + f * span)
				var top := sun_at.y + 0.62 - f * 0.48 - row * 0.32
				var fl := len0 * lerpf(1.0, 0.7, f)
				var col := gold_col if row == 0 else (Color(0.26, 0.4, 0.6) if row == 1 else Color(0.66, 0.3, 0.18))
				sun.box(Vector3(x, top - fl * 0.5, sun_at.z + 0.05 - row * 0.012), Vector3(0.44, fl, 0.07),
					col * (0.74 + 0.26 * float(k % 2)), Basis(Vector3.BACK, side * (0.06 + f * 0.22)))
		var cobra := Vector3(sun_at.x + side * 1.35, sun_at.y - 1.75, sun_at.z + 0.1)
		sun.frustum(cobra - Vector3.UP * 0.6, cobra + Vector3.UP * 0.2, 0.1, 0.16, 8, gold_col * 0.9)
		sun.box(cobra + Vector3.UP * 0.32, Vector3(0.36, 0.3, 0.08), gold_col, Basis.IDENTITY)
	var disc := MeshInstance3D.new()
	disc.name = "SunDisc"
	disc.mesh = sun.commit()
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.95, 0.74, 0.36)
	gold.vertex_color_use_as_albedo = true
	gold.vertex_color_is_srgb = true
	gold.metallic = 0.85
	gold.roughness = 0.38
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.68, 0.28)
	gold.emission_energy_multiplier = 0.18
	disc.material_override = gold
	add_child(disc)
	var inlay := MeshInstance3D.new()
	inlay.name = "LairInlay"
	var im := CylinderMesh.new()
	im.top_radius = 6.0
	im.bottom_radius = 6.0
	im.height = 0.02
	im.radial_segments = 48
	inlay.mesh = im
	var im_mat := StandardMaterial3D.new()
	im_mat.albedo_color = Color(0.62, 0.46, 0.2)
	im_mat.metallic = 0.6
	im_mat.roughness = 0.5
	inlay.material_override = im_mat
	inlay.position = lair + Vector3.UP * 0.01
	add_child(inlay)
	# 천장 쪽의 넓고 약한 채움빛: 화로 사이의 어둠 속에서도 소환수와 스핑크스가 보이게 한다.
	for z: float in [rect.position.y + rect.size.y * 0.3, rect.position.y + rect.size.y * 0.72]:
		var fill := OmniLight3D.new()
		fill.name = "ChamberFill"
		fill.light_color = Color(1.0, 0.8, 0.58)
		fill.light_energy = 0.9
		fill.omni_range = maxf(rect.size.x, rect.size.y) * 0.75
		fill.omni_attenuation = 0.6
		fill.light_specular = 0.2
		fill.shadow_enabled = false
		fill.position = Vector3(center.x, 9.5, z)
		add_child(fill)


func _fire(at: Vector3, size: float, light_range: float, energy: float) -> void:
	var fire := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 1.8
	fire.mesh = sm
	fire.material_override = CombatFx.glow_material(Color(1.0, 0.55, 0.2), 3.0)
	fire.position = at
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fire)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.62, 0.3)
	l.light_energy = energy
	l.omni_range = light_range
	l.position = at + Vector3.UP * 0.4
	add_child(l)


## 세 발 청동 화로(원점 = 바닥): 짐승 발 모양 세 다리, 테를 두른 넓은 그릇, 그릇에 쌓인 이글거리는 숯
static func _brazier(b: MeshKit.Builder, at: Vector3) -> void:
	var bronze := Color(0.5, 0.36, 0.2)
	for k in 3:
		var a := TAU * float(k) / 3.0 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		b.frustum(at + d * 0.42, at + d * 0.24 + Vector3.UP * 1.25, 0.045, 0.035, 6, bronze.darkened(0.15))
		b.box(at + d * 0.44 + Vector3.UP * 0.05, Vector3(0.14, 0.1, 0.14), bronze.darkened(0.25), Basis(Vector3.UP, -a))
	b.frustum(at + Vector3.UP * 0.6, at + Vector3.UP * 0.6 + Vector3.UP * 0.02, 0.3, 0.3, 10, bronze.darkened(0.2))
	b.frustum(at + Vector3.UP * 1.2, at + Vector3.UP * 1.5, 0.22, 0.52, 16, bronze, 0.0, 0.0, false)
	b.frustum(at + Vector3.UP * 1.5, at + Vector3.UP * 1.58, 0.56, 0.58, 16, bronze.lightened(0.15))
	b.disc(at + Vector3.UP * 1.35, 0.3, 12, bronze.darkened(0.4), Vector3.DOWN)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(at.x * 13.0 + at.z * 7.0))
	b.blob(at + Vector3.UP * 1.52, 0.4, Color(0.28, 0.08, 0.03), 0.0, rng, 0.3, Vector3(1.0, 0.32, 1.0), 0.0, 0.25, 0.0)


static var _sarcophagus: ArrayMesh


## 사람 모양 석관(원점 = 발밑, 앞 = -Z, 높이 약 2.1m): 발에서 머리까지 이어진 관 몸통, 금 가면 얼굴과
## 줄무늬 머리쓰개, 가슴의 넓은 목장식, 아래로 내리닫이 글자 띠. 모든 석관이 나눠 쓴다.
static func sarcophagus_mesh() -> ArrayMesh:
	if _sarcophagus:
		return _sarcophagus
	var b := RigBuilder.new()
	b.bone(&"root", &"", Vector3.ZERO)
	var wood := Color(0.38, 0.24, 0.14)
	var gold := Color(0.9, 0.7, 0.32)
	var blue := Color(0.16, 0.28, 0.52)
	var red := Color(0.6, 0.22, 0.14)
	# 몸통: 아래에서 위로 세운 관(단면 rx = 너비, ry = 앞뒤 깊이)
	var body: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.0, 0.02), 0.2, 0.16, &"root"),
		RigBuilder.pt(Vector3(0, 0.25, 0.0), 0.22, 0.2, &"root"),
		RigBuilder.pt(Vector3(0, 0.75, 0.0), 0.27, 0.22, &"root"),
		RigBuilder.pt(Vector3(0, 1.15, 0.0), 0.33, 0.24, &"root"),
		RigBuilder.pt(Vector3(0, 1.5, 0.0), 0.38, 0.25, &"root"),
		RigBuilder.pt(Vector3(0, 1.68, 0.0), 0.33, 0.24, &"root"),
		RigBuilder.pt(Vector3(0, 1.78, 0.0), 0.27, 0.22, &"root"),
		RigBuilder.pt(Vector3(0, 2.0, 0.01), 0.27, 0.23, &"root"),
		RigBuilder.pt(Vector3(0, 2.12, 0.02), 0.16, 0.15, &"root"),
	]
	var paint := func(v: Vector3, n: Vector3, c: Color) -> Color:
		var front := smoothstep(0.1, 0.5, -n.z)
		var col := c
		# 다리 쪽: 금 바탕에 가로 깃 무늬(파랑·빨강 번갈아)
		if v.y < 1.35:
			var band := fposmod(v.y * 7.0, 1.0)
			col = gold if band < 0.45 else (blue if int(floor(v.y * 7.0)) % 2 == 0 else red)
			# 가운데 세로 글자 띠(검은 바탕에 금 점)
			if absf(v.x) < 0.06 and v.y > 0.3:
				col = Color(0.08, 0.07, 0.06) if fposmod(v.y * 18.0, 1.0) > 0.3 else gold
		# 가슴의 넓은 목장식(반달꼴 띠 여러 줄)
		elif v.y < 1.72:
			var r := Vector2(v.x, (v.y - 1.75) * 1.4).length()
			var ring := int(floor(r * 14.0))
			col = [gold, blue, red, gold, blue][ring % 5]
		return Color(col.lerp(c, 1.0 - front), c.a)
	b.loft(body, K.WOOD, wood, wood.darkened(0.2), 20, 3, Vector3.FORWARD, true, true, paint)
	# 머리쓰개(줄무늬)와 금 가면
	var hood: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 1.62, 0.02), 0.3, 0.24, &"root"),
		RigBuilder.pt(Vector3(0, 1.9, 0.02), 0.31, 0.25, &"root"),
		RigBuilder.pt(Vector3(0, 2.1, 0.03), 0.22, 0.2, &"root"),
	]
	b.loft(hood, K.WOOD, blue, blue, 18, 3, Vector3.FORWARD, false, true,
		func(v: Vector3, _n: Vector3, c: Color) -> Color:
			return Color(gold if sin(v.y * 60.0) > 0.0 else blue, c.a))
	b.ellipsoid(Vector3(0, 1.9, -0.2), Vector3(0.15, 0.19, 0.09), &"root", K.METAL, gold, gold.darkened(0.25), 16)
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(Vector3(side * 0.055, 1.94, -0.28), Vector3(0.03, 0.012, 0.01), &"root", K.EYE, Color(0.05, 0.04, 0.04))
		# 가슴에 엇갈려 얹은 두 팔(금)
		b.ellipsoid(Vector3(side * 0.08, 1.38, -0.24), Vector3(0.2, 0.045, 0.04), &"root", K.METAL, gold, gold.darkened(0.2), 10,
			Basis(Vector3.BACK, side * 0.5))
	b.ellipsoid(Vector3(0, 1.79, -0.27), Vector3(0.022, 0.035, 0.02), &"root", K.METAL, gold.darkened(0.1))
	var t := b.build()
	_sarcophagus = t.mesh as ArrayMesh
	return _sarcophagus
