class_name PrisonLayout
extends RefCounted
## 7지역 「세비」(사장님이 지은 이름, RegionDB.PRISON) 설계: 8.4m 칸 격자의 감옥 안(실내)과 마당(바깥).
## 사장님 말 "맵좀 넓혀": 처음 6m 칸(90×132m)에서 8.4m 칸(126×185m, 넓이 약 2배)으로 넓혔다.
## 사장님 말: "챕터 7은 감옥 안에서 시작하고 탈옥을 하는 건데 교도관들 레벨은 145~180이고 교도관 대표랑 싸워서 나가야 해.
## 특유의 무서움과 쫓긴다는 그런 걸 살려." — 감방에서 눈을 뜨고, 손전등을 든 교도관을 피하거나 뚫고, 정문 앞의 「교도관 대표」를
## 이겨야 밖으로 나간다.
## 남쪽(감방 구역)에서 북쪽(정문)으로 간다. 길은 하나가 아니다:
##  - 큰길: 감방 복도 → 식당(밝다, 교도관이 많다) → 마당
##  - 돌아가는 길: 감방 복도 끝 환기구(웅크려야 들어간다, 교도관은 못 들어온다) → 작업장(어둡다) → 마당
##    환기구 중간에서 「죄수 은신처」(휴식·부활·저장, 대장간·금전점)로 빠진다.
##  - 식당과 작업장은 옆문으로도 이어진다.
##  - 마당: 가운데 높은 담으로 서쪽·동쪽 마당이 나뉘고, 감시탑 둘의 탐조등이 한쪽씩 훑는다.
##  - 정문 길(사장님 말 "보스방까지 일자로 쭉달리는 구간"): 마당 가운데에서 정문 앞 광장 철문까지 곧게 뻗은 담 사이 길.
##    들어서면 경보가 울리고 감옥의 모든 교도관이 뒤에서 몰려와 쫓는다(PrisonRush). 들머리 옆에 숨 고를 환기구 구멍이 있다.
##  - 정문 길 끝의 철문 안 「정문 앞 광장」: 처음엔 아무도 없고 철문이 천천히 닫힌다. 쫓아오던 교도관이 문 중간쯤 오면
##    철문이 쾅 닫혀 교도관들이 깔리고, 그 뒤 보스 「교도관 대표」가 나타난다(WardenArena).
## 칸 기호: # 벽 · . 감방 복도 · c 빈 감방(어둡다) · S 처음 눈을 뜬 감방 · M 식당 · W 작업장 · D 문 · V 환기구(낮은 통로)
##   · H 죄수 은신처 · K 은신처 지름길 철문(잠겨 있다) · Y 마당(바깥) · R 정문 길(바깥) · G 광장 철문 · A 정문 앞 광장(보스 싸움터, 바깥)
## 좌표: 칸 (c, r)의 가운데 = ((c - 7) × CELL, (r - 10.5) × CELL). -Z가 북쪽(정문 쪽)이다. 바닥 높이는 0.
## 칸 안의 자리(사물함·그늘·가구 등)는 처음 6m 칸 기준 값에 SCALE을 곱해 쓴다.

