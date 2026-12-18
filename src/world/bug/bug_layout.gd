class_name BugLayout
extends RefCounted
## 8지역 「에#$이21^티*&!」의 배치와 땅 규칙(사장님 결정: 고장 난 게임처럼 생긴 세상 — 땅이 네모로 깨지고, 글자가 깨져 있고,
## 벽을 뚫고 지나가는 곳도 있다). 좌표는 지도 중심이 원점, -Z가 북쪽, 단위는 m. 한 변 640m(장소는 가운데 ±250m 안).
## 「교도관 대표」를 쓰러뜨린 캐릭터만 세비 정문 앞 광장의 포탈로 들어온다.
## - 남쪽 「저장 마을」: 도착 지점, 거점(휴식·부활·저장), 대장간·금전점, 세비로 돌아가는 포탈. 고장 난 세상에서 멀쩡히 남은 곳.
## - 가운데 「깨진 평원」: 땅이 TILE m 네모 판으로 깨져 판마다 높이가 조금씩 어긋나 있다(걸어서 넘을 수 있는 턱).
##   텅 빈 검은 판(그림이 없는 땅)도 섞여 있지만 밟을 수 있다.
## - 서쪽 「회색 숲」: 그림이 안 입혀진 회색 상자 나무 숲(늑대·T자 사람).
## - 동쪽 「깨진 글자 폭포」: 깨진 글자가 흘러내리는 글자판들. 여기서 새어 나간 글자가 포르스 시티의 「오)?,<류]난 로#@봇」과
##   식시티 밑의 「식#@싯2347..?티」의 이름을 깨뜨렸다(이야기가 이어지는 곳).
## - 북서 「뚫리는 벽 미로」: 몇몇 벽은 그림만 있고 몸이 없어 뚫고 지나간다(단서: 그 벽은 이음매가 어긋나 있고 그림자가 없다).
##   뚫리지 않는 벽만 따라가도 늘 나갈 길이 있다(지름길일 뿐).
## - 북동 「좌표가 튀는 발판」: 정해진 박자로 두 자리 사이를 튀는 발판들(단서: 다음에 튈 자리에 희미한 윤곽이 먼저 보인다).
##   떨어져도 바닥이라 다치지 않는다. 꼭대기에는 한 번만 받는 보상이 있다.
## - 가운데 위 「늦게 그려지는 구역」: 기둥과 몬스터가 가까이 와야 그려진다(단서: 바닥에 회색 점선 윤곽이 늘 보인다).
## - 북쪽 「오류의 방」: 보스 싸움터. 네모 벽 안, 남쪽 문은 철창으로 잠긴다(ErrorArena). 기둥은 두지 않는다.
## 여러 스레드에서 땅을 함께 계산하므로 만든 뒤에는 읽기만 한다.

const HALF_SIZE := 320.0
const SEED := 8808
const RIM := 300.0
## 깨진 땅 판 한 변(m)
const TILE := 8.0

const VILLAGE := Vector2(0, 205)              # 저장 마을(도착·거점·대장간·금전점·돌아가는 포탈)
const VILLAGE_RADIUS := 30.0
const PLAINS := Vector2(0, 50)                # 깨진 평원
const PLAINS_RADIUS := 130.0
const GREY_FOREST := Rect2(-250, -130, 140, 230)
const GLYPH_FALLS := Vector2(195, 10)         # 깨진 글자 폭포
const GLYPH_RADIUS := 48.0
const CLIP_MAZE := Rect2(-236, -250, 112, 96)  # 뚫리는 벽 미로
const HOP_FIELD := Rect2(118, -246, 112, 92)   # 좌표가 튀는 발판
const LATE_ZONE := Vector2(-10, -115)          # 늦게 그려지는 구역
const LATE_RADIUS := 42.0
## 보스 싸움터 「오류의 방」: 벽 가운데 줄의 네모, 남쪽 문, 문 앞
const ARENA := Rect2(-32, -250, 64, 64)
const ARENA_WALL := 2.0
const ARENA_WALL_H := 7.0
const ARENA_GATE := Vector2(0, -186)
const ARENA_FRONT := Vector2(0, -168)

