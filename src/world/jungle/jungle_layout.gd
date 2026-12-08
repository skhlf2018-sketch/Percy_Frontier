class_name JungleLayout
extends RefCounted
## 3지역 「써디 정글」의 배치와 지형 규칙. 2지역 스핑크스를 쓰러뜨린 캐릭터만 스핑크스의 방 포탈로 들어온다.
## 좌표는 지도 중심이 원점, -Z가 북쪽, 단위는 m. 한 변 896m(세디아와 같은 크기). 물은 높이 WATER_LEVEL(0m) 아래에 고인다.
## - 남서 「밀림 관문」: 도착 지점과 거점(휴식·부활·저장), 대피라미드 스핑크스의 방으로 돌아가는 포탈
## - 서쪽 「투숭이 바위」: 이끼 낀 바위 언덕(정글투숭이 짝들의 터)
## - 북서 「천둥 폭포」: 높이 13m의 바위 대지 끝에서 쏟아지는 폭포와 그 아래 웅덩이(대지는 서쪽 비탈로 오른다)
## - 폭포 웅덩이에서 남동쪽 늪까지 굽이쳐 흐르는 「에메랄드 강」(가운데 여울로 건넌다)
## - 가운데 「거목의 뿌리」: 하늘을 덮는 거목과 그 밑을 지나는 아치 모양 뿌리
## - 남쪽 「고사리 골짜기」, 남동 「안개 늪」, 북동 「덩굴 신전」(계단식 옛 신전)
## - 북쪽 깊은 곳 보스 전장 「짐승왕의 광장」(직전 거점은 광장 남쪽)
## 여러 스레드에서 지형을 함께 계산하므로 만든 뒤에는 읽기만 한다.

const HALF_SIZE := 448.0
const SEED := 6151
const WATER_LEVEL := 0.0

## 주요 장소(x, z)
const GATE := Vector2(-300, 322)                      # 밀림 관문(도착 지점·첫 거점·돌아가는 포탈)
const GATE_HEIGHT := 2.6
const MONKEY_ROCKS := Vector2(-318, 46)                # 투숭이 바위
const MONKEY_RADIUS := 62.0
const PLATEAU := Vector2(-252, -176)                   # 폭포가 떨어지는 바위 대지
const PLATEAU_RADIUS := 92.0
const PLATEAU_HEIGHT := 13.0
## 대지에 오르는 완만한 비탈(대지 가운데에서 이 방향, 서남서)
const RAMP_DIR := Vector2(-0.82, 0.57)
## 폭포가 떨어지는 쪽(대지 가운데에서 동남동)
const FALLS_DIR := Vector2(0.97, 0.24)
const SPRING_RADIUS := 13.0
const POOL_RADIUS := 21.0
const GREAT_TREE := Vector2(-58, 128)                  # 거목의 뿌리
const GREAT_TREE_RADIUS := 30.0
const FERN_VALLEY := Vector2(44, 334)                  # 고사리 골짜기
const FERN_RADIUS := 85.0
const SWAMP := Vector2(262, 244)                       # 안개 늪
const SWAMP_RADIUS := 118.0
const RUINS := Vector2(252, -168)                      # 덩굴 신전
const RUINS_RADIUS := 34.0
const RUINS_HEIGHT := 3.4
const PLAZA := Vector2(36, -330)                       # 짐승왕의 광장(보스 전장)
const PLAZA_RADIUS := 26.0
const PLAZA_FLOOR := 3.0
const PLAZA_REST := PLAZA + Vector2(0, 52)             # 보스전 직전 거점(광장 바로 남쪽)
## 강을 걸어서 건너는 여울(물이 얕다)
const FORD := Vector2(14, -40)
const RIVER_HALF_WIDTH := 8.0
const RIVER_DEPTH := 1.3

## 에메랄드 강: 폭포 웅덩이에서 남동쪽 늪까지
const RIVER: Array[Vector2] = [
	Vector2(-128, -138), Vector2(-86, -122), Vector2(-40, -86), Vector2(-8, -56), Vector2(14, -40), Vector2(44, -6),
	Vector2(78, 52), Vector2(112, 112), Vector2(160, 168), Vector2(214, 214), Vector2(250, 240),
]

