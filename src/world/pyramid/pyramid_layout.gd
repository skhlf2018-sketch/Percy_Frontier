class_name PyramidLayout
extends RefCounted
## 대피라미드 안(세디아의 실내 구역, RegionDB.PYRAMID)의 설계: 5m 칸 격자 위의 미로와 방.
## 좌표는 실내 구역의 원점 둘레(지도 가운데가 원점, m), -Z가 북쪽. 바닥 높이는 0.
## - 남쪽 끝 「피라미드 입구」 큰방(25m × 10m): 거점(휴식·부활·저장)과 사막으로 나가는 문
## - 가운데 「모래 미로」: 고정 씨앗으로 만든 미로(늘 같다). 모든 미로 칸이 하나의 길로 이어진 나무 모양에
##   고리를 조금 더해 막다른 길만 있지 않게 했다. 어느 칸에서든 입구와 스핑크스의 방으로 가는 길이 있다(테스트).
## - 미로 중간중간 「보물상자 방」(10m × 10m, 문 하나): 보물상자는 미믹이다(TreasureRoom).
## - 북쪽 끝 「스핑크스의 방」(45m × 30m, 천장 12m): 보스 싸움터(SphinxArena).

enum Kind { SOLID, MAZE, ROOM, CHAMBER, HALL }

const CELL := 5.0
const COLS := 11
const ROWS := 17
const SEED := 2611
const WALL_T := 0.8
## 문(입구 큰방·보물상자 방·스핑크스의 방으로 드는 문)의 폭과 높이
const DOOR_W := 3.2
const DOOR_H := 3.6
## 칸 종류별 천장 높이
const HEIGHT := {Kind.MAZE: 5.0, Kind.ROOM: 5.5, Kind.HALL: 7.0, Kind.CHAMBER: 12.0}
## 스핑크스의 방(북쪽 끝)
const CHAMBER := Rect2i(1, 0, 9, 6)
## 입구 큰방(남쪽 끝). 남쪽 벽 가운데(EXIT_CELL)에 바깥으로 나가는 문이 있다.
const HALL := Rect2i(3, 15, 5, 2)
## 미로가 차지하는 줄(처음, 끝)
const MAZE_ROWS := Vector2i(6, 14)
## 보물상자 방: 2×2칸
const ROOMS: Array[Rect2i] = [Rect2i(0, 7, 2, 2), Rect2i(9, 9, 2, 2), Rect2i(4, 11, 2, 2)]
const EXIT_CELL := Vector2i(5, 16)
## 문: [방 쪽 칸, 미로 쪽 칸]
const CHAMBER_DOOR: Array[Vector2i] = [Vector2i(5, 5), Vector2i(5, 6)]
const HALL_DOOR: Array[Vector2i] = [Vector2i(5, 15), Vector2i(5, 14)]
## 막다른 길을 줄이는 추가 통로의 비율
const BRAID := 0.12

## 실내 구역 안의 장소(발견 알림·지도)
const AREAS := {
	&"pyramid_gate": "피라미드 입구",
	&"pyramid_maze": "모래 미로",
	&"treasure_room": "보물상자 방",
	&"sphinx_chamber": "스핑크스의 방",
}

## 미로의 몬스터 무리: [칸 x, 칸 z, 구성]. 미로 칸은 늘 같으므로 칸 번호로 적는다.
## 미라는 안이 늘 어두워 밤낮없이 깨어 있다.
const ENCOUNTERS := [
	[3, 13, [[&"venom_scorpion", 2]]],
	[8, 13, [[&"bandage_mummy", 1], [&"sand_scarab", 2]]],
	[1, 11, [[&"desert_goblin", 3]]],
	[7, 11, [[&"bandage_mummy", 2]]],
	[10, 12, [[&"sand_scarab", 3]]],
	[2, 9, [[&"stone_guardian", 1]]],
	[6, 9, [[&"desert_goblin", 2], [&"bandage_mummy", 1]]],
	[9, 7, [[&"venom_scorpion", 1], [&"sand_scarab", 2]]],
	[8, 10, [[&"mummy_priest", 1], [&"bandage_mummy", 2]]],
	[2, 8, [[&"desert_goblin", 3]]],
	[8, 6, [[&"stone_guardian", 1]]],
	[0, 13, [[&"bandage_mummy", 1]]],
]

var kinds := PackedInt32Array()
## 칸의 보물상자 방 번호(아니면 -1)
var room_of := PackedInt32Array()
## 보물상자 방마다 문: [방 쪽 칸, 미로 쪽 칸]
var room_doors: Array = []

var _open: Dictionary = {}


func _init() -> void:
	_build()


# --- 조회 ---

