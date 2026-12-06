class_name JungleGoblin
extends Enemy
## 정글 고블린(3지역 써디 정글): 「동물의 왕-국」이 3단계에 부르는 왕국의 근위대(왕이 부를 때만 나타난다).
## 1지역 고블린·사막 고블린과 실루엣·패턴·약점이 다르다(기획서 §14.1~14.2):
## - 실루엣: 얼굴을 통째로 가리는 긴 코의 나무 가면, 머리 뒤로 부채처럼 펼친 큰 잎, 잎 망토·잎 치마, 긴 바람총, 허리 뒤의 독 박.
## - 패턴: 거리(KEEP_NEAR~KEEP_FAR)를 두고 옆으로 걸으며 독침 바람총을 분다(곧게 빠르게 날아가는 작은 독침, 독).
##   곁(FLIP_TRIGGER m 안)에 붙으면 뒤로 재주를 넘어 약 FLIP_DISTANCE m 물러난다(공격이 아닌 몸짓이라 전조가 없다,
##   재사용 대기 FLIP_COOLDOWN초, 뒤가 막혔거나 낭떠러지면 넘지 않는다). 재주를 못 넘을 때는 독침 찌르기(막을 수 있다).
##   고블린 칼·곡도·총·창을 쓰지 않고, 구르거나 휘파람으로 무리를 부르지 않는다.
## - 약점: 나무 가면은 장갑(총알이 박힌다, 부수면 맨얼굴이 약점). 허리 뒤에 찬 독 박이 큰 약점이다(옆·뒤에서만 보인다).
##   불에 약하다(잎 망토).

const KEEP_NEAR := 7.0
const KEEP_FAR := 16.0
const FLIP_DISTANCE := 4.5
const FLIP_TRIGGER := 3.2
const FLIP_TIME := 0.45
const FLIP_COOLDOWN := 6.0
const WOOD := Color(0.36, 0.26, 0.14)
const BAND := Color(0.2, 0.32, 0.12)

var _strafe_sign: float = 1.0
var _strafe_timer: float = 0.0
var _flip_dir := Vector3.ZERO
var _flip_spin: float = 0.0
var _flip_left: float = 0.0
var _flip_cd: float = 0.0


func _on_ready() -> void:
	_strafe_sign = 1.0 if randf() < 0.5 else -1.0


func _on_body_built(rig_node: CreatureRig) -> void:
	# 총처럼 손을 따라 대롱 끝이 앞을 보게 쥔다(Goblin의 총 쥐는 법과 같다).
	rig_node.attach_socket(&"hand_r", make_blowgun(), Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.03, 0.12)))


## 바람총: 마디 진 긴 대나무 대롱(길이 약 1.2m, -Z가 부는 쪽 끝), 마디마다 덩굴 띠, 입 대는 쪽의 나무 마개, 끝의 깃털 술.
static func make_blowgun() -> Node3D:
	var root := Node3D.new()
	root.name = "Blowgun"
	var b := MeshKit.Builder.new()
	var back := Vector3(0, 0, 0.42)
	var tip := Vector3(0, 0, -0.78)
	b.frustum(back, tip, 0.022, 0.017, 10, WOOD.lightened(0.15))
	for k in 6:
		var at := back.lerp(tip, (float(k) + 0.5) / 6.0)
		b.frustum(at + Vector3(0, 0, 0.02), at - Vector3(0, 0, 0.02), 0.027, 0.027, 10, BAND)
	b.frustum(back + Vector3(0, 0, 0.06), back, 0.03, 0.03, 10, WOOD.darkened(0.3))
	b.frustum(tip, tip - Vector3(0, 0, 0.04), 0.024, 0.026, 10, WOOD.darkened(0.2))
	for k in 3:
		var a := TAU * float(k) / 3.0
		b.frustum(tip + Vector3(0, -0.02, 0.1), tip + Vector3(sin(a) * 0.05, -0.14, 0.12 + cos(a) * 0.04), 0.012, 0.002, 6,
			Color(0.75, 0.18, 0.1))
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit()
	mi.material_override = MeshKit.solid_material()
	root.add_child(mi)
	var muzzle := Node3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = tip
	root.add_child(muzzle)
	return root


# --- 쫓기: 거리를 두는 사수 ---

func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	var dist := global_position.distance_to(target.global_position)
	if dist < FLIP_TRIGGER and start_flip():
		return
	if _try_start_attack():
		return
	if not _sees_target or dist > KEEP_FAR:
		_move_toward(last_known_position, data.run_speed, delta)
	elif dist < KEEP_NEAR:
		_move_away(delta, data.run_speed * 0.8)
		_face_toward(target.global_position, delta)
	else:
		_strafe(delta)


func _move_away(delta: float, speed: float) -> void:
	var away := global_position - target.global_position
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = global_basis.z
	_move_toward(global_position + away.normalized() * 5.0, speed, delta)


