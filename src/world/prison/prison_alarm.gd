class_name PrisonAlarm
extends Node3D
## 감옥(7지역)의 경보. 본부장 기본값(사장님 확인 필요):
##  - 교도관에게 들키면(손전등·밝은 곳·탐조등) 경보가 울린다: 사이렌, 붉은 경광등, 둘레 CALL_RADIUS m의 교도관이 몰려온다.
##    경보는 들킨 곳 둘레의 교도관만 부른다(사장님 결정): 불려 온 교도관·지원 교도관이 알아챌 때는 경보를 다시 울려
##    그 둘레를 또 부르지 않는다(예전에는 이렇게 번져 13명 전원이 쫓았다). 스스로 플레이어를 본 교도관은 그 자리에서 다시 울린다.
##  - 경보 중에는 지원 교도관이 문(PrisonLayout.REINFORCE_DOORS)으로 들어온다. 끝없이 나오지 않는다:
##    한 번에 살아 있는 지원은 MAX_ALIVE까지, 한 번 울린 경보에서 모두 MAX_PER_ALARM까지.
##  - 아무 교도관에게도 보이지 않은 채 CALM_TIME초가 지나면 경보가 풀린다(싸우지 않는 지원 교도관은 돌아가 사라진다).
##  - 정문 길(마지막 달리기)에서는 경보가 풀리지 않는다(set_forced).
## 어그로 규칙은 그대로다(한번 끌린 교도관은 끝까지 쫓고, 30걸음 넘게 떨어지면 풀린다).

signal raised
signal calmed

const CALM_TIME := 18.0
const CALL_RADIUS := 34.0
const MAX_ALIVE := 3
const MAX_PER_ALARM := 6
const REINFORCE_INTERVAL := 7.0
const FIRST_REINFORCE := 3.0
## 지원으로 들어오는 교도관(차례로 돈다)
const REINFORCE_SPECIES: Array[StringName] = [&"patrol_guard", &"shock_guard", &"guard_dog", &"shield_guard"]
const SIREN_EVERY := 1.6
const RED := Color(1.0, 0.08, 0.05)

var player: Player
var active: bool = false
var forced: bool = false
var calm_left: float = 0.0
## 이번 경보에서 들어온 지원 교도관(살아 있는 것과 죽은 것 모두 센다)
var spawned_this_alarm: int = 0
var reinforcements: Array[Enemy] = []
## 지금까지 울린 횟수(시험용)
var raise_count: int = 0
## 지원이 들어오는 자리(월드 좌표). 비우면 PrisonLayout.REINFORCE_DOORS
var doors: Array[Vector3] = []
## 지원 교도관을 붙일 노드(비우면 이 노드의 부모)
var spawn_parent: Node3D
## 켜져 있으면 지원 교도관이 들어오지 않는다(모퉁이 추격자가 쫓는 동안: PrisonChase가 켠다)
var hold_reinforcements: bool = false

var _reinforce_left: float = 0.0
var _siren_left: float = 0.0
var _species_i: int = 0
var _lights: Array[OmniLight3D] = []
var _beacons: Array[MeshInstance3D] = []
var _beacon_mat: StandardMaterial3D
var _t: float = 0.0
## 교도관을 부르는 중인지(부르는 동안 불려 온 교도관이 울리는 경보는 둘레를 또 부르지 않는다)
var _calling: bool = false


func _ready() -> void:
	add_to_group(&"prison_alarm")
	if doors.is_empty():
		for c in PrisonLayout.REINFORCE_DOORS:
			doors.append(PrisonLayout.cell_point(c))


## 경광등을 단다(경보가 울릴 때만 켜진다). at: 벽에 붙은 자리
func add_beacon(at: Vector3) -> void:
	if _beacon_mat == null:
		_beacon_mat = StandardMaterial3D.new()
		_beacon_mat.albedo_color = Color(0.35, 0.04, 0.03)
		_beacon_mat.emission_enabled = true
		_beacon_mat.emission = RED
		_beacon_mat.emission_energy_multiplier = 0.0
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.22
	s.height = 0.3
	s.radial_segments = 10
	s.rings = 5
	m.mesh = s
	m.material_override = _beacon_mat
	m.position = at
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	_beacons.append(m)
	var l := OmniLight3D.new()
	l.light_color = RED
	l.light_energy = 0.0
	l.omni_range = 14.0
	l.shadow_enabled = false
	l.position = at + Vector3.DOWN * 0.4
	l.visible = false
	add_child(l)
	_lights.append(l)


func is_active() -> bool:
	return active


## 들켰다: 경보를 울리거나(이미 울리는 중이면 풀리는 시간을 다시 채우고) 둘레 교도관을 부른다.
func raise(at: Vector3, why: String = "") -> void:
	calm_left = CALM_TIME
	if not active:
		active = true
		raise_count += 1
		spawned_this_alarm = 0
		_reinforce_left = FIRST_REINFORCE
		_siren_left = 0.0
		for l in _lights:
			l.visible = true
		GameEvents.announce("경보!", why if why != "" else "들켰다 — 교도관들이 몰려온다! 숨거나 멀리 달아나라",
			GameEvents.AnnounceKind.SYSTEM)
		raised.emit()
	# 불려 오는 교도관이 알아채며 울린 경보: 시간만 다시 채우고 둘레를 또 부르지 않는다(경보가 번지지 않게).
	if _calling:
		return
	call_guards(at)


