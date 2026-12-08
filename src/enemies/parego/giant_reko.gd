class_name GiantReko
extends Enemy
## 「거대 렉오」(5지역 파레고 보스, 사장님이 지은 이름): 셀 수 없이 많은 블록이 맞물려 된 키 8.5m의 거인.
## 블록성 안뜰 북쪽 왕좌에 무너진 블록 더미처럼 앉아 잠들어 있다(GiantRekoArena가 깨운다).
## 사장님 결정: 때리면 블록이 떨어져 나와 작은 몬스터가 된다(체력이 깎일수록 몸의 블록이 눈에 띄게 줄어든다,
## 떨어진 작은 몬스터는 수에 상한을 둔다). 사장님이 정하지 않은 부분은 수석이 정했다(보고에 적음):
##  - 몸을 덮은 알록달록한 갑옷 블록 24개(ParegoModels.REKO_ARMOR)는 남은 체력만큼만 남는다(올림(24 × 체력 비율)).
##    맞아서 체력이 깎이면 정해진 차례대로 떨어진다: 어깨 → 등 위 → 아래팔 → 머리 위 → [가슴] → 위팔 → 등 아래 → 허리 →
##    허벅지 → 정강이 → 머리 옆. 다 떨어지면 회색 뼈대 블록만 남는다.
##  - 떨어진 블록은 둘레 땅에 떨어져 「꼬마 블록이」(Lv 109, 체력 55%·피해 75%, 소환수: 경험치만 준다)로 깨어난다.
##    살아 있는 꼬마(떨어지는 중인 블록 포함)가 MAX_MINIONS(6) 이상이면 깨어나지 않고 부서진다(상한).
##  - 단계: 1단계(체력 100~65%), 2단계(65% 미만), 3단계(30% 미만). 한 번에 다음 단계 문턱 아래로는 내려가지 않는다
##    (늪턱 구렁·동물의 왕-국과 같은 규칙: 문턱에서 멈추고 포효하며 다음 단계로. 큰 한 방으로 단계를 건너뛰지 못한다).
##  - 2단계에 들어서면 가슴 블록 넷이 한꺼번에 떨어져 무지개빛 「핵 블록」(약점 ×2.8)이 드러나고, 블록 비가 더해진다.
##    머리 꼭대기의 금빛 돌기(약점 ×2.2)는 처음부터 맞힐 수 있다. 3단계에는 모든 전조가 15% 짧아진다.
##  - 공격: 블록 주먹(막을 수 있다), 쿵쿵 발 구르기(둘레 9m의 땅 — 뛰어오르면 피한다), 팔 휩쓸기(앞쪽 넓게, 막을 수 없다),
##    블록 대포(멀리 있으면 큰 블록 세 발), 블록 비(2단계부터: 상대 둘레 다섯 곳에 빨간 고리가 생기고 전조가 끝나면 큰 블록이 떨어진다).
##  - 성 밖에서 쏜 공격은 무효다(room_rect·sealed_rects: 기계성 왕좌의 방·스핑크스의 방과 같은 규칙, BossRoom). 성문이 잠긴 뒤에는
##    성벽에 바짝 붙어 쏴도 들어간다. 잠들어 있을 때 성 안에서 맞으면 깨어난다.
## 싸움이 처음으로 돌아가면(플레이어가 쓰러지거나 성을 떠나면) 떨어진 블록이 모두 다시 붙고, 깨어난 꼬마도 사라지고, 다시 앉아 잠든다.

signal awakened
signal phase_changed(phase: int)
## 갑옷 블록 하나가 떨어졌다(번호, 꼬마 블록이로 깨어날지)
signal brick_fell(index: int, becomes_minion: bool)
## 떨어진 블록이 꼬마 블록이로 깨어났다
signal minion_woke(minion: Enemy)

## 보스와 깨어난 꼬마의 레벨(사장님 결정: 5지역 보스 Lv 109, 4지역 보스 Lv 80보다 높다)
const FIXED_LEVEL := 109
const PHASE2_RATIO := 0.65
const PHASE3_RATIO := 0.30
const PHASE3_WINDUP_MULT := 0.85
## 떨어진 블록이 깨어나는 작은 몬스터와 그 수의 상한(한꺼번에 살아 있는 수, 떨어지는 중인 블록 포함)
const MINION_ID := &"brick_bit"
const MAX_MINIONS := 6
## 꼬마의 체력·피해 배율: Lv 75 → 109로 올리며 예전 세기(Lv 27 → 33 · 체력 50%·피해 70%, 체력 약 516)와 비슷하게 맞춘 값
const MINION_HP_MULT := 0.55
const MINION_DAMAGE_MULT := 0.75
## 떨어지는 블록이 땅에 닿기까지(초)와 떨어지는 거리(m)
const FALL_TIME := 0.85
const FALL_NEAR := 4.0
const FALL_FAR := 8.5
## 앉았다 일어서는 데 걸리는 시간
const RISE_TIME := 1.8
## 블록 비: 떨어지는 곳 수, 한 곳의 반지름, 상대 둘레에 퍼지는 거리
const RAIN_COUNT := 5
const RAIN_RADIUS := 2.6
const RAIN_SPREAD := 7.0
## 블록 대포: 한 번에 세 발(부채꼴)
const CANNON_COUNT := 3
const CANNON_SPREAD_DEG := 9.0
const CORE_GLOW := Color(1.0, 0.85, 0.5)

