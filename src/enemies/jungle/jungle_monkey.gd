class_name JungleMonkey
extends Enemy
## 정글투숭이(3지역 베르데온 밀림, 사장님 지정 이름): 무조건 둘이 붙어 다니는 원숭이.
## - 짝: 같은 무리의 투숭이끼리 둘씩 짝을 짓는다(무리 순서 0-1, 2-3, …). 보스가 부르면 한 쌍을 곧바로 짝지어 준다.
##   평소(쉬거나 돌아갈 때)에는 짝 곁 PAIR_DISTANCE 안에 붙어 움직인다. 하나가 싸움에 끌리면 짝도 함께 끌린다.
## - 협공: 플레이어가 바라보는 쪽에 가까운 녀석이 「미끼」가 되어 앞에서 손뼉을 치고(약 올리기) 열매를 던지며 시선을 끌고,
##   다른 하나는 「뒤잡이」가 되어 플레이어 등 뒤로 돌아가 덮친다(등 뒤 덮치기: 막을 수 없다, 등 뒤에 있을 때만).
##   미끼가 손뼉을 치면 뒤잡이가 곧바로 덮친다. 플레이어가 돌아서면 둘의 역할이 바뀐다.
## - 분노: 짝이 쓰러지면 남은 하나가 분노한다(빨라지고, 전조가 짧고, 피해가 1.5배, 눈이 붉게 빛난다).
## - 머리가 약점이다.

signal enraged_now

## 평소 짝과 떨어져 있어도 되는 거리(넘으면 짝 쪽으로 붙는다)
const PAIR_DISTANCE := 2.4
const BAIT_RING := 4.6
const FLANK_RING := 3.0
## 이 각도(플레이어가 보는 방향에서)보다 벗어나 있으면 등 뒤다.
const BEHIND_DEG := 100.0
const RAGE_SPEED := 1.35
const RAGE_DAMAGE := 1.5
const RAGE_WINDUP := 0.75

## 짝(서로 가리킨다)
var partner: JungleMonkey = null
## 짝을 잃고 분노했는지
var enraged: bool = false
## 짝을 한 번이라도 지었는지(짝을 잃은 것과 처음부터 혼자인 것을 가른다)
var had_partner: bool = false

var _pounce_ready: bool = false
var _rage_light: OmniLight3D = null
var _clap: float = 0.0


func _on_ready() -> void:
	pair_up.call_deferred()


## 두 투숭이를 짝짓는다(서로 가리키고, 짝이 쓰러지면 분노하게 잇는다).
static func make_pair(a: JungleMonkey, b: JungleMonkey) -> void:
	if a == null or b == null or a == b:
		return
	a._set_partner(b)
	b._set_partner(a)


func _set_partner(other: JungleMonkey) -> void:
	if partner == other:
		return
	partner = other
	had_partner = true
	if not other.died.is_connected(_on_partner_died):
		other.died.connect(_on_partner_died)


## 무리 안에서 짝을 찾는다: 무리 순서 0-1, 2-3, …(무리의 투숭이 수는 늘 짝수다). 무리가 없으면 가까운 혼자인 투숭이.
func pair_up() -> void:
	if partner != null or state == State.DEAD or not is_inside_tree():
		return
	var mates: Array[JungleMonkey] = []
	if encounter and "members" in encounter:
		for m in encounter.members:
			if m is JungleMonkey and is_instance_valid(m):
				mates.append(m)
	var i := mates.find(self)
	if i >= 0:
		var j := i ^ 1
		if j < mates.size() and mates[j].partner == null:
			make_pair(self, mates[j])
		return
	var best: JungleMonkey = null
	var best_d := 8.0
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		if e is JungleMonkey and e != self and e.is_alive() and (e as JungleMonkey).partner == null:
			var d := global_position.distance_to(e.global_position)
			if d < best_d:
				best_d = d
				best = e
	if best:
		make_pair(self, best)


func has_partner() -> bool:
	return partner != null and is_instance_valid(partner) and partner.is_alive()


func _on_partner_died(_e: Enemy) -> void:
	if state == State.DEAD or enraged:
		return
	enrage()


## 짝을 잃고 분노한다.
func enrage() -> void:
	enraged = true
	damage_mult *= RAGE_DAMAGE
	_spawn_grace = 0.0
	Sfx.play_at(&"goblin_warcry", global_position + Vector3.UP * eye_height, 4.0, 1.6)
	GameEvents.notify("%s이(가) 짝을 잃고 분노했다!" % data.display_name, GameEvents.NoticeKind.WARNING)
	if _rig and _rage_light == null:
		_rage_light = OmniLight3D.new()
		_rage_light.light_color = Color(1.0, 0.15, 0.1)
		_rage_light.light_energy = 1.6
		_rage_light.omni_range = 1.4
		_rage_light.shadow_enabled = false
		_rig.attach_socket(&"head", _rage_light)
	# 분노한 투숭이는 곁의 플레이어를 곧바로 노린다.
	var p := _find_player()
	if p and p.alive and p.global_position.distance_to(global_position) < aggro_release_distance():
		alert(p)
	enraged_now.emit()


## 미끼(플레이어가 바라보는 쪽에 가까운 녀석)인지. 짝이 없으면 미끼도 뒤잡이도 아니다.
func is_bait() -> bool:
	if not has_partner() or target == null:
		return false
	return _view_angle(self) <= _view_angle(partner)


