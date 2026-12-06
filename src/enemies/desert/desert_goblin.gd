class_name DesertGoblin
extends Enemy
## 사막 고블린(세디아·대피라미드): 터번을 높이 감고 얼굴을 천으로 가린 모래빛 고블린. 1지역 고블린과 실루엣·패턴이 다르다.
## - 굽은 곡도 하나로 싸운다(1지역 고블린처럼 총·방패·창을 쓰지 않는다).
## - 곡도 베기(막을 수 있다), 회전 베기(곡도를 쳐들고 한 바퀴 돌며 둘레를 벤다, 막을 수 없다),
##   모래 뿌리기(앞쪽 부채꼴, 맞으면 잠깐 둔화).
## - 구르기: 맞은 뒤 가끔(ROLL_CHANCE, 재사용 대기 ROLL_COOLDOWN) 몸을 웅크려 옆으로 한 바퀴 구른다(약 2m).
##   맞은 탄·칼의 피해는 그대로 들어간다(구르기는 다음 공격을 피하는 몸짓이다). 구르는 동안에도 맞는다.
##   벽·낭떠러지 쪽으로는 구르지 않는다. (예전에는 40% 확률로 "밀림"을 써서 피했는데, 밀림이 프레임마다 쌓이던
##   버그 때문에 맞자마자 옆으로 수십 m 미끄러져 날아가 보였다. 밀림 버그는 Enemy에서 고쳤다.)
## - 동료를 외침으로 부른다.
## - 스핑크스가 불러내는 소환수이기도 하다(약하게 부른다: Sphinx.SUMMON_HP_MULT).

const ROLL_CHANCE := 0.15
const ROLL_COOLDOWN := 7.0
const ROLL_TIME := 0.55
const ROLL_DISTANCE := 2.2
const SAND_SNARE_TIME := 1.6
const STEEL := Color(0.78, 0.78, 0.8)

var _roll_cd: float = 0.0
var _roll_left: float = 0.0
## 구르는 방향(땅 위, 길이 1)과 몸 기준으로 오른쪽(+1)인지 왼쪽(-1)인지
var _roll_dir := Vector3.ZERO
var _roll_side: float = 1.0
var _spin: float = 0.0


func _on_body_built(rig_node: CreatureRig) -> void:
	rig_node.attach_socket(&"hand_r", make_scimitar(), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-60.0)), Vector3.ZERO))


## 곡도: 손잡이(가죽), 둥근 코등이(금빛), 끝으로 갈수록 휘며 넓어지는 외날. 날은 손잡이에서 -Y 쪽으로 뻗는다.
static func make_scimitar() -> Node3D:
	var root := Node3D.new()
	root.name = "Scimitar"
	var b := MeshKit.Builder.new()
	b.default_bevel = 0.003
	b.box(Vector3(0, 0.06, 0), Vector3(0.035, 0.13, 0.035), Color(0.3, 0.18, 0.1))
	b.box(Vector3(0, -0.01, 0), Vector3(0.14, 0.025, 0.04), Color(0.85, 0.65, 0.28))
	var blade := MeshKit.Builder.new()
	blade.default_bevel = 0.0
	var n := 8
	var length := 0.72
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var p0 := Vector3(0, -0.02 - length * t0, 0.12 * t0 * t0)
		var p1 := Vector3(0, -0.02 - length * t1, 0.12 * t1 * t1)
		var w0 := lerpf(0.035, 0.06, t0) * (1.0 - smoothstep(0.85, 1.0, t0) * 0.9)
		var w1 := lerpf(0.035, 0.06, t1) * (1.0 - smoothstep(0.85, 1.0, t1) * 0.9)
		var mid := (p0 + p1) * 0.5
		var dir := (p1 - p0).normalized()
		var basis := Basis(Vector3.RIGHT, atan2(dir.z, -dir.y))
		blade.box(mid + Vector3(0, 0, (w0 + w1) * 0.25), Vector3(0.008, p0.distance_to(p1) + 0.004, (w0 + w1) * 0.5), STEEL, basis)
	var grip := MeshInstance3D.new()
	grip.mesh = b.commit()
	grip.material_override = MeshKit.solid_material()
	root.add_child(grip)
	var edge := MeshInstance3D.new()
	edge.mesh = blade.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.metallic = 0.9
	m.roughness = 0.28
	edge.material_override = m
	root.add_child(edge)
	return root


func _physics_process(delta: float) -> void:
	_roll_cd = maxf(0.0, _roll_cd - delta)
	super._physics_process(delta)


func is_rolling() -> bool:
	return _roll_left > 0.0


## 구르는 동안은 공격·추격 대신 정해진 방향으로 구른다(속도는 가운데가 가장 빠른 반달꼴).
## 경직·기절·공격 중이 되면 구르기를 그만둔다.
func _process_state(delta: float) -> void:
	if _roll_left > 0.0:
		if state in [State.CHASE, State.ALERT, State.INVESTIGATE, State.RETURN]:
			var t := 1.0 - _roll_left / ROLL_TIME
			var speed := ROLL_DISTANCE / ROLL_TIME * PI * 0.5 * sin(PI * clampf(t, 0.0, 1.0))
			velocity.x = _roll_dir.x * speed
			velocity.z = _roll_dir.z * speed
			if target:
				_face_toward(target.global_position, delta)
			_roll_left = maxf(0.0, _roll_left - delta)
			return
		_roll_left = 0.0
	super._process_state(delta)


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"scimitar_slash":
			return ang <= 50.0
		&"sand_toss":
			return ang <= 30.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	var at := global_position + Vector3.UP * eye_height
	match a.id:
		&"whirl_slash":
			Sfx.play_at(&"goblin_shout", at, 0.0, 1.15)
		&"sand_toss":
			Sfx.play_at(&"rustle", at, 0.0, 1.5)


