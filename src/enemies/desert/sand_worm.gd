class_name SandWorm
extends Enemy
## 모래굴 벌레: 울리는 모래밭 밑을 헤엄친다(기획서 §14.4 매복).
## - 모래 속에 있을 때는 모래 물결만 보이고 맞지 않는다. 발소리(진동)로 알아챈다(앉아서 걸으면 절반 거리).
## - 알아채면 모래 속으로 다가와, 솟기 1초 전에 발밑에 붉은 고리를 보이고 솟구쳐 문다(범위 피해, 막을 수 없음 — 회피나 스킬 「패리」).
## - 솟은 뒤 한동안 몸을 드러낸 채 모래를 뱉고 머리로 내리친다. 둥근 입 안이 약점이다. 시간이 지나면 다시 파고든다.

const BURROW_SPEED := 7.0
const BURST_TELEGRAPH := 1.0
const BURST_RADIUS := 2.8
const EMERGED_TIME := 7.0
const SENSE_MULT := 3.0
const SINK_DEPTH := 3.6

var buried: bool = true
var _sink: float = 1.0
var _emerged_left: float = 0.0
var _burst_point := Vector3.ZERO
var _burst_locked: bool = false
var _ring: MeshInstance3D = null
var _ripple: CPUParticles3D = null
var _sway: float = 0.0


func _on_ready() -> void:
	_ripple = _make_ripple()
	add_child(_ripple)
	_set_buried(true)


func is_hidden() -> bool:
	return buried


func shows_overhead_health() -> bool:
	return not buried


func marker_position() -> Vector3:
	return global_position + Vector3.UP * (3.0 * (1.0 - _sink) + 0.3)


func _set_buried(on: bool) -> void:
	buried = on
	collision_layer = 0 if on else CombatLayers.ENEMY
	for hb in _hurtboxes:
		hb.set_enabled(not on)


## 모래 속에서는 진동으로 둘레를 안다(시야 대신 거리).
func _perceive() -> void:
	var p := _find_player()
	if p == null:
		return
	if not p.alive:
		if target:
			_lose_target()
		return
	var d := global_position.distance_to(p.global_position)
	var sense := data.proximity_sense * SENSE_MULT * (0.5 if p.crouching else 1.0)
	_sees_target = d <= data.sight_range
	match state:
		State.IDLE, State.RETURN, State.INVESTIGATE:
			if d <= sense:
				alert(p)
		_:
			last_known_position = p.global_position
			if _sees_target:
				_lost_sight_time = 0.0
				p.mark_combat()
			if target == p and beyond_aggro_range(p):
				_lose_target()
	if not buried:
		_check_observed(p)


func hear_noise(_position: Vector3, _radius: float, _source: Node, _kind: int) -> void:
	pass


## 모래 속에 있으면 맞지 않는다(범위 피해 포함).
func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	if buried:
		return null
	return super.receive_hit(info, hurtbox)


## 땅속에서는 길찾기 없이 곧장 간다.
func _nav_direction(point: Vector3, _delta: float) -> Vector3:
	var d := point - global_position
	d.y = 0.0
	return d.normalized() if d.length_squared() > 0.0001 else Vector3.ZERO


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	if buried:
		_force_attack(&"burrow_strike")
		return
	_stop(delta)
	_face_toward(target.global_position, delta)
	_emerged_left -= delta
	if _emerged_left <= 0.0:
		# 다시 모래 속으로
		_set_buried(true)
		Sfx.play_at(&"mud_dive", global_position + Vector3.UP, 0.0, 1.3)
		_dust(global_position, 2.2)
		return
	_try_start_attack()


func _process_return(delta: float) -> void:
	if not buried:
		_set_buried(true)
	if global_position.distance_to(home_position) > 1.2:
		_move_toward(home_position, BURROW_SPEED * 0.7, delta)
		return
	_stop(delta)
	hp = data.max_hp
	status.clear_all()
	awareness = 0.0
	_set_state(State.IDLE)


