class_name MossTortoise
extends Enemy
## 이끼섬 거북(3지역 베르데온 밀림, 희귀): 등딱지 위에 이끼와 고사리가 자라 걸어 다니는 섬처럼 보이는 늙은 거북.
## 천둥 폭포 웅덩이 가에만 한 마리 산다(출현 조건). 처음 쓰러뜨리면 「거북섬의 작살」을 반드시 떨어뜨린다.
## - 등딱지는 거의 뚫리지 않는다(장갑 900). 머리를 내밀었을 때만 머리(약점, 배율 2.2)를 맞힐 수 있다.
## - 부리 물기(막을 수 있다), 물줄기 뿜기(멀리, 밀쳐 낸다), 등딱지 내려찍기(둘레, 막을 수 없다: 몸을 들 때 물러나라).
## - 등딱지에 숨기: 다치면 머리와 다리를 넣고 숨어 상처를 아문다(받는 피해 80% 감소, 머리를 맞힐 수 없다). 숨는 동안이 쉴 틈이다.

const HIDE_TIME := 4.5
const HIDE_HEAL := 0.025
const HIDE_DAMAGE_MULT := 0.2

var hidden: bool = false

var _hide_left: float = 0.0
var _head: Hurtbox = null
var _tuck: float = 0.0


func _on_ready() -> void:
	for hb in find_children("HeadHurtbox", "Hurtbox", true, false):
		_head = hb


## 등딱지 위의 풀(고사리·덤불)을 얹는다(나무와 같은 잎 재질).
func _on_body_built(rig_node: CreatureRig) -> void:
	var garden := Node3D.new()
	garden.name = "ShellGarden"
	rig_node.attach_socket(&"shell", garden)
	var plants: Array = [[JungleTreeKit.fern(881, 1), Vector3(0.3, -0.15, -0.2), 0.8], [JungleTreeKit.fern(882, 1),
		Vector3(-0.45, -0.25, 0.5), 0.6], [JungleTreeKit.bush(883, 1), Vector3(0.1, -0.1, 0.35), 0.5],
		[JungleTreeKit.palm(884, 0), Vector3(-0.2, -0.2, -0.35), 0.28]]
	for p: Array in plants:
		var mi := MeshInstance3D.new()
		mi.mesh = p[0]
		mi.material_override = TreeKit.material()
		mi.position = p[1]
		mi.scale = Vector3.ONE * float(p[2])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		garden.add_child(mi)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	if hidden:
		_hide_left -= delta
		hp = minf(data.max_hp, hp + data.max_hp * HIDE_HEAL * delta)
		if _hide_left <= 0.0:
			_set_hidden(false)
	_tuck = move_toward(_tuck, 1.0 if hidden else 0.0, delta * 3.0)


func _set_hidden(on: bool) -> void:
	hidden = on
	if _head:
		_head.set_enabled(not on)
	if on:
		_hide_left = HIDE_TIME
		GameEvents.notify("%s이(가) 등딱지 속에 숨어 상처를 아문다" % data.display_name, GameEvents.NoticeKind.INFO)


func _apply_damage(amount: float, info: DamageInfo, zone: int) -> void:
	super._apply_damage(amount * (HIDE_DAMAGE_MULT if hidden else 1.0), info, zone)


func _process_chase(delta: float) -> void:
	if hidden:
		_stop(delta)
		return
	super._process_chase(delta)


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null or hidden:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"snap_bite":
			return ang <= 45.0
		&"water_jet":
			return ang <= 35.0
		&"withdraw":
			return health_ratio() < 0.6
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"shell_slam":
			Sfx.play_at(&"charger_roar", global_position + Vector3.UP * 1.5, 2.0, 0.5)
		&"water_jet":
			Sfx.play_at(&"spit_charge", global_position + Vector3.UP * 1.5, 2.0, 0.6)


func _on_attack_active(a: EnemyAttackData) -> void:
	match a.id:
		&"withdraw":
			_set_hidden(true)
		&"shell_slam":
			CombatFx.ring(self, global_position + Vector3.UP * 0.2, a.reach, Color(0.6, 0.55, 0.4), 0.5)
			Sfx.play_at(&"wall_crash", global_position, 4.0, 0.5)
			var p := _find_player()
			if p and p.global_position.distance_to(global_position) < 14.0:
				p.camera_rig.add_trauma(0.25)


func _projectile_origin() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"head") - global_basis.z * 0.4
	return super._projectile_origin()


func _projectile_color() -> Color:
	return Color(0.6, 0.85, 0.95)


func _projectile_size() -> float:
	return 1.4


func _projectile_blast_sound() -> StringName:
	return &"water_step"


func _anim_action() -> StringName:
	if state == State.ATTACK and _attack and _attack.id == &"shell_slam" and _attack_phase == AttackPhase.WINDUP:
		return &"howl"
	return super._anim_action()


func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	# 숨으면 목을 등딱지 속으로 넣는다.
	if _tuck > 0.0:
		_rig.move(&"neck", Vector3(0, -0.1, 0.7) * _tuck)
		_rig.move(&"head", Vector3(0, -0.1, 0.6) * _tuck)
