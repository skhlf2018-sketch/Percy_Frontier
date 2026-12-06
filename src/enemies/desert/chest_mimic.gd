class_name ChestMimic
extends Enemy
## 보물상자 미믹(대피라미드의 보물상자 방). 상자인 척하다가 가까이 오면(조우) 뚜껑을 열고 이빨과 혀를 내밀며
## 깡충깡충 쫓아온다. 깨어나는 순간 revealed 신호를 보내고, 방(TreasureRoom)이 그 문을 철창으로 잠근다.
## - 상자인 척하는 동안: 움직이지 않고, 뚜껑이 닫혀 있고, 혀(약점)가 숨어 있으며, 도감에 관찰로 오르지 않는다.
## - 깨어남: 3.4m 안으로 오거나(앉으면 80%), 맞거나, 상자를 열려고 하면(근접 공격 포함) 깨어난다.
##   깨어나는 짧은 동안은 공격하지 않는다. 혀를 내밀고 있는 동안 혀가 약점이다(배율 2.5).
## - 덥석 물기(막을 수 있다), 혀 휘감기(막을 수 없다, 끌려간다), 금화 뱉기(셋, 부채꼴).
## - 쫓을 때 물기·혀 휘감기를 쓸 거리(STANDOFF)를 지키고, 바짝 붙으면 한 걸음 물러난다. 붙은 채로도 덥석 문다.
##   (예전에는 바로 곁까지 붙은 뒤 모든 공격의 최소 거리보다 가까워 예고만 하고 공격을 하지 못했다.)
## - 싸움이 끝나 제자리로 돌아오면 다시 상자인 척한다.
## - HUD: 이름표는 늘 숨기고(깨어난 뒤에는 체력바만), 상자인 척하는 동안은 아무것도 드러내지 않는다(hidden_from_hud).
## 상자의 나무판·쇠띠·자물쇠는 여기서 만들어 뼈(body, lid)에 붙인다(구조물 재질, 정점 색).

signal revealed(player: Player)

const WAKE_TIME := 0.8
const RESETTLE_TIME := 3.0
## 쫓을 때 지키는 거리(덥석 물기·혀 휘감기가 닿는다)와 물러나는 거리
const STANDOFF := 2.6
const TOO_CLOSE := 2.0
## 덥석 물기로 뛰어들 때 상대 앞 이 거리에서 멈춘다(지나쳐 뒤로 넘어가지 않게).
const CHOMP_STOP := 0.9
const SIZE := SediaModels.CHEST_SIZE
const HINGE := SediaModels.CHEST_HINGE
const WOOD := Color(0.56, 0.37, 0.21)
const WOOD_DARK := Color(0.4, 0.26, 0.15)
const IRON := Color(0.34, 0.32, 0.3)
const BRASS := Color(0.9, 0.7, 0.34)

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


