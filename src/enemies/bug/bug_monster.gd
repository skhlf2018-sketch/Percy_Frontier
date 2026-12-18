class_name BugMonster
extends Enemy
## 8지역 「에#$이21^티*&!」의 몬스터. 종마다 고장이 다르다(사장님 결정: 고장 난 게임처럼). 모두 단서가 있어 공정하다.
## - 회색 늑#대: 쫓아오다 SKIP_INTERVAL초마다 프레임을 건너뛰듯 SKIP_DIST m를 한 번에 건너뛴다. 건너뛰기 전 SKIP_TELL초 멈칫하고,
##   떠난 자리에 회색 잔상이 잠깐 남는다(번쩍이지 않는다). 벽·낭떠러지 너머로는 건너뛰지 않는다.
## - T자 사람_기본자세: 늘 두 팔을 편 T자 자세. 걷는 동작 없이 미끄러진다. T자 회전은 둘레를 다 치고 전조 동안 몸을 낮춘다.
## - 텍스처 없음: 거리를 두며(KEEP_NEAR~KEEP_FAR) 체크무늬 상자를 던진다. 위아래로 천천히 떠 있다(내려앉기 전에는 위로 떠오른다).
## - 복제된 고블린 (2): 체력이 SPLIT_RATIO 아래로 떨어지면 한 번 「복제된 고블린 (3)」을 옆에 만든다(남은 체력이 같고, 전리품 없음).
## - 렉 걸린 거ㅁ1: 걸음이 뚝뚝 끊긴다 — LAG_FREEZE초 멈췄다가 LAG_MOVE초 동안 빨리(LAG_BURST배) 움직인다. 멈춘 동안은 공격도 안 한다.
## - 매머드_저화질: 저화질(면이 평평한) 매머드. 쿵 찍기 전조 동안 앞발을 든다.
## - 와이어프레임: 밤에만 나온다. 플레이어가 REVEAL_RANGE m 안에 와야 그려진다(가장 먼 공격 사거리보다 넓다 — 안 보이는 채로
##   맞는 일은 없다).
## 공격은 상대를 앞쪽에 둘 때만 한다(둘레를 다 치는 공격 — hit_angle_deg 300 이상 — 은 어느 쪽이든).

const SKIP_INTERVAL := 2.6
const SKIP_DIST := 3.0
const SKIP_TELL := 0.35
const AFTERIMAGE_TIME := 0.6
const KEEP_NEAR := 6.0
const KEEP_FAR := 16.0
const SPLIT_RATIO := 0.5
const LAG_FREEZE := 0.35
const LAG_MOVE := 0.45
const LAG_BURST := 1.6
const REVEAL_RANGE := 14.0

## 복제본인지(갈라져 나온 것: 전리품이 없고 다시 갈라지지 않는다)
var is_copy: bool = false
var split_done: bool = false
## 건너뛴 횟수(시험용)
var skips: int = 0
## 렉 걸린 거미가 멈춰 있는지(시험용)
var lag_frozen: bool = false

var _skip_timer: float = SKIP_INTERVAL
var _skip_tell: float = 0.0
var _lag_t: float = 0.0
var _afterimage: MeshInstance3D
var _afterimage_t: float = 0.0
var _bob: float = 0.0


func _on_ready() -> void:
	if is_copy:
		split_done = true


## 머리 위 이름: 복제본은 「(3)」을 붙인다.
func display_label() -> String:
	if is_copy:
		return "%s  Lv %d" % [data.display_name.replace("(2)", "(3)"), data.level]
	return super.display_label()


# --- 쫓기 ---

func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		super._process_chase(delta)
		return
	match data.id:
		&"grey_wolf":
			if _update_skip(delta):
				return
		&"lag_spider":
			_lag_t += delta
			lag_frozen = fmod(_lag_t, LAG_FREEZE + LAG_MOVE) < LAG_FREEZE
			if lag_frozen:
				_stop(delta)
				return
			if _try_start_attack():
				return
			_move_toward(last_known_position, data.run_speed * LAG_BURST, delta)
			if _sees_target:
				_face_toward(target.global_position, delta)
			return
		&"missing_cube":
			_keep_distance(delta)
			return
	super._process_chase(delta)