var phase: int = 1
var dormant: bool = true
## 공격이 들어가는 자리(x, z): 싸움이 시작되는 선 안쪽. 문이 열려 있는 동안은 이 밖에 선 플레이어의 공격은 무효.
## 크기가 0이면 어디서든 들어간다(BossRoom). 보스도 이 안에서만 움직인다.
var room_rect := Rect2()
## 성문이 잠긴 동안(room_sealed) 더 성 안으로 치는 자리: 성벽에 바짝 붙은 자리와 잠긴 창살 안쪽 통로(싸움터가 정한다).
var sealed_rects: Array[Rect2] = []
var room_sealed: bool = false
## 무효 처리한 공격 수(테스트용)
var nullified_hits: int = 0
## 깨어난 꼬마 블록이(살아 있는 것만 센다)
var minions: Array[Enemy] = []
## 갑옷 블록이 붙어 있는지(REKO_ARMOR 차례)
var armor_on: Array[bool] = []
## 떨어진 블록 가운데 꼬마로 깨어난 수 / 상한에 걸려 부서진 수(테스트용)
var woken: int = 0
var shattered: int = 0

var _armor: Array[MeshInstance3D] = []
## 떨어지는 중인 블록(보스의 자식, top_level)
var _flights: Array[MeshInstance3D] = []
## 떨어지는 중인 블록 가운데 꼬마로 깨어날 것의 수
var _pending: int = 0
var _core: Hurtbox = null
var _core_light: OmniLight3D = null
var _pending_roar: bool = false
var _rise: float = 0.0
var _rise_shown: float = 0.0
var _rain_points: Array[Vector3] = []
var _rain_nodes: Array[Node3D] = []
var _void_notice: float = 0.0
var _dead_time: float = 0.0
var _stomp_lift: float = 0.0


func _on_ready() -> void:
	for hb in find_children("CoreHurtbox", "Hurtbox", true, false):
		_core = hb
	if armor_on.is_empty():
		for i in ParegoModels.REKO_ARMOR.size():
			armor_on.append(true)


## 갑옷 블록 24개를 뼈에 따로 붙이고(하나씩 떼어 낼 수 있게), 가슴 핵 블록의 빛을 단다.
func _on_body_built(rig_node: CreatureRig) -> void:
	_armor.clear()
	for i in ParegoModels.REKO_ARMOR.size():
		var mi := MeshInstance3D.new()
		mi.name = "Armor%d" % i
		mi.mesh = ParegoModels.reko_armor_mesh(i)
		mi.material_override = ParegoKit.plastic_material()
		rig_node.attach_socket(StringName("armor_%d" % i), mi)
		_armor.append(mi)
	_core_light = OmniLight3D.new()
	_core_light.name = "CoreLight"
	_core_light.light_color = CORE_GLOW
	_core_light.light_energy = 2.2
	_core_light.omni_range = 7.0
	_core_light.shadow_enabled = false
	_core_light.visible = false
	rig_node.attach_socket(&"core", _core_light, Transform3D(Basis(), Vector3(0, 0, -0.6)))


# --- 공개 조회 ---

func shows_overhead_health() -> bool:
	return false


func marker_position() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"head") + Vector3.UP * 2.2
	return super.marker_position()


func telegraph_info() -> Dictionary:
	if _attack and _attack.id == &"roar":
		return {}
	return super.telegraph_info()


## 아직 붙어 있는 갑옷 블록 수
func armor_left() -> int:
	var n := 0
	for on in armor_on:
		if on:
			n += 1
	return n


## 지금 체력에 맞는 갑옷 블록 수(올림(24 × 체력 비율))
func armor_target() -> int:
	return clampi(ceili(float(armor_on.size()) * health_ratio() - 0.0001), 0, armor_on.size())


## 갑옷 블록 i가 보이는지(떨어지면 숨는다)
func armor_visible(i: int) -> bool:
	return i >= 0 and i < _armor.size() and is_instance_valid(_armor[i]) and _armor[i].visible


