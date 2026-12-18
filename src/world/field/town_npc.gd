class_name TownNpc
extends Interactable
## 마을 주민(기획서 §18.3). 다가가면 이름과 역할이 보이고, 상호작용(E)하면 대화가 열린다.
## 가까이 오면 플레이어 쪽으로 고개를 돌리고, 말하는 동안 손짓을 한다.
## 퍼시 주민은 NPCS(마을 spots에 선다, FieldWorld), 다른 지역 마을의 주민은 VILLAGE_NPCS(RegionVillage가 세운다).

## 퍼시 주민 정의: 이름, 역할, 서 있는 자리(마을 spots 이름), 외형
const NPCS := {
	&"changer": {"name": "모아", "role": "금전점 · 돈 바꾸기", "spot": "changer",
		"look": {"build": 0, "skin": 1, "hair_style": 2, "hair_color": 4, "outfit": 5, "accent": 3, "gear": 0}},
	&"clerk": {"name": "카일", "role": "의뢰 담당자", "spot": "clerk",
		"look": {"build": 1, "skin": 1, "hair_style": 0, "hair_color": 2, "outfit": 1, "accent": 2, "gear": 0}},
	&"innkeeper": {"name": "마르타", "role": "여관 「첫 등불」 주인", "spot": "innkeeper",
		"look": {"build": 2, "skin": 0, "hair_style": 1, "hair_color": 4, "outfit": 3, "accent": 4, "gear": 2}},
	&"merchant": {"name": "벤", "role": "잡화상", "spot": "merchant",
		"look": {"build": 2, "skin": 2, "hair_style": 4, "hair_color": 0, "outfit": 2, "accent": 0, "gear": 0}},
	&"smith": {"name": "도르가", "role": "대장장이 · 무기 공방", "spot": "smith",
		"look": {"build": 2, "skin": 3, "hair_style": 3, "hair_color": 0, "outfit": 4, "accent": 0, "gear": 1}},
	&"researcher": {"name": "이렌", "role": "공명 연구자", "spot": "researcher",
		"look": {"build": 1, "skin": 4, "hair_style": 2, "hair_color": 3, "outfit": 6, "accent": 1, "gear": 1}},
	&"guard": {"name": "하롤드", "role": "정문 경비", "spot": "gate_guard",
		"look": {"build": 2, "skin": 1, "hair_style": 4, "hair_color": 1, "outfit": 0, "accent": 3, "gear": 0}},
	&"hunter": {"name": "노라", "role": "사냥꾼", "spot": "hunter",
		"look": {"build": 1, "skin": 2, "hair_style": 1, "hair_color": 0, "outfit": 7, "accent": 2, "gear": 3}},
}

