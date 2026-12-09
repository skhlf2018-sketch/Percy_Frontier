class_name SikLayout
extends RefCounted
## 6지역 「식시티」의 배치와 땅 규칙(사장님이 지은 이름. 과거·옛날 형식의 세상).
## 「거대 렉오」를 쓰러뜨린 캐릭터만 블록성 안뜰 포탈로 들어온다.
## 좌표는 지도 중심이 원점, -Z가 북쪽, 단위는 m. 한 변 896m(파레고와 같은 크기).
## 마른 풀이 덮인 완만한 구릉(빙하기 초원)이고, 잘 보면 여기저기 고인돌과 옛날 건물이 서 있다(사장님 결정).
## - 남서 「움집 마을」: 도착 지점, 거점(휴식·부활·저장), 대장간·금전점, 블록성으로 돌아가는 포탈. 움집·돌담·망루·모닥불
## - 가운데 「고인돌 들판」: 작은 고인돌부터 큰 고인돌까지 여럿 선 들판(부족 전사들). 밤에는 희귀 「큰뿔사슴」이 나온다
## - 서쪽 「옛 침엽수림」: 바늘잎 나무 숲(검치호랑이·동굴곰). 북서 「동굴 벼랑」: 높은 바위 언덕(동굴곰·돌팔매꾼)
## - 동쪽 「매머드 초원」: 탁 트인 풀밭(털북숭이 매머드 떼와 털코뿔소), 북동 「옛 사당」: 선돌을 둥글게 세운 옛 제사터와 통나무 기둥
## - 가운데 위 「부족 야영지」: 통나무 울타리, 움집, 망루(주술사·전사 무리)
## - 북쪽 「고인돌 제단」: 보스 싸움터. 선돌을 빈틈없이 세운 네모 울 안에 거대한 고인돌 제단이 있고, 남쪽 문은 통나무 창살로
##   잠긴다(GochujangArena: 부하 보스 「추장추장 고~추장」 → 진짜 보스 「고추장고추장 초~고추장」).
## 지역 가장자리는 높은 바위산이 둘러싼다. 여러 스레드에서 땅을 함께 계산하므로 만든 뒤에는 읽기만 한다.

const HALF_SIZE := 448.0
const SEED := 6606
const RIM := 404.0

const VILLAGE := Vector2(-250, 300)          # 움집 마을(도착·거점·대장간·금전점·돌아가는 포탈)
const VILLAGE_RADIUS := 42.0
const DOLMEN_FIELD := Vector2(-20, 110)      # 고인돌 들판
const DOLMEN_RADIUS := 120.0
const FOREST := Rect2(-410, -250, 230, 320)  # 옛 침엽수림
const CLIFFS := Rect2(-400, -410, 250, 150)  # 동굴 벼랑
const STEPPE := Rect2(120, -80, 270, 300)    # 매머드 초원
const SHRINE := Vector2(260, -300)           # 옛 사당
const SHRINE_RADIUS := 34.0
const CAMP := Vector2(-60, -170)              # 부족 야영지
const CAMP_RADIUS := 46.0
## 보스 싸움터 「고인돌 제단」: 선돌 울(벽 가운데 줄)의 네모와 그 안쪽 바닥, 남쪽 문, 북쪽의 거대 고인돌
const ARENA := Rect2(-32, -390, 64, 64)
const ARENA_SITE := Rect2(-70, -400, 140, 108)
const ARENA_WALL := 2.4
const ARENA_WALL_H := 6.5
const ARENA_FLOOR := Rect2(-30.8, -388.8, 61.6, 61.6)
const ARENA_GATE := Vector2(0, -326.0)
const ARENA_GATE_W := 6.0
const ARENA_GATE_H := 5.2
const ALTAR := Vector2(0, -376)
const ARENA_FRONT := Vector2(0, -304)

