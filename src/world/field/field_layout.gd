class_name FieldLayout
extends RefCounted
## 퍼시 외곽권(기획서 §12 지역 1: 시작 숲, 첫 마을, 기본 시스템 학습)의 배치와 지형 규칙.
## 좌표는 지도 중심이 원점, -Z가 북쪽, 단위는 m. 물 높이는 0이다.
## 지형 높이·식생 밀도·지표 색을 한곳에서 계산해 지형 메시, 충돌, 식생 배치가 서로 어긋나지 않게 한다.
##
## 크기: 0.5까지의 지도(512m)를 넓이 8배로 키웠다(한 변 1,440m). 장소 사이 거리는 "기준 좌표 × SCALE"로 정하고,
## 장소 자체의 크기(마을·보스 전장·거점·연못)는 그대로 둔다. 넓어진 땅에는 언덕·작은 연못·바위 지대·갈대 호수·
## 새 길과 이정표·보급 비콘이 들어간다. 배율을 바꾸려면 SCALE만 고치면 된다(새로 넣은 장소는 m 좌표다).
## 여러 스레드에서 지형을 함께 계산하므로, 만든 뒤에는 상태를 바꾸지 않는다(읽기만 한다).

## 0.5 지도 → 지금 지도의 배율(한 변 2.81배, 넓이 7.9배)
const SCALE := 2.8125
const HALF_SIZE := 256.0 * SCALE
const WATER_LEVEL := 0.0
const SEED := 7031

## 주요 장소(x, z): 기준 좌표(0.5 지도) × SCALE
const DROP_SITE := Vector2(-182, 28) * SCALE          # 강하선 잔해(새 게임 시작 지점, 첫 안전 거점)
const TOWN_CENTER := Vector2(150, 136) * SCALE        # 퍼시 마을
const TOWN_RADIUS := 46.0
const TOWN_HEIGHT := 11.0
const TOWN_GATE := TOWN_CENTER + Vector2(-46, 0)      # 서쪽 정문(마을 크기는 그대로라 마을 가운데에서 잰다)
const OLD_TREE := Vector2(12, -34) * SCALE            # 고목(랜드마크)
const WATCHTOWER := Vector2(78, -58) * SCALE          # 무너진 감시탑(전망 지점)
const CAMP := Vector2(46, -138) * SCALE               # 북쪽 야영지(안전 거점)
const SHADE_CENTER := Vector2(-72, -140) * SCALE      # 그늘 숲(짙은 숲, 밤에 은갈기 늑대가 나온다)
const SHADE_RADIUS := 96.0 * SCALE                    # 숲은 넓이에 맞게 넓어진다
const POND_CENTER := Vector2(-150, 172) * SCALE       # 남서 늪 연못
const POND_RADIUS := 25.0
const MEADOW_CENTER := Vector2(150, -104) * SCALE     # 북동 초원 언덕
const MEADOW_RADIUS := 78.0 * SCALE
const BRIDGE := Vector2(-24, 52) * SCALE              # 강을 건너는 나무다리
const MAW_CENTER := Vector2(-196, 208) * SCALE        # 늪턱 구렁(1지역 보스 전장): 남서 늪 끝의 물에 잠긴 구덩이
const MAW_RADIUS := 19.0                              # 물에 잠긴 평평한 바닥 반경
const MAW_BLEND := 12.0                               # 바닥에서 둘레 지형까지 이어지는 비탈 폭
const MAW_FLOOR := -0.4                               # 바닥 높이(물 높이보다 낮아 얕은 물이 고인다)
const MAW_REST := MAW_CENTER + Vector2(40, 2)         # 보스전 직전 거점(구렁 동쪽 둔덕)

## 넓어진 땅의 새 장소(m 좌표)
const STONE_HILLS := Vector2(610, 30)                 # 흰돌 구릉: 동쪽 바위 지대
const STONE_RADIUS := 130.0
const REED_LAKE := Vector2(560, 600)                  # 갈대 호수: 남동쪽의 얕은 호수
const REED_LAKE_RADIUS := 44.0
const REED_LAKE_DEPTH := 1.5
const WIND_HILL := Vector2(-585, -175)                # 바람 언덕: 서쪽의 높은 언덕(전망 지점)
const WIND_HILL_RADIUS := 72.0
const WIND_HILL_HEIGHT := 15.0
const CAVE_MOUTH := Vector2(-196, -172) * SCALE       # 동굴 어귀: 북서 능선 기슭(박쥐와 거미)
const GOBLIN_CAMP := Vector2(40, 200) * SCALE         # 남쪽 고블린 야영지
const GOBLIN_CAMP_RADIUS := 26.0

## 보급 비콘(공명 이동 거점): id → (x, z). 강하 지점·야영지·여관·구렁 앞은 원래 자리에 따로 있다.
const BEACONS := {
	&"bridge": BRIDGE + Vector2(30, 14),
	&"meadow": Vector2(352, -214),
	&"stone_hills": STONE_HILLS + Vector2(-24, 22),
	&"reed_lake": REED_LAKE + Vector2(-58, -30),
	&"wind_hill": WIND_HILL + Vector2(6, 2),
}

## 강하선 잔해 → 다리 → 퍼시 정문으로 이어지는 흙길
const ROAD: Array[Vector2] = [
	Vector2(-176, 30) * SCALE, Vector2(-163, 35) * SCALE, Vector2(-150, 38) * SCALE, Vector2(-131, 40) * SCALE,
	Vector2(-112, 46) * SCALE, Vector2(-92, 52) * SCALE, Vector2(-70, 54) * SCALE, Vector2(-54, 55) * SCALE,
	Vector2(-38, 53) * SCALE, Vector2(-24, 52) * SCALE, Vector2(-10, 51) * SCALE, Vector2(7, 56) * SCALE,
	Vector2(24, 64) * SCALE, Vector2(42, 73) * SCALE, Vector2(58, 88) * SCALE, Vector2(70, 101) * SCALE,
	Vector2(84, 116) * SCALE, Vector2(300, 352), Vector2(340, 374), TOWN_GATE, TOWN_CENTER,
]
## 퍼시에서 북쪽 야영지로 가는 샛길(감시탑 언덕 옆을 지난다)
const TRAIL: Array[Vector2] = [
	Vector2(58, 88) * SCALE, Vector2(63, 62) * SCALE, Vector2(66, 40) * SCALE, Vector2(70, 17) * SCALE,
	Vector2(70, -6) * SCALE, Vector2(66, -33) * SCALE, Vector2(62, -60) * SCALE, Vector2(55, -82) * SCALE,
	Vector2(52, -104) * SCALE, Vector2(48, -121) * SCALE, CAMP,
]
## 샛길에서 동쪽 흰돌 구릉으로 가는 길
const EAST_ROAD: Array[Vector2] = [
	Vector2(66, 40) * SCALE, Vector2(250, 98), Vector2(318, 80), Vector2(390, 74), Vector2(452, 58),
	Vector2(520, 50), STONE_HILLS + Vector2(-24, 10),
]
## 흰돌 구릉에서 북동 초원으로 올라가는 길
const MEADOW_PATH: Array[Vector2] = [
	STONE_HILLS + Vector2(-24, 10), Vector2(560, -40), Vector2(512, -112), Vector2(462, -170), Vector2(400, -214),
	Vector2(352, -214), Vector2(300, -190), Vector2(62, -60) * SCALE,
]
## 다리 동쪽에서 남쪽 고블린 야영지를 지나 갈대 호수로 가는 길
const SOUTH_ROAD: Array[Vector2] = [
	Vector2(24, 64) * SCALE, Vector2(74, 232), Vector2(62, 300), Vector2(50, 370), Vector2(66, 440),
	Vector2(104, 498), Vector2(170, 520), Vector2(250, 548), Vector2(330, 574), Vector2(410, 584),
	REED_LAKE + Vector2(-58, -30),
]
## 강하 지점에서 북쪽으로 바람 언덕을 지나 동굴 어귀로 가는 길
const WEST_PATH: Array[Vector2] = [
	Vector2(-176, 30) * SCALE, Vector2(-520, 28), Vector2(-540, -40), Vector2(-560, -110), WIND_HILL + Vector2(14, 0),
	Vector2(-575, -250), Vector2(-566, -330), Vector2(-556, -410), CAVE_MOUTH + Vector2(20, 30),
]
## 길 목록(흙길로 다져진다)
const PATHS: Array = [ROAD, TRAIL, EAST_ROAD, MEADOW_PATH, SOUTH_ROAD, WEST_PATH]
## 갈림길 이정표: [x, z, [표시할 장소 id...]]
const SIGNPOSTS := [
	[Vector2(58, 88) * SCALE + Vector2(6, -8), [&"percy", &"camp", &"drop_site"]],
	[Vector2(66, 40) * SCALE + Vector2(8, 6), [&"camp", &"stone_hills", &"percy"]],
	[Vector2(24, 64) * SCALE + Vector2(6, 9), [&"goblin_camp", &"percy", &"drop_site"]],
	[Vector2(-176, 30) * SCALE + Vector2(-6, -10), [&"wind_hill", &"percy"]],
	[STONE_HILLS + Vector2(-34, 2), [&"meadow", &"percy"]],
	[Vector2(62, -60) * SCALE + Vector2(-8, 4), [&"meadow", &"camp", &"percy"]],
]

