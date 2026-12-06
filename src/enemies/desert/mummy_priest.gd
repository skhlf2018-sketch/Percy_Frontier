class_name MummyPriest
extends Enemy
## 미라 사제(희귀, 대피라미드 깊은 곳·밤의 무너진 신전): 금 가면과 줄무늬 머리쓰개를 쓴 늙은 미라.
## - 거리를 두고(6~16m) 저주 구슬(독)을 던진다. 가까이 오면 지팡이로 밀쳐 낸다.
## - 「풍뎅이 부르기」: 모래 풍뎅이 둘을 불러낸다(한 번에 셋까지). 사제가 사라지면 불러낸 풍뎅이도 모래로 흩어진다.
## - 「방부의 기도」: 둘레 20m 안의 다친 미라를 크게 치유한다(주문 중 경직시키면 끊긴다).
## - 금 가면 쓴 머리가 약점. 불에 아주 약하다. 처음 쓰러뜨리면 「태양 사제의 빛」을 반드시 떨어뜨린다.

const KEEP_NEAR := 6.0
const KEEP_FAR := 16.0
const MAX_SCARABS := 3
const HEAL_RANGE := 20.0
const HEAL_RATIO := 0.4

var _scarabs: Array[Enemy] = []
var _strafe_sign: float = 1.0
var _strafe_timer: float = 0.0


func _on_ready() -> void:
	_strafe_sign = 1.0 if randf() < 0.5 else -1.0


func _on_body_built(rig_node: CreatureRig) -> void:
	# 지팡이: 긴 나무 자루 위에 금빛 해 원반
	# (검게 그은 나무 자루에 금 고리 띠, 끝의 금 물미, 위에는 갈래진 금 받침이 빛나는 고리를 받친다)
	var staff := Node3D.new()
	var shaft := MeshInstance3D.new()
	var sb := MeshKit.Builder.new()
	var wood := Color(0.26, 0.17, 0.1)
	var gold := Color(0.9, 0.7, 0.32)
	sb.frustum(Vector3(0, -0.6, 0), Vector3(0, 1.08, 0), 0.026, 0.021, 8, wood)
	sb.frustum(Vector3(0, -0.66, 0), Vector3(0, -0.56, 0), 0.012, 0.03, 8, gold)
	for y: float in [-0.2, 0.25, 0.7, 1.0]:
		sb.frustum(Vector3(0, y, 0), Vector3(0, y + 0.05, 0), 0.031, 0.031, 8, gold)
	for side: float in [-1.0, 1.0]:
		sb.frustum(Vector3(0, 1.06, 0), Vector3(side * 0.1, 1.16, 0), 0.016, 0.012, 6, gold)
	shaft.mesh = sb.commit()
	shaft.material_override = MeshKit.solid_material()
	staff.add_child(shaft)
	var disc := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.1
	tm.outer_radius = 0.15
	disc.mesh = tm
	disc.material_override = CombatFx.glow_material(Color(1.0, 0.75, 0.3), 1.4)
	disc.rotation.x = PI * 0.5
	disc.position = Vector3(0, 1.2, 0)
	staff.add_child(disc)
	rig_node.attach_socket(&"hand_r", staff, Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3.ZERO))


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	if _try_start_attack():
		return
	var dist := flat_distance_to(target.global_position)
	if not _sees_target or dist > KEEP_FAR:
		_move_toward(last_known_position, data.run_speed, delta)
	elif dist < KEEP_NEAR:
		var away := global_position - target.global_position
		away.y = 0.0
		_move_toward(global_position + away.normalized() * 4.0, data.run_speed, delta)
		_face_toward(target.global_position, delta)
	else:
		_strafe_timer -= delta
		if _strafe_timer <= 0.0:
			_strafe_timer = randf_range(1.5, 3.0)
			_strafe_sign = -_strafe_sign
		var to := target.global_position - global_position
		to.y = 0.0
		var side := to.normalized().cross(Vector3.UP) * _strafe_sign
		_move_toward(global_position + side * 3.0, data.walk_speed, delta)
		_face_toward(target.global_position, delta)


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"curse_orb":
			return ang <= 40.0
		&"staff_strike":
			return ang <= 60.0
		&"call_scarabs":
			return _alive_scarabs() < MAX_SCARABS
		&"embalm":
			return _hurt_mummy() != null
	return true


func _alive_scarabs() -> int:
	var n := 0
	for s in _scarabs:
		if is_instance_valid(s) and s.is_alive():
			n += 1
	return n


func _hurt_mummy() -> Enemy:
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if e is BandageMummy and e.is_alive() and e.health_ratio() < 0.7 \
				and e.global_position.distance_to(global_position) <= HEAL_RANGE:
			return e
	return null


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"call_scarabs", &"embalm":
			Sfx.play_at(&"goblin_chant", global_position + Vector3.UP * 1.6, 0.0, 0.7)


func _on_attack_active(a: EnemyAttackData) -> void:
	match a.id:
		&"call_scarabs":
			_call_scarabs()
		&"embalm":
			for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
				if e is BandageMummy and e.is_alive() and e.global_position.distance_to(global_position) <= HEAL_RANGE:
					e.hp = minf(e.data.max_hp, e.hp + e.data.max_hp * HEAL_RATIO)
					CombatFx.explosion(e, e.global_position + Vector3.UP * 1.0, 1.2, Color(0.5, 0.9, 1.0, 0.6))
			Sfx.play_at(&"heal_chime", global_position + Vector3.UP * 1.6, 0.0, 0.8)
			GameEvents.notify("%s의 방부의 기도 — 미라들이 되살아난다" % data.display_name, GameEvents.NoticeKind.WARNING)


func _call_scarabs() -> void:
	var parent := get_parent() as Node3D
	if parent == null:
		return
	for i in 2:
		var e := EnemyBody.create(&"sand_scarab")
		if e == null:
			continue
		var off := (-global_basis.z).rotated(Vector3.UP, (float(i) - 0.5) * 1.4) * 2.2
		e.summoned = true
		e.position = parent.to_local(global_position + off)
		parent.add_child(e)
		e.reset_physics_interpolation()
		CombatFx.explosion(e, e.global_position + Vector3.UP * 0.4, 1.1, Color(0.9, 0.78, 0.5, 0.7))
		if target:
			e.alert(target)
		_scarabs.append(e)


func _projectile_origin() -> Vector3:
	return global_position + Vector3.UP * 1.7 - global_basis.z * 0.4


func _projectile_color() -> Color:
	return Color(0.4, 0.9, 1.0)


func _projectile_size() -> float:
	return 1.5


func _anim_action() -> StringName:
	if state == State.ATTACK and _attack and _attack.id in [&"call_scarabs", &"embalm"]:
		return &"cast"
	return super._anim_action()


func _exit_tree() -> void:
	for s in _scarabs:
		if is_instance_valid(s) and not s.is_queued_for_deletion():
			s.queue_free()
	_scarabs.clear()