## 보급 비콘(공명 이동 거점): id → (x, z)
const BEACONS := {
	&"broken_plain": Vector2(-12, 70),
	&"grey_forest": Vector2(-140, -10),
	&"glyph_falls": Vector2(150, 20),
	&"clip_maze": Vector2(-150, -170),
	&"hop_field": Vector2(110, -150),
	&"error_front": Vector2(-10, -164),
}
const BEACON_NAMES := {
	&"broken_plain": "깨진 평원", &"grey_forest": "회색 숲 입구", &"glyph_falls": "깨진 글자 폭포", &"clip_maze": "뚫리는 벽 미로 앞",
	&"hop_field": "튀는 발판 아래", &"error_front": "오류의 방 앞",
}

## 지역 안의 장소 이름(발견 알림·지도)
const AREAS := {
	&"save_village": "저장 마을",
	&"broken_plain": "깨진 평원",
	&"grey_forest": "회색 숲",
	&"glyph_falls": "깨진 글자 폭포",
	&"clip_maze": "뚫리는 벽 미로",
	&"hop_field": "좌표가 튀는 발판",
	&"late_zone": "늦게 그려지는 구역",
	&"error_room": "오류의 방",
	&"bug_fields": "버그 들판",
}
const AREA_LABELS := {
	&"save_village": VILLAGE, &"broken_plain": PLAINS, &"grey_forest": Vector2(-180, -15), &"glyph_falls": GLYPH_FALLS,
	&"clip_maze": Vector2(-180, -202), &"hop_field": Vector2(174, -200), &"late_zone": LATE_ZONE, &"error_room": Vector2(0, -218),
	&"bug_fields": Vector2(170, 170),
}

## 깨진 글자 폭포의 글자판: [자리, 글]. 깨진 글자 사이로 이야기가 보인다(정상 글자 일부만 읽힌다).
const GLYPH_SIGNS := [
	[Vector2(185, -10), "여#기@서 새?어 나간 글&자"],
	[Vector2(205, 5), "오)?,<류]난 로#@봇 ← 4지역으로 흘러감"],
	[Vector2(190, 28), "식#@싯2347..?티 ← 6지역 땅 밑으로 흘러감"],
	[Vector2(215, 22), "저#장 안 된 세@상 · 이름: 에#$이21^티*&!"],
	[Vector2(170, 0), "체력바를 믿지 마. 조각을 세어."],
]

## 야외 무리: [x, z, 구성, 설정](m 좌표)
const WOLVES := [[&"grey_wolf", 3]]
const DUMMIES := [[&"tpose_dummy", 2]]
const CUBES := [[&"missing_cube", 1]]
const CLONES := [[&"clone_goblin", 2]]
const SPIDERS := [[&"lag_spider", 2]]
const ENCOUNTERS := [
	# 마을 밖 첫 평원(약한 무리부터)
	[-40, 140, WOLVES, {"spread": 3.5}],
	[50, 130, DUMMIES, {"spread": 3.0}],
	[-70, 60, CLONES, {"spread": 3.0}],
	[60, 40, CUBES, {}],
	[0, -10, [[&"grey_wolf", 2], [&"tpose_dummy", 1]], {"spread": 3.5}],
	# 회색 숲
	[-190, -60, WOLVES, {"spread": 4.0}],
	[-170, 50, DUMMIES, {"spread": 3.0}],
	[-215, -100, CLONES, {"spread": 3.0}],
	# 깨진 글자 폭포
	[200, -30, CUBES, {}],
	[230, 40, SPIDERS, {"spread": 3.0}],
	# 늦게 그려지는 구역: 렉 걸린 거미·텍스처 없음, 밤에만 희귀 와이어프레임
	[-30, -120, SPIDERS, {"spread": 3.0}],
	[20, -105, CUBES, {}],
	[-10, -135, [[&"wire_ghost", 1]], {"cond": "night"}],
	# 정예 매머드_저화질(평원 동쪽 끝과 숲 북쪽)
	[120, 90, [[&"lod_mammoth", 1]], {}],
	[-150, -130, [[&"lod_mammoth", 1]], {}],
	# 미로 앞·발판 아래
	[-120, -200, CLONES, {"spread": 3.0}],
	[100, -195, SPIDERS, {"spread": 3.0}],
	# 오류의 방 앞
	[-30, -160, DUMMIES, {"spread": 3.0}],
	[35, -160, WOLVES, {"spread": 3.5}],
]