## 플레이어가 바라보는 방향에서 이 몸이 벗어난 각도(도)
func _view_angle(e: Node3D) -> float:
	if target == null:
		return 0.0
	var look := -target.look_basis().z
	look.y = 0.0
	var to := e.global_position - target.global_position
	to.y = 0.0
	if look.length_squared() < 0.001 or to.length_squared() < 0.001:
		return 0.0
	return rad_to_deg(look.angle_to(to))


func behind_target() -> bool:
	return _view_angle(self) > BEHIND_DEG


# --- 감지: 하나가 끌리면 짝도 끌린다 ---

func alert(p: Player) -> void:
	var was := is_engaged()
	super.alert(p)
	if not was and has_partner() and not partner.is_engaged() and p:
		partner.alert(p)


# --- 이동 ---

func _speed() -> float:
	return data.run_speed * (RAGE_SPEED if enraged else 1.0)


func _process_idle(delta: float) -> void:
	_stop(delta)
	_stay_with_partner(delta)


func _process_return(delta: float) -> void:
	super._process_return(delta)
	if has_partner() and partner.state == State.IDLE and state == State.IDLE:
		_stay_with_partner(delta)


## 짝 곁에 붙는다(멀어지면 짝 쪽으로 걸어간다).
func _stay_with_partner(delta: float) -> void:
	if not has_partner():
		return
	var d := flat_distance_to(partner.global_position)
	if d > PAIR_DISTANCE:
		_move_toward(partner.global_position, data.walk_speed * (1.8 if d > PAIR_DISTANCE * 2.0 else 1.0), delta)


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	# 혼자(짝을 잃었거나 처음부터 혼자)면 곧장 덤빈다.
	if not has_partner():
		if _try_start_attack():
			return
		_move_toward(last_known_position, _speed(), delta)
		if _sees_target:
			_face_toward(target.global_position, delta)
		return
	if _try_start_attack():
		return
	var yaw := target.yaw
	var front := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var goal: Vector3
	if is_bait():
		# 미끼: 플레이어 앞쪽 비스듬한 자리(짝이 돌아 들어갈 반대쪽)
		var side := front.cross(Vector3.UP).normalized() * (0.35 if get_instance_id() % 2 == 0 else -0.35)
		goal = target.global_position + (front + side).normalized() * BAIT_RING
	else:
		# 뒤잡이: 플레이어 등 뒤(옆으로 돌아 들어간다)
		var to_me := global_position - target.global_position
		to_me.y = 0.0
		var back := -front
		var around := back if to_me.length_squared() < 0.01 else to_me.normalized().slerp(back, 0.6)
		goal = target.global_position + around.normalized() * FLANK_RING
	_move_toward(goal, _speed(), delta)
	if _sees_target:
		_face_toward(target.global_position, delta)


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	if not has_partner():
		# 혼자면(분노) 손뼉은 치지 않고, 등 뒤 덮치기도 정면에서 한다.
		match a.id:
			&"taunt":
				return false
			&"back_pounce":
				return enraged and ang <= 30.0
		return ang <= 60.0
	var bait := is_bait()
	match a.id:
		&"taunt", &"fruit_throw":
			return bait and ang <= 60.0
		&"back_pounce":
			return not bait and behind_target() and ang <= 35.0
		&"claw_swipe":
			return ang <= 60.0 and (bait or behind_target())
	return true


func _start_attack(a: EnemyAttackData) -> void:
	super._start_attack(a)
	if enraged:
		_attack_timer *= RAGE_WINDUP


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"taunt":
			Sfx.play_at(&"goblin_shout", global_position + Vector3.UP * eye_height, 0.0, 1.7)
		&"back_pounce":
			Sfx.play_at(&"rustle", global_position + Vector3.UP * 0.5, 2.0, 1.3)


## 손뼉(약 올리기): 미끼가 시선을 끄는 순간 뒤잡이가 곧바로 덮친다.
func _on_attack_active(a: EnemyAttackData) -> void:
	if a.id == &"taunt":
		_clap = 0.8
		Sfx.play_at(&"melee_hit", global_position + Vector3.UP * eye_height, -2.0, 2.0)
		if has_partner():
			partner._pounce_ready = true
			partner._cooldowns.erase(&"back_pounce")


func _projectile_color() -> Color:
	return Color(0.95, 0.78, 0.2)


func _projectile_size() -> float:
	return 0.9


func _projectile_origin() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"hand_r") + Vector3.UP * 0.2
	return super._projectile_origin()


func _anim_action() -> StringName:
	if state == State.ATTACK and _attack and _attack.id == &"taunt":
		return &"cast"
	return super._anim_action()


func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	# 손뼉: 두 팔을 앞으로 모았다 벌린다.
	if _clap > 0.0:
		_clap = maxf(0.0, _clap - delta)
		var c := absf(sin(_clap * 20.0))
		_rig.rot(&"arm_upper_l", Vector3(1.4, 0.0, -0.6 + c * 0.5))
		_rig.rot(&"arm_upper_r", Vector3(1.4, 0.0, 0.6 - c * 0.5))
	# 꼬리를 살랑인다.
	_rig.rot(&"tail1", Vector3(0.0, sin(_clock * 2.2) * 0.25, 0.0))
	_rig.rot(&"tail2", Vector3(0.0, sin(_clock * 2.2 + 0.6) * 0.3, 0.0))
	if _rage_light:
		_rage_light.light_energy = 1.3 + 0.5 * sin(_clock * 12.0)
