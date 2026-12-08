class_name CityLayout
extends RefCounted
## 4지역 「포르스 시티」의 배치와 땅 규칙. 「동물의 왕-국」을 쓰러뜨린 캐릭터만 짐승왕의 광장 포탈로 들어온다.
## 좌표는 지도 중심이 원점, -Z가 북쪽, 단위는 m. 한 변 896m(써디 정글과 같은 크기). 땅은 거의 평평하다(높이 0).
## 바둑판 도시: 96m마다 남북·동서로 찻길이 지나고(PITCH), 찻길 사이 블록(74m)에 고층 건물이 선다. 가운데 남북 대로는 더 넓다.
## - 남서 「홀로그램 마을」: 도착 지점, 거점(휴식·부활·저장), 대장간·금전점, 짐승왕의 광장으로 돌아가는 포탈
## - 남쪽 「네온 거리」: 간판이 빽빽한 번화가(밤에는 희귀 「황금 배달 로봇」이 달린다)
## - 가운데 「중앙 광장」: 둥근 광장과 하늘로 솟은 홀로그램 탑
## - 서쪽 「고철 야적장」: 고철 더미와 크레인(고철 거인), 동쪽 「발전소」: 냉각탑과 전선탑(포탑·드론)
## - 남동 「빛의 공원」: 풀밭과 빛나는 홀로그램 나무, 북동 「마천루 지구」: 가장 높은 빌딩 숲(경비 로봇)
## - 북쪽 「기계성」: 검은 강철 성(보스 「파멸된 로봇」은 성 안, 실내 구역 CitadelWorld). 성문 앞 거점 「기계성 앞」
## 지역 가장자리는 높은 빌딩 벽이 둘러싼다. 여러 스레드에서 땅을 함께 계산하므로 만든 뒤에는 읽기만 한다.

const HALF_SIZE := 448.0
const SEED := 4404
## 찻길 간격과 찻길(반폭), 인도 폭. 찻길은 x·z가 PITCH의 배수인 줄(-384 … 384)에 지난다.
const PITCH := 96.0
const LINES := 4
const ROAD_HALF := 7.0
## 가운데 남북 대로(x = 0)
const AVENUE_HALF := 10.0
const SIDEWALK := 4.0
## 건물이 서는 블록 안쪽 여백(찻길 가운데에서)
const LOT_INSET := 11.0
## 가장자리 빌딩 벽이 시작하는 곳
const RIM := 392.0

## 주요 장소(x, z)
const VILLAGE := Vector2(-240, 336)          # 홀로그램 마을(도착·거점·대장간·금전점·돌아가는 포탈)
const VILLAGE_HALF := 34.0
const NEON := Vector2(-48, 288)              # 네온 거리(동서 찻길 z = 288)
const PLAZA := Vector2(0, 0)                 # 중앙 광장
const PLAZA_RADIUS := 52.0
const SCRAPYARD := Rect2(-376, -88, 176, 176)    # 고철 야적장
const POWER_PLANT := Rect2(200, -88, 176, 176)   # 발전소
const PARK := Rect2(104, 200, 176, 176)          # 빛의 공원
const TOWERS := Rect2(104, -376, 272, 176)       # 마천루 지구
## 기계성: 성벽 바깥 크기와 가운데, 남쪽 성문
const CASTLE := Vector2(0, -366)
const CASTLE_SIZE := Vector2(120, 84)
const CASTLE_ZONE := Rect2(-96, -448, 192, 152)
const CASTLE_DOOR := Vector2(0, -322)
const CASTLE_FRONT := Vector2(0, -300)

## 보급 비콘(공명 이동 거점): id → (x, z). 모두 인도·광장 위에 있다.
const BEACONS := {
	&"neon_street": Vector2(-60, 298),
	&"central_plaza": Vector2(14, 62),
	&"scrapyard_gate": Vector2(-190, 14),
	&"power_plant": Vector2(190, -14),
	&"light_park": Vector2(190, 214),
	&"tower_district": Vector2(106, -206),
	&"castle_front": Vector2(22, -290),
}
const BEACON_NAMES := {
	&"neon_street": "네온 거리", &"central_plaza": "중앙 광장", &"scrapyard_gate": "야적장 입구", &"power_plant": "발전소 앞",
	&"light_park": "빛의 공원", &"tower_district": "마천루 지구", &"castle_front": "기계성 앞",
}