## 보급 비콘(공명 이동 거점): id → (x, z)
const BEACONS := {
	&"great_roots": GREAT_TREE + Vector2(36, 30),
	&"river_ford": FORD + Vector2(-26, 22),
	&"temple_steps": RUINS + Vector2(-50, 34),
	&"swamp_edge": SWAMP + Vector2(-122, -40),
	&"falls_pool": Vector2(-122, -98),
}
const BEACON_NAMES := {
	&"great_roots": "거목의 뿌리", &"river_ford": "강 여울", &"temple_steps": "신전 앞", &"swamp_edge": "늪가",
	&"falls_pool": "폭포 웅덩이",
}

## 지역 안의 장소 이름(발견 알림·지도)
const AREAS := {
	&"jungle_gate": "밀림 관문",
	&"deep_jungle": "깊은 밀림",
	&"monkey_rocks": "투숭이 바위",
	&"thunder_falls": "천둥 폭포",
	&"emerald_river": "에메랄드 강",
	&"great_roots": "거목의 뿌리",
	&"fern_valley": "고사리 골짜기",
	&"mist_swamp": "안개 늪",
	&"vine_temple": "덩굴 신전",
	&"beast_plaza": "짐승왕의 광장",
}
const AREA_LABELS := {
	&"jungle_gate": GATE, &"deep_jungle": Vector2(150, -40), &"monkey_rocks": MONKEY_ROCKS,
	&"thunder_falls": PLATEAU + FALLS_DIR * 70.0, &"emerald_river": Vector2(100, 84), &"great_roots": GREAT_TREE,
	&"fern_valley": FERN_VALLEY, &"mist_swamp": SWAMP, &"vine_temple": RUINS, &"beast_plaza": PLAZA,
}

## 관문에서 짐승왕의 광장까지 이어지는 밀림 오솔길
const PATH: Array[Vector2] = [
	GATE, Vector2(-262, 284), Vector2(-212, 238), Vector2(-160, 196), Vector2(-108, 168), Vector2(-62, 172),
	Vector2(-18, 140), Vector2(-4, 84), Vector2(-2, 20), Vector2(8, -22), FORD, Vector2(24, -74), Vector2(30, -140),
	Vector2(40, -208), Vector2(36, -250), PLAZA_REST, PLAZA + Vector2(0, 24),
]
## 갈라지는 샛길: 여울 → 신전, 거목 → 고사리 골짜기 → 늪가, 관문 길 → 투숭이 바위 → 대지 비탈 → 샘, 여울 → 폭포 웅덩이
const SIDE_PATHS: Array = [
	[FORD, Vector2(70, -82), Vector2(140, -128), Vector2(196, -140), RUINS + Vector2(-50, 34)],
	[Vector2(-18, 140), Vector2(10, 220), Vector2(40, 290), Vector2(96, 280), Vector2(140, 214), SWAMP + Vector2(-122, -40)],
	[Vector2(-212, 238), Vector2(-268, 150), Vector2(-300, 90), Vector2(-342, 0), Vector2(-366, -92), Vector2(-334, -132),
		Vector2(-280, -160), Vector2(-226, -164)],
	[Vector2(-8, -56), Vector2(-60, -84), Vector2(-122, -98)],
]
const PATH_HALF_WIDTH := 2.2

