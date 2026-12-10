class_name HitFeel
extends Node
## 타격감: 플레이어의 공격이 맞으면 보이고 들리는 것만 더한다(판정·피해·경직 규칙은 그대로).
## - 빨간 홀로그램 정육면체 조각(HoloShards): 약한 타격 4~6개, 약점·큰 피해는 더 많고 크게, 처치는 한 번 크게 터진다.
## - 적의 맞는 반응(Enemy.hit_react): 맞은 쪽으로 움찔 밀렸다 돌아오고, 근접은 아주 잠깐 동작이 멈칫(국소 히트스톱).
## - 소리: 묵직한 저음 한 겹, 재질(쇠·블록·장갑)별 한 겹, 처치 때 데이터가 흩어지는 소리.
## - 화면: 처치와 약점 명중 때 작은 흔들림(설정 「화면 흔들림」을 따른다).
## HUD가 플레이어와 함께 만든다. 히트마커·피해 숫자·기본 명중음은 HUD가 그대로 낸다.

## 근접 명중 때 적 동작이 멈칫하는 시간(실제 초). 게임 시간(Engine.time_scale)은 건드리지 않는다.
const MELEE_FREEZE := 0.05
const MELEE_FREEZE_STRONG := 0.08
const SOUND_COOLDOWN := 0.05

enum Surface { FLESH, SHELL, METAL, BRICK }

var player: Player = null
var _sound_cooldown: float = 0.0
var _kill_sound_cooldown: float = 0.0


func _ready() -> void:
	GameEvents.hit_confirmed.connect(_on_hit)


func _process(delta: float) -> void:
	_sound_cooldown = maxf(0.0, _sound_cooldown - delta)
	_kill_sound_cooldown = maxf(0.0, _kill_sound_cooldown - delta)


## 조준선이 가리키는 적이 range_m보다 멀리 있는지(그 사이에 벽이 있으면 false). 「너무 멀다」 표시에 쓴다.
static func target_beyond_range(p: Player, range_m: float, look_m: float = 600.0) -> bool:
	if p == null or not p.is_inside_tree():
		return false
	var aim := p.get_aim_transform()
	var from := aim.origin
	var fwd := -aim.basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + fwd * look_m, CombatLayers.PLAYER_ATTACK_MASK, [p.get_rid()])
	q.collide_with_areas = true
	var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not (hit.collider is Hurtbox):
		return false
	return from.distance_to(hit.position) > range_m


## 맞은 세기(0~1): 적 최대 체력에 견준 이번 피해. 보스처럼 체력이 큰 적도 약점·처치는 크게 보인다.
static func strength_of(result: HitResult) -> float:
	var target := result.target as Enemy
	var ratio := 0.0
	if target and target.data and target.data.max_hp > 0.0:
		ratio = result.damage / target.data.max_hp
	var s := clampf(ratio * 4.0, 0.0, 1.0)
	if result.is_weak_point():
		s = maxf(s, 0.6)
	if result.staggered or result.armor_broken:
		s = maxf(s, 0.7)
	return s


## 이번 명중에 낼 조각 수(화질 배율 전). 약한 타격 4~6, 센 타격 최대 13, 처치는 따로.
static func shard_count(result: HitResult) -> int:
	var s := strength_of(result)
	return 4 + roundi(s * 7.0) + randi_range(0, 2)


static func material_of(target: Node) -> int:
	if target == null:
		return Surface.FLESH
	var path := ""
	var scr: Script = target.get_script()
	if scr:
		path = scr.resource_path
	if path.contains("/city/") or path.contains("sentry") or path.contains("sports_car"):
		return Surface.METAL
	if path.contains("/parego/"):
		return Surface.BRICK
	return Surface.FLESH