const CELL := 8.4
## 칸 안의 자리(사물함·그늘·가구·모퉁이)를 적은 값의 배율: 처음 설계(6m 칸) 기준으로 적고 CELL에 맞춰 늘린다.
const SCALE := CELL / 6.0
const COLS := 15
const ROWS := 22
const MAP: Array[String] = [
	"###############",
	"###AAAAAAAAA###",
	"###AAAAAAAAA###",
	"###AAAAAAAAA###",
	"###AAAAAAAAA###",
	"#######G#######",
	"#######R#######",
	"#######R#######",
	"#YYYYY#R#YYYYY#",
	"#YYYYY#R#YYYYY#",
	"#YYYYY#R#YYYYY#",
	"#YYYYYYRYYYYYY#",
	"#V#D##V#V##D###",
	"#MMMMM#WWWWWWW#",
	"#MMMMMDWWWWWWW#",
	"#MMMMM#WWWWWWW#",
	"#V#D#####V##K##",
	"#.......#V#HHH#",
	"#.#c#c#.#VVHHH#",
	"#.......VV#####",
	"##c#c#S########",
	"###############",
]
const START := Vector2i(6, 20)
const GATE := Vector2i(7, 5)
## 은신처 거점 칸과 은신처 한가운데(x, z: 칸 (11..13, 17..18)의 가운데)
const HIDEOUT := Vector2i(12, 17)
const HIDEOUT_CENTER := Vector2(5.0 * CELL, 7.0 * CELL)
## 은신처와 작업장 사이의 잠긴 철문(지름길, 간수장의 열쇠꾸러미로 열린다)
const SHORTCUT := Vector2i(12, 16)
## 정문 앞 광장 철문 앞(정문 길 끝) 칸
const GATE_FRONT := Vector2i(7, 6)
## 곧은 정문 길의 들머리 칸(마당 가운데)과 쫓아온 교도관이 멈춰 서는 자리(철문 바깥, 철문에서 m)
const ROAD_MOUTH := Vector2i(7, 11)
const GATE_STAND := 1.0
## 벽 높이: 실내(천장까지)와 바깥(높은 담)
const INDOOR_H := 4.6
const OUTDOOR_H := 10.0
## 환기구 천장 높이: 웅크려야(키 1.1m) 들어간다. 교도관(키 1.75m 이상)은 못 들어온다.
const VENT_H := 1.35
## 문 칸 천장(문틀) 높이
const DOOR_H := 3.0
## 광장 철문 너비·높이
const GATE_W := 4.4
const GATE_H := 4.4

## 장소: id → 이름
const AREAS := {
	&"cell_block": "감방 구역",
	&"vent_crawl": "환기구",
	&"hideout": "죄수 은신처",
	&"mess_hall": "식당",
	&"workshop": "작업장",
	&"yard": "감시탑 마당",
	&"gate_road": "정문 길",
	&"warden_court": "정문 앞 광장",
}

## 밝은 곳(교도관이 손전등 없이도 본다): 식당 전체(천장 등이 환하다). 칸 사각형 [c0, r0, c1, r1](끝 칸 포함).
const LIT_ROOMS := [[1, 13, 5, 15]]
## 천장 등(감방 복도·작업장): [칸 c, 칸 r, 깜빡이는지]. 등 밑 둘레 LAMP_POOL m는 밝다(깜빡이는 등은 켜져 있을 때만).
const LAMPS := [
	[1, 17, false], [4, 17, true], [7, 17, false], [2, 19, true], [6, 19, false],
	[8, 13, false], [12, 15, true], [10, 14, false],
]
## 희미한 보조 등(사장님 말 "좀 밝게": 길과 물건이 보이게만 한다). 들키는 「밝은 곳」으로 치지 않는다
## (눈에 보이는 것보다 판정이 불리하지 않게: 보조 등 밑은 보이지만 들키지 않는다).
const FILL_LAMPS: Array[Vector2i] = [Vector2i(4, 19), Vector2i(7, 18), Vector2i(1, 18), Vector2i(12, 13), Vector2i(8, 15),
	Vector2i(10, 16), Vector2i(12, 18)]
const LAMP_POOL := 3.4 * SCALE

## 숨을 곳: [x, z, 너비, 깊이, 웅크려야 하는지, 이름]. 환기구·은신처는 칸 전체가 숨을 곳이다(hide_kind_at).
## 사물함은 벽에 붙은 커다란 옷장(앞이 열려 있다): 안에 들어가 서 있으면 보이지 않는다.
## 그늘은 등이 닿지 않는 구석: 웅크리고 있으면 보이지 않는다.
const LOCKERS := [
	# 식당 남쪽 벽(배식대 옆)
	[Vector2i(1, 15), Vector2(-1.6, 2.2)], [Vector2i(5, 15), Vector2(1.6, 2.2)],
	# 작업장 동쪽 벽과 북쪽 벽
	[Vector2i(13, 13), Vector2(2.2, -1.2)], [Vector2i(13, 15), Vector2(2.2, 0.6)], [Vector2i(9, 13), Vector2(0.0, -2.2)],
]
## 사물함 크기(안쪽)
const LOCKER_SIZE := Vector2(1.3, 1.1)
## 그늘(웅크리면 숨는다): 칸과 칸 안 자리, 반지름(6m 칸 기준, SCALE을 곱한다). 감방 안은 그늘이 아니라 늘 안전하다(is_cell_room).
const SHADOWS := [
	[Vector2i(7, 15), Vector2(-2.0, 2.0), 2.0], [Vector2i(11, 13), Vector2(1.5, -2.0), 2.0],
	[Vector2i(1, 8), Vector2(-1.5, -1.5), 2.2], [Vector2i(13, 11), Vector2(1.5, 1.5), 2.2],
]

