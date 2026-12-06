class_name DesertLayout
extends RefCounted
## 2지역 「세디아」(사막)의 배치와 지형 규칙. 1지역 늪턱 구렁의 포탈로 들어온다.
## 좌표는 지도 중심이 원점, -Z가 북쪽, 단위는 m. 물은 오아시스에만 있다. 가장자리는 높은 모래 둔덕이 막는다.
## - 남서 「세디아 관문」: 도착 지점과 거점(휴식·부활·저장), 퍼시 외곽권으로 돌아가는 포탈
## - 가운데 「모래 언덕 바다」, 남동 「선인장 골짜기」, 북서 「바위 탁자 대지」, 북동 「무너진 신전」,
##   동쪽 「울리는 모래밭」, 북쪽 끝 보스 전장 「스핑크스의 뜰」(직전 거점은 뜰 남쪽)
## - 넓어진 땅: 남쪽 「푸른 샘」(오아시스, 세디아의 마을: 대장간·금전점), 북동 끝 「거인의 뼈 골짜기」, 서쪽을 가로지르는 「마른 물길」,
##   곳곳의 바위 탁자, 보급 비콘
## 사막에 서 있는 선인장은 장식이 하나도 없다. 보이는 선인장은 모두 몬스터다(ENCOUNTERS의 선인장 무리).
##
## 크기: 0.5까지의 지도(320m)를 넓이 8배로 키웠다(한 변 896m). 장소 사이 거리는 "기준 좌표 × SCALE",
## 장소 자체의 크기(관문·신전·뜰)는 그대로다. 여러 스레드에서 지형을 함께 계산하므로 만든 뒤에는 읽기만 한다.

## 0.5 지도 → 지금 지도의 배율(한 변 2.8배, 넓이 7.8배)
const SCALE := 2.8
const HALF_SIZE := 160.0 * SCALE
const SEED := 4417

## 주요 장소(x, z): 기준 좌표 × SCALE
const GATE := Vector2(-112, 108) * SCALE              # 세디아 관문(도착 지점·첫 거점·돌아가는 포탈)
const DUNE_SEA := Vector2(-6, 40) * SCALE             # 모래 언덕 바다
const CACTUS_VALLEY := Vector2(82, 92) * SCALE        # 선인장 골짜기
const MESAS := Vector2(-98, -42) * SCALE              # 바위 탁자 대지
const RUINS := Vector2(58, -38) * SCALE               # 무너진 신전(밤에 미라가 깨어난다)
const WORM_FLATS := Vector2(118, 8) * SCALE           # 울리는 모래밭(모래굴 벌레)
const SPHINX_CENTER := Vector2(-4, -114) * SCALE      # 스핑크스의 뜰(보스 전장)
const SPHINX_RADIUS := 24.0                           # 뜰 바닥(평평한 돌바닥) 반경
const SPHINX_REST := SPHINX_CENTER + Vector2(0, 44)   # 보스전 직전 거점(뜰 바로 남쪽)
const GATE_HEIGHT := 2.2
const SPHINX_FLOOR := 1.0
const RUINS_HEIGHT := 3.2

## 넓어진 땅의 새 장소(m 좌표)
const OASIS := Vector2(-40, 330)                      # 푸른 샘: 야자 그늘의 물웅덩이
const OASIS_RADIUS := 26.0
const OASIS_WATER := 1.0                              # 샘의 물 높이
## 푸른 샘 마을(사장님 결정: 세디아의 마을은 오아시스에 있다): 샘 북동쪽 물가 비콘 옆의 평평한 마당.
## 대장간·금전점 노점이 마당 동쪽·북쪽 가장자리에 등을 모래 언덕에 대고 선다(RegionVillage.VILLAGES).
const OASIS_VILLAGE := OASIS + Vector2(40, -23)
const VILLAGE_RADIUS := 13.0                          # 평평한 마당 반경(둘레 9m는 원래 땅으로 이어진다)
const VILLAGE_HEIGHT := 2.0
const VILLAGE_SAFE_RADIUS := 45.0                     # 이 안에는 야외 무리를 두지 않는다
const BONE_VALLEY := Vector2(330, -300)               # 거인의 뼈 골짜기
const BONE_RADIUS := 70.0
## 마른 물길: 북서 바위 대지에서 남쪽으로 파인 옛 강바닥
const WADI: Array[Vector2] = [
	Vector2(-400, -360), Vector2(-360, -250), Vector2(-300, -170), Vector2(-250, -60), Vector2(-205, 40),
	Vector2(-170, 150), Vector2(-120, 250), Vector2(-70, 320),
]
const WADI_HALF_WIDTH := 9.0
const WADI_DEPTH := 2.6