## 흙길(꺾은선)
const PATH_HALF := 2.6
const PATHS := [
	[Vector2(-250, 300), Vector2(-190, 240), Vector2(-110, 190), Vector2(-40, 140), Vector2(-20, 60), Vector2(10, -40),
		Vector2(30, -110), Vector2(20, -200), Vector2(4, -270), Vector2(0, -304), Vector2(0, -324)],
	[Vector2(-20, 60), Vector2(80, 50), Vector2(170, 40)],
	[Vector2(10, -40), Vector2(-110, -60), Vector2(-200, -60)],
	[Vector2(30, -110), Vector2(150, -200), Vector2(232, -282)],
	[Vector2(-110, -60), Vector2(-200, -230), Vector2(-250, -275)],
	# 부족 야영지 남쪽 입구로
	[Vector2(28, -120), Vector2(-60, -118)],
]

## 보급 비콘(공명 이동 거점): id → (x, z). 모두 흙길 위에 있다.
const BEACONS := {
	&"dolmen_field": Vector2(-30, 100),
	&"pine_forest": Vector2(-200, -60),
	&"mammoth_steppe": Vector2(170, 40),
	&"tribe_camp": Vector2(-20, -119),
	&"cave_cliffs": Vector2(-250, -275),
	&"old_shrine": Vector2(232, -282),
	&"altar_front": Vector2(0, -298),
}
const BEACON_NAMES := {
	&"dolmen_field": "고인돌 들판", &"pine_forest": "침엽수림 입구", &"mammoth_steppe": "매머드 초원",
	&"tribe_camp": "부족 야영지 아래", &"cave_cliffs": "동굴 벼랑 아래", &"old_shrine": "옛 사당", &"altar_front": "고인돌 제단 앞",
}

## 지역 안의 장소 이름(발견 알림·지도)
const AREAS := {
	&"hut_village": "움집 마을",
	&"dolmen_field": "고인돌 들판",
	&"pine_forest": "옛 침엽수림",
	&"cave_cliffs": "동굴 벼랑",
	&"mammoth_steppe": "매머드 초원",
	&"old_shrine": "옛 사당",
	&"tribe_camp": "부족 야영지",
	&"dolmen_altar": "고인돌 제단",
	&"sik_fields": "식시티 들판",
}
const AREA_LABELS := {
	&"hut_village": VILLAGE, &"dolmen_field": DOLMEN_FIELD, &"pine_forest": Vector2(-300, -90), &"cave_cliffs": Vector2(-280, -340),
	&"mammoth_steppe": Vector2(255, 70), &"old_shrine": SHRINE, &"tribe_camp": CAMP, &"dolmen_altar": Vector2(0, -358),
	&"sik_fields": Vector2(150, 250),
}

## 고인돌(크기: 0 작은 것 · 1 중간 · 2 큰 것): [자리, 크기, 돌린 각도(도)]. 들판의 이름난 고인돌들이다(나머지는 _make_decor가 흩는다).
const DOLMENS := [
	[Vector2(-20, 125), 2, 20.0], [Vector2(-75, 85), 1, -35.0], [Vector2(40, 160), 1, 70.0], [Vector2(-60, 170), 0, 10.0],
	[Vector2(25, 80), 0, -60.0], [Vector2(-110, 130), 0, 45.0], [Vector2(70, 110), 1, 5.0], [Vector2(-35, 210), 1, -15.0],
	[Vector2(-180, 250), 0, 30.0], [Vector2(-150, 330), 1, -40.0], [Vector2(120, -10), 0, 15.0], [Vector2(-165, -110), 1, 60.0],
	[Vector2(200, -230), 2, -20.0], [Vector2(90, -270), 1, 35.0], [Vector2(-60, -250), 1, -50.0], [Vector2(-120, 30), 0, 80.0],
]

