class_name SikDeepLayout
extends RefCounted
## 식시티 고인돌 제단 밑의 「식#@싯2347..?티」(사장님이 지은 이름, RegionDB.SIK_DEEP) 설계: 12m 칸 격자의 골짜기 미로.
## 사장님 결정: 고~추장을 잡고 고추장 무기를 가방에 넣으면 바닥이 꺼져 이곳으로 떨어진다. 식시티보다 더 옛날 세상이라 공룡이 산다.
## 길을 찾아 북쪽 끝 「초~고추장의 둥지」(ChoArena)까지 간다. 갈림길 넷·막다른 길 셋이 있고, 길은 여러 갈래다.
## 칸 기호: # 벼랑(못 지나간다) · . 골짜기 바닥 · S 떨어진 자리(들머리) · G 둥지 문 · A 둥지(보스 싸움터)
## 좌표: 칸 (c, r)의 가운데 = ((c - 5) × 12, (r - 7) × 12). -Z가 북쪽(둥지 쪽)이다.

const CELL := 12.0
const COLS := 11
const ROWS := 15
## 북쪽(r 작은 쪽)이 둥지
const MAP: Array[String] = [
	"###########",
	"##AAAAAAA##",
	"##AAAAAAA##",
	"##AAAAAAA##",
	"##AAAAAAA##",
	"#####G#####",
	"#...#.#...#",
	"#.#.....#.#",
	"#.#####.#.#",
	"#...#...#.#",
	"###.#.###.#",
	"#...#.....#",
	"#.#####.#.#",
	"##...S..#.#",
	"###########",
]
const START := Vector2i(5, 13)
const GATE := Vector2i(5, 5)
## 둥지 문 앞 거점 칸
const DEN_FRONT := Vector2i(5, 6)
## 벼랑 높이(m)
const WALL_H := 16.0
## 둥지 문(통나무 창살) 너비·높이
const GATE_W := 5.0
const GATE_H := 4.6

## 장소: id → 이름
const AREAS := {
	&"deep_landing": "떨어진 자리",
	&"fern_maze": "고사리 골짜기",
	&"bone_gully": "뼈 무덤 골짜기",
	&"cho_den": "초~고추장의 둥지",
}

## 공룡 무리: [칸 c, 칸 r, [[종, 수], ...]]. 둥지 안·떨어진 자리에는 두지 않는다.
const ENCOUNTERS := [
	[3, 13, [[&"tri_horn", 1]]],
	[7, 11, [[&"tri_horn", 2]]],
	[9, 9, [[&"club_tail", 1]]],
	[1, 11, [[&"club_tail", 1], [&"tri_horn", 1]]],
	[2, 9, [[&"long_neck", 1]]],
	[6, 9, [[&"club_tail", 1]]],
	[8, 6, [[&"tri_horn", 2]]],
	[2, 6, [[&"club_tail", 1]]],
	[9, 13, [[&"long_neck", 1]]],
]


static func kind_at(c: Vector2i) -> String:
	if c.y < 0 or c.y >= ROWS or c.x < 0 or c.x >= COLS:
		return "#"
	return MAP[c.y].substr(c.x, 1)


static func is_floor(c: Vector2i) -> bool:
	return kind_at(c) != "#"


static func cell_center(c: Vector2i) -> Vector2:
	return Vector2((float(c.x) - 5.0) * CELL, (float(c.y) - 7.0) * CELL)


static func cell_at(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL + 5.5), floori(p.y / CELL + 7.5))


static func half_extent() -> Vector2:
	return Vector2(COLS * CELL * 0.5, ROWS * CELL * 0.5)


## 둥지(보스 싸움터) 바닥 사각형(x, z)
static func arena_rect() -> Rect2:
	var a := cell_center(Vector2i(2, 1)) - Vector2.ONE * CELL * 0.5
	var b := cell_center(Vector2i(8, 4)) + Vector2.ONE * CELL * 0.5
	return Rect2(a, b - a)


## 둥지 문 자리(둥지 남쪽 벽 가운데, x, z)
static func gate_point() -> Vector2:
	return Vector2(cell_center(GATE).x, arena_rect().end.y)


static func in_arena(p: Vector2, margin: float = 0.0) -> bool:
	return arena_rect().grow(margin).has_point(p)


## 바닥 칸의 이웃 바닥 칸(동서남북)
static func neighbors(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if is_floor(c + d):
			out.append(c + d)
	return out


## 떨어진 자리에서 걸어서 닿는 칸(둥지 포함)
static func reachable_from(start: Vector2i) -> Dictionary:
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for n in neighbors(c):
			if not seen.has(n):
				seen[n] = true
				queue.append(n)
	return seen


## 장소 id(위치 x, z)
static func area_at(p: Vector2) -> StringName:
	var c := cell_at(p)
	var k := kind_at(c)
	if k == "A" or (k == "#" and c.y <= 4):
		return &"cho_den"
	if c.y >= 11:
		return &"deep_landing"
	if c.x <= 3 or c.y <= 7:
		return &"fern_maze"
	return &"bone_gully"


## 벼랑 칸 가운데 바닥 칸과 맞닿은 것(벽을 세울 칸)
static func wall_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for r in ROWS:
		for c in COLS:
			var cc := Vector2i(c, r)
			if is_floor(cc):
				continue
			var touches := false
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					if is_floor(cc + Vector2i(dx, dz)):
						touches = true
			if touches:
				out.append(cc)
	return out
