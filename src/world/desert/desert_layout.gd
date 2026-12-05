class_name DesertLayout
extends RefCounted
## 2지역 「세디아」(사막)의 배치와 지형 규칙. 1지역 늪턱 구렁의 포탈로 들어온다.
## 좌표는 지도 중심이 원점, -Z가 북쪽, 단위는 m. 물은 없다. 가장자리는 높은 모래 둔덕이 막는다.
## - 남서 「세디아 관문」: 도착 지점과 거점(휴식·부활·저장), 퍼시 외곽권으로 돌아가는 포탈
## - 가운데 「모래 언덕 바다」, 남동 「선인장 골짜기」, 북서 「바위 탁자 대지」, 북동 「무너진 신전」,
##   동쪽 「울리는 모래밭」, 북쪽 끝 보스 전장 「스핑크스의 뜰」(직전 거점은 뜰 남쪽)
## 사막에 서 있는 선인장은 장식이 하나도 없다. 보이는 선인장은 모두 몬스터다(ENCOUNTERS의 선인장 무리).

const HALF_SIZE := 160.0
const SEED := 4417

## 주요 장소(x, z)
const GATE := Vector2(-112, 108)              # 세디아 관문(도착 지점·첫 거점·돌아가는 포탈)
const DUNE_SEA := Vector2(-6, 40)             # 모래 언덕 바다
const CACTUS_VALLEY := Vector2(82, 92)        # 선인장 골짜기
const MESAS := Vector2(-98, -42)              # 바위 탁자 대지
const RUINS := Vector2(58, -38)               # 무너진 신전(밤에 미라가 깨어난다)
const WORM_FLATS := Vector2(118, 8)           # 울리는 모래밭(모래굴 벌레)
const SPHINX_CENTER := Vector2(-4, -114)      # 스핑크스의 뜰(보스 전장)
const SPHINX_RADIUS := 24.0                   # 뜰 바닥(평평한 돌바닥) 반경
const SPHINX_REST := Vector2(-4, -70)         # 보스전 직전 거점
const GATE_HEIGHT := 2.2
const SPHINX_FLOOR := 1.0
const RUINS_HEIGHT := 3.2

## 지역 안의 장소 이름(발견 알림·지도)
const AREAS := {
	&"sedia_gate": "세디아 관문",
	&"dune_sea": "모래 언덕 바다",
	&"cactus_valley": "선인장 골짜기",
	&"mesa_plateau": "바위 탁자 대지",
	&"sunken_temple": "무너진 신전",
	&"singing_sands": "울리는 모래밭",
	&"sphinx_court": "스핑크스의 뜰",
}
const AREA_LABELS := {
	&"sedia_gate": GATE, &"dune_sea": DUNE_SEA, &"cactus_valley": CACTUS_VALLEY, &"mesa_plateau": MESAS,
	&"sunken_temple": RUINS, &"singing_sands": WORM_FLATS, &"sphinx_court": SPHINX_CENTER,
}

## 관문에서 스핑크스의 뜰까지 이어지는 다져진 모랫길(돌 조각이 박혀 있다)
const PATH: Array[Vector2] = [
	Vector2(-112, 108), Vector2(-86, 84), Vector2(-52, 62), Vector2(-24, 30), Vector2(-10, -6),
	Vector2(-4, -40), Vector2(-4, -70), Vector2(-4, -90),
]
const PATH_HALF_WIDTH := 2.6

## 바위 탁자(꼭대기가 평평한 사암 기둥): [x, z, 반지름, 높이]
const MESA_ROCKS := [
	[-118, -58, 11.0, 9.0], [-84, -66, 8.0, 7.0], [-104, -20, 9.0, 8.5], [-70, -30, 6.0, 5.5],
	[-132, -8, 7.0, 10.0], [30, 118, 7.0, 6.0], [128, 70, 8.0, 7.5],
]