## 진짜 보물상자처럼: 판자를 가로로 댄 벽(판자마다 결과 빛이 조금 다르고 이음매가 파였다), 네 귀의 모서리 기둥과 받침,
## 모서리를 감싼 ㄱ자 쇠, 위·아래 쇠테와 세로 쇠띠(징 박힘), 양옆 손잡이, 앞의 놋쇠 자물쇠판(열쇠 구멍)과
## 뚜껑에서 내려온 걸쇠. 뚜껑은 판자를 둥글게 이어 붙인 둥근 지붕이고 쇠띠가 그 위를 넘어간다.
func _on_body_built(rig_node: CreatureRig) -> void:
	var wood := _builder(0.01, true)
	var iron := _builder(0.005, false)
	var brass := _builder(0.004, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4401
	var hx := SIZE.x * 0.5
	var hz := SIZE.z * 0.5
	var h := SIZE.y
	var t := SediaModels.CHEST_WALL
	# 바닥판과 네 귀의 받침
	wood.box(Vector3(0, 0.075, 0), Vector3(SIZE.x - 0.06, 0.05, SIZE.z - 0.06), WOOD_DARK)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			wood.box(Vector3(sx * (hx - 0.05), 0.025, sz * (hz - 0.05)), Vector3(0.11, 0.05, 0.11), WOOD_DARK.darkened(0.1))
	# 벽: 가로 판자 셋(안쪽에는 얇은 덧판을 대 틈으로 속이 비치지 않게 한다)
	var planks := 3
	var y0 := 0.05
	var ph := (h - y0) / planks
	for k in planks:
		var cy := y0 + ph * (k + 0.5)
		for s: float in [-1.0, 1.0]:
			wood.box(Vector3(0, cy, s * (hz - t * 0.5)), Vector3(SIZE.x - 0.1, ph - 0.006, t), _plank(rng))
			wood.box(Vector3(s * (hx - t * 0.5), cy, 0), Vector3(t, ph - 0.006, SIZE.z - 0.1), _plank(rng))
	for s: float in [-1.0, 1.0]:
		wood.box(Vector3(0, h * 0.5, s * (hz - t - 0.004)), Vector3(SIZE.x - t * 2.0, h - 0.06, 0.008), WOOD_DARK, Basis.IDENTITY,
			Color(0, 0, 0, 0), 0.0)
		wood.box(Vector3(s * (hx - t - 0.004), h * 0.5, 0), Vector3(0.008, h - 0.06, SIZE.z - t * 2.0), WOOD_DARK, Basis.IDENTITY,
			Color(0, 0, 0, 0), 0.0)
	# 모서리 기둥
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			wood.box(Vector3(sx * (hx - 0.035), h * 0.5 + 0.02, sz * (hz - 0.035)), Vector3(0.075, h - 0.04, 0.075), WOOD_DARK)
	# 쇠: 모서리를 감싼 ㄱ자 쇠, 위·아래 쇠테, 앞뒤 세로 쇠띠, 징
	var o := 0.008
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			iron.box(Vector3(sx * (hx - 0.05), h * 0.5, sz * (hz + o)), Vector3(0.12, h + 0.01, 0.012), IRON)
			iron.box(Vector3(sx * (hx + o), h * 0.5, sz * (hz - 0.05)), Vector3(0.012, h + 0.01, 0.12), IRON)
			for y: float in [0.1, h * 0.5, h - 0.08]:
				_rivet(iron, Vector3(sx * (hx - 0.05), y, sz * (hz + o + 0.008)), Vector3(0, 0, sz))
				_rivet(iron, Vector3(sx * (hx + o + 0.008), y, sz * (hz - 0.05)), Vector3(sx, 0, 0))
	for y: float in [0.11, h - 0.035]:
		var bh := 0.05 if y > 0.2 else 0.045
		for s: float in [-1.0, 1.0]:
			iron.box(Vector3(0, y, s * (hz + o * 0.5)), Vector3(SIZE.x - 0.24, bh, 0.01), IRON.lightened(0.05))
			iron.box(Vector3(s * (hx + o * 0.5), y, 0), Vector3(0.01, bh, SIZE.z - 0.24), IRON.lightened(0.05))
	for x: float in [-0.3, 0.3]:
		for s: float in [-1.0, 1.0]:
			iron.box(Vector3(x, h * 0.5, s * (hz + o)), Vector3(0.065, h - 0.02, 0.012), IRON)
			for y: float in [0.2, 0.34, 0.48]:
				_rivet(iron, Vector3(x, y, s * (hz + o + 0.008)), Vector3(0, 0, s))
	# 양옆 손잡이(쇠 고리: 받침판 둘과 가로 손잡이)
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.09, 0.09]:
			iron.box(Vector3(s * (hx + 0.016), 0.44, z), Vector3(0.012, 0.07, 0.04), IRON.darkened(0.1))
			iron.box(Vector3(s * (hx + 0.04), 0.4, z), Vector3(0.05, 0.016, 0.016), IRON)
		iron.box(Vector3(s * (hx + 0.065), 0.4, 0), Vector3(0.018, 0.02, 0.22), IRON.lightened(0.08))
	# 앞의 놋쇠 자물쇠판(열쇠 구멍)
	var lock_c := Vector3(0, h - 0.17, -hz - 0.016)
	brass.box(lock_c, Vector3(0.17, 0.2, 0.016), BRASS)
	brass.box(lock_c + Vector3(0, 0, -0.01), Vector3(0.12, 0.15, 0.012), BRASS.lightened(0.08))
	brass.disc(lock_c + Vector3(0, 0.02, -0.0175), 0.017, 10, Color(0.04, 0.03, 0.02), Vector3.FORWARD)
	brass.box(lock_c + Vector3(0, -0.012, -0.017), Vector3(0.012, 0.04, 0.004), Color(0.04, 0.03, 0.02), Basis.IDENTITY,
		Color(0, 0, 0, 0), 0.0)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			_rivet(brass, lock_c + Vector3(sx * 0.068, sy * 0.082, -0.01), Vector3(0, 0, -1), BRASS.darkened(0.2))
	_attach_part(rig_node, &"body", wood.commit(), DesertProps.material(&"wood"))
	_attach_part(rig_node, &"body", iron.commit(), StructureKit.material(&"iron"))
	_attach_part(rig_node, &"body", brass.commit(), _brass_material())
	# 뚜껑: 경첩(뒤쪽 위)을 축으로 열린다. 아랫단 테두리 위에 판자 일곱 장을 둥글게 이어 붙였다.
	var lid := _builder(0.008, true)
	var lid_iron := _builder(0.005, false)
	var lid_brass := _builder(0.004, false)
	var ly := HINGE.y
	var skirt := 0.065
	for s: float in [-1.0, 1.0]:
		lid.box(Vector3(0, ly + skirt * 0.5, s * (hz + 0.008 - t * 0.5)), Vector3(SIZE.x + 0.016, skirt, t), _plank(rng))
		lid.box(Vector3(s * (hx + 0.008 - t * 0.5), ly + skirt * 0.5, 0), Vector3(t, skirt, SIZE.z + 0.016 - t * 2.0), _plank(rng))
	# 둥근 지붕: 활꼴(현 = 상자 깊이, 높이 = sag)
	var base_y := ly + skirt
	var half := hz + 0.008
	var sag := 0.15
	var r := (half * half + sag * sag) / (2.0 * sag)
	var cy := base_y + sag - r
	var th := asin(half / r)
	var n := 7
	var lw := SIZE.x + 0.016 - 0.07
	for k in n:
		var a := lerpf(-th, th, (float(k) + 0.5) / n)
		var span := 2.0 * th / n
		var radial := Vector3(0, cos(a), sin(a))
		var c := Vector3(0, cy, 0) + radial * (r - 0.022)
		lid.box(c, Vector3(lw, 0.044, 2.0 * r * sin(span * 0.5) - 0.004), _plank(rng), Basis(Vector3.RIGHT, a))
	# 양 끝 마구리(활꼴 판): 바깥면과 안쪽면
	for s: float in [-1.0, 1.0]:
		var x := s * (hx + 0.008 - 0.035)
		var arc: Array[Vector3] = []
		for i in 13:
			var a := lerpf(-th, th, float(i) / 12.0)
			arc.append(Vector3(x, cy + cos(a) * r, sin(a) * r))
		for face: float in [-1.0, 1.0]:
			var off := Vector3(face * 0.034, 0, 0)
			var col := WOOD_DARK if face * s > 0.0 else WOOD_DARK.darkened(0.3)
			var center := Vector3(x, base_y, 0) + off
			for i in 12:
				lid.tri(center, arc[i] + off, arc[i + 1] + off, col, Vector3(face, 0, 0))
	# 뚜껑 쇠: 지붕을 넘어가는 쇠띠 둘(징), 아랫단 쇠테, 귀퉁이 쇠, 앞의 걸쇠
	for x: float in [-0.3, 0.3]:
		for k in 12:
			var a := lerpf(-th, th, (float(k) + 0.5) / 12.0)
			var span := 2.0 * th / 12.0
			var c := Vector3(x, cy, 0) + Vector3(0, cos(a), sin(a)) * (r + 0.004)
			lid_iron.box(c, Vector3(0.065, 0.012, 2.0 * r * sin(span * 0.5) + 0.004), IRON, Basis(Vector3.RIGHT, a))
			if k % 3 == 1:
				_rivet(lid_iron, Vector3(x, cy, 0) + Vector3(0, cos(a), sin(a)) * (r + 0.012), Vector3(0, cos(a), sin(a)))
	for s: float in [-1.0, 1.0]:
		lid_iron.box(Vector3(0, ly + skirt * 0.5, s * (hz + 0.016)), Vector3(SIZE.x - 0.2, 0.04, 0.01), IRON.lightened(0.05))
		lid_iron.box(Vector3(s * (hx + 0.016), ly + skirt * 0.5, 0), Vector3(0.01, 0.04, SIZE.z - 0.2), IRON.lightened(0.05))
		for sz: float in [-1.0, 1.0]:
			lid_iron.box(Vector3(s * (hx - 0.04), ly + skirt * 0.5, sz * (hz + 0.017)), Vector3(0.11, skirt + 0.008, 0.012), IRON)
			lid_iron.box(Vector3(s * (hx + 0.017), ly + skirt * 0.5, sz * (hz - 0.04)), Vector3(0.012, skirt + 0.008, 0.11), IRON)
	lid_brass.box(Vector3(0, ly - 0.04, -hz - 0.042), Vector3(0.07, 0.16, 0.012), BRASS.darkened(0.08))
	lid_brass.box(Vector3(0, ly - 0.1, -hz - 0.05), Vector3(0.05, 0.03, 0.02), BRASS.darkened(0.2))
	_attach_part(rig_node, &"lid", lid.commit(), DesertProps.material(&"wood"))
	_attach_part(rig_node, &"lid", lid_iron.commit(), StructureKit.material(&"iron"))
	_attach_part(rig_node, &"lid", lid_brass.commit(), _brass_material())