## 북쪽 산에서 남쪽으로 흐르는 강(얕아서 걸어서 건널 수 있다). 굽이를 넣어 넓어진 땅에서도 곧게 뻗지 않는다.
const RIVER: Array[Vector2] = [
	Vector2(-44, -262) * SCALE, Vector2(-150, -640), Vector2(-58, -190) * SCALE, Vector2(-128, -440),
	Vector2(-34, -118) * SCALE, Vector2(-118, -230), Vector2(-48, -44) * SCALE, Vector2(-96, 20),
	Vector2(-24, 52) * SCALE, Vector2(-98, 250), Vector2(-40, 120) * SCALE, Vector2(-70, 440),
	Vector2(-14, 190) * SCALE, Vector2(-62, 640), Vector2(-28, 262) * SCALE,
]
## 작은 연못(x, z, 반지름): 넓어진 들판의 쉼표
const PONDS := [
	[Vector2(252, -486), 15.0], [Vector2(-330, -70), 12.0], [Vector2(292, 178), 13.0], [Vector2(-262, 338), 16.0],
	[Vector2(486, -40), 11.0], [Vector2(-420, -300), 13.0], [Vector2(170, 660), 14.0],
]
## 크게 솟은 언덕(x, z, 반지름, 높이). 바람 언덕과 흰돌 구릉, 구렁 뒤 둔덕, 동북 고원.
const HILLS := [
	[WIND_HILL, WIND_HILL_RADIUS, WIND_HILL_HEIGHT],
	[MAW_CENTER + Vector2(-46, 40), 62.0, 13.0],
	[STONE_HILLS + Vector2(-10, -24), 58.0, 9.0], [STONE_HILLS + Vector2(48, 50), 46.0, 7.5],
	[STONE_HILLS + Vector2(-58, 70), 40.0, 6.0], [Vector2(570, -470), 96.0, 12.0],
	[Vector2(-250, 610), 74.0, 8.0], [Vector2(300, -40), 52.0, 6.0], [Vector2(-360, 150), 58.0, 6.5],
]

