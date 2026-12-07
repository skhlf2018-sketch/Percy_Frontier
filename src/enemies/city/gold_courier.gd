class_name GoldCourier
extends Enemy
## 황금 배달 로봇(4지역 포르스 시티, 희귀): 밤에만 네온 거리를 달리는 금빛 바퀴 상자 로봇.
## - 사람을 보면 도망친다: 상대와 12~18m를 두려고 달리며(어그로가 풀리는 거리 안), 뒤로 택배 폭탄을 던진다.
## - 너무 가까이 오면(5m 안) 급발진해 박는다(막을 수 없다). 벽·차에 부딪히면 멈춘다.
## - 한참(7초) 달리면 엔진이 뜨거워져 2.5초 동안 멈춰 서고, 그때 짐칸(약점, 배율 2.6)이 열린다. 김이 나며 주황 불이 깜빡인다.
## - 처음 쓰러뜨리면 「번개 배송」을 반드시 떨어뜨린다(CityDrops).

const KEEP_NEAR := 12.0
const KEEP_FAR := 18.0
const RUN_LIMIT := 7.0
const OVERHEAT_TIME := 2.5

var overheated: bool = false

var _cargo: Hurtbox = null
var _run_time: float = 0.0
var _heat_left: float = 0.0
var _wheel_spin: float = 0.0


func _on_ready() -> void:
	for hb in find_children("CargoHurtbox", "Hurtbox", true, false):
		_cargo = hb


func cargo_exposed() -> bool:
	return _cargo != null and _cargo.is_enabled()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	if overheated:
		_heat_left -= delta
		if _heat_left <= 0.0:
			overheated = false
			_run_time = 0.0
	if _cargo and _cargo.is_enabled() != overheated:
		_cargo.set_enabled(overheated)


## 엔진 과열: 멈춰 서서 짐칸을 연다.
func overheat() -> void:
	if overheated or state == State.DEAD:
		return
	overheated = true
	_heat_left = OVERHEAT_TIME
	if _attack:
		_end_attack(false)
	Sfx.play_at(&"overheat", global_position + Vector3.UP, 4.0, 0.8)
	CombatFx.impact(self, global_position + Vector3.UP * 1.2, Color(1.0, 0.6, 0.2), 0.5, 0.4)
	GameEvents.notify("%s의 엔진이 뜨거워졌다 — 열린 짐칸을 노려라" % data.display_name, GameEvents.NoticeKind.INFO)


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	if overheated:
		_stop(delta * 2.0)
		return
	if _try_start_attack():
		return
	var to_me := global_position - target.global_position
	to_me.y = 0.0
	var dist := to_me.length()
	var away := to_me / maxf(dist, 0.01)
	if dist < KEEP_FAR:
		# 도망친다: 상대 반대쪽으로, 조금씩 비스듬히(지그재그)
		var zig := away.cross(Vector3.UP) * sin(_clock * 1.3) * 0.6
		_move_toward(global_position + (away + zig).normalized() * 6.0, data.run_speed, delta)
		_run_time += delta
	elif dist > KEEP_FAR + 4.0:
		_move_toward(target.global_position, data.walk_speed, delta)
		_run_time += delta * 0.5
	else:
		_stop(delta)
		_face_toward(target.global_position, delta)
	if _run_time >= RUN_LIMIT:
		overheat()


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null or overheated:
		return false
	match a.id:
		&"speed_ram":
			return flat_distance_to(target.global_position) < 5.5 and facing_angle_to(target.global_position) <= 25.0
		&"parcel_bomb":
			return true
	return true


## 택배 폭탄은 뒤 짐칸 위에서 던진다.
func _projectile_origin() -> Vector3:
	return global_position + Vector3.UP * 1.4 + global_basis.z * 0.4


func _projectile_color() -> Color:
	return Color(1.0, 0.78, 0.3)


func _projectile_size() -> float:
	return 1.2


func _projectile_blast_sound() -> StringName:
	return &"explosion"


func _on_attack_windup(a: EnemyAttackData) -> void:
	if a.id == &"speed_ram":
		Sfx.play_at(&"overheat", global_position + Vector3.UP * 0.8, 0.0, 1.6)


func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	var v := Vector2(velocity.x, velocity.z).length()
	_wheel_spin += v * delta / 0.28
	for k in 4:
		_rig.rot(StringName("wheel%d" % k), Vector3(-_wheel_spin, 0, 0))
	# 과열: 짐칸이 들썩이고 몸이 떤다.
	var shake := sin(_clock * 40.0) * 0.02 if overheated else 0.0
	_rig.move(&"chassis", Vector3(shake, absf(shake), 0))
	_rig.rot(&"cargo", Vector3(-0.35 if overheated else 0.0, 0, 0))
	_rig.rot(&"head", Vector3(_anim.look_pitch * 0.3, _anim.look_yaw * 0.5, 0))