static func _builder(bevel: float, grain: bool) -> MeshKit.Builder:
	var b := MeshKit.Builder.new()
	b.tangents = true
	b.grain = grain
	b.default_bevel = bevel
	return b


## 판자 하나의 빛(결이 조금씩 다르다)
static func _plank(rng: RandomNumberGenerator) -> Color:
	var k := rng.randf_range(0.86, 1.1)
	return Color(WOOD.r * k, WOOD.g * k * rng.randf_range(0.97, 1.03), WOOD.b * k)


## 둥근 징 머리(작은 깎은 상자)
static func _rivet(b: MeshKit.Builder, at: Vector3, out: Vector3, col: Color = Color(0.22, 0.2, 0.19)) -> void:
	var basis := Basis.looking_at(-out, Vector3.UP if absf(out.y) < 0.9 else Vector3.BACK)
	b.box(at, Vector3(0.022, 0.022, 0.012), col, basis, Color(0, 0, 0, 0), 0.006)


static var _brass: StandardMaterial3D


static func _brass_material() -> StandardMaterial3D:
	if _brass == null:
		_brass = StandardMaterial3D.new()
		_brass.vertex_color_use_as_albedo = true
		_brass.vertex_color_is_srgb = true
		_brass.metallic = 0.8
		_brass.roughness = 0.32
		_brass.normal_enabled = true
		_brass.normal_texture = CreatureMaterials.normal_texture(&"rust")
		_brass.normal_scale = 0.35
		_brass.uv1_triplanar = true
		_brass.uv1_scale = Vector3(4, 4, 4)
	return _brass


