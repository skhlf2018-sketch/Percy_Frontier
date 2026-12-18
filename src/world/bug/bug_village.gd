class_name BugVillage
extends Node3D
## 「에#$이21^티*&!야」의 「저장 마을」(이름은 임시): 도착 지점이자 이 지역의 마을(사장님 결정: 지역마다 마을 하나와 대장간).
## 고장 난 세상에서 멀쩡히 남은 곳이다 — 땅에 풀빛이 남아 있고, 집 넷이 마당을 둘러싼다. 가운데에 큰 「저장」 표지(빛나는 네모),
## 그 남쪽에 거점 「저장 마을」(휴식·부활·저장). 대장간·금전점 노점과 주인은 RegionVillage가 세운다(마당 북쪽 양옆).
## 남쪽 끝에 세비로 돌아가는 포탈(BugWorld).

const HOUSES := [Vector2(-20, -14), Vector2(20, -14), Vector2(-22, 12), Vector2(22, 12)]

var center := Vector3.ZERO
var supply: SupplyPoint
var lamp: OmniLight3D
var house_count: int = 0


func build(world: BugWorld) -> void:
	name = "SaveVillage"
	var c := BugLayout.VILLAGE
	center = world.ground_point(c)
	var body := StaticBody3D.new()
	body.name = "Houses"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color(0.86, 0.84, 0.78)
	var roof := StandardMaterial3D.new()
	roof.albedo_color = Color(0.55, 0.3, 0.25)
	for h: Vector2 in HOUSES:
		var at := world.ground_point(c + h)
		var to_c := c - (c + h)
		var basis := Basis(Vector3.UP, atan2(to_c.x, to_c.y))
		_mesh(Vector3(6, 3.4, 5), Transform3D(basis, at + Vector3.UP * 1.7), wall)
		_mesh(Vector3(6.6, 1.2, 5.6), Transform3D(basis, at + Vector3.UP * 4.0), roof)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(6, 4.6, 5)
		cs.shape = bs
		cs.transform = Transform3D(basis, at + Vector3.UP * 2.3)
		body.add_child(cs)
		house_count += 1
	# 가운데 「저장」 표지: 천천히 도는 빛나는 네모(깜빡이지 않는다)
	var mark := StandardMaterial3D.new()
	mark.albedo_color = Color(0.4, 0.85, 1.0)
	mark.emission_enabled = true
	mark.emission = Color(0.3, 0.75, 1.0)
	mark.emission_energy_multiplier = 1.2
	_mesh(Vector3(1.2, 1.2, 1.2), Transform3D(Basis(Vector3(1, 1, 0).normalized(), 0.6), center + Vector3.UP * 3.2), mark)
	var label := Label3D.new()
	label.text = "저장됨 ✓"
	label.font_size = 64
	label.pixel_size = 0.008
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = center + Vector3.UP * 4.6
	add_child(label)
	lamp = OmniLight3D.new()
	lamp.name = "VillageLamp"
	lamp.light_color = Color(0.6, 0.85, 1.0)
	lamp.light_energy = 1.0
	lamp.omni_range = 16.0
	lamp.position = center + Vector3.UP * 3.2
	add_child(lamp)
	supply = SupplyPoint.new()
	supply.name = "Supply_save_village"
	supply.label_text = "저장 마을"
	supply.position = center + Vector3(-4.0, 0, 9.0)
	add_child(supply)


func _mesh(size: Vector3, xf: Transform3D, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.transform = xf
	add_child(m)
	return m


## 밤의 정도(0..1)에 맞춰 마을 등불을 밝힌다.
func set_night(amount: float) -> void:
	if lamp:
		lamp.light_energy = lerpf(0.8, 2.6, amount)
