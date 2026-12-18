class_name BugItems
extends RefCounted
## 8지역 「버그 세상」(이름은 임시)의 재료·증표와 몬스터별 재료 드롭·은화 범위. 형식은 ItemDB와 같고, ItemDB가 합쳐서 쓴다.
## value는 시장가치다(판매가는 그 절반). 재료 등급은 값으로 정해진다(ItemRarity.material_tier). 세비보다 조금씩 비싸다(Lv 185~215).
## 고장 난 세상의 조각들이다: 그림이 안 입혀진 회색 털, 깨진 글자, 잘못 그려진 상자 조각, 멈춘 화면 조각 같은 것.
## 보스 「오류」(이름 임시): 처음 쓰러뜨리면 오류의 핵(보스 핵: 대장간에 넣으면 신화~슈퍼가 아주 드물게)과 되찾은 버튼.

const ITEMS := {
	# 회색 늑#대
	&"grey_fur": {"name": "회색 털 뭉치", "value": 400, "color": Color(0.55, 0.55, 0.56),
		"desc": "그림이 안 입혀진 늑대의 털. 만지면 털 같은데 보면 회색 판때기다."},
	&"null_fang": {"name": "빈 이빨", "value": 860, "color": Color(0.78, 0.78, 0.8),
		"desc": "속이 텅 빈 이빨. 들여다보면 반대편이 보인다."},
	# T자 사람_기본자세
	&"pose_joint": {"name": "굳은 관절", "value": 430, "color": Color(0.62, 0.6, 0.58),
		"desc": "두 팔을 쫙 편 자세로 굳어 버린 관절. 아무리 구부려도 T자로 돌아간다."},
	# 텍스처 없음
	&"checker_tile": {"name": "체크무늬 조각", "value": 470, "color": Color(0.85, 0.2, 0.85),
		"desc": "분홍과 검정이 번갈아 칠해진 네모 조각. 그림이 없을 때 대신 칠하는 무늬다."},
	&"missing_core": {"name": "없는 그림의 속", "value": 940, "color": Color(0.95, 0.3, 0.95),
		"desc": "「텍스처 없음」의 가운데에서 빛나던 점. 무엇을 그려야 했는지 아무도 기억하지 못한다."},
	# 복제된 고블린 (2)
	&"copy_ear": {"name": "복사된 귀", "value": 450, "color": Color(0.6, 0.62, 0.6),
		"desc": "똑같은 귀가 둘 겹쳐 붙어 있다. 어느 쪽이 진짜인지는 모른다."},
	# 렉 걸린 거ㅁ1
	&"lag_leg": {"name": "멈칫 다리", "value": 480, "color": Color(0.5, 0.52, 0.55),
		"desc": "움직이다 말고 멈칫거리는 쇠다리. 바닥에 놓아도 가끔 혼자 한 걸음 간다."},
	&"frame_shard": {"name": "멈춘 화면 조각", "value": 980, "color": Color(0.4, 0.6, 0.95),
		"desc": "한 장면에 멈춰 버린 화면의 조각. 그 안의 거미는 아직 한 발을 들고 있다."},
	# 매머드_저화질(정예)
	&"lowpoly_tusk": {"name": "각진 상아", "value": 2900, "color": Color(0.82, 0.8, 0.74),
		"desc": "면이 몇 개 없어 각이 진 상아. 저화질이지만 무겁고 단단하다."},
	# 와이어프레임(희귀, 밤)
	&"wire_thread": {"name": "와이어 실", "value": 3200, "color": Color(0.35, 0.95, 0.6),
		"desc": "모서리만 남은 몸에서 풀려 나온 빛나는 선. 대장간이 아주 가는 쇠줄로 귀하게 쓴다."},
	# 공통: 깨진 글자
	&"broken_glyph": {"name": "깨진 글자", "value": 420, "color": Color(0.9, 0.9, 0.92),
		"desc": "읽을 수 없게 깨진 글자 하나. 「#」, 「@」, 「?」 같은 모양으로 계속 바뀐다. 다른 세상으로 새어 나가기도 한다."},
	# 보스 「오류」
	&"stolen_button": {"name": "되찾은 버튼", "value": 2800, "color": Color(0.95, 0.85, 0.3),
		"desc": "오류가 훔쳐 갔던 버튼 하나. 눌러 보면… 아무 일도 없다. 이제 내 것이니까."},
	&"error_core": {"name": "오류의 핵", "value": 11200, "color": Color(0.95, 0.35, 0.95), "trophy": true, "core": true,
		"desc": "「오류」의 가슴에서 깨진 빛을 뿜던 핵. 보고 있으면 숫자가 자꾸 틀리게 보인다. 보스를 쓰러뜨린 증표다."},
}

## 몬스터별 재료 드롭: [아이템, 확률, 최소, 최대]
const DROPS := {
	&"grey_wolf": [[&"grey_fur", 0.75, 1, 2], [&"null_fang", 0.3, 1, 1]],
	&"tpose_dummy": [[&"pose_joint", 0.75, 1, 2], [&"broken_glyph", 0.4, 1, 1]],
	&"missing_cube": [[&"checker_tile", 0.8, 1, 2], [&"missing_core", 0.3, 1, 1]],
	&"clone_goblin": [[&"copy_ear", 0.75, 1, 2], [&"broken_glyph", 0.35, 1, 1]],
	&"lag_spider": [[&"lag_leg", 0.75, 1, 2], [&"frame_shard", 0.3, 1, 1]],
	&"lod_mammoth": [[&"lowpoly_tusk", 1.0, 1, 1], [&"grey_fur", 1.0, 2, 3]],
	&"wire_ghost": [[&"wire_thread", 1.0, 1, 1], [&"broken_glyph", 1.0, 1, 2]],
	&"glitch_error": [[&"stolen_button", 1.0, 1, 1]],
}

## 몬스터별 은화 범위
const SILVER := {
	&"grey_wolf": [160, 230],
	&"tpose_dummy": [170, 240],
	&"missing_cube": [180, 250],
	&"clone_goblin": [180, 250],
	&"lag_spider": [190, 260],
	&"lod_mammoth": [820, 1100],
	&"wire_ghost": [900, 1200],
	&"glitch_error": [5800, 6600],
}
