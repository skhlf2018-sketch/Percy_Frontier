class_name ParegoLayout
extends RefCounted
## 5지역 「파레고」의 배치와 땅 규칙(사장님이 지은 이름. 블록 장난감으로 지은 세상).
## 「파멸된 로봇」을 쓰러뜨린 캐릭터만 기계성 왕좌의 방 포탈로 들어온다.
## 좌표는 지도 중심이 원점, -Z가 북쪽, 단위는 m. 한 변 896m(써디 정글·포르스 시티와 같은 크기).
## 땅 전체가 돌기 달린 큰 판(바닥 판)이다: 돌기 간격 U(0.8m). 언덕은 판을 계단처럼 쌓은 모양이라 높이가 STEP(블록 한 단)
## 단위로만 오르내린다(완만한 둔덕을 계단으로 나눠 단마다 넓고 평평한 층이 생긴다). 땅의 돌기·타일 길·파란 판 호수는 땅 셰이더(parego_ground)가 그린다.
## - 남서 「블록 마을」: 도착 지점, 거점(휴식·부활·저장), 대장간·금전점, 기계성으로 돌아가는 포탈
## - 가운데 「꽃 블록 들판」: 꽃 블록이 가득한 들판. 서쪽 「브릭 숲」: 블록 나무가 빽빽하다
## - 동쪽 「블록 바위 언덕」: 판을 높이 쌓은 계단 언덕과 회색 블록 바위, 남동 「파란 판 호수」(낮에는 희귀 「무지개 블록 용」)
## - 가운데 위 「장난감 공사장」: 블록 기중기와 블록 더미(꼬마 블록이 떼가 합체한다)
## - 북동 「무지개 탑 언덕」: 알록달록 블록 탑이 숲처럼 섰다(그 사이에 「흔들 블록탑」이 섞여 있다)
## - 북쪽 「블록성」: 보스 「거대 렉오」(사장님이 지은 이름)의 성. 블록을 높이 쌓은 네모난 성벽과 탑, 남쪽 성문(블록 창살),
##   안뜰이 보스 전장이고 북쪽에 블록 왕좌가 있다(ParegoCastle·GiantRekoArena). 성문 양옆에 흔들 블록탑 둘이 지킨다.
## 지역 가장자리는 블록을 높이 쌓은 산이 둘러싼다. 여러 스레드에서 땅을 함께 계산하므로 만든 뒤에는 읽기만 한다.

const HALF_SIZE := 448.0
const SEED := 5505
## 돌기 간격(블록 한 칸, m)과 땅 계단 높이(블록 한 단)
const U := 0.8
const STEP := 0.96
## 가장자리 산이 시작하는 곳
const RIM := 404.0

## 주요 장소(x, z)
const VILLAGE := Vector2(-260, 312)          # 블록 마을(도착·거점·대장간·금전점·돌아가는 포탈)
const VILLAGE_RADIUS := 42.0
## 마을 마당(타일)의 반지름
const SQUARE_RADIUS := 24.0
const MEADOW := Vector2(-60, 150)            # 꽃 블록 들판
const MEADOW_RADIUS := 95.0
const FOREST := Rect2(-410, -230, 250, 330)  # 브릭 숲
const HILLS := Rect2(130, -110, 250, 230)    # 블록 바위 언덕
const LAKE := Vector2(175, 270)              # 파란 판 호수
const LAKE_RADIUS := 66.0
const YARD := Rect2(-110, -140, 160, 110)    # 장난감 공사장
const TOWERS := Rect2(130, -390, 240, 170)   # 무지개 탑 언덕
## 언덕 둔덕: [가운데, 반지름, 높이]. 가운데로 갈수록 고르게 높아지고(기울기 약 0.1), 블록 한 단마다 넓은 층이 된다.
const HILL_MOUNDS := [
	[Vector2(232, -18), 88.0, 9.6], [Vector2(322, 68), 58.0, 5.8], [Vector2(196, 84), 46.0, 3.8], [Vector2(334, -78), 52.0, 6.7],
]
const TOWER_MOUNDS := [[Vector2(262, -312), 72.0, 2.9], [Vector2(170, -360), 40.0, 1.9]]
## 성터: 블록성과 그 앞마당 자리. 나무·바위·탑·들판 무리를 놓지 않는다(성문 양옆의 흔들 블록탑 둘만 지킨다).
const CASTLE_SITE := Rect2(-112, -425, 224, 140)
const CASTLE_FRONT := Vector2(0, -272)
## 블록성: 바깥 성벽 사각형(x, z), 성벽 두께·높이(블록 13단), 남쪽 성문(벽 두께 가운데, 너비·높이), 안뜰(보스 전장), 왕좌 자리.
## 모두 돌기 격자(U)와 블록 높이(STEP)에 맞춘다.
const CASTLE := Rect2(-40, -396, 80, 80)
const CASTLE_WALL := 3.2
const CASTLE_WALL_H := 12.48
const CASTLE_GATE := Vector2(0, -317.6)
const CASTLE_GATE_W := 6.4
const CASTLE_GATE_H := 7.68
const COURTYARD := Rect2(-36.8, -392.8, 73.6, 73.6)
const THRONE := Vector2(0, -385.6)

