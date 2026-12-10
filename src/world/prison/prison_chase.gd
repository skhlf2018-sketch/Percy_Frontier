class_name PrisonChase
extends Node3D
## 세비(7지역 감옥)의 모퉁이 추격. 사장님 말: "아슬아슬 하게 쫒기게 중간 중간 모퉁이 지나자마자 0.5초 있다가 바로 1명이 모퉁이에서
## 나와서 쫒아오고 뒤경관은 넘어져서 안쫒아오고 모퉁이에서 나오는 경관만 끝까지 쫒아오고 잡히면 처음부터".
##  - 모퉁이(PrisonLayout.CHASE_CORNERS): 쫓기는 동안(경보 중, 정문 길은 늘) 모퉁이 칸에서 들어서는 칸으로 넘어가면
##    DELAY초 뒤 그 모퉁이에서 교도관 1명(모퉁이 추격자)이 튀어나와 쫓는다. 모퉁이 하나는 경보 한 번에 한 번만(경보가 풀리면 다시 걸린다).
##  - 그 순간 뒤에서 쫓던 교도관(앞의 추격자 포함)은 모두 넘어진다(PrisonGuard.trip: 한동안 못 일어나고 어그로가 풀린다).
##  - 추격자는 끝까지 쫓는다(30걸음 규칙·숨기 포기 규칙의 예외). 닿으면 붙잡혀 「깨어난 감방」으로 끌려간다(PrisonWorld.on_player_caught).
##  - 추격자가 있는 동안은 지원 교도관이 더 들어오지 않는다(이 교도관만 쫓는다).
##  - 보스방(정문 앞 광장)에 들어가면 추격자는 사라진다. 환기구·은신처에 한참 있으면 놓친다(PrisonGuard.VENT_GIVE_UP).

signal chaser_spawned(guard: PrisonGuard, corner: int)

## 모퉁이를 지나고 교도관이 튀어나오기까지(초)
const DELAY := 0.5
## 튀어나오는 자리와 플레이어 사이: 이보다 가까우면 조금 더 기다리고(모퉁이에 서 있다), 이보다 멀면 그만큼 다가온 자리에서 나온다.
const MIN_GAP := 3.0
const MAX_GAP := 6.0
## 추격자 종(순찰 교도관)과 체력·버팀(경직) 배수: 쓰러뜨릴 수는 있지만 아주 단단하다.
const SPECIES := &"patrol_guard"
const HP_MULT := 4.0
const POISE_MULT := 3.0
## 넘어진 앞 추격자를 치우는 거리(이보다 멀어지면 사라진다)
const SPENT_FREE_DISTANCE := 15.0
## 쫓기던 중에 껐다 켰을 때 추격자가 나타나는 거리(플레이어 뒤, m)
const RESUME_MIN := 3.0
const RESUME_MAX := 6.0

var player: Player
var alarm: PrisonAlarm
## 추격자를 붙일 노드(비우면 이 노드의 부모)
var spawn_parent: Node3D
## 끄면 모퉁이 추격이 일어나지 않는다(걷기 시험 등)
var enabled: bool = true
## 지금 끝까지 쫓는 추격자(없으면 null)
var chaser: PrisonGuard = null
## 넘어졌거나 놓친 앞 추격자(멀어지면 치운다)
var spent: Array[PrisonGuard] = []
## 모퉁이마다 걸려 있는지(경보 한 번에 한 번)
var armed: Array[bool] = []
## 지금까지 튀어나온 수(시험용)
var burst_count: int = 0
## 마지막으로 넘어뜨린 교도관 수(시험용)
var last_tripped: int = 0

var _cur_cell := Vector2i(-1, -1)
var _prev_cell := Vector2i(-1, -1)
var _pending_corner: int = -1
var _pending_left: float = 0.0
var _notices: int = 0
## 껐다 켠 뒤 추격자가 나올 때까지 남은 시간(없으면 음수)
var _resume_left: float = -1.0


func _ready() -> void:
	reset()


## 처음으로: 추격자를 치우고 모든 모퉁이를 다시 건다.
func reset() -> void:
	if is_instance_valid(chaser):
		chaser.queue_free()
	chaser = null
	for g in spent:
		if is_instance_valid(g):
			g.queue_free()
	spent.clear()
	armed.clear()
	for i in PrisonLayout.CHASE_CORNERS.size():
		armed.append(true)
	_pending_corner = -1
	_pending_left = 0.0
	_resume_left = -1.0
	_cur_cell = Vector2i(-1, -1)
	_prev_cell = Vector2i(-1, -1)