## 교도관 순찰: [종, [칸, 칸, ...]](칸을 차례로 돌고 끝에서 되돌아간다). 첫 칸에서 생긴다.
const PATROLS := [
	# 감방 구역: 순찰 교도관이 복도를 오간다(손전등)
	[&"patrol_guard", [Vector2i(1, 17), Vector2i(7, 17), Vector2i(7, 19), Vector2i(1, 19)]],
	# 식당: 방패 교도관과 순찰 교도관, 전기봉 교도관
	[&"shield_guard", [Vector2i(2, 13), Vector2i(4, 15)]],
	[&"patrol_guard", [Vector2i(5, 13), Vector2i(1, 14), Vector2i(3, 15)]],
	[&"shock_guard", [Vector2i(3, 14), Vector2i(3, 12), Vector2i(3, 14), Vector2i(5, 14)]],
	# 작업장: 감시견과 순찰 교도관, 열쇠 든 간수장(정예)
	[&"guard_dog", [Vector2i(8, 14), Vector2i(12, 14), Vector2i(12, 13), Vector2i(8, 15)]],
	[&"patrol_guard", [Vector2i(13, 15), Vector2i(10, 15), Vector2i(10, 13)]],
	[&"head_jailer", [Vector2i(11, 14), Vector2i(9, 14)]],
	# 마당: 순찰 교도관·감시견·방패 교도관이 돈다
	[&"patrol_guard", [Vector2i(1, 9), Vector2i(5, 9)]],
	[&"guard_dog", [Vector2i(12, 10), Vector2i(9, 10), Vector2i(9, 8)]],
	[&"shield_guard", [Vector2i(9, 11), Vector2i(4, 11)]],
	[&"shock_guard", [Vector2i(2, 10), Vector2i(2, 8), Vector2i(5, 8)]],
]
## 감시탑(마당 담 위): [칸(벽 칸), 탐조등이 훑는 마당 칸 둘(이 사이를 오간다), 사수가 서는지]
const TOWERS := [
	[Vector2i(0, 9), Vector2i(2, 8), Vector2i(5, 11), true],
	[Vector2i(14, 10), Vector2i(12, 8), Vector2i(9, 11), true],
]
## 경보가 울리면 지원 교도관이 들어오는 문(칸): 문 칸에서 생겨 플레이어 쪽으로 온다.
const REINFORCE_DOORS: Array[Vector2i] = [Vector2i(3, 16), Vector2i(3, 12), Vector2i(11, 12), Vector2i(6, 14), Vector2i(13, 8)]
## 모퉁이 추격(사장님 결정, PrisonChase): [이름, 모퉁이 칸, 모퉁이를 지나 들어서는 칸, 교도관이 튀어나오는 자리(모퉁이 칸 가운데에서 x, z m, 6m 칸 기준)].
## 쫓기는 동안(경보 중) 모퉁이 칸에서 들어서는 칸으로 넘어가면 0.5초 뒤 그 모퉁이에서 교도관 1명이 튀어나온다.
## 큰길(감방 복도 → 식당 문, 식당 → 마당 문), 돌아가는 길(작업장 → 마당 문). 곧은 정문 길은 모퉁이 대신 전원 추격(PrisonRush)이다.
const CHASE_CORNERS := [
	["감방 복도 → 식당 문", Vector2i(3, 17), Vector2i(3, 16), Vector2(1.2, 2.2)],
	["식당 → 마당 문", Vector2i(3, 12), Vector2i(3, 11), Vector2(4.2, -3.8)],
	["작업장 → 마당 문", Vector2i(11, 12), Vector2i(11, 11), Vector2(-4.2, -3.8)],
]