func _process_investigate(delta: float) -> void:
	_stop(delta)
	_set_state(State.RETURN)


func _force_attack(id: StringName) -> void:
	for a in data.attacks:
		if a.id == id:
			_start_attack(a)
			return


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	match a.id:
		&"burrow_strike":
			return false
		&"sand_spit":
			return not buried and facing_angle_to(target.global_position) <= 35.0
		&"head_slam":
			return not buried and facing_angle_to(target.global_position) <= 45.0
	return true


## 솟구치기는 공격 전조 표시 대신 발밑의 붉은 고리로 알린다.
func telegraph_info() -> Dictionary:
	if _attack and _attack.id == &"burrow_strike":
		return {}
	return super.telegraph_info()


func _on_attack_windup(a: EnemyAttackData) -> void:
	if a.id == &"burrow_strike":
		_burst_locked = false
		Sfx.play_at(&"mud_bubbles", global_position, 0.0, 0.7)
	elif a.id == &"sand_spit":
		Sfx.play_at(&"spit_charge", global_position + Vector3.UP * 2.6, 0.0, 0.8)


func _process_attack(delta: float) -> void:
	if _attack and _attack.id == &"burrow_strike" and _attack_phase == AttackPhase.ACTIVE:
		_process_burrow(delta)
		return
	super._process_attack(delta)


func _process_burrow(delta: float) -> void:
	_attack_timer -= delta
	if not _burst_locked and _attack_timer <= BURST_TELEGRAPH:
		_burst_locked = true
		_burst_point = target.global_position if target and target.alive else global_position
		_show_ring(_burst_point)
	var goal := _burst_point if _burst_locked else (target.global_position if target else global_position)
	var to := goal - global_position
	to.y = 0.0
	var dist := to.length()
	var speed := BURROW_SPEED
	if _burst_locked:
		speed = maxf(BURROW_SPEED, dist / maxf(_attack_timer, 0.05))
	if dist > 0.05:
		var v := to / dist * minf(speed, dist / maxf(delta, 0.001))
		velocity.x = v.x
		velocity.z = v.z
		_face_direction(to, delta)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	if _attack_timer <= 0.0:
		_burst()


func _burst() -> void:
	var a := _attack
	_hide_ring()
	global_position = Vector3(_burst_point.x, global_position.y, _burst_point.z)
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	_set_buried(false)
	_sink = 0.25
	_emerged_left = EMERGED_TIME
	if target:
		var to := target.global_position - global_position
		to.y = 0.0
		if to.length_squared() > 0.01:
			rotation.y = atan2(-to.x, -to.z)
	_dust(_burst_point, BURST_RADIUS)
	Sfx.play_at(&"mud_burst", _burst_point + Vector3.UP, 2.0, 1.2)
	var p := _find_player()
	if p and p.alive:
		var flat := Vector2(p.global_position.x - _burst_point.x, p.global_position.z - _burst_point.z)
		if flat.length() < 14.0:
			p.camera_rig.add_trauma(0.3)
		if flat.length() <= BURST_RADIUS + Player.RADIUS and absf(p.global_position.y - _burst_point.y) < 3.0:
			var info := DamageInfo.create(a.damage if a else 20.0, DamageInfo.Kind.ENEMY_MELEE, self)
			info.parryable = false
			info.knockback = a.knockback if a else 8.0
			info.direction = Vector3(flat.x, 0.0, flat.y).normalized() if flat.length_squared() > 0.0001 else -global_basis.z
			info.hit_position = _burst_point
			p.receive_area_damage(info)
	Hearing.emit(get_tree(), _burst_point, 20.0, self, Hearing.Kind.IMPACT)
	_end_attack(true)


