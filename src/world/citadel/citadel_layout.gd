class_name CitadelLayout
extends RefCounted
## 포르스 시티 「기계성」 안(실내 구역, RegionDB.CITADEL)의 설계: 5m 칸 격자 위의 방과 복도(대피라미드와 같은 방식).
## 좌표는 실내 구역의 원점 둘레(지도 가운데가 원점, m), -Z가 북쪽. 바닥 높이는 0.
## 남쪽에서 북쪽으로 한 줄로 이어진다(사장님 결정: 함정을 다 뚫어야 보스를 만난다):
##  1. 「기계성 입구」(25m × 10m): 거점(휴식·부활·저장)과 도시로 나가는 성문
##  2. 「톱니 홀」(35m × 15m): 로봇이 지키는 넓은 홀. 북쪽 문 앞에 꺼지는 바닥 둘
##  3. 「화살 복도 1」(5m × 20m): 발판을 밟으면 북쪽 끝에서 화살이 쏟아진다(발판 셋) + 벽에서 주기적으로 쏘는 발사기 둘
##  4. 「꺼지는 바닥의 방」(35m × 20m): 2.5m 바닥판 가운데 여럿이 땅처럼 보이는 함정(밟으면 꺼져 구덩이에 갇혀 즉사).
##     안전한 길은 하나 이상 있고(시험), 곧장 가로지르는 길에 함정이 몰려 있다. 아주 약한 단서: 함정 판 둘레의 가는 틈이
##     조금 더 짙고, 가끔(몇 초에 한 번) 틈 사이로 붉은 불빛이 깜빡인다.
##  5. 「화살 복도 2」(5m × 20m): 양쪽 벽에서 엇갈려 쏘는 발사기 넷 + 반쪽 너비의 꺼지는 바닥 둘(지그재그로 지난다)
##  6. 「왕좌의 방 앞」(15m × 10m): 보스전 직전 거점
##  7. 「왕좌의 방」(35m × 30m, 천장 14m): 보스 「파멸된 로봇」. 들어가면 문이 철창으로 잠긴다(RuinedRobotArena).

enum Kind { SOLID, ENTRANCE, GEAR_HALL, GALLERY, PIT_HALL, ANTE, THRONE }

const CELL := 5.0
const COLS := 9
const ROWS := 25
## 문 폭·높이(철창 IronGate가 대피라미드와 같은 크기의 문을 쓴다)
const DOOR_W := PyramidLayout.DOOR_W
const DOOR_H := PyramidLayout.DOOR_H
const WALL_T := 0.8
## 꺼지는 바닥판 크기(칸의 반)
const TILE := 2.5
const SEED := 4471

const THRONE := Rect2i(1, 0, 7, 6)
const ANTE := Rect2i(3, 6, 3, 2)
const GALLERY2 := Rect2i(4, 8, 1, 4)
const PIT_HALL := Rect2i(1, 12, 7, 4)
const GALLERY1 := Rect2i(4, 16, 1, 4)
const GEAR_HALL := Rect2i(1, 20, 7, 3)
const ENTRANCE := Rect2i(2, 23, 5, 2)
## 방 사이 문: [북쪽(안쪽) 칸, 남쪽(바깥) 칸]. 첫째가 왕좌의 방 문(철창).
const DOORS: Array = [
	[Vector2i(4, 5), Vector2i(4, 6)],
	[Vector2i(4, 7), Vector2i(4, 8)],
	[Vector2i(4, 11), Vector2i(4, 12)],
	[Vector2i(4, 15), Vector2i(4, 16)],
	[Vector2i(4, 19), Vector2i(4, 20)],
	[Vector2i(4, 22), Vector2i(4, 23)],
]
const EXIT_CELL := Vector2i(4, 24)
## 칸 종류별 천장 높이
const HEIGHT := {Kind.ENTRANCE: 8.0, Kind.GEAR_HALL: 8.0, Kind.GALLERY: 6.0, Kind.PIT_HALL: 8.0, Kind.ANTE: 6.0,
	Kind.THRONE: 14.0}
## 꺼지는 바닥의 방 함정 비율(무작위로 놓고 안전한 길이 있는지 확인한다)
const PIT_SHARE := 0.3
## 구덩이 깊이
const PIT_DEPTH := 9.0

## 실내 구역 안의 장소(발견 알림·지도)
const AREAS := {
	&"citadel_gate": "기계성 입구",
	&"gear_hall": "톱니 홀",
	&"arrow_gallery": "화살 복도",
	&"pit_hall": "꺼지는 바닥의 방",
	&"throne_ante": "왕좌의 방 앞",
	&"throne_room": "왕좌의 방",
}