## 뚫리는 벽 미로: 벽 [가운데(x, z), 길이, 가로(true)/세로, 뚫리는가]. 미로 둘레는 BugDecor가 세운다(입구 남쪽, 출구 북쪽).
## 뚫리지 않는 벽만으로도 입구에서 출구로 가는 길이 있다(PassWall 시험이 확인한다). 뚫리는 벽은 지름길이다.
const MAZE_WALLS := [
	[Vector2(-200, -226), 40.0, true, false],
	[Vector2(-160, -226), 24.0, true, true],
	[Vector2(-212, -205), 28.0, false, false],
	[Vector2(-180, -200), 40.0, true, true],
	[Vector2(-150, -190), 30.0, false, false],
	[Vector2(-196, -178), 36.0, true, false],
	[Vector2(-160, -172), 20.0, true, true],
]

## 좌표가 튀는 발판: HOP_COUNT개가 HOP_START에서 HOP_STEP씩 올라간다. 발판마다 두 자리(A·B = A + HOP_SWAP) 사이를
## HOP_PERIOD초마다 튄다(모든 발판이 같은 박자 — A끼리, B끼리 계단이 이어진다). 튀기 HOP_PREVIEW초 전부터 다음 자리 윤곽이 보인다.
## 한 칸 오르는 높이는 점프(약 1.0m)와 매달려 오르기(1.4m까지)로 오를 수 있는 0.9m. 꼭대기(HOP_TOP)는 튀지 않는 판이고 마지막 발판보다
## 한 칸만 높다. 서 있는 발판은 한 박자 더 남는다(HopPad — 한 박자 안에 다섯 칸을 다 올라야 하던 것을, 한 칸씩 쉬며 오르게 고침).
const HOP_COUNT := 5
const HOP_START := Vector3(128, 0.9, -160)
const HOP_STEP := Vector3(3.4, 0.9, -3.4)
const HOP_SWAP := Vector3(3.2, 0.0, 3.2)
const HOP_PAD_SIZE := 3.0
const HOP_TOP_SIZE := 6.0
## 발판이 한 자리에 머무는 시간(초)과 튀기 전에 다음 자리 윤곽이 보이는 시간
const HOP_PERIOD := 2.4
const HOP_PREVIEW := 1.0


## i번째 발판의 두 자리 [A, B]
static func hop_spots(i: int) -> Array[Vector3]:
	var a := HOP_START + HOP_STEP * float(i)
	return [a, a + HOP_SWAP]


## 꼭대기 판(튀지 않는다)의 가운데. 마지막 발판보다 한 칸(HOP_STEP.y)만 높다(수석: 예전에는 1.26m 높아 한 번 뛰어서는
## 못 오르고 공중 도약·매달려 오르기를 정확히 써야 했다 — 다른 칸처럼 점프 한 번으로 오른다).
static func hop_top() -> Vector3:
	return HOP_START + HOP_STEP * float(HOP_COUNT) + Vector3(HOP_STEP.x, 0.0, HOP_STEP.z) * 0.4


## 땅 색(sRGB): 회색 판, 텅 빈 판(그림 없는 땅), 마을의 멀쩡한 풀빛, 오류의 방 바닥
const COL_GREY := Color(0.52, 0.53, 0.55)
const COL_VOID := Color(0.07, 0.07, 0.09)
const COL_VILLAGE := Color(0.36, 0.5, 0.3)
const COL_ARENA := Color(0.22, 0.2, 0.25)
const COL_PATH := Color(0.62, 0.62, 0.64)

## 장식 종류
enum Deco { CUBE_TREE, PILLAR, SHARD }

