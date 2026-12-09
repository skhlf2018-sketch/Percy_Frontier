class_name PrisonGuard
extends Enemy
## 7지역 감옥의 교도관(순찰 교도관·감시견·전기봉 교도관·방패 교도관·감시탑 사수·열쇠 든 간수장).
## - 손전등 불빛(원뿔)으로 본다(PrisonSight): 불빛 안, 밝은 곳, 아주 가까운 곳만. 숨을 곳에 있으면 보지 못한다.
##   감시견은 손전등 대신 냄새로 가까이 숨은 사람을 찾는다. 감시탑 사수는 탐조등(Searchlight)에 걸렸거나 경보 중일 때만 본다.
## - 정해진 길(patrol)을 천천히 돌며 칸마다 잠깐 멈춰 손전등으로 둘레를 훑는다.
## - 수상한 것을 보면 머리 위에 노란 「?」, 들키면 붉은 「!」가 뜨고 호루라기(감시견은 짖기)로 경보를 울린다(PrisonAlarm).
## - 어그로 규칙은 그대로다(끝까지 쫓고 30걸음 넘게 떨어지면 풀린다). 다만 숨을 곳에 숨은 뒤 한참(HIDE_GIVE_UP초) 찾지 못하면
##   두리번거리다 돌아간다(본부장 기본값 — 숨는 길이 막히지 않게).
## - 공격은 상대를 앞에 둘 때만 한다(방패 교도관은 등 뒤로 돌아가면 돌아설 때까지 틈이 있다).

const HIDE_GIVE_UP := 6.0
const PATROL_WAIT := 1.6
const STEP_GAP := 0.55
## 손전등 빛줄기를 눈에 보이게 그리는 길이(m)와 반각(시야 원뿔보다 조금 좁게: 어둠 속의 빛줄기로 보이게)
const BEAM_VISIBLE := 8.0
const BEAM_HALF_ANGLE := 15.0

## 순찰 길(월드 좌표). 비어 있으면 제자리를 지킨다.
var patrol: Array[Vector3] = []
## 경보 때 들어온 지원 교도관인지
var is_reinforcement: bool = false
## 감시탑 사수의 탐조등
var searchlight: Node3D = null

var _patrol_i: int = 0
var _patrol_dir: int = 1
var _patrol_wait: float = 0.0
var _step: float = 0.0
var _lamp: SpotLight3D
var _beam: MeshInstance3D
var _mark: Label3D
var _was_suspicious: bool = false
var _world: Node = null


func _on_ready() -> void:
	if has_flashlight():
		_build_flashlight()
	_mark = Label3D.new()
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.font_size = 96
	_mark.pixel_size = 0.006
	_mark.outline_size = 18
	_mark.no_depth_test = true
	_mark.position = Vector3(0, eye_height + 0.75, 0)
	_mark.visible = false
	add_child(_mark)


func has_flashlight() -> bool:
	return PrisonSpecies.FLASHLIGHT.has(data.id)


func is_sniffer() -> bool:
	return data.id == &"guard_dog"


func is_tower() -> bool:
	return data.id == &"tower_gunner"


func sees_player() -> bool:
	return _sees_target


## 손전등: 몸 앞(가슴 높이)에서 앞으로 비추는 원뿔 빛. 시야 원뿔(PrisonSight)과 같은 방향·각도다.
func _build_flashlight() -> void:
	_lamp = SpotLight3D.new()
	_lamp.name = "Flashlight"
	_lamp.light_color = Color(1.0, 0.95, 0.8)
	_lamp.light_energy = 6.0
	_lamp.spot_range = PrisonSight.FLASH_RANGE + 2.0
	_lamp.spot_angle = PrisonSight.FLASH_HALF_ANGLE
	_lamp.spot_angle_attenuation = 0.6
	_lamp.spot_attenuation = 0.8
	_lamp.shadow_enabled = false
	_lamp.position = Vector3(0.25, eye_height * 0.8, -0.35)
	add_child(_lamp)
	# 어둠 속에서 보이는 빛줄기(옅게 더해지는 원뿔)
	_beam = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = BEAM_VISIBLE * tan(deg_to_rad(BEAM_HALF_ANGLE))
	cm.height = BEAM_VISIBLE
	cm.radial_segments = 16
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	_beam.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	# 바깥면만 그린다: 빛줄기 안에 서 있으면(불빛에 걸리면) 화면이 뿌옇게 덮이지 않는다.
	m.cull_mode = BaseMaterial3D.CULL_BACK
	m.albedo_color = Color(1.0, 0.93, 0.7, 0.03)
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 0.5
	m.distance_fade_max_distance = 3.0
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 1.5
	_beam.material_override = m
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 원기둥은 Y축으로 서 있다: 눕혀서 가는 쪽(+Y)이 손전등(뒤), 넓은 쪽이 앞(-Z)
	_beam.rotation = Vector3(PI * 0.5, 0, 0)
	_beam.position = _lamp.position + Vector3(0, -0.25, -BEAM_VISIBLE * 0.5)
	add_child(_beam)