## 방의 로봇 무리: [칸 x, 칸 z, 구성]. 왕좌의 방 안의 무리는 보스전이 시작되면 사라진다(RuinedRobotArena).
const ENCOUNTERS := [
	[2, 21, [[&"glitch_robot", 2]]],
	[6, 21, [[&"robot_spider", 3]]],
	[4, 20, [[&"guard_robot", 1]]],
	[2, 13, [[&"patrol_drone", 1]]],
	[6, 14, [[&"patrol_drone", 1]]],
	[4, 7, [[&"glitch_robot", 1]]],
]
## 왕좌의 방을 지키던 로봇(보스전이 시작되자마자 꺼져 사라진다)
const THRONE_GUARDS := [[&"glitch_robot", 2], [&"guard_robot", 1]]

var kinds := PackedInt32Array()
## 함정 바닥판: 판 번호(Vector2i, 전체 2.5m 격자) → true
var trap_tiles: Dictionary = {}

var _open: Dictionary = {}


func _init() -> void:
	_build()


# --- 조회 ---

func in_grid(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < COLS and c.y < ROWS


func kind(c: Vector2i) -> int:
	return kinds[c.y * COLS + c.x] if in_grid(c) else Kind.SOLID


func is_open(a: Vector2i, b: Vector2i) -> bool:
	return _open.has(_key(a, b))


func neighbors(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n := c + d
		if in_grid(n) and kind(n) != Kind.SOLID and is_open(c, n):
			out.append(n)
	return out


static func cell_center(c: Vector2i) -> Vector2:
	return Vector2(-COLS * CELL * 0.5 + (c.x + 0.5) * CELL, -ROWS * CELL * 0.5 + (c.y + 0.5) * CELL)


static func cell_at(p: Vector2) -> Vector2i:
	return Vector2i(int(floor((p.x + COLS * CELL * 0.5) / CELL)), int(floor((p.y + ROWS * CELL * 0.5) / CELL)))


static func world_rect(r: Rect2i) -> Rect2:
	var p := Vector2(-COLS * CELL * 0.5 + r.position.x * CELL, -ROWS * CELL * 0.5 + r.position.y * CELL)
	return Rect2(p, Vector2(r.size) * CELL)


static func half_extent() -> Vector2:
	return Vector2(COLS, ROWS) * CELL * 0.5


func height_of(c: Vector2i) -> float:
	return float(HEIGHT.get(kind(c), 0.0))


static func door_point(inner: Vector2i, outer: Vector2i) -> Vector2:
	return (cell_center(inner) + cell_center(outer)) * 0.5


static func door_normal(inner: Vector2i, outer: Vector2i) -> Vector2:
	return Vector2(outer - inner).normalized()


## 도시로 나가는 성문(입구 남쪽 벽 가운데, x, z)
static func exit_point() -> Vector2:
	return cell_center(EXIT_CELL) + Vector2(0, CELL * 0.5)


# --- 바닥판(2.5m) ---

## 전체 바닥판 격자의 판 번호 → 판 가운데(x, z)
static func tile_center(t: Vector2i) -> Vector2:
	return Vector2(-COLS * CELL * 0.5 + (t.x + 0.5) * TILE, -ROWS * CELL * 0.5 + (t.y + 0.5) * TILE)


static func tile_at(p: Vector2) -> Vector2i:
	return Vector2i(int(floor((p.x + COLS * CELL * 0.5) / TILE)), int(floor((p.y + ROWS * CELL * 0.5) / TILE)))


## 방(칸 사각형)이 덮는 바닥판 사각형
static func tiles_of(r: Rect2i) -> Rect2i:
	return Rect2i(r.position * 2, r.size * 2)


func is_trap(t: Vector2i) -> bool:
	return trap_tiles.has(t)


## 칸에 함정 판이 하나라도 있는지
func cell_has_trap(c: Vector2i) -> bool:
	for dz in 2:
		for dx in 2:
			if trap_tiles.has(Vector2i(c.x * 2 + dx, c.y * 2 + dz)):
				return true
	return false


## 두 바닥판 사이를 안전한 판만 밟고(네 방향) 갈 수 있는지
func safe_path_exists(from: Vector2i, to: Vector2i, area: Rect2i) -> bool:
	if is_trap(from) or is_trap(to):
		return false
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var t := queue[head]
		head += 1
		if t == to:
			return true
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := t + d
			if area.has_point(n) and not seen.has(n) and not is_trap(n):
				seen[n] = true
				queue.append(n)
	return false


## 꺼지는 바닥의 방 문 앞 판(남쪽 문, 북쪽 문). 문은 칸 x=4의 가운데라 판 두 장(8, 9)에 걸친다.
static func pit_entry_tiles() -> Array[Vector2i]:
	var r := tiles_of(PIT_HALL)
	return [Vector2i(8, r.end.y - 1), Vector2i(8, r.position.y)]


# --- 만들기 ---

static func _key(a: Vector2i, b: Vector2i) -> int:
	var ia := a.y * 64 + a.x + 64
	var ib := b.y * 64 + b.x + 64
	return mini(ia, ib) * 8192 + maxi(ia, ib)


func _set_open(a: Vector2i, b: Vector2i) -> void:
	_open[_key(a, b)] = true


func _build() -> void:
	kinds.resize(COLS * ROWS)
	for i in COLS * ROWS:
		kinds[i] = Kind.SOLID
	_fill(THRONE, Kind.THRONE)
	_fill(ANTE, Kind.ANTE)
	_fill(GALLERY2, Kind.GALLERY)
	_fill(PIT_HALL, Kind.PIT_HALL)
	_fill(GALLERY1, Kind.GALLERY)
	_fill(GEAR_HALL, Kind.GEAR_HALL)
	_fill(ENTRANCE, Kind.ENTRANCE)
	for d: Array in DOORS:
		_set_open(d[0], d[1])
	_place_traps()


func _fill(r: Rect2i, k: int) -> void:
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			kinds[z * COLS + x] = k
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := Vector2i(x, z)
			if x + 1 < r.end.x:
				_set_open(c, c + Vector2i(1, 0))
			if z + 1 < r.end.y:
				_set_open(c, c + Vector2i(0, 1))


## 함정 판: 꺼지는 바닥의 방은 무작위(고정 씨앗)로 깔되 안전한 길이 있게, 곧장 가로지르는 줄에는 더 많이.
## 화살 복도 2와 톱니 홀에는 정해 둔 자리에 몇 장.
func _place_traps() -> void:
	var area := tiles_of(PIT_HALL)
	var entries := pit_entry_tiles()
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	for attempt in 64:
		trap_tiles.clear()
		for z in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var t := Vector2i(x, z)
				# 문 앞 판과 그 바로 옆은 안전하다(들어서자마자 떨어지지 않게).
				var near_door := false
				for e in entries:
					if absi(t.x - e.x) <= 1 and absi(t.y - e.y) <= 0:
						near_door = true
				if near_door:
					continue
				var straight := absf(float(t.x) - 8.5) < 1.6
				if rng.randf() < (PIT_SHARE * 1.9 if straight else PIT_SHARE):
					trap_tiles[t] = true
		if safe_path_exists(entries[0], entries[1], area):
			break
	# 화살 복도 2(판 x 8·9): 한쪽 반씩 엇갈려 — 지그재그로 지난다.
	var g2 := tiles_of(GALLERY2)
	trap_tiles[Vector2i(8, g2.position.y + 2)] = true
	trap_tiles[Vector2i(9, g2.position.y + 5)] = true
	# 톱니 홀 북쪽 문 앞 양옆
	var gh := tiles_of(GEAR_HALL)
	trap_tiles[Vector2i(6, gh.position.y + 1)] = true
	trap_tiles[Vector2i(11, gh.position.y + 1)] = true


## 벽 조각 목록: [가운데(x, z), 길이 방향, 길이, 높이](PyramidLayout.wall_runs와 같다)
func wall_runs() -> Array:
	var out: Array = []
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


func _edge_wall(a: Vector2i, b: Vector2i) -> float:
	var ka := kind(a)
	var kb := kind(b)
	if ka == Kind.SOLID and kb == Kind.SOLID:
		return 0.0
	if in_grid(a) and in_grid(b) and is_open(a, b):
		return 0.0
	return maxf(height_of(a), height_of(b))


func _run_piece(g0: Vector2, g1: Vector2, h: float) -> Array:
	var o := -Vector2(COLS, ROWS) * CELL * 0.5
	var p0 := o + g0 * CELL
	var p1 := o + g1 * CELL
	var dir := (p1 - p0).normalized()
	return [(p0 + p1) * 0.5, dir, p0.distance_to(p1) + WALL_T, h]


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


# --- 장소 ---

func area_at(p: Vector2) -> StringName:
	match kind(cell_at(p)):
		Kind.ENTRANCE:
			return &"citadel_gate"
		Kind.GEAR_HALL:
			return &"gear_hall"
		Kind.GALLERY:
			return &"arrow_gallery"
		Kind.PIT_HALL:
			return &"pit_hall"
		Kind.ANTE:
			return &"throne_ante"
		Kind.THRONE:
			return &"throne_room"
	return &"citadel_gate"