## 회색 늑대의 건너뛰기: 멈칫(SKIP_TELL) 뒤 앞으로 SKIP_DIST m. 건너뛰는 중이면 true(이번 프레임은 쫓지 않는다).
func _update_skip(delta: float) -> bool:
	if _skip_tell > 0.0:
		_skip_tell -= delta
		_stop(delta)
		if _skip_tell <= 0.0:
			skip_forward()
		return true
	_skip_timer -= delta
	var dist := flat_distance_to(target.global_position)
	if _skip_timer <= 0.0 and dist > SKIP_DIST + 2.0 and _sees_target:
		_skip_timer = SKIP_INTERVAL
		_skip_tell = SKIP_TELL
		return true
	return false


## 상대 쪽으로 SKIP_DIST m 건너뛴다(벽에 막히면 그 앞까지만). 떠난 자리에 회색 잔상. 건너뛴 거리를 돌려준다.
func skip_forward() -> float:
	var dir := _flat_dir_to(target.global_position) if target else -global_basis.z
	var from := global_position
	var step := SKIP_DIST
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space:
		var q := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.6, from + Vector3.UP * 0.6 + dir * (SKIP_DIST + 0.6),
			CombatLayers.WORLD)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			step = maxf(0.0, from.distance_to(hit.position as Vector3) - 0.9)
	if step < 0.5:
		return 0.0
	_show_afterimage(from)
	global_position = from + dir * step
	reset_physics_interpolation()
	skips += 1
	return step


func _show_afterimage(at: Vector3) -> void:
	if not is_inside_tree():
		return
	if _afterimage == null:
		_afterimage = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.5, 0.7, 1.1)
		_afterimage.mesh = bm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.6, 0.6, 0.62, 0.35)
		_afterimage.material_override = m
		_afterimage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_afterimage.top_level = true
		add_child(_afterimage)
	_afterimage.global_transform = Transform3D(global_basis, at + Vector3.UP * 0.6)
	_afterimage.visible = true
	_afterimage_t = AFTERIMAGE_TIME


## 텍스처 없음: 너무 가까우면 물러나고 너무 멀거나 안 보이면 다가간다.
func _keep_distance(delta: float) -> void:
	if _try_start_attack():
		return
	var to_me := global_position - target.global_position
	to_me.y = 0.0
	var dist := to_me.length()
	if dist < KEEP_NEAR and dist > 0.01:
		_move_toward(global_position + to_me.normalized() * 4.0, data.run_speed * 0.8, delta)
		_face_toward(target.global_position, delta * 0.5)
	elif dist > KEEP_FAR or not _sees_target:
		_move_toward(last_known_position, data.run_speed, delta)
	else:
		_stop(delta)
		_face_toward(target.global_position, delta)


# --- 공격 ---

func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	if a.hit_angle_deg >= 300.0:
		return true
	var ang := facing_angle_to(target.global_position)
	match a.kind:
		EnemyAttackData.Kind.LUNGE, EnemyAttackData.Kind.CHARGE:
			return ang <= 25.0
		EnemyAttackData.Kind.PROJECTILE:
			return ang <= 35.0
		EnemyAttackData.Kind.STRIKE:
			return ang <= (60.0 if a.hit_angle_deg >= 110.0 else 45.0)
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	var at := global_position + Vector3.UP * eye_height
	match a.id:
		&"tpose_spin", &"polygon_stomp", &"cube_drop":
			Sfx.play_at(&"maw_roar", at, -2.0, 1.3)
		&"slide_ram", &"lowpoly_charge":
			Sfx.play_at(&"charger_roar", at, 0.0, 1.2)
		&"skip_lunge", &"copy_pounce", &"edge_dash":
			Sfx.play_at(&"charger_roar", at, -6.0, 1.7)


