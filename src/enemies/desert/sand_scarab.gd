class_name SandScarab
extends Enemy
## 모래 풍뎅이(대피라미드·무너진 신전): 둥근 금빛 등딱지(장갑, 총알이 잘 박히지 않는다), 이마의 뿔, 다리 여섯.
## - 뒷다리로 굴리던 모래 공을 던진다(공을 던지면 잠깐 새 공을 뭉친다).
## - 이마의 뿔로 들이받는다(막을 수 없다). 벽·기둥에 부딪히면 뒤집혀 한참 버둥댄다.
## - 큰턱으로 문다. 머리와 몸 사이 마디가 약점이다.

const BALL_REGROW := 2.5

var _ball: MeshInstance3D = null
var _ball_left: float = 0.0


func _on_body_built(rig_node: CreatureRig) -> void:
	_ball = MeshInstance3D.new()
	_ball.name = "SandBall"
	var sm := SphereMesh.new()
	sm.radius = 0.26
	sm.height = 0.5
	sm.radial_segments = 12
	sm.rings = 6
	_ball.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.78, 0.64, 0.44)
	m.roughness = 1.0
	m.normal_enabled = true
	m.normal_texture = TerrainTextures.get_texture(&"rock")
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(2, 2, 2)
	_ball.material_override = m
	rig_node.attach_socket(&"ball", _ball)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _ball_left > 0.0:
		_ball_left -= delta
		if _ball:
			_ball.scale = Vector3.ONE * clampf(1.0 - _ball_left / BALL_REGROW, 0.05, 1.0)


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"horn_ram":
			return ang <= 20.0
		&"sand_ball":
			return ang <= 45.0 and _ball_left <= 0.0
		&"mandible_snap":
			return ang <= 60.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"horn_ram":
			Sfx.play_at(&"charger_roar", global_position + Vector3.UP * 0.5, -2.0, 1.8)
		&"sand_ball":
			Sfx.play_at(&"rustle", global_position + Vector3.UP * 0.5, 0.0, 0.7)


func _on_attack_active(a: EnemyAttackData) -> void:
	if a.id == &"sand_ball":
		_ball_left = BALL_REGROW


func _projectile_origin() -> Vector3:
	if _ball and is_instance_valid(_ball):
		return _ball.global_position + Vector3.UP * 0.3
	return super._projectile_origin()


func _projectile_color() -> Color:
	return Color(0.82, 0.68, 0.46)


func _projectile_size() -> float:
	return 1.6


func _projectile_blast_sound() -> StringName:
	return &"mud_spit"


func _crash(stun_time: float) -> void:
	super._crash(stun_time)
	GameEvents.notify("%s이(가) 뒤집혔다 — 머리 마디를 노려라" % data.display_name, GameEvents.NoticeKind.INFO)


## 뒤집혀 버둥대는 동안은 몸을 옆으로 눕힌다.
func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	if state == State.STUNNED:
		_rig.rot(&"root", Vector3(0, 0, 2.6 + sin(_clock * 14.0) * 0.08))