## 추격자가 쫓는 중인지
func is_active() -> bool:
	return chaser != null and is_instance_valid(chaser) and chaser.is_alive() and chaser.corner_chaser


## 기다리는 모퉁이(없으면 -1, 시험용)
func pending_corner() -> int:
	return _pending_corner


func _physics_process(delta: float) -> void:
	_tidy()
	if player == null or not is_instance_valid(player):
		return
	if alarm:
		alarm.hold_reinforcements = is_active()
	var p2 := Vector2(player.global_position.x, player.global_position.z)
	# 보스방(정문 앞 광장): 추격자는 사라진다.
	if PrisonLayout.in_arena(p2, -1.0) or not player.alive:
		_vanish_chasers()
		_pending_corner = -1
		return
	# 껐다 켰다: 잠깐 뒤 플레이어 뒤에 추격자가 나타난다(자리가 없으면 조금 뒤 다시 본다).
	if _resume_left >= 0.0:
		_resume_left -= delta
		if _resume_left < 0.0 and spawn_behind() == null:
			_resume_left = 0.1
	# 경보가 풀렸으면(새로 쫓기기 시작하면) 모퉁이를 다시 건다.
	if alarm and not alarm.is_active() and not is_active():
		for i in armed.size():
			armed[i] = true
	var c := PrisonLayout.cell_at(p2)
	if c != _cur_cell:
		_prev_cell = _cur_cell
		_cur_cell = c
		_check_corner()
	if _pending_corner >= 0:
		_pending_left -= delta
		if _pending_left <= 0.0:
			_burst(_pending_corner)


## 쫓기는 동안인지(경보 중: 정문 길에서는 늘 울린다)
func _being_chased() -> bool:
	return alarm != null and alarm.is_active()


func _check_corner() -> void:
	if not enabled or _pending_corner >= 0 or not _being_chased():
		return
	for i in PrisonLayout.CHASE_CORNERS.size():
		var spec: Array = PrisonLayout.CHASE_CORNERS[i]
		if armed[i] and _cur_cell == (spec[2] as Vector2i) and _prev_cell == (spec[1] as Vector2i):
			_pending_corner = i
			_pending_left = DELAY
			return


## 모퉁이 i에서 교도관이 튀어나온다. 뒤에서 쫓던 교도관은 넘어진다. 만든 추격자를 돌려준다(못 만들면 null).
func _burst(i: int) -> PrisonGuard:
	var at := PrisonLayout.chase_point(i)
	var pp := player.global_position
	var gap := Vector2(at.x - pp.x, at.z - pp.z).length()
	if gap < MIN_GAP:
		# 모퉁이에 서 있다: 조금 더 기다린다(코앞에서 생겨 곧바로 붙잡지 않게).
		_pending_left = 0.2
		return null
	if gap > MAX_GAP and _clear_between(at, pp):
		var dir := Vector3(at.x - pp.x, 0.0, at.z - pp.z).normalized()
		at = Vector3(pp.x, 0.0, pp.z) + dir * MAX_GAP
	armed[i] = false
	_pending_corner = -1
	var g := _spawn_chaser(at)
	if g == null:
		return null
	if _notices < 3:
		_notices += 1
		GameEvents.notify("모퉁이에서 교도관이 튀어나왔다! 멈추면 붙잡힌다 — 달려라(잡히면 감방으로 끌려간다)",
			GameEvents.NoticeKind.WARNING)
	chaser_spawned.emit(g, i)
	return g


## 추격자 1명을 at에 내보낸다(뒤에서 쫓던 교도관은 넘어진다). 모퉁이 추격과 「쫓기던 중에 껐다 켰을 때」가 함께 쓴다.
func _spawn_chaser(at: Vector3) -> PrisonGuard:
	var pp := player.global_position
	last_tripped = trip_pursuers()
	var g := EnemyBody.create(SPECIES) as PrisonGuard
	if g == null:
		return null
	g.corner_chaser = true
	g.data = g.data.duplicate() as EnemyData
	g.data.max_hp *= HP_MULT
	g.data.poise *= POISE_MULT
	var parent: Node3D = spawn_parent if spawn_parent else get_parent() as Node3D
	parent.add_child(g)
	g.global_position = at + Vector3.UP * 0.1
	g.home_position = g.global_position
	g.rotation.y = atan2(-(pp.x - at.x), -(pp.z - at.z))
	g.reset_physics_interpolation()
	g.burst_out(player)
	chaser = g
	burst_count += 1
	Sfx.play_at(&"cell_clang", at + Vector3.UP * 1.5, 3.0, 1.1)
	return g