## 야외 무리: [x, z, 구성, 설정](m 좌표). 정글투숭이는 언제나 둘씩 짝을 지어 다닌다(짝수, spread가 작다).
## 넓은 땅의 나머지 무리는 generated_encounters()가 구역별 표에서 고른다.
const MONKEY_PAIR := [[&"jungle_monkey", 2]]
const MONKEY_TWO_PAIRS := [[&"jungle_monkey", 4]]
const PAIR_SPREAD := 1.1
const ENCOUNTERS := [
	# 관문 둘레(Lv 37~38): 정글투숭이 한 쌍, 낮의 독개구리
	[-252, 262, MONKEY_PAIR, {"spread": PAIR_SPREAD}],
	[-236, 318, [[&"dart_frog", 2]], {"spread": 2.5, "cond": "day"}],
	[-318, 240, [[&"vine_snake", 1]], {}],
	# 투숭이 바위(Lv 38~40): 짝들의 터
	[-318, 46, MONKEY_TWO_PAIRS, {"spread": 1.6}],
	[-286, 86, MONKEY_PAIR, {"spread": PAIR_SPREAD}],
	[-350, 6, MONKEY_PAIR, {"spread": PAIR_SPREAD}],
	[-300, 0, [[&"great_beak", 2]], {"spread": 6.0, "cond": "day"}],
	# 천둥 폭포(Lv 37~47): 웅덩이의 희귀 거북, 물가의 개구리·새
	[-136, -112, [[&"moss_tortoise", 1]], {}],
	[-160, -126, [[&"dart_frog", 2]], {"spread": 2.5, "cond": "day"}],
	[-232, -190, [[&"great_beak", 2]], {"spread": 6.0, "cond": "day"}],
	[-270, -150, MONKEY_PAIR, {"spread": PAIR_SPREAD}],
	# 거목의 뿌리(Lv 40~43): 뿌리 사이의 뱀과 철갑충
	[-90, 150, [[&"vine_snake", 1]], {}],
	[-30, 104, [[&"rhino_beetle", 1]], {}],
	[-58, 86, MONKEY_PAIR, {"spread": PAIR_SPREAD}],
	# 강가(Lv 40~43)
	[-40, -110, [[&"dart_frog", 2]], {"spread": 2.5, "cond": "day"}],
	[60, 30, [[&"great_beak", 2]], {"spread": 6.0, "cond": "day"}],
	[100, 92, [[&"gulp_trap", 1]], {}],
	# 덩굴 신전(Lv 43~48)
	[252, -168, [[&"rhino_beetle", 1]], {}],
	[228, -140, [[&"vine_snake", 1]], {}],
	[278, -196, [[&"shadow_jaguar", 1]], {"cond": "night"}],
	[226, -196, MONKEY_PAIR, {"spread": PAIR_SPREAD}],
	# 안개 늪(Lv 41~45): 파리지옥이 숨은 늪
	[236, 222, [[&"gulp_trap", 1]], {}],
	[290, 262, [[&"gulp_trap", 1]], {}],
	[262, 300, [[&"dart_frog", 2]], {"spread": 2.5, "cond": "day"}],
	[200, 280, [[&"vine_snake", 1]], {}],
	# 광장으로 가는 길(Lv 43~48)
	[60, -200, [[&"rhino_beetle", 1]], {}],
	[12, -236, [[&"shadow_jaguar", 1]], {"cond": "night"}],
	[70, -262, MONKEY_PAIR, {"spread": PAIR_SPREAD}],
]

## 구역별 무리 표: 구역 → [[구성, 설정, 무게, 최소 위험도], ...] (위험도는 관문에서 멀수록 크다)
const ZONE_TABLES := {
	&"gate": [
		[MONKEY_PAIR, {"spread": PAIR_SPREAD}, 2.0, 0.0],
		[[[&"dart_frog", 2]], {"spread": 2.5, "cond": "day"}, 1.5, 0.0],
		[[[&"vine_snake", 1]], {}, 1.0, 0.0],
	],
	&"jungle": [
		[MONKEY_PAIR, {"spread": PAIR_SPREAD}, 1.8, 0.0],
		[[[&"vine_snake", 1]], {}, 2.0, 0.0],
		[[[&"great_beak", 2]], {"spread": 6.0, "cond": "day"}, 1.2, 0.0],
		[[[&"rhino_beetle", 1]], {}, 1.0, 0.25],
		[[[&"shadow_jaguar", 1]], {"cond": "night"}, 0.8, 0.35],
	],
	&"rocks": [
		[MONKEY_PAIR, {"spread": PAIR_SPREAD}, 3.0, 0.0],
		[MONKEY_TWO_PAIRS, {"spread": 1.6}, 1.0, 0.0],
		[[[&"great_beak", 2]], {"spread": 6.0, "cond": "day"}, 1.0, 0.0],
	],
	&"river": [
		[[[&"dart_frog", 2]], {"spread": 2.5, "cond": "day"}, 2.5, 0.0],
		[[[&"great_beak", 2]], {"spread": 6.0, "cond": "day"}, 1.5, 0.0],
		[[[&"vine_snake", 1]], {}, 1.5, 0.0],
		[[[&"gulp_trap", 1]], {}, 0.8, 0.0],
	],
	&"plateau": [
		[MONKEY_PAIR, {"spread": PAIR_SPREAD}, 2.0, 0.0],
		[[[&"great_beak", 2]], {"spread": 6.0, "cond": "day"}, 1.5, 0.0],
		[[[&"rhino_beetle", 1]], {}, 1.0, 0.0],
	],
	&"swamp": [
		[[[&"gulp_trap", 1]], {}, 2.5, 0.0],
		[[[&"dart_frog", 2]], {"spread": 2.5, "cond": "day"}, 2.0, 0.0],
		[[[&"vine_snake", 1]], {}, 1.5, 0.0],
	],
	&"fern": [
		[[[&"vine_snake", 1]], {}, 2.0, 0.0],
		[MONKEY_PAIR, {"spread": PAIR_SPREAD}, 2.0, 0.0],
		[[[&"dart_frog", 2]], {"spread": 2.5, "cond": "day"}, 1.0, 0.0],
	],
	&"ruins": [
		[[[&"rhino_beetle", 1]], {}, 2.0, 0.0],
		[[[&"vine_snake", 1]], {}, 1.5, 0.0],
		[MONKEY_PAIR, {"spread": PAIR_SPREAD}, 1.0, 0.0],
		[[[&"shadow_jaguar", 1]], {"cond": "night"}, 1.0, 0.0],
		# 사장님 결정: 정글 고블린은 덩굴 신전 둘레에도 조금 나온다(보스 3페이즈 말고는 여기뿐).
		[[[&"jungle_goblin", 2]], {"spread": 3.0}, 0.8, 0.0],
	],
	&"north": [
		[[[&"rhino_beetle", 1]], {}, 2.0, 0.0],
		[MONKEY_PAIR, {"spread": PAIR_SPREAD}, 2.0, 0.0],
		[[[&"shadow_jaguar", 1]], {"cond": "night"}, 1.2, 0.0],
		[[[&"vine_snake", 1]], {}, 1.0, 0.0],
	],
}
const GENERATED_SPACING := 44.0