## 야외 무리: [x, z, 구성, 설정]. 구성은 [[종 id, 수], [종 id, 수, "night"|"day"], ...].
## 좌표는 기준 좌표(× SCALE). 설정에 "at": 장소 id가 있으면 그 장소에서 떨어진 m 거리다(장소 크기는 그대로라서).
## 설정: ambush(매복), spread(배치 반경), cond(무리 전체가 "night"/"day"에만),
## drop(바닥을 찾는 높이: 탑 위에 세울 때), perch(높은 자리 반경: 저격수가 탑 위 가장자리를 지킨다).
## 시작 지점에서 멀어질수록 위험해진다(기획서 §4.3, §5.1). 지역마다 어울리는 종이 산다(§12, §14.5).
## 넓어진 땅의 나머지 무리는 generated_encounters()가 구역별 표에서 고른다(같은 시드로 늘 같다).
const ENCOUNTERS := [
	# 경계 숲(강하 지점 둘레, Lv 1~4): 살인토끼 매복, 뿔토끼, 밤에는 연쇄살인범토끼와 늑대
	[-128, 62, [[&"killer_rabbit", 3], [&"serial_rabbit", 1, "night"]], {"ambush": true}],
	[-150, 100, [[&"killer_rabbit", 3]], {"ambush": true}],
	[-84, 22, [[&"killer_rabbit", 4], [&"serial_rabbit", 1, "night"]], {"ambush": true}],
	[-160, -10, [[&"horn_rabbit", 2]], {}],
	[-110, 112, [[&"killer_rabbit", 2], [&"horn_rabbit", 1]], {"ambush": true}],
	[-205, 72, [[&"killer_rabbit", 3]], {"ambush": true}],
	[-60, 92, [[&"thorn_boar", 1]], {}],
	[-98, -22, [[&"ash_wolf", 3]], {"cond": "night"}],
	# 가운데(고목 언덕·다리 둘레, Lv 1~5)
	[14, 26, [[&"killer_rabbit", 4]], {"ambush": true}],
	[42, -12, [[&"horn_rabbit", 2]], {}],
	[-8, -62, [[&"thorn_boar", 2]], {}],
	[30, 94, [[&"goblin_scout", 1], [&"goblin_brute", 1], [&"goblin_thrower", 1]], {"spread": 3.5}],
	[72, 58, [[&"killer_rabbit", 3]], {"ambush": true}],
	[102, 18, [[&"ash_wolf", 3]], {}],
	[-32, 118, [[&"bog_toad", 1], [&"killer_rabbit", 2]], {"ambush": true}],
	# 무너진 감시탑의 고블린 초소(Lv 2~13): 탑 위의 외눈 저격수
	[0, 0, [[&"oneeye_sniper", 1]], {"at": &"watchtower", "spread": 0.0, "drop": 12.0, "perch": 2.55}],
	[14, 14, [[&"goblin_gunner", 2], [&"goblin_brute", 1], [&"goblin_shaman", 1]], {"at": &"watchtower", "spread": 3.5}],
	[-18, -22, [[&"goblin_scout", 1], [&"goblin_thrower", 1]], {"at": &"watchtower", "spread": 3.0}],
	# 남쪽 고블린 야영지(Lv 2~12): 두목과 무리
	[0, 0, [[&"goblin_chief", 1], [&"goblin_brute", 2], [&"goblin_shaman", 1]], {"at": &"goblin_camp", "spread": 4.0}],
	[22, -16, [[&"goblin_gunner", 2], [&"goblin_thrower", 1]], {"at": &"goblin_camp", "spread": 3.5}],
	[-22, 16, [[&"goblin_brute", 1], [&"goblin_scout", 2]], {"at": &"goblin_camp", "spread": 3.5}],
	[-36, -32, [[&"goblin_scout", 1], [&"goblin_gunner", 1]], {"at": &"goblin_camp", "spread": 3.0}],
	[38, 26, [[&"goblin_thrower", 2], [&"goblin_brute", 1]], {"at": &"goblin_camp", "spread": 3.5}],
	# 북동 초원(Lv 2~14): 바위등 돌격수와 새끼, 멧돼지, 뿔토끼, 늑대 무리, 드문 황금뿔
	[150, -118, [[&"rock_charger", 1], [&"mossback_calf", 2]], {"spread": 5.0}],
	[190, -62, [[&"rock_charger", 1]], {}],
	[120, -150, [[&"rock_charger", 1], [&"mossback_calf", 1]], {"spread": 5.0}],
	[205, -152, [[&"goldhorn_charger", 1]], {"cond": "day"}],
	[130, -72, [[&"horn_rabbit", 3]], {}],
	[172, -28, [[&"thorn_boar", 2]], {}],
	[222, -100, [[&"thorn_boar", 1], [&"horn_rabbit", 2]], {}],
	[108, -108, [[&"ash_wolf", 4], [&"wolf_alpha", 1]], {"spread": 4.5}],
	[232, -202, [[&"ash_wolf", 3]], {}],
	# 북쪽 야영지 바깥
	[18, -182, [[&"killer_rabbit", 3]], {"ambush": true}],
	[82, -192, [[&"horn_rabbit", 2], [&"thorn_boar", 1]], {}],
	# 그늘 숲(Lv 6~11): 나무껍질 사마귀, 거미, 포자 모체, 밤의 늑대와 은갈기
	[-40, -112, [[&"bark_mantis", 1]], {}],
	[-102, -98, [[&"bark_mantis", 1]], {}],
	[-60, -182, [[&"cave_spider", 2]], {}],
	[-122, -162, [[&"spore_mother", 1], [&"bloat_pod", 3]], {"spread": 5.0}],
	[-20, -152, [[&"spore_spitter", 2], [&"bloat_pod", 2]], {"spread": 4.0}],
	[-88, -58, [[&"ash_wolf", 3]], {"cond": "night"}],
	[-132, -112, [[&"silvermane", 1]], {"cond": "night"}],
	[-30, -204, [[&"bark_mantis", 1], [&"cave_spider", 1]], {}],
	[-112, -204, [[&"cave_spider", 3]], {}],
	[-152, -60, [[&"thorn_boar", 2]], {}],
	# 북서 동굴 어귀: 박쥐와 거미
	[0, 0, [[&"cave_bat", 5]], {"at": &"cave_mouth", "spread": 3.0}],
	[-18, 32, [[&"cave_spider", 2]], {"at": &"cave_mouth"}],
	[14, -30, [[&"cave_bat", 4], [&"cave_spider", 1]], {"at": &"cave_mouth", "spread": 3.0}],
	# 남서 늪 연못: 포자 사수, 부푼 포자낭, 늪 두꺼비
	[22, -22, [[&"spore_spitter", 2]], {"at": &"pond"}],
	[4, 34, [[&"spore_spitter", 2], [&"bloat_pod", 2]], {"at": &"pond", "spread": 4.0}],
	[0, -34, [[&"bog_toad", 2]], {"at": &"pond"}],
	[-38, -12, [[&"bog_toad", 1], [&"bloat_pod", 2]], {"at": &"pond", "spread": 3.5}],
	[32, 26, [[&"bog_toad", 1]], {"at": &"pond"}],
	# 강가와 남쪽
	[-46, 2, [[&"bog_toad", 1]], {}],
	[-22, 232, [[&"bog_toad", 1], [&"thorn_boar", 1]], {}],
	[-96, -150, [[&"killer_rabbit", 4]], {"ambush": true}],
	# 동쪽(퍼시 둘레 바깥)
	[204, 60, [[&"horn_rabbit", 2]], {}],
	[232, 4, [[&"thorn_boar", 1], [&"ash_wolf", 2]], {}],
	[212, 232, [[&"ash_wolf", 3]], {}],
	[122, 232, [[&"killer_rabbit", 3]], {"ambush": true}],
]

## 구역별 무리 표(넓어진 땅을 채운다): 구역 → [[구성, 설정, 무게, 최소 위험도], ...]
## 위험도(0..1)는 강하 지점에서 멀수록 커진다. 희귀 종은 넣지 않는다(손으로 둔 자리에만 산다).
const ZONE_TABLES := {
	&"border": [
		[[[&"killer_rabbit", 3]], {"ambush": true}, 3.0, 0.0],
		[[[&"killer_rabbit", 2], [&"horn_rabbit", 1]], {"ambush": true}, 2.0, 0.0],
		[[[&"horn_rabbit", 2]], {}, 2.0, 0.0],
		[[[&"thorn_boar", 1]], {}, 1.5, 0.0],
		[[[&"thorn_boar", 2]], {}, 1.0, 0.3],
		[[[&"ash_wolf", 3]], {"cond": "night"}, 1.0, 0.2],
		[[[&"goblin_scout", 1], [&"goblin_thrower", 1]], {"spread": 3.0}, 1.0, 0.35],
	],
	&"river": [
		[[[&"bog_toad", 1]], {}, 2.0, 0.0],
		[[[&"bog_toad", 1], [&"killer_rabbit", 2]], {"ambush": true}, 2.0, 0.0],
		[[[&"bog_toad", 2]], {}, 1.5, 0.25],
		[[[&"thorn_boar", 1], [&"bog_toad", 1]], {}, 1.0, 0.3],
	],
	&"shade": [
		[[[&"bark_mantis", 1]], {}, 2.5, 0.0],
		[[[&"cave_spider", 2]], {}, 2.0, 0.0],
		[[[&"spore_spitter", 2], [&"bloat_pod", 2]], {"spread": 4.0}, 1.5, 0.0],
		[[[&"bark_mantis", 1], [&"cave_spider", 1]], {}, 1.5, 0.3],
		[[[&"cave_spider", 3]], {}, 1.0, 0.35],
		[[[&"ash_wolf", 3]], {"cond": "night"}, 1.2, 0.0],
		[[[&"spore_mother", 1], [&"bloat_pod", 3]], {"spread": 5.0}, 0.35, 0.5],
	],
	&"meadow": [
		[[[&"rock_charger", 1], [&"mossback_calf", 2]], {"spread": 5.0}, 1.5, 0.0],
		[[[&"rock_charger", 1]], {}, 1.0, 0.0],
		[[[&"horn_rabbit", 3]], {}, 2.0, 0.0],
		[[[&"thorn_boar", 2]], {}, 1.5, 0.0],
		[[[&"ash_wolf", 3]], {}, 1.5, 0.0],
		[[[&"ash_wolf", 4], [&"wolf_alpha", 1]], {"spread": 4.5}, 0.6, 0.55],
		[[[&"mossback_calf", 3]], {"spread": 4.0}, 1.0, 0.0],
	],
	&"stone": [
		[[[&"rock_charger", 1]], {}, 1.5, 0.0],
		[[[&"rock_charger", 1], [&"mossback_calf", 1]], {"spread": 5.0}, 1.5, 0.0],
		[[[&"goblin_scout", 1], [&"goblin_thrower", 1]], {"spread": 3.0}, 1.5, 0.0],
		[[[&"goblin_gunner", 2], [&"goblin_brute", 1]], {"spread": 3.5}, 1.0, 0.5],
		[[[&"thorn_boar", 2]], {}, 1.5, 0.0],
		[[[&"ash_wolf", 3]], {}, 1.0, 0.0],
		[[[&"horn_rabbit", 2], [&"thorn_boar", 1]], {}, 1.0, 0.0],
	],
	&"east": [
		[[[&"horn_rabbit", 2]], {}, 2.0, 0.0],
		[[[&"killer_rabbit", 3]], {"ambush": true}, 2.0, 0.0],
		[[[&"thorn_boar", 1], [&"ash_wolf", 2]], {}, 1.5, 0.0],
		[[[&"ash_wolf", 3]], {}, 1.2, 0.0],
		[[[&"goblin_scout", 1], [&"goblin_gunner", 1]], {"spread": 3.0}, 1.2, 0.0],
		[[[&"thorn_boar", 2]], {}, 1.0, 0.0],
	],
	&"goblin": [
		[[[&"goblin_scout", 1], [&"goblin_gunner", 1]], {"spread": 3.0}, 2.0, 0.0],
		[[[&"goblin_brute", 1], [&"goblin_scout", 2]], {"spread": 3.5}, 1.5, 0.0],
		[[[&"goblin_thrower", 2], [&"goblin_brute", 1]], {"spread": 3.5}, 1.5, 0.0],
		[[[&"goblin_gunner", 2], [&"goblin_shaman", 1]], {"spread": 3.5}, 1.0, 0.0],
	],
	&"swamp": [
		[[[&"spore_spitter", 2]], {}, 2.0, 0.0],
		[[[&"bog_toad", 2]], {}, 2.0, 0.0],
		[[[&"bog_toad", 1], [&"bloat_pod", 2]], {"spread": 3.5}, 1.5, 0.0],
		[[[&"spore_spitter", 2], [&"bloat_pod", 2]], {"spread": 4.0}, 1.2, 0.0],
	],
	&"cave": [
		[[[&"cave_bat", 4]], {"spread": 3.0}, 2.0, 0.0],
		[[[&"cave_spider", 2]], {}, 2.0, 0.0],
		[[[&"cave_bat", 3], [&"cave_spider", 1]], {"spread": 3.0}, 1.5, 0.0],
	],
	&"north": [
		[[[&"killer_rabbit", 3]], {"ambush": true}, 2.0, 0.0],
		[[[&"horn_rabbit", 2], [&"thorn_boar", 1]], {}, 1.5, 0.0],
		[[[&"ash_wolf", 3]], {}, 1.5, 0.0],
		[[[&"thorn_boar", 2]], {}, 1.0, 0.0],
		[[[&"bark_mantis", 1]], {}, 0.8, 0.3],
	],
}
## 만든 무리 사이의 간격(격자 칸, m)
const GENERATED_SPACING := 46.0