func _on_hit(result: HitResult) -> void:
	if result == null or not (result.target is Node3D):
		return
	var target := result.target as Node3D
	if not is_instance_valid(target):
		return
	var enemy := target as Enemy
	if enemy and enemy.hidden_from_hud():
		return
	var melee := result.kind == DamageInfo.Kind.MELEE
	var dir := _hit_direction(result, melee)
	var s := strength_of(result)
	# 조각: 맞은 자리에서 맞은 방향(공격이 들어온 쪽의 반대)으로 튄다. 곧장 뒤로만 날면 적의 몸에 가려 안 보이므로
	# 몸 겉면(조금 앞)에서 나와 옆·위로 퍼지며 뒤쪽으로 흐른다.
	var side := dir.cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 0.0001 else Vector3.RIGHT
	var size := lerpf(0.1, 0.17, s)
	var speed := lerpf(2.6, 4.4, s) + (0.8 if melee else 0.0)
	var count := shard_count(result)
	var at := result.position - dir * 0.18
	var half := count / 2
	# 양옆으로 나눠 낸다(한쪽으로만 몰리지 않게).
	HoloShards.burst(target, at, (dir * 0.45 + side * 0.8 + Vector3.UP * 0.25).normalized(), half, size, speed, 0.45)
	HoloShards.burst(target, at, (dir * 0.45 - side * 0.8 + Vector3.UP * 0.25).normalized(), count - half, size, speed, 0.45)
	if result.killed:
		_kill_burst(target, enemy, dir)
	elif enemy:
		var freeze := 0.0
		if melee:
			freeze = MELEE_FREEZE_STRONG if s >= 0.6 else MELEE_FREEZE
		enemy.hit_react(dir, (0.5 + s * 0.8) * (1.3 if melee else 1.0), freeze, result.is_weak_point())
	_play_sounds(result, target, melee, s)
	if player and is_instance_valid(player) and player.camera_rig:
		if result.killed:
			player.camera_rig.add_trauma(0.14)
		elif not melee:
			# 총 명중: 화면이 아주 살짝 흔들린다(근접은 WeaponManager가 이미 흔든다).
			player.camera_rig.add_trauma(0.06 if result.is_weak_point() else 0.035)


## 조각이 튈 쪽: 플레이어 눈에서 맞은 자리로 가는 방향(총알이 들어온 쪽의 반대). 근접은 휘두른 쪽으로 옆으로 조금 흩는다.
func _hit_direction(result: HitResult, melee: bool) -> Vector3:
	var from := result.position - Vector3.FORWARD
	if player and is_instance_valid(player):
		from = player.get_eye_position()
	var d := result.position - from
	if d.length_squared() < 0.0001:
		d = Vector3.FORWARD
	d = d.normalized()
	if melee:
		var side := d.cross(Vector3.UP)
		if side.length_squared() > 0.0001:
			d = (d + side.normalized() * randf_range(-0.7, 0.7)).normalized()
	return d


## 처치: 몸 한가운데에서 사방으로 크게 한 번 터진다.
func _kill_burst(target: Node3D, enemy: Enemy, dir: Vector3) -> void:
	var h := enemy.eye_height if enemy else 1.0
	var center := target.global_position + Vector3.UP * h * 0.6
	var big := 1.0
	if enemy and enemy.is_boss():
		big = 2.0
	HoloShards.burst(target, center, dir * 0.6 + Vector3.UP * 0.4, roundi(18 * big), 0.13 * sqrt(big),
		3.6 * sqrt(big), 1.0)


func _play_sounds(result: HitResult, target: Node3D, melee: bool, s: float) -> void:
	if result.killed:
		if _kill_sound_cooldown <= 0.0:
			_kill_sound_cooldown = 0.08
			Sfx.play(&"kill_shatter", -4.0)
		return
	if _sound_cooldown > 0.0:
		return
	_sound_cooldown = SOUND_COOLDOWN
	# 묵직한 저음 한 겹: 모든 명중에 깔고, 근접·센 타격일수록 크게
	Sfx.play(&"hit_thump", lerpf(-10.0, -2.0, s) + (2.0 if melee else 0.0), randf_range(0.92, 1.08))
	match material_of(target):
		Surface.METAL:
			Sfx.play(&"hit_metal", -8.0, randf_range(0.9, 1.1))
		Surface.BRICK:
			Sfx.play(&"hit_brick", -6.0, randf_range(0.9, 1.15))
