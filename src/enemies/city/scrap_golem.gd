class_name ScrapGolem
extends Enemy
## 고철 거인(4지역 포르스 시티 고철 야적장, 정예): 고철이 가슴의 자석 코어에 달라붙어 생긴 거인(3.4m).
## - 고철 주먹(막을 수 있다), 고철 내려찍기(둘레, 막을 수 없다), 고철 던지기(포물선).
## - 자석 끌어당기기: 상대를 자기 쪽으로 끌어당긴다(막을 수 없다, 피해는 작다). 끌려온 뒤 주먹이 이어지기 쉽다.
## - 자석 코어(약점, 배율 2.6)는 끌어당기는 동안과 내려찍은 뒤(2.5초) 파랗게 드러난다. 그 밖에는 고철에 덮여 있다.

const CORE_AFTER_SLAM := 2.5

var _core: Hurtbox = null
var _core_left: float = 0.0


func _on_ready() -> void:
	for hb in find_children("CoreHurtbox", "Hurtbox", true, false):
		_core = hb


## 자석 코어가 드러났는지
func core_exposed() -> bool:
	return _core != null and _core.is_enabled()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	_core_left = maxf(0.0, _core_left - delta)
	var pulling := state == State.ATTACK and _attack != null and _attack.id == &"magnet_pull"
	var exposed := pulling or _core_left > 0.0
	if _core and _core.is_enabled() != exposed:
		_core.set_enabled(exposed)


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"fist_swipe":
			return ang <= 55.0
		&"magnet_pull", &"scrap_throw":
			return ang <= 40.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"scrap_slam":
			Sfx.play_at(&"charger_roar", global_position + Vector3.UP * 3.0, 2.0, 0.5)
		&"magnet_pull":
			Sfx.play_at(&"overheat", global_position + Vector3.UP * 2.5, 2.0, 0.5)


func _on_attack_active(a: EnemyAttackData) -> void:
	match a.id:
		&"scrap_slam":
			_slam(a)
		&"magnet_pull":
			_pull(a)


## 고철 내려찍기: 둘레를 친다(막을 수 없다). 치고 나면 코어가 드러난다.
func _slam(a: EnemyAttackData) -> void:
	_core_left = CORE_AFTER_SLAM
	CombatFx.ring(self, global_position + Vector3.UP * 0.2, a.reach, Color(0.6, 0.5, 0.4), 0.5)
	Sfx.play_at(&"wall_crash", global_position, 4.0, 0.5)
	var p := _find_player()
	if p and p.global_position.distance_to(global_position) < 18.0:
		p.camera_rig.add_trauma(0.35)
	_attack_hit_done = false
	_try_hit_target(a)


## 자석 끌어당기기: 보이는 상대를 끌어당긴다(회피 무적으로 피한다).
func _pull(a: EnemyAttackData) -> void:
	var p := _find_player()
	if p == null or not p.alive or flat_distance_to(p.global_position) > a.max_range + 1.0:
		return
	if not CombatQuery.has_line_of_sight(get_world_3d(), global_position + Vector3.UP * 2.6, p.get_chest_position()):
		return
	CombatFx.tracer(self, global_position + Vector3.UP * 2.6, p.get_chest_position(), Color(0.35, 0.6, 1.0), 0.06, 0.4)
	var info := DamageInfo.create(a.damage * damage_mult, DamageInfo.Kind.ENEMY_MELEE, self)
	info.parryable = false
	info.knockback = a.knockback
	info.direction = _flat_dir_to(p.global_position)
	info.hit_position = global_position + Vector3.UP * 2.6
	p.receive_area_damage(info)


func _projectile_origin() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"hand_r") + Vector3.UP * 0.4
	return super._projectile_origin()


func _projectile_color() -> Color:
	return Color(0.45, 0.32, 0.22)


func _projectile_size() -> float:
	return 1.6


func _projectile_blast_sound() -> StringName:
	return &"wall_crash"
