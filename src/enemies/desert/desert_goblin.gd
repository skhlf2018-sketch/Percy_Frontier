class_name DesertGoblin
extends Enemy
## 사막 고블린(세디아·대피라미드): 터번을 높이 감고 얼굴을 천으로 가린 모래빛 고블린. 1지역 고블린과 실루엣·패턴이 다르다.
## - 굽은 곡도 하나로 싸운다(1지역 고블린처럼 총·방패·창을 쓰지 않는다).
## - 곡도 베기(막을 수 있다), 회전 베기(곡도를 쳐들고 한 바퀴 돌며 둘레를 벤다, 막을 수 없다),
##   모래 뿌리기(앞쪽 부채꼴, 맞으면 잠깐 둔화).
## - 맞으면 옆으로 재빠르게 굴러 피한다(재사용 대기 3초). 동료를 외침으로 부른다.
## - 스핑크스가 불러내는 소환수이기도 하다(약하게 부른다: Sphinx.SUMMON_HP_MULT).

const DODGE_CHANCE := 0.4
const DODGE_COOLDOWN := 3.0
const DODGE_SPEED := 8.5
const SAND_SNARE_TIME := 1.6
const STEEL := Color(0.78, 0.78, 0.8)

var _dodge_cd: float = 0.0
var _dodge_left: float = 0.0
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
	_dodge_cd = maxf(0.0, _dodge_cd - delta)
	_dodge_left = maxf(0.0, _dodge_left - delta)
	super._physics_process(delta)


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


## 맞으면 옆으로 굴러 피한다(공격 중이 아니고, 쓰러지지 않았을 때).
func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	var r := super.receive_hit(info, hurtbox)
	if r and state != State.DEAD and state != State.ATTACK and _dodge_cd <= 0.0 and randf() < DODGE_CHANCE:
		_dodge(info)
	return r


func _dodge(info: DamageInfo) -> void:
	_dodge_cd = DODGE_COOLDOWN
	_dodge_left = 0.45
	var from := info.direction
	from.y = 0.0
	if from.length_squared() < 0.01:
		from = global_basis.z
	var side := from.normalized().cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
	_knockback += side * DODGE_SPEED
	Sfx.play_at(&"dodge", global_position + Vector3.UP * 0.5, -4.0, 1.2)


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
	if _dodge_left > 0.0:
		return &"crouch"
	return super._anim_action()


## 회전 베기: 몸을 한 바퀴 돌린다(뿌리 뼈).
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
