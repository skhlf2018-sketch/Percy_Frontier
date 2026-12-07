class_name BrickBird
extends CaveBat
## 태엽 블록새(5지역 파레고, 일반): 노란 판 날개와 주황 부리의 블록 새. 등의 태엽 열쇠가 돌아가는 동안 난다.
## - 높이(4.5~6m) 넓게 맴돌며 머리 위에서 블록을 떨어뜨리고, 틈이 보이면 내리꽂혀 쫀다(막을 수 있다).
## - 태엽이 풀린다: 싸우며 FLY_TIME(14초)을 날면 땅에 내려앉아 REWIND_TIME(3.5초) 동안 열쇠를 다시 감는다.
##   그동안은 날지도 공격하지도 못하고, 등의 열쇠(약점, 배율 2.6)가 빙글빙글 돌며 바로 앞에 있다.

const FLY_TIME := 14.0
const REWIND_TIME := 3.5
const WIDE_ORBIT := 8.0

## 땅에 내려앉아 태엽을 감는 중
var rewinding: bool = false
## 태엽이 남은 시간(초)
var wind_left: float = FLY_TIME

var _rewind_left: float = 0.0
var _key_spin: float = 0.0


func _on_ready() -> void:
	super._on_ready()
	fly_height = randf_range(4.5, 6.0)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	if rewinding:
		velocity.x = 0.0
		velocity.z = 0.0
		_rewind_left -= delta
		if _rewind_left <= 0.0:
			_finish_rewind()
	elif is_engaged():
		wind_left -= delta
		if wind_left <= 0.0 and state != State.ATTACK:
			start_rewind()


## 태엽이 다 풀렸다: 땅에 내려앉아 열쇠를 감는다.
func start_rewind() -> void:
	if rewinding or state == State.DEAD:
		return
	rewinding = true
	flying = false
	_rewind_left = REWIND_TIME
	if _attack:
		_end_attack(false)
	CombatFx.float_text(self, global_position + Vector3.UP * 0.8, "끼리릭…", Color(1.0, 0.9, 0.5))
	Sfx.play_at(&"reload_out", global_position, 0.0, 0.7)


func _finish_rewind() -> void:
	rewinding = false
	wind_left = FLY_TIME
	flying = true
	Sfx.play_at(&"reload_in", global_position, 0.0, 1.3)


func _try_start_attack() -> bool:
	if rewinding:
		return false
	return super._try_start_attack()


func _fly_target_y() -> float:
	if state == State.ATTACK and _attack and _attack.id == &"brick_drop":
		return _ground_y + fly_height
	return super._fly_target_y()


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	if rewinding:
		_stop(delta)
		return
	if _try_start_attack():
		return
	var to_me := global_position - target.global_position
	to_me.y = 0.0
	var ang := atan2(to_me.x, to_me.z) + _orbit_sign * 0.7
	var goal := target.global_position + Vector3(sin(ang), 0.0, cos(ang)) * WIDE_ORBIT
	_move_toward(goal, data.run_speed * 0.8, delta)
	_face_toward(target.global_position, delta)


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null or rewinding:
		return false
	if a.id == &"brick_drop":
		# 블록은 상대 바로 위 근처에서 떨어뜨린다.
		return flat_distance_to(target.global_position) < 9.0
	return true


func _projectile_origin() -> Vector3:
	return global_position - Vector3.UP * 0.3


func _projectile_color() -> Color:
	return ParegoKit.YELLOW


func _projectile_size() -> float:
	return 1.3


func _projectile_blast_sound() -> StringName:
	return &"armor_break"


func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	# 태엽 열쇠: 날 때는 천천히, 감을 때는 빠르게 돈다. 감는 동안은 날개를 접는다.
	_key_spin += delta * (16.0 if rewinding else 4.0)
	_rig.rot(&"key", Vector3(0, _key_spin, 0))
	if rewinding:
		for i in 2:
			var sn := "l" if i == 0 else "r"
			var sx := -1.0 if i == 0 else 1.0
			_rig.rot(StringName("wing_upper_" + sn), Vector3(0, 0, sx * 0.9))
			_rig.rot(StringName("wing_lower_" + sn), Vector3(0, 0, sx * 0.6))


func _die(info: DamageInfo, zone: int) -> void:
	super._die(info, zone)
	BrickDebris.burst(self, global_position, global_position.y - 2.0, [ParegoKit.YELLOW, ParegoKit.ORANGE, ParegoKit.GREY], 8, 1.4, 0.8)