## 가슴 블록이 모두 떨어져 핵 블록이 드러났는지
func chest_open() -> bool:
	for i in ParegoModels.REKO_CHEST:
		if i < armor_on.size() and armor_on[i]:
			return false
	return true


func core_exposed() -> bool:
	return _core != null and _core.is_enabled()


func minions_alive() -> int:
	var n := 0
	for m in minions:
		if is_instance_valid(m) and m.is_alive():
			n += 1
	return n


func alive_minions() -> Array[Enemy]:
	var out: Array[Enemy] = []
	for m in minions:
		if is_instance_valid(m) and m.is_alive():
			out.append(m)
	return out


## 떨어지는 중인 블록 수
func bricks_falling() -> int:
	return _flights.size()


## 지금 떨어지는 블록이 꼬마로 깨어날 수 있는 자리 수(상한 MAX_MINIONS에서 살아 있는 꼬마와 떨어지는 중인 것을 뺀다)
func minion_room() -> int:
	return maxi(MAX_MINIONS - minions_alive() - _pending, 0)


## 지금 단계에서 내려갈 수 있는 가장 낮은 체력(다음 단계 문턱 바로 아래). 3단계는 0.
func phase_floor_hp() -> float:
	if phase >= 3:
		return 0.0
	return data.max_hp * (PHASE2_RATIO if phase == 1 else PHASE3_RATIO) - 0.01


# --- 깨어나기·처음으로 ---

## 싸움터가 깨운다: 블록이 모여들며 왕좌에서 일어서고, 다 일어서면 포효한다.
func awaken(p: Player) -> void:
	if not dormant or state == State.DEAD:
		return
	dormant = false
	_pending_roar = true
	Sfx.play_at(&"wall_crash", global_position + Vector3.UP * 3.0, 4.0, 0.5)
	if is_inside_tree():
		var chest := _rig.bone_global_position(&"chest") if _rig else global_position + Vector3.UP * 5.0
		BrickDebris.burst(self, chest + Vector3.UP * 0.5, global_position.y, [ParegoKit.RED, ParegoKit.YELLOW, ParegoKit.BLUE,
			ParegoKit.GREEN], 18, 7.0, 0.3, chest, 1.4)
	awakened.emit()
	if p:
		alert(p)


## 싸움을 처음으로 되돌린다: 떨어진 블록이 모두 다시 붙고, 깨어난 꼬마와 블록 비가 사라지고, 다시 앉아 잠든다.
func reset_fight() -> void:
	if state == State.DEAD:
		return
	if _attack:
		_end_attack(false)
	_cooldowns.clear()
	_clear_rain()
	_clear_flights()
	despawn_minions()
	for i in armor_on.size():
		armor_on[i] = true
		if i < _armor.size() and is_instance_valid(_armor[i]):
			_armor[i].visible = true
	hp = data.max_hp
	poise = data.poise
	status.clear_all()
	for hb in _hurtboxes:
		hb.restore_armor()
	target = null
	awareness = 0.0
	_pending_roar = false
	if phase != 1:
		phase = 1
		phase_changed.emit(phase)
	dormant = true
	_rise = 0.0
	velocity = Vector3.ZERO
	global_position = home_position
	rotation.y = home_yaw
	reset_physics_interpolation()
	_set_state(State.IDLE)


# --- 감지: 싸움이 시작되면 상대를 늘 안다 ---

func _perceive() -> void:
	if dormant:
		return
	var p := _find_player()
	if p and p.alive:
		if target == null:
			target = p
		last_known_position = p.global_position
		_sees_target = can_see(p)
	elif target:
		_lose_target()


func hear_noise(position: Vector3, radius: float, source: Node, kind: int) -> void:
	if dormant:
		return
	super.hear_noise(position, radius, source, kind)


func _lose_target() -> void:
	if _attack:
		_end_attack(false)
	_release_token()
	target = null
	_sees_target = false
	_set_state(State.IDLE)


func _investigate(_point: Vector3) -> void:
	pass


# --- 피해·단계 ---

## 방(성 안뜰) 밖에 선 플레이어가 한 공격인지(무효). 성문이 잠긴 뒤에는 잠긴 창살 안쪽 어디서든 들어간다(BossRoom).
func attack_from_outside(info: DamageInfo) -> bool:
	return BossRoom.attack_from_outside(info, room_rect, sealed_rects, room_sealed)


func receive_hit(info: DamageInfo, hurtbox: Hurtbox) -> HitResult:
	if attack_from_outside(info):
		_nullify(info)
		return null
	if dormant:
		if info.is_from_player() and info.attacker is Player:
			awaken(info.attacker)
		return null
	return super.receive_hit(info, hurtbox)