var _n_hill: FastNoiseLite
var _n_detail: FastNoiseLite
var _n_col: FastNoiseLite
var _n_swamp: FastNoiseLite
var _paths: PolylineIndex
var _river: PolylineIndex
var _path_lines: Array = []
var _river_line: Array[Vector2] = []


func _init() -> void:
	_n_hill = FastNoiseLite.new()
	_n_hill.seed = SEED
	_n_hill.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n_hill.frequency = 0.006
	_n_hill.fractal_octaves = 3
	_n_detail = FastNoiseLite.new()
	_n_detail.seed = SEED + 7
	_n_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n_detail.frequency = 0.04
	_n_detail.fractal_octaves = 3
	_n_col = FastNoiseLite.new()
	_n_col.seed = SEED + 19
	_n_col.frequency = 0.018
	_n_swamp = FastNoiseLite.new()
	_n_swamp.seed = SEED + 31
	_n_swamp.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n_swamp.frequency = 0.045
	_n_swamp.fractal_octaves = 2
	_path_lines.append(FieldLayout.smooth_line(PATH))
	for line: Array in SIDE_PATHS:
		var pts: Array[Vector2] = []
		pts.assign(line)
		_path_lines.append(FieldLayout.smooth_line(pts))
	_paths = PolylineIndex.new(_path_lines, HALF_SIZE, 10.0)
	_river_line = FieldLayout.smooth_line(RIVER, 8.0)
	_river = PolylineIndex.new([_river_line], HALF_SIZE, 30.0)


## 폭포 웅덩이(폭포 바로 아래: 웅덩이 가장자리가 절벽 밑동에 닿는다)
static func falls_pool() -> Vector2:
	return falls_lip() + FALLS_DIR.normalized() * (POOL_RADIUS + 3.0)


## 폭포가 떨어지는 대지 끝
static func falls_lip() -> Vector2:
	return PLATEAU + FALLS_DIR.normalized() * PLATEAU_RADIUS


## 대지 위의 샘(폭포로 흘러 나간다)
static func spring() -> Vector2:
	return PLATEAU + FALLS_DIR.normalized() * (PLATEAU_RADIUS - SPRING_RADIUS - 12.0)


## 장소 id의 자리. 모르면 Vector2.INF
static func place(id: StringName) -> Vector2:
	match id:
		&"gate", &"jungle_gate": return GATE
		&"monkey_rocks", &"rocks": return MONKEY_ROCKS
		&"thunder_falls", &"falls": return falls_pool()
		&"plateau": return PLATEAU
		&"great_roots": return GREAT_TREE
		&"fern_valley": return FERN_VALLEY
		&"mist_swamp", &"swamp": return SWAMP
		&"vine_temple", &"ruins": return RUINS
		&"beast_plaza", &"plaza": return PLAZA
		&"ford": return FORD
	return Vector2.INF