## 손전등이 비추는 쪽(몸 앞)
func flash_forward() -> Vector3:
	var f := -global_basis.z
	f.y = 0.0
	return f.normalized() if f.length_squared() > 0.0001 else Vector3.FORWARD


func _prison_world() -> Node:
	if _world == null or not is_instance_valid(_world):
		_world = get_tree().get_first_node_in_group(&"prison_world") if is_inside_tree() else null
	return _world


func _alarm() -> PrisonAlarm:
	return get_tree().get_first_node_in_group(&"prison_alarm") as PrisonAlarm if is_inside_tree() else null


## 이 자리가 밝은지(식당·켜진 천장 등 밑). 감옥 밖(시험장)이면 늘 어둡다고 본다.
func _lit_at(p: Vector3) -> bool:
	var w := _prison_world()
	if w and w.has_method("is_lit"):
		return bool(w.call("is_lit", p))
	return PrisonLayout.in_lit_room(Vector2(p.x, p.z))


## 플레이어가 숨을 곳에 숨어 있는지(웅크린 그늘 포함)
static func player_hidden(p: Player) -> bool:
	if p == null:
		return false
	var k := PrisonLayout.hide_kind_at(Vector2(p.global_position.x, p.global_position.z))
	return k == 1 or (k == 2 and p.crouching)


func can_see(p: Player) -> bool:
	if p == null or not p.alive or p.is_concealed():
		return false
	var eye := global_position + Vector3.UP * eye_height
	var point := p.get_chest_position()
	if eye.distance_to(point) > maxf(data.sight_range, PrisonSight.FLASH_RANGE):
		return false
	if is_tower():
		var al := _alarm()
		var lit_by_beam := searchlight != null and searchlight.has_method("covers") and bool(searchlight.call("covers", p))
		if not lit_by_beam and not (al and al.is_active() and is_engaged()):
			return false
		if player_hidden(p):
			return false
		return CombatQuery.has_line_of_sight(get_world_3d(), eye, point)
	var hide := PrisonLayout.hide_kind_at(Vector2(p.global_position.x, p.global_position.z))
	var lit := _lit_at(p.global_position)
	var fwd := flash_forward() if (has_flashlight() or is_sniffer()) else -global_basis.z
	var flash := PrisonSight.FLASH_RANGE if has_flashlight() else 8.0
	if not PrisonSight.can_spot(eye, fwd, point, lit, hide, p.crouching, is_sniffer(), flash):
		return false
	return CombatQuery.has_line_of_sight(get_world_3d(), eye, point)


func _perceive() -> void:
	super._perceive()
	var p := _find_player()
	if p == null:
		return
	# 숨은 뒤 한참 찾지 못하면 돌아간다(감시견은 냄새로 찾으니 예외).
	if is_engaged() and target == p and not _sees_target and not is_sniffer() and player_hidden(p) \
			and _lost_sight_time >= HIDE_GIVE_UP:
		_lose_target()
		CombatFx.float_text(self, global_position + Vector3.UP * (eye_height + 0.5), "…어디 갔지?", Color(0.85, 0.85, 0.8))
	_update_mark()


func _update_mark() -> void:
	if _mark == null:
		return
	if state == State.DEAD:
		_mark.visible = false
		return
	if is_engaged():
		_mark.visible = true
		_mark.text = "!"
		_mark.modulate = Color(1.0, 0.2, 0.15)
	elif awareness > 0.15 or state == State.INVESTIGATE:
		_mark.visible = true
		_mark.text = "?"
		_mark.modulate = Color(1.0, 0.85, 0.2)
		if not _was_suspicious:
			_was_suspicious = true
			Sfx.play_at(&"notice", global_position + Vector3.UP * eye_height, -6.0, 0.7)
	else:
		_mark.visible = false
		_was_suspicious = false


## 들켰다: 호루라기(감시견은 짖기)로 경보를 울린다.
func _on_alerted() -> void:
	var al := _alarm()
	if not (al and al.is_active()) or is_sniffer():
		if is_sniffer():
			Sfx.play_at(&"dog_bark", global_position + Vector3.UP * eye_height, 4.0, 1.0)
		else:
			Sfx.play_at(&"goblin_whistle", global_position + Vector3.UP * eye_height, 2.0, 1.25)
	# 보스(교도관 대표)가 부른 교도관과 광장 안의 싸움은 경보를 울리지 않는다(광장은 대표와의 싸움).
	if summoned or (target and PrisonLayout.in_arena(Vector2(target.global_position.x, target.global_position.z), 2.0)):
		return
	if al and target:
		al.raise(global_position, "%s에게 들켰다! 교도관들이 몰려온다 — 숨거나 멀리 달아나라" % data.display_name)


