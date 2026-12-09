class_name PrisonItems
extends RefCounted
## 7지역 「세비」(사장님이 지은 이름)의 재료·증표와 몬스터별 재료 드롭·은화 범위. 형식은 ItemDB와 같고, ItemDB가 합쳐서 쓴다.
## value는 시장가치다(판매가는 그 절반). 재료 등급은 값으로 정해진다(ItemRarity.material_tier). 식시티보다 조금씩 비싸다(Lv 145~180).
## 교도관의 장비 조각(배지·단추·무전기·전지·방패 조각)과 감시견의 목줄 같은 것이다.
## 보스 「교도관 대표」: 처음 쓰러뜨리면 교도관 대표의 핵(보스 핵: 대장간에 넣으면 신화~슈퍼가 아주 드물게)과 금빛 호루라기.

const ITEMS := {
	# 순찰 교도관
	&"guard_button": {"name": "제복 단추", "value": 330, "color": Color(0.72, 0.72, 0.75),
		"desc": "교도관 제복에서 떨어진 쇠단추. 뒷면에 번호가 긁혀 있다."},
	&"broken_radio": {"name": "고장 난 무전기", "value": 700, "color": Color(0.12, 0.12, 0.14),
		"desc": "지지직 소리만 나는 작은 무전기. 가끔 아무도 없는데 누가 부르는 소리가 들린다."},
	# 감시견
	&"dog_collar": {"name": "가시 목줄", "value": 360, "color": Color(0.4, 0.12, 0.07),
		"desc": "쇠가시가 박힌 두꺼운 가죽 목줄. 이름표가 떨어져 나갔다."},
	&"dog_fang": {"name": "감시견 송곳니", "value": 720, "color": Color(0.94, 0.9, 0.82),
		"desc": "감시견의 길고 하얀 송곳니. 아직 따뜻한 것 같다."},
	# 전기봉 교도관
	&"stun_cell": {"name": "전기봉 전지", "value": 400, "color": Color(0.35, 0.75, 1.0),
		"desc": "전기봉에 끼우던 원통 전지. 끝을 대면 따끔하다."},
	&"taser_coil": {"name": "전선 침 뭉치", "value": 780, "color": Color(0.55, 0.6, 0.66),
		"desc": "전선이 감긴 작은 침 뭉치. 대장간이 가는 쇠줄로 귀하게 쓴다."},
	# 방패 교도관
	&"shield_shard": {"name": "진압 방패 조각", "value": 420, "color": Color(0.16, 0.18, 0.2),
		"desc": "깨지지 않는다던 방패의 모서리 조각. 가볍고 단단하다."},
	&"visor_glass": {"name": "안면 가리개 유리", "value": 820, "color": Color(0.3, 0.38, 0.45),
		"desc": "헬멧 안면 가리개의 짙은 유리. 들여다보면 내 얼굴이 어둡게 비친다."},
	# 감시탑 사수
	&"searchlight_lens": {"name": "탐조등 렌즈", "value": 860, "color": Color(1.0, 0.96, 0.78),
		"desc": "감시탑 탐조등의 두툼한 유리 렌즈. 손전등을 비추면 빛이 한 점으로 모인다."},
	&"guard_badge_7": {"name": "감시탑 배지", "value": 450, "color": Color(0.78, 0.62, 0.3),
		"desc": "감시탑 사수의 금빛 배지. 별 대신 열쇠 구멍 모양이 새겨져 있다."},
	# 열쇠 든 간수장(정예)
	&"jailer_keyring": {"name": "간수장의 열쇠꾸러미", "value": 2600, "color": Color(0.8, 0.64, 0.3),
		"desc": "감옥 문 열쇠를 줄줄이 꿴 커다란 꾸러미. 은신처와 작업장 사이의 잠긴 철문을 열 수 있다."},
	# 보스 「교도관 대표」
	&"golden_whistle": {"name": "금빛 호루라기", "value": 2400, "color": Color(0.9, 0.74, 0.36),
		"desc": "교도관 대표가 가슴에 달고 다니던 호루라기. 불어 보면… 아무도 오지 않는다. 다행이다."},
	&"warden_core": {"name": "교도관 대표의 핵", "value": 9600, "color": Color(0.85, 0.88, 1.0), "trophy": true, "core": true,
		"desc": "「교도관 대표」의 가슴에서 차갑게 뛰던 빛의 핵. 손전등처럼 하얗게 빛난다. 보스를 쓰러뜨린 증표다."},
}

## 몬스터별 재료 드롭: [아이템, 확률, 최소, 최대]
const DROPS := {
	&"patrol_guard": [[&"guard_button", 0.75, 1, 2], [&"broken_radio", 0.3, 1, 1]],
	&"guard_dog": [[&"dog_collar", 0.7, 1, 1], [&"dog_fang", 0.35, 1, 2]],
	&"shock_guard": [[&"stun_cell", 0.75, 1, 2], [&"taser_coil", 0.3, 1, 1]],
	&"shield_guard": [[&"shield_shard", 0.8, 1, 2], [&"visor_glass", 0.3, 1, 1]],
	&"tower_gunner": [[&"guard_badge_7", 0.8, 1, 1], [&"searchlight_lens", 0.35, 1, 1]],
	&"head_jailer": [[&"jailer_keyring", 1.0, 1, 1], [&"guard_button", 1.0, 2, 3]],
	&"warden_chief": [[&"golden_whistle", 1.0, 1, 1]],
}

## 몬스터별 은화 범위
const SILVER := {
	&"patrol_guard": [140, 200],
	&"guard_dog": [130, 190],
	&"shock_guard": [150, 210],
	&"shield_guard": [170, 230],
	&"tower_gunner": [180, 240],
	&"head_jailer": [700, 950],
	&"warden_chief": [4800, 5600],
}