## 꽃 블록 들판 남쪽, 큰길 위에 걸친 무지개 블록 다리(아치): 가운데, 안쪽 반지름, 색 띠 수(띠마다 한 칸)
const ARCH := Vector2(-54.4, 124.8)
const ARCH_RADIUS := 6.4
const ARCH_BANDS := 6
## 장난감 공사장의 물건: [종류, 자리(x, z), 반지름] — 0 블록 기중기, 1 블록 더미, 2 짓다 만 벽
const YARD_PROPS := [
	[0, Vector2(30, -100), 3.2],
	[1, Vector2(-90, -125), 3.0], [1, Vector2(-75, -45), 3.0], [1, Vector2(10, -135), 3.0], [1, Vector2(40, -55), 3.0],
	[2, Vector2(-50, -132), 5.6],
]

## 타일 길(꺾은선). 길은 평평하고 돌기 없는 타일이다.
const PATH_HALF := 3.2
const PATHS := [
	[Vector2(-260, 312), Vector2(-200, 250), Vector2(-120, 200), Vector2(-60, 150), Vector2(-40, 60), Vector2(-30, -26),
		Vector2(-20, -150), Vector2(-4, -250), Vector2(0, -272)],
	[Vector2(-60, 150), Vector2(40, 200), Vector2(104, 236)],
	[Vector2(-30, -26), Vector2(60, -10), Vector2(146, 6)],
	[Vector2(60, -10), Vector2(140, -140), Vector2(196, -222)],
	[Vector2(-30, -26), Vector2(-110, -48), Vector2(-188, -56)],
	# 블록성 앞에서 성문까지
	[Vector2(0, -272), Vector2(0, -314.4)],
]

## 보급 비콘(공명 이동 거점): id → (x, z). 모두 타일 길 위에 있다.
const BEACONS := {
	&"flower_meadow": Vector2(-50.8, 108),
	&"brick_forest": Vector2(-188, -56),
	&"block_hills": Vector2(146, 6),
	&"plate_lake": Vector2(104, 236),
	&"toy_yard": Vector2(-28, -40),
	&"rainbow_towers": Vector2(196, -222),
	&"castle_site": Vector2(0, -272),
}
const BEACON_NAMES := {
	&"flower_meadow": "꽃 블록 들판", &"brick_forest": "브릭 숲 입구", &"block_hills": "바위 언덕 아래",
	&"plate_lake": "호숫가", &"toy_yard": "공사장 입구", &"rainbow_towers": "무지개 탑 언덕", &"castle_site": "블록성 앞",
}

## 지역 안의 장소 이름(발견 알림·지도)
const AREAS := {
	&"brick_village": "블록 마을",
	&"flower_meadow": "꽃 블록 들판",
	&"brick_forest": "브릭 숲",
	&"block_hills": "블록 바위 언덕",
	&"plate_lake": "파란 판 호수",
	&"toy_yard": "장난감 공사장",
	&"rainbow_towers": "무지개 탑 언덕",
	&"reko_castle": "블록성",
	&"parego_fields": "파레고 들판",
}
const AREA_LABELS := {
	&"brick_village": VILLAGE, &"flower_meadow": MEADOW, &"brick_forest": Vector2(-285, -65), &"block_hills": Vector2(255, 5),
	&"plate_lake": LAKE, &"toy_yard": Vector2(-30, -85), &"rainbow_towers": Vector2(250, -305),
	&"reko_castle": Vector2(0, -355), &"parego_fields": Vector2(120, 110),
}