func _show_ring(at: Vector3) -> void:
	_hide_ring()
	var mi := MeshInstance3D.new()
	mi.name = "BurstWarning"
	var mesh := TorusMesh.new()
	mesh.inner_radius = BURST_RADIUS - 0.22
	mesh.outer_radius = BURST_RADIUS
	mesh.rings = 40
	mesh.ring_segments = 4
	mi.mesh = mesh
	mi.material_override = CombatFx.glow_material(TELEGRAPH_HEAVY_COLOR, 2.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	add_child(mi)
	var ground := at
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 4.0, CombatLayers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		ground = hit.position
	mi.global_position = ground + Vector3.UP * 0.08
	_ring = mi
	_dust(at, 1.2)


func _hide_ring() -> void:
	if _ring and is_instance_valid(_ring):
		_ring.queue_free()
	_ring = null


func _projectile_origin() -> Vector3:
	return global_position + Vector3.UP * 2.8 - global_basis.z * 0.4


func _projectile_color() -> Color:
	return Color(0.86, 0.72, 0.5)


func _projectile_blast_sound() -> StringName:
	return &"mud_spit"


func _die(info: DamageInfo, zone: int) -> void:
	_hide_ring()
	super._die(info, zone)
	if _ripple:
		_ripple.emitting = false


func _process_dead(delta: float) -> void:
	_sink = move_toward(_sink, 1.0, delta * 0.3)
	_pose(delta)
	_corpse_timer -= delta
	if _corpse_timer <= -1.5:
		queue_free()


func _animate(delta: float) -> void:
	var want := 1.0 if buried else 0.0
	_sink = move_toward(_sink, want, delta * (1.4 if want > _sink else 2.4))
	_pose(delta)
	if _ripple:
		_ripple.emitting = buried and state != State.DEAD


func _pose(delta: float) -> void:
	if _rig == null:
		return
	_sway += delta
	var slam_w := 0.0
	var slam_s := 0.0
	var spit := 0.0
	if state == State.ATTACK and _attack:
		match _attack.id:
			&"head_slam":
				slam_w = 1.0 if _attack_phase == AttackPhase.WINDUP else 0.0
				slam_s = 0.0 if _attack_phase == AttackPhase.WINDUP else 1.0
			&"sand_spit":
				spit = 1.0
	var stun := 1.0 if state in [State.STAGGER, State.STUNNED] else 0.0
	_rig.move(&"root", Vector3(0, -SINK_DEPTH * _sink, 0))
	var s := sin(_sway * 1.6) * 0.08
	_rig.rot(&"body", Vector3(-0.15 * slam_w + 0.25 * slam_s, 0, s + sin(_sway * 20.0) * 0.06 * stun))
	_rig.rot(&"seg1", Vector3(-0.2 * slam_w + 0.35 * slam_s - 0.1 * spit, 0, -s * 0.8))
	_rig.rot(&"seg2", Vector3(-0.2 * slam_w + 0.4 * slam_s - 0.15 * spit, 0, s * 0.6))
	_rig.rot(&"head", Vector3(-0.15 * spit + 0.2 * slam_s, sin(_sway * 0.9) * 0.1, 0))


## 모래 속에서 움직일 때 위로 이는 모래 물결
func _make_ripple() -> CPUParticles3D:
	var ps := CPUParticles3D.new()
	ps.name = "SandRipple"
	ps.amount = 16
	ps.lifetime = 0.9
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	ps.emission_sphere_radius = 0.8
	ps.direction = Vector3.UP
	ps.spread = 50.0
	ps.gravity = Vector3(0, -6.0, 0)
	ps.initial_velocity_min = 1.0
	ps.initial_velocity_max = 2.2
	ps.scale_amount_min = 0.5
	ps.scale_amount_max = 1.3
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.12
	sm.radial_segments = 6
	sm.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.72, 0.5)
	m.roughness = 1.0
	sm.material = m
	ps.mesh = sm
	ps.position = Vector3(0, 0.1, 0)
	return ps


func _dust(at: Vector3, radius: float) -> void:
	if not is_inside_tree():
		return
	CombatFx.explosion(self, at + Vector3.UP * 0.3, radius, Color(0.86, 0.74, 0.52))
