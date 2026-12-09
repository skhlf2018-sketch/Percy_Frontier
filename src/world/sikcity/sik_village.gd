class_name SikVillage
extends Node3D
## 식시티의 「움집 마을」: 도착 지점이자 이 지역의 마을(사장님 결정: 지역마다 마을 하나와 대장간).
## - 움집 여섯이 마당을 둥글게 둘러싸고, 마을 둘레에 돌담(남쪽 입구와 길 쪽은 트였다), 북동쪽에 망루, 서쪽에 토템 기둥.
## - 마당 가운데 모닥불(밤에 더 밝다), 그 남쪽에 거점 「움집 마을」(휴식·부활·저장), 남쪽 입구에 매머드 상아 아치.
## - 대장간·금전점 노점과 주인은 RegionVillage가 세운다(마당 북쪽 양옆). 남쪽 끝에 블록성으로 돌아가는 포탈(SikWorld).

const HUTS := [Vector2(-26, -20), Vector2(26, -20), Vector2(-33, 4), Vector2(33, 4), Vector2(-22, 26), Vector2(22, 26)]
const WALL_RADIUS := 44.0

var center := Vector3.ZERO
var supply: SupplyPoint
var fire_light: OmniLight3D
var hut_count: int = 0
var wall_count: int = 0

var _flames: CPUParticles3D


func build(world: SikWorld) -> void:
	name = "HutVillage"
	var c := SikLayout.VILLAGE
	center = world.ground_point(c)
	var decor := world.decor
	for i in HUTS.size():
		decor.hut(c + (HUTS[i] as Vector2), c, i % 3)
		hut_count += 1
	# 돌담: 마을 둘레를 3m 칸으로 두르되 남쪽 입구(포탈)와 북동쪽 길은 비운다.
	var n := int(TAU * WALL_RADIUS / 3.0)
	var path_dir := (Vector2(-190, 240) - c).normalized()
	for i in n:
		var a := TAU * (float(i) + 0.5) / float(n)
		var dir := Vector2(sin(a), -cos(a))
		if dir.y > 0.9 or dir.dot(path_dir) > 0.94:
			continue
		var at := c + dir * WALL_RADIUS
		var y := world.terrain.height_at(at.x, at.y)
		var yaw := atan2(-dir.x, -dir.y) + PI * 0.5
		decor._add("wall:%d" % (i % 3), SikKit.stone_wall(i % 3), Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, y, at.y)),
			MeshKit.solid_material(), SikDecor.TREE_END)
		decor._box(Vector3(at.x, y + 0.6, at.y), Vector3(3.1, 1.2, 0.9), yaw)
		wall_count += 1
	decor._solid("watchtower", SikKit.watchtower(), c + Vector2(30, -30), PI * 0.75)
	decor._box(Vector3(c.x + 30.0, world.terrain.height_at(c.x + 30.0, c.y - 30.0) + 3.0, c.y - 30.0), Vector3(2.8, 6.0, 2.8))
	decor._solid("totem", SikKit.totem(), c + Vector2(-16, -4), -PI * 0.5)
	decor._cyl(Vector3(c.x - 16.0, world.terrain.height_at(c.x - 16.0, c.y - 4.0) + 2.4, c.y - 4.0), 0.45, 4.8)
	var arch := c + Vector2(0, WALL_RADIUS - 2.0)
	decor._add("tusk_arch", SikKit.tusk_arch(), Transform3D(Basis(), world.ground_point(arch)), null, SikDecor.TREE_END)
	# 마당 가운데 모닥불
	decor._solid("fire_pit", SikKit.fire_pit(), c, 0.0)
	fire_light = OmniLight3D.new()
	fire_light.name = "FireLight"
	fire_light.light_color = Color(1.0, 0.55, 0.22)
	fire_light.light_energy = 1.2
	fire_light.omni_range = 14.0
	fire_light.shadow_enabled = false
	fire_light.position = center + Vector3.UP * 1.2
	add_child(fire_light)
	_flames = CPUParticles3D.new()
	_flames.name = "Flames"
	_flames.amount = 26
	_flames.lifetime = 0.7
	_flames.direction = Vector3.UP
	_flames.spread = 12.0
	_flames.gravity = Vector3(0, 2.5, 0)
	_flames.initial_velocity_min = 0.6
	_flames.initial_velocity_max = 1.4
	_flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_flames.emission_sphere_radius = 0.35
	_flames.scale_amount_min = 0.25
	_flames.scale_amount_max = 0.5
	var quad := QuadMesh.new()
	quad.size = Vector2(0.6, 0.8)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.vertex_color_use_as_albedo = true
	fm.albedo_color = Color(1.0, 0.6, 0.2)
	quad.material = fm
	_flames.mesh = quad
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.4, 0.9))
	ramp.set_color(1, Color(0.9, 0.2, 0.05, 0.0))
	_flames.color_ramp = ramp
	_flames.position = center + Vector3.UP * 0.5
	add_child(_flames)
	supply = SupplyPoint.new()
	supply.name = "Supply_hut_village"
	supply.label_text = "움집 마을"
	supply.position = center + Vector3(-4.0, 0, 10.0)
	add_child(supply)


## 밤의 정도(0..1)에 맞춰 모닥불을 밝힌다.
func set_night(amount: float) -> void:
	if fire_light:
		fire_light.light_energy = lerpf(1.0, 3.2, amount)
		fire_light.omni_range = lerpf(12.0, 20.0, amount)