## 야외 무리: [x, z, 구성, 설정](m 좌표). 넓은 들판의 나머지 무리는 generated_encounters()가 구역별 표에서 고른다.
## 「합체 블록 거인」은 어디에도 두지 않는다: 꼬마 블록이들이 합체해야만 나온다.
const BITS := [[&"brick_bit", 4]]
const HOUNDS := [[&"brick_hound", 3]]
const ENCOUNTERS := [
	# 마을 밖 첫 들판(Lv 75~82): 꼬마 블록이 넷, 블록 멍멍이 셋, 조립 병정
	[-196, 236, BITS, {"spread": 2.6}],
	[-150, 296, HOUNDS, {"spread": 3.0}],
	[-232, 214, [[&"brick_soldier", 1]], {}],
	# 꽃 블록 들판(Lv 75~84)
	[-72, 104, [[&"brick_soldier", 2]], {"spread": 3.0}],
	[-6, 172, [[&"brick_thrower", 1], [&"brick_soldier", 1]], {"spread": 3.0}],
	[-104, 164, [[&"brick_bird", 2]], {"spread": 5.0}],
	# 장난감 공사장: 꼬마 블록이 떼(셋 넘게 모이면 합체한다)와 블록 투척꾼
	[-62, -96, [[&"brick_bit", 5]], {"spread": 3.0}],
	[8, -112, BITS, {"spread": 2.6}],
	[-92, -56, [[&"brick_thrower", 2]], {"spread": 3.0}],
	# 브릭 숲: 멍멍이 떼와 태엽 블록새
	[-282, -104, HOUNDS, {"spread": 3.0}],
	[-332, 18, [[&"brick_bird", 2]], {"spread": 5.0}],
	[-222, -172, [[&"brick_soldier", 2]], {"spread": 3.0}],
	# 블록 바위 언덕: 투척꾼이 높은 곳에서 던진다
	[222, -42, [[&"brick_thrower", 2]], {"spread": 3.0}],
	[302, 58, [[&"brick_soldier", 1], [&"brick_thrower", 1]], {"spread": 3.0}],
	[262, -82, [[&"brick_tower", 1]], {}],
	# 파란 판 호수: 낮에만 무지개 블록 용(희귀)
	[175, 270, [[&"rainbow_dragon", 1]], {"cond": "day"}],
	[122, 302, BITS, {"spread": 2.6}],
	[232, 228, [[&"brick_bird", 2]], {"spread": 5.0}],
	# 무지개 탑 언덕: 흔들 블록탑(장식 탑과 똑같이 생겼다)
	[202, -302, [[&"brick_tower", 1]], {}],
	[262, -342, [[&"brick_tower", 1]], {}],
	[312, -270, [[&"brick_tower", 1]], {}],
	[232, -258, [[&"brick_thrower", 1]], {}],
	# 블록성 앞(Lv 80~89)
	[-42, -248, [[&"brick_soldier", 2]], {"spread": 3.0}],
	[52, -250, HOUNDS, {"spread": 3.0}],
	# 블록성 성문 양옆: 흔들 블록탑 둘(성문 탑 앞 장식처럼 서 있다)
	[-14.4, -300, [[&"brick_tower", 1]], {}],
	[14.4, -300, [[&"brick_tower", 1]], {}],
]

