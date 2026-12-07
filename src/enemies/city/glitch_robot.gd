class_name GlitchRobot
extends Enemy
## 「오)?,<류]난 로#@봇」(4지역 포르스 시티, 일반): 머리 회로가 깨져 고장 난 사람 모양 로봇. 이름을 일부러 깨진 글자로 쓴다(사장님 결정).
## "오류" 느낌의 움직임:
##  - 움찔: 몸 곳곳이 수시로 홱 꺾였다 돌아온다(머리·팔·몸통).
##  - 멈칫: 쫓아오다 갑자기 0.3~0.5초 동안 굳는다.
##  - 끊김 이동: 쫓는 동안 몇 초마다 화면이 끊기듯 몇 걸음(3~5m) 앞이나 옆으로 순간이동한다(벽 너머로는 가지 않는다).
## 공격:
##  - 오류 주먹: 곁의 상대를 친다(막을 수 있다).
##  - 지지직 순간 베기: 몸이 지지직 깜빡이다(전조) 상대 바로 앞에 나타나 벤다(막을 수 없다, 감전 누적).
##  - 잡음 폭발: 몸에서 전기 잡음이 터진다(둘레 3.6m, 막을 수 없다 — 멀리 물러나거나 회피로 피한다).
## 깨진 머리 회로가 약점이다(배율 2.2). 로봇이라 피가 없고 독이 듣지 않는다.

signal blinked(from: Vector3, to: Vector3)

const BLINK_MIN := 2.4
const BLINK_MAX := 4.2
const BLINK_DIST := Vector2(3.0, 5.0)
const STUTTER_CHANCE := 0.35
const BURST_RADIUS := 3.6

## 순간이동한 횟수(테스트용)
var blinks: int = 0

var _blink_timer: float = 3.0
var _stutter: float = 0.0
var _twitch_bone: StringName = &""
var _twitch: Vector3 = Vector3.ZERO
var _twitch_timer: float = 0.0
var _flicker: float = 0.0
var _rng := RandomNumberGenerator.new()


func _on_ready() -> void:
	_rng.randomize()
	_blink_timer = _rng.randf_range(BLINK_MIN, BLINK_MAX)


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	# 멈칫: 굳어 있는 동안은 아무것도 하지 않는다.
	if _stutter > 0.0:
		_stutter -= delta
		_stop(delta * 4.0)
		return
	if _try_start_attack():
		return
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_timer = _rng.randf_range(BLINK_MIN, BLINK_MAX)
		if _rng.randf() < STUTTER_CHANCE:
			_stutter = _rng.randf_range(0.3, 0.5)
			_flicker = _stutter
			Sfx.play_at(&"shock", global_position + Vector3.UP * 1.5, -8.0, 1.6)
			return
		if flat_distance_to(target.global_position) > 3.5:
			glitch_step()
	super._process_chase(delta)


## 끊김 이동: 상대 쪽(조금 옆으로 비껴) 몇 걸음 앞으로 순간이동한다. 벽·물건이 막으면 하지 않는다. 옮겼으면 true.
func glitch_step() -> bool:
	if target == null:
		return false
	var to := target.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.5:
		return false
	var dir := to / dist
	var side := dir.cross(Vector3.UP) * _rng.randf_range(-0.8, 0.8)
	var step := minf(_rng.randf_range(BLINK_DIST.x, BLINK_DIST.y), dist - 2.0)
	if step < 1.0:
		return false
	return _warp_to(global_position + (dir + side).normalized() * step)