const ROAD_HALF_WIDTH := 2.6
const RIVER_HALF_WIDTH := 5.0
const RIVER_DEPTH := 0.85
const POND_DEPTH := 1.1
## 가장자리 산의 폭(보이지 않는 벽 대신 지형으로 지역을 닫는다)
const EDGE_BAND := 80.0

var _n_base := FastNoiseLite.new()
var _n_mid := FastNoiseLite.new()
var _n_detail := FastNoiseLite.new()
var _n_biome := FastNoiseLite.new()
var _n_roll := FastNoiseLite.new()
var _n_rock := FastNoiseLite.new()
var _paths: PolylineIndex
var _river: PolylineIndex
## 부드럽게 이은 길·강(PATHS·RIVER의 점을 지나는 곡선)
var _path_lines: Array = []
var _river_line: Array[Vector2] = []
var _drop_level: float
var _camp_level: float
var _goblin_level: float
## 지형 특징을 빠르게 찾는 표(스레드마다 따로 만든 인스턴스가 공유 참조 없이 읽는다)
var _hills := PackedVector3Array()        # (x, z, 반지름)
var _hill_heights := PackedFloat32Array()
var _ponds := PackedVector3Array()        # (x, z, 반지름): 늪 연못·작은 연못·갈대 호수
var _pond_depths := PackedFloat32Array()
var _beacons := PackedVector2Array()
var _beacon_levels := PackedFloat32Array()
## 32m 칸마다 가까운 특징 표시(F_*). 대부분의 칸은 0이라 특징 계산을 건너뛴다.
var _flags := PackedByteArray()
var _flag_n: int = 0

const FLAG_CELL := 32.0
const F_HILL := 1
const F_POND := 2
const F_BEACON := 4
const F_PLACE := 8
const F_STONE := 16
const F_MEADOW := 32
const F_SHADE := 64
const F_MAW := 128


func _init() -> void:
	for n: FastNoiseLite in [_n_base, _n_mid, _n_detail, _n_biome, _n_roll, _n_rock]:
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n_base.seed = SEED
	_n_base.frequency = 0.0042
	_n_base.fractal_octaves = 3
	_n_mid.seed = SEED + 1
	_n_mid.frequency = 0.016
	_n_mid.fractal_octaves = 2
	_n_detail.seed = SEED + 2
	_n_detail.frequency = 0.07
	_n_detail.fractal_type = FastNoiseLite.FRACTAL_NONE
	_n_biome.seed = SEED + 3
	_n_biome.frequency = 0.02
	_n_biome.fractal_octaves = 2
	# 넓어진 땅의 큰 굴곡(수백 m 크기의 언덕과 골짜기)
	_n_roll.seed = SEED + 4
	_n_roll.frequency = 0.0017
	_n_roll.fractal_octaves = 2
	# 바위 지대 얼룩
	_n_rock.seed = SEED + 5
	_n_rock.frequency = 0.011
	_n_rock.fractal_octaves = 2
	for line: Array[Vector2] in PATHS:
		_path_lines.append(smooth_line(line))
	_river_line = smooth_line(RIVER)
	_paths = PolylineIndex.new(_path_lines, HALF_SIZE, 16.0)
	_river = PolylineIndex.new([_river_line], HALF_SIZE, 34.0)
	for hill: Array in HILLS:
		var c: Vector2 = hill[0]
		_hills.append(Vector3(c.x, c.y, float(hill[1])))
		_hill_heights.append(float(hill[2]))
	_ponds.append(Vector3(POND_CENTER.x, POND_CENTER.y, POND_RADIUS))
	_pond_depths.append(POND_DEPTH)
	for pond: Array in PONDS:
		var c: Vector2 = pond[0]
		_ponds.append(Vector3(c.x, c.y, float(pond[1])))
		_pond_depths.append(0.9)
	_ponds.append(Vector3(REED_LAKE.x, REED_LAKE.y, REED_LAKE_RADIUS))
	_pond_depths.append(REED_LAKE_DEPTH)
	_build_flags()
	_drop_level = _raw_height(DROP_SITE.x, DROP_SITE.y)
	_camp_level = _raw_height(CAMP.x, CAMP.y)
	_goblin_level = _raw_height(GOBLIN_CAMP.x, GOBLIN_CAMP.y)
	for id: StringName in BEACONS:
		var b: Vector2 = BEACONS[id]
		_beacons.append(b)
		_beacon_levels.append(maxf(_raw_height(b.x, b.y), 1.2))