## 다른 지역 마을의 주민: 지역, 하는 일(service: forge 대장간 · changer 금전점), 이름, 역할, 외형.
## 서는 자리는 RegionVillage.VILLAGES에 있다.
const VILLAGE_NPCS := {
	&"sedia_smith": {"region": RegionDB.SEDIA, "service": &"forge", "name": "바르텐", "role": "대장장이 · 푸른 샘 대장간",
		"look": {"build": 2, "skin": 3, "hair_style": 4, "hair_color": 1, "outfit": 4, "accent": 2, "gear": 1}},
	&"sedia_changer": {"region": RegionDB.SEDIA, "service": &"changer", "name": "미나", "role": "금전점 · 돈 바꾸기",
		"look": {"build": 1, "skin": 2, "hair_style": 1, "hair_color": 0, "outfit": 3, "accent": 4, "gear": 0}},
	&"jungle_smith": {"region": RegionDB.JUNGLE, "service": &"forge", "name": "토가", "role": "대장장이 · 밀림 관문 대장간",
		"look": {"build": 2, "skin": 4, "hair_style": 3, "hair_color": 2, "outfit": 4, "accent": 0, "gear": 1}},
	&"jungle_changer": {"region": RegionDB.JUNGLE, "service": &"changer", "name": "루루", "role": "금전점 · 돈 바꾸기",
		"look": {"build": 0, "skin": 0, "hair_style": 2, "hair_color": 3, "outfit": 7, "accent": 1, "gear": 0}},
	# 4지역 포르스 시티의 홀로그램 마을: 주민이 홀로그램으로 보인다(CityWorld가 빛나는 홀로그램 재질을 입힌다).
	&"city_smith": {"region": RegionDB.CITY, "service": &"forge", "name": "바이트", "role": "대장장이 · 홀로그램 대장간",
		"look": {"build": 2, "skin": 1, "hair_style": 3, "hair_color": 1, "outfit": 4, "accent": 1, "gear": 1}},
	&"city_changer": {"region": RegionDB.CITY, "service": &"changer", "name": "픽셀", "role": "금전점 · 돈 바꾸기",
		"look": {"build": 1, "skin": 2, "hair_style": 1, "hair_color": 3, "outfit": 6, "accent": 3, "gear": 0}},
	# 5지역 파레고의 블록 마을: 블록으로 지은 장난감 노점(ParegoWorld가 노점을 플라스틱으로 바꾼다).
	&"parego_smith": {"region": RegionDB.PAREGO, "service": &"forge", "name": "뚝딱", "role": "대장장이 · 블록 대장간",
		"look": {"build": 2, "skin": 0, "hair_style": 4, "hair_color": 4, "outfit": 4, "accent": 2, "gear": 1}},
	&"parego_changer": {"region": RegionDB.PAREGO, "service": &"changer", "name": "알록", "role": "금전점 · 돈 바꾸기",
		"look": {"build": 0, "skin": 3, "hair_style": 2, "hair_color": 1, "outfit": 3, "accent": 0, "gear": 0}},
	# 6지역 식시티의 움집 마을: 짐승 가죽을 걸친 마을 사람(가상의 선사 마을).
	&"sik_smith": {"region": RegionDB.SIKCITY, "service": &"forge", "name": "돌쇠", "role": "대장장이 · 움집 대장간",
		"look": {"build": 2, "skin": 3, "hair_style": 3, "hair_color": 0, "outfit": 4, "accent": 0, "gear": 1}},
	&"sik_changer": {"region": RegionDB.SIKCITY, "service": &"changer", "name": "조개", "role": "금전점 · 돈 바꾸기",
		"look": {"build": 1, "skin": 2, "hair_style": 1, "hair_color": 0, "outfit": 7, "accent": 4, "gear": 0}},
	# 7지역 세비(감옥)의 죄수 은신처: 먼저 갇혀 있던 죄수들(이름은 임시).
	&"prison_smith": {"region": RegionDB.PRISON, "service": &"forge", "name": "땜쟁이", "role": "대장장이 · 은신처 대장간",
		"look": {"build": 2, "skin": 1, "hair_style": 0, "hair_color": 2, "outfit": 2, "accent": 3, "gear": 1}},
	&"prison_changer": {"region": RegionDB.PRISON, "service": &"changer", "name": "동전쥐", "role": "금전점 · 돈 바꾸기",
		"look": {"build": 0, "skin": 2, "hair_style": 2, "hair_color": 3, "outfit": 5, "accent": 1, "gear": 0}},
	# 8지역 「에#$이21^티*&!야」의 저장 마을: 고장 난 세상에서도 멀쩡히 남은 두 사람(이름은 임시).
	&"bug_smith": {"region": RegionDB.BUG, "service": &"forge", "name": "고침이", "role": "대장장이 · 저장 마을 대장간",
		"look": {"build": 2, "skin": 0, "hair_style": 1, "hair_color": 1, "outfit": 3, "accent": 2, "gear": 1}},
	&"bug_changer": {"region": RegionDB.BUG, "service": &"changer", "name": "되돌이", "role": "금전점 · 돈 바꾸기",
		"look": {"build": 1, "skin": 1, "hair_style": 3, "hair_color": 2, "outfit": 6, "accent": 0, "gear": 0}},
}

var npc_id: StringName
var display_name: String = ""
var role: String = ""
## 하는 일: &"forge"(대장간) · &"changer"(금전점) · &""(퍼시 주민은 id로 나눈다)
var service: StringName = &""
## 이 주민이 사는 지역(대장간이 만드는 무기가 지역마다 다르다)
var region: StringName = RegionDB.PERCY
var model: HumanoidModel

var _player: Node3D
var _talk_left: float = 0.0


static func has_npc(id: StringName) -> bool:
	return NPCS.has(id) or VILLAGE_NPCS.has(id)


static func def_of(id: StringName) -> Dictionary:
	return NPCS.get(id, VILLAGE_NPCS.get(id, {}))


func setup(id: StringName) -> void:
	npc_id = id
	var d := def_of(id)
	display_name = d.name
	role = d.role
	service = d.get("service", &"changer" if id == &"changer" else &"")
	region = d.get("region", RegionDB.PERCY)
	name = "Npc_" + String(id)
	label_text = "%s · %s" % [display_name, role]
	prompt = "%s와(과) 대화" % display_name


func _build() -> void:
	if npc_id == &"":
		return
	model = HumanoidModel.new(def_of(npc_id).look)
	_add_internal(model)
	_add_solid_box(Vector3(0.6, 1.8, 0.6), Vector3(0, 0.9, 0))
	_add_trigger_box(Vector3(1.4, 2.0, 1.4), Vector3(0, 1.0, 0))
	_add_label(label_text, 2.25)


func interact(player: Node) -> void:
	_talk_left = 4.0
	if model:
		model.talking = true
	super.interact(player)


func _process(delta: float) -> void:
	if model == null:
		return
	if _talk_left > 0.0:
		_talk_left -= delta
		if _talk_left <= 0.0:
			model.talking = false
	if _player == null or not is_instance_valid(_player):
		var players := get_tree().get_nodes_in_group(&"player")
		_player = players[0] if players.size() > 0 else null
	if _player:
		var near := _player.global_position.distance_to(global_position) < 7.0
		model.look_target = _player if near else null
