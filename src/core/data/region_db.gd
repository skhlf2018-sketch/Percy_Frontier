class_name RegionDB
extends RefCounted
## 이어진 세계의 지역 목록(기획서 §12). 지역 id·이름·보스와 지역 안의 장소 이름을 한곳에서 찾는다.
## 지역 사이는 보스 포탈로 오간다: 앞 지역의 보스를 쓰러뜨린 캐릭터에게만 포탈이 보이고 탈 수 있다(RegionPortal).
## 실내 구역(대피라미드 안)도 지역 하나로 다룬다: 바깥 지역(parent)의 문으로 드나들고, 지도·거점·저장이 따로 있다.

const PERCY := &"percy_outskirts"
const SEDIA := &"sedia"
## 세디아의 대피라미드 안(미로와 스핑크스의 방). 피라미드 입구의 문으로 드나든다.
const PYRAMID := &"sedia_pyramid"
## 3지역 써디 정글. 스핑크스를 쓰러뜨린 캐릭터만 스핑크스의 방 포탈로 들어온다.
const JUNGLE := &"jungle"
## 4지역 포르스 시티(미래도시). 「동물의 왕-국」을 쓰러뜨린 캐릭터만 짐승왕의 광장 포탈로 들어온다.
const CITY := &"city"
## 포르스 시티의 기계성 안(꺼지는 바닥·화살 함정, 보스 「파멸된 로봇」). 도시 북쪽 성문으로 드나든다.
const CITADEL := &"city_citadel"
## 5지역 파레고(블록 장난감 세상). 「파멸된 로봇」을 쓰러뜨린 캐릭터만 기계성 왕좌의 방 포탈로 들어온다.
## 보스 「거대 렉오」(사장님이 지은 이름)는 북쪽 블록성 안뜰에 있다. 쓰러뜨린 캐릭터에게 안뜰의 식시티 포탈이 열린다.
const PAREGO := &"parego"
## 6지역 식시티(과거·옛날 형식의 세상, 사장님이 지은 이름). 「거대 렉오」를 쓰러뜨린 캐릭터만 블록성 안뜰 포탈로 들어온다.
## 고인돌 제단 싸움터에서 부하 보스 「추장추장 고~추장」을 쓰러뜨리면 진짜 보스 「고추장고추장 초~고추장」이 나온다.
## 지역 보스(처치 기록·보상·칭호·해골 표식)는 진짜 보스다.
const SIKCITY := &"sikcity"
## 식시티 고인돌 제단 밑의 더 옛날 세상(공룡이 산다, 지역 이름은 사장님이 지은 그대로 깨진 글자 「식#@싯2347..?티」).
## 고~추장을 잡고 고추장 무기를 가방에 넣으면 바닥이 꺼져 떨어진다(GochuGhostFall). 끝의 둥지에서 진짜 보스 「초~고추장」과 싸운다.
## 실내 구역처럼 다룬다(바깥 지역 = 식시티): 제단의 꺼진 구멍·덩굴로 드나들고, 지도·거점·저장이 따로 있다.
const SIK_DEEP := &"sikcity_deep"
## 7지역 「세비」(사장님이 지은 이름, 사장님 말: 감옥 안에서 시작해 탈옥한다). 「초~고추장」을 쓰러뜨린 캐릭터만 식시티 고인돌 제단 앞·
## 초~고추장의 둥지 포탈로 들어온다(타면 붙잡혀 감방에서 눈을 뜬다). 보스 「교도관 대표」를 쓰러뜨려야 정문이 열리고 밖으로 나간다.
## 감옥 안은 실내지만 지역 하나로 다룬다(바깥 지역이 없다 — 들어가면 탈옥하기 전에는 나갈 수 없다).
const PRISON := &"prison"
## 8지역(챕터 8) 고장 난 게임처럼 생긴 세상(사장님 결정). 이름 「에#$이21^티*&!야」는 사장님이 지은 그대로(일부러 깨진 글자 — 게임 안에서
## 글자 하나도 바꾸지 않는다. 바꿀 때는 REGIONS의 name 한 곳만).
## 「교도관 대표」를 쓰러뜨린 캐릭터만 세비 정문 앞 광장의 포탈로 들어온다. 보스 「오류」(이름 임시)는 북쪽 「오류의 방」에 있다.
## 땅이 네모로 깨져 있고 글자가 깨져 있다. 4지역의 깨진 이름 로봇과 식#@싯2347..?티의 깨진 이름은 여기서 새어 나간 것이다.
const BUG := &"bugworld"