## 보급 비콘(공명 이동 거점): id → (x, z)
const BEACONS := {
	&"oasis": OASIS + Vector2(34, -18),
	&"mesa_shade": MESAS + Vector2(44, 40),
	&"temple_steps": RUINS + Vector2(-34, 30),
	&"bone_valley": BONE_VALLEY + Vector2(-60, 50),
}

## 지역 안의 장소 이름(발견 알림·지도)
const AREAS := {
	&"sedia_gate": "세디아 관문",
	&"dune_sea": "모래 언덕 바다",
	&"cactus_valley": "선인장 골짜기",
	&"mesa_plateau": "바위 탁자 대지",
	&"sunken_temple": "무너진 신전",
	&"singing_sands": "울리는 모래밭",
	&"sphinx_court": "스핑크스의 뜰",
	&"oasis": "푸른 샘",
	&"bone_valley": "거인의 뼈 골짜기",
	&"dry_wadi": "마른 물길",
}
const AREA_LABELS := {
	&"sedia_gate": GATE, &"dune_sea": DUNE_SEA, &"cactus_valley": CACTUS_VALLEY, &"mesa_plateau": MESAS,
	&"sunken_temple": RUINS, &"singing_sands": WORM_FLATS, &"sphinx_court": SPHINX_CENTER, &"oasis": OASIS,
	&"bone_valley": BONE_VALLEY, &"dry_wadi": Vector2(-280, -150),
}

## 관문에서 스핑크스의 뜰까지 이어지는 다져진 모랫길(돌 조각이 박혀 있다)
const PATH: Array[Vector2] = [
	Vector2(-112, 108) * SCALE, Vector2(-99, 96) * SCALE, Vector2(-86, 84) * SCALE, Vector2(-69, 73) * SCALE,
	Vector2(-52, 62) * SCALE, Vector2(-38, 46) * SCALE, Vector2(-24, 30) * SCALE, Vector2(-17, 12) * SCALE,
	Vector2(-10, -6) * SCALE, Vector2(-7, -23) * SCALE, Vector2(-4, -40) * SCALE, Vector2(-4, -60) * SCALE,
	Vector2(-8, -80) * SCALE, SPHINX_REST, SPHINX_CENTER + Vector2(0, 24),
]
## 길에서 갈라지는 샛길: 오아시스, 신전, 뼈 골짜기
const SIDE_PATHS: Array = [
	[Vector2(-69, 73) * SCALE, Vector2(-150, 250), Vector2(-90, 300), OASIS + Vector2(34, -18)],
	[Vector2(-10, -6) * SCALE, Vector2(60, -40), Vector2(110, -70), RUINS + Vector2(-34, 30)],
	[RUINS + Vector2(-34, 30), Vector2(220, -200), Vector2(270, -250), BONE_VALLEY + Vector2(-60, 50)],
]
const PATH_HALF_WIDTH := 2.6