## 모델 공간 좌표로 만든 메시를 뼈에 붙인다(뼈의 쉬는 자리를 빼서 모델 공간과 맞춘다).
func _attach_part(rig_node: CreatureRig, bone: StringName, mesh: Mesh, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	rig_node.attach(bone, mi, Transform3D(Basis(), -_bone_rest(rig_node, bone)))


static func _bone_rest(rig_node: CreatureRig, bone: StringName) -> Vector3:
	var idx := rig_node.template.names.find(bone)
	return rig_node.template.positions[idx] if idx >= 0 else Vector3.ZERO


func _set_tongue(on: bool) -> void:
	if _tongue:
		_tongue.set_enabled(on)


func is_disguised() -> bool:
	return disguised


## 머리 위 표시(사장님 결정: 이름표를 아예 보여 주지 않는다 — 진짜 상자처럼). 상자인 척하는 동안은 이름도 없다.
func display_label() -> String:
	return "" if disguised else super.display_label()


## 깨어난 뒤에도 이름표(이름·레벨)와 체력바를 보여 주지 않는다(사장님 결정: 아예 보여 주지 않는다).
func shows_name_tag() -> bool:
	return false


func shows_overhead_health() -> bool:
	return false


## 상자인 척하는 동안은 HUD 어디에도(체력바·전조·조준 이름·나침반·지도) 적으로 드러나지 않는다.
func hidden_from_hud() -> bool:
	return disguised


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


## 쫓기: 공격이 닿는 거리(STANDOFF)까지만 다가가고, 바짝 붙으면 상대를 바라본 채 한 걸음 물러난다.
func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_lose_target()
		return
	if _try_start_attack():
		return
	var d := flat_distance_to(target.global_position)
	if d > STANDOFF:
		_move_toward(last_known_position, data.run_speed, delta)
		return
	if d < TOO_CLOSE:
		var away := global_position - target.global_position
		away.y = 0.0
		away = away.normalized() if away.length_squared() > 0.0001 else global_basis.z
		var hv := Vector3(velocity.x, 0.0, velocity.z).move_toward(away * data.walk_speed, 18.0 * delta)
		velocity.x = hv.x
		velocity.z = hv.z
	else:
		_stop(delta)
	_face_toward(target.global_position, delta)


## 덥석 물기는 상대 바로 앞에서 멈춘다(물었거나 코앞까지 왔으면 뛰어들기를 멈춘다).
func _process_attack(delta: float) -> void:
	super._process_attack(delta)
	if _attack and _attack.id == &"chomp" and _attack_phase == AttackPhase.ACTIVE and target:
		if _attack_hit_done or flat_distance_to(target.global_position) < CHOMP_STOP:
			velocity.x *= 0.15
			velocity.z *= 0.15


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
		# 입을 크게 벌린 채 숨 쉬듯 들썩인다(입천장의 눈과 윗니가 앞에서 보이게).
		want = 0.62 + 0.12 * sin(_clock * 7.0)
		tongue = 1.0
		if state == State.ATTACK and _attack:
			if _attack_phase == AttackPhase.WINDUP:
				want = 1.0
				tongue = 0.8
			elif _attack.id == &"tongue_lash":
				want = 0.9
				tongue = 1.6
			else:
				want = 0.12
				tongue = 0.7
		elif state == State.STAGGER or state == State.STUNNED:
			want = 0.75 + 0.2 * sin(_clock * 20.0)
	open = move_toward(open, want, delta * 6.0)
	_tongue_out = move_toward(_tongue_out, tongue, delta * 5.0)
	_rig.rot(&"lid", Vector3(open * 1.15, 0, 0))
	# 혀: 모델은 앞 가장자리를 넘어 늘어진 모습이다. 숨길 때는 혀뿌리 쪽으로 줄여 입속에 넣고,
	# 휘감기 때는 늘어진 끝을 앞으로 곧게 뻗는다. 늘어져 있는 동안은 끝이 느릿하게 꿈틀거린다.
	var shown := clampf(_tongue_out / 0.5, 0.0, 1.0)
	var lash := clampf((_tongue_out - 1.0) / 0.6, 0.0, 1.0)
	var wag := sin(_clock * 5.0) * 0.22 * shown
	var curl := sin(_clock * 3.1) * shown * (1.0 - lash)
	_rig.rot(&"tongue1", Vector3(0.22 * lash + 0.03 * curl, wag * 0.4, 0))
	_rig.rot(&"tongue2", Vector3(0.45 * lash + 0.08 * curl, wag, 0))
	_rig.rot(&"tongue3", Vector3(1.05 * lash + 0.18 * curl, wag * 1.5, 0))
	_rig.scale_bone(&"tongue1", Vector3.ONE * (lerpf(0.25, 1.0, shown) + 0.3 * lash))
	# 깡충 뛰기
	if hv > 0.3 and not disguised:
		_hop = fmod(_hop + delta * hv / 1.2, 1.0)
	else:
		_hop = move_toward(_hop, 0.0, delta)
	var air := absf(sin(_hop * PI))
	_rig.move(&"body", Vector3(0, air * 0.3, 0))
	_rig.rot(&"body", Vector3(-air * 0.15, 0, sin(_clock * 3.0) * 0.03 * (0.0 if disguised else 1.0)))