## id → {name, number(지역 번호), boss, unlock_boss(이 지역으로 가는 포탈을 여는 보스),
##   parent(실내 구역이면 바깥 지역), subtitle(처음 들어갈 때의 알림 아랫줄)}
const REGIONS := {
	PERCY: {"name": "퍼시 외곽권", "number": 1, "boss": &"mire_maw", "unlock_boss": &""},
	SEDIA: {"name": "세디아", "number": 2, "boss": &"sphinx", "unlock_boss": &"mire_maw"},
	PYRAMID: {"name": "대피라미드", "number": 2, "boss": &"sphinx", "unlock_boss": &"", "parent": SEDIA,
		"subtitle": "세디아 · 스핑크스가 잠든 미로"},
	JUNGLE: {"name": "써디 정글", "number": 3, "boss": &"beast_kingdom", "unlock_boss": &"sphinx",
		"subtitle": "3지역 · 숨 막히는 초록의 바다"},
	CITY: {"name": "포르스 시티", "number": 4, "boss": &"ruined_robot", "unlock_boss": &"beast_kingdom",
		"subtitle": "4지역 · 홀로그램이 빛나는 미래도시"},
	CITADEL: {"name": "기계성", "number": 4, "boss": &"ruined_robot", "unlock_boss": &"", "parent": CITY,
		"subtitle": "포르스 시티 · 파멸된 로봇이 잠든 성"},
	PAREGO: {"name": "파레고", "number": 5, "boss": &"giant_reko", "unlock_boss": &"ruined_robot",
		"subtitle": "5지역 · 알록달록 블록으로 지은 세상"},
	SIKCITY: {"name": "식시티", "number": 6, "boss": &"cho_gochujang", "unlock_boss": &"giant_reko",
		"subtitle": "6지역 · 고인돌이 선 아주 먼 옛날의 세상"},
	SIK_DEEP: {"name": "식#@싯2347..?티", "number": 6, "boss": &"cho_gochujang", "unlock_boss": &"", "parent": SIKCITY,
		"subtitle": "식시티 · 땅 밑의 더더더 옛날 세상, 공룡이 산다"},
	PRISON: {"name": "세비", "number": 7, "boss": &"warden_chief", "unlock_boss": &"cho_gochujang",
		"subtitle": "7지역 · 감방에서 눈을 떴다 — 손전등을 피해 탈옥하라"},
	BUG: {"name": "에#$이21^티*&!야", "number": 8, "boss": &"glitch_error", "unlock_boss": &"warden_chief",
		"subtitle": "8지역 · 땅이 네모로 깨지고 글자가 깨진 세상"},
}
## 지역 순서
const ORDER: Array[StringName] = [PERCY, SEDIA, PYRAMID, JUNGLE, CITY, CITADEL, PAREGO, SIKCITY, SIK_DEEP, PRISON, BUG]
## 지역의 경험치 배수: 지역 레벨을 넓힐 때(사장님 결정, 예전의 약 3배) 그 지역 몬스터 경험치를 예전 값에서 키운 배수.
## 몬스터 경험치는 데이터(.tres)에 이미 곱해져 있고, 여기 값은 장소·새 지역 발견 경험치에 곱한다(실내 구역은 바깥 지역 값).
## 6지역 식시티는 파레고(62)에서 지역 가운데 레벨이 오른 비율(Lv 86 → 118, ×1.37)만큼 올린 85.
## 7지역 감옥은 식시티(85)에서 지역 가운데 레벨이 오른 비율(Lv 118 → 163, ×1.38)만큼 올린 117.
## 8지역 「에#$이21^티*&!야」은 감옥(117)에서 지역 가운데 레벨이 오른 비율(Lv 163 → 200, ×1.23)만큼 올린 144.
const XP_SCALE := {PERCY: 5.4, SEDIA: 16.0, JUNGLE: 17.0, CITY: 44.0, PAREGO: 62.0, SIKCITY: 85.0, PRISON: 117.0, BUG: 144.0}
## 지역 배치의 판: 1 = 0.5까지(작은 지도), 2 = 넓이 8배로 넓힌 지도. 저장에 남겨 예전 저장을 옮길 때 쓴다.
const LAYOUT_VERSION := 2