## 야외 무리: [x, z, 구성, 설정] (FieldLayout.ENCOUNTERS와 같은 형식)
## 선인장 괴물은 혼자 서 있는 선인장처럼 보이게 한 마리씩 둔다(spread 0).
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
	[82, 92, [[&"cactus_giant", 1]], {}],
	[68, 104, [[&"needle_cactus", 1]], {}],
	[96, 108, [[&"needle_cactus", 1]], {}],
	[94, 78, [[&"barrel_cactus", 1]], {}],
	[70, 80, [[&"needle_cactus", 1]], {}],
	[60, 94, [[&"barrel_cactus", 1]], {}],
	[104, 94, [[&"barrel_cactus", 1]], {}],
	[84, 120, [[&"needle_cactus", 1]], {}],
	[50, 116, [[&"needle_cactus", 1]], {}],
	# 바위 탁자 대지(Lv 11~12): 바위 그늘의 독전갈
	[-96, -40, [[&"venom_scorpion", 2]], {"spread": 3.0}],
	[-80, -50, [[&"venom_scorpion", 1]], {}],
	[-118, -34, [[&"venom_scorpion", 2]], {"spread": 3.0}],
	[-64, -12, [[&"needle_cactus", 1]], {}],
	[-112, 18, [[&"venom_scorpion", 1], [&"needle_cactus", 1]], {"spread": 4.0}],
	# 무너진 신전(Lv 12~13): 습힝킁승, 밤에는 붕대 미라
	[58, -38, [[&"baby_sphinx", 1]], {}],
	[40, -52, [[&"bandage_mummy", 2]], {"cond": "night", "spread": 3.0}],
	[74, -26, [[&"bandage_mummy", 1]], {"cond": "night"}],
	[46, -20, [[&"venom_scorpion", 1]], {}],
	[30, -66, [[&"baby_sphinx", 1]], {}],
	[78, -56, [[&"cactus_giant", 1]], {}],
	# 울리는 모래밭(Lv 12): 모래 속의 모래굴 벌레
	[118, 8, [[&"sand_worm", 1]], {}],
	[104, -18, [[&"sand_worm", 1]], {}],
	[132, 34, [[&"sand_worm", 1]], {}],
	[96, 30, [[&"needle_cactus", 1]], {}],
	# 북쪽 길목(Lv 12~13): 뜰로 가는 길
	[-26, -48, [[&"barrel_cactus", 1]], {}],
	[16, -54, [[&"needle_cactus", 1]], {}],
	[-40, -80, [[&"dune_vulture", 2]], {"spread": 6.0}],
	[24, -88, [[&"venom_scorpion", 1]], {}],
]

var _n_dune: FastNoiseLite
var _n_detail: FastNoiseLite
var _n_col: FastNoiseLite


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


## 지면 높이
func height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	# 모래 언덕: 바람(북동→남서)에 비스듬히 늘어선 능선. 바람 맞는 쪽은 완만하고 그늘진 쪽은 가파르다.
	var warp := _n_dune.get_noise_2d(x, z)
	var u := x * 0.82 + z * 0.57 + warp * 46.0
	var phase := fposmod(u / 38.0, 1.0)
	var ridge := smoothstep(0.0, 0.72, phase) * smoothstep(1.0, 0.8, phase)
	var amp := 3.0 + 2.8 * (_n_dune.get_noise_2d(x * 0.6 + 90.0, z * 0.6) * 0.5 + 0.5)
	var h := 2.0 + ridge * amp + _n_detail.get_noise_2d(x, z) * 0.7
	# 다져진 길은 낮고 고르게
	var road := smoothstep(PATH_HALF_WIDTH + 6.0, PATH_HALF_WIDTH, distance_to_path(p))
	h = lerpf(h, 2.0 + _n_detail.get_noise_2d(x, z) * 0.25, road * 0.75)
	# 평평한 자리: 관문, 신전, 울리는 모래밭(얕게), 보스전 직전 거점
	h = lerpf(h, GATE_HEIGHT, _plateau(p, GATE, 16.0, 12.0))
	h = lerpf(h, RUINS_HEIGHT, _plateau(p, RUINS, 22.0, 12.0))
	h = lerpf(h, 1.6 + _n_detail.get_noise_2d(x, z) * 0.3, _plateau(p, WORM_FLATS, 26.0, 14.0))
	h = lerpf(h, 2.0, _plateau(p, SPHINX_REST, 8.0, 8.0))
	# 스핑크스의 뜰: 둘레보다 낮은 둥근 돌바닥, 가장자리에 둔덕
	var dc := p.distance_to(SPHINX_CENTER)
	h = lerpf(h, SPHINX_FLOOR, _plateau(p, SPHINX_CENTER, SPHINX_RADIUS, 10.0))
	h += smoothstep(SPHINX_RADIUS + 3.0, SPHINX_RADIUS + 9.0, dc) * smoothstep(SPHINX_RADIUS + 18.0, SPHINX_RADIUS + 9.0, dc) * 2.2
	# 바위 탁자: 꼭대기가 평평하고 옆이 가파른 사암 기둥
	for m: Array in MESA_ROCKS:
		var c := Vector2(float(m[0]), float(m[1]))
		var r := float(m[2]) * (1.0 + 0.12 * _n_detail.get_noise_2d(x * 2.0, z * 2.0))
		var t := smoothstep(r + 2.2, r, p.distance_to(c))
		h = maxf(h, lerpf(h, float(m[3]) + 2.0, t))
	# 가장자리: 높은 모래 둔덕이 막는다
	var e := maxf(absf(x), absf(z))
	if e > 132.0:
		h += pow(e - 132.0, 2.0) * 0.05
	return h