## 한 번에 다음 단계 문턱 아래로는 내려가지 않는다(문턱에서 멈추고 포효하며 다음 단계로). 깎인 만큼 갑옷 블록이 떨어진다.
func _apply_damage(amount: float, info: DamageInfo, zone: int) -> void:
	if dormant or amount <= 0.0 or state == State.DEAD or attack_from_outside(info):
		return
	var floor_hp := phase_floor_hp()
	if hp > floor_hp:
		amount = minf(amount, hp - floor_hp)
	super._apply_damage(amount, info, zone)
	if state == State.DEAD:
		return
	var r := health_ratio()
	var want := 3 if r < PHASE3_RATIO else (2 if r < PHASE2_RATIO else 1)
	if want > phase:
		phase = want
		_pending_roar = true
		phase_changed.emit(phase)
		if phase >= 2:
			_drop_chest()
	shed_to_health()


func _nullify(info: DamageInfo) -> void:
	nullified_hits += 1
	var at := info.hit_position if info.hit_position != Vector3.ZERO else global_position + Vector3.UP * 5.0
	CombatFx.float_text(self, at, "무효", Color(0.78, 0.8, 0.84))
	if _void_notice <= 0.0:
		_void_notice = 5.0
		GameEvents.notify("무효 — 성 밖에서 한 공격은 %s에게 닿지 않는다. 성 안뜰로 들어가라" % data.display_name,
			GameEvents.NoticeKind.INFO)


# --- 블록이 떨어진다 ---

## 체력에 맞게 갑옷 블록을 떨어뜨린다(차례대로). 떨어뜨린 수를 돌려준다.
func shed_to_health() -> int:
	var n := 0
	var want := armor_target()
	while armor_left() > want:
		var i := armor_on.find(true)
		if i < 0 or not shed_brick(i):
			break
		n += 1
	return n


## 2단계: 가슴 블록 넷이 한꺼번에 떨어져 핵 블록이 드러난다.
func _drop_chest() -> void:
	var any := false
	for i in ParegoModels.REKO_CHEST:
		if shed_brick(i):
			any = true
	if any:
		Sfx.play_at(&"armor_break", global_position + Vector3.UP * 5.0, 4.0, 0.6)
		GameEvents.notify("%s의 가슴 블록이 와르르 떨어졌다 — 무지개빛 「핵 블록」이 드러났다!" % data.display_name,
			GameEvents.NoticeKind.INFO)


## 갑옷 블록 i를 떨어뜨린다: 몸에서 사라지고 둘레 땅으로 날아가 떨어진다. allow_minion이면(상한 안에서) 꼬마 블록이로 깨어난다.
func shed_brick(i: int, allow_minion: bool = true) -> bool:
	if i < 0 or i >= armor_on.size() or not armor_on[i]:
		return false
	armor_on[i] = false
	var from := Transform3D(Basis(), global_position + Vector3.UP * 5.0)
	if i < _armor.size() and is_instance_valid(_armor[i]):
		if _armor[i].is_inside_tree():
			from = _armor[i].global_transform
		_armor[i].visible = false
	var becomes := allow_minion and not dormant and state != State.DEAD and minion_room() > 0
	if becomes:
		_pending += 1
	if is_inside_tree():
		_launch_brick(i, from, becomes)
		Sfx.play_at(&"hit_armor", from.origin, 0.0, 0.7)
	elif becomes:
		_pending -= 1
	brick_fell.emit(i, becomes)
	return true


## 떨어진 블록이 몸 바깥쪽 둘레 땅으로 포물선을 그리며 날아간다(보스의 자식이라 보스가 사라지면 함께 사라진다).
func _launch_brick(i: int, from: Transform3D, becomes: bool) -> void:
	var out := from.origin - global_position
	out.y = 0.0
	if out.length_squared() < 0.01:
		out = -global_basis.z
	var a := atan2(out.x, out.z) + randf_range(-0.7, 0.7)
	var dist := randf_range(FALL_NEAR, FALL_FAR)
	var land := global_position + Vector3(sin(a), 0.0, cos(a)) * dist
	land = _clamp_to_floor(land, 2.5)
	land.y = _ground_y_at(land)
	var mi := MeshInstance3D.new()
	mi.name = "FallingBrick%d" % i
	mi.mesh = ParegoModels.reko_armor_mesh(i)
	mi.material_override = ParegoKit.plastic_material()
	mi.top_level = true
	add_child(mi)
	mi.global_transform = from
	_flights.append(mi)
	var spec: Dictionary = ParegoModels.REKO_ARMOR[i]
	var half: float = float(spec.h) * 0.5
	var start := from
	var end_basis := Basis(Vector3.UP, randf() * TAU)
	var spin := Vector3(randf_range(-7, 7), randf_range(-4, 4), randf_range(-7, 7))
	var arc := randf_range(1.5, 3.0)
	var end_pos := land + Vector3.UP * half
	mi.set_meta(&"land", land)
	mi.set_meta(&"becomes", becomes)
	mi.set_meta(&"index", i)
	var tw := mi.create_tween()
	var start_basis := start.basis.orthonormalized()
	tw.tween_method(func(t: float) -> void:
		var pos := start.origin.lerp(end_pos, t) + Vector3.UP * arc * 4.0 * t * (1.0 - t)
		var spun := (start_basis * Basis.from_euler(spin * t)).orthonormalized()
		mi.global_transform = Transform3D(spun.slerp(end_basis, smoothstep(0.7, 1.0, t)), pos), 0.0, 1.0, FALL_TIME)
	tw.tween_callback(_brick_landed.bind(mi))
	mi.set_meta(&"tween", tw)