## 다져진 오솔길 전부의 곡선
func path_lines() -> Array:
	return _path_lines


## 강의 곡선
func river_line() -> Array[Vector2]:
	return _river_line


func height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	return _height_ctx(p, _paths.distance(p), _river.distance(p))


## 대지(폭포 바위)의 덮임 정도(0..1). 서남서 비탈은 완만하고 나머지는 절벽이다.
static func plateau_mask(p: Vector2, wobble: float = 0.0) -> float:
	var off := p - PLATEAU
	var d := off.length()
	if d > PLATEAU_RADIUS + 80.0:
		return 0.0
	var dir := off / maxf(d, 0.001)
	var ramp := smoothstep(0.55, 0.92, dir.dot(RAMP_DIR.normalized()))
	var edge := lerpf(3.0, 78.0, ramp)
	var r := PLATEAU_RADIUS + wobble
	return smoothstep(r + edge, r, d)


func _height_ctx(p: Vector2, road_d: float, river_d: float) -> float:
	var x := p.x
	var z := p.y
	# 밀림 바닥: 완만한 언덕과 잔 기복(물에 잠기지 않는 높이)
	var hill := _n_hill.get_noise_2d(x, z)
	var h := 2.6 + hill * 5.0 + _n_detail.get_noise_2d(x, z) * 0.7
	h = maxf(h, 0.9 + _n_detail.get_noise_2d(x * 1.7, z * 1.7) * 0.3)
	# 투숭이 바위: 이끼 낀 바위 언덕
	var dm := p.distance_to(MONKEY_ROCKS)
	if dm < MONKEY_RADIUS * 1.6:
		var bumps := maxf(_n_detail.get_noise_2d(x * 1.4 + 40.0, z * 1.4), 0.0)
		h += smoothstep(MONKEY_RADIUS * 1.6, MONKEY_RADIUS * 0.3, dm) * (5.0 + bumps * 9.0)
	# 고사리 골짜기: 둘레보다 낮은 골
	var df := p.distance_to(FERN_VALLEY)
	if df < FERN_RADIUS * 1.4:
		h = maxf(h - smoothstep(FERN_RADIUS * 1.4, FERN_RADIUS * 0.4, df) * 2.6, 0.8)
	# 오솔길은 잔 기복을 줄인다
	if road_d < PATH_HALF_WIDTH + 5.0:
		var road := smoothstep(PATH_HALF_WIDTH + 5.0, PATH_HALF_WIDTH, road_d)
		h = lerpf(h, 2.0 + hill * 3.5, road * 0.45)
	# 폭포 웅덩이
	var pool := falls_pool()
	var dp := p.distance_to(pool)
	if dp < POOL_RADIUS * 1.9:
		var k := dp / POOL_RADIUS
		var bed := WATER_LEVEL - 2.2 * (1.0 - clampf(k * k, 0.0, 1.0)) - 0.2
		h = lerpf(h, minf(h, bed + maxf(k - 1.0, 0.0) * 3.0), smoothstep(1.9, 0.95, k))
	# 바위 대지(폭포): 꼭대기는 평평하고 서남서 비탈 말고는 절벽이다.
	var wob := _n_detail.get_noise_2d(x * 0.6, z * 0.6) * 6.0 * smoothstep(8.0, 30.0, p.distance_to(falls_lip()))
	var pm := plateau_mask(p, wob)
	if pm > 0.0:
		var top := PLATEAU_HEIGHT + _n_detail.get_noise_2d(x, z) * 0.6 + hill * 1.2
		h = lerpf(h, maxf(h, top), pm)
		# 샘과 샘에서 폭포로 흐르는 얕은 물길
		var sp := spring()
		var ds := p.distance_to(sp)
		if ds < SPRING_RADIUS * 1.8:
			h = lerpf(h, PLATEAU_HEIGHT - 1.4, smoothstep(SPRING_RADIUS * 1.8, SPRING_RADIUS * 0.7, ds) * pm)
		var lip := falls_lip()
		var dc := p.distance_to(Geometry2D.get_closest_point_to_segment(p, sp, lip))
		if dc < 7.0:
			h = lerpf(h, minf(h, PLATEAU_HEIGHT - 1.0), smoothstep(7.0, 2.5, dc) * pm)
	# 에메랄드 강: 둑이 완만한 강바닥. 여울은 얕다.
	if river_d < RIVER_HALF_WIDTH + 12.0:
		var depth := RIVER_DEPTH * lerpf(0.35, 1.0, smoothstep(10.0, 34.0, p.distance_to(FORD)))
		var bed := WATER_LEVEL - depth + _n_detail.get_noise_2d(x * 2.0, z * 2.0) * 0.2
		var t := smoothstep(RIVER_HALF_WIDTH + 12.0, RIVER_HALF_WIDTH * 0.45, river_d)
		h = lerpf(h, minf(h, bed + maxf(river_d - RIVER_HALF_WIDTH * 0.6, 0.0) * 0.18), t)
	# 안개 늪: 물웅덩이와 진흙 둔덕이 뒤섞인 낮은 땅
	var dsw := p.distance_to(SWAMP)
	if dsw < SWAMP_RADIUS * 1.35:
		var mask := smoothstep(SWAMP_RADIUS * 1.35, SWAMP_RADIUS * 0.75, dsw)
		var bog := 0.1 + _n_swamp.get_noise_2d(x, z) * 0.75 + _n_detail.get_noise_2d(x, z) * 0.15
		h = lerpf(h, bog, mask)
	# 평평한 자리: 관문, 신전 둔덕, 광장, 보스전 직전 거점, 거목 둔덕, 비콘
	if p.distance_to(GATE) < 34.0:
		h = lerpf(h, GATE_HEIGHT, _plateau(p, GATE, 18.0, 14.0))
	if p.distance_to(RUINS) < RUINS_RADIUS + 22.0:
		h = lerpf(h, RUINS_HEIGHT, _plateau(p, RUINS, RUINS_RADIUS, 18.0))
	var dz := p.distance_to(PLAZA)
	if dz < PLAZA_RADIUS + 30.0:
		h = lerpf(h, PLAZA_FLOOR, _plateau(p, PLAZA, PLAZA_RADIUS + 4.0, 14.0))
	if p.distance_to(PLAZA_REST) < 18.0:
		h = lerpf(h, 2.8, _plateau(p, PLAZA_REST, 7.0, 8.0))
	var dg := p.distance_to(GREAT_TREE)
	if dg < GREAT_TREE_RADIUS * 2.2:
		h = lerpf(h, 3.6 + _n_detail.get_noise_2d(x, z) * 0.3, _plateau(p, GREAT_TREE, GREAT_TREE_RADIUS, 26.0))
	for id: StringName in BEACONS:
		var b: Vector2 = BEACONS[id]
		if absf(x - b.x) < 14.0 and absf(z - b.y) < 14.0:
			h = lerpf(h, maxf(h, 1.6), _plateau(p, b, 5.0, 7.0))
	# 가장자리: 가파른 숲 언덕이 막는다
	var e := maxf(absf(x), absf(z))
	if e > HALF_SIZE - 34.0:
		h += pow(e - (HALF_SIZE - 34.0), 2.0) * 0.045
	return h


