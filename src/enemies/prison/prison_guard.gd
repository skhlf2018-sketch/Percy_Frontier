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
## - 모퉁이 추격(사장님 결정, PrisonChase): 모퉁이에서 튀어나온 교도관(corner_chaser)은 끝까지 쫓는다.
##   30걸음 규칙으로 풀리지 않고, 사물함·그늘에 숨어도 포기하지 않는다(숨는 것을 봤다). 공격하지 않고 붙잡는다(닿으면 감방으로).
##   플레이어 달리기보다 아주 조금 느리다(CHASE_SPEED_RATIO). 환기구·은신처(교도관이 못 들어가는 곳)에 VENT_GIVE_UP초 있으면 놓친다.
##   새 추격자가 튀어나오면 뒤에서 쫓던 교도관(앞의 추격자 포함)은 넘어진다(trip): 한동안 못 일어나고 어그로가 풀린다.
## - 감방(창살 방)과 정문 앞 광장에는 들어오지 못한다(사장님 결정): 보이지 않는 벽(CombatLayers.GUARD_BLOCK)에 막히고,
##   그 안의 플레이어를 쫓을 때는 문턱(PrisonLayout.keep_out_doorstep)까지만 간다. 감방 안의 플레이어는 보지 못하고
##   (감시견 냄새도 못 맡는다) 한참 뒤 놓치고 돌아간다. 광장 안의 플레이어는 붙잡거나 때리지 못한다.
##   정문 앞 광장 교도관 대표가 호루라기로 부른 교도관(summoned)은 광장 안에서 싸운다(보스 패턴).
## - 정문 길 전원 추격(PrisonRush): rushing이 켜지면 추격자처럼 끝까지 쫓고 닿으면 붙잡는다.

const HIDE_GIVE_UP := 6.0
const PATROL_WAIT := 1.6
const STEP_GAP := 0.55
## 손전등 빛줄기를 눈에 보이게 그리는 길이(m)와 반각(시야 원뿔보다 조금 좁게: 어둠 속의 빛줄기로 보이게)
const BEAM_VISIBLE := 8.0
const BEAM_HALF_ANGLE := 15.0
## 모퉁이 추격자: 플레이어 달리기 속도(민첩·무기 무게까지 같이 센다)에 곱하는 값(아주 조금 느리다)
const CHASE_SPEED_RATIO := 0.96
## 모퉁이 추격자가 붙잡는 거리(땅 위, m)
const CATCH_RANGE := 1.3
## 모퉁이 추격자가 환기구·은신처 앞에서 포기할 때까지(초)
const VENT_GIVE_UP := 2.5
## 세비에서 살아난(붙잡혀 감방으로 끌려온) 직후 들키지 않는 동안 플레이어에 붙는 표시(PrisonWorld가 붙이고 뗀다)
const RESPAWN_GRACE_META := &"prison_respawn_grace"
## 넘어져 누워 있는 시간과 일어난 뒤 멍한 시간(이동안 보지도 듣지도 않는다)
const TRIP_DOWN := 3.5
const TRIP_DAZE := 5.0

## 순찰 길(월드 좌표). 비어 있으면 제자리를 지킨다.
var patrol: Array[Vector3] = []
## 경보 때 들어온 지원 교도관인지
var is_reinforcement: bool = false
## 감시탑 사수의 탐조등
var searchlight: Node3D = null
## 모퉁이에서 튀어나와 끝까지 쫓는 교도관인지(PrisonChase가 켠다)
var corner_chaser: bool = false
## 넘어져 누워 있는 남은 시간 / 일어난 뒤 멍한 남은 시간
var trip_left: float = 0.0
var daze_left: float = 0.0
## 정문 길 전원 추격으로 몰려온 교도관인지(PrisonRush가 켠다)
var rushing: bool = false
## 정문 앞 광장 철문에 깔려 쓰러졌는지(전리품·경험치 없음)
var crushed: bool = false

var _patrol_i: int = 0
var _patrol_dir: int = 1
var _patrol_wait: float = 0.0
var _step: float = 0.0
var _lamp: SpotLight3D
var _beam: MeshInstance3D
var _mark: Label3D
var _was_suspicious: bool = false
var _world: Node = null
var _vent_time: float = 0.0
var _fall: float = 0.0


func _on_ready() -> void:
	# 감방 창살 틈·광장 철문 안쪽의 보이지 않는 벽에 막힌다(대표가 부른 교도관은 광장 안에서 생기니 상관없다).
	collision_mask |= CombatLayers.GUARD_BLOCK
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


## 살아난 직후 몇 초인지(사장님 결정: 이동안은 교도관·탐조등에 들키지 않는다)
static func in_respawn_grace(p: Player) -> bool:
	return p != null and is_instance_valid(p) and p.has_meta(RESPAWN_GRACE_META)