## 지역 안의 장소 이름(발견 알림·지도)
const AREAS := {
	&"holo_village": "홀로그램 마을",
	&"neon_street": "네온 거리",
	&"central_plaza": "중앙 광장",
	&"scrapyard": "고철 야적장",
	&"power_plant": "발전소",
	&"light_park": "빛의 공원",
	&"tower_district": "마천루 지구",
	&"castle_front": "기계성 앞",
	&"city_streets": "도시 거리",
}
const AREA_LABELS := {
	&"holo_village": VILLAGE, &"neon_street": NEON, &"central_plaza": PLAZA, &"scrapyard": Vector2(-288, 0),
	&"power_plant": Vector2(288, 0), &"light_park": Vector2(192, 288), &"tower_district": Vector2(240, -288),
	&"castle_front": CASTLE_FRONT, &"city_streets": Vector2(-150, -150),
}

## 야외 무리: [x, z, 구성, 설정](m 좌표). 넓은 도시의 나머지 무리는 generated_encounters()가 구역별 표에서 고른다.
const SPIDERS := [[&"robot_spider", 3]]
const ENCOUNTERS := [
	# 마을 밖 첫 거리(Lv 45~49): 오류 로봇, 로봇 거미 떼
	[-192, 300, [[&"glitch_robot", 1]], {}],
	[-150, 336, SPIDERS, {"spread": 2.4}],
	[-240, 254, [[&"glitch_robot", 2]], {"spread": 3.0}],
	# 네온 거리(Lv 49~52, 희귀 69): 드론과 오류 로봇, 밤의 황금 배달 로봇(희귀)
	[-96, 288, [[&"patrol_drone", 1], [&"glitch_robot", 1]], {"spread": 3.0}],
	[0, 296, [[&"glitch_robot", 2]], {"spread": 3.0}],
	[-20, 280, [[&"gold_courier", 1]], {"cond": "night"}],
	[60, 292, SPIDERS, {"spread": 2.4}],
	# 중앙 광장(Lv 52~59): 포탑과 드론
	[40, -40, [[&"sentry_turret", 1]], {}],
	[-40, 40, [[&"sentry_turret", 1]], {}],
	[0, -60, [[&"patrol_drone", 2]], {"spread": 5.0}],
	# 고철 야적장(Lv 45~73): 고철 거인(정예)과 거미 떼
	[-288, 0, [[&"scrap_golem", 1]], {}],
	[-240, -60, SPIDERS, {"spread": 2.4}],
	[-330, 50, [[&"glitch_robot", 2]], {"spread": 3.0}],
	# 발전소(Lv 52~59): 포탑과 드론
	[240, 30, [[&"sentry_turret", 1]], {}],
	[300, -40, [[&"sentry_turret", 1]], {}],
	[288, 40, [[&"patrol_drone", 2]], {"spread": 5.0}],
	# 빛의 공원(Lv 45~49): 거미 떼와 오류 로봇
	[170, 260, SPIDERS, {"spread": 2.4}],
	[230, 320, [[&"glitch_robot", 2]], {"spread": 3.0}],
	# 마천루 지구(Lv 52~66): 경비 로봇과 드론
	[192, -288, [[&"guard_robot", 1], [&"glitch_robot", 1]], {"spread": 3.0}],
	[288, -192, [[&"guard_robot", 1]], {}],
	[288, -330, [[&"patrol_drone", 1], [&"guard_robot", 1]], {"spread": 3.0}],
	# 기계성으로 가는 길(Lv 59~66): 경비 로봇·포탑
	[-30, -250, [[&"guard_robot", 2]], {"spread": 3.0}],
	[48, -270, [[&"sentry_turret", 1]], {}],
	[-48, -270, [[&"sentry_turret", 1]], {}],
]