## 구역별 무리 표: 구역 → [[구성, 설정, 무게, 최소 위험도], ...] (위험도는 마을에서 멀수록 크다)
const ZONE_TABLES := {
	&"fields": [
		[[[&"brick_soldier", 1]], {}, 2.0, 0.0],
		[HOUNDS, {"spread": 3.0}, 1.4, 0.0],
		[BITS, {"spread": 2.6}, 1.4, 0.0],
		[[[&"brick_thrower", 1]], {}, 1.0, 0.1],
		[[[&"brick_bird", 2]], {"spread": 5.0}, 0.8, 0.2],
	],
	&"meadow": [
		[[[&"brick_soldier", 1]], {}, 2.0, 0.0],
		[BITS, {"spread": 2.6}, 1.5, 0.0],
		[[[&"brick_bird", 1]], {}, 1.0, 0.0],
		[[[&"brick_thrower", 1]], {}, 0.8, 0.0],
	],
	&"forest": [
		[HOUNDS, {"spread": 3.0}, 2.0, 0.0],
		[[[&"brick_bird", 2]], {"spread": 5.0}, 1.5, 0.0],
		[[[&"brick_soldier", 1]], {}, 1.0, 0.0],
	],
	&"hills": [
		[[[&"brick_thrower", 1]], {}, 2.0, 0.0],
		[[[&"brick_soldier", 2]], {"spread": 3.0}, 1.2, 0.0],
		[[[&"brick_bird", 1]], {}, 1.0, 0.0],
		[[[&"brick_tower", 1]], {}, 0.6, 0.0],
	],
	&"lake": [
		[BITS, {"spread": 2.6}, 1.5, 0.0],
		[[[&"brick_bird", 2]], {"spread": 5.0}, 1.5, 0.0],
		[[[&"brick_soldier", 1]], {}, 1.0, 0.0],
	],
	&"yard": [
		[[[&"brick_bit", 5]], {"spread": 3.0}, 2.5, 0.0],
		[[[&"brick_thrower", 1]], {}, 1.5, 0.0],
		[[[&"brick_soldier", 1]], {}, 1.0, 0.0],
	],
	&"towers": [
		[[[&"brick_tower", 1]], {}, 2.5, 0.0],
		[[[&"brick_thrower", 1]], {}, 1.0, 0.0],
		[[[&"brick_bird", 1]], {}, 1.0, 0.0],
	],
	&"castle": [
		[[[&"brick_soldier", 2]], {"spread": 3.0}, 2.0, 0.0],
		[HOUNDS, {"spread": 3.0}, 1.2, 0.0],
		[[[&"brick_tower", 1]], {}, 0.8, 0.0],
	],
}
const GENERATED_SPACING := 42.0

## 땅 색(sRGB, 바닥 판 빛깔)
const COL_GRASS := Color(0.3, 0.6, 0.2)
const COL_MEADOW := Color(0.45, 0.7, 0.22)
const COL_FOREST := Color(0.15, 0.42, 0.17)
const COL_HILL := Color(0.78, 0.68, 0.48)
const COL_HILL_TOP := Color(0.66, 0.66, 0.64)
const COL_TOWERS := Color(0.66, 0.58, 0.82)
const COL_YARD := Color(0.62, 0.63, 0.64)
const COL_SITE := Color(0.34, 0.35, 0.38)
const COL_LAKE := Color(0.1, 0.4, 0.85)
const COL_PATH := Color(0.88, 0.78, 0.56)
const COL_SQUARE := Color(0.86, 0.84, 0.78)

## 장식 종류(나무·바위·꽃·흩어진 블록·장식 탑)
enum Deco { TREE_ROUND, TREE_PINE, TREE_FRUIT, ROCK, FLOWER, LOOSE, TOWER }

var _n_low: FastNoiseLite
var _n_hill: FastNoiseLite
var _n_col: FastNoiseLite
var _paths: PolylineIndex
## 장식: [종류, 자리(x, z), 크기 배율, 씨앗] — ParegoDecor가 세운다.
var _decor: Array = []
## 막힌 자리(나무 밑동·바위·탑): Vector3(x, z, 반지름), 칸 → 번호들
var _blockers: Array[Vector3] = []
var _by_cell: Dictionary = {}
var _with_decor := true

const CELL := 32.0


## with_decor: 장식 목록을 만들지(땅 계산 스레드는 높이만 쓰므로 만들지 않는다).
func _init(with_decor: bool = true) -> void:
	_n_low = FastNoiseLite.new()
	_n_low.seed = SEED
	_n_low.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n_low.frequency = 0.012
	_n_low.fractal_octaves = 2
	_n_hill = FastNoiseLite.new()
	_n_hill.seed = SEED + 7
	_n_hill.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n_hill.frequency = 0.02
	_n_hill.fractal_octaves = 3
	_n_col = FastNoiseLite.new()
	_n_col.seed = SEED + 3
	_n_col.frequency = 0.03
	var lines: Array = []
	for line: Array in PATHS:
		var l: Array[Vector2] = []
		for v: Vector2 in line:
			l.append(v)
		lines.append(l)
	_paths = PolylineIndex.new(lines, HALF_SIZE, 14.0)
	_with_decor = with_decor
	if with_decor:
		_make_decor()


# --- 땅 ---

static func _inside(r: Rect2, p: Vector2, blend: float) -> float:
	var dx := minf(p.x - r.position.x, r.end.x - p.x)
	var dz := minf(p.y - r.position.y, r.end.y - p.y)
	return clampf(minf(dx, dz) / blend, 0.0, 1.0)


func path_distance(p: Vector2) -> float:
	return _paths.distance(p)


func on_path(p: Vector2, margin: float = 0.0) -> bool:
	return path_distance(p) <= PATH_HALF + margin