## 바위 탁자(꼭대기가 평평한 사암 기둥): [x, z, 반지름, 높이]. 앞의 것은 기준 좌표 자리(× SCALE), 뒤는 새로 놓았다.
const MESA_ROCKS := [
	[-118 * SCALE, -58 * SCALE, 11.0, 9.0], [-84 * SCALE, -66 * SCALE, 8.0, 7.0], [-104 * SCALE, -20 * SCALE, 9.0, 8.5],
	[-70 * SCALE, -30 * SCALE, 6.0, 5.5], [-132 * SCALE, -8 * SCALE, 7.0, 10.0], [30 * SCALE, 118 * SCALE, 7.0, 6.0],
	[128 * SCALE, 70 * SCALE, 8.0, 7.5],
	[-300, -60, 13.0, 11.0], [-240, -190, 9.0, 8.0], [-330, -150, 7.0, 12.0], [-200, -120, 6.0, 5.0],
	[100, 340, 9.0, 7.0], [380, 200, 8.0, 9.0], [250, -360, 10.0, 10.0], [360, -220, 7.0, 8.0],
	[-380, 230, 9.0, 7.5], [140, 120, 6.0, 5.5], [-140, -330, 8.0, 9.5],
]

## 야외 무리: [x, z, 구성, 설정] (FieldLayout.ENCOUNTERS와 같은 형식, 좌표는 기준 좌표 × SCALE)
## 선인장 괴물은 혼자 서 있는 선인장처럼 보이게 한 마리씩 둔다(spread 0).
## 넓어진 땅의 나머지 무리는 generated_encounters()가 구역별 표에서 고른다.
const ENCOUNTERS := [
	# 관문 둘레(Lv 9~10): 가시 선인장이 길가에 몇 그루, 통선인장
	[-84, 70, [[&"needle_cactus", 1]], {}],
	[-66, 96, [[&"barrel_cactus", 1]], {}],
	[-96, 46, [[&"needle_cactus", 1]], {}],
	[-40, 84, [[&"needle_cactus", 1]], {}],
	# 모래 언덕 바다(Lv 10~11): 선인장, 하늘의 독수리
	[-20, 52, [[&"needle_cactus", 1]], {}],
	[8, 30, [[&"barrel_cactus", 1]], {}],
	[-34, 12, [[&"needle_cactus", 1]], {}],
	[22, 62, [[&"needle_cactus", 1]], {}],
	[-2, 76, [[&"barrel_cactus", 1]], {}],
	[10, 46, [[&"dune_vulture", 2]], {"spread": 6.0}],
	[-48, 28, [[&"barrel_cactus", 1]], {}],
	# 선인장 골짜기(Lv 11~13): 선인장이 숲처럼, 한가운데 선인장 거인
	[0, 0, [[&"cactus_giant", 1]], {"at": &"valley"}],
	[-14, 12, [[&"needle_cactus", 1]], {"at": &"valley"}],
	[14, 16, [[&"needle_cactus", 1]], {"at": &"valley"}],
	[12, -14, [[&"barrel_cactus", 1]], {"at": &"valley"}],
	[-12, -12, [[&"needle_cactus", 1]], {"at": &"valley"}],
	[-22, 2, [[&"barrel_cactus", 1]], {"at": &"valley"}],
	[22, 2, [[&"barrel_cactus", 1]], {"at": &"valley"}],
	[2, 28, [[&"needle_cactus", 1]], {"at": &"valley"}],
	[-32, 24, [[&"needle_cactus", 1]], {"at": &"valley"}],
	# 바위 탁자 대지(Lv 11~12): 바위 그늘의 독전갈
	[-96, -40, [[&"venom_scorpion", 2]], {"spread": 3.0}],
	[-80, -50, [[&"venom_scorpion", 1]], {}],
	[-118, -34, [[&"venom_scorpion", 2]], {"spread": 3.0}],
	[-64, -12, [[&"needle_cactus", 1]], {}],
	[-112, 18, [[&"venom_scorpion", 1], [&"needle_cactus", 1]], {"spread": 4.0}],
	# 무너진 신전(Lv 12~13): 습힝킁승, 밤에는 붕대 미라
	[0, 0, [[&"baby_sphinx", 1]], {"at": &"ruins"}],
	[-18, -14, [[&"bandage_mummy", 2]], {"at": &"ruins", "cond": "night", "spread": 3.0}],
	[16, 12, [[&"bandage_mummy", 1]], {"at": &"ruins", "cond": "night"}],
	[-12, 18, [[&"venom_scorpion", 1]], {"at": &"ruins"}],
	[30, -66, [[&"baby_sphinx", 1]], {}],
	[78, -56, [[&"cactus_giant", 1]], {}],
	# 울리는 모래밭(Lv 12): 모래 속의 모래굴 벌레
	[0, 0, [[&"sand_worm", 1]], {"at": &"worm_flats"}],
	[-14, -26, [[&"sand_worm", 1]], {"at": &"worm_flats"}],
	[14, 26, [[&"sand_worm", 1]], {"at": &"worm_flats"}],
	[96, 30, [[&"needle_cactus", 1]], {}],
	# 북쪽 길목(Lv 12~13): 뜰로 가는 길
	[-26, -48, [[&"barrel_cactus", 1]], {}],
	[16, -54, [[&"needle_cactus", 1]], {}],
	[-40, -80, [[&"dune_vulture", 2]], {"spread": 6.0}],
	[24, -88, [[&"venom_scorpion", 1]], {}],
]