## 구역별 무리 표: 구역 → [[구성, 설정, 무게, 최소 위험도], ...] (위험도는 마을에서 멀수록 크다)
const ZONE_TABLES := {
	&"streets": [
		[[[&"glitch_robot", 1]], {}, 2.0, 0.0],
		[[[&"glitch_robot", 2]], {"spread": 3.0}, 1.2, 0.0],
		[SPIDERS, {"spread": 2.4}, 1.6, 0.0],
		[[[&"patrol_drone", 1]], {}, 1.0, 0.1],
		[[[&"sentry_turret", 1]], {}, 0.8, 0.25],
		[[[&"guard_robot", 1]], {}, 0.7, 0.4],
	],
	&"neon": [
		[[[&"glitch_robot", 1]], {}, 2.0, 0.0],
		[[[&"patrol_drone", 1], [&"glitch_robot", 1]], {"spread": 3.0}, 1.5, 0.0],
		[SPIDERS, {"spread": 2.4}, 1.2, 0.0],
	],
	&"scrapyard": [
		[SPIDERS, {"spread": 2.4}, 2.0, 0.0],
		[[[&"glitch_robot", 2]], {"spread": 3.0}, 1.5, 0.0],
		[[[&"scrap_golem", 1]], {}, 0.5, 0.0],
	],
	&"power": [
		[[[&"sentry_turret", 1]], {}, 2.0, 0.0],
		[[[&"patrol_drone", 2]], {"spread": 5.0}, 1.5, 0.0],
		[[[&"glitch_robot", 1]], {}, 1.0, 0.0],
	],
	&"park": [
		[SPIDERS, {"spread": 2.4}, 2.0, 0.0],
		[[[&"glitch_robot", 1]], {}, 1.5, 0.0],
		[[[&"patrol_drone", 1]], {}, 1.0, 0.0],
	],
	&"towers": [
		[[[&"guard_robot", 1]], {}, 2.0, 0.0],
		[[[&"patrol_drone", 1], [&"guard_robot", 1]], {"spread": 3.0}, 1.0, 0.0],
		[[[&"glitch_robot", 2]], {"spread": 3.0}, 1.2, 0.0],
		[[[&"sentry_turret", 1]], {}, 0.8, 0.0],
	],
	&"castle": [
		[[[&"guard_robot", 1]], {}, 2.0, 0.0],
		[[[&"sentry_turret", 1]], {}, 1.5, 0.0],
		[[[&"glitch_robot", 2]], {"spread": 3.0}, 1.0, 0.0],
	],
}
const GENERATED_SPACING := 40.0

var _n_ground: FastNoiseLite
var _n_col: FastNoiseLite
## 건물 목록: [바닥 사각형(x, z), 높이, 모양(0 유리 · 1 콘크리트 · 2 금속), 층 계단(0~2)]
var _buildings: Array = []
## 블록 칸 → 건물 번호들(빠른 조회)
var _by_cell: Dictionary = {}


func _init() -> void:
	_n_ground = FastNoiseLite.new()
	_n_ground.seed = SEED
	_n_ground.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n_ground.frequency = 0.02
	_n_ground.fractal_octaves = 2
	_n_col = FastNoiseLite.new()
	_n_col.seed = SEED + 3
	_n_col.frequency = 0.05
	_make_buildings()


# --- 찻길 ---

## 가장 가까운 찻길 줄(남북 줄 x 좌표)
static func nearest_line(v: float) -> float:
	return clampf(roundf(v / PITCH), -LINES, LINES) * PITCH


## 남북 찻길(x 줄)의 반폭: 가운데 대로는 넓다.
static func ns_half(line_x: float) -> float:
	return AVENUE_HALF if absf(line_x) < 1.0 else ROAD_HALF


## 점이 찻길 위에 있는지와 찻길 가운데에서의 거리: [남북 찻길까지, 동서 찻길까지](찻길 반폭을 뺀 값. 0 이하면 찻길 위)
static func road_offsets(p: Vector2) -> Vector2:
	var lx := nearest_line(p.x)
	var lz := nearest_line(p.y)
	return Vector2(absf(p.x - lx) - ns_half(lx), absf(p.y - lz) - ROAD_HALF)


## 찻길 위인지(특별한 곳 — 광장·야적장·공원·성 — 안은 찻길이 아니다)
func is_road(p: Vector2) -> bool:
	if _special_open(p):
		return false
	var o := road_offsets(p)
	return (o.x <= 0.0 or o.y <= 0.0) and maxf(absf(p.x), absf(p.y)) < RIM


## 찻길이 지나지 않는 넓은 터(광장·야적장·발전소·공원·성 앞·마을)
func _special_open(p: Vector2) -> bool:
	return p.distance_to(PLAZA) < PLAZA_RADIUS or SCRAPYARD.has_point(p) or POWER_PLANT.has_point(p) or PARK.has_point(p) \
		or CASTLE_ZONE.has_point(p) or in_village(p, 0.0)