func _strafe(delta: float) -> void:
	_strafe_timer -= delta
	if _strafe_timer <= 0.0:
		_strafe_timer = randf_range(1.2, 2.6)
		_strafe_sign = -_strafe_sign
	var to := target.global_position - global_position
	to.y = 0.0
	var side := to.normalized().cross(Vector3.UP) * _strafe_sign
	_move_toward(global_position + side * 3.0, data.walk_speed * 1.3, delta)
	_face_toward(target.global_position, delta)


# --- 공격 ---

func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"blow_dart":
			return ang <= 40.0
		&"dart_stab":
			return ang <= 50.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	var at := global_position + Vector3.UP * eye_height
	match a.id:
		&"blow_dart":
			Sfx.play_at(&"spit_charge", at, -2.0, 1.6)


func _on_attack_active(a: EnemyAttackData) -> void:
	match a.id:
		&"blow_dart":
			Sfx.play_at(&"spear_whoosh", global_position + Vector3.UP * eye_height, -2.0, 1.8)


# --- 뒤로 재주넘기(몸짓) ---

func _physics_process(delta: float) -> void:
	_flip_cd = maxf(0.0, _flip_cd - delta)
	super._physics_process(delta)


## 상대 반대쪽으로 뒤로 재주를 넘기 시작한다. 재사용 대기 중이거나 뒤가 막혔으면 false.
func start_flip() -> bool:
	if _flip_cd > 0.0 or _flip_left > 0.0 or state == State.DEAD:
		return false
	var dir := _away_dir()
	if not flip_clear(dir):
		return false
	_flip_dir = dir
	_flip_left = FLIP_TIME
	_flip_cd = FLIP_COOLDOWN
	Sfx.play_at(&"goblin_shout", global_position + Vector3.UP * eye_height, -2.0, 1.35)
	Sfx.play_at(&"dodge", global_position + Vector3.UP * 0.5, -4.0, 1.25)
	return true


## 재주넘기 동안은 정해진 방향(상대 반대쪽)으로 뒤로 넘는다(속도는 가운데가 가장 빠른 반달꼴).
## 경직·기절·공격 중이 되면 그만둔다.
func _process_state(delta: float) -> void:
	if _flip_left > 0.0:
		if state in [State.CHASE, State.ALERT, State.INVESTIGATE]:
			var t := 1.0 - _flip_left / FLIP_TIME
			var speed := FLIP_DISTANCE / FLIP_TIME * PI * 0.5 * sin(PI * clampf(t, 0.0, 1.0))
			velocity.x = _flip_dir.x * speed * status.move_multiplier()
			velocity.z = _flip_dir.z * speed * status.move_multiplier()
			if target:
				_face_toward(target.global_position, delta)
			_flip_left = maxf(0.0, _flip_left - delta)
			if _flip_left <= 0.0:
				velocity.x *= 0.2
				velocity.z *= 0.2
			return
		_flip_left = 0.0
	super._process_state(delta)


func is_flipping() -> bool:
	return _flip_left > 0.0


func _away_dir() -> Vector3:
	if target == null:
		return global_basis.z
	var away := global_position - target.global_position
	away.y = 0.0
	return away.normalized() if away.length_squared() > 0.0001 else global_basis.z


## 뒤로 넘을 자리가 비어 있고(무릎 높이에 벽이 없고) 끝에 디딜 땅이 있는지
func flip_clear(dir: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.5
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * (FLIP_DISTANCE + 0.4), CombatLayers.WORLD)
	if not space.intersect_ray(q).is_empty():
		return false
	var end := global_position + dir * FLIP_DISTANCE
	var down := PhysicsRayQueryParameters3D.create(end + Vector3.UP * 1.0, end + Vector3.DOWN * 2.0, CombatLayers.WORLD)
	return not space.intersect_ray(down).is_empty()


# --- 독침 ---

func _projectile_origin() -> Vector3:
	return global_position + Vector3.UP * (eye_height - 0.05) - global_basis.z * 0.6


func _projectile_color() -> Color:
	return Color(0.35, 0.75, 0.2)


func _projectile_size() -> float:
	return 0.45


func _projectile_blast_sound() -> StringName:
	return &"hit_normal"


# --- 동작 ---

func _anim_action() -> StringName:
	if state == State.ATTACK and _attack:
		match _attack.id:
			&"blow_dart":
				return &"aim"
	if is_flipping():
		return &"crouch"
	# 싸우는 동안은 바람총을 겨눈 채 움직인다.
	if is_engaged() and state == State.CHASE and _sees_target:
		return &"aim"
	return super._anim_action()


## 재주넘기: 몸을 뒤로 한 바퀴 돌린다(좌우 축). 가운데서 몸을 띄운다.
func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	if is_flipping():
		var t := clampf(1.0 - _flip_left / FLIP_TIME, 0.0, 1.0)
		_flip_spin = TAU * smoothstep(0.0, 1.0, t)
		_rig.rot(&"root", Vector3(_flip_spin, 0, 0))
		_rig.move(&"root", Vector3(0, 0.7 * sin(PI * t), 0))
	else:
		_flip_spin = 0.0