func in_grid(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < COLS and c.y < ROWS


func kind(c: Vector2i) -> int:
	return kinds[c.y * COLS + c.x] if in_grid(c) else Kind.SOLID


func room_index(c: Vector2i) -> int:
	return room_of[c.y * COLS + c.x] if in_grid(c) else -1


func is_open(a: Vector2i, b: Vector2i) -> bool:
	return _open.has(_key(a, b))


## 지나갈 수 있는 이웃 칸
func neighbors(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n := c + d
		if in_grid(n) and kind(n) != Kind.SOLID and is_open(c, n):
			out.append(n)
	return out


## 칸 가운데(x, z)
static func cell_center(c: Vector2i) -> Vector2:
	return Vector2(-COLS * CELL * 0.5 + (c.x + 0.5) * CELL, -ROWS * CELL * 0.5 + (c.y + 0.5) * CELL)


## 위치(x, z)가 든 칸
static func cell_at(p: Vector2) -> Vector2i:
	return Vector2i(int(floor((p.x + COLS * CELL * 0.5) / CELL)), int(floor((p.y + ROWS * CELL * 0.5) / CELL)))


## 칸 사각형 → 실제 사각형(x, z)
static func world_rect(r: Rect2i) -> Rect2:
	var p := Vector2(-COLS * CELL * 0.5 + r.position.x * CELL, -ROWS * CELL * 0.5 + r.position.y * CELL)
	return Rect2(p, Vector2(r.size) * CELL)


## 실내 구역 전체의 반쪽 크기(지도)
static func half_extent() -> Vector2:
	return Vector2(COLS, ROWS) * CELL * 0.5


func height_of(c: Vector2i) -> float:
	return float(HEIGHT.get(kind(c), 0.0))


## 두 칸 사이의 최단 길(칸 목록, 처음과 끝 포함). 길이 없으면 빈 배열.
func path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var prev := {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if c == to:
			break
		for n in neighbors(c):
			if not prev.has(n):
				prev[n] = c
				queue.append(n)
	if not prev.has(to):
		return []
	var out: Array[Vector2i] = [to]
	var c := to
	while c != from:
		c = prev[c]
		out.push_front(c)
	return out


## 문 자리(두 칸 사이 벽의 가운데, x, z)와 방 쪽에서 바깥(미로 쪽)을 보는 방향
static func door_point(inner: Vector2i, outer: Vector2i) -> Vector2:
	return (cell_center(inner) + cell_center(outer)) * 0.5


static func door_normal(inner: Vector2i, outer: Vector2i) -> Vector2:
	return Vector2(outer - inner).normalized()


## 보물상자(미믹) 자리: 방에서 문과 가장 먼 칸 쪽 구석
func chest_point(room: int) -> Vector2:
	var r := ROOMS[room]
	var door: Array = room_doors[room]
	var inner: Vector2i = door[0]
	var best := r.position
	var best_d := -1.0
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var d := Vector2(Vector2i(x, z) - inner).length()
			if d > best_d:
				best_d = d
				best = Vector2i(x, z)
	var c := cell_center(best)
	var room_mid := world_rect(r).get_center()
	return c + (c - room_mid).normalized() * 1.2


## 사막으로 나가는 문(입구 큰방 남쪽 벽 가운데, x, z)
static func exit_point() -> Vector2:
	return cell_center(EXIT_CELL) + Vector2(0, CELL * 0.5)


# --- 만들기 ---

static func _key(a: Vector2i, b: Vector2i) -> int:
	var ia := a.y * 64 + a.x + 64
	var ib := b.y * 64 + b.x + 64
	return mini(ia, ib) * 8192 + maxi(ia, ib)


func _set_open(a: Vector2i, b: Vector2i) -> void:
	_open[_key(a, b)] = true


func _build() -> void:
	kinds.resize(COLS * ROWS)
	room_of.resize(COLS * ROWS)
	for i in COLS * ROWS:
		kinds[i] = Kind.SOLID
		room_of[i] = -1
	for z in range(MAZE_ROWS.x, MAZE_ROWS.y + 1):
		for x in COLS:
			kinds[z * COLS + x] = Kind.MAZE
	for ri in ROOMS.size():
		_fill(ROOMS[ri], Kind.ROOM, ri)
	_fill(CHAMBER, Kind.CHAMBER)
	_fill(HALL, Kind.HALL)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	_carve_maze(rng)
	# 고리: 미로 칸 사이의 닫힌 벽을 조금 더 연다.
	for z in ROWS:
		for x in COLS:
			var c := Vector2i(x, z)
			if kind(c) != Kind.MAZE:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var n := c + d
				if kind(n) == Kind.MAZE and not is_open(c, n) and rng.randf() < BRAID:
					_set_open(c, n)
	_set_open(CHAMBER_DOOR[0], CHAMBER_DOOR[1])
	_set_open(HALL_DOOR[0], HALL_DOOR[1])
	# 보물상자 방마다 문 하나
	room_doors.clear()
	for ri in ROOMS.size():
		var cands: Array = []
		var r := ROOMS[ri]
		for z in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var c := Vector2i(x, z)
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if kind(c + d) == Kind.MAZE:
						cands.append([c, c + d])
		var pick: Array = cands[rng.randi() % cands.size()]
		_set_open(pick[0], pick[1])
		room_doors.append(pick)


func _fill(r: Rect2i, k: int, room: int = -1) -> void:
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			kinds[z * COLS + x] = k
			room_of[z * COLS + x] = room
	# 큰방 안은 벽 없이 트여 있다.
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := Vector2i(x, z)
			if x + 1 < r.end.x:
				_set_open(c, c + Vector2i(1, 0))
			if z + 1 < r.end.y:
				_set_open(c, c + Vector2i(0, 1))


## 미로 칸 전체를 덮는 나무(깊이 우선, 무작위 이웃 순서)
func _carve_maze(rng: RandomNumberGenerator) -> void:
	var start := HALL_DOOR[1]
	var seen := {start: true}
	var stack: Array[Vector2i] = [start]
	while not stack.is_empty():
		var c := stack[stack.size() - 1]
		var opts: Array[Vector2i] = []
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if kind(n) == Kind.MAZE and not seen.has(n):
				opts.append(n)
		if opts.is_empty():
			stack.pop_back()
			continue
		var n := opts[rng.randi() % opts.size()]
		_set_open(c, n)
		seen[n] = true
		stack.append(n)


## 벽 조각 목록: [가운데(x, z), 길이 방향(Vector2), 길이, 높이]. 같은 줄에 이어지는 같은 높이의 벽은 하나로 합친다.
## 문(종류가 다른 칸 사이의 열린 벽)은 양옆 문설주와 위 상인방을 따로 돌려준다(door_pieces).
func wall_runs() -> Array:
	var out: Array = []
	# 세로 벽(x 줄): 칸 (x-1, z)와 (x, z) 사이
	for x in range(0, COLS + 1):
		var run_start := -1
		var run_h := 0.0
		for z in range(0, ROWS + 1):
			var h := _edge_wall(Vector2i(x - 1, z), Vector2i(x, z)) if z < ROWS else 0.0
			if run_start >= 0 and (h != run_h):
				out.append(_run_piece(Vector2(x, run_start), Vector2(x, z), run_h))
				run_start = -1
			if h > 0.0 and run_start < 0:
				run_start = z
				run_h = h
	# 가로 벽(z 줄): 칸 (x, z-1)와 (x, z) 사이
	for z in range(0, ROWS + 1):
		var run_start := -1
		var run_h := 0.0
		for x in range(0, COLS + 1):
			var h := _edge_wall(Vector2i(x, z - 1), Vector2i(x, z)) if x < COLS else 0.0
			if run_start >= 0 and (h != run_h):
				out.append(_run_piece(Vector2(run_start, z), Vector2(x, z), run_h))
				run_start = -1
			if h > 0.0 and run_start < 0:
				run_start = x
				run_h = h
	return out


## 두 칸 사이에 벽이 서면 그 높이, 아니면 0
func _edge_wall(a: Vector2i, b: Vector2i) -> float:
	var ka := kind(a)
	var kb := kind(b)
	if ka == Kind.SOLID and kb == Kind.SOLID:
		return 0.0
	if in_grid(a) and in_grid(b) and is_open(a, b):
		return 0.0
	return maxf(height_of(a), height_of(b))


## 격자 좌표(칸 모서리) 두 점 사이 벽 조각
func _run_piece(g0: Vector2, g1: Vector2, h: float) -> Array:
	var o := -Vector2(COLS, ROWS) * CELL * 0.5
	var p0 := o + g0 * CELL
	var p1 := o + g1 * CELL
	var dir := (p1 - p0).normalized()
	return [(p0 + p1) * 0.5, dir, p0.distance_to(p1) + WALL_T, h]


## 문(종류가 다른 두 칸 사이의 열린 벽): [[안쪽 칸, 바깥 칸], ...]
func doors() -> Array:
	var out: Array = [CHAMBER_DOOR, HALL_DOOR]
	out.append_array(room_doors)
	return out


## 문 둘레 벽(양옆 문설주, 위 상인방): [가운데(Vector3), 크기(Vector3)] 목록
func door_pieces(inner: Vector2i, outer: Vector2i) -> Array:
	var c := door_point(inner, outer)
	var n := door_normal(inner, outer)
	var along := Vector2(-n.y, n.x)
	var h := maxf(height_of(inner), height_of(outer))
	var side := (CELL - DOOR_W) * 0.5
	var out: Array = []
	for s: float in [-1.0, 1.0]:
		var p := c + along * s * (DOOR_W * 0.5 + side * 0.5)
		out.append([Vector3(p.x, h * 0.5, p.y), _oriented(along, side + WALL_T * 0.5, h)])
	out.append([Vector3(c.x, (DOOR_H + h) * 0.5, c.y), _oriented(along, DOOR_W, h - DOOR_H)])
	return out


static func _oriented(along: Vector2, length: float, h: float) -> Vector3:
	return Vector3(length, h, WALL_T) if absf(along.x) > 0.5 else Vector3(WALL_T, h, length)