## 떨어진 블록이 땅에 닿았다: 꼬마 블록이로 깨어나거나(상한 안), 부서진다.
func _brick_landed(mi: MeshInstance3D) -> void:
	if not is_instance_valid(mi):
		return
	_flights.erase(mi)
	var land: Vector3 = mi.get_meta(&"land", global_position)
	var becomes: bool = mi.get_meta(&"becomes", false)
	var i: int = mi.get_meta(&"index", 0)
	var col: Color = ParegoModels.REKO_ARMOR[i].col
	mi.queue_free()
	if becomes:
		_pending = maxi(_pending - 1, 0)
	if not is_inside_tree():
		return
	Sfx.play_at(&"wall_crash", land + Vector3.UP * 0.5, -6.0, 1.5)
	if becomes and state != State.DEAD and not dormant and minions_alive() < MAX_MINIONS:
		var e := _spawn_minion(land)
		if e:
			woken += 1
			BrickDebris.burst(self, land + Vector3.UP * 0.5, land.y, [col, ParegoKit.WHITE], 6, 1.4, 0.25, land + Vector3.UP * 0.5)
			minion_woke.emit(e)
			return
	shattered += 1
	BrickDebris.burst(self, land + Vector3.UP * 0.4, land.y, [col, col.darkened(0.25), col.lightened(0.2)], 9, 2.2, 0.8,
		Vector3.INF, 1.3)


## 떨어지는 중인 블록을 모두 곧바로 땅에 닿게 한다(테스트·처음으로 되돌릴 때).
func finish_falling() -> void:
	for mi in _flights.duplicate():
		if not is_instance_valid(mi):
			continue
		var tw: Tween = mi.get_meta(&"tween", null)
		if tw and tw.is_valid():
			tw.kill()
		_brick_landed(mi)
	_flights.clear()


func _clear_flights() -> void:
	for mi in _flights:
		if is_instance_valid(mi):
			mi.queue_free()
	_flights.clear()
	_pending = 0


## 떨어진 블록에서 꼬마 블록이 하나가 깨어난다(Lv 109, 소환수: 경험치만 준다. 합체하지 않는다).
func _spawn_minion(at: Vector3) -> Enemy:
	var parent := get_parent() as Node3D
	if parent == null:
		return null
	var e := EnemyBody.create(MINION_ID)
	if e == null:
		return null
	e.summoned = true
	EnemyLevel.apply(e, FIXED_LEVEL, false, MINION_HP_MULT, MINION_DAMAGE_MULT)
	e.position = parent.to_local(at + Vector3.UP * 0.1)
	var face := (target.global_position if target and is_instance_valid(target) else global_position) - at
	e.rotation.y = atan2(-face.x, -face.z)
	parent.add_child(e)
	e.reset_physics_interpolation()
	if target and is_instance_valid(target) and target.alive:
		e.alert(target)
	minions = alive_minions()
	minions.append(e)
	return e


## 깨어난 꼬마를 모두 없앤다(싸움이 처음으로 돌아갈 때, 보스가 쓰러질 때).
func despawn_minions(fx: bool = true) -> void:
	for m in minions:
		if is_instance_valid(m) and not m.is_queued_for_deletion():
			if fx and m.is_inside_tree():
				BrickDebris.burst(m, m.global_position + Vector3.UP * 0.4, m.global_position.y, [ParegoKit.AZURE, ParegoKit.YELLOW],
					6, 1.2, 0.3)
			m.queue_free()
	minions.clear()


func _exit_tree() -> void:
	despawn_minions(false)


func _ground_y_at(p: Vector3) -> float:
	if not is_inside_tree():
		return global_position.y
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, global_position.y + 8.0, p.z), Vector3(p.x, global_position.y - 8.0, p.z),
		CombatLayers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return float((hit.position as Vector3).y) if not hit.is_empty() else global_position.y