func _on_attack_active(a: EnemyAttackData) -> void:
	match a.id:
		&"whirl_slash":
			Sfx.play_at(&"spin_slash", global_position + Vector3.UP, 0.0, 1.1)
			# 둘레를 한 번에 벤다(판정 각도 360도: 어느 쪽에 서 있어도 맞는다).
			CombatFx.ring(self, global_position + Vector3.UP * 0.9, a.reach, Color(0.95, 0.9, 0.8), 0.25)
		&"sand_toss":
			var from := global_position + Vector3.UP * 1.0 - global_basis.z * 0.3
			CombatFx.explosion(self, from + _attack_dir * a.reach * 0.6, 1.4, Color(0.9, 0.78, 0.52, 0.6))


## 모래 뿌리기에 맞으면 잠깐 둔화한다.
func _try_hit_target(a: EnemyAttackData) -> bool:
	var hit := super._try_hit_target(a)
	if hit and a.id == &"sand_toss" and target:
		target.status.apply_snare(SAND_SNARE_TIME, 0.55)
		GameEvents.notify("모래가 눈에 들어갔다 — 잠깐 느려진다", GameEvents.NoticeKind.WARNING)
	return hit


## 맞은 뒤 가끔 옆으로 구른다(피해는 먼저 그대로 들어간다). 공격·경직 중이거나 쓰러졌으면 구르지 않는다.
func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	var r := super.receive_hit(info, hurtbox)
	if r and not r.staggered and state in [State.CHASE, State.ALERT, State.INVESTIGATE] and _roll_cd <= 0.0 \
			and _roll_left <= 0.0 and randf() < ROLL_CHANCE:
		start_roll(info.direction)
	return r


## 맞은 방향(from)의 옆으로 구르기 시작한다. 양옆이 다 막혔으면(벽·낭떠러지) 구르지 않고 false.
func start_roll(from: Vector3) -> bool:
	from.y = 0.0
	if from.length_squared() < 0.01:
		from = global_basis.z
	var side := from.normalized().cross(Vector3.UP).normalized()
	var first := 1.0 if randf() < 0.5 else -1.0
	for s: float in [first, -first]:
		var dir := side * s
		if _roll_clear(dir):
			_roll_dir = dir
			# 몸 기준 오른쪽(+X)으로 구르는지(구르는 모습의 회전 방향)
			_roll_side = 1.0 if dir.dot(global_basis.x) >= 0.0 else -1.0
			_roll_left = ROLL_TIME
			_roll_cd = ROLL_COOLDOWN
			Sfx.play_at(&"dodge", global_position + Vector3.UP * 0.5, -4.0, 1.2)
			return true
	return false


## 구를 자리가 비어 있고(무릎 높이에 벽이 없고) 끝에 디딜 땅이 있는지
func _roll_clear(dir: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.5
	var to := from + dir * (ROLL_DISTANCE + 0.4)
	var q := PhysicsRayQueryParameters3D.create(from, to, CombatLayers.WORLD)
	if not space.intersect_ray(q).is_empty():
		return false
	var end := global_position + dir * ROLL_DISTANCE
	var down := PhysicsRayQueryParameters3D.create(end + Vector3.UP * 1.0, end + Vector3.DOWN * 1.5, CombatLayers.WORLD)
	return not space.intersect_ray(down).is_empty()


func _call_pack() -> void:
	if target == null or state == State.DEAD:
		return
	Sfx.play_at(&"goblin_shout", global_position + Vector3.UP * eye_height, 2.0, 1.2)
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if e == self or not (e is DesertGoblin) or not e.is_alive():
			continue
		if e.global_position.distance_to(global_position) <= data.pack_alert_radius:
			e.alert(target)


func _anim_action() -> StringName:
	if _roll_left > 0.0:
		return &"crouch"
	return super._anim_action()


## 회전 베기: 몸을 한 바퀴 돌린다(뿌리 뼈).
## 구르기: 웅크린 채 구르는 쪽으로 옆으로 한 바퀴 돈다(앞뒤 축). 머리가 땅에 박히지 않게 가운데서 몸을 띄운다.
func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	if state == State.ATTACK and _attack and _attack.id == &"whirl_slash" and _attack_phase != AttackPhase.WINDUP:
		_spin = minf(_spin + delta * TAU * 2.2, TAU)
	else:
		_spin = 0.0
	if _spin > 0.0 and _spin < TAU:
		_rig.rot(&"root", Vector3(0, _spin, 0))
	if _roll_left > 0.0:
		var t := smoothstep(0.0, 1.0, 1.0 - _roll_left / ROLL_TIME)
		_rig.rot(&"root", Vector3(0, 0, -_roll_side * TAU * t))
		_rig.move(&"root", Vector3(0, -0.12 + 0.32 * sin(PI * t), 0))
