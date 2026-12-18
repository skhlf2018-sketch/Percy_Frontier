class_name BrickThrower
extends Enemy
## 블록 투척꾼(5지역 파레고, 일반): 등에 블록 가방을 멘 땅딸막한 블록 인형.
## - 거리를 둔다: 상대가 KEEP_NEAR(7m)보다 가까우면 뒤로 물러나고, 너무 멀면 다가온다.
## - 블록 세 개 던지기: 작은 블록 셋을 부채꼴로 던진다. 떨어진 블록은 「밟으면 아픈 블록」(StepBrick)이 되어 한동안 남는다
##   (밟으면 아프고 잠깐 발이 굼떠진다). 블록 가방 휘두르기(막을 수 있다).
## - 등의 블록 가방이 약점이다(배율 2.2).

const KEEP_NEAR := 7.0
const KEEP_FAR := 16.0
const FAN := 3
const FAN_SPREAD := 14.0
const STEP_DAMAGE := 10.0
const COLORS: Array[Color] = [ParegoKit.RED, ParegoKit.YELLOW, ParegoKit.BLUE, ParegoKit.LIME, ParegoKit.ORANGE]

## 땅에 남긴 블록(테스트용, 사라진 것은 빠진다)
var step_bricks: Array[StepBrick] = []


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	if _try_start_attack():
		return
	var to_me := global_position - target.global_position
	to_me.y = 0.0
	var dist := to_me.length()
	if dist < KEEP_NEAR:
		_move_toward(global_position + to_me.normalized() * 5.0, data.run_speed * 0.8, delta)
		_face_toward(target.global_position, delta * 0.5)
	elif dist > KEEP_FAR:
		_move_toward(last_known_position, data.run_speed, delta)
	else:
		_stop(delta)
		_face_toward(target.global_position, delta)


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"bag_swing":
			return ang <= 50.0
		&"brick_volley":
			return ang <= 35.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	if a.id == &"brick_volley":
		Sfx.play_at(&"spear_whoosh", global_position + Vector3.UP * 1.2, -2.0, 1.2)


## 블록 세 개를 부채꼴로 던지고, 떨어지는 때에 맞춰 그 자리에 「밟으면 아픈 블록」을 남긴다.
func _fire_projectile(a: EnemyAttackData) -> void:
	if a.id != &"brick_volley" or target == null:
		super._fire_projectile(a)
		return
	var origin := _projectile_origin()
	var aim := target.global_position + Vector3.UP * 0.2
	aim += Vector3(target.velocity.x, 0.0, target.velocity.z) * 0.35
	var rel := aim - origin
	for i in FAN:
		var ang := deg_to_rad(FAN_SPREAD) * (float(i) - float(FAN - 1) * 0.5)
		var land := origin + rel.rotated(Vector3.UP, ang)
		_launch_projectile(a, origin, land)
		var vel := Enemy.ballistic_velocity(origin, land, a.projectile_speed, a.projectile_gravity)
		var flight := Vector2(land.x - origin.x, land.z - origin.z).length() / maxf(Vector2(vel.x, vel.z).length(), 0.5)
		get_tree().create_timer(flight).timeout.connect(drop_step_brick.bind(land, COLORS[(i + randi()) % COLORS.size()]))


## at 바로 아래 땅에 「밟으면 아픈 블록」을 놓는다.
func drop_step_brick(at: Vector3, col: Color) -> StepBrick:
	if not is_inside_tree():
		return null
	var point := at
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 8.0, CombatLayers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		point = hit.position
	var sb := StepBrick.spawn(self, point, EnemyPower.monster_damage(STEP_DAMAGE) * damage_mult, col, self)
	if sb:
		var keep: Array[StepBrick] = []
		for x in step_bricks:
			if is_instance_valid(x):
				keep.append(x)
		keep.append(sb)
		step_bricks = keep
	return sb


func _projectile_origin() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"hand_r") + Vector3.UP * 0.3
	return super._projectile_origin()


func _projectile_color() -> Color:
	return ParegoKit.ORANGE


func _projectile_size() -> float:
	return 0.8


func _projectile_blast_sound() -> StringName:
	return &"armor_break"


func _die(info: DamageInfo, zone: int) -> void:
	super._die(info, zone)
	BrickDebris.burst(self, global_position + Vector3.UP * 0.8, global_position.y, [ParegoKit.ORANGE, ParegoKit.BROWN, ParegoKit.WHITE],
		10, 1.4, 1.0)