## 구역별 무리 표: 구역 → [[구성, 설정, 무게, 최소 위험도], ...] (위험도는 관문에서 멀수록 크다)
const ZONE_TABLES := {
	&"gate": [
		[[[&"needle_cactus", 1]], {}, 3.0, 0.0],
		[[[&"barrel_cactus", 1]], {}, 2.0, 0.0],
	],
	&"dunes": [
		[[[&"needle_cactus", 1]], {}, 3.0, 0.0],
		[[[&"barrel_cactus", 1]], {}, 2.0, 0.0],
		[[[&"dune_vulture", 2]], {"spread": 6.0}, 1.0, 0.2],
		[[[&"venom_scorpion", 1]], {}, 0.8, 0.35],
	],
	&"valley": [
		[[[&"needle_cactus", 1]], {}, 3.0, 0.0],
		[[[&"barrel_cactus", 1]], {}, 2.0, 0.0],
		[[[&"cactus_giant", 1]], {}, 0.25, 0.5],
	],
	&"mesas": [
		[[[&"venom_scorpion", 2]], {"spread": 3.0}, 2.0, 0.0],
		[[[&"venom_scorpion", 1]], {}, 2.0, 0.0],
		[[[&"needle_cactus", 1]], {}, 1.5, 0.0],
		[[[&"dune_vulture", 2]], {"spread": 6.0}, 0.8, 0.0],
	],
	&"ruins": [
		[[[&"bandage_mummy", 2]], {"cond": "night", "spread": 3.0}, 2.0, 0.0],
		[[[&"venom_scorpion", 1]], {}, 2.0, 0.0],
		[[[&"barrel_cactus", 1]], {}, 1.5, 0.0],
		[[[&"baby_sphinx", 1]], {}, 0.5, 0.0],
	],
	&"flats": [
		[[[&"sand_worm", 1]], {}, 3.0, 0.0],
		[[[&"needle_cactus", 1]], {}, 1.0, 0.0],
	],
	&"bones": [
		[[[&"venom_scorpion", 2]], {"spread": 3.0}, 2.0, 0.0],
		[[[&"dune_vulture", 2]], {"spread": 6.0}, 1.5, 0.0],
		[[[&"sand_worm", 1]], {}, 1.0, 0.0],
	],
	&"oasis": [
		[[[&"dune_vulture", 2]], {"spread": 6.0}, 2.0, 0.0],
		[[[&"venom_scorpion", 1]], {}, 1.5, 0.0],
		[[[&"needle_cactus", 1]], {}, 1.5, 0.0],
	],
	&"north": [
		[[[&"barrel_cactus", 1]], {}, 2.0, 0.0],
		[[[&"needle_cactus", 1]], {}, 2.0, 0.0],
		[[[&"dune_vulture", 2]], {"spread": 6.0}, 1.0, 0.0],
		[[[&"venom_scorpion", 1]], {}, 1.0, 0.0],
	],
}
const GENERATED_SPACING := 38.0