## 성 안뜰 안쪽(가장자리에서 margin만큼 들어온 곳)으로 자리를 당긴다.
func _clamp_to_floor(point: Vector3, margin: float) -> Vector3:
	if room_rect.size == Vector2.ZERO:
		return point
	var r := room_rect.grow(-margin)
	return Vector3(clampf(point.x, r.position.x, r.end.x), point.y, clampf(point.z, r.position.y, r.end.y))


# --- 상태 ---

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	_void_notice = maxf(0.0, _void_notice - delta)
	if not dormant and _rise < 1.0:
		_rise = minf(1.0, _rise + delta / RISE_TIME)
	var exposed := not dormant and chest_open()
	if _core and _core.is_enabled() != exposed:
		_core.set_enabled(exposed)
	if _core_light:
		_core_light.visible = exposed
		if exposed:
			_core_light.light_energy = 2.0 + 0.6 * sin(_clock * 5.0)
	# 블록 비가 끝났거나 끊겼으면(경직·처음으로) 고리와 떨어지던 블록을 치운다.
	if not _rain_nodes.is_empty() and (_attack == null or _attack.id != &"brick_rain"):
		_clear_rain()


func _process_idle(delta: float) -> void:
	_stop(delta)


func _process_return(delta: float) -> void:
	_stop(delta)
	_set_state(State.IDLE)


func _process_chase(delta: float) -> void:
	if target == null or not target.alive:
		_stop(delta)
		return
	# 일어서는 동안은 움직이지도 공격하지도 않는다.
	if _rise < 1.0:
		_stop(delta)
		_face_toward(target.global_position, delta)
		return
	if _pending_roar:
		_pending_roar = false
		_force_attack(&"roar")
		return
	if _try_start_attack():
		return
	var goal := _clamp_to_floor(target.global_position, 2.5)
	var dist := Vector2(target.global_position.x - global_position.x, target.global_position.z - global_position.z).length()
	if dist < 4.5:
		_stop(delta)
		_face_toward(target.global_position, delta)
	elif Vector2(goal.x - global_position.x, goal.z - global_position.z).length() > 1.5:
		_move_toward(goal, data.run_speed if dist > 14.0 else data.walk_speed, delta)
	else:
		_stop(delta)
		_face_toward(target.global_position, delta)


# --- 공격 ---

func _attack_allowed(a: EnemyAttackData) -> bool:
	if target == null or _rise < 1.0:
		return false
	var ang := facing_angle_to(target.global_position)
	match a.id:
		&"roar":
			return false
		&"giant_punch":
			return ang <= 40.0
		&"arm_sweep":
			return ang <= 75.0
		&"brick_cannon":
			return ang <= 35.0
		&"brick_rain":
			return phase >= 2
	return true


func _force_attack(id: StringName) -> void:
	for a in data.attacks:
		if a.id == id:
			_start_attack(a)
			return


func _start_attack(a: EnemyAttackData) -> void:
	super._start_attack(a)
	if phase >= 3 and a.id != &"roar":
		_attack_timer *= PHASE3_WINDUP_MULT
	if a.id == &"brick_rain":
		_place_rain(_attack_timer)


func _on_attack_windup(a: EnemyAttackData) -> void:
	var at := global_position + Vector3.UP * eye_height
	match a.id:
		&"giant_stomp":
			Sfx.play_at(&"charger_roar", at, 2.0, 0.45)
		&"arm_sweep":
			Sfx.play_at(&"spear_whoosh", at, 2.0, 0.5)
		&"brick_cannon":
			Sfx.play_at(&"spear_whoosh", at, 0.0, 0.6)
		&"brick_rain", &"roar":
			Sfx.play_at(&"maw_roar", at, 2.0, 0.6)


func _on_attack_active(a: EnemyAttackData) -> void:
	match a.id:
		&"roar":
			_roar()
		&"giant_stomp":
			_stomp(a)
		&"brick_rain":
			_rain_hit(a)


func _roar() -> void:
	Sfx.play_at(&"maw_roar", global_position + Vector3.UP * eye_height, 4.0, 0.55)
	var p := _find_player()
	if p and p.global_position.distance_to(global_position) < 50.0:
		p.camera_rig.add_trauma(0.3)
	Hearing.emit(get_tree(), global_position, 50.0, self, Hearing.Kind.IMPACT)
	match phase:
		2:
			GameEvents.notify("%s이(가) 하늘에 블록을 뿌린다 — 빨간 고리를 피하라(블록 비)" % data.display_name,
				GameEvents.NoticeKind.WARNING)
		3:
			GameEvents.notify("%s이(가) 남은 블록을 덜컹이며 서두른다 — 모든 공격이 빨라진다" % data.display_name,
				GameEvents.NoticeKind.WARNING)