## 야외 무리: [x, z, 구성, 설정](m 좌표). 넓은 들판의 나머지 무리는 generated_encounters()가 구역별 표에서 고른다.
const WARRIORS := [[&"spear_warrior", 2]]
const SLINGERS := [[&"sling_hunter", 2]]
const WARBAND := [[&"spear_warrior", 2], [&"drum_shaman", 1]]
const ENCOUNTERS := [
	# 마을 밖 첫 들판(Lv 100~104): 돌팔매꾼, 돌창 전사
	[-190, 230, SLINGERS, {"spread": 3.5}],
	[-150, 290, WARRIORS, {"spread": 3.0}],
	# 고인돌 들판: 전사 무리와 주술사, 밤에만 희귀 큰뿔사슴
	[-50, 140, WARBAND, {"spread": 3.5}],
	[30, 120, [[&"sling_hunter", 1], [&"spear_warrior", 1]], {"spread": 3.5}],
	[-20, 60, [[&"giant_elk", 1]], {"cond": "night"}],
	# 옛 침엽수림: 검치호랑이와 동굴곰
	[-290, -110, [[&"sabertooth", 2]], {"spread": 4.0}],
	[-330, 10, [[&"cave_bear", 1]], {}],
	[-240, -190, [[&"sabertooth", 1]], {}],
	# 동굴 벼랑: 동굴곰과 돌팔매꾼
	[-300, -330, [[&"cave_bear", 1]], {}],
	[-220, -330, SLINGERS, {"spread": 3.5}],
	# 매머드 초원: 매머드 떼(강화)와 검치호랑이
	[230, 40, [[&"woolly_mammoth", 2]], {"spread": 9.0}],
	[300, -30, [[&"woolly_mammoth", 1]], {}],
	[200, 150, [[&"sabertooth", 2]], {"spread": 4.0}],
	[330, 100, [[&"woolly_rhino", 2]], {"spread": 6.0}],
	[150, -60, [[&"woolly_rhino", 1]], {}],
	# 부족 야영지: 주술사가 이끄는 무리
	[-60, -160, WARBAND, {"spread": 3.5}],
	[-40, -190, [[&"drum_shaman", 1], [&"sling_hunter", 2]], {"spread": 3.5}],
	# 옛 사당
	[255, -265, WARBAND, {"spread": 3.5}],
	# 고인돌 제단 앞(Lv 112~122)
	[-30, -320, [[&"spear_warrior", 2], [&"sling_hunter", 1]], {"spread": 3.5}],
	[40, -315, [[&"cave_bear", 1]], {}],
]

## 구역별 무리 표: 구역 → [[구성, 설정, 무게, 최소 위험도], ...] (위험도는 마을에서 멀수록 크다)
const ZONE_TABLES := {
	&"fields": [
		[WARRIORS, {"spread": 3.0}, 2.0, 0.0],
		[SLINGERS, {"spread": 3.5}, 1.5, 0.0],
		[[[&"sabertooth", 1]], {}, 1.0, 0.1],
		[WARBAND, {"spread": 3.5}, 0.8, 0.2],
		[[[&"cave_bear", 1]], {}, 0.6, 0.3],
		[[[&"woolly_rhino", 1]], {}, 0.6, 0.2],
	],
	&"dolmen": [
		[WARRIORS, {"spread": 3.0}, 2.0, 0.0],
		[SLINGERS, {"spread": 3.5}, 1.5, 0.0],
		[WARBAND, {"spread": 3.5}, 1.0, 0.0],
	],
	&"forest": [
		[[[&"sabertooth", 2]], {"spread": 4.0}, 2.0, 0.0],
		[[[&"cave_bear", 1]], {}, 1.4, 0.0],
		[WARRIORS, {"spread": 3.0}, 0.8, 0.0],
	],
	&"cliffs": [
		[[[&"cave_bear", 1]], {}, 2.0, 0.0],
		[SLINGERS, {"spread": 3.5}, 1.5, 0.0],
		[[[&"sabertooth", 1]], {}, 0.8, 0.0],
	],
	&"steppe": [
		[[[&"woolly_mammoth", 1]], {}, 1.6, 0.0],
		[[[&"woolly_rhino", 2]], {"spread": 6.0}, 1.4, 0.0],
		[[[&"sabertooth", 2]], {"spread": 4.0}, 1.4, 0.0],
		[WARRIORS, {"spread": 3.0}, 1.0, 0.0],
	],
	&"camp": [
		[WARBAND, {"spread": 3.5}, 2.0, 0.0],
		[SLINGERS, {"spread": 3.5}, 1.5, 0.0],
		[[[&"drum_shaman", 1], [&"spear_warrior", 1]], {"spread": 3.0}, 1.0, 0.0],
	],
	&"altar": [
		[WARBAND, {"spread": 3.5}, 2.0, 0.0],
		[[[&"cave_bear", 1]], {}, 1.0, 0.0],
		[[[&"sabertooth", 2]], {"spread": 4.0}, 1.0, 0.0],
	],
}
const GENERATED_SPACING := 46.0