var _n_dune: FastNoiseLite
var _n_detail: FastNoiseLite
var _n_col: FastNoiseLite
var _paths: PolylineIndex
var _wadi: PolylineIndex
var _path_lines: Array = []
var _mesas := PackedVector4Array()       # (x, z, 반지름, 높이)


func _init() -> void:
	_n_dune = FastNoiseLite.new()
	_n_dune.seed = SEED
	_n_dune.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n_dune.frequency = 0.008
	_n_dune.fractal_octaves = 2
	_n_detail = FastNoiseLite.new()
	_n_detail.seed = SEED + 7
	_n_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n_detail.frequency = 0.035
	_n_detail.fractal_octaves = 3
	_n_col = FastNoiseLite.new()
	_n_col.seed = SEED + 19
	_n_col.frequency = 0.02
	_path_lines.append(FieldLayout.smooth_line(PATH))
	for line: Array in SIDE_PATHS:
		var pts: Array[Vector2] = []
		pts.assign(line)
		_path_lines.append(FieldLayout.smooth_line(pts))
	_paths = PolylineIndex.new(_path_lines, HALF_SIZE, 10.0)
	_wadi = PolylineIndex.new([FieldLayout.smooth_line(WADI)], HALF_SIZE, 26.0)
	for m: Array in MESA_ROCKS:
		_mesas.append(Vector4(float(m[0]), float(m[1]), float(m[2]), float(m[3])))


## 장소 id의 자리. 모르면 Vector2.INF
static func place(id: StringName) -> Vector2:
	match id:
		&"gate", &"sedia_gate": return GATE
		&"ruins", &"sunken_temple": return RUINS
		&"worm_flats", &"singing_sands": return WORM_FLATS
		&"valley", &"cactus_valley": return CACTUS_VALLEY
		&"mesas", &"mesa_plateau": return MESAS
		&"oasis": return OASIS
		&"bone_valley": return BONE_VALLEY
		&"sphinx_court": return SPHINX_CENTER
		&"dune_sea": return DUNE_SEA
	return Vector2.INF


## 다져진 길 전부의 곡선
func path_lines() -> Array:
	return _path_lines


## 지면 높이
func height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	return _height_ctx(p, _paths.distance(p), _wadi.distance(p))