## 모퉁이 추격 i에서 교도관이 튀어나오는 자리(월드 좌표, 바닥 높이 0)
static func chase_point(i: int) -> Vector3:
	var spec: Array = CHASE_CORNERS[i]
	var at: Vector2 = cell_center(spec[1]) + (spec[3] as Vector2) * SCALE
	return Vector3(at.x, 0.0, at.y)


static func kind_at(c: Vector2i) -> String:
	if c.y < 0 or c.y >= ROWS or c.x < 0 or c.x >= COLS:
		return "#"
	return MAP[c.y].substr(c.x, 1)


static func is_floor(c: Vector2i) -> bool:
	return kind_at(c) != "#"


## 감방(창살 방: 빈 감방·깨어난 감방)인지. 교도관은 감방 안에 들어오지 못한다(사장님 결정).
static func is_cell_room(c: Vector2i) -> bool:
	var k := kind_at(c)
	return k == "c" or k == "S"


## 감방 창살의 빠져나갈 틈 가운데(x, z). side: -1 북쪽 창살, 1 남쪽 창살
static func cell_gap_point(c: Vector2i, side: int = -1) -> Vector2:
	var p := cell_center(c)
	return Vector2(p.x + cell_gap_offset(c), p.y + float(side) * CELL * 0.5)


## 감방 창살 틈의 가운데가 칸 가운데에서 x로 얼마나 비켜 있는지와 틈 너비
static func cell_gap_offset(c: Vector2i) -> float:
	return (1.2 if kind_at(c) == "c" else -0.4) * SCALE


static func cell_gap_width(c: Vector2i) -> float:
	return 1.3 if kind_at(c) == "c" else 0.95


## 교도관이 들어오지 못하는 곳(감방 안, 정문 앞 광장)인지. margin: 광장 둘레를 넓혀 볼 만큼(m)
static func guard_keep_out(p: Vector2, margin: float = 0.0) -> bool:
	return is_cell_room(cell_at(p)) or in_arena(p, margin)


## 교도관이 못 들어오는 곳(target)으로 가려 할 때 대신 멈춰 설 문턱(from에서 가까운 쪽).
## 감방: 창살 틈 바깥 복도 / 광장: 철문 한가운데 바로 바깥(사장님 말 "경비원들 문중간쯤 왔을때 철문이 쾅").
static func keep_out_doorstep(target: Vector2, from: Vector2) -> Vector2:
	if in_arena(target, 0.5):
		var g := gate_point()
		return Vector2(g.x, g.y + GATE_STAND)
	var c := cell_at(target)
	var best := from
	var best_d := INF
	for side: int in [-1, 1]:
		if kind_at(c + Vector2i(0, side)) != ".":
			continue
		var gp := cell_gap_point(c, side) + Vector2(0, float(side) * 1.2)
		var d := gp.distance_to(from)
		if d < best_d:
			best_d = d
			best = gp
	return best


## 곧은 정문 길(사장님 말 "보스방까지 일자로 쭉달리는 구간") 칸인지
static func is_road(c: Vector2i) -> bool:
	return kind_at(c) == "R"


## 바깥(하늘이 보이는) 칸인지
static func is_outdoor(c: Vector2i) -> bool:
	return kind_at(c) in ["Y", "R", "G", "A"]


## 칸의 천장 높이(바깥은 0 = 천장 없음)
static func ceiling_at(c: Vector2i) -> float:
	match kind_at(c):
		"V":
			return VENT_H
		"D", "K":
			return DOOR_H
		"Y", "R", "G", "A", "#":
			return 0.0
	return INDOOR_H


static func cell_center(c: Vector2i) -> Vector2:
	return Vector2((float(c.x) - 7.0) * CELL, (float(c.y) - 10.5) * CELL)


static func cell_at(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL + 7.5), floori(p.y / CELL + 11.0))


static func half_extent() -> Vector2:
	return Vector2(COLS * CELL * 0.5, ROWS * CELL * 0.5)


