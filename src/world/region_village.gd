class_name RegionVillage
extends Node3D
## 지역 마을의 시설(사장님 결정: 지역마다 마을이 하나씩 있고, 마을마다 대장간이 있다. 금전점도 둔다).
## 1지역은 퍼시 마을(PercyTown, 무기 공방이 대장간이고 금전점은 광장 북쪽 노점)이다. 다른 지역은 이 표의 자리에
## 대장간·금전점 노점(VillageStall)과 주인(TownNpc.VILLAGE_NPCS)을 세운다. 세디아는 푸른 샘(오아시스) 마을(사장님 결정),
## 밀림은 도착 거점(관문 야영지)이다. 포르스 시티는 홀로그램 마을, 파레고는 블록 마을이다.
## RegionWorld가 지역을 다 만든 뒤에 붙인다(지역 장면 파일은 건드리지 않고 이 표만 늘리면 된다).

## 지역 → {name: 마을 이름, center: 마을 한가운데(x, z), npcs: 주인 id → 한가운데에서 떨어진 자리(x, z)}
## 주인은 한가운데(마당·거점 쪽)를 보고 서고, 노점은 주인 뒤(3.3m)에 선다. 포탈·천막·상자·물·나무를 비켜 둔다.
const VILLAGES := {
	# 푸른 샘 마을: 평평한 마당(DesertLayout.VILLAGE_RADIUS) 동쪽·북쪽 가장자리. 서쪽에 비콘(휴식 거점)과 샘이 있다.
	RegionDB.SEDIA: {"name": "푸른 샘 마을", "center": DesertLayout.OASIS_VILLAGE,
		"npcs": {&"sedia_smith": Vector2(8, 2), &"sedia_changer": Vector2(1, -8)}},
	RegionDB.JUNGLE: {"name": "밀림 관문", "center": JungleLayout.GATE,
		"npcs": {&"jungle_smith": Vector2(12, 8), &"jungle_changer": Vector2(3, 13)}},
	# 홀로그램 마을(4지역 포르스 시티): 마당 북쪽 양옆. 남쪽에 돌아가는 포탈, 가운데 아래에 거점(HoloVillage).
	RegionDB.CITY: {"name": "홀로그램 마을", "center": CityLayout.VILLAGE,
		"npcs": {&"city_smith": Vector2(11, -6), &"city_changer": Vector2(-11, -6)}},
	# 블록 마을(5지역 파레고): 마당 북쪽 양옆. 가운데에 블록 분수, 그 남쪽에 거점, 남쪽 끝에 돌아가는 포탈(ParegoVillage).
	RegionDB.PAREGO: {"name": "블록 마을", "center": ParegoLayout.VILLAGE,
		"npcs": {&"parego_smith": Vector2(11, -7), &"parego_changer": Vector2(-11, -7)}},
	# 움집 마을(6지역 식시티): 마당 북쪽 양옆. 가운데에 모닥불, 그 남쪽에 거점, 남쪽 입구 밖에 돌아가는 포탈(SikVillage).
	RegionDB.SIKCITY: {"name": "움집 마을", "center": SikLayout.VILLAGE,
		"npcs": {&"sik_smith": Vector2(11, -9), &"sik_changer": Vector2(-11, -9)}},
	# 죄수 은신처(7지역 세비(감옥)): 감옥에는 마을이 없어 환기구 너머 은신처를 마을로 친다(본부장 기본값). 가운데 남쪽에 거점.
	RegionDB.PRISON: {"name": "죄수 은신처", "center": PrisonLayout.HIDEOUT_CENTER,
		"npcs": {&"prison_smith": Vector2(4, -3), &"prison_changer": Vector2(-4, -3)}},
	# 저장 마을(8지역 「에#$이21^티*&!야」, 이름은 임시): 마당 북쪽 양옆. 가운데에 거점, 남쪽 끝에 세비로 돌아가는 포탈(BugWorld).
	RegionDB.BUG: {"name": "저장 마을", "center": BugLayout.VILLAGE,
		"npcs": {&"bug_smith": Vector2(10, -8), &"bug_changer": Vector2(-10, -8)}},
}
## 노점 간판 글자
const SIGNS := {&"forge": "대장간", &"changer": "금전점"}

## 주인: id → TownNpc
var npcs: Dictionary = {}
var stalls: Array[VillageStall] = []


static func has_village(region_id: StringName) -> bool:
	return VILLAGES.has(region_id)


static func village_name(region_id: StringName) -> String:
	return String(VILLAGES[region_id].name) if VILLAGES.has(region_id) else ""


func build(world: RegionWorld) -> void:
	var v: Dictionary = VILLAGES.get(world.region_id(), {})
	if v.is_empty():
		return
	var center: Vector2 = v.center
	var spots: Dictionary = v.npcs
	for id: StringName in spots:
		var def := TownNpc.def_of(id)
		var at: Vector2 = center + (spots[id] as Vector2)
		var to_center := center - at
		var xf := Transform3D(Basis(Vector3.UP, atan2(to_center.x, to_center.y)), world.ground_point(at))
		var service: StringName = def.get("service", &"")
		var stall := VillageStall.new().setup(
			VillageStall.Kind.FORGE if service == &"forge" else VillageStall.Kind.CHANGER, String(SIGNS.get(service, "")))
		stall.transform = xf
		add_child(stall)
		stalls.append(stall)
		var npc := TownNpc.new()
		npc.setup(id)
		npc.transform = xf
		add_child(npc)
		npcs[id] = npc


## 하는 일(forge·changer)이 같은 주인(없으면 null)
func npc_for(service: StringName) -> TownNpc:
	for id: StringName in npcs:
		var npc: TownNpc = npcs[id]
		if npc.service == service:
			return npc
	return null