var _decor: Array = []
var _blockers: Array[Vector3] = []
var _by_cell: Dictionary = {}

const CELL := 32.0


func _init(with_decor: bool = true) -> void:
	if with_decor:
		_make_decor()


# --- 땅 ---

static func _hash(i: int, j: int) -> float:
	var h := (i * 73856093) ^ (j * 19349663) ^ (SEED * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(absi(h) % 10000) / 10000.0


static func tile_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / TILE), floori(p.y / TILE))


static func in_village(p: Vector2, margin: float = 0.0) -> bool:
	return p.distance_to(VILLAGE) < VILLAGE_RADIUS + margin


static func in_arena_site(p: Vector2, margin: float = 0.0) -> bool:
	return ARENA.grow(ARENA_WALL + margin).has_point(p) or p.distance_to(ARENA_FRONT) < 10.0 + margin


static func in_arena(p: Vector2, margin: float = 0.0) -> bool:
	return ARENA.grow(margin).has_point(p)


## 평평하게 두는 곳(마을·오류의 방·장치 구역·비콘 둘레)
static func is_flat(p: Vector2) -> bool:
	if in_village(p, 14.0) or in_arena_site(p, 8.0):
		return true
	if CLIP_MAZE.grow(8.0).has_point(p) or HOP_FIELD.grow(8.0).has_point(p):
		return true
	for id: StringName in BEACONS:
		if p.distance_to(BEACONS[id]) < 10.0:
			return true
	return false


## 판의 어긋난 높이(깨진 평원·들판): 0 · ±0.2 · 0.4m. 마을·방·장치 구역은 0.
static func tile_offset(p: Vector2) -> float:
	if is_flat(p):
		return 0.0
	var t := tile_of(p)
	var r := _hash(t.x, t.y)
	var strength := 1.0 if p.distance_to(PLAINS) < PLAINS_RADIUS else 0.5
	if r < 0.55:
		return 0.0
	if r < 0.72:
		return 0.2 * strength
	if r < 0.86:
		return -0.2 * strength
	return 0.4 * strength


## 텅 빈 판인지(그림이 없는 검은 땅 — 밟을 수 있다)
static func is_void_tile(p: Vector2) -> bool:
	if is_flat(p):
		return false
	var t := tile_of(p)
	return _hash(t.x * 3 + 7, t.y * 5 + 11) < (0.09 if p.distance_to(PLAINS) < PLAINS_RADIUS else 0.04)


## 땅 높이: 판의 어긋난 높이, 가장자리는 높은 회색 벽 언덕
func height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h := tile_offset(p)
	var e := maxf(absf(x), absf(z))
	if e > RIM - 20.0:
		h += pow((e - (RIM - 20.0)) / 20.0, 2.0) * 12.0
	return h


## 지형 격자 한 점의 [높이, 색, 지표 비율]
func sample(x: float, z: float) -> Array:
	var p := Vector2(x, z)
	return [height(x, z), color_at(p), Color(0, 0, 0, 0)]


## 판 색(정점 색, sRGB). 판 하나하나의 밝기는 땅 셰이더가 자리로 다시 정한다(경계가 또렷하게).
static func color_at(p: Vector2) -> Color:
	if in_village(p, 6.0):
		return COL_VILLAGE
	if in_arena(p, 1.0):
		return COL_ARENA
	if is_void_tile(p):
		return COL_VOID
	return COL_GREY


# --- 장소 ---

func area_at(p: Vector2) -> StringName:
	if in_village(p, 10.0):
		return &"save_village"
	if in_arena_site(p, 4.0):
		return &"error_room"
	if CLIP_MAZE.grow(6.0).has_point(p):
		return &"clip_maze"
	if HOP_FIELD.grow(6.0).has_point(p):
		return &"hop_field"
	if p.distance_to(LATE_ZONE) < LATE_RADIUS + 6.0:
		return &"late_zone"
	if p.distance_to(GLYPH_FALLS) < GLYPH_RADIUS + 8.0:
		return &"glyph_falls"
	if GREY_FOREST.grow(6.0).has_point(p):
		return &"grey_forest"
	if p.distance_to(PLAINS) < PLAINS_RADIUS:
		return &"broken_plain"
	return &"bug_fields"