static func in_village(p: Vector2, margin: float = 0.0) -> bool:
	return p.distance_to(VILLAGE) < VILLAGE_RADIUS + margin


static func in_lake(p: Vector2, margin: float = 0.0) -> bool:
	return p.distance_to(LAKE) < LAKE_RADIUS + margin


static func in_castle_site(p: Vector2, margin: float = 0.0) -> bool:
	return CASTLE_SITE.grow(margin).has_point(p)


## 블록성(성벽 안쪽 포함) 자리인지
static func in_castle(p: Vector2, margin: float = 0.0) -> bool:
	return CASTLE.grow(margin).has_point(p)


## 성 안뜰(보스 전장) 안인지(가장자리에서 inset만큼 들어온 곳)
static func in_courtyard(p: Vector2, inset: float = 0.0) -> bool:
	return COURTYARD.grow(-inset).has_point(p)


## 평평하게 펴는 정도(마을·호수·공사장·성터·길): 1이면 높이 0
func _flatten(p: Vector2) -> float:
	var f := smoothstep(VILLAGE_RADIUS + 14.0, VILLAGE_RADIUS, p.distance_to(VILLAGE))
	f = maxf(f, smoothstep(LAKE_RADIUS + 16.0, LAKE_RADIUS + 2.0, p.distance_to(LAKE)))
	f = maxf(f, _inside(YARD.grow(10.0), p, 10.0))
	f = maxf(f, _inside(CASTLE_SITE.grow(14.0), p, 14.0))
	var pd := path_distance(p)
	if pd < 12.0:
		f = maxf(f, smoothstep(10.0, PATH_HALF + 1.0, pd))
	return f


## 계단으로 나누기 전의 매끈한 높이
func smooth_height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	# 들판·숲은 평평한 바닥 판이다. 언덕(둔덕)만 블록 단으로 쌓여 오른다.
	var h := 0.0
	# 언덕: 둔덕(고른 기울기)들 가운데 가장 높은 것, 층 가장자리가 구불구불하게 잡음을 조금 더한다.
	var mound := 0.0
	for m: Array in HILL_MOUNDS:
		mound = maxf(mound, float(m[2]) * clampf(1.0 - p.distance_to(m[0]) / float(m[1]), 0.0, 1.0))
	for m: Array in TOWER_MOUNDS:
		mound = maxf(mound, float(m[2]) * clampf(1.0 - p.distance_to(m[0]) / float(m[1]), 0.0, 1.0))
	if mound > 0.0:
		h += mound + _n_hill.get_noise_2d(x, z) * 0.7 * minf(mound, 1.0)
	h = lerpf(h, 0.0, _flatten(p))
	# 가장자리 너머는 산 뒤로 솟는다(보이지 않는다).
	var e := maxf(absf(x), absf(z))
	if e > HALF_SIZE - 6.0:
		h += (e - (HALF_SIZE - 6.0)) * 0.5
	return h


## 땅 높이: 판 두 장(STEP) 단위의 계단
func height(x: float, z: float) -> float:
	return floorf(smooth_height(x, z) / STEP + 0.5) * STEP


## 지형 격자 한 점의 [높이, 색, 지표 비율]
func sample(x: float, z: float) -> Array:
	var p := Vector2(x, z)
	var h := height(x, z)
	var w := _weights(p)
	return [h, _color(p, h, w), w]


## 바닥 판 색(정점 색, sRGB): 구역마다 다른 빛깔의 판. 판마다의 얼룩은 셰이더가 넣는다.
func _color(p: Vector2, h: float, w: Color) -> Color:
	var v := _n_col.get_noise_2d(p.x, p.y) * 0.5 + 0.5
	var c := COL_GRASS.lerp(COL_GRASS.lightened(0.08), v)
	c = c.lerp(COL_MEADOW, smoothstep(MEADOW_RADIUS + 10.0, MEADOW_RADIUS - 20.0, p.distance_to(MEADOW)))
	c = c.lerp(COL_FOREST, _inside(FOREST, p, 24.0))
	var hill := _inside(HILLS, p, 30.0)
	if hill > 0.0:
		c = c.lerp(COL_HILL.lerp(COL_HILL_TOP, clampf((h - 4.0) / 5.0, 0.0, 1.0)), hill)
	c = c.lerp(COL_TOWERS, _inside(TOWERS, p, 24.0))
	c = c.lerp(COL_YARD, _inside(YARD, p, 6.0))
	c = c.lerp(COL_SITE, _inside(CASTLE_SITE, p, 4.0))
	c = c.lerp(COL_LAKE, w.b)
	# 타일(길·마을 마당)
	var square := 1.0 if p.distance_to(VILLAGE) < SQUARE_RADIUS else 0.0
	c = c.lerp(COL_SQUARE, square)
	c = c.lerp(COL_PATH, w.g * (1.0 - square))
	return c