## 땅 색(sRGB): 볕에 마른 누런 풀이 많은 빙하기 초원
const COL_GRASS := Color(0.5, 0.5, 0.26)
const COL_DRY := Color(0.62, 0.55, 0.3)
const COL_FOREST := Color(0.28, 0.34, 0.18)
const COL_CLIFF := Color(0.46, 0.43, 0.36)
const COL_STEPPE := Color(0.64, 0.58, 0.32)
const COL_PATH := Color(0.5, 0.4, 0.28)

## 장식 종류
enum Deco { PINE, DEAD_TREE, BUSH, BROADLEAF, ROCK, MENHIR, DOLMEN }

var _n_low: FastNoiseLite
var _n_hill: FastNoiseLite
var _n_col: FastNoiseLite
var _paths: PolylineIndex
## 장식: [종류, 자리(x, z), 크기 배율, 씨앗, 각도] — SikDecor가 세운다.
var _decor: Array = []
var _blockers: Array[Vector3] = []
var _by_cell: Dictionary = {}

const CELL := 32.0


## with_decor: 장식 목록을 만들지(땅 계산 스레드는 높이만 쓰므로 만들지 않는다).
func _init(with_decor: bool = true) -> void:
	_n_low = FastNoiseLite.new()
	_n_low.seed = SEED
	_n_low.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n_low.frequency = 0.006
	_n_low.fractal_octaves = 3
	_n_hill = FastNoiseLite.new()
	_n_hill.seed = SEED + 7
	_n_hill.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n_hill.frequency = 0.018
	_n_hill.fractal_octaves = 4
	_n_col = FastNoiseLite.new()
	_n_col.seed = SEED + 3
	_n_col.frequency = 0.02
	var lines: Array = []
	for line: Array in PATHS:
		var l: Array[Vector2] = []
		for v: Vector2 in line:
			l.append(v)
		lines.append(l)
	_paths = PolylineIndex.new(lines, HALF_SIZE, 14.0)
	if with_decor:
		_make_decor()


# --- 땅 ---

static func _inside(r: Rect2, p: Vector2, blend: float) -> float:
	var dx := minf(p.x - r.position.x, r.end.x - p.x)
	var dz := minf(p.y - r.position.y, r.end.y - p.y)
	return clampf(minf(dx, dz) / blend, 0.0, 1.0)


func path_distance(p: Vector2) -> float:
	return _paths.distance(p)


static func in_village(p: Vector2, margin: float = 0.0) -> bool:
	return p.distance_to(VILLAGE) < VILLAGE_RADIUS + margin


static func in_camp(p: Vector2, margin: float = 0.0) -> bool:
	return p.distance_to(CAMP) < CAMP_RADIUS + margin


static func in_shrine(p: Vector2, margin: float = 0.0) -> bool:
	return p.distance_to(SHRINE) < SHRINE_RADIUS + margin


static func in_arena_site(p: Vector2, margin: float = 0.0) -> bool:
	return ARENA_SITE.grow(margin).has_point(p)