func _height_ctx(p: Vector2, road_d: float, wadi_d: float) -> float:
	var x := p.x
	var z := p.y
	# 모래 언덕: 바람(북동→남서)에 비스듬히 늘어선 능선. 바람 맞는 쪽은 완만하고 그늘진 쪽은 가파르다.
	var warp := _n_dune.get_noise_2d(x, z)
	var u := x * 0.82 + z * 0.57 + warp * 46.0
	var phase := fposmod(u / 38.0, 1.0)
	var ridge := smoothstep(0.0, 0.72, phase) * smoothstep(1.0, 0.8, phase)
	var amp_n := _n_dune.get_noise_2d(x * 0.6 + 90.0, z * 0.6) * 0.5 + 0.5
	var amp := 3.0 + 2.8 * amp_n
	# 남쪽 큰 사구: 관문 동쪽에서 오아시스 사이의 언덕이 더 높다.
	amp += smoothstep(380.0, 120.0, p.distance_to(Vector2(120, 380))) * 4.0
	var h := 2.0 + ridge * amp + _n_detail.get_noise_2d(x, z) * 0.7
	# 다져진 길은 낮고 고르게
	if road_d < PATH_HALF_WIDTH + 6.0:
		var road := smoothstep(PATH_HALF_WIDTH + 6.0, PATH_HALF_WIDTH, road_d)
		h = lerpf(h, 2.0 + _n_detail.get_noise_2d(x, z) * 0.25, road * 0.75)
	# 마른 물길: 둑이 완만한 얕은 골
	if wadi_d < WADI_HALF_WIDTH + 14.0:
		var t := smoothstep(WADI_HALF_WIDTH + 14.0, WADI_HALF_WIDTH * 0.5, wadi_d)
		h = lerpf(h, minf(h, 0.6 + _n_detail.get_noise_2d(x * 1.5, z * 1.5) * 0.3), t * 0.9)
	# 평평한 자리: 관문, 신전, 울리는 모래밭(얕게), 보스전 직전 거점, 비콘
	if p.distance_to(GATE) < 30.0:
		h = lerpf(h, GATE_HEIGHT, _plateau(p, GATE, 16.0, 12.0))
	if p.distance_to(RUINS) < 36.0:
		h = lerpf(h, RUINS_HEIGHT, _plateau(p, RUINS, 22.0, 12.0))
	if p.distance_to(WORM_FLATS) < 42.0:
		h = lerpf(h, 1.6 + _n_detail.get_noise_2d(x, z) * 0.3, _plateau(p, WORM_FLATS, 26.0, 14.0))
	if p.distance_to(SPHINX_REST) < 18.0:
		h = lerpf(h, 2.0, _plateau(p, SPHINX_REST, 8.0, 8.0))
	for id: StringName in BEACONS:
		var b: Vector2 = BEACONS[id]
		if absf(x - b.x) < 14.0 and absf(z - b.y) < 14.0:
			h = lerpf(h, 2.0, _plateau(p, b, 5.0, 7.0))
	# 푸른 샘 마을의 마당(샘 쪽 가장자리는 아래의 물가 경사가 이어진다)
	if p.distance_to(OASIS_VILLAGE) < VILLAGE_RADIUS + 10.0:
		h = lerpf(h, VILLAGE_HEIGHT, _plateau(p, OASIS_VILLAGE, VILLAGE_RADIUS, 9.0))
	# 스핑크스의 뜰: 둘레보다 낮은 둥근 돌바닥, 가장자리에 둔덕
	var dc := p.distance_to(SPHINX_CENTER)
	if dc < SPHINX_RADIUS + 18.0:
		h = lerpf(h, SPHINX_FLOOR, _plateau(p, SPHINX_CENTER, SPHINX_RADIUS, 10.0))
		h += smoothstep(SPHINX_RADIUS + 3.0, SPHINX_RADIUS + 9.0, dc) * smoothstep(SPHINX_RADIUS + 18.0, SPHINX_RADIUS + 9.0, dc) * 2.2
	# 푸른 샘: 물이 고인 우묵한 곳(물가는 젖은 모래)
	var do := p.distance_to(OASIS)
	if do < OASIS_RADIUS * 1.8:
		var dp := do / (OASIS_RADIUS * (1.0 + _n_detail.get_noise_2d(x * 1.2, z * 1.2) * 0.2))
		var bed := OASIS_WATER - 1.3 * (1.0 - clampf(dp, 0.0, 1.0) * clampf(dp, 0.0, 1.0))
		h = lerpf(h, minf(h, bed + maxf(dp - 1.0, 0.0) * 2.5), smoothstep(1.8, 0.9, dp))
	# 거인의 뼈 골짜기: 둘레가 솟은 우묵한 분지
	var db := p.distance_to(BONE_VALLEY)
	if db < BONE_RADIUS + 40.0:
		h -= smoothstep(BONE_RADIUS, BONE_RADIUS * 0.4, db) * 1.5
		h += smoothstep(BONE_RADIUS - 10.0, BONE_RADIUS + 12.0, db) * smoothstep(BONE_RADIUS + 40.0, BONE_RADIUS + 12.0, db) * 6.0
	# 바위 탁자: 꼭대기가 평평하고 옆이 가파른 사암 기둥
	for m in _mesas:
		if absf(x - m.x) > m.z * 1.4 + 3.0 or absf(z - m.y) > m.z * 1.4 + 3.0:
			continue
		var r := m.z * (1.0 + 0.12 * _n_detail.get_noise_2d(x * 2.0, z * 2.0))
		var t := smoothstep(r + 2.2, r, p.distance_to(Vector2(m.x, m.y)))
		h = maxf(h, lerpf(h, m.w + 2.0, t))
	# 가장자리: 높은 모래 둔덕이 막는다
	var e := maxf(absf(x), absf(z))
	if e > HALF_SIZE - 28.0:
		h += pow(e - (HALF_SIZE - 28.0), 2.0) * 0.05
	return h