## 순간이동: 가는 길이 막히지 않았고 그 자리에 바닥이 있으면 옮긴다.
func _warp_to(point: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 1.0
	var to := Vector3(point.x, from.y, point.z)
	var q := PhysicsRayQueryParameters3D.create(from, to, CombatLayers.WORLD)
	if not space.intersect_ray(q).is_empty():
		return false
	var down := PhysicsRayQueryParameters3D.create(to + Vector3.UP * 1.5, to + Vector3.DOWN * 4.0, CombatLayers.WORLD)
	var hit := space.intersect_ray(down)
	if hit.is_empty():
		return false
	var old := global_position
	var ground: Vector3 = hit.position
	CombatFx.impact(self, old + Vector3.UP * 1.0, Color(0.9, 0.3, 1.0), 0.5, 0.2)
	global_position = ground + Vector3.UP * 0.05
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	CombatFx.impact(self, global_position + Vector3.UP * 1.0, Color(0.3, 1.0, 0.9), 0.5, 0.2)
	CombatFx.tracer(self, old + Vector3.UP * 1.0, global_position + Vector3.UP * 1.0, Color(0.6, 0.5, 1.0), 0.03, 0.12)
	Sfx.play_at(&"shock", global_position + Vector3.UP * 1.2, -4.0, 1.8)
	_flicker = 0.25
	blinks += 1
	blinked.emit(old, global_position)
	return true


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"error_punch":
			return ang <= 50.0
		&"glitch_slash":
			return ang <= 60.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"glitch_slash":
			_flicker = a.windup * _telegraph_mult()
			Sfx.play_at(&"shock", global_position + Vector3.UP * 1.5, 0.0, 0.7)
		&"noise_burst":
			Sfx.play_at(&"overheat", global_position + Vector3.UP * 1.2, 2.0, 0.6)


func _on_attack_active(a: EnemyAttackData) -> void:
	match a.id:
		&"glitch_slash":
			_glitch_slash(a)
		&"noise_burst":
			_noise_burst(a)


## 지지직 순간 베기: 상대 바로 앞(1.4m)에 나타나 벤다.
func _glitch_slash(a: EnemyAttackData) -> void:
	if target == null or not target.alive:
		return
	var to := target.global_position - global_position
	to.y = 0.0
	if to.length() > 1.8:
		_warp_to(target.global_position - to.normalized() * 1.4)
	_attack_dir = _flat_dir_to(target.global_position)
	rotation.y = atan2(-_attack_dir.x, -_attack_dir.z)
	_try_hit_target(a)


## 잡음 폭발: 둘레의 상대에게 막을 수 없는 전기 피해(회피 무적으로 피한다).
func _noise_burst(a: EnemyAttackData) -> void:
	var c := global_position + Vector3.UP * 1.0
	CombatFx.ring(self, global_position + Vector3.UP * 0.3, BURST_RADIUS, Color(0.7, 0.4, 1.0), 0.4)
	CombatFx.explosion(self, c, 1.6, Color(0.6, 0.5, 1.0, 0.5))
	Sfx.play_at(&"shock", c, 4.0, 0.9)
	var p := _find_player()
	if p == null or not p.alive or flat_distance_to(p.global_position) > BURST_RADIUS + Player.RADIUS:
		return
	var info := DamageInfo.create(a.damage * damage_mult, DamageInfo.Kind.ENEMY_MELEE, self)
	info.parryable = false
	info.knockback = a.knockback
	info.status_buildup = a.status_buildup()
	info.direction = _flat_dir_to(p.global_position)
	info.hit_position = c
	p.receive_area_damage(info)


func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	# 움찔: 아무 뼈나 갑자기 홱 꺾였다가 돌아온다.
	_twitch_timer -= delta
	if _twitch_timer <= 0.0:
		_twitch_timer = _rng.randf_range(0.25, 0.9)
		var bones: Array[StringName] = [&"head", &"arm_upper_l", &"arm_upper_r", &"chest", &"neck", &"arm_lower_r"]
		_twitch_bone = bones[_rng.randi() % bones.size()]
		_twitch = Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.7, 0.7), _rng.randf_range(-0.5, 0.5))
	_twitch = _twitch.move_toward(Vector3.ZERO, delta * 4.0)
	if _twitch_bone != &"" and _twitch.length_squared() > 0.0001:
		_rig.rot(_twitch_bone, _twitch)
	# 깜빡임: 지지직 하는 동안 몸이 끊겨 보인다.
	_flicker = maxf(0.0, _flicker - delta)
	if _visual:
		_visual.visible = _flicker <= 0.0 or fmod(_clock * 22.0, 1.0) > 0.35


func _die(info: DamageInfo, zone: int) -> void:
	_flicker = 0.0
	if _visual:
		_visual.visible = true
	super._die(info, zone)
	CombatFx.impact(self, global_position + Vector3.UP * 1.6, Color(0.4, 1.0, 0.6), 0.4, 0.3)