## 지역의 반쪽 크기(m). 지역은 원점을 가운데로 한 변 2 × half_extent인 정사각형이다.
static func half_extent(id: StringName) -> float:
	match id:
		PERCY:
			return FieldLayout.HALF_SIZE
		SEDIA:
			return DesertLayout.HALF_SIZE
		PYRAMID:
			var h := PyramidLayout.half_extent()
			return maxf(h.x, h.y)
		JUNGLE:
			return JungleLayout.HALF_SIZE
		CITY:
			return CityLayout.HALF_SIZE
		CITADEL:
			var c := CitadelLayout.half_extent()
			return maxf(c.x, c.y)
		PAREGO:
			return ParegoLayout.HALF_SIZE
		SIKCITY:
			return SikLayout.HALF_SIZE
		SIK_DEEP:
			var d := SikDeepLayout.half_extent()
			return maxf(d.x, d.y)
		PRISON:
			var pr := PrisonLayout.half_extent()
			return maxf(pr.x, pr.y)
		BUG:
			return BugLayout.HALF_SIZE
	return 256.0


## 예전 판(LAYOUT_VERSION 1)의 좌표를 지금 지도로 옮기는 배율(장소 사이 거리가 이만큼 늘었다)
static func legacy_scale(id: StringName) -> float:
	match id:
		PERCY:
			return FieldLayout.SCALE
		SEDIA:
			return DesertLayout.SCALE
	return 1.0


static func has_region(id: StringName) -> bool:
	return REGIONS.has(id)


static func region_name(id: StringName) -> String:
	return String(REGIONS[id].name) if REGIONS.has(id) else "?"


static func region_number(id: StringName) -> int:
	return int(REGIONS[id].number) if REGIONS.has(id) else 0


## 이 지역으로 가는 포탈을 여는 보스(첫 지역은 없음)
static func unlock_boss(id: StringName) -> StringName:
	return REGIONS[id].unlock_boss if REGIONS.has(id) else &""


## 이 지역의 보스(없으면 &"")
static func boss_of(id: StringName) -> StringName:
	return REGIONS[id].boss if REGIONS.has(id) else &""


## 실내 구역이면 바깥 지역, 아니면 &""
static func parent_of(id: StringName) -> StringName:
	return REGIONS[id].get("parent", &"") if REGIONS.has(id) else &""


static func is_interior(id: StringName) -> bool:
	return parent_of(id) != &""


## 지역의 경험치 배수(XP_SCALE, 실내 구역은 바깥 지역 값, 모르는 지역은 1지역 값)
static func xp_scale(id: StringName) -> float:
	var outer := parent_of(id)
	var key := outer if outer != &"" else id
	return float(XP_SCALE.get(key, XP_SCALE[PERCY]))


## 처음 들어갈 때 알림의 아랫줄(정해 두지 않았으면 "n지역")
static func region_subtitle(id: StringName) -> String:
	if not REGIONS.has(id):
		return ""
	return String(REGIONS[id].get("subtitle", "%d지역" % region_number(id)))


## 지역 안의 장소: id → 이름
static func areas(id: StringName) -> Dictionary:
	match id:
		PERCY:
			return FieldWorld.AREAS
		SEDIA:
			return DesertLayout.AREAS
		PYRAMID:
			return PyramidLayout.AREAS
		JUNGLE:
			return JungleLayout.AREAS
		CITY:
			return CityLayout.AREAS
		CITADEL:
			return CitadelLayout.AREAS
		PAREGO:
			return ParegoLayout.AREAS
		SIKCITY:
			return SikLayout.AREAS
		SIK_DEEP:
			return SikDeepLayout.AREAS
		PRISON:
			return PrisonLayout.AREAS
		BUG:
			return BugLayout.AREAS
	return {}


## 모든 지역의 장소 수(탐사 기록의 "발견한 지역 n / 전체")
static func area_count() -> int:
	var n := 0
	for id in ORDER:
		n += areas(id).size()
	return n


## 장소 이름(어느 지역이든). 모르면 id 그대로.
static func area_name(area_id: StringName) -> String:
	for id in ORDER:
		var a := areas(id)
		if a.has(area_id):
			return String(a[area_id])
	return String(area_id)


## 장소가 속한 지역(모르면 &"")
static func region_of_area(area_id: StringName) -> StringName:
	for id in ORDER:
		if areas(id).has(area_id):
			return id
	return &""