## 지형 격자 한 점의 [높이, 색, 지표 비율]
func sample(x: float, z: float) -> Array:
	var p := Vector2(x, z)
	var road_d := _paths.distance(p)
	var river_d := _river.distance(p)
	var h := _height_ctx(p, road_d, river_d)
	return [h, _color_ctx(p, h, road_d, river_d), _weights_ctx(p, h, road_d, river_d)]


## 밀림 바닥의 바탕색(이끼와 풀빛). 늪은 탁한 올리브빛, 대지 위는 이끼가 짙다.
func _color_ctx(p: Vector2, h: float, _road_d: float, river_d: float) -> Color:
	var v := _n_col.get_noise_2d(p.x, p.y) * 0.5 + 0.5
	var c := Color(0.15, 0.26, 0.08).lerp(Color(0.21, 0.33, 0.11), v)
	c = c.lerp(Color(0.3, 0.34, 0.15), _falloff(p, SWAMP, SWAMP_RADIUS * 1.2) * 0.6)
	c = c.lerp(Color(0.17, 0.32, 0.13), plateau_mask(p) * 0.5)
	c = c.lerp(Color(0.32, 0.42, 0.16), _falloff(p, FERN_VALLEY, FERN_RADIUS) * 0.35)
	c = c.lerp(Color(0.3, 0.36, 0.2), _falloff(p, RUINS, RUINS_RADIUS * 2.0) * 0.3)
	if river_d < RIVER_HALF_WIDTH + 6.0 or h < WATER_LEVEL + 0.5:
		c = c.lerp(Color(0.25, 0.3, 0.14), 0.4)
	return c


