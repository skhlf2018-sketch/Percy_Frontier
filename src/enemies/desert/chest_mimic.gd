class_name ChestMimic
extends Enemy
## 보물상자 미믹(대피라미드의 보물상자 방). 상자인 척하다가 가까이 오면(조우) 뚜껑을 열고 이빨과 혀를 내밀며
## 깡충깡충 쫓아온다. 깨어나는 순간 revealed 신호를 보내고, 방(TreasureRoom)이 그 문을 철창으로 잠근다.
## - 상자인 척하는 동안: 움직이지 않고, 뚜껑이 닫혀 있고, 혀(약점)가 숨어 있으며, 도감에 관찰로 오르지 않는다.
## - 깨어남: 3.4m 안으로 오거나(앉으면 80%), 맞거나, 상자를 열려고 하면(근접 공격 포함) 깨어난다.
##   깨어나는 짧은 동안은 공격하지 않는다. 혀를 내밀고 있는 동안 혀가 약점이다(배율 2.5).
## - 덥석 물기(막을 수 있다), 혀 휘감기(막을 수 없다, 끌려간다), 금화 뱉기(셋, 부채꼴).
## - 싸움이 끝나 제자리로 돌아오면 다시 상자인 척한다.
## 상자의 나무판·쇠띠·자물쇠는 여기서 만들어 뼈(body, lid)에 붙인다(구조물 재질, 정점 색).

signal revealed(player: Player)

const WAKE_TIME := 0.8
const RESETTLE_TIME := 3.0
const SIZE := SediaModels.CHEST_SIZE
const HINGE := SediaModels.CHEST_HINGE
const WOOD := Color(0.42, 0.26, 0.14)
const IRON := Color(0.3, 0.28, 0.26)

## 상자인 척하고 있다.
var disguised: bool = true
## 뚜껑 열림(0 닫힘 .. 1 활짝)
var open: float = 0.0

var _tongue: Hurtbox = null
var _settle: float = 0.0
var _hop: float = 0.0
var _tongue_out: float = 0.0


func _on_ready() -> void:
	for hb in find_children("TongueHurtbox", "Hurtbox", true, false):
		_tongue = hb
	_set_tongue(false)


func _on_body_built(rig_node: CreatureRig) -> void:
	var base := MeshKit.Builder.new()
	base.tangents = true
	base.grain = true
	base.default_bevel = 0.015
	var iron := MeshKit.Builder.new()
	iron.tangents = true
	iron.grain = false
	iron.default_bevel = 0.006
	var hx := SIZE.x * 0.5
	var hz := SIZE.z * 0.5
	var h := SIZE.y
	var t := 0.06
	# 바닥과 네 벽(위는 트였다: 뚜껑이 열리면 입속이 보인다)
	base.box(Vector3(0, t * 0.5, 0), Vector3(SIZE.x, t, SIZE.z), WOOD)
	for s: float in [-1.0, 1.0]:
		base.box(Vector3(0, h * 0.5, s * (hz - t * 0.5)), Vector3(SIZE.x, h, t), WOOD.lightened(0.04))
		base.box(Vector3(s * (hx - t * 0.5), h * 0.5, 0), Vector3(t, h, SIZE.z - t * 2.0), WOOD.darkened(0.04))
	# 쇠띠: 세로 둘 + 위 테두리
	for s: float in [-0.36, 0.36]:
		iron.box(Vector3(s, h * 0.5, -hz - 0.006), Vector3(0.07, h + 0.01, 0.014), IRON)
		iron.box(Vector3(s, h * 0.5, hz + 0.006), Vector3(0.07, h + 0.01, 0.014), IRON)
	for s: float in [-1.0, 1.0]:
		iron.box(Vector3(s * (hx + 0.006), h * 0.5, 0), Vector3(0.014, h + 0.01, 0.08), IRON)
	_attach_part(rig_node, &"body", base.commit(), &"wood")
	_attach_part(rig_node, &"body", iron.commit(), &"iron")
	# 자물쇠(금빛)
	var lock := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.16, 0.04)
	lock.mesh = bm
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.92, 0.72, 0.3)
	gold.metallic = 0.85
	gold.roughness = 0.3
	lock.material_override = gold
	rig_node.attach(&"body", lock, Transform3D(Basis(), Vector3(0, h - 0.14, -hz - 0.02) - _bone_rest(rig_node, &"body")))
	# 뚜껑: 경첩(뒤쪽 위)을 축으로 열린다. 둥근 지붕처럼 가운데가 높다.
	var lid := MeshKit.Builder.new()
	lid.tangents = true
	lid.grain = true
	lid.default_bevel = 0.015
	var lid_iron := MeshKit.Builder.new()
	lid_iron.tangents = true
	lid_iron.grain = false
	lid_iron.default_bevel = 0.006
	var y0 := HINGE.y
	lid.box(Vector3(0, y0 + 0.05, 0), Vector3(SIZE.x + 0.02, 0.1, SIZE.z + 0.02), WOOD.lightened(0.06))
	lid.box(Vector3(0, y0 + 0.14, 0), Vector3(SIZE.x * 0.98, 0.1, SIZE.z * 0.7), WOOD.lightened(0.02))
	lid.box(Vector3(0, y0 + 0.21, 0), Vector3(SIZE.x * 0.96, 0.06, SIZE.z * 0.38), WOOD)
	for s: float in [-0.36, 0.36]:
		lid_iron.box(Vector3(s, y0 + 0.12, 0), Vector3(0.075, 0.2, SIZE.z + 0.04), IRON)
	lid_iron.box(Vector3(0, y0 + 0.04, -hz - 0.012), Vector3(0.12, 0.1, 0.02), IRON.lightened(0.2))
	_attach_part(rig_node, &"lid", lid.commit(), &"wood")
	_attach_part(rig_node, &"lid", lid_iron.commit(), &"iron")