## 쫓기던 중에 껐다 켰다(PrisonWorld.on_loaded): delay초 뒤 플레이어 뒤 RESUME_MIN~RESUME_MAX m에 추격자 1명이 나타난다.
func resume_behind(delay: float = DELAY) -> void:
	_resume_left = delay


## 플레이어 뒤(벽 속·몸 위가 아닌 바닥, 플레이어와 사이에 벽이 없는 곳)에 추격자를 내보낸다. 자리가 없으면 null.
func spawn_behind() -> PrisonGuard:
	if player == null or not is_instance_valid(player) or not is_inside_tree():
		return null
	var at := behind_point()
	if at == Vector3.INF:
		return null
	return _spawn_chaser(at)


## 플레이어 뒤에서 추격자가 나올 자리(없으면 Vector3.INF). 바로 뒤가 막혔으면 옆으로 돌려 본다.
func behind_point() -> Vector3:
	var pp := player.global_position
	var back := player.look_basis().z
	back.y = 0.0
	back = back.normalized() if back.length_squared() > 0.0001 else Vector3.BACK
	for ang: float in [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0, 135.0, -135.0, 180.0]:
		var dir := back.rotated(Vector3.UP, deg_to_rad(ang))
		for dist: float in [4.5, 3.5, 5.5, RESUME_MIN]:
			var at := Vector3(pp.x, 0.0, pp.z) + dir * dist
			var a2 := Vector2(at.x, at.z)
			var cc := PrisonLayout.cell_at(a2)
			if not PrisonLayout.is_floor(cc) or PrisonLayout.in_arena(a2, 1.0):
				continue
			var k := PrisonLayout.kind_at(cc)
			if k == "V" or k == "H" or PrisonLayout.is_cell_room(cc):
				continue
			# 몸 둘레(0.5m)까지 벽이 없어야 한다(벽 속에 생기지 않게).
			var ok := _clear_between(Vector3(pp.x, 0.0, pp.z), at + dir * 0.5)
			for side: float in [-0.5, 0.5]:
				var s := dir.cross(Vector3.UP) * side
				ok = ok and _clear_between(Vector3(pp.x, 0.0, pp.z) + s, at + s)
			if ok:
				return at
	return Vector3.INF


## 뒤에서 쫓던 교도관(감시탑 사수·보스·광장 안은 빼고)을 모두 넘어뜨린다. 넘어뜨린 수를 돌려준다.
func trip_pursuers() -> int:
	if not is_inside_tree():
		return 0
	var n := 0
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var g := e as PrisonGuard
		if g == null or not g.is_alive() or g.is_tower() or g.is_tripped() or g.is_queued_for_deletion():
			continue
		if not (g.is_engaged() and g.target == player):
			continue
		if PrisonLayout.in_arena(Vector2(g.global_position.x, g.global_position.z), 1.0):
			continue
		var was_chaser := g.corner_chaser or g == chaser
		g.trip()
		if was_chaser and not spent.has(g):
			spent.append(g)
		n += 1
	if chaser and not is_active():
		chaser = null
	return n


## 두 자리 사이에 벽이 없는지(가슴 높이)
func _clear_between(a: Vector3, b: Vector3) -> bool:
	if not is_inside_tree():
		return false
	return CombatQuery.has_line_of_sight(get_world_3d(), a + Vector3.UP * 1.2, b + Vector3.UP * 1.2)


## 추격자와 앞 추격자를 치운다(보스방에 들어갔을 때).
func _vanish_chasers() -> void:
	if is_instance_valid(chaser):
		chaser.queue_free()
	chaser = null
	for g in spent:
		if is_instance_valid(g):
			g.queue_free()
	spent.clear()


## 놓쳤거나 쓰러진 추격자를 정리하고, 넘어진 앞 추격자는 멀어지면 치운다.
func _tidy() -> void:
	if chaser != null and not is_active():
		if is_instance_valid(chaser) and chaser.is_alive() and not chaser.is_queued_for_deletion():
			spent.append(chaser)
		chaser = null
	var keep: Array[PrisonGuard] = []
	for g in spent:
		if not is_instance_valid(g) or g.is_queued_for_deletion() or not g.is_alive():
			continue
		var far := player == null or not is_instance_valid(player) \
			or g.global_position.distance_to(player.global_position) > SPENT_FREE_DISTANCE
		if not g.is_tripped() and not g.is_engaged() and far:
			g.queue_free()
			continue
		keep.append(g)
	spent = keep