## 싸움터(선돌 울 안쪽 포함) 자리인지
static func in_arena(p: Vector2, margin: float = 0.0) -> bool:
	return ARENA.grow(margin).has_point(p)


## 평평하게 펴는 정도(마을·야영지·사당·제단 터·길): 1이면 그 자리의 기준 높이
func _flatten(p: Vector2) -> float:
	var f := smoothstep(VILLAGE_RADIUS + 16.0, VILLAGE_RADIUS, p.distance_to(VILLAGE))
	f = maxf(f, smoothstep(CAMP_RADIUS + 14.0, CAMP_RADIUS - 4.0, p.distance_to(CAMP)))
	f = maxf(f, smoothstep(SHRINE_RADIUS + 12.0, SHRINE_RADIUS - 4.0, p.distance_to(SHRINE)))
	f = maxf(f, _inside(ARENA_SITE.grow(16.0), p, 16.0))
	var pd := path_distance(p)
	if pd < 10.0:
		f = maxf(f, smoothstep(10.0, PATH_HALF + 1.0, pd) * 0.8)
	return f


## 땅 높이: 낮은 구릉 + 벼랑의 높은 바위 언덕, 마을·야영지·사당·제단 터는 평평하게, 가장자리는 바위산
func height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h := (_n_low.get_noise_2d(x, z) * 0.5 + 0.5) * 7.0 + _n_hill.get_noise_2d(x, z) * 1.2
	# 동굴 벼랑: 층층이 깎인 바위 단(평평한 단과 가파른 벼랑 면이 번갈아 온다 — 가파른 면은 땅 셰이더가 바위로 칠한다)
	var cliff := _inside(CLIFFS.grow(30.0), p, 40.0)
	if cliff > 0.0:
		var t := absf(_n_hill.get_noise_2d(x * 1.7, z * 1.7)) * 5.0
		var terr := (floorf(t) + smoothstep(0.72, 1.0, t - floorf(t))) / 5.0
		h += cliff * (6.0 + terr * 20.0)
	var steppe := _inside(STEPPE.grow(10.0), p, 50.0)
	h = lerpf(h, h * 0.45 + 1.0, steppe)
	var e := maxf(absf(x), absf(z))
	if e > RIM - 30.0:
		h += pow((e - (RIM - 30.0)) / 30.0, 2.0) * 14.0 + absf(_n_hill.get_noise_2d(x * 2.0, z * 2.0)) * 6.0 * clampf((e - RIM + 30.0) / 30.0, 0.0, 1.0)
	return lerpf(h, 2.0, _flatten(p))


## 지형 격자 한 점의 [높이, 색, 지표 비율]
func sample(x: float, z: float) -> Array:
	var p := Vector2(x, z)
	var h := height(x, z)
	var w := _weights(p)
	return [h, _color(p), w]


## 풀 바탕색(정점 색, sRGB): 구역마다 다른 풀빛, 볕에 바랜 얼룩
func _color(p: Vector2) -> Color:
	var v := _n_col.get_noise_2d(p.x, p.y) * 0.5 + 0.5
	var c := COL_GRASS.lerp(COL_DRY, v)
	c = c.lerp(COL_FOREST, _inside(FOREST, p, 30.0))
	c = c.lerp(COL_CLIFF, _inside(CLIFFS, p, 30.0) * 0.8)
	c = c.lerp(COL_STEPPE, _inside(STEPPE, p, 40.0) * 0.8)
	return c