## 지표 종류 비율: r 돌기 판, g 돌기 없는 타일(길·마을 마당), b 파란 판(호수), a 쓰지 않음
func _weights(p: Vector2) -> Color:
	var water := 1.0 - smoothstep(LAKE_RADIUS - 1.0, LAKE_RADIUS + 0.5, p.distance_to(LAKE))
	var tile := 1.0 - smoothstep(PATH_HALF - 0.4, PATH_HALF + 0.4, path_distance(p))
	if p.distance_to(VILLAGE) < SQUARE_RADIUS:
		tile = 1.0
	tile *= 1.0 - water
	var plate := clampf(1.0 - tile - water, 0.0, 1.0)
	return Color(plate, tile, water, 0.0)


# --- 장소 ---

func area_at(p: Vector2) -> StringName:
	if in_village(p, 8.0):
		return &"brick_village"
	if in_castle_site(p, 10.0):
		return &"reko_castle"
	if in_lake(p, 12.0):
		return &"plate_lake"
	if YARD.grow(10.0).has_point(p):
		return &"toy_yard"
	if TOWERS.grow(8.0).has_point(p):
		return &"rainbow_towers"
	if HILLS.grow(8.0).has_point(p):
		return &"block_hills"
	if FOREST.grow(8.0).has_point(p):
		return &"brick_forest"
	if p.distance_to(MEADOW) < MEADOW_RADIUS:
		return &"flower_meadow"
	return &"parego_fields"


## 장소 id의 자리. 모르면 Vector2.INF
static func place(id: StringName) -> Vector2:
	match id:
		&"brick_village", &"village": return VILLAGE
		&"flower_meadow", &"meadow": return MEADOW
		&"brick_forest", &"forest": return FOREST.get_center()
		&"block_hills", &"hills": return HILLS.get_center()
		&"plate_lake", &"lake": return LAKE
		&"toy_yard", &"yard": return YARD.get_center()
		&"rainbow_towers", &"towers": return TOWERS.get_center()
		&"reko_castle", &"castle_site", &"castle": return CASTLE.get_center()
		&"parego_fields": return Vector2(120, 110)
	return Vector2.INF


# --- 장식(나무·바위·꽃·탑) ---

## 돌기 격자에 맞춘 자리(블록은 모두 격자에 맞춰 놓인다)
static func snap(p: Vector2) -> Vector2:
	return Vector2(roundf(p.x / U) * U, roundf(p.y / U) * U)


## 반지름 r 안이 평평한지(계단 경사에 걸치지 않는지)
func is_flat(p: Vector2, r: float) -> bool:
	var h := height(p.x, p.y)
	for o: Vector2 in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r), Vector2(r, r), Vector2(-r, -r)]:
		if not is_equal_approx(height(p.x + o.x, p.y + o.y), h):
			return false
	return true


## 장식을 놓지 않는 자리: 마을·성터·길·비콘 둘레·가장자리 산
func _keep_clear(p: Vector2, r: float) -> bool:
	if in_village(p, 14.0 + r) or in_castle_site(p, 8.0 + r) or maxf(absf(p.x), absf(p.y)) > RIM - 6.0 - r:
		return true
	if path_distance(p) < PATH_HALF + 2.5 + r:
		return true
	for id: StringName in BEACONS:
		if p.distance_to(BEACONS[id]) < 12.0 + r:
			return true
	return false


