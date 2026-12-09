class_name Searchlight
extends Node3D
## 감시탑 탐조등(7지역 감옥 마당): 탑 꼭대기에서 마당 바닥의 둥근 빛(반지름 BEAM_RADIUS m)을 두 점 사이로 천천히 훑는다.
## 빛에 걸리면(숨을 곳이 아닌 데서) 경보가 울리고 탑의 사수가 겨눈다. 경보 중에는 빛이 플레이어를 따라온다.
## 빛이 어디를 비추는지는 시각만으로 정해진다(beam_point, 화면 없이 테스트한다).

const BEAM_RADIUS := 4.2
## 두 점 사이를 한 번 오가는 시간(초)
const PERIOD := 16.0
const FOLLOW_SPEED := 6.5

## 빛이 오가는 두 점(마당 바닥, 월드 좌표)
var from_point := Vector3.ZERO
var to_point := Vector3.ZERO
## 탑 위의 사수(없을 수도 있다)
var gunner: Enemy = null
var alarm: PrisonAlarm = null
var player: Player = null
## 지금 빛이 닿는 바닥 자리
var beam_at := Vector3.ZERO
var phase: float = 0.0

var _light: SpotLight3D
var _disk: MeshInstance3D
var _beam: MeshInstance3D
var _cooldown: float = 0.0


func setup(top: Vector3, a: Vector3, b: Vector3, phase_offset: float) -> void:
	position = top
	from_point = a
	to_point = b
	phase = phase_offset
	beam_at = beam_point(0.0)


## 시각 t(초)에 빛이 닿는 자리(두 점 사이를 부드럽게 오간다)
func beam_point(t: float) -> Vector3:
	var k := 0.5 - 0.5 * cos(TAU * (t / PERIOD + phase))
	return from_point.lerp(to_point, k)


func _ready() -> void:
	_light = SpotLight3D.new()
	_light.light_color = Color(0.95, 0.97, 1.0)
	_light.light_energy = 14.0
	_light.spot_range = 40.0
	_light.spot_angle = 9.0
	_light.spot_angle_attenuation = 0.4
	_light.shadow_enabled = false
	add_child(_light)
	# 등 몸체
	var head := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.45
	cm.bottom_radius = 0.6
	cm.height = 0.9
	head.mesh = cm
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(0.12, 0.12, 0.13)
	hm.metallic = 0.6
	hm.roughness = 0.4
	head.material_override = hm
	head.name = "Lamp"
	add_child(head)
	# 바닥의 둥근 빛 자국(어둠 속에서 잘 보이게)
	_disk = MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = BEAM_RADIUS
	dm.bottom_radius = BEAM_RADIUS
	dm.height = 0.02
	dm.radial_segments = 32
	_disk.mesh = dm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.85, 0.9, 1.0, 0.18)
	_disk.material_override = m
	_disk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_disk.top_level = true
	add_child(_disk)
	# 빛줄기(탑에서 바닥까지 옅은 원뿔)
	_beam = MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.35
	bm.bottom_radius = BEAM_RADIUS * 0.9
	bm.height = 1.0
	bm.radial_segments = 16
	bm.cap_top = false
	bm.cap_bottom = false
	_beam.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.cull_mode = BaseMaterial3D.CULL_BACK
	bmat.albedo_color = Color(0.8, 0.88, 1.0, 0.016)
	_beam.material_override = bmat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.top_level = true
	add_child(_beam)
	_aim()


## 플레이어가 빛 안에 있는지(숨을 곳이면 아니다)
func covers(p: Player) -> bool:
	if p == null or not is_instance_valid(p) or not p.alive:
		return false
	if PrisonGuard.player_hidden(p) or PrisonGuard.in_respawn_grace(p):
		return false
	var d := Vector2(p.global_position.x - beam_at.x, p.global_position.z - beam_at.z).length()
	return d <= BEAM_RADIUS


func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	var want := beam_point(GameState.play_time)
	if alarm and alarm.is_active() and player and is_instance_valid(player) and player.alive \
			and PrisonLayout.kind_at(PrisonLayout.cell_at(Vector2(player.global_position.x, player.global_position.z))) in ["Y", "R"]:
		want = Vector3(player.global_position.x, 0.0, player.global_position.z)
	beam_at = beam_at.move_toward(want, FOLLOW_SPEED * delta) if beam_at.distance_to(want) < 30.0 else want
	_aim()
	if player and covers(player) and _cooldown <= 0.0:
		_cooldown = 1.0
		spot(player)


## 빛에 걸렸다: 경보, 사수가 겨눈다.
func spot(p: Player) -> void:
	if alarm:
		alarm.raise(beam_at, "탐조등에 걸렸다! 감시탑 사수가 겨눈다 — 담이나 건물 뒤로 숨어라")
	if gunner and is_instance_valid(gunner) and gunner.is_alive():
		gunner.alert(p)


func _aim() -> void:
	if _light == null:
		return
	var top := global_position if is_inside_tree() else position
	var to := beam_at - top
	if to.length_squared() > 0.01:
		var up := Vector3.UP if absf(to.normalized().y) < 0.98 else Vector3.BACK
		_light.global_transform = Transform3D(Basis.looking_at(to.normalized(), up), top) if is_inside_tree() else _light.transform
	if _disk:
		_disk.global_position = beam_at + Vector3.UP * 0.04
	if _beam and is_inside_tree():
		var length := to.length()
		var mid := top + to * 0.5
		var dir := to.normalized()
		var basis := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.BACK) * Basis(Vector3.RIGHT, PI * 0.5)
		_beam.global_transform = Transform3D(basis * Basis.from_scale(Vector3(1.0, length, 1.0)), mid)
