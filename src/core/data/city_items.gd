class_name CityItems
extends RefCounted
## 4지역 포르스 시티(기계성 안 포함)의 재료·증표와 몬스터별 재료 드롭·은화 범위. 형식은 ItemDB와 같고, ItemDB가 합쳐서 쓴다
## (ItemDB.ITEMS·DROPS·SILVER). value는 시장가치다(판매가는 그 절반). 재료 등급은 값으로 정해진다(ItemRarity.material_tier:
## 일반 ~99 · 초일반 100~ · 레어 200~ · 에픽 400~ · 전설 800~ · 신화 1,600~ · 유니크 3,200~).
## 적이 모두 로봇이라 재료도 부품·회로·전지 같은 기계 조각이다. 3지역보다 조금씩 비싸다(레벨 45~73).

const ITEMS := {
	# 「오)?,<류]난 로#@봇」
	&"broken_circuit": {"name": "깨진 회로판", "value": 160, "color": Color(0.25, 0.55, 0.32),
		"desc": "고장 난 로봇의 머리에서 떨어진 초록 회로판. 금이 갔지만 아직 반짝인다."},
	&"glitch_chip": {"name": "지지직 칩", "value": 320, "color": Color(0.9, 0.25, 0.85),
		"desc": "만지면 손끝이 찌릿한 보라색 칩. 오류가 가득 들어 있다고 한다."},
	# 로봇 거미
	&"spider_leg_part": {"name": "거미 다리 부품", "value": 150, "color": Color(0.55, 0.58, 0.62),
		"desc": "로봇 거미의 가늘고 긴 다리 마디. 관절이 아직 삐걱삐걱 움직인다."},
	&"mini_battery": {"name": "소형 전지", "value": 260, "color": Color(0.3, 0.85, 1.0),
		"desc": "로봇 거미 등에 달려 있던 파란 전지. 아직 전기가 조금 남아 있다."},
	# 감시 드론
	&"drone_rotor": {"name": "드론 날개", "value": 140, "color": Color(0.82, 0.84, 0.86),
		"desc": "감시 드론의 가벼운 회전 날개."},
	&"drone_lens": {"name": "카메라 렌즈", "value": 300, "color": Color(0.35, 0.6, 1.0),
		"desc": "감시 드론의 동그란 눈. 들여다보면 내 얼굴이 작게 비친다."},
	# 파수 포탑
	&"cooling_fin": {"name": "냉각 핀", "value": 220, "color": Color(0.7, 0.72, 0.74),
		"desc": "포탑 뒤에서 열을 식히던 얇은 금속판 묶음."},
	&"turret_barrel": {"name": "포탑 총열", "value": 420, "color": Color(0.28, 0.3, 0.33),
		"desc": "파수 포탑의 짧은 총열. 무기 공방에서 총 손질에 쓴다."},
	# 경비 로봇
	&"guard_badge": {"name": "경비 배지", "value": 300, "color": Color(0.95, 0.8, 0.3),
		"desc": "경비 로봇의 가슴에 붙어 있던 별 모양 배지."},
	&"shock_cell": {"name": "충격 전지", "value": 520, "color": Color(0.45, 0.75, 1.0),
		"desc": "전기봉에 들어 있던 굵은 전지. 무기 공방에서 강화 재료로 탐낸다."},
	# 고철 거인
	&"scrap_chunk": {"name": "고철 덩어리", "value": 180, "color": Color(0.5, 0.36, 0.24),
		"desc": "녹슨 쇳조각이 뭉친 덩어리. 무겁지만 녹이면 쓸모가 있다."},
	&"magnet_core": {"name": "자석 코어", "value": 1100, "color": Color(0.3, 0.55, 1.0),
		"desc": "고철 거인의 가슴에서 꺼낸 파란 코어. 쇠붙이가 저절로 달라붙는다."},
	# 희귀 「황금 배달 로봇」
	&"gold_bolt": {"name": "황금 볼트", "value": 600, "color": Color(1.0, 0.82, 0.3),
		"desc": "황금 배달 로봇의 바퀴를 조이던 금빛 볼트."},
	&"golden_parcel": {"name": "황금 택배 상자", "value": 3000, "color": Color(1.0, 0.78, 0.22), "trophy": true,
		"desc": "황금 배달 로봇이 끝까지 지키던 작은 금빛 상자. 받는 사람 이름은 지워져 있다. 희귀 로봇을 쓰러뜨린 증표로, 잡화점이 값을 높이 쳐 준다."},
	# 4지역 보스 「파멸된 로봇」
	&"ruin_gear": {"name": "파멸의 톱니", "value": 1400, "color": Color(0.62, 0.5, 0.42),
		"desc": "「파멸된 로봇」의 무너진 몸에서 떨어진 큰 톱니바퀴. 무기 공방에서 상위 강화에 쓴다."},
	&"ruin_core": {"name": "파멸된 핵", "value": 5500, "color": Color(1.0, 0.3, 0.25), "trophy": true, "core": true,
		"desc": "「파멸된 로봇」의 가슴에서 꺼낸 붉은 핵. 가끔 혼자서 깜빡인다. 보스를 쓰러뜨린 증표다."},
}

## 몬스터별 재료 드롭: [아이템, 확률, 최소, 최대]
const DROPS := {
	&"glitch_robot": [[&"broken_circuit", 0.75, 1, 2], [&"glitch_chip", 0.3, 1, 1]],
	&"robot_spider": [[&"spider_leg_part", 0.75, 1, 3], [&"mini_battery", 0.35, 1, 1]],
	&"patrol_drone": [[&"drone_rotor", 0.8, 1, 2], [&"drone_lens", 0.35, 1, 1]],
	&"sentry_turret": [[&"cooling_fin", 0.8, 1, 2], [&"turret_barrel", 0.3, 1, 1]],
	&"guard_robot": [[&"guard_badge", 0.7, 1, 1], [&"shock_cell", 0.35, 1, 1]],
	&"scrap_golem": [[&"magnet_core", 1.0, 1, 1], [&"scrap_chunk", 1.0, 2, 4]],
	&"gold_courier": [[&"golden_parcel", 1.0, 1, 1], [&"gold_bolt", 1.0, 2, 3]],
	&"ruined_robot": [[&"ruin_gear", 1.0, 2, 3]],
}

## 몬스터별 은화 범위
const SILVER := {
	&"glitch_robot": [60, 95],
	&"robot_spider": [50, 80],
	&"patrol_drone": [50, 80],
	&"sentry_turret": [80, 120],
	&"guard_robot": [180, 260],
	&"scrap_golem": [450, 650],
	&"gold_courier": [1500, 2200],
	&"ruined_robot": [2400, 3000],
}
