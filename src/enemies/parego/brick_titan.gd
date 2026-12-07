class_name BrickTitan
extends Enemy
## 합체 블록 거인(5지역 파레고, 정예): 꼬마 블록이들이 합체해 생긴 거인(3.2m). 들판에 혼자 서 있지 않고 합체로만 나타난다(BrickBit).
## - 블록 주먹(막을 수 있다), 쿵 내려찍기(둘레, 막을 수 없다 — 땅이 울린다).
## - 꼬마 블록 던지기: 제 몸의 꼬마 블록이를 떼어 포물선으로 던진다. 떨어진 자리에서 꼬마 블록이(소환, 다시 합체하지 않는다)가 깨어난다.
##   던진 꼬마가 MAX_TOSSED(3) 마리 넘게 살아 있으면 더 던지지 않는다.
## - 등의 무지개빛 「합체 이음새」가 약점이다(배율 2.4): 앞에서는 보이지 않으니 옆이나 뒤로 돌아가라.

const MAX_TOSSED := 3
const BIT_ID := &"brick_bit"

## 던진 꼬마(살아 있는 것만 센다)
var tossed: Array[Enemy] = []


func tossed_alive() -> int:
	var n := 0
	for e in tossed:
		if is_instance_valid(e) and e.is_alive():
			n += 1
	return n


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"titan_punch":
			return ang <= 55.0
		&"bit_toss":
			return ang <= 40.0 and tossed_alive() < MAX_TOSSED
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"titan_slam":
			Sfx.play_at(&"charger_roar", global_position + Vector3.UP * 3.0, 2.0, 0.7)
		&"bit_toss":
			Sfx.play_at(&"spear_whoosh", global_position + Vector3.UP * 2.5, 0.0, 0.6)


func _on_attack_active(a: EnemyAttackData) -> void:
	if a.id == &"titan_slam":
		_slam(a)


## 쿵 내려찍기: 둘레를 친다(막을 수 없다). 블록이 튀고 땅이 울린다.
func _slam(a: EnemyAttackData) -> void:
	CombatFx.ring(self, global_position + Vector3.UP * 0.2, a.reach, Color(0.6, 0.85, 1.0), 0.5)
	BrickDebris.burst(self, global_position + Vector3.UP * 0.4, global_position.y, [ParegoKit.AZURE, ParegoKit.YELLOW, ParegoKit.RED],
		8, a.reach * 0.8, 0.5)
	Sfx.play_at(&"wall_crash", global_position, 4.0, 0.6)
	var p := _find_player()
	if p and p.global_position.distance_to(global_position) < 18.0:
		p.camera_rig.add_trauma(0.35)
	_attack_hit_done = false
	_try_hit_target(a)


## 꼬마 블록 던지기: 상대 발밑을 노려 던지고, 떨어지는 때에 맞춰 그 자리에 꼬마 블록이를 깨운다.
func _fire_projectile(a: EnemyAttackData) -> void:
	if a.id != &"bit_toss" or target == null:
		super._fire_projectile(a)
		return
	var origin := _projectile_origin()
	var aim := target.global_position + Vector3.UP * 0.4
	aim += Vector3(target.velocity.x, 0.0, target.velocity.z) * 0.4
	_launch_projectile(a, origin, aim)
	var vel := Enemy.ballistic_velocity(origin, aim, a.projectile_speed, a.projectile_gravity)
	var flat := Vector2(vel.x, vel.z).length()
	var flight := Vector2(aim.x - origin.x, aim.z - origin.z).length() / maxf(flat, 0.5)
	get_tree().create_timer(flight).timeout.connect(spawn_tossed_bit.bind(aim))


## 던진 꼬마가 떨어진 자리에서 깨어난다(소환: 경험치만 주고, 다시 합체하지 않는다).
func spawn_tossed_bit(at: Vector3) -> Enemy:
	if state == State.DEAD or not is_inside_tree() or tossed_alive() >= MAX_TOSSED:
		return null
	var parent := get_parent() as Node3D
	if parent == null:
		return null
	var bit := EnemyBody.create(BIT_ID)
	if bit == null:
		return null
	var point := at
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 8.0, CombatLayers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		point = hit.position
	bit.summoned = true
	bit.position = parent.to_local(point + Vector3.UP * 0.1)
	parent.add_child(bit)
	bit.reset_physics_interpolation()
	tossed.append(bit)
	if target and is_instance_valid(target):
		bit.alert(target)
	return bit


func _projectile_origin() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"hand_r") + Vector3.UP * 0.5
	return super._projectile_origin()


func _projectile_color() -> Color:
	return ParegoKit.AZURE


func _projectile_size() -> float:
	return 2.2


func _projectile_blast_sound() -> StringName:
	return &"wall_crash"


func _die(info: DamageInfo, zone: int) -> void:
	super._die(info, zone)
	BrickDebris.burst(self, global_position + Vector3.UP * 1.6, global_position.y,
		[ParegoKit.AZURE, ParegoKit.YELLOW, ParegoKit.RED, ParegoKit.LIME, ParegoKit.ORANGE], 22, 3.0, 1.5, Vector3.INF, 1.6)