## 모델 공간 좌표로 만든 메시를 뼈에 붙인다(뼈의 쉬는 자리를 빼서 모델 공간과 맞춘다).
func _attach_part(rig_node: CreatureRig, bone: StringName, mesh: Mesh, kind: StringName) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = StructureKit.material(kind)
	rig_node.attach(bone, mi, Transform3D(Basis(), -_bone_rest(rig_node, bone)))


static func _bone_rest(rig_node: CreatureRig, bone: StringName) -> Vector3:
	var idx := rig_node.template.names.find(bone)
	return rig_node.template.positions[idx] if idx >= 0 else Vector3.ZERO


func _set_tongue(on: bool) -> void:
	if _tongue:
		_tongue.set_enabled(on)


func is_disguised() -> bool:
	return disguised


## 머리 위 표시(상자인 척하는 동안은 이름을 숨긴다)
func display_label() -> String:
	return "보물상자" if disguised else super.display_label()


func shows_overhead_health() -> bool:
	return not disguised


## 깨어난다(조우): 뚜껑이 열리고 혀를 내민다. 방이 이 신호를 듣고 문을 잠근다.
func wake(p: Player) -> void:
	if not disguised or state == State.DEAD:
		return
	disguised = false
	_settle = 0.0
	_spawn_grace = maxf(_spawn_grace, WAKE_TIME)
	_set_tongue(true)
	Sfx.play_at(&"maw_roar", global_position + Vector3.UP * 0.6, 0.0, 1.9)
	Sfx.play_at(&"wall_crash", global_position + Vector3.UP * 0.5, -4.0, 1.6)
	CombatFx.ring(self, global_position + Vector3.UP * 0.1, 1.8, Color(1.0, 0.8, 0.35), 0.4)
	GameEvents.notify("보물상자가 아니다 — 미믹이다!", GameEvents.NoticeKind.WARNING)
	if p:
		alert(p)
		revealed.emit(p)


## 다시 상자인 척한다(제자리에서 쉬고 있을 때).
func settle() -> void:
	disguised = true
	_set_tongue(false)
	rotation.y = home_yaw


func _perceive() -> void:
	if disguised:
		var p := _find_player()
		if p and p.alive:
			var r := data.proximity_sense * (0.8 if p.crouching else 1.0)
			if p.global_position.distance_to(global_position) <= r:
				wake(p)
		return
	super._perceive()


func _check_observed(p: Player) -> void:
	if disguised:
		return
	super._check_observed(p)


func hear_noise(position: Vector3, radius: float, source: Node, kind: int) -> void:
	if disguised:
		return
	super.hear_noise(position, radius, source, kind)