## 쿵쿵 발 구르기: 둘레 max_range 안의 땅에 선 상대를 친다(뛰어올라 있으면 피한다). 블록이 튀고 땅이 울린다.
func _stomp(a: EnemyAttackData) -> void:
	var foot := _rig.bone_global_position(&"foot_r") if _rig else global_position
	CombatFx.ring(self, global_position + Vector3.UP * 0.2, a.max_range, Color(0.6, 0.85, 1.0), 0.6)
	BrickDebris.burst(self, foot + Vector3.UP * 0.4, global_position.y, [ParegoKit.GREY, ParegoKit.YELLOW, ParegoKit.RED], 10,
		a.max_range * 0.7, 0.5)
	Sfx.play_at(&"wall_crash", global_position, 6.0, 0.4)
	var p := _find_player()
	if p == null or not p.alive:
		return
	if p.global_position.distance_to(global_position) < 30.0:
		p.camera_rig.add_trauma(0.45)
	var to := p.global_position - global_position
	to.y = 0.0
	if to.length() > a.max_range + Player.RADIUS or not p.is_on_floor():
		return
	var info := DamageInfo.create(a.damage * damage_mult, DamageInfo.Kind.ENEMY_MELEE, self)
	info.parryable = false
	info.knockback = a.knockback
	info.direction = to.normalized() if to.length_squared() > 0.001 else -global_basis.z
	info.hit_position = global_position
	p.receive_area_damage(info)