func _process(delta: float) -> void:
	super._process(delta)
	if state == State.DEAD:
		return
	# 발소리: 어둠 속에서 다가오는 소리가 들린다(감시견은 빠르고 가볍게)
	var v := Vector2(velocity.x, velocity.z).length()
	if v > 0.6:
		_step -= delta * (v / 2.0)
		if _step <= 0.0:
			_step = STEP_GAP
			Sfx.play_at(&"footstep", global_position, -3.0 if not is_sniffer() else -9.0, 0.62 if not is_sniffer() else 1.3)
	if _lamp:
		# 손전등이 조금씩 흔들린다(사람 손)
		var t := Time.get_ticks_msec() * 0.001 + float(get_instance_id() % 97)
		_lamp.rotation = Vector3(-0.12 + 0.03 * sin(t * 1.7), 0.05 * sin(t * 1.1), 0)
		if _beam:
			_beam.visible = state != State.DEAD


# --- 순찰 ---

func set_patrol(points: Array[Vector3]) -> void:
	patrol = points
	_patrol_i = 0
	_patrol_dir = 1


func _process_idle(delta: float) -> void:
	if patrol.size() < 2 or is_tower() or data.walk_speed <= 0.0:
		_stop(delta)
		if is_tower():
			rotate_y(delta * 0.25)
		return
	if _patrol_wait > 0.0:
		_patrol_wait -= delta
		_stop(delta)
		# 멈춰 서서 손전등으로 좌우를 훑는다.
		rotate_y(sin(_patrol_wait * 2.2) * delta * 1.1)
		return
	var goal := patrol[_patrol_i]
	if flat_distance_to(goal) < 1.0:
		_patrol_wait = PATROL_WAIT
		var next := _patrol_i + _patrol_dir
		if next < 0 or next >= patrol.size():
			_patrol_dir = -_patrol_dir
			next = _patrol_i + _patrol_dir
		_patrol_i = clampi(next, 0, patrol.size() - 1)
		return
	_move_toward(goal, data.walk_speed, delta)


## 집으로 돌아가면 순찰을 처음 칸부터 다시 한다.
func _process_return(delta: float) -> void:
	if patrol.size() >= 2:
		hp = minf(data.max_hp, hp + data.max_hp * RETURN_HEAL_PER_SEC * delta)
		awareness = 0.0
		status.clear_all()
		_set_state(State.IDLE)
		return
	super._process_return(delta)


func _process_chase(delta: float) -> void:
	if is_tower():
		if target == null or not target.alive:
			_lose_target()
			return
		if _try_start_attack():
			return
		_stop(delta)
		_face_toward(target.global_position, delta)
		return
	super._process_chase(delta)


func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.kind:
		EnemyAttackData.Kind.LUNGE, EnemyAttackData.Kind.CHARGE:
			return ang <= 25.0
		EnemyAttackData.Kind.PROJECTILE, EnemyAttackData.Kind.SHOT:
			return ang <= 35.0
		EnemyAttackData.Kind.STRIKE:
			return ang <= 55.0 or a.hit_angle_deg >= 140.0
	return true


func _on_attack_windup(a: EnemyAttackData) -> void:
	match a.id:
		&"shock_jab", &"taser_dart":
			Sfx.play_at(&"shock", global_position + Vector3.UP * 1.3, -4.0, 1.2)
		&"shield_charge", &"jailer_rush":
			Sfx.play_at(&"goblin_shout", global_position + Vector3.UP * 1.6, -2.0, 0.6)
		&"dog_pounce":
			Sfx.play_at(&"dog_bark", global_position + Vector3.UP * 0.8, 0.0, 1.1)


func _projectile_color() -> Color:
	return PrisonModels.SHOCK


func _projectile_size() -> float:
	return 0.35


func _projectile_origin() -> Vector3:
	return global_position + Vector3.UP * 1.3 - global_basis.z * 0.5


func muzzle_position() -> Vector3:
	return global_position + Vector3.UP * 1.45 - global_basis.z * 0.9


func _on_died() -> void:
	super._on_died()
	if _beam:
		_beam.visible = false
	if _lamp:
		_lamp.visible = false
	var w := _prison_world()
	if w and w.has_method("on_guard_down"):
		w.call("on_guard_down", self)