func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	if disguised and info.is_from_player() and info.attacker is Player:
		wake(info.attacker as Player)
	return super.receive_hit(info, hurtbox)


func _process_idle(delta: float) -> void:
	_stop(delta)
	if not disguised:
		_settle += delta
		if _settle >= RESETTLE_TIME and _flat_home_distance() < 1.5:
			settle()


func _flat_home_distance() -> float:
	return Vector2(global_position.x - home_position.x, global_position.z - home_position.z).length()


func _process_investigate(delta: float) -> void:
	_stop(delta)
	_set_state(State.RETURN)


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null or disguised:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"tongue_lash":
			return ang <= 15.0
		&"chomp":
			return ang <= 40.0
		&"coin_spit":
			return ang <= 35.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"chomp":
			Sfx.play_at(&"predator_growl", global_position + Vector3.UP * 0.6, 0.0, 1.6)
		&"tongue_lash":
			Sfx.play_at(&"spit_charge", global_position + Vector3.UP * 0.6, 0.0, 0.8)


func _on_attack_active(a: EnemyAttackData) -> void:
	if a.id == &"tongue_lash":
		var from := global_position + Vector3.UP * 0.55 - global_basis.z * 0.4
		var to := from + _attack_dir * a.reach
		if target and target.alive and target.global_position.distance_to(global_position) <= a.reach + 0.5:
			to = target.get_chest_position()
		CombatFx.tracer(self, from, to, Color(0.9, 0.32, 0.4), 0.06, 0.3)


func _fire_projectile(a: EnemyAttackData) -> void:
	_fire_projectile_fan(a, 3, 12.0)


func _projectile_origin() -> Vector3:
	return global_position + Vector3.UP * 0.7 - global_basis.z * 0.3


func _projectile_color() -> Color:
	return Color(1.0, 0.8, 0.3)


func _projectile_size() -> float:
	return 0.7


func _projectile_blast_sound() -> StringName:
	return &"pickup"


## 몸짓: 상자인 척할 때는 꼼짝하지 않는다. 깨어나면 뚜껑을 들썩이며 혀를 늘어뜨리고, 움직일 때는 깡충 뛴다.
func _animate(delta: float) -> void:
	if _rig == null:
		return
	var hv := Vector2(velocity.x, velocity.z).length()
	var want := 0.0
	var tongue := 0.0
	if not disguised:
		want = 0.45 + 0.15 * sin(_clock * 7.0)
		tongue = 0.6
		if state == State.ATTACK and _attack:
			if _attack_phase == AttackPhase.WINDUP:
				want = 1.0
				tongue = 0.2
			elif _attack.id == &"tongue_lash":
				want = 0.9
				tongue = 1.6
			else:
				want = 0.15
				tongue = 0.3
		elif state == State.STAGGER or state == State.STUNNED:
			want = 0.7 + 0.2 * sin(_clock * 20.0)
	open = move_toward(open, want, delta * 6.0)
	_tongue_out = move_toward(_tongue_out, tongue, delta * 5.0)
	_rig.rot(&"lid", Vector3(open * 1.15, 0, 0))
	# 혀: 밖으로 늘어뜨려 흔든다(접혀 있으면 입속에 숨는다).
	var wag := sin(_clock * 5.0) * 0.25 * _tongue_out
	_rig.rot(&"tongue1", Vector3(-0.5 + _tongue_out * 0.35, wag * 0.5, 0))
	_rig.rot(&"tongue2", Vector3(0.6 * _tongue_out - 0.3, wag, 0))
	_rig.rot(&"tongue3", Vector3(0.4 * _tongue_out, wag * 1.4, 0))
	_rig.scale_bone(&"tongue1", Vector3.ONE * clampf(0.3 + _tongue_out * 0.6, 0.3, 1.3))
	# 깡충 뛰기
	if hv > 0.3 and not disguised:
		_hop = fmod(_hop + delta * hv / 1.2, 1.0)
	else:
		_hop = move_toward(_hop, 0.0, delta)
	var air := absf(sin(_hop * PI))
	_rig.move(&"body", Vector3(0, air * 0.3, 0))
	_rig.rot(&"body", Vector3(-air * 0.15, 0, sin(_clock * 3.0) * 0.03 * (0.0 if disguised else 1.0)))