## 지표 종류 비율: r 흙(길·마을·야영지·제단 터), g 진흙(쓰지 않음), b 낙엽·솔잎(숲), a 모래(제단 바닥·사당)
func _weights(p: Vector2) -> Color:
	var dirt := 1.0 - smoothstep(PATH_HALF - 0.6, PATH_HALF + 1.2, path_distance(p))
	dirt = maxf(dirt, smoothstep(VILLAGE_RADIUS - 6.0, VILLAGE_RADIUS - 22.0, p.distance_to(VILLAGE)))
	dirt = maxf(dirt, smoothstep(CAMP_RADIUS - 4.0, CAMP_RADIUS - 18.0, p.distance_to(CAMP)))
	var litter := _inside(FOREST, p, 20.0) * 0.85
	var sand := _inside(ARENA_SITE, p, 6.0) * 0.9
	sand = maxf(sand, smoothstep(SHRINE_RADIUS, SHRINE_RADIUS - 10.0, p.distance_to(SHRINE)) * 0.8)
	return Color(dirt, 0.0, litter * (1.0 - dirt), sand)


# --- 장소 ---

func area_at(p: Vector2) -> StringName:
	if in_village(p, 8.0):
		return &"hut_village"
	if in_arena_site(p, 8.0):
		return &"dolmen_altar"
	if in_camp(p, 10.0):
		return &"tribe_camp"
	if in_shrine(p, 12.0):
		return &"old_shrine"
	if CLIFFS.grow(8.0).has_point(p):
		return &"cave_cliffs"
	if FOREST.grow(8.0).has_point(p):
		return &"pine_forest"
	if STEPPE.grow(8.0).has_point(p):
		return &"mammoth_steppe"
	if p.distance_to(DOLMEN_FIELD) < DOLMEN_RADIUS:
		return &"dolmen_field"
	return &"sik_fields"


## 장소 id의 자리. 모르면 Vector2.INF
static func place(id: StringName) -> Vector2:
	match id:
		&"hut_village", &"village": return VILLAGE
		&"dolmen_field": return DOLMEN_FIELD
		&"pine_forest", &"forest": return FOREST.get_center()
		&"cave_cliffs", &"cliffs": return CLIFFS.get_center()
		&"mammoth_steppe", &"steppe": return STEPPE.get_center()
		&"old_shrine", &"shrine": return SHRINE
		&"tribe_camp", &"camp": return CAMP
		&"dolmen_altar", &"altar": return ARENA.get_center()
		&"sik_fields": return Vector2(150, 250)
	return Vector2.INF


# --- 장식 ---

## 장식을 놓지 않는 자리: 마을·야영지·사당·제단 터·길·비콘 둘레·가장자리
func _keep_clear(p: Vector2, r: float) -> bool:
	if in_village(p, 12.0 + r) or in_arena_site(p, 6.0 + r) or in_camp(p, 4.0 + r) or in_shrine(p, 4.0 + r):
		return true
	if maxf(absf(p.x), absf(p.y)) > RIM - 4.0 - r:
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
	# 이름난 고인돌을 먼저 놓는다.
	for d: Array in DOLMENS:
		var at: Vector2 = d[0]
		var size: int = d[1]
		_decor.append([Deco.DOLMEN, at, float(size), rng.randi(), deg_to_rad(float(d[2]))])
		_add_blocker(at, [2.0, 3.0, 4.2][size])
	var step := 11.0
	var n := int(HALF_SIZE * 2.0 / step)
	for iz in n:
		for ix in n:
			var p := Vector2(-HALF_SIZE + (ix + 0.5) * step, -HALF_SIZE + (iz + 0.5) * step)
			p += Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4)) * step
			var roll := rng.randf()
			var kind_roll := rng.randf()
			var scale := rng.randf_range(0.8, 1.25)
			var seed_v := rng.randi()
			var ang := rng.randf() * TAU
			_try_place(p, roll, kind_roll, scale, seed_v, ang)