func _projectile_origin() -> Vector3:
	if data.id == &"missing_cube":
		return global_position + Vector3.UP * (BugModels.CUBE_Y + 0.2) - global_basis.z * 0.8
	return super._projectile_origin()


func _projectile_color() -> Color:
	return BugModels.MAGENTA if data.id == &"missing_cube" else Color(0.45, 0.9, 0.5)


func _projectile_size() -> float:
	return 0.6 if data.id == &"missing_cube" else 0.5


# --- 피해: 복제 ---

func _apply_damage(amount: float, info: DamageInfo, zone: int) -> void:
	super._apply_damage(amount, info, zone)
	if data.id == &"clone_goblin" and not split_done and not is_copy and state != State.DEAD and health_ratio() <= SPLIT_RATIO:
		split()


## 복제된 고블린이 갈라진다: 옆에 같은 체력의 복제본 하나(전리품 없음). 만든 복제본을 돌려준다.
func split() -> BugMonster:
	split_done = true
	if not is_inside_tree():
		return null
	var c := EnemyBody.create(data.id) as BugMonster
	if c == null:
		return null
	c.is_copy = true
	c.summoned = true
	get_parent().add_child(c)
	var side := global_basis.x * 1.4
	c.global_position = global_position + side
	c.home_position = home_position
	c.hp = hp
	c.reset_physics_interpolation()
	c._spawn_grace = maxf(c._spawn_grace, 0.8)
	# 무리(EncounterGroup)에 넣는다: 무리를 처음으로 되돌리거나 치우면 복제본도 함께 사라진다(휴식·멀어짐마다 쌓이지 않게).
	if encounter is EncounterGroup:
		(encounter as EncounterGroup).adopt(c)
	if target:
		c.alert(target)
	CombatFx.float_text(self, global_position + Vector3.UP * (eye_height + 0.6), "복제됨!", Color(0.8, 0.8, 0.85))
	return c


# --- 보이기·동작 ---

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _afterimage_t > 0.0:
		_afterimage_t -= delta
		if _afterimage_t <= 0.0 and _afterimage:
			_afterimage.visible = false
	if data.id == &"wire_ghost" and _visual:
		var p := _find_player()
		_visual.visible = state == State.DEAD or (p != null and flat_distance_to(p.global_position) <= REVEAL_RANGE)


## 와이어프레임이 지금 그려져 있는지(시험용)
func is_drawn() -> bool:
	return _visual == null or _visual.visible


func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	match data.id:
		&"tpose_dummy":
			# 늘 T자 자세: 두 팔을 옆으로 쫙 편다(걷는 팔 흔들기 없음). T자 회전 전조 동안 몸을 낮추고, 휘두르는 동안 몸째 돈다.
			_rig.rot(&"arm_upper_l", Vector3(0, 0, -1.5))
			_rig.rot(&"arm_upper_r", Vector3(0, 0, 1.5))
			_rig.rot(&"arm_lower_l", Vector3.ZERO)
			_rig.rot(&"arm_lower_r", Vector3.ZERO)
			if state == State.ATTACK and _attack != null and _attack.id == &"tpose_spin":
				if _attack_phase == AttackPhase.WINDUP:
					_rig.move(&"root", Vector3(0, -0.18, 0))
				elif _attack_phase == AttackPhase.ACTIVE:
					_rig.rot(&"root", Vector3(0, fmod(_clock * 14.0, TAU), 0))
		&"missing_cube":
			_bob += delta
			var lift := 0.15 * sin(_bob * 1.6)
			if state == State.ATTACK and _attack != null and _attack.id == &"cube_drop":
				lift = 0.6 if _attack_phase == AttackPhase.WINDUP else -0.7
			_rig.move(&"root", Vector3(0, lift, 0))
			_rig.rot(&"root", Vector3(0, fmod(_bob * 0.4, TAU), 0))
		&"lod_mammoth":
			if state == State.ATTACK and _attack != null and _attack.id == &"polygon_stomp" and _attack_phase == AttackPhase.WINDUP:
				_rig.rot(&"root", Vector3(0.35, 0, 0))