func _build_flags() -> void:
	_flag_n = int(ceil(HALF_SIZE * 2.0 / FLAG_CELL))
	_flags.resize(_flag_n * _flag_n)
	_flags.fill(0)
	for i in _hills.size():
		_mark(Vector2(_hills[i].x, _hills[i].y), _hills[i].z, F_HILL)
	for i in _ponds.size():
		_mark(Vector2(_ponds[i].x, _ponds[i].y), maxf(_ponds[i].z * 1.6, _ponds[i].z + 15.0), F_POND)
	for id: StringName in BEACONS:
		_mark(BEACONS[id], 16.0, F_BEACON)
	_mark(TOWN_CENTER, 140.0, F_PLACE)
	_mark(DROP_SITE, 90.0, F_PLACE)
	_mark(CAMP, 22.0, F_PLACE)
	_mark(GOBLIN_CAMP, GOBLIN_CAMP_RADIUS + 16.0, F_PLACE)
	_mark(OLD_TREE, 24.0, F_PLACE)
	_mark(WATCHTOWER, 36.0, F_PLACE)
	_mark(WIND_HILL, 16.0, F_PLACE)
	_mark(CAVE_MOUTH + Vector2(0, -26), 24.0, F_PLACE)
	_mark(STONE_HILLS, STONE_RADIUS, F_STONE)
	_mark(MEADOW_CENTER, MEADOW_RADIUS + 110.0, F_MEADOW)
	_mark(SHADE_CENTER, SHADE_RADIUS + 140.0, F_SHADE)
	_mark(MAW_CENTER, MAW_RADIUS + MAW_BLEND + 8.0, F_MAW)


func _mark(center: Vector2, reach: float, flag: int) -> void:
	var r := reach + FLAG_CELL * 0.7072
	var x0 := clampi(int(floor((center.x - reach + HALF_SIZE) / FLAG_CELL)), 0, _flag_n - 1)
	var x1 := clampi(int(floor((center.x + reach + HALF_SIZE) / FLAG_CELL)), 0, _flag_n - 1)
	var z0 := clampi(int(floor((center.y - reach + HALF_SIZE) / FLAG_CELL)), 0, _flag_n - 1)
	var z1 := clampi(int(floor((center.y + reach + HALF_SIZE) / FLAG_CELL)), 0, _flag_n - 1)
	for iz in range(z0, z1 + 1):
		for ix in range(x0, x1 + 1):
			var cc := Vector2(-HALF_SIZE + (ix + 0.5) * FLAG_CELL, -HALF_SIZE + (iz + 0.5) * FLAG_CELL)
			if cc.distance_to(center) <= r:
				_flags[iz * _flag_n + ix] |= flag


func _flags_at(x: float, z: float) -> int:
	var ix := int((x + HALF_SIZE) / FLAG_CELL)
	var iz := int((z + HALF_SIZE) / FLAG_CELL)
	if ix < 0 or iz < 0 or ix >= _flag_n or iz >= _flag_n:
		return 0
	return _flags[iz * _flag_n + ix]


## 점들을 지나는 부드러운 곡선(구심 캣멀-롬)을 step m 간격의 꺾은선으로 돌려준다.
static func smooth_line(pts: Array[Vector2], step: float = 12.0) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var n := pts.size()
	if n < 3:
		out.assign(pts)
		return out
	for i in n - 1:
		var p1 := pts[i]
		var p2 := pts[i + 1]
		var p0 := pts[i - 1] if i > 0 else p1 * 2.0 - p2
		var p3 := pts[i + 2] if i + 2 < n else p2 * 2.0 - p1
		var k := maxi(1, int(ceil(p1.distance_to(p2) / step)))
		for j in k:
			out.append(_catmull_rom(p0, p1, p2, p3, float(j) / float(k)))
	out.append(pts[n - 1])
	return out