func _make_decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 101
	# 무지개 다리의 두 발과 공사장 물건을 먼저 막아 둔다(나무가 겹치지 않게).
	var foot := ARCH_RADIUS + ARCH_BANDS * U * 0.5
	_add_blocker(ARCH + Vector2(-foot, 0), 2.8)
	_add_blocker(ARCH + Vector2(foot, 0), 2.8)
	for prop: Array in YARD_PROPS:
		_add_blocker(prop[1], float(prop[2]))
	# 구역별 격자 간격과 확률
	var step := 10.0
	var n := int(HALF_SIZE * 2.0 / step)
	for iz in n:
		for ix in n:
			var p := Vector2(-HALF_SIZE + (ix + 0.5) * step, -HALF_SIZE + (iz + 0.5) * step)
			p += Vector2(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.35)) * step
			var roll := rng.randf()
			var kind_roll := rng.randf()
			var scale := rng.randf_range(0.85, 1.3)
			var seed_v := rng.randi()
			_try_place(snap(p), roll, kind_roll, scale, seed_v)
	# 꽃과 흩어진 블록(막지 않는다)
	var fstep := 7.0
	var fn := int(HALF_SIZE * 2.0 / fstep)
	for iz in fn:
		for ix in fn:
			var p := Vector2(-HALF_SIZE + (ix + 0.5) * fstep, -HALF_SIZE + (iz + 0.5) * fstep)
			p += Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4)) * fstep
			var roll := rng.randf()
			var seed_v := rng.randi()
			p = snap(p)
			if _keep_clear(p, 0.5) or in_lake(p, 2.0) or blocked(p, 1.6):
				continue
			var meadow := p.distance_to(MEADOW) < MEADOW_RADIUS
			var flower_p := 0.55 if meadow else (0.08 if not FOREST.has_point(p) and not HILLS.has_point(p) else 0.03)
			if roll < flower_p and is_flat(p, 0.9):
				_decor.append([Deco.FLOWER, p, 1.0, seed_v])
			elif roll > 0.965 or (YARD.has_point(p) and roll > 0.75):
				if path_distance(p) > PATH_HALF + 3.0 and not in_village(p, 20.0):
					_decor.append([Deco.LOOSE, p, 1.0, seed_v])
					_add_blocker(p, 1.4)


## 한 자리에 나무·바위·탑 가운데 하나를 놓는다(구역에 따라).
func _try_place(p: Vector2, roll: float, kind_roll: float, scale: float, seed_v: int) -> void:
	if in_lake(p, 6.0) or YARD.grow(4.0).has_point(p):
		return
	var kind := -1
	var radius := 1.4
	if TOWERS.has_point(p):
		if roll < 0.2:
			kind = Deco.TOWER
			radius = 2.0
	elif HILLS.has_point(p):
		if roll < 0.16:
			kind = Deco.ROCK
			radius = 2.6
		elif roll < 0.22:
			kind = Deco.TREE_PINE
	elif FOREST.has_point(p):
		if roll < 0.62:
			kind = Deco.TREE_PINE if kind_roll < 0.45 else (Deco.TREE_ROUND if kind_roll < 0.85 else Deco.TREE_FRUIT)
		elif roll < 0.66:
			kind = Deco.ROCK
			radius = 2.6
	elif p.distance_to(MEADOW) < MEADOW_RADIUS:
		if roll < 0.06:
			kind = Deco.TREE_FRUIT if kind_roll < 0.5 else Deco.TREE_ROUND
	else:
		if roll < 0.1:
			kind = Deco.TREE_ROUND if kind_roll < 0.5 else (Deco.TREE_PINE if kind_roll < 0.8 else Deco.TREE_FRUIT)
		elif roll < 0.13:
			kind = Deco.ROCK
			radius = 2.6
	if kind < 0:
		return
	radius *= scale
	if _keep_clear(p, radius) or blocked(p, radius + 1.5):
		return
	if not is_flat(p, minf(radius + 0.8, 3.2)):
		return
	_decor.append([kind, p, scale, seed_v])
	_add_blocker(p, radius * (0.6 if kind != Deco.ROCK and kind != Deco.TOWER else 1.0))


func _add_blocker(p: Vector2, r: float) -> void:
	var idx := _blockers.size()
	_blockers.append(Vector3(p.x, p.y, r))
	var key := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	if not _by_cell.has(key):
		_by_cell[key] = []
	(_by_cell[key] as Array).append(idx)


## 장식 목록: [종류(Deco), 자리, 크기 배율, 씨앗]
func decor() -> Array:
	return _decor


## 나무 밑동·바위·탑(반지름 margin만큼 넓혀서)에 막힌 자리인지
func blocked(p: Vector2, margin: float = 0.0) -> bool:
	var key := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for idx: int in _by_cell.get(key + Vector2i(dx, dz), []):
				var b := _blockers[idx]
				if Vector2(b.x, b.y).distance_to(p) < b.z + margin:
					return true
	return false