## 둘레의 교도관을 부른다(플레이어를 쫓게 한다).
func call_guards(at: Vector3) -> int:
	if player == null or not is_instance_valid(player) or not player.alive or not is_inside_tree():
		return 0
	var n := 0
	var called: Array[PrisonGuard] = []
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var g := e as PrisonGuard
		if g == null or not g.is_alive() or g.is_engaged():
			continue
		if g.global_position.distance_to(at) <= CALL_RADIUS:
			called.append(g)
	_calling = true
	for g in called:
		g.alert(player)
		n += 1
	_calling = false
	return n


## 정문 길(마지막 달리기): 켜면 경보가 울린 채 풀리지 않는다.
func set_forced(on: bool) -> void:
	if forced == on:
		return
	forced = on
	if on:
		raise(player.global_position if player else global_position, "탐조등에 걸렸다! 정문까지 달려라 — 철문 안으로 들어가면 교도관 대표가 기다린다")


## 경보를 끈다(풀렸다). 싸우지 않는 지원 교도관은 돌아가 사라진다.
func calm(quiet: bool = false) -> void:
	if not active:
		return
	active = false
	forced = false
	calm_left = 0.0
	for l in _lights:
		l.visible = false
		l.light_energy = 0.0
	if _beacon_mat:
		_beacon_mat.emission_energy_multiplier = 0.0
	for e in reinforcements:
		if is_instance_valid(e) and e.is_alive() and not e.is_engaged():
			e.queue_free()
	_prune()
	if not quiet:
		GameEvents.notify("경보가 풀렸다 — 사이렌이 멎었다", GameEvents.NoticeKind.INFO)
	calmed.emit()


## 지원 교도관을 모두 치운다(붙잡혀 감방으로 끌려갈 때: 교도관 자리를 처음으로).
func clear_reinforcements() -> void:
	for e in reinforcements:
		if is_instance_valid(e):
			e.queue_free()
	reinforcements.clear()


## 살아 있는 지원 교도관 수
func reinforcements_alive() -> int:
	_prune()
	return reinforcements.size()


func _prune() -> void:
	var keep: Array[Enemy] = []
	for e in reinforcements:
		if is_instance_valid(e) and e.is_alive() and not e.is_queued_for_deletion():
			keep.append(e)
	reinforcements = keep


## 지원 교도관 하나를 들인다(상한을 넘으면 null). 플레이어에게서 8m 넘게 떨어진 문 가운데 가장 가까운 문으로 들어온다.
func reinforce() -> Enemy:
	if not active or player == null or not is_instance_valid(player) or not is_inside_tree():
		return null
	if hold_reinforcements or reinforcements_alive() >= MAX_ALIVE or spawned_this_alarm >= MAX_PER_ALARM:
		return null
	var best := Vector3.INF
	var best_d := INF
	for d in doors:
		var dist := d.distance_to(player.global_position)
		if dist < 8.0 or PrisonLayout.in_arena(Vector2(d.x, d.z), 2.0):
			continue
		if dist < best_d:
			best_d = dist
			best = d
	if best == Vector3.INF:
		return null
	var id := REINFORCE_SPECIES[_species_i % REINFORCE_SPECIES.size()]
	_species_i += 1
	var e := EnemyBody.create(id)
	if e == null:
		return null
	var parent: Node3D = spawn_parent if spawn_parent else get_parent() as Node3D
	parent.add_child(e)
	e.global_position = best + Vector3.UP * 0.1
	e.home_position = e.global_position
	e.reset_physics_interpolation()
	e._spawn_grace = maxf(e._spawn_grace, 1.0)
	if e is PrisonGuard:
		(e as PrisonGuard).is_reinforcement = true
	# 지원 교도관이 알아채며 울리는 경보도 둘레를 또 부르지 않는다.
	_calling = true
	e.alert(player)
	_calling = false
	reinforcements.append(e)
	spawned_this_alarm += 1
	Sfx.play_at(&"cell_clang", best + Vector3.UP * 1.5, 2.0, 0.8)
	GameEvents.notify("철문이 열리는 소리 — 지원 교도관이 들어왔다", GameEvents.NoticeKind.WARNING)
	return e


## 지금 플레이어를 보고 있는 교도관이 있는지
func player_spotted() -> bool:
	if not is_inside_tree():
		return false
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var g := e as PrisonGuard
		if g and g.is_alive() and g.is_engaged() and g.sees_player():
			return true
	return false


func _process(delta: float) -> void:
	_t += delta
	if not active:
		return
	if player == null or not is_instance_valid(player) or not player.alive:
		calm(true)
		return
	# 정문 앞 광장 안: 이제부터는 교도관 대표와의 싸움(경보는 그친다)
	if PrisonLayout.in_arena(Vector2(player.global_position.x, player.global_position.z), -1.0):
		calm(true)
		return
	if forced or player_spotted():
		calm_left = CALM_TIME
	else:
		calm_left -= delta
		if calm_left <= 0.0:
			calm()
			return
	_reinforce_left -= delta
	if _reinforce_left <= 0.0:
		_reinforce_left = REINFORCE_INTERVAL
		reinforce()
	_siren_left -= delta
	if _siren_left <= 0.0:
		_siren_left = SIREN_EVERY
		Sfx.play(&"prison_siren", -9.0, 1.0)
	# 경광등: 빙글 도는 빛처럼 세게 약하게
	var pulse := 0.5 + 0.5 * sin(_t * 7.0)
	for i in _lights.size():
		_lights[i].light_energy = 1.0 + 4.0 * pow(0.5 + 0.5 * sin(_t * 7.0 + float(i) * 1.3), 2.0)
	if _beacon_mat:
		_beacon_mat.emission_energy_multiplier = 1.0 + 5.0 * pulse