## 지형 격자 한 점의 [높이, 색, 지표 비율]
func sample(x: float, z: float) -> Array:
	var p := Vector2(x, z)
	var road_d := _paths.distance(p)
	var wadi_d := _wadi.distance(p)
	var h := _height_ctx(p, road_d, wadi_d)
	return [h, _color_ctx(p, h, road_d, wadi_d), _weights_ctx(p, h, road_d, wadi_d)]


## 지표 바탕색(모래빛, 골짜기는 붉고 신전 둘레는 옅다)
func ground_color(p: Vector2, h: float) -> Color:
	return _color_ctx(p, h, _paths.distance(p), _wadi.distance(p))


func _color_ctx(p: Vector2, h: float, road_d: float, wadi_d: float) -> Color:
	var v := _n_col.get_noise_2d(p.x, p.y) * 0.5 + 0.5
	var sand := Color(0.84, 0.68, 0.45).lerp(Color(0.9, 0.76, 0.52), v)
	# 골짜기 바닥과 바위 둘레는 붉은빛
	sand = sand.lerp(Color(0.78, 0.55, 0.36), _falloff(p, CACTUS_VALLEY, 60.0 * SCALE * 0.6) * 0.45)
	sand = sand.lerp(Color(0.74, 0.56, 0.4), _falloff(p, MESAS, 70.0 * SCALE * 0.6) * 0.4)
	sand = sand.lerp(Color(0.9, 0.82, 0.64), _falloff(p, RUINS, 40.0 * SCALE * 0.5) * 0.4)
	sand = sand.lerp(Color(0.8, 0.72, 0.58), _falloff(p, BONE_VALLEY, BONE_RADIUS + 20.0) * 0.4)
	# 언덕 골은 살짝 짙다
	sand = sand.darkened(clampf((3.5 - h) * 0.03, 0.0, 0.08))
	# 마른 물길: 갈라진 진흙빛
	if wadi_d < WADI_HALF_WIDTH + 4.0:
		sand = sand.lerp(Color(0.64, 0.52, 0.4), smoothstep(WADI_HALF_WIDTH + 4.0, WADI_HALF_WIDTH - 2.0, wadi_d) * 0.7)
	# 샘가의 젖은 모래와 풀빛
	var do := p.distance_to(OASIS)
	if do < OASIS_RADIUS + 14.0:
		sand = sand.lerp(Color(0.55, 0.52, 0.34), smoothstep(OASIS_RADIUS + 14.0, OASIS_RADIUS + 2.0, do) * 0.8)
		if h < OASIS_WATER + 0.2:
			sand = sand.lerp(Color(0.4, 0.34, 0.24), smoothstep(OASIS_WATER + 0.2, OASIS_WATER - 0.4, h))
	if road_d < PATH_HALF_WIDTH + 0.8:
		sand = sand.lerp(Color(0.66, 0.54, 0.4), smoothstep(PATH_HALF_WIDTH + 0.8, PATH_HALF_WIDTH - 0.6, road_d) * 0.75)
	return sand


## 지표 종류 비율: r 다져진 길·돌바닥, g 젖음(없음), b 자갈, a 고운 모래
func ground_weights(p: Vector2, h: float) -> Color:
	return _weights_ctx(p, h, _paths.distance(p), _wadi.distance(p))