## 플레이어가 교도관이 못 들어오는 곳(감방 안, 대표가 부른 교도관이 아니면 정문 앞 광장)에 있는지
func target_out_of_reach(p: Node3D) -> bool:
	if p == null or not is_instance_valid(p):
		return false
	var at := Vector2(p.global_position.x, p.global_position.z)
	if PrisonLayout.is_cell_room(PrisonLayout.cell_at(at)):
		return true
	return not summoned and PrisonLayout.in_arena(at, 0.0)


func can_see(p: Player) -> bool:
	if p == null or not p.alive or p.is_concealed() or in_respawn_grace(p):
		return false
	# 감방 안·광장 안(밖의 교도관에게)은 보이지 않는다: 창살 너머로 때리거나 쏘지 못한다.
	if target_out_of_reach(p):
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
	# 넘어졌거나 멍한 동안은 보지 않는다(어그로가 풀린 채 일어나 돌아간다).
	if is_tripped():
		_update_mark()
		return
	super._perceive()
	var p := _find_player()
	if p == null:
		return
	if corner_chaser:
		_perceive_chaser(p)
	# 숨은 뒤 한참 찾지 못하면 돌아간다(감시견은 냄새로 찾으니 예외, 모퉁이 추격자는 포기하지 않는다).
	elif is_engaged() and target == p and not _sees_target and (not is_sniffer() or target_out_of_reach(p)) \
			and player_hidden(p) and _lost_sight_time >= HIDE_GIVE_UP and not rushing:
		_lose_target()
		CombatFx.float_text(self, global_position + Vector3.UP * (eye_height + 0.5), "…어디 갔지?", Color(0.85, 0.85, 0.8))
	_update_mark()


## 모퉁이 추격자: 환기구·은신처(교도관이 못 들어가는 곳)에 한참 있으면 놓친다(진행이 막히지 않게).
func _perceive_chaser(p: Player) -> void:
	var k := PrisonLayout.kind_at(PrisonLayout.cell_at(Vector2(p.global_position.x, p.global_position.z)))
	if k == "V" or k == "H" or k == "c" or k == "S":
		_vent_time += PERCEPTION_INTERVAL
	else:
		_vent_time = 0.0
	if _vent_time >= VENT_GIVE_UP:
		_vent_time = 0.0
		corner_chaser = false
		rushing = false
		_lose_target()
		CombatFx.float_text(self, global_position + Vector3.UP * (eye_height + 0.5),
			"…감방에 숨었군" if k == "c" or k == "S" else "…환기구로 빠졌군", Color(0.85, 0.85, 0.8))


## 정문 길 전원 추격으로 몰려온 교도관이 놓쳤으면(플레이어가 쓰러졌거나 숨었다) 보통 교도관으로 돌아간다.
func _lose_target() -> void:
	if rushing:
		rushing = false
		corner_chaser = false
	super._lose_target()


## 모퉁이에서 튀어나온다: 곧바로 플레이어를 쫓아 달린다(멈칫하는 틈 없이).
func burst_out(p: Player) -> void:
	corner_chaser = true
	_spawn_grace = 0.35
	alert(p)
	_set_state(State.CHASE)


## 모퉁이 추격자의 달리기 속도: 플레이어 달리기(민첩·무기 무게 포함)보다 아주 조금 느리다.
func chase_speed() -> float:
	var mult := GameState.progress.move_speed_mult()
	if target and is_instance_valid(target) and target.weapons:
		mult *= target.weapons.move_speed_multiplier()
	return Player.SPRINT_SPEED * mult * CHASE_SPEED_RATIO


## 넘어져 있거나 일어나서 멍한지
func is_tripped() -> bool:
	return trip_left > 0.0 or daze_left > 0.0


## 넘어진 교도관은 쫓는 중이 아니다(어그로가 풀렸다).
func is_engaged() -> bool:
	return super.is_engaged() and not is_tripped()


## 교도관이 못 들어오는 곳(감방 안·정문 앞 광장)으로 가려 하면 그 문턱까지만 간다(대표가 부른 교도관은 광장 안에서 싸운다).
func _move_toward(point: Vector3, speed: float, delta: float) -> void:
	var at := Vector2(point.x, point.z)
	if PrisonLayout.is_cell_room(PrisonLayout.cell_at(at)) or (not summoned and PrisonLayout.in_arena(at, 0.5)):
		var step := PrisonLayout.keep_out_doorstep(at, Vector2(global_position.x, global_position.z))
		point = Vector3(step.x, point.y, step.y)
		if flat_distance_to(point) < 0.6:
			_stop(delta)
			_face_toward(Vector3(at.x, global_position.y, at.y), delta)
			return
	super._move_toward(point, speed, delta)