func in_village(p: Vector2, margin: float) -> bool:
	return absf(p.x - VILLAGE.x) < VILLAGE_HALF + margin and absf(p.y - VILLAGE.y) < VILLAGE_HALF + margin


# --- 건물 ---

## 블록(찻길 사이 사각형) 안을 나눠 건물을 세운다. 특별한 곳과 마을에는 세우지 않는다.
func _make_buildings() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 101
	for bz in LINES * 2:
		for bx in LINES * 2:
			var x0 := -LINES * PITCH + bx * PITCH
			var z0 := -LINES * PITCH + bz * PITCH
			var lot := Rect2(x0 + LOT_INSET, z0 + LOT_INSET, PITCH - LOT_INSET * 2.0, PITCH - LOT_INSET * 2.0)
			if bx == LINES - 1 or bx == LINES:
				# 대로 쪽은 더 넓은 찻길만큼 물린다.
				if bx == LINES:
					lot = lot.grow_individual(-(AVENUE_HALF - ROAD_HALF), 0, 0, 0)
				else:
					lot = lot.grow_individual(0, 0, -(AVENUE_HALF - ROAD_HALF), 0)
			_fill_lot(lot, rng)
	# 가장자리 빌딩 벽: 바깥 띠를 따라 큰 건물을 잇는다(지역 끝을 막는다).
	var step := 48.0
	var n := int(HALF_SIZE * 2.0 / step)
	for i in n:
		var a := -HALF_SIZE + (i + 0.5) * step
		for side in 4:
			var c := Vector2(a, -HALF_SIZE + 26.0) if side == 0 else (Vector2(a, HALF_SIZE - 26.0) if side == 1 else \
				(Vector2(-HALF_SIZE + 26.0, a) if side == 2 else Vector2(HALF_SIZE - 26.0, a)))
			if side >= 2 and absf(a) > HALF_SIZE - 52.0:
				continue
			# 기계성 뒤(북쪽 가운데)는 성이 막는다.
			if side == 0 and absf(a) < 110.0:
				continue
			var w := step - rng.randf_range(2.0, 6.0)
			var d := rng.randf_range(30.0, 40.0)
			var size := Vector2(w, d) if side < 2 else Vector2(d, w)
			_add_building(Rect2(c - size * 0.5, size), rng.randf_range(46.0, 96.0), rng.randi_range(0, 2), 1)


func _fill_lot(lot: Rect2, rng: RandomNumberGenerator) -> void:
	var c := lot.get_center()
	if _special_open(c) or c.distance_to(PLAZA) < PLAZA_RADIUS + 40.0 or lot.intersects(CASTLE_ZONE.grow(8.0)):
		return
	if in_village(c, 30.0):
		return
	var towers := TOWERS.has_point(c)
	var neon := absf(c.y - NEON.y) < 60.0 and c.x > -200.0 and c.x < 120.0
	# 나누기: 2×2, 2×1, 1×1(큰 탑) 가운데 하나
	var kind := rng.randi_range(0, 2) if not towers else rng.randi_range(1, 2)
	var parts: Array[Rect2] = []
	var gap := 6.0
	match kind:
		0:
			var hw := (lot.size.x - gap) * 0.5
			var hd := (lot.size.y - gap) * 0.5
			for iz in 2:
				for ix in 2:
					parts.append(Rect2(lot.position + Vector2(ix * (hw + gap), iz * (hd + gap)), Vector2(hw, hd)))
		1:
			var hw := (lot.size.x - gap) * 0.5
			for ix in 2:
				parts.append(Rect2(lot.position + Vector2(ix * (hw + gap), 0), Vector2(hw, lot.size.y)))
		_:
			parts.append(lot.grow(-4.0))
	for part in parts:
		var inset := rng.randf_range(0.5, 3.0)
		var r := part.grow(-inset)
		var h := rng.randf_range(22.0, 62.0)
		if towers:
			h = rng.randf_range(70.0, 150.0)
		elif neon:
			h = rng.randf_range(16.0, 40.0)
		# 가운데에 가까울수록 조금 더 높다.
		h *= lerpf(1.25, 0.85, clampf(c.length() / 380.0, 0.0, 1.0))
		_add_building(r, h, rng.randi_range(0, 2), rng.randi_range(0, 2))