## 보스 싸움터(정문 앞 광장) 바닥 사각형(x, z)
static func arena_rect() -> Rect2:
	var a := cell_center(Vector2i(3, 1)) - Vector2.ONE * CELL * 0.5
	var b := cell_center(Vector2i(11, 4)) + Vector2.ONE * CELL * 0.5
	return Rect2(a, b - a)


## 광장 철문 자리(광장 남쪽 가장자리 가운데, x, z)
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


## 걸어서 닿는 칸. avoid의 칸 종류는 지나가지 않는다(예: "V" — 환기구를 빼고도 길이 있는지).
static func reachable_from(start: Vector2i, avoid: String = "") -> Dictionary:
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for n in neighbors(c):
			if seen.has(n) or (avoid != "" and avoid.contains(kind_at(n))):
				continue
			seen[n] = true
			queue.append(n)
	return seen


## 장소 id(위치 x, z)
static func area_at(p: Vector2) -> StringName:
	var c := cell_at(p)
	match kind_at(c):
		".", "c", "S":
			return &"cell_block"
		"V":
			return &"vent_crawl"
		"H", "K":
			return &"hideout"
		"M":
			return &"mess_hall"
		"W":
			return &"workshop"
		"Y":
			return &"yard"
		"R":
			return &"gate_road"
		"G", "A":
			return &"warden_court"
		"D":
			if c.y >= 16:
				return &"cell_block"
			if c.y == 12:
				return &"yard"
			return &"mess_hall"
	if c.y <= 5:
		return &"warden_court"
	if c.y <= 7:
		return &"gate_road"
	if c.y <= 11:
		return &"yard"
	if c.y <= 15:
		return &"mess_hall" if c.x <= 6 else &"workshop"
	return &"cell_block"


## 벽 칸 가운데 바닥 칸과 맞닿은 것(벽을 세울 칸)
static func wall_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for r in ROWS:
		for c in COLS:
			var cc := Vector2i(c, r)
			if is_floor(cc):
				continue
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					if is_floor(cc + Vector2i(dx, dz)):
						out.append(cc)
						break
				if out.has(cc):
					break
	return out


## 벽 칸의 높이: 바깥 칸과 맞닿으면 높은 담, 아니면 실내 벽
static func wall_height(c: Vector2i) -> float:
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if is_outdoor(c + Vector2i(dx, dz)):
				return OUTDOOR_H
	return INDOOR_H + 0.4


## 사물함 안쪽 사각형(x, z)
static func locker_rect(i: int) -> Rect2:
	var spec: Array = LOCKERS[i]
	var at: Vector2 = cell_center(spec[0]) + (spec[1] as Vector2) * SCALE
	return Rect2(at - LOCKER_SIZE * 0.5, LOCKER_SIZE)


## 사물함이 붙은 벽 쪽(사물함 등판이 있는 방향, 단위 벡터 x, z)
static func locker_back(i: int) -> Vector2:
	var off: Vector2 = LOCKERS[i][1]
	if absf(off.x) > absf(off.y):
		return Vector2(signf(off.x), 0.0)
	return Vector2(0.0, signf(off.y))


## 위치(x, z)가 숨을 곳인지: 0 아님 · 1 늘 숨는다(환기구·은신처·사물함 안) · 2 웅크려야 숨는다(그늘)
static func hide_kind_at(p: Vector2) -> int:
	var k := kind_at(cell_at(p))
	if k == "V" or k == "H" or k == "c" or k == "S":
		return 1
	for i in LOCKERS.size():
		if locker_rect(i).has_point(p):
			return 1
	for s: Array in SHADOWS:
		var at: Vector2 = cell_center(s[0]) + (s[1] as Vector2) * SCALE
		if p.distance_to(at) <= float(s[2]) * SCALE:
			return 2
	return 0


## 늘 밝은 방 안인지(식당)
static func in_lit_room(p: Vector2) -> bool:
	var c := cell_at(p)
	for r: Array in LIT_ROOMS:
		if c.x >= int(r[0]) and c.x <= int(r[2]) and c.y >= int(r[1]) and c.y <= int(r[3]):
			return true
	return false


## 칸 가운데의 월드 좌표(바닥 높이 0)
static func cell_point(c: Vector2i) -> Vector3:
	var p := cell_center(c)
	return Vector3(p.x, 0.0, p.y)