## 지표 바탕색(모래빛, 골짜기는 붉고 신전 둘레는 옅다)
func ground_color(p: Vector2, h: float) -> Color:
	var v := _n_col.get_noise_2d(p.x, p.y) * 0.5 + 0.5
	var sand := Color(0.84, 0.68, 0.45).lerp(Color(0.9, 0.76, 0.52), v)
	# 골짜기 바닥과 바위 둘레는 붉은빛
	sand = sand.lerp(Color(0.78, 0.55, 0.36), _falloff(p, CACTUS_VALLEY, 60.0) * 0.45)
	sand = sand.lerp(Color(0.74, 0.56, 0.4), _falloff(p, MESAS, 70.0) * 0.4)
	sand = sand.lerp(Color(0.9, 0.82, 0.64), _falloff(p, RUINS, 40.0) * 0.4)
	# 언덕 골은 살짝 짙다
	sand = sand.darkened(clampf((3.5 - h) * 0.03, 0.0, 0.08))
	var road := smoothstep(PATH_HALF_WIDTH + 0.8, PATH_HALF_WIDTH - 0.6, distance_to_path(p))
	return sand.lerp(Color(0.66, 0.54, 0.4), road * 0.75)


## 지표 종류 비율: r 다져진 길·돌바닥, g 젖음(없음), b 자갈, a 고운 모래
func ground_weights(p: Vector2, _h: float) -> Color:
	var road := smoothstep(PATH_HALF_WIDTH + 1.2, PATH_HALF_WIDTH - 0.8, distance_to_path(p))
	var paved := _plateau(p, SPHINX_CENTER, SPHINX_RADIUS - 1.0, 2.0)
	road = maxf(road, paved)
	road = maxf(road, _plateau(p, GATE, 9.0, 4.0) * 0.6)
	road = maxf(road, _plateau(p, RUINS, 16.0, 6.0) * 0.55)
	var gravel := clampf(_falloff(p, MESAS, 55.0) * 0.6 + _falloff(p, CACTUS_VALLEY, 40.0) * 0.3, 0.0, 1.0) * (1.0 - road)
	return Color(road, 0.0, gravel, 1.0 - road)


## 길까지의 거리
func distance_to_path(p: Vector2) -> float:
	var best := INF
	for i in PATH.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, PATH[i], PATH[i + 1])
		best = minf(best, p.distance_to(q))
	return best


static func _plateau(p: Vector2, center: Vector2, radius: float, blend: float) -> float:
	return smoothstep(radius + blend, radius, p.distance_to(center))


static func _falloff(p: Vector2, center: Vector2, radius: float) -> float:
	return smoothstep(radius, radius * 0.3, p.distance_to(center))