func _try_place(p: Vector2, roll: float, kind_roll: float, scale: float, seed_v: int, ang: float) -> void:
	var kind := -1
	var radius := 1.0
	if FOREST.has_point(p):
		if roll < 0.5:
			kind = Deco.PINE if kind_roll < 0.8 else Deco.DEAD_TREE
		elif roll < 0.56:
			kind = Deco.ROCK
			radius = 1.6
		elif roll < 0.62:
			kind = Deco.BUSH
	elif CLIFFS.has_point(p):
		if roll < 0.32:
			kind = Deco.ROCK
			radius = 2.2
		elif roll < 0.3:
			kind = Deco.PINE
		elif roll < 0.34:
			kind = Deco.MENHIR
			radius = 1.2
	elif STEPPE.has_point(p):
		if roll < 0.025:
			kind = Deco.ROCK
			radius = 1.6
		elif roll < 0.04:
			kind = Deco.BUSH
		elif roll < 0.05:
			kind = Deco.DEAD_TREE
	elif p.distance_to(DOLMEN_FIELD) < DOLMEN_RADIUS:
		if roll < 0.035:
			kind = Deco.DOLMEN
			radius = 2.0
			scale = 0.0
		elif roll < 0.07:
			kind = Deco.MENHIR
			radius = 1.2
		elif roll < 0.1:
			kind = Deco.BUSH
		elif roll < 0.12:
			kind = Deco.ROCK
			radius = 1.6
	else:
		if roll < 0.06:
			kind = Deco.PINE if kind_roll < 0.5 else (Deco.BROADLEAF if kind_roll < 0.8 else Deco.DEAD_TREE)
		elif roll < 0.09:
			kind = Deco.ROCK
			radius = 1.8
		elif roll < 0.13:
			kind = Deco.BUSH
		elif roll < 0.14:
			kind = Deco.DOLMEN
			radius = 2.0
			scale = 0.0
		elif roll < 0.15:
			kind = Deco.MENHIR
			radius = 1.2
	if kind < 0:
		return
	if kind != Deco.DOLMEN:
		radius *= scale
	if _keep_clear(p, radius) or blocked(p, radius + 1.5):
		return
	_decor.append([kind, p, scale, seed_v, ang])
	var block := radius
	match kind:
		Deco.PINE, Deco.BROADLEAF, Deco.DEAD_TREE:
			block = 0.6 * scale
		Deco.BUSH:
			return
	_add_blocker(p, block)


func _add_blocker(p: Vector2, r: float) -> void:
	var idx := _blockers.size()
	_blockers.append(Vector3(p.x, p.y, r))
	var key := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	if not _by_cell.has(key):
		_by_cell[key] = []
	(_by_cell[key] as Array).append(idx)


## 장식 목록: [종류(Deco), 자리, 크기 배율(고인돌은 크기 0~2), 씨앗, 각도]
func decor() -> Array:
	return _decor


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


## 걸어 다닐 수 있는 열린 땅인지(장식에 막히지 않고 가장자리 안, 싸움터 밖)
func is_open_ground(p: Vector2, margin: float = 1.0) -> bool:
	if maxf(absf(p.x), absf(p.y)) > RIM - margin or in_arena(p, margin):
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
				if q.distance_squared_to(p) < 34.0 * 34.0:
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


## 무리를 둘 수 있는 자리: 막히지 않은 땅, 마을·제단 터·거점 둘레가 아닌 곳
func spawn_ok(p: Vector2) -> bool:
	if not is_open_ground(p, 5.0):
		return false
	if in_village(p, 50.0) or in_arena_site(p, 6.0) or p.distance_to(ARENA_FRONT) < 16.0:
		return false
	for id: StringName in BEACONS:
		if p.distance_to(BEACONS[id]) < 30.0:
			return false
	return true


func zone_at(p: Vector2) -> StringName:
	if in_arena_site(p, 50.0):
		return &"altar"
	if in_camp(p, 30.0) or in_shrine(p, 30.0):
		return &"camp"
	if CLIFFS.grow(10.0).has_point(p):
		return &"cliffs"
	if FOREST.grow(10.0).has_point(p):
		return &"forest"
	if STEPPE.grow(10.0).has_point(p):
		return &"steppe"
	if p.distance_to(DOLMEN_FIELD) < DOLMEN_RADIUS:
		return &"dolmen"
	return &"fields"