## rect 안의 막힌 자리(내비게이션 장애물): (x, y, z, 반지름)
func obstacles_in(rect: Rect2) -> PackedVector4Array:
	var out := PackedVector4Array()
	var c0 := Vector2i(floori(rect.position.x / CELL), floori(rect.position.y / CELL))
	var c1 := Vector2i(floori(rect.end.x / CELL), floori(rect.end.y / CELL))
	for z in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			for idx: int in _by_cell.get(Vector2i(x, z), []):
				var b := _blockers[idx]
				if rect.has_point(Vector2(b.x, b.y)):
					out.append(Vector4(b.x, height(b.x, b.y), b.y, b.z))
	return out


## 걸어 다닐 수 있는 열린 땅인지(나무·바위·탑에 막히지 않고 가장자리 안, 블록성 밖)
func is_open_ground(p: Vector2, margin: float = 1.0) -> bool:
	if maxf(absf(p.x), absf(p.y)) > RIM - margin or in_castle(p, margin):
		return false
	return not blocked(p, margin)


# --- 야외 무리 ---

func encounter_specs() -> Array:
	var out: Array = []
	for spec: Array in ENCOUNTERS:
		var p := nudge_open(Vector2(float(spec[0]), float(spec[1])))
		out.append([p.x, p.y, (spec[2] as Array).duplicate(true), (spec[3] as Dictionary).duplicate()])
	out.append_array(generated_encounters(out))
	return out


## 막힌 자리면 가장 가까운 열린 땅으로 옮긴다.
func nudge_open(p: Vector2, margin: float = 4.0) -> Vector2:
	if is_open_ground(p, margin):
		return p
	for ring in range(1, 12):
		var r := float(ring) * 3.0
		for k in 16:
			var a := TAU * float(k) / 16.0
			var q := p + Vector2(cos(a), sin(a)) * r
			if is_open_ground(q, margin):
				return q
	return p


## 마을에서 멀수록 커지는 위험도(0..1)
static func danger_at(p: Vector2) -> float:
	return clampf((p.distance_to(VILLAGE) - 120.0) / 560.0, 0.0, 1.0)


func generated_encounters(avoid: Array = []) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 777
	var out: Array = []
	var taken: Array[Vector2] = []
	for spec: Array in avoid:
		taken.append(Vector2(float(spec[0]), float(spec[1])))
	var n := int(floor(HALF_SIZE * 2.0 / GENERATED_SPACING))
	for iz in n:
		for ix in n:
			var p := Vector2(-HALF_SIZE + (ix + 0.5) * GENERATED_SPACING, -HALF_SIZE + (iz + 0.5) * GENERATED_SPACING)
			p += Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3)) * GENERATED_SPACING
			var roll := rng.randf()
			if not spawn_ok(p):
				continue
			var near := false
			for q in taken:
				if q.distance_squared_to(p) < 32.0 * 32.0:
					near = true
					break
			if near:
				continue
			var table: Array = ZONE_TABLES[zone_at(p)]
			var danger := danger_at(p)
			var total := 0.0
			for row: Array in table:
				if danger >= float(row[3]):
					total += float(row[2])
			var pick := roll * total
			for row: Array in table:
				if danger < float(row[3]):
					continue
				pick -= float(row[2])
				if pick <= 0.0:
					out.append([p.x, p.y, (row[0] as Array).duplicate(true), (row[1] as Dictionary).duplicate()])
					taken.append(p)
					break
	return out


## 무리를 둘 수 있는 자리: 막히지 않은 땅, 마을·성터·거점 둘레가 아닌 곳
func spawn_ok(p: Vector2) -> bool:
	if not is_open_ground(p, 5.0):
		return false
	if in_village(p, 50.0) or in_castle_site(p, 6.0) or p.distance_to(CASTLE_FRONT) < 20.0:
		return false
	for id: StringName in BEACONS:
		if p.distance_to(BEACONS[id]) < 30.0:
			return false
	return true


func zone_at(p: Vector2) -> StringName:
	if in_castle_site(p, 46.0):
		return &"castle"
	if YARD.grow(12.0).has_point(p):
		return &"yard"
	if TOWERS.grow(10.0).has_point(p):
		return &"towers"
	if HILLS.grow(10.0).has_point(p):
		return &"hills"
	if in_lake(p, 16.0):
		return &"lake"
	if FOREST.grow(10.0).has_point(p):
		return &"forest"
	if p.distance_to(MEADOW) < MEADOW_RADIUS:
		return &"meadow"
	return &"fields"