## 넘어진다(모퉁이 추격: 새 추격자가 튀어나오면 뒤에서 쫓던 교도관이 걸려 넘어진다).
## 한동안(TRIP_DOWN초) 못 일어나고 어그로가 풀린다. 일어난 뒤에도 TRIP_DAZE초는 보지도 듣지도 않고 돌아간다.
func trip() -> void:
	if state == State.DEAD:
		return
	if _attack:
		_end_attack(false)
	_release_token()
	corner_chaser = false
	rushing = false
	target = null
	_sees_target = false
	_aggro_limit = INF
	awareness = 0.0
	trip_left = TRIP_DOWN
	daze_left = TRIP_DAZE
	_state_timer = TRIP_DOWN
	_set_state(State.STUNNED)
	# 누운 동안은 몸이 길을 막지 않는다(피격 부위는 그대로 맞는다).
	collision_layer = 0
	Sfx.play_at(&"wall_crash", global_position + Vector3.UP * 0.5, -2.0, 0.8)
	Sfx.play_at(&"goblin_shout", global_position + Vector3.UP * 1.4, -6.0, 0.7)
	CombatFx.float_text(self, global_position + Vector3.UP * (eye_height + 0.5), "으악! 넘어졌다", Color(1.0, 0.75, 0.4))


func alert(p: Player) -> void:
	if is_tripped():
		return
	super.alert(p)


func hear_noise(position: Vector3, radius: float, source: Node, kind: int) -> void:
	if is_tripped():
		return
	super.hear_noise(position, radius, source, kind)


func releases_aggro_by_distance() -> bool:
	return super.releases_aggro_by_distance() and not corner_chaser


func display_label() -> String:
	return super.display_label() + (" · 추격자" if corner_chaser or rushing else "")


func _try_start_attack() -> bool:
	# 모퉁이 추격자는 때리지 않고 붙잡는다(_check_catch).
	if corner_chaser:
		return false
	return super._try_start_attack()


## 모퉁이 추격자가 플레이어에게 닿았는지 본다. 구르는 중(무적)이면 빠져나간다. 환기구·은신처 안은 손이 닿지 않는다.
func _check_catch() -> void:
	if target == null or not target.alive or _spawn_grace > 0.0 or target.is_invulnerable():
		return
	if flat_distance_to(target.global_position) > CATCH_RANGE or absf(target.global_position.y - global_position.y) > 1.6:
		return
	var k := PrisonLayout.kind_at(PrisonLayout.cell_at(Vector2(target.global_position.x, target.global_position.z)))
	if k == "V" or k == "H" or target_out_of_reach(target):
		return
	var w := _prison_world()
	if w and w.has_method("on_player_caught"):
		w.call("on_player_caught", self)


## 수상해하는 중인지(머리 위 노란 「?」: 알아챔이 쌓이는 중이거나 소리를 듣고 살피러 오는 중). 세비 「곧 들킴」 상태로 친다.
func is_suspicious() -> bool:
	if state == State.DEAD or is_tripped() or is_engaged():
		return false
	return awareness > 0.15 or state == State.INVESTIGATE


func _update_mark() -> void:
	if _mark == null:
		return
	if state == State.DEAD or is_tripped():
		_mark.visible = false
		return
	if is_engaged():
		_mark.visible = true
		_mark.text = "!!" if corner_chaser or rushing else "!"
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
	# 모퉁이 추격자: 호루라기만 분다(둘레 교도관을 더 부르지 않는다 — 이 교도관만 끝까지 쫓는다).
	if corner_chaser:
		Sfx.play_at(&"goblin_whistle", global_position + Vector3.UP * eye_height, 4.0, 1.4)
		return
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
	_process_trip(delta)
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


## 넘어짐: 앞으로 고꾸라져 누웠다가(TRIP_DOWN) 일어난다. 일어나면 몸 충돌을 되돌린다.
func _process_trip(delta: float) -> void:
	if trip_left > 0.0:
		trip_left = maxf(0.0, trip_left - delta)
		if trip_left <= 0.0:
			collision_layer = CombatLayers.ENEMY
			if state == State.STUNNED:
				_state_timer = 0.0
	elif daze_left > 0.0:
		daze_left = maxf(0.0, daze_left - delta)
	var want := 1.0 if trip_left > 0.4 else 0.0
	_fall = move_toward(_fall, want, delta * (5.0 if want > 0.5 else 2.2))
	if _visual and (_fall > 0.0 or want > 0.0):
		_visual.rotation.x = -1.42 * _fall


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
	if corner_chaser:
		if target == null or not is_instance_valid(target) or not target.alive:
			_lose_target()
			return
		# 어디로 갔는지 늘 안다(끝까지 쫓는다).
		last_known_position = target.global_position
		_move_toward(target.global_position, chase_speed(), delta)
		_check_catch()
		return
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


## 철문에 깔린다(사장님 말: "철문이 쾅 하고 닫혀 경비원들 다 죽고 아이템은 안나와"). 전리품·경험치 없이 쓰러진다.
func crush() -> void:
	if state == State.DEAD:
		return
	crushed = true
	corner_chaser = false
	rushing = false
	target = null
	CombatFx.float_text(self, global_position + Vector3.UP * (eye_height + 0.5), "으아악!", Color(1.0, 0.5, 0.35))
	_die(null, Hurtbox.Zone.NORMAL)


func _on_died() -> void:
	super._on_died()
	if _beam:
		_beam.visible = false
	if _lamp:
		_lamp.visible = false
	var w := _prison_world()
	if w and w.has_method("on_guard_down") and not crushed:
		w.call("on_guard_down", self)