## 지표 종류 비율: r 흙길, g 젖은 진흙, b 낙엽 바닥, a 자갈·모래(강바닥)
func _weights_ctx(p: Vector2, h: float, road_d: float, river_d: float) -> Color:
	var road := 0.0
	if road_d < PATH_HALF_WIDTH + 1.2:
		road = smoothstep(PATH_HALF_WIDTH + 1.2, PATH_HALF_WIDTH - 0.8, road_d)
	road = maxf(road, _plateau(p, GATE, 10.0, 5.0) * 0.7)
	road = maxf(road, _plateau(p, PLAZA, PLAZA_RADIUS + 2.0, 3.0) * 0.8)
	var wet := 0.0
	if river_d < RIVER_HALF_WIDTH + 6.0:
		wet = smoothstep(RIVER_HALF_WIDTH + 6.0, RIVER_HALF_WIDTH, river_d) * 0.7
	wet = maxf(wet, smoothstep(WATER_LEVEL + 0.9, WATER_LEVEL + 0.1, h) * 0.85)
	wet = maxf(wet, _falloff(p, SWAMP, SWAMP_RADIUS) * 0.75)
	var gravel := 0.0
	if river_d < RIVER_HALF_WIDTH:
		gravel = smoothstep(RIVER_HALF_WIDTH, RIVER_HALF_WIDTH * 0.4, river_d) * 0.8
	gravel = maxf(gravel, smoothstep(POOL_RADIUS * 1.1, POOL_RADIUS * 0.6, p.distance_to(falls_pool())) * 0.8)
	var litter := clampf(0.55 + _n_col.get_noise_2d(p.x * 3.0, p.y * 3.0) * 0.5, 0.0, 1.0)
	litter *= 1.0 - maxf(road, wet)
	road *= 1.0 - wet * 0.6
	gravel *= 1.0 - road
	return Color(road, wet, litter, gravel)


func distance_to_path(p: Vector2) -> float:
	return _paths.distance(p)


func distance_to_river(p: Vector2) -> float:
	return _river.distance(p)


## 나무가 설 수 있는 정도(0..1): 길·물·빈터·대지 절벽에는 서지 않는다.
func tree_density(p: Vector2) -> float:
	if maxf(absf(p.x), absf(p.y)) > HALF_SIZE - 6.0:
		return 0.0
	if _paths.distance(p) < PATH_HALF_WIDTH + 2.4 or _river.distance(p) < RIVER_HALF_WIDTH + 2.0:
		return 0.0
	if is_clear_area(p, 0.0):
		return 0.0
	var d := 0.82
	d -= _falloff(p, MONKEY_ROCKS, MONKEY_RADIUS) * 0.45
	d -= _falloff(p, SWAMP, SWAMP_RADIUS) * 0.5
	d -= plateau_mask(p) * 0.3
	return clampf(d, 0.0, 1.0)


## 빈터(관문·광장·신전·거목·웅덩이·샘·비콘 둘레). margin만큼 더 넓게 본다.
func is_clear_area(p: Vector2, margin: float) -> bool:
	if p.distance_to(GATE) < 30.0 + margin or p.distance_to(PLAZA) < PLAZA_RADIUS + 10.0 + margin:
		return true
	if p.distance_to(PLAZA_REST) < 12.0 + margin or p.distance_to(RUINS) < RUINS_RADIUS + 6.0 + margin:
		return true
	if p.distance_to(GREAT_TREE) < GREAT_TREE_RADIUS + margin:
		return true
	if p.distance_to(falls_pool()) < POOL_RADIUS + 6.0 + margin or p.distance_to(spring()) < SPRING_RADIUS + 5.0 + margin:
		return true
	if Geometry2D.get_closest_point_to_segment(p, spring(), falls_lip()).distance_to(p) < 6.0 + margin:
		return true
	for id: StringName in BEACONS:
		if p.distance_to(BEACONS[id]) < 10.0 + margin:
			return true
	return false


