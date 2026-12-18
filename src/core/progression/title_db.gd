class_name TitleDB
extends RefCounted
## 칭호(기획서 §19.3 보스 처치 기록, §20.1). 상태창 이름 아래에 보인다.

const TITLES := {
	&"maw_hunter": "늪턱을 꺾은 자",
	&"riddle_solver": "수수께끼를 푼 자",
	&"kingdom_breaker": "왕국을 무너뜨린 자",
	&"ruin_stopper": "파멸을 멈춘 자",
	&"reko_breaker": "렉오를 허문 자",
	&"chapter5_diploma": "챕터 5 수료증",
	# 6지역 보스 「고추장고추장 초~고추장」(이름은 임시, 사장님이 바꿀 수 있다)
	&"chapter6_diploma": "챕터 6 수료증",
	&"cho_emptier": "초고추장을 비운 자",
	# 7지역 보스 「교도관 대표」(이름은 임시, 사장님이 바꿀 수 있다)
	&"chapter7_diploma": "챕터 7 수료증",
	&"prison_breaker": "세비를 탈출한 자",
	# 8지역 보스 「오류」(이름은 임시 — 칭호는 임시 이름이 들어가지 않게 지었다)
	&"chapter8_diploma": "챕터 8 수료증",
	&"bug_catcher": "버그를 잡은 자",
}


static func title_name(id: StringName) -> String:
	return String(TITLES.get(id, String(id)))