static func place(id: StringName) -> Vector2:
	match id:
		&"save_village", &"village": return VILLAGE
		&"broken_plain": return PLAINS
		&"grey_forest": return GREY_FOREST.get_center()
		&"glyph_falls": return GLYPH_FALLS
		&"clip_maze": return CLIP_MAZE.get_center()
		&"hop_field": return HOP_FIELD.get_center()
		&"late_zone": return LATE_ZONE
		&"error_room": return ARENA.get_center()
		&"bug_fields": return Vector2(170, 170)
	return Vector2.INF


# --- 장식(회색 상자 나무·늦게 그려지는 기둥) ---

func _keep_clear(p: Vector2, r: float) -> bool:
	if in_village(p, 14.0 + r) or in_arena_site(p, 6.0 + r):
		return true
	if CLIP_MAZE.grow(6.0 + r).has_point(p) or HOP_FIELD.grow(6.0 + r).has_point(p):
		return true
	if p.distance_to(GLYPH_FALLS) < GLYPH_RADIUS * 0.6 + r:
		return true
	if maxf(absf(p.x), absf(p.y)) > RIM - 6.0 - r:
		return true
	for id: StringName in BEACONS:
		if p.distance_to(BEACONS[id]) < 12.0 + r:
			return true
	for spec: Array in ENCOUNTERS:
		if p.distance_to(Vector2(float(spec[0]), float(spec[1]))) < 7.0 + r:
			return true
	return false


func _make_decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 101
	var step := 12.0
	var n := int(HALF_SIZE * 2.0 / step)
	for iz in n:
		for ix in n:
			var p := Vector2(-HALF_SIZE + (ix + 0.5) * step, -HALF_SIZE + (iz + 0.5) * step)
			p += Vector2(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.35)) * step
			var roll := rng.randf()
			var scale := rng.randf_range(0.8, 1.3)
			var kind := -1
			var radius := 1.0
			if GREY_FOREST.has_point(p):
				if roll < 0.45:
					kind = Deco.CUBE_TREE
					radius = 0.6 * scale
			elif p.distance_to(LATE_ZONE) < LATE_RADIUS:
				if roll < 0.25:
					kind = Deco.PILLAR
					radius = 1.0 * scale
			elif roll < 0.035:
				kind = Deco.CUBE_TREE
				radius = 0.6 * scale
			elif roll < 0.05:
				kind = Deco.SHARD
				radius = 0.8 * scale
			if kind < 0 or _keep_clear(p, radius) or blocked(p, radius + 1.5):
				continue
			_decor.append([kind, p, scale, rng.randi(), rng.randf() * TAU])
			_add_blocker(p, radius)


func _add_blocker(p: Vector2, r: float) -> void:
	var idx := _blockers.size()
	_blockers.append(Vector3(p.x, p.y, r))
	var key := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	if not _by_cell.has(key):
		_by_cell[key] = []
	(_by_cell[key] as Array).append(idx)


## 장식 목록: [종류(Deco), 자리, 크기 배율, 씨앗, 각도]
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


## 걸어 다닐 수 있는 열린 땅인지(장식에 막히지 않고 가장자리 안, 싸움터·미로 밖)
func is_open_ground(p: Vector2, margin: float = 1.0) -> bool:
	if maxf(absf(p.x), absf(p.y)) > RIM - margin or in_arena(p, margin + ARENA_WALL):
		return false
	if CLIP_MAZE.grow(margin).has_point(p):
		return false
	return not blocked(p, margin)


# --- 야외 무리 ---

func encounter_specs() -> Array:
	var out: Array = []
	for spec: Array in ENCOUNTERS:
		var p := nudge_open(Vector2(float(spec[0]), float(spec[1])))
		out.append([p.x, p.y, (spec[2] as Array).duplicate(true), (spec[3] as Dictionary).duplicate()])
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