static func _catmull_rom(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t1 := sqrt(maxf(p0.distance_to(p1), 0.01))
	var t2 := t1 + sqrt(maxf(p1.distance_to(p2), 0.01))
	var t3 := t2 + sqrt(maxf(p2.distance_to(p3), 0.01))
	var tt := lerpf(t1, t2, t)
	var a1 := p0 * (t1 - tt) / t1 + p1 * tt / t1
	var a2 := p1 * (t2 - tt) / (t2 - t1) + p2 * (tt - t1) / (t2 - t1)
	var a3 := p2 * (t3 - tt) / (t3 - t2) + p3 * (tt - t2) / (t3 - t2)
	var b1 := a1 * (t2 - tt) / t2 + a2 * tt / t2
	var b2 := a2 * (t3 - tt) / (t3 - t1) + a3 * (tt - t1) / (t3 - t1)
	return b1 * (t2 - tt) / (t2 - t1) + b2 * (tt - t1) / (t2 - t1)


## 실제로 다져진 큰길(강하 지점 → 다리 → 퍼시)의 곡선
func road_line() -> Array[Vector2]:
	var out: Array[Vector2] = []
	out.assign(_path_lines[0])
	return out


## 다져진 길 전부의 곡선
func path_lines() -> Array:
	return _path_lines


func river_line() -> Array[Vector2]:
	return _river_line


## 장소 id의 자리(이정표·무리 배치에 쓴다). 모르면 Vector2.INF
static func place(id: StringName) -> Vector2:
	match id:
		&"drop_site": return DROP_SITE
		&"percy": return TOWN_GATE
		&"camp": return CAMP
		&"old_tree": return OLD_TREE
		&"watchtower": return WATCHTOWER
		&"shade_forest": return SHADE_CENTER
		&"meadow": return MEADOW_CENTER
		&"pond": return POND_CENTER
		&"maw_hollow": return MAW_CENTER
		&"river": return BRIDGE
		&"stone_hills": return STONE_HILLS
		&"reed_lake": return REED_LAKE
		&"wind_hill": return WIND_HILL
		&"cave_mouth": return CAVE_MOUTH
		&"goblin_camp": return GOBLIN_CAMP
	return Vector2.INF


# --- 지형 높이 ---

## 평평하게 다지기 전의 자연 지형
func _raw_height(x: float, z: float) -> float:
	return _raw_f(x, z, _flags_at(x, z))


func _raw_f(x: float, z: float, f: int) -> float:
	var h := 7.0 + _n_base.get_noise_2d(x, z) * 9.0 + _n_mid.get_noise_2d(x, z) * 2.6
	# 넓은 굴곡: 수백 m 크기의 언덕과 골짜기(마을과 강하 지점 둘레는 완만하게)
	var roll := _n_roll.get_noise_2d(x, z) * 7.0
	if f & F_PLACE:
		var p := Vector2(x, z)
		var calm := smoothstep(140.0, 60.0, p.distance_to(TOWN_CENTER)) + smoothstep(90.0, 40.0, p.distance_to(DROP_SITE))
		roll *= 1.0 - clampf(calm, 0.0, 1.0)
		# 감시탑 언덕과 고목 둔덕
		h += _bump(p, WATCHTOWER, 34.0) * 11.0
		h += _bump(p, OLD_TREE, 22.0) * 4.0
	h += roll
	# 자연 지형은 물 높이 아래로 거의 내려가지 않는다(물은 강·연못·호수에만 고인다).
	if h < 2.5:
		h = 2.5 - (2.5 - h) * 0.15
	# 북동 초원은 완만하게 굽이치는 언덕
	if f & F_MEADOW:
		var mf := _falloff(Vector2(x, z), MEADOW_CENTER, MEADOW_RADIUS)
		if mf > 0.0:
			h += mf * (4.0 + _n_mid.get_noise_2d(x * 0.6, z * 0.6) * 5.0)
	# 큰 언덕들(바람 언덕, 흰돌 구릉, 구렁 뒤 둔덕 등)
	if f & F_HILL:
		for i in _hills.size():
			var hc := _hills[i]
			var d := Vector2(x - hc.x, z - hc.y).length() / hc.z
			if d < 1.0:
				h += (0.5 + 0.5 * cos(d * PI)) * _hill_heights[i]
	# 흰돌 구릉: 바위가 드러난 울퉁불퉁한 땅
	if f & F_STONE:
		var stone := _falloff(Vector2(x, z), STONE_HILLS, STONE_RADIUS)
		if stone > 0.0:
			h += stone * absf(_n_mid.get_noise_2d(x * 1.6, z * 1.6)) * 5.0
	# 북쪽 능선(지도 경계의 절벽)
	if -z > 196.0 * SCALE:
		h += pow(clampf((-z - 196.0 * SCALE) / 110.0, 0.0, 1.0), 1.6) * 40.0
	# 가장자리 산: 보이지 않는 벽 대신 지형으로 지역을 닫는다
	var edge := HALF_SIZE - maxf(absf(x), absf(z))
	if edge < EDGE_BAND:
		var t := (EDGE_BAND - edge) / EDGE_BAND
		h += t * t * 52.0 + _n_mid.get_noise_2d(x * 2.0, z * 2.0) * 6.0 * t
	return h


## 큰 지형 + 평평한 장소(마을, 강하선 잔해, 야영지, 고블린 야영지, 비콘). 길은 이 높이를 따라간다.
func base_height(x: float, z: float) -> float:
	return _base_f(x, z, _flags_at(x, z))


func _base_f(x: float, z: float, f: int) -> float:
	var h := _raw_f(x, z, f)
	if f & F_PLACE:
		var p := Vector2(x, z)
		h = lerpf(h, TOWN_HEIGHT, _plateau(p, TOWN_CENTER, TOWN_RADIUS, 24.0))
		h = lerpf(h, _drop_level, _plateau(p, DROP_SITE, 17.0, 14.0))
		h = lerpf(h, _camp_level, _plateau(p, CAMP, 11.0, 10.0))
		h = lerpf(h, _goblin_level, _plateau(p, GOBLIN_CAMP, GOBLIN_CAMP_RADIUS, 14.0))
	if f & F_BEACON:
		var p := Vector2(x, z)
		for i in _beacons.size():
			var b := _beacons[i]
			if absf(x - b.x) < 16.0 and absf(z - b.y) < 16.0:
				h = lerpf(h, _beacon_levels[i], _plateau(p, b, 5.0, 9.0))
	return h


## 최종 높이: 기본 지형 + 잔 굴곡, 길 다지기, 강·연못 파기
func height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	return _height_ctx(p, _flags_at(x, z), _paths.distance(p), _river.distance(p))


func _height_ctx(p: Vector2, f: int, road_d: float, river_d: float) -> float:
	var x := p.x
	var z := p.y
	var h := _base_f(x, z, f)
	var detail := _n_detail.get_noise_2d(x, z) * 0.45
	if f & F_PLACE:
		detail *= 1.0 - _plateau(p, TOWN_CENTER, TOWN_RADIUS, 24.0)
	h += detail
	# 길: 주변보다 살짝 낮고 평평하게(물보다는 높게)
	if road_d < ROAD_HALF_WIDTH + 3.5:
		var road := _road_factor_ctx(p, road_d)
		if road > 0.0:
			var near := _paths.closest(p)
			h = lerpf(h, maxf(base_height(near.x, near.y), 0.7) - 0.08, road)
	# 강: 둑을 따라 완만하게 파인다
	if river_d < RIVER_HALF_WIDTH + 12.0:
		var bank := smoothstep(RIVER_HALF_WIDTH + 12.0, RIVER_HALF_WIDTH * 0.6, river_d)
		var bed := WATER_LEVEL - RIVER_DEPTH * smoothstep(RIVER_HALF_WIDTH + 1.0, 0.0, river_d)
		h = lerpf(h, minf(h, bed + (river_d / (RIVER_HALF_WIDTH + 1.0)) * 1.2), bank)
	# 연못(남서 늪 연못, 작은 연못들, 갈대 호수)
	if f & F_POND:
		for i in _ponds.size():
			var pc := _ponds[i]
			var reach := pc.z * 1.6
			if absf(x - pc.x) > reach or absf(z - pc.y) > reach:
				continue
			# 물가가 동그랗지 않게 반경을 조금씩 흔든다.
			var dp := Vector2(x - pc.x, z - pc.y).length() / (pc.z * (1.0 + _n_biome.get_noise_2d(x * 1.3, z * 1.3) * 0.22))
			if dp >= 1.6:
				continue
			var bed := WATER_LEVEL - _pond_depths[i] * (1.0 - clampf(dp, 0.0, 1.0) * clampf(dp, 0.0, 1.0))
			h = lerpf(h, minf(h, bed + maxf(dp - 1.0, 0.0) * 3.0), smoothstep(1.6, 0.9, dp))
	# 늪턱 구렁: 얕은 물이 고인 둥근 구덩이. 둘레 지형이 높은 남서쪽은 벽처럼 가파르고, 연못 쪽으로 트여 있다.
	if f & F_MAW:
		var dm := p.distance_to(MAW_CENTER)
		if dm < MAW_RADIUS + MAW_BLEND:
			var floor_h := MAW_FLOOR + _n_detail.get_noise_2d(x * 1.7, z * 1.7) * 0.05
			h = lerpf(h, minf(h, floor_h), smoothstep(MAW_RADIUS + MAW_BLEND, MAW_RADIUS, dm))
	return h


## 지형 격자 한 점의 높이·지표 색·지표 비율을 한 번에 계산한다(지형을 만들 때 쓴다. 같은 거리 계산을 나눠 쓴다).
func sample(x: float, z: float) -> Array:
	var p := Vector2(x, z)
	var f := _flags_at(x, z)
	var road_d := _paths.distance(p)
	var river_d := _river.distance(p)
	var h := _height_ctx(p, f, road_d, river_d)
	var shade := _shade_f(p, f)
	var meadow := _meadow_f(p, f)
	var rock := _rock_f(p, f, shade)
	var pond_d := _pond_d_f(p, f)
	var trees := _tree_density_ctx(p, f, road_d, river_d, shade, meadow, rock, pond_d)
	return [h, _color_ctx(p, f, h, road_d, shade, meadow, rock), _weights_ctx(p, f, h, road_d, river_d, shade, trees, rock, pond_d)]


# --- 거리와 영역 ---

static func distance_to_polyline(p: Vector2, line: Array[Vector2]) -> float:
	var best := INF
	for i in line.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])))
	return best


static func closest_on_polyline(p: Vector2, line: Array[Vector2]) -> Vector2:
	var best := INF
	var out := p
	for i in line.size() - 1:
		var c := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
		var d := p.distance_squared_to(c)
		if d < best:
			best = d
			out = c
	return out


## 강까지의 거리(34m보다 멀면 아주 큰 값)
func distance_to_river(p: Vector2) -> float:
	return _river.distance(p)


## 가장 가까운 길까지의 거리(16m보다 멀면 아주 큰 값)
func distance_to_road(p: Vector2) -> float:
	return _paths.distance(p)


## 0..1. 길 한가운데서 1
func road_factor(p: Vector2) -> float:
	return _road_factor_ctx(p, _paths.distance(p))


func _road_factor_ctx(p: Vector2, road_d: float) -> float:
	if road_d > ROAD_HALF_WIDTH + 3.5:
		return 0.0
	if p.distance_to(TOWN_CENTER) < TOWN_RADIUS - 6.0:
		return 0.0
	return smoothstep(ROAD_HALF_WIDTH + 3.5, ROAD_HALF_WIDTH, road_d)


## 0..1. 그늘 숲 한가운데서 1
func shade_factor(p: Vector2) -> float:
	return _shade_f(p, _flags_at(p.x, p.y))