func _add_building(r: Rect2, h: float, style: int, tiers: int) -> void:
	var idx := _buildings.size()
	_buildings.append([r, h, style, tiers])
	var c0 := Vector2i(floori(r.position.x / PITCH), floori(r.position.y / PITCH))
	var c1 := Vector2i(floori(r.end.x / PITCH), floori(r.end.y / PITCH))
	for z in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			var key := Vector2i(x, z)
			if not _by_cell.has(key):
				_by_cell[key] = []
			(_by_cell[key] as Array).append(idx)


## 건물 목록(CityDecor가 세운다): [바닥 사각형, 높이, 모양, 층 계단]
func buildings() -> Array:
	return _buildings


## 점이 어느 건물 바닥 안(margin만큼 넓혀서)에 있는지
func in_building(p: Vector2, margin: float = 0.0) -> bool:
	var key := Vector2i(floori(p.x / PITCH), floori(p.y / PITCH))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for idx: int in _by_cell.get(key + Vector2i(dx, dz), []):
				var r: Rect2 = _buildings[idx][0]
				if r.grow(margin).has_point(p):
					return true
	return false


## rect에 걸치는 건물 번호들
func buildings_in(rect: Rect2) -> Array[int]:
	var out: Array[int] = []
	var c0 := Vector2i(floori(rect.position.x / PITCH), floori(rect.position.y / PITCH))
	var c1 := Vector2i(floori(rect.end.x / PITCH), floori(rect.end.y / PITCH))
	for z in range(c0.y - 1, c1.y + 2):
		for x in range(c0.x - 1, c1.x + 2):
			for idx: int in _by_cell.get(Vector2i(x, z), []):
				if not out.has(idx) and (_buildings[idx][0] as Rect2).intersects(rect):
					out.append(idx)
	return out


# --- 땅 ---

func height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h := 0.0
	# 공원: 낮은 풀 둔덕
	var pk := _inside(PARK, p, 10.0)
	if pk > 0.0:
		h += maxf(_n_ground.get_noise_2d(x, z), 0.0) * 1.6 * pk
	# 야적장: 울퉁불퉁 다져진 흙
	var sy := _inside(SCRAPYARD, p, 8.0)
	if sy > 0.0:
		h += _n_ground.get_noise_2d(x * 2.0, z * 2.0) * 0.35 * sy
	# 가장자리 너머는 빌딩 벽 뒤로 솟는다(보이지 않는다).
	var e := maxf(absf(x), absf(z))
	if e > HALF_SIZE - 6.0:
		h += (e - (HALF_SIZE - 6.0)) * 0.5
	return h


## 사각형 안쪽 정도(가장자리에서 blend만큼 들어가면 1)
static func _inside(r: Rect2, p: Vector2, blend: float) -> float:
	var dx := minf(p.x - r.position.x, r.end.x - p.x)
	var dz := minf(p.y - r.position.y, r.end.y - p.y)
	return clampf(minf(dx, dz) / blend, 0.0, 1.0)


## 지형 격자 한 점의 [높이, 색, 지표 비율]
func sample(x: float, z: float) -> Array:
	var p := Vector2(x, z)
	var h := height(x, z)
	var w := _weights(p)
	return [h, _color(p, w), w]


## 바탕색(정점 색): 콘크리트 회색에 얼룩. 공원은 풀빛, 야적장은 흙빛.
func _color(p: Vector2, w: Color) -> Color:
	var v := _n_col.get_noise_2d(p.x, p.y) * 0.5 + 0.5
	var c := Color(0.42, 0.43, 0.44).lerp(Color(0.5, 0.5, 0.49), v)
	c = c.lerp(Color(0.2, 0.32, 0.14).lerp(Color(0.26, 0.38, 0.16), v), w.b)
	c = c.lerp(Color(0.33, 0.28, 0.22), w.a)
	return c


## 지표 종류 비율: r 아스팔트(찻길), g 보도·광장 포석, b 풀밭(공원), a 다진 흙·자갈(야적장)
func _weights(p: Vector2) -> Color:
	var grass := _inside(PARK, p, 6.0)
	# 공원 안의 산책로(십자)
	if grass > 0.0:
		var c := PARK.get_center()
		var path := minf(absf(p.x - c.x), absf(p.y - c.y))
		grass *= smoothstep(2.5, 4.0, path)
	var dirt := _inside(SCRAPYARD, p, 6.0)
	var road := 0.0
	if not _special_open(p) and maxf(absf(p.x), absf(p.y)) < RIM:
		var o := road_offsets(p)
		road = smoothstep(0.4, -0.2, minf(o.x, o.y))
	# 성으로 가는 대로는 성 앞 광장까지 이어진다.
	if CASTLE_ZONE.has_point(p) and absf(p.x) < AVENUE_HALF and p.y > CASTLE_DOOR.y + 4.0:
		road = 1.0
	road *= 1.0 - maxf(grass, dirt)
	var paving := clampf(1.0 - road - grass - dirt, 0.0, 1.0)
	return Color(road, paving, grass, dirt)