## 블록 비의 자리: 상대 발밑 하나와 둘레 넷. 빨간 고리와 하늘 높이의 큰 블록을 놓고, 전조가 끝나는 때에 맞춰 떨어뜨린다.
func _place_rain(windup: float) -> void:
	_clear_rain()
	if target == null or not is_inside_tree():
		return
	var center := target.global_position
	_rain_points.append(_clamp_to_floor(center, 1.5))
	var base := randf() * TAU
	for k in RAIN_COUNT - 1:
		var a := base + TAU * float(k) / float(RAIN_COUNT - 1) + randf_range(-0.3, 0.3)
		var r := randf_range(RAIN_SPREAD * 0.55, RAIN_SPREAD)
		_rain_points.append(_clamp_to_floor(center + Vector3(cos(a), 0.0, sin(a)) * r, 1.5))
	for k in _rain_points.size():
		var p := _rain_points[k]
		p.y = _ground_y_at(p)
		_rain_points[k] = p
		var ring := MeshInstance3D.new()
		ring.name = "RainWarning"
		var tm := TorusMesh.new()
		tm.inner_radius = RAIN_RADIUS - 0.22
		tm.outer_radius = RAIN_RADIUS
		tm.rings = 40
		tm.ring_segments = 4
		ring.mesh = tm
		ring.material_override = CombatFx.glow_material(TELEGRAPH_HEAVY_COLOR, 2.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.top_level = true
		add_child(ring)
		ring.global_position = p + Vector3.UP * 0.08
		_rain_nodes.append(ring)
		var brick := MeshInstance3D.new()
		brick.name = "RainBrick"
		brick.mesh = ParegoModels.reko_armor_mesh(randi() % ParegoModels.REKO_ARMOR.size())
		brick.material_override = ParegoKit.plastic_material()
		brick.top_level = true
		brick.scale = Vector3.ONE * 1.3
		add_child(brick)
		var top := p + Vector3.UP * 22.0
		brick.global_position = top
		brick.rotation = Vector3(0, randf() * TAU, 0)
		var tw := brick.create_tween()
		tw.tween_property(brick, "global_position", p + Vector3.UP * 0.6, maxf(windup, 0.2)).set_ease(Tween.EASE_IN) \
			.set_trans(Tween.TRANS_QUAD)
		_rain_nodes.append(brick)


## 블록 비가 떨어졌다: 고리 안에 선 상대를 친다(한 번만).
func _rain_hit(a: EnemyAttackData) -> void:
	var p := _find_player()
	var hit := false
	for at in _rain_points:
		BrickDebris.burst(self, at + Vector3.UP * 0.6, at.y, [ParegoKit.RED, ParegoKit.BLUE, ParegoKit.YELLOW], 6, RAIN_RADIUS, 0.4)
		Sfx.play_at(&"wall_crash", at + Vector3.UP, 0.0, 0.8)
		if hit or p == null or not p.alive:
			continue
		var to := p.global_position - at
		to.y = 0.0
		if to.length() <= RAIN_RADIUS + Player.RADIUS and absf(p.global_position.y - at.y) < 3.0:
			hit = true
			var info := DamageInfo.create(a.damage * damage_mult, DamageInfo.Kind.ENEMY_MELEE, self)
			info.parryable = false
			info.knockback = a.knockback
			info.direction = to.normalized() if to.length_squared() > 0.001 else -global_basis.z
			info.hit_position = at
			p.receive_area_damage(info)
	if p and p.global_position.distance_to(global_position) < 40.0:
		p.camera_rig.add_trauma(0.25)
	_clear_rain()


## 블록 비 자리(테스트용)
func rain_points() -> Array[Vector3]:
	return _rain_points.duplicate()


func _clear_rain() -> void:
	for n in _rain_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_rain_nodes.clear()
	_rain_points.clear()


func _fire_projectile(a: EnemyAttackData) -> void:
	if a.id == &"brick_cannon":
		_fire_projectile_fan(a, CANNON_COUNT, CANNON_SPREAD_DEG)
		return
	super._fire_projectile(a)


func _projectile_origin() -> Vector3:
	if _rig:
		return _rig.bone_global_position(&"hand_r") + Vector3.UP * 1.2
	return super._projectile_origin()


func _projectile_color() -> Color:
	return ParegoKit.RAINBOW[randi() % ParegoKit.RAINBOW.size()]


func _projectile_size() -> float:
	return 2.8


func _projectile_blast_sound() -> StringName:
	return &"wall_crash"


# --- 동작 ---

func _anim_action() -> StringName:
	if dormant:
		return &"crouch"
	return super._anim_action()


func _animate(delta: float) -> void:
	super._animate(delta)
	if _rig == null:
		return
	_rise_shown = move_toward(_rise_shown, _rise, delta / RISE_TIME * 1.2)
	var sit := 1.0 - smoothstep(0.0, 1.0, _rise_shown)
	if sit > 0.001:
		# 앉은 자세: 엉덩이를 낮추고 무릎을 굽히고, 등을 숙이고 고개를 떨구고, 두 팔을 몸 옆으로 늘어뜨린다.
		_rig.move(&"root", Vector3(0, -1.25 * sit, 0.35 * sit))
		for side: float in [-1.0, 1.0]:
			var sn := "l" if side < 0.0 else "r"
			_rig.rot(StringName("leg_upper_" + sn), Vector3(1.25 * sit, 0, side * -0.18 * sit))
			_rig.rot(StringName("leg_lower_" + sn), Vector3(-1.45 * sit, 0, 0))
			_rig.rot(StringName("foot_" + sn), Vector3(0.2 * sit, 0, 0))
			_rig.rot(StringName("arm_upper_" + sn), Vector3(0.3 * sit, 0, side * 0.28 * sit))
			_rig.rot(StringName("arm_lower_" + sn), Vector3(0.35 * sit, 0, 0))
		_rig.rot(&"spine", Vector3(-0.3 * sit, 0, 0))
		_rig.rot(&"chest", Vector3(-0.15 * sit, 0, 0))
		_rig.rot(&"neck", Vector3(-0.45 * sit, 0, 0))
		_rig.rot(&"head", Vector3(-0.2 * sit, 0, 0))
		return
	# 쿵쿵 발 구르기: 전조 동안 오른발을 높이 들었다가 내리찍는다.
	var want := 0.0
	if state == State.ATTACK and _attack and _attack.id == &"giant_stomp" and _attack_phase == AttackPhase.WINDUP:
		want = 1.0
	_stomp_lift = move_toward(_stomp_lift, want, delta * (2.0 if want > _stomp_lift else 9.0))
	if _stomp_lift > 0.001:
		_rig.rot(&"leg_upper_r", Vector3(1.1 * _stomp_lift, 0, 0.15 * _stomp_lift))
		_rig.rot(&"leg_lower_r", Vector3(-1.2 * _stomp_lift, 0, 0))
		_rig.rot(&"leg_upper_l", Vector3(-0.1 * _stomp_lift, 0, 0))


# --- 쓰러짐: 남은 블록이 모두 떨어지고 뒤로 무너져 내린다 ---

func _die(info: DamageInfo, zone: int) -> void:
	_clear_rain()
	for i in armor_on.size():
		if armor_on[i]:
			shed_brick(i, false)
	despawn_minions()
	super._die(info, zone)
	if _core_light:
		_core_light.visible = false
	Sfx.play_at(&"wall_crash", global_position + Vector3.UP * 3.0, 8.0, 0.4)
	if is_inside_tree():
		BrickDebris.burst(self, global_position + Vector3.UP * 4.0, global_position.y, [ParegoKit.GREY, ParegoKit.DARK_GREY,
			ParegoKit.YELLOW, ParegoKit.BLACK], 30, 6.0, 3.0, Vector3.INF, 2.0)


func _process_dead(delta: float) -> void:
	_dead_time += delta
	if _visual:
		_visual.rotation.x = lerpf(0.0, 0.32, smoothstep(0.0, 1.8, _dead_time))
		_visual.position.y = -maxf(_dead_time - 12.0, 0.0) * 0.45
	if _dead_time > 22.0:
		queue_free()