func _shade_f(p: Vector2, f: int) -> float:
	if not (f & F_SHADE):
		return 0.0
	var d := p.distance_to(SHADE_CENTER)
	if d > SHADE_RADIUS + 140.0:
		return 0.0
	var warp := _n_biome.get_noise_2d(p.x, p.y) * 37.0 + _n_roll.get_noise_2d(p.x * 2.6, p.y * 2.6) * 85.0
	return smoothstep(SHADE_RADIUS + 18.0, SHADE_RADIUS - 59.0, d + warp)


func meadow_factor(p: Vector2) -> float:
	return _meadow_f(p, _flags_at(p.x, p.y))


func _meadow_f(p: Vector2, f: int) -> float:
	if not (f & F_MEADOW):
		return 0.0
	var d := p.distance_to(MEADOW_CENTER)
	if d > MEADOW_RADIUS + 110.0:
		return 0.0
	var warp := _n_biome.get_noise_2d(p.x + 400.0, p.y) * 30.0 + _n_roll.get_noise_2d(p.x * 2.6 + 500.0, p.y * 2.6) * 70.0
	return smoothstep(MEADOW_RADIUS + 10.0, MEADOW_RADIUS - 59.0, d + warp)


## 0..1 바위 지대(흰돌 구릉과 들판 곳곳의 바위 얼룩)
func rockiness(p: Vector2) -> float:
	var f := _flags_at(p.x, p.y)
	return _rock_f(p, f, _shade_f(p, f))


func _rock_f(p: Vector2, f: int, shade: float) -> float:
	var r := 0.0
	if f & F_STONE:
		r = _falloff(p, STONE_HILLS, STONE_RADIUS) * 0.85
	var n := _n_rock.get_noise_2d(p.x, p.y)
	if n > 0.42:
		r = maxf(r, smoothstep(0.42, 0.62, n) * 0.7 * (1.0 - shade))
	return r


func in_town(p: Vector2, margin: float = 0.0) -> bool:
	return p.distance_to(TOWN_CENTER) < TOWN_RADIUS + margin


## 물(연못·호수)까지의 거리 비슷한 값: 물가 반경 안쪽이면 음수. 멀면 큰 값.
func _pond_d_f(p: Vector2, f: int) -> float:
	if not (f & F_POND):
		return 1000.0
	var best := 1000.0
	for i in _ponds.size():
		var pc := _ponds[i]
		best = minf(best, Vector2(p.x - pc.x, p.y - pc.y).length() - pc.z)
	return best


## 나무를 두지 않는 곳(길, 물가, 마을, 거점, 랜드마크 주변)
func is_clear_area(p: Vector2) -> bool:
	var f := _flags_at(p.x, p.y)
	return _clear_ctx(p, f, _paths.distance(p), _river.distance(p), _pond_d_f(p, f))


func _clear_ctx(p: Vector2, f: int, road_d: float, river_d: float, pond_d: float) -> bool:
	if road_d < ROAD_HALF_WIDTH + 3.5:
		return true
	if river_d < RIVER_HALF_WIDTH + 4.0:
		return true
	if pond_d < 5.0:
		return true
	if f & F_PLACE:
		if in_town(p, 10.0):
			return true
		if p.distance_to(DROP_SITE) < 20.0 or p.distance_to(CAMP) < 20.0 or p.distance_to(GOBLIN_CAMP) < GOBLIN_CAMP_RADIUS + 6.0:
			return true
		if p.distance_to(OLD_TREE) < 16.0 or p.distance_to(WATCHTOWER) < 14.0 or p.distance_to(WIND_HILL) < 14.0:
			return true
		# 동굴 어귀 바위 둘레와 그 앞마당
		if p.distance_to(CAVE_MOUTH + Vector2(0, -26)) < 18.0 or p.distance_to(CAVE_MOUTH) < 12.0:
			return true
	if f & F_MAW and p.distance_to(MAW_CENTER) < MAW_RADIUS + 7.0:
		return true
	if f & F_BEACON:
		for i in _beacons.size():
			if p.distance_to(_beacons[i]) < 9.0:
				return true
	return false


## 0..1 나무 밀도
func tree_density(p: Vector2) -> float:
	var f := _flags_at(p.x, p.y)
	var shade := _shade_f(p, f)
	return _tree_density_ctx(p, f, _paths.distance(p), _river.distance(p), shade, _meadow_f(p, f), _rock_f(p, f, shade),
		_pond_d_f(p, f))


func _tree_density_ctx(p: Vector2, f: int, road_d: float, river_d: float, shade: float, meadow: float, rock: float,
		pond_d: float) -> float:
	if _clear_ctx(p, f, road_d, river_d, pond_d):
		return 0.0
	var d := 0.34 + _n_biome.get_noise_2d(p.x * 1.7, p.y * 1.7) * 0.22
	d = lerpf(d, 0.95, shade)
	d = lerpf(d, 0.05, meadow)
	d = lerpf(d, 0.04, rock)
	# 넓은 들판: 숲과 들판이 큰 얼룩으로 번갈아 난다(넓어진 땅이 한결같은 숲이 되지 않게).
	d *= 0.55 + 0.45 * smoothstep(-0.35, 0.25, _n_roll.get_noise_2d(p.x * 2.3 + 900.0, p.y * 2.3))
	var edge := HALF_SIZE - maxf(absf(p.x), absf(p.y))
	if edge < EDGE_BAND + 6.0:
		d = maxf(d, 0.55)
	# 길 가장자리는 조금 성기게
	if road_d < ROAD_HALF_WIDTH + 12.0:
		d *= smoothstep(ROAD_HALF_WIDTH + 3.5, ROAD_HALF_WIDTH + 12.0, road_d) * 0.5 + 0.5
	return clampf(d, 0.0, 1.0)


## 0..1 풀 밀도
func grass_density(p: Vector2, h: float) -> float:
	if h < WATER_LEVEL + 0.25:
		return 0.0
	if road_factor(p) > 0.3:
		return 0.0
	if p.distance_to(TOWN_CENTER) < TOWN_RADIUS - 4.0:
		return 0.15
	var f := _flags_at(p.x, p.y)
	var shade := _shade_f(p, f)
	var d := 0.75 + _n_biome.get_noise_2d(p.x * 2.3, p.y * 2.3) * 0.25
	d = lerpf(d, 0.25, shade)
	d = lerpf(d, 1.0, _meadow_f(p, f))
	d = lerpf(d, 0.3, _rock_f(p, f, shade))
	return clampf(d, 0.0, 1.0)


## 지표 색(지형 정점 색). 경사에 따른 바위색은 셰이더가 더한다.
func ground_color(p: Vector2, h: float) -> Color:
	var f := _flags_at(p.x, p.y)
	var shade := _shade_f(p, f)
	return _color_ctx(p, f, h, _paths.distance(p), shade, _meadow_f(p, f), _rock_f(p, f, shade))