# --- 장소 ---

func area_at(p: Vector2) -> StringName:
	if in_village(p, 8.0):
		return &"holo_village"
	if CASTLE_ZONE.has_point(p):
		return &"castle_front"
	if p.distance_to(PLAZA) < PLAZA_RADIUS + 14.0:
		return &"central_plaza"
	if SCRAPYARD.grow(8.0).has_point(p):
		return &"scrapyard"
	if POWER_PLANT.grow(8.0).has_point(p):
		return &"power_plant"
	if PARK.grow(8.0).has_point(p):
		return &"light_park"
	if TOWERS.has_point(p):
		return &"tower_district"
	if absf(p.y - NEON.y) < 60.0 and p.x > -200.0 and p.x < 120.0:
		return &"neon_street"
	return &"city_streets"


## 장소 id의 자리. 모르면 Vector2.INF
static func place(id: StringName) -> Vector2:
	match id:
		&"holo_village", &"village": return VILLAGE
		&"neon_street", &"neon": return NEON
		&"central_plaza", &"plaza": return PLAZA
		&"scrapyard": return SCRAPYARD.get_center()
		&"power_plant": return POWER_PLANT.get_center()
		&"light_park", &"park": return PARK.get_center()
		&"tower_district", &"towers": return TOWERS.get_center()
		&"castle_front", &"castle": return CASTLE_FRONT
	return Vector2.INF


## 걸어 다닐 수 있는 땅인지(건물 바닥이 아니고 가장자리 안)
func is_open_ground(p: Vector2, margin: float = 1.0) -> bool:
	if maxf(absf(p.x), absf(p.y)) > RIM - margin:
		return false
	if absf(p.x - CASTLE.x) < CASTLE_SIZE.x * 0.5 + margin and absf(p.y - CASTLE.y) < CASTLE_SIZE.y * 0.5 + margin:
		return false
	return not in_building(p, margin)


# --- 야외 무리 ---

func encounter_specs() -> Array:
	var out: Array = []
	for spec: Array in ENCOUNTERS:
		var p := nudge_open(Vector2(float(spec[0]), float(spec[1])))
		out.append([p.x, p.y, (spec[2] as Array).duplicate(true), (spec[3] as Dictionary).duplicate()])
	out.append_array(generated_encounters(out))
	return out


## 건물 바닥이면 가장 가까운 열린 땅(찻길·보도·광장)으로 옮긴다.
func nudge_open(p: Vector2, margin: float = 4.0) -> Vector2:
	if is_open_ground(p, margin):
		return p
	for ring in range(1, 12):
		var r := float(ring) * 4.0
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
			var blocked := false
			for q in taken:
				if q.distance_squared_to(p) < 30.0 * 30.0:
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


## 무리를 둘 수 있는 자리: 건물·성·마을·거점 둘레가 아니고, 찻길 가장자리에서 조금 떨어진 땅
func spawn_ok(p: Vector2) -> bool:
	if not is_open_ground(p, 5.0):
		return false
	if in_village(p, 50.0) or p.distance_to(CASTLE_DOOR) < 30.0 or p.distance_to(CASTLE_FRONT) < 24.0:
		return false
	for id: StringName in BEACONS:
		if p.distance_to(BEACONS[id]) < 30.0:
			return false
	return true


func zone_at(p: Vector2) -> StringName:
	if CASTLE_ZONE.grow(40.0).has_point(p):
		return &"castle"
	if SCRAPYARD.grow(10.0).has_point(p):
		return &"scrapyard"
	if POWER_PLANT.grow(10.0).has_point(p):
		return &"power"
	if PARK.grow(10.0).has_point(p):
		return &"park"
	if TOWERS.grow(10.0).has_point(p):
		return &"towers"
	if absf(p.y - NEON.y) < 60.0 and p.x > -200.0 and p.x < 120.0:
		return &"neon"
	return &"streets"