func _weights_ctx(p: Vector2, _h: float, road_d: float, wadi_d: float) -> Color:
	var road := 0.0
	if road_d < PATH_HALF_WIDTH + 1.2:
		road = smoothstep(PATH_HALF_WIDTH + 1.2, PATH_HALF_WIDTH - 0.8, road_d)
	var paved := _plateau(p, SPHINX_CENTER, SPHINX_RADIUS - 1.0, 2.0)
	road = maxf(road, paved)
	road = maxf(road, _plateau(p, GATE, 9.0, 4.0) * 0.6)
	road = maxf(road, _plateau(p, RUINS, 16.0, 6.0) * 0.55)
	var gravel := clampf(_falloff(p, MESAS, 55.0 * SCALE * 0.6) * 0.6 + _falloff(p, CACTUS_VALLEY, 40.0 * SCALE * 0.6) * 0.3, 0.0, 1.0)
	if wadi_d < WADI_HALF_WIDTH + 6.0:
		gravel = maxf(gravel, smoothstep(WADI_HALF_WIDTH + 6.0, WADI_HALF_WIDTH - 3.0, wadi_d) * 0.85)
	gravel = maxf(gravel, _falloff(p, BONE_VALLEY, BONE_RADIUS) * 0.4)
	gravel *= 1.0 - road
	return Color(road, 0.0, gravel, 1.0 - road)


## 길까지의 거리(10m보다 멀면 아주 큰 값)
func distance_to_path(p: Vector2) -> float:
	return _paths.distance(p)


## 마른 물길까지의 거리(26m보다 멀면 아주 큰 값)
func distance_to_wadi(p: Vector2) -> float:
	return _wadi.distance(p)


# --- 야외 무리 ---

## 손으로 둔 무리와 넓어진 땅을 채우는 무리: [x, z, 구성, 설정](m 좌표)
func encounter_specs() -> Array:
	var out: Array = []
	for spec: Array in ENCOUNTERS:
		var opts: Dictionary = spec[3]
		var at := Vector2(float(spec[0]), float(spec[1])) * SCALE
		if opts.has("at"):
			at = place(StringName(opts.at)) + Vector2(float(spec[0]), float(spec[1]))
		out.append([at.x, at.y, spec[2], opts])
	out.append_array(generated_encounters(out))
	return out


## 관문에서 멀수록 커지는 위험도(0..1)
static func danger_at(p: Vector2) -> float:
	return clampf((p.distance_to(GATE) - 120.0) / 600.0, 0.0, 1.0)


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


func _spawn_ok(p: Vector2) -> bool:
	if maxf(absf(p.x), absf(p.y)) > HALF_SIZE - 40.0:
		return false
	if p.distance_to(GATE) < 60.0 or p.distance_to(SPHINX_CENTER) < SPHINX_RADIUS + 40.0:
		return false
	if p.distance_to(SPHINX_REST) < 30.0 or p.distance_to(OASIS) < OASIS_RADIUS + 6.0:
		return false
	if p.distance_to(OASIS_VILLAGE) < VILLAGE_SAFE_RADIUS:
		return false
	for id: StringName in BEACONS:
		if p.distance_to(BEACONS[id]) < 34.0:
			return false
	if _paths.distance(p) < PATH_HALF_WIDTH + 4.0:
		return false
	for m in _mesas:
		if Vector2(m.x, m.y).distance_to(p) < m.z + 4.0:
			return false
	return true


func zone_at(p: Vector2) -> StringName:
	if p.distance_to(GATE) < 200.0:
		return &"gate"
	if p.distance_to(OASIS) < 120.0:
		return &"oasis"
	if p.distance_to(BONE_VALLEY) < BONE_RADIUS + 90.0:
		return &"bones"
	if p.distance_to(CACTUS_VALLEY) < 150.0:
		return &"valley"
	if p.distance_to(RUINS) < 110.0:
		return &"ruins"
	if p.distance_to(WORM_FLATS) < 110.0:
		return &"flats"
	if p.distance_to(MESAS) < 190.0 or _wadi.distance(p) < 20.0:
		return &"mesas"
	if p.y < -180.0:
		return &"north"
	return &"dunes"


static func _plateau(p: Vector2, center: Vector2, radius: float, blend: float) -> float:
	return smoothstep(radius + blend, radius, p.distance_to(center))


static func _falloff(p: Vector2, center: Vector2, radius: float) -> float:
	return smoothstep(radius, radius * 0.3, p.distance_to(center))
