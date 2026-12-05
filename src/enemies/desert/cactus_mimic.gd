class_name CactusMimic
extends Enemy
## 선인장 괴물 공통(세디아, 기획서 §14.4 매복): 사막에 서 있는 선인장은 모두 몬스터다.
## - 선인장인 척하는 동안: 움직이지 않고, 눈·입이 보이지 않으며, 도감에 관찰로 오르지 않고, 머리 위 표시도 없다.
## - 가까이 오거나(데이터의 proximity_sense, 앉으면 75%), 맞거나, 바로 곁에서 총소리·폭발이 나면 깨어난다.
##   깨어나는 짧은 동안(뿌리를 뽑고 일어서는 동안)은 공격하지 않는다.
## - 싸움이 끝나 제자리로 돌아오면 잠시 뒤 다시 선인장인 척한다.
## 종별 동작은 하위 클래스(가시 선인장·통선인장·선인장 거인)가 뼈를 직접 움직여 만든다.

const WAKE_TIME := 0.8
const RESETTLE_TIME := 2.5
const NOISE_WAKE_DISTANCE := 9.0
const EYE_COLOR := Color(1.0, 0.85, 0.3)

## 선인장인 척하고 있다.
var disguised: bool = true
## 0 = 땅에 박힌 선인장, 1 = 일어선 괴물(동작에 쓴다)
var rise: float = 0.0

var _features: Array[Node3D] = []
var _settle: float = 0.0


func _on_body_built(rig_node: CreatureRig) -> void:
	for socket: StringName in [&"eye_l", &"eye_r"]:
		var eye := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.05 * _feature_scale()
		sm.height = 0.07 * _feature_scale()
		sm.radial_segments = 10
		sm.rings = 5
		eye.mesh = sm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = EYE_COLOR
		eye.material_override = m
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rig_node.attach_socket(socket, eye)
		_features.append(eye)
	var mouth := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.2, 0.05, 0.04) * _feature_scale()
	mouth.mesh = bm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.08, 0.04, 0.03)
	mouth.material_override = mm
	rig_node.attach_socket(&"mouth", mouth)
	_features.append(mouth)
	_show_features(not disguised)


## 눈·입 크기 배율(모델 크기에 맞춘다)
func _feature_scale() -> float:
	return 1.0


func _show_features(on: bool) -> void:
	for f in _features:
		if is_instance_valid(f):
			f.visible = on


func is_disguised() -> bool:
	return disguised


func wake_radius() -> float:
	return data.proximity_sense


## 깨어난다(가까이 왔다, 맞았다, 곁에서 큰 소리가 났다).
func wake(p: Player) -> void:
	if not disguised or state == State.DEAD:
		return
	disguised = false
	_settle = 0.0
	_spawn_grace = maxf(_spawn_grace, WAKE_TIME)
	_show_features(true)
	Sfx.play_at(&"rustle", global_position + Vector3.UP, 2.0, 0.7)
	CombatFx.ring(self, global_position + Vector3.UP * 0.1, 1.6, Color(0.85, 0.72, 0.5), 0.4)
	if p:
		alert(p)


## 다시 선인장인 척한다(제자리에서 쉬고 있을 때).
func settle() -> void:
	disguised = true
	_show_features(false)
	rotation.y = home_yaw


func _perceive() -> void:
	if disguised:
		var p := _find_player()
		if p and p.alive:
			var r := wake_radius() * (0.75 if p.crouching else 1.0)
			if p.global_position.distance_to(global_position) <= r:
				wake(p)
		return
	super._perceive()


func _check_observed(p: Player) -> void:
	if disguised:
		return
	super._check_observed(p)


func hear_noise(position: Vector3, radius: float, source: Node, kind: int) -> void:
	if disguised:
		var loud := kind == Hearing.Kind.GUNSHOT or kind == Hearing.Kind.EXPLOSION or kind == Hearing.Kind.IMPACT
		if loud and source is Player and position.distance_to(global_position) < NOISE_WAKE_DISTANCE:
			wake(source as Player)
		return
	super.hear_noise(position, radius, source, kind)


func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	if disguised and info.is_from_player() and info.attacker is Player:
		wake(info.attacker as Player)
	return super.receive_hit(info, hurtbox)


func _process_idle(delta: float) -> void:
	_stop(delta)
	if not disguised:
		_settle += delta
		if _settle >= RESETTLE_TIME and global_position.distance_to(home_position) < 2.0:
			settle()


func _process_investigate(delta: float) -> void:
	# 선인장은 소리를 찾아 돌아다니지 않는다.
	_stop(delta)
	_set_state(State.RETURN)


func _animate(delta: float) -> void:
	rise = move_toward(rise, 0.0 if disguised else 1.0, delta * 2.5)
	_pose(delta)


## 하위 클래스: 뼈를 움직여 자세를 잡는다(rise로 선인장 자세와 괴물 자세를 섞는다).
func _pose(_delta: float) -> void:
	pass


## 동작기(걸음새·행동 자세)로 몸을 움직인다(두 발로 걷는 거인이 쓴다).
func _animate_body(delta: float) -> void:
	super._animate(delta)


## 지금 공격 단계의 진행도(0..1)와 무게
func _attack_weight(id: StringName, phase: int) -> float:
	if state != State.ATTACK or _attack == null or _attack.id != id or _attack_phase != phase:
		return 0.0
	return 1.0


func _projectile_color() -> Color:
	return Color(0.9, 0.86, 0.55)


func _projectile_size() -> float:
	return 0.55
