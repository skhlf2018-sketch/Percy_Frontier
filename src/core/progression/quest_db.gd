class_name QuestDB
extends RefCounted
## 이 개발 빌드의 의뢰(기획서 §17): 메인 2, 지역 1, 인물 1.
## 단계 종류: area(지역 도착), talk(주민과 대화), kill(몬스터 처치 수), item(아이템 보유 수),
## boss(보스 처치. 먼저 쓰러뜨렸어도 인정한다).
## 보상의 silver는 은화(화면에는 Money로 큰 단위부터 적는다). 경험치는 1지역 몬스터 경험치와 같이 예전 값의 5.4배다
## (지역 레벨을 넓히며 레벨 곡선에 맞춤, 몬스터_카탈로그.md 「레벨과 경험치」).
## hint는 지도와 추적 표시에 쓰는 대략적인 목표 지점(정확한 표식이 아니라 방향과 거리만 알려 준다).
## 자리는 지역 배치 상수에서 구한다(지도를 넓혀도 따라간다). 마을 안 자리는 마을 가운데에서 잰 거리다.

const QUESTS := {
	&"main_signal": {
		"title": "구조 신호", "type": "메인",
		"steps": [
			{"text": "구조 신호를 따라 동쪽의 정착지를 찾는다", "type": &"area", "target": &"percy", "need": 1,
				"hint": FieldLayout.TOWN_GATE},
			{"text": "퍼시 광장의 의뢰 게시판 옆, 의뢰 담당자 카일과 이야기한다", "type": &"talk", "target": &"clerk", "need": 1,
				"hint": FieldLayout.TOWN_CENTER + Vector2(-13, 5)},
			{"text": "통신탑을 고칠 돌비늘 조각 3개를 모은다 — 북동 초원의 바위등 돌격수", "type": &"item",
				"target": &"stone_scale", "need": 3, "hint": FieldLayout.MEADOW_CENTER},
			{"text": "무기 공방의 대장장이 도르가에게 돌비늘 조각을 건넨다", "type": &"talk", "target": &"smith", "need": 1,
				"consume": {&"stone_scale": 3}, "hint": FieldLayout.TOWN_CENTER + Vector2(19, 15)},
		],
		"reward": {"xp": 1080, "silver": 600},
		"done_text": "통신탑이 다시 신호를 보내기 시작했다. 그런데 남서쪽 늪길로 오던 탐사대의 신호가 끊겼다.",
	},
	&"mire_maw_hunt": {
		"title": "늪의 구렁", "type": "메인",
		"steps": [
			{"text": "남서쪽 늪길에서 끊긴 탐사대 신호 — 늪을 잘 아는 사냥꾼 노라에게 묻는다", "type": &"talk",
				"target": &"hunter", "need": 1, "hint": FieldLayout.TOWN_CENTER + Vector2(-36, -8)},
			{"text": "늪 연못 너머 구렁에 사는 늪턱 구렁을 쓰러뜨린다 — 구렁 동쪽 둔덕의 거점에서 쉬어 갈 것", "type": &"boss",
				"target": &"mire_maw", "need": 1, "hint": FieldLayout.MAW_CENTER, "radius": 30.0},
			{"text": "의뢰 담당자 카일에게 알린다", "type": &"talk", "target": &"clerk", "need": 1, "hint": FieldLayout.TOWN_CENTER + Vector2(-13, 5)},
		],
		"reward": {"xp": 2160, "silver": 1250},
		"done_text": "남서쪽 늪길이 다시 열렸다. 늪길로 짐마차가 다니기 시작했다. 이 개발 빌드의 메인 이야기는 여기까지다.",
	},
	&"rabbit_trouble": {
		"title": "길목의 토끼 소동", "type": "지역", "giver": &"clerk",
		"steps": [
			{"text": "살인토끼 6마리를 처치한다 — 강하 지점과 다리 사이 풀숲", "type": &"kill", "target": &"killer_rabbit",
				"need": 6, "hint": Vector2(-84, 30) * FieldLayout.SCALE},
			{"text": "의뢰 담당자 카일에게 보고한다", "type": &"talk", "target": &"clerk", "need": 1, "hint": FieldLayout.TOWN_CENTER + Vector2(-13, 5)},
		],
		"reward": {"xp": 485, "silver": 400},
		"done_text": "길이 조금은 안전해졌다.",
	},
	&"herb_basket": {
		"title": "잃어버린 약초 바구니", "type": "인물", "giver": &"innkeeper",
		"steps": [
			{"text": "남서쪽 늪 연못가에서 약초 바구니를 찾는다 — 포자 사수를 조심할 것", "type": &"item",
				"target": &"herb_basket", "need": 1, "hint": FieldLayout.POND_CENTER},
			{"text": "여관 주인 마르타에게 바구니를 돌려준다", "type": &"talk", "target": &"innkeeper", "need": 1,
				"consume": {&"herb_basket": 1}, "hint": FieldLayout.TOWN_CENTER + Vector2(-15, -10)},
		],
		"reward": {"xp": 380, "silver": 150, "consumables": {&"field_suture": 2}},
		"done_text": "마르타가 약초로 만든 봉합제를 나눠 주었다.",
	},
}


static func has(id: StringName) -> bool:
	return QUESTS.has(id)


static func get_quest(id: StringName) -> Dictionary:
	return QUESTS.get(id, {})


static func title(id: StringName) -> String:
	return String(QUESTS[id].title) if QUESTS.has(id) else String(id)


static func steps(id: StringName) -> Array:
	return QUESTS[id].steps if QUESTS.has(id) else []


## 보상 한 줄: "경험치 90 · 금화 4 · 은화 0" (은화는 큰 단위부터, 소모품은 이름과 개수)
static func reward_text(reward: Dictionary) -> String:
	var parts: Array[String] = []
	if int(reward.get("xp", 0)) > 0:
		parts.append("경험치 %d" % int(reward.xp))
	if int(reward.get("silver", 0)) > 0:
		parts.append(Money.text(int(reward.silver)))
	var cons: Dictionary = reward.get("consumables", {})
	for cid in cons:
		var c := GameDB.consumable(cid)
		parts.append("%s %d" % [c.display_name if c else String(cid), int(cons[cid])])
	return " · ".join(parts) if not parts.is_empty() else "없음"


## 그 의뢰의 보상 한 줄
static func reward_text_of(id: StringName) -> String:
	return reward_text(get_quest(id).get("reward", {}))