func _color_ctx(p: Vector2, f: int, h: float, road_d: float, shade: float, meadow: float, rock: float) -> Color:
	var grass := Color(0.34, 0.47, 0.22)
	var v := _n_biome.get_noise_2d(p.x * 3.1, p.y * 3.1)
	grass = grass.lerp(Color(0.42, 0.52, 0.24), clampf(v * 0.5 + 0.5, 0.0, 1.0) * 0.6)
	if shade > 0.0:
		grass = grass.lerp(Color(0.19, 0.26, 0.16), shade)
	if meadow > 0.0:
		grass = grass.lerp(Color(0.5, 0.58, 0.27), meadow * 0.7)
	# 바위 지대: 마른 풀빛
	if rock > 0.0:
		grass = grass.lerp(Color(0.46, 0.47, 0.34), rock * 0.6)
	var town_d := 1000.0
	if f & F_PLACE:
		town_d = p.distance_to(TOWN_CENTER)
		if town_d < TOWN_RADIUS - 4.0:
			grass = grass.lerp(Color(0.36, 0.36, 0.26), 0.5)
	# 길 색은 다져진 폭보다 좁고 또렷하게 칠한다.
	var col := grass
	if road_d < ROAD_HALF_WIDTH + 0.9 and town_d >= TOWN_RADIUS - 6.0:
		col = grass.lerp(Color(0.46, 0.37, 0.26), smoothstep(ROAD_HALF_WIDTH + 0.9, ROAD_HALF_WIDTH - 0.6, road_d))
	# 늪턱 구렁의 비탈: 젖은 진흙
	if f & F_MAW:
		var dm := p.distance_to(MAW_CENTER)
		if dm < MAW_RADIUS + MAW_BLEND + 4.0:
			col = col.lerp(Color(0.25, 0.22, 0.15), smoothstep(MAW_RADIUS + MAW_BLEND + 4.0, MAW_RADIUS + 2.0, dm) * 0.7)
	# 물가 모래와 물속 진흙
	if h < WATER_LEVEL + 0.6:
		col = col.lerp(Color(0.53, 0.48, 0.36), smoothstep(WATER_LEVEL + 0.6, WATER_LEVEL + 0.1, h))
		if h < WATER_LEVEL - 0.1:
			col = col.lerp(Color(0.24, 0.21, 0.16), smoothstep(WATER_LEVEL - 0.1, WATER_LEVEL - 0.6, h))
	return col


## 지표 종류 비율(지형 셰이더가 결을 섞는다): r 흙길, g 젖은 진흙, b 낙엽 바닥, a 자갈·모래
func ground_weights(p: Vector2, h: float) -> Color:
	var f := _flags_at(p.x, p.y)
	var road_d := _paths.distance(p)
	var river_d := _river.distance(p)
	var shade := _shade_f(p, f)
	var meadow := _meadow_f(p, f)
	var rock := _rock_f(p, f, shade)
	var pond_d := _pond_d_f(p, f)
	var trees := _tree_density_ctx(p, f, road_d, river_d, shade, meadow, rock, pond_d)
	return _weights_ctx(p, f, h, road_d, river_d, shade, trees, rock, pond_d)


func _weights_ctx(p: Vector2, f: int, h: float, road_d: float, river_d: float, shade: float, trees: float, rock: float,
		pond_d: float) -> Color:
	var road := 0.0
	if f & F_PLACE and in_town(p, -6.0):
		road = 0.45
	elif road_d < ROAD_HALF_WIDTH + 1.4:
		road = smoothstep(ROAD_HALF_WIDTH + 1.4, ROAD_HALF_WIDTH - 0.8, road_d)
	var wet := smoothstep(WATER_LEVEL + 0.8, WATER_LEVEL - 0.05, h)
	if f & F_MAW:
		wet = maxf(wet, smoothstep(MAW_RADIUS + MAW_BLEND + 3.0, MAW_RADIUS + 3.0, p.distance_to(MAW_CENTER)) * 0.85)
	if pond_d < 14.0:
		wet = maxf(wet, smoothstep(14.0, 2.0, pond_d) * 0.6)
	var litter := clampf(shade * 0.95 + trees * 0.25, 0.0, 1.0) * (1.0 - road) * (1.0 - wet * 0.7)
	var sand := 0.0
	if river_d < RIVER_HALF_WIDTH + 4.0:
		sand = smoothstep(RIVER_HALF_WIDTH + 4.0, RIVER_HALF_WIDTH + 0.5, river_d) * (1.0 - wet * 0.5)
	sand = maxf(sand, rock * 0.45 * (1.0 - road))
	return Color(road, wet, litter, sand)


# --- 야외 무리 ---

## 손으로 둔 무리(ENCOUNTERS)와 넓어진 땅을 채우는 무리를 합친 목록: [x, z, 구성, 설정](m 좌표)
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


## 강하 지점에서 멀수록 커지는 위험도(0..1)
static func danger_at(p: Vector2) -> float:
	return clampf((p.distance_to(DROP_SITE) - 160.0) / 900.0, 0.0, 1.0)


## 넓어진 땅의 무리: 격자 칸마다 하나씩, 그 자리의 구역 표에서 고른다. avoid의 무리와 너무 가까우면 건너뛴다.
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
				if q.distance_squared_to(p) < 36.0 * 36.0:
					blocked = true
					break
			if blocked:
				continue
			var zone := zone_at(p)
			var table: Array = ZONE_TABLES[zone]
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
					var mix: Array = (row[0] as Array).duplicate(true)
					# 아주 먼 곳의 무리는 한 마리 더 많다.
					if danger > 0.75 and mix.size() == 1 and int((mix[0] as Array)[1]) >= 2:
						(mix[0] as Array)[1] = int((mix[0] as Array)[1]) + 1
					out.append([p.x, p.y, mix, (row[1] as Dictionary).duplicate()])
					taken.append(p)
					break
	return out


## 무리를 두어도 되는 자리(마을·거점·보스 전장·물·가장자리 산을 피한다)
func _spawn_ok(p: Vector2) -> bool:
	if HALF_SIZE - maxf(absf(p.x), absf(p.y)) < EDGE_BAND + 10.0:
		return false
	if in_town(p, 45.0) or p.distance_to(DROP_SITE) < 75.0 or p.distance_to(CAMP) < 45.0:
		return false
	if p.distance_to(MAW_CENTER) < 70.0 or p.distance_to(WATCHTOWER) < 40.0:
		return false
	if p.distance_to(MAW_REST) < 40.0:
		return false
	for id: StringName in BEACONS:
		if p.distance_to(BEACONS[id]) < 40.0:
			return false
	if _pond_d_f(p, _flags_at(p.x, p.y)) < 6.0 or _river.distance(p) < RIVER_HALF_WIDTH + 3.0:
		return false
	if _paths.distance(p) < ROAD_HALF_WIDTH + 4.0:
		return false
	return true


## 무리 표를 고를 구역
func zone_at(p: Vector2) -> StringName:
	if p.distance_to(CAVE_MOUTH) < 150.0:
		return &"cave"
	if p.distance_to(GOBLIN_CAMP) < 200.0:
		return &"goblin"
	if p.distance_to(POND_CENTER) < 150.0 or p.distance_to(REED_LAKE) < 120.0 or p.distance_to(MAW_CENTER) < 150.0:
		return &"swamp"
	if shade_factor(p) > 0.45:
		return &"shade"
	if meadow_factor(p) > 0.4:
		return &"meadow"
	if p.distance_to(STONE_HILLS) < STONE_RADIUS + 60.0:
		return &"stone"
	if _river.distance(p) < 34.0:
		return &"river"
	if p.y < -300.0:
		return &"north"
	if p.x > 150.0:
		return &"east"
	return &"border"


# --- 내부 도우미 ---

static func _bump(p: Vector2, center: Vector2, radius: float) -> float:
	var d := p.distance_to(center) / radius
	return 0.0 if d >= 1.0 else 0.5 + 0.5 * cos(d * PI)


static func _falloff(p: Vector2, center: Vector2, radius: float) -> float:
	return smoothstep(radius, radius * 0.3, p.distance_to(center))


static func _plateau(p: Vector2, center: Vector2, radius: float, blend: float) -> float:
	return smoothstep(radius + blend, radius, p.distance_to(center))
