class_name PrisonRush
extends Node
## 세비의 정문 길 전원 추격. 사장님 말: "보스방까지 일자로 쭉달리는 구간 만들고 그 구간에서 감옥에 있는 모든 경비원들이
## 그 일자로 로 와서 쫒아와".
##  - 곧은 정문 길(PrisonLayout.is_road)에 들어서면 감옥에 살아 있는 교도관(감시탑 사수·대표가 부른 교도관 빼고) 모두가
##    길 들머리 뒤쪽(마당)으로 몰려와 뒤에서 쫓는다. 앞을 막아서지 않게 플레이어 뒤(남쪽)에서만 합류한다.
##  - 몰려온 교도관은 모퉁이 추격자처럼 끝까지 쫓고(플레이어 달리기의 0.96배) 닿으면 붙잡는다(감방으로).
##  - 정문 앞 광장에 들어가면 철문 한가운데까지 쫓아오다 철문이 쾅 닫힐 때 깔린다(WardenArena.slam_gate).
##  - 경보 34m 규칙의 예외다(이 길에서만 전원).

signal rushed(count: int)

## 몰려온 교도관이 서는 자리: 플레이어 뒤(남쪽) 이만큼부터(m)
const BEHIND_MIN := 9.0

var player: Player
## 교도관을 찾을 노드(비우면 트리 전체의 적)
var world: Node3D
## 이번 달리기에서 이미 몰려왔는지(감방으로 끌려가거나 길을 떠나 모두 흩어지면 다시 걸린다)
var triggered: bool = false
## 지금까지 몰려온 횟수와 마지막에 몰려온 수(시험용)
var rush_count: int = 0
var last_count: int = 0
## 끄면 몰려오지 않는다(시험용)
var enabled: bool = true


func reset() -> void:
	triggered = false
	for g in rushers():
		g.rushing = false


## 지금 몰려와 쫓는 교도관
func rushers() -> Array[PrisonGuard]:
	var out: Array[PrisonGuard] = []
	if not is_inside_tree():
		return out
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var g := e as PrisonGuard
		if g and g.rushing and g.is_alive() and not g.is_queued_for_deletion():
			out.append(g)
	return out


func _physics_process(_delta: float) -> void:
	if player == null or not is_instance_valid(player) or not player.alive:
		return
	var at := Vector2(player.global_position.x, player.global_position.z)
	var on_road := PrisonLayout.is_road(PrisonLayout.cell_at(at))
	if triggered:
		# 길을 떠났고(광장 밖) 쫓는 교도관이 다 흩어졌으면 다음에 다시 걸린다.
		if not on_road and not PrisonLayout.in_arena(at, 2.0) and rushers().is_empty():
			triggered = false
		return
	if on_road and enabled and not GameState.boss_defeated(WardenArena.BOSS_ID):
		rush()


## 모든 교도관을 플레이어 뒤로 불러 쫓게 한다. 몰려온 수를 돌려준다.
func rush() -> int:
	triggered = true
	if player == null or not is_inside_tree():
		return 0
	var guards: Array[PrisonGuard] = []
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var g := e as PrisonGuard
		if g == null or not g.is_alive() or g.is_queued_for_deletion() or g.is_tower() or g.summoned:
			continue
		guards.append(g)
	# 가까운 교도관부터 앞줄에 선다.
	var pp := player.global_position
	guards.sort_custom(func(a: PrisonGuard, b: PrisonGuard) -> bool:
		return a.global_position.distance_squared_to(pp) < b.global_position.distance_squared_to(pp))
	var spots := spots_behind(guards.size())
	var n := 0
	for i in guards.size():
		if i >= spots.size():
			break
		var g := guards[i]
		_join(g, spots[i])
		n += 1
	rush_count += 1
	last_count = n
	if n > 0:
		Sfx.play(&"prison_siren", -3.0, 0.9)
		for k in mini(n, 4):
			Sfx.play_at(&"goblin_whistle", spots[k] + Vector3.UP * 1.6, 4.0, 1.1 + 0.1 * k)
		GameEvents.announce("전원 추격!", "감옥의 모든 교도관 %d명이 뒤에서 몰려온다 — 멈추지 말고 정문 철문까지 곧장 달려라!" % n,
			GameEvents.AnnounceKind.SYSTEM)
	rushed.emit(n)
	return n


## 교도관 한 명을 자리 at에 세우고 쫓게 한다.
func _join(g: PrisonGuard, at: Vector3) -> void:
	if g.is_tripped():
		g.trip_left = 0.0
		g.daze_left = 0.0
		g.collision_layer = CombatLayers.ENEMY
	g.global_position = at + Vector3.UP * 0.1
	g.velocity = Vector3.ZERO
	g.reset_physics_interpolation()
	g.rotation.y = atan2(-(player.global_position.x - at.x), -(player.global_position.z - at.z))
	g.rushing = true
	g.burst_out(player)


## 플레이어 뒤 count 자리: 곧은 길 들머리 둘레 마당(길 밖, 담 너머 양옆 마당)에서 들머리에 가까운 순서로.
## 길 위(플레이어 앞)에는 서지 않는다. 플레이어에게서 BEHIND_MIN m 안도 비운다.
func spots_behind(count: int) -> Array[Vector3]:
	var pp := Vector2(player.global_position.x, player.global_position.z)
	var mouth := PrisonLayout.cell_center(PrisonLayout.ROAD_MOUTH)
	var cand: Array[Vector2] = []
	var step := PrisonLayout.CELL / 3.0
	for r in PrisonLayout.ROWS:
		for c in PrisonLayout.COLS:
			var cc := Vector2i(c, r)
			if PrisonLayout.kind_at(cc) != "Y":
				continue
			var ctr := PrisonLayout.cell_center(cc)
			for dz: int in [-1, 0, 1]:
				for dx: int in [-1, 0, 1]:
					# 칸 가운데는 비운다(마당 상자가 칸 가운데에 있다).
					if dx == 0 and dz == 0:
						continue
					var at := ctr + Vector2(float(dx), float(dz)) * step
					if at.distance_to(pp) < BEHIND_MIN:
						continue
					cand.append(at)
	cand.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(mouth) < b.distance_squared_to(mouth))
	var out: Array[Vector3] = []
	for at in cand:
		if out.size() >= count:
			break
		out.append(Vector3(at.x, 0.0, at.y))
	return out