# --- 장소 ---

func area_at(p: Vector2) -> StringName:
	if p.distance_to(PLAZA) < PLAZA_RADIUS + 18.0:
		return &"beast_plaza"
	if p.distance_to(GATE) < 36.0:
		return &"jungle_gate"
	if p.distance_to(RUINS) < RUINS_RADIUS + 26.0:
		return &"vine_temple"
	if p.distance_to(GREAT_TREE) < GREAT_TREE_RADIUS + 26.0:
		return &"great_roots"
	if plateau_mask(p) > 0.4 or p.distance_to(falls_pool()) < POOL_RADIUS + 22.0:
		return &"thunder_falls"
	if p.distance_to(MONKEY_ROCKS) < MONKEY_RADIUS + 10.0:
		return &"monkey_rocks"
	if p.distance_to(SWAMP) < SWAMP_RADIUS:
		return &"mist_swamp"
	if p.distance_to(FERN_VALLEY) < FERN_RADIUS:
		return &"fern_valley"
	if _river.distance(p) < RIVER_HALF_WIDTH + 8.0:
		return &"emerald_river"
	return &"deep_jungle"


# --- 야외 무리 ---

func encounter_specs() -> Array:
	var out: Array = []
	for spec: Array in ENCOUNTERS:
		out.append([float(spec[0]), float(spec[1]), (spec[2] as Array).duplicate(true), (spec[3] as Dictionary).duplicate()])
	out.append_array(generated_encounters(out))
	return out


## 관문에서 멀수록 커지는 위험도(0..1)
static func danger_at(p: Vector2) -> float:
	return clampf((p.distance_to(GATE) - 120.0) / 560.0, 0.0, 1.0)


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
			p += Vector2(rng.randf_range(-0.32, 0.32), rng.randf_range(-0.32, 0.32)) * GENERATED_SPACING
			var roll := rng.randf()
			if not _spawn_ok(p):
				continue
			var blocked := false
			for q in taken:
				if q.distance_squared_to(p) < 32.0 * 32.0:
					blocked = true
					break
			if blocked:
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


func _spawn_ok(p: Vector2) -> bool:
	if maxf(absf(p.x), absf(p.y)) > HALF_SIZE - 40.0:
		return false
	if p.distance_to(GATE) < 64.0 or p.distance_to(PLAZA) < PLAZA_RADIUS + 40.0 or p.distance_to(PLAZA_REST) < 30.0:
		return false
	if p.distance_to(falls_pool()) < POOL_RADIUS + 4.0 or p.distance_to(GREAT_TREE) < GREAT_TREE_RADIUS:
		return false
	for id: StringName in BEACONS:
		if p.distance_to(BEACONS[id]) < 34.0:
			return false
	if _paths.distance(p) < PATH_HALF_WIDTH + 4.0 or _river.distance(p) < RIVER_HALF_WIDTH + 2.0:
		return false
	# 대지 절벽 가장자리(위·아래가 갈리는 곳)에는 두지 않는다.
	var pm := plateau_mask(p)
	if pm > 0.05 and pm < 0.95:
		return false
	if height(p.x, p.y) < WATER_LEVEL + 0.35:
		return false
	return true


func zone_at(p: Vector2) -> StringName:
	if p.distance_to(GATE) < 180.0:
		return &"gate"
	if p.distance_to(MONKEY_ROCKS) < MONKEY_RADIUS + 50.0:
		return &"rocks"
	if plateau_mask(p) > 0.5:
		return &"plateau"
	if p.distance_to(SWAMP) < SWAMP_RADIUS + 20.0:
		return &"swamp"
	if p.distance_to(FERN_VALLEY) < FERN_RADIUS + 20.0:
		return &"fern"
	if p.distance_to(RUINS) < 110.0:
		return &"ruins"
	if _river.distance(p) < 26.0:
		return &"river"
	if p.y < -200.0:
		return &"north"
	return &"jungle"


static func _plateau(p: Vector2, center: Vector2, radius: float, blend: float) -> float:
	return smoothstep(radius + blend, radius, p.distance_to(center))


static func _falloff(p: Vector2, center: Vector2, radius: float) -> float:
	return smoothstep(radius, radius * 0.3, p.distance_to(center))
