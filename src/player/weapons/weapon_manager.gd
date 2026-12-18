class_name WeaponManager
extends Node3D
## 무기 3슬롯(주무기·보조 총기·근접) 관리(기획서 §7, §8.3, §8.4, §9.1).
## 사격(히트스캔·투사체·관통·산탄), 정조준, 반동, 재장전, 교체,
## 근접 약·강공격과 연속 공격, 방어(피해 감소), 빠른 근접 공격을 처리한다.

signal weapon_changed(slot: int)
signal ammo_changed
signal fired(data: WeaponData)
signal reload_started(duration: float)
signal reload_finished
signal overheated
signal guard_broken
## 상황에 따라 나가는 근접 기술(돌진 베기·낙하 베기·질주 찌르기)과 반격
signal technique_used(technique_name: String)

enum Slot { PRIMARY, SECONDARY, MELEE }
enum MeleePhase { NONE, CHARGING, WINDUP, RECOVERY }
## 근접 무기를 든 채 상황에 맞춰 공격하면 나가는 기술
enum Technique { NONE, DASH, PLUNGE, THRUST }

const TECHNIQUE_NAMES := {
	Technique.DASH: "돌진 베기",
	Technique.PLUNGE: "낙하 베기",
	Technique.THRUST: "질주 찌르기",
}
const TECHNIQUE_COSTS := {Technique.DASH: 12.0, Technique.PLUNGE: 15.0, Technique.THRUST: 10.0}
## 회피가 끝난 뒤에도 돌진 베기로 이어 줄 수 있는 시간
const DASH_INPUT_GRACE := 0.3
const PLUNGE_MIN_HEIGHT := 1.6
const PLUNGE_RADIUS := 3.3
const COUNTER_DAMAGE_MULT := 1.5
## 쌍검: 두 손의 기본 자세
const TWIN_POSITION := Vector3(0.0, -0.3, -0.48)
## 쌍월 기본 자세(두 손 마디 기준): 두 초승달을 곧추세워 옆면(달 모양)을 보이고 칼끝을 조금 안쪽으로 모은다.
const TWIN_R_REST_POS := Vector3(0.19, 0.02, 0.0)
const TWIN_R_REST_ROT := Vector3(-14.0, 10.0, 10.0)
const TWIN_L_REST_POS := Vector3(-0.19, 0.02, 0.0)
const TWIN_L_REST_ROT := Vector3(-14.0, -10.0, -10.0)
## 근접 무기 기본 자세의 회전과 방어 자세(모델이 따로 정하지 않으면)
const MELEE_REST_ROT := Vector3(-35.0, 12.0, -18.0)
const MELEE_BLOCK_POS := Vector3(0.12, -0.14, -0.5)
const MELEE_BLOCK_ROT := Vector3(-10.0, 10.0, 75.0)
## 쌍월 방어: 두 초승달의 끝을 맞대어 둥근 달 모양을 만든다.
const TWIN_R_BLOCK_POS := Vector3(0.068, 0.07, -0.05)
const TWIN_R_BLOCK_ROT := Vector3(-2.0, 4.0, 18.0)
## 근접 무기 살펴보기(근접 무기를 든 채 재장전 키): 카람빗은 손가락 고리를 축으로 두 바퀴 돌린다.
const INSPECT_TIME := 0.9
const INSPECT_SPINS := 2.0
## 카람빗을 꺼낼 때 고리를 축으로 한 바퀴 돌린다.
const EQUIP_SPINS := 1.0
## 갈고리 단검(카람빗 콤보): 공격 중에는 손이 더 빨리 자세를 따라간다(찌르기가 늘어지지 않게).
const KARAMBIT_FOLLOW := 40.0
## 대기 중 가끔 칼을 고리로 한 바퀴 돌리는 잔동작(초)
const IDLE_TWIRL_MIN := 3.5
const IDLE_TWIRL_MAX := 6.5
const IDLE_TWIRL_TIME := 0.42
## 카람빗 콤보 동작의 자세(기본 자세에 더하는 위치 m·회전 도): [모으기 위치, 모으기 회전, 내지르기 위치, 내지르기 회전]
## 리버스 그립(날이 주먹 아래로 나와 앞으로 휜다)이라 찌르기는 주먹을 내지르며 손목을 틀어(Z 회전) 갈고리 끝으로 긋는다.
const KARAMBIT_POSES := {
	KarambitCombo.Move.STAB: [Vector3(0.03, -0.02, 0.05), Vector3(-18.0, 8.0, 6.0),
		Vector3(-0.07, 0.0, -0.17), Vector3(12.0, 15.0, -32.0)],
	KarambitCombo.Move.STAB_BACK: [Vector3(0.0, -0.03, 0.05), Vector3(-12.0, -12.0, 14.0),
		Vector3(-0.04, -0.01, -0.17), Vector3(10.0, 22.0, 22.0)],
	KarambitCombo.Move.HOOK: [Vector3(0.1, 0.02, 0.04), Vector3(0.0, 40.0, -10.0),
		Vector3(-0.2, 0.04, -0.1), Vector3(10.0, -45.0, -25.0)],
	KarambitCombo.Move.SPIN_FLURRY: [Vector3(0.0, 0.02, 0.05), Vector3(-10.0, 0.0, 0.0),
		Vector3(-0.07, 0.01, -0.17), Vector3(14.0, 10.0, -26.0)],
	KarambitCombo.Move.UPPERCUT: [Vector3(0.0, -0.07, 0.03), Vector3(-25.0, 12.0, -6.0),
		Vector3(-0.08, 0.1, -0.12), Vector3(40.0, -10.0, -18.0)],
}
## 회전 연타의 세 번 찌르기가 서로 조금씩 다른 곳을 찌르게 한다.
const FLURRY_JITTER: Array[Vector3] = [Vector3.ZERO, Vector3(-0.04, 0.03, 0.0), Vector3(0.03, -0.03, 0.0)]

const HIP_POSITION := Vector3(0.23, -0.25, -0.55)
const MELEE_POSITION := Vector3(0.3, -0.36, -0.52)
const MELEE_EQUIP_TIME := 0.35
const QUICK_MELEE_HIT_TIME := 0.13
const COMBO_RESET := 0.8
const GUARD_BREAK_TIME := 1.0
## 총기 사격이 출혈 행동 피해를 일으키는 최소 간격(연사로 과도하게 누적되지 않게 한다)
const BLEED_SHOT_INTERVAL := 0.5
const FLASH_TIME := 0.05
## 조준경 화면이 덮이기 시작하는 정조준 정도
const SCOPE_IN_FROM := 0.7
## 조준경 화면일 때 1인칭 모델을 내려 두는 자리(화면 밖)
const SCOPED_POSITION := Vector3(0.0, -0.6, -0.3)
## 정조준 중의 예광선은 총구가 아니라 이만큼(m) 앞에서 시작한다(조준기 앞을 가로지르는 흰 선이 보이지 않게).
const ADS_TRACER_SKIP := 4.0
## 총을 올리고 내리는 도중의 곡선: 살짝 기울이고(도) 낮췄다가(m) 조준선에 붙인다. 양 끝에서는 0이다.
const ADS_RAISE_ROLL := 6.0
const ADS_RAISE_PITCH := -2.0
const ADS_RAISE_DIP := Vector3(-0.01, -0.018, 0.012)

var player: Player
var primary: WeaponData
var secondary: WeaponData
var melee: MeleeData
## 든 무기 한 자루씩(희귀도·특성·강화 단계를 가진다)
var primary_item: WeaponItem
var secondary_item: WeaponItem
var melee_item: WeaponItem
var current_slot: int = Slot.PRIMARY
var ads_blend: float = 0.0

var _states: Dictionary = {}
var _views: Dictionary = {}
## 1인칭 모델을 만들 때의 희귀도(희귀도가 바뀌면 다시 만든다)
var _view_rarity: Dictionary = {}
## 「연쇄 약점」: 이어서 약점을 맞힌 횟수
var _weak_chain: int = 0
var _equip_left: float = 0.0
var _lowered_left: float = 0.0
var _guard_broken_left: float = 0.0
var _trigger_held: bool = false
var _trigger_fresh: bool = false
var _aim_held: bool = false
var _aim_toggled: bool = false
var _clock: float = 0.0
var _last_bleed_shot: float = -10.0
## 자동화 입력(테스트·스크린샷)에서는 실제 버튼이 눌려 있지 않으므로 유지 상태를 따로 둔다.
var _simulated_hold: bool = false
var _simulated_aim: bool = false

var _melee_phase: int = MeleePhase.NONE
var _melee_timer: float = 0.0
var _melee_hold: float = 0.0
var _melee_heavy: bool = false
var _combo: int = 0
var _combo_timer: float = 0.0
var _block_started: float = -1.0
var _quick_left: float = 0.0
var _inspect_left: float = 0.0
var _quick_hit_done: bool = true
var _technique: int = Technique.NONE
var _tech_elapsed: float = 0.0
var _tech_left: float = 0.0
var _tech_hit_done: bool = true
## 갈고리 단검 콤보: 지금 내는 단계(강공격이면 KarambitCombo.heavy(), 다른 무기면 null)와 그 번호(강공격은 -1)
var _kstep: KarambitCombo.Step = null
var _kstep_index: int = -1
## 남은 연타 수, 다음 연타까지 남은 시간, 첫 타 뒤 지난 시간, 이번 회복의 전체 길이
var _hits_left: int = 0
var _hit_gap_left: float = 0.0
var _strike_elapsed: float = 0.0
var _recovery_total: float = 0.0
## 공격 도중에 누른 다음 공격(놓치지 않고 이어 낸다)
var _queued_attack: bool = false
## 칼 돌리기(꺼낼 때·살펴볼 때 말고): 공격 사이사이와 대기 중 잔동작
var _twirl_turns: float = 0.0
var _twirl_total: float = 0.0
var _twirl_left: float = 0.0
## 돌리기 시작까지 남은 시간(찌른 칼이 박히는 순간은 보이고 나서 돈다)
var _twirl_delay: float = 0.0
var _idle_twirl_in: float = IDLE_TWIRL_MIN

var _vm_root: Node3D
var _flash: Node3D
var _flash_light: OmniLight3D
var _flash_left: float = 0.0
var _kick: float = 0.0
## 근접 명중 멈칫(히트스톱)이 남은 실제 시간. 무기 모델 자세만 멈춘다.
var _vm_freeze: float = 0.0
var _sway := Vector2.ZERO
var _anim_time: float = 0.0
## 스킬 「패리」 받아치기 자세의 정도(0~1). 자세가 열리면 빠르게 오르고 닫히면 천천히 내려온다.
var _parry_pose: float = 0.0
## 달리기 자세의 정도(0~1): 총은 가슴 앞에 비스듬히 들고, 근접 무기는 팔을 앞뒤로 힘차게 흔든다.
## 걷는 동안은 조금만 흔든다(_walk_pose). 보이는 것만 바꾼다.
var run_pose: float = 0.0
var _walk_pose: float = 0.0
## 한 손 근접 무기로 달릴 때 화면 왼쪽 아래에서 앞뒤로 흔들리는 빈 왼손(주먹)
var _free_hand: Node3D
## 손 모델을 만들 때의 외형(외형이 바뀌면 손·소매 색을 다시 만든다)
var _view_look: String = ""


func setup(p: Player) -> void:
	player = p
	p.landed.connect(_on_player_landed)
	_vm_root = Node3D.new()
	_vm_root.name = "ViewmodelRoot"
	add_child(_vm_root)
	_flash = ViewmodelFactory.build_muzzle_flash(Color(1.0, 0.8, 0.45))
	_flash_light = OmniLight3D.new()
	_flash_light.name = "MuzzleLight"
	_flash_light.light_energy = 0.0
	_flash_light.omni_range = 6.0
	_flash_light.shadow_enabled = false
	add_child(_flash_light)
	GameState.loadout_changed.connect(load_loadout)
	player.ammo.changed.connect(func() -> void: ammo_changed.emit())
	load_loadout()


## GameState의 든 무기를 반영한다. 총기별 탄창 상태는 교체해도 유지된다.
func load_loadout() -> void:
	primary_item = GameState.equipped_item(WeaponItem.Slot.PRIMARY)
	secondary_item = GameState.equipped_item(WeaponItem.Slot.SECONDARY)
	melee_item = GameState.equipped_item(WeaponItem.Slot.MELEE)
	primary = primary_item.gun_data()
	secondary = secondary_item.gun_data()
	melee = melee_item.melee_data()
	for it: WeaponItem in [primary_item, secondary_item]:
		var w := it.gun_data()
		if not _states.has(w.id):
			_states[w.id] = GunState.new(w)
		var st: GunState = _states[w.id]
		st.capacity = it.mag_capacity()
		st.mag = mini(st.mag, st.capacity)
	var keep := {primary.id: primary_item.rarity, secondary.id: secondary_item.rarity, melee.id: melee_item.rarity}
	var look := str(GameState.appearance.get("outfit", 0)) + "_" + str(GameState.appearance.get("accent", 0))
	var look_changed := look != _view_look
	_view_look = look
	if look_changed:
		_build_free_hand()
	for key in _views.keys():
		if look_changed or not keep.has(key) or int(_view_rarity.get(key, -1)) != int(keep[key]):
			_views[key].root.queue_free()
			_views.erase(key)
	for it: WeaponItem in [primary_item, secondary_item]:
		var w := it.gun_data()
		if not _views.has(w.id):
			var v := ViewmodelFactory.build_gun(w, it.rarity)
			_vm_root.add_child(v.root)
			_views[w.id] = v
			_view_rarity[w.id] = it.rarity
	if not _views.has(melee.id):
		var mv := ViewmodelFactory.build_melee(melee, melee_item.rarity)
		_vm_root.add_child(mv.root)
		_views[melee.id] = mv
		_view_rarity[melee.id] = melee_item.rarity
	_cancel_actions()
	_equip_left = _equip_time_for(current_slot)
	_refresh_views()
	weapon_changed.emit(current_slot)
	ammo_changed.emit()


# --- 조회 ---

## 지금 든 칸의 무기 한 자루
func current_item() -> WeaponItem:
	match current_slot:
		Slot.PRIMARY:
			return primary_item
		Slot.SECONDARY:
			return secondary_item
	return melee_item


## 총기 데이터에 해당하는 든 무기
func item_for_gun(data: WeaponData) -> WeaponItem:
	if primary_item and primary_item.base_id == data.id:
		return primary_item
	if secondary_item and secondary_item.base_id == data.id:
		return secondary_item
	return null


func current_gun() -> GunState:
	match current_slot:
		Slot.PRIMARY:
			return _states.get(primary.id)
		Slot.SECONDARY:
			return _states.get(secondary.id)
	return null


func gun_state_for(id: StringName) -> GunState:
	return _states.get(id)


func is_melee_equipped() -> bool:
	return current_slot == Slot.MELEE


func is_aiming() -> bool:
	return current_slot != Slot.MELEE and ads_blend > 0.5


func is_blocking() -> bool:
	return _block_started >= 0.0


func is_scoped() -> bool:
	var gun := current_gun()
	return gun != null and gun.data.scope and ads_blend > 0.9


## 화면 연출용 정조준 정도(0~1): 처음과 끝이 부드러운 곡선(총이 올라오고 시야가 좁아지는 움직임에 쓴다).
## 규칙(탄퍼짐·이동 속도)은 ads_blend를 그대로 쓴다.
func ads_ease() -> float:
	return smoothstep(0.0, 1.0, ads_blend)


## 조준경 화면이 덮이는 정도(0~1). 조준경이 있는 총만, 총을 거의 다 올렸을 때 짧게 넘어간다.
func scope_amount() -> float:
	var gun := current_gun()
	if gun == null or not gun.data.scope or current_slot == Slot.MELEE or _quick_left > 0.0:
		return 0.0
	return smoothstep(SCOPE_IN_FROM, 1.0, ads_blend)


func is_quick_meleeing() -> bool:
	return _quick_left > 0.0


func is_ready() -> bool:
	return _equip_left <= 0.0 and _lowered_left <= 0.0 and _quick_left <= 0.0


func blocks_sprint() -> bool:
	return ads_blend > 0.15 or is_blocking() or _melee_phase != MeleePhase.NONE or _quick_left > 0.0


func move_speed_multiplier() -> float:
	if current_slot == Slot.MELEE:
		if is_blocking():
			return melee.block_move_mult
		if _melee_phase == MeleePhase.WINDUP or _melee_phase == MeleePhase.RECOVERY:
			return 0.75
		return 1.0
	var gun := current_gun()
	return lerpf(1.0, gun.data.ads_move_mult, ads_blend)


func fov_multiplier() -> float:
	var gun := current_gun()
	if gun == null:
		return 1.0
	return lerpf(1.0, gun.data.ads_fov_mult, ads_ease())


## 현재 탄퍼짐(도). HUD 조준선이 쓴다.
func current_spread_deg() -> float:
	var gun := current_gun()
	if gun == null:
		return 0.0
	return gun.spread_deg(ads_blend, player.move_ratio(), not player.is_on_floor())


# --- 입력 ---

func _unhandled_input(event: InputEvent) -> void:
	# 퀴즈가 떠 있는 동안은 무기를 쓰지 않는다(1·2·3은 보기 고르기, 클릭은 보기 버튼). 땅속에 숨어 있을 때도.
	if player == null or not player.can_act() or player.is_answering_quiz() or player.is_burrowed():
		return
	if event.is_action_pressed(&"fire"):
		_trigger_held = true
		_trigger_fresh = true
	elif event.is_action_pressed(&"aim"):
		_aim_held = true
		if Settings.get_value(&"aim_toggle"):
			_aim_toggled = not _aim_toggled
	elif event.is_action_pressed(&"reload"):
		if is_melee_equipped():
			try_inspect()
		else:
			try_reload()
	elif event.is_action_pressed(&"weapon_1"):
		select_slot(Slot.PRIMARY)
	elif event.is_action_pressed(&"weapon_2"):
		select_slot(Slot.SECONDARY)
	elif event.is_action_pressed(&"weapon_3"):
		select_slot(Slot.MELEE)
	elif event.is_action_pressed(&"weapon_next"):
		cycle(1)
	elif event.is_action_pressed(&"weapon_prev"):
		cycle(-1)
	elif event.is_action_pressed(&"melee_quick"):
		try_quick_melee()


## 테스트·자동화용: 방아쇠를 당긴 것처럼 처리한다.
func press_trigger() -> void:
	_trigger_held = true
	_trigger_fresh = true


func release_trigger() -> void:
	_trigger_held = false


func set_aim_held(value: bool) -> void:
	_aim_held = value


func add_sway(relative: Vector2) -> void:
	_sway += relative


# --- 물리 프레임 ---

func _physics_process(delta: float) -> void:
	if player == null:
		return
	_clock += delta
	for state: GunState in _states.values():
		if state.tick(delta, player.ammo):
			_on_reload_done(state)
	_equip_left = maxf(0.0, _equip_left - delta)
	if _inspect_left > 0.0:
		_inspect_left = maxf(0.0, _inspect_left - delta)
		if not is_melee_equipped() or is_blocking() or _melee_phase != MeleePhase.NONE or _technique != Technique.NONE:
			_inspect_left = 0.0
	_lowered_left = maxf(0.0, _lowered_left - delta)
	_guard_broken_left = maxf(0.0, _guard_broken_left - delta)
	_update_aim(delta)
	if current_slot == Slot.MELEE:
		_update_melee(delta)
	else:
		_update_gun()
	_update_quick_melee(delta)
	_trigger_fresh = false
	# 버튼 해제는 처리 뒤에 확인한다. 한 프레임 안에 누르고 뗀 짧은 클릭도 한 번은 쏘게 된다.
	if _trigger_held and not Input.is_action_pressed(&"fire") and not _simulated_hold:
		_trigger_held = false
	if _aim_held and not Input.is_action_pressed(&"aim") and not _simulated_aim:
		_aim_held = false


## 자동화(테스트·스크린샷)용: 실제 버튼 없이 방아쇠를 누르고 있는 상태를 만든다.
func simulate_hold(value: bool) -> void:
	_simulated_hold = value
	if value:
		press_trigger()
	else:
		release_trigger()


func simulate_aim(value: bool) -> void:
	_simulated_aim = value
	_aim_held = value


func _update_aim(delta: float) -> void:
	var want := _aim_toggled if Settings.get_value(&"aim_toggle") else _aim_held
	# 조준·방어 입력은 달리기를 끊는다(서로 막아 둘 다 안 되는 상황 방지).
	if want and player.sprinting:
		player.cancel_sprint()
	var can := player.can_act() and is_ready() and not player.sprinting and _guard_broken_left <= 0.0
	if current_slot == Slot.MELEE:
		var block := want and can and melee.can_block and _melee_phase == MeleePhase.NONE
		if block and _block_started < 0.0:
			_block_started = _clock
		elif not block:
			_block_started = -1.0
		ads_blend = 0.0
		return
	var gun := current_gun()
	var aiming := want and can
	# 8지역 보스 「오류」가 정조준(조준경)을 훔쳐 갔으면 총은 겨누지 못한다(근접 방어는 위에서 그대로 된다).
	if aiming and player.stolen_buttons.is_blocked(StolenButtons.AIM):
		aiming = false
		player.on_stolen_press(StolenButtons.AIM)
	ads_blend = move_toward(ads_blend, 1.0 if aiming else 0.0, delta / maxf(gun.data.ads_time, 0.01))


# --- 총기 ---

func _update_gun() -> void:
	var gun := current_gun()
	if gun == null or not player.can_act() or not is_ready() or player.is_busy_healing():
		return
	var data := gun.data
	var wants := _trigger_held and (data.fire_mode == WeaponData.FireMode.AUTO or _trigger_fresh)
	if not wants:
		return
	# 8지역 보스 「오류」가 총 쏘기를 훔쳐 갔으면 총만 안 나간다(근접 휘두르기·빠른 근접은 그대로 된다).
	if player.stolen_buttons.is_blocked(StolenButtons.SHOOT):
		if _trigger_fresh:
			player.on_stolen_press(StolenButtons.SHOOT)
		return
	if gun.reloading:
		if gun.mag > 0 and _trigger_fresh:
			gun.cancel_reload()
		else:
			return
	if gun.can_fire():
		_fire(gun)
	elif _trigger_fresh:
		if gun.is_empty():
			Sfx.play(&"dry_fire")
			try_reload()
		elif gun.overheated:
			Sfx.play(&"dry_fire", -6.0)


func _fire(gun: GunState) -> void:
	var data := gun.data
	var spread := gun.spread_deg(ads_blend, player.move_ratio(), not player.is_on_floor())
	if not gun.fire():
		return
	player.cancel_sprint()
	var aim := player.get_aim_transform()
	var forward := -aim.basis.z
	var muzzle_pos := _muzzle_position(aim)
	for i in data.pellets:
		var dir := CombatQuery.spread_direction(forward, aim.basis, spread)
		if data.projectile:
			_fire_projectile(data, aim.origin, dir)
		else:
			_hitscan(data, aim.origin, dir, muzzle_pos)
	var item := item_for_gun(data)
	var recoil_mult := lerpf(1.0, 0.75, ads_blend) * GameState.progress.recoil_mult() * (item.recoil_mult() if item else 1.0)
	player.add_recoil(data.recoil_pitch_deg * recoil_mult,
		randf_range(-1.0, 1.0) * data.recoil_yaw_deg * recoil_mult,
		data.recoil_return_ratio, data.recoil_recovery)
	_kick = minf(_kick + 1.0, 1.6)
	# 화면 튐(보이는 것만): 반동이 센 총일수록 크게. 조준 방향은 위의 add_recoil만 바꾼다.
	player.camera_rig.gun_kick(data.recoil_pitch_deg * 0.9 + data.shake * 2.0, randf_range(-0.6, 0.6) * data.shake * 2.0)
	_show_flash(data)
	Sfx.play(data.sound, -2.0)
	player.camera_rig.add_trauma(data.shake)
	Hearing.emit(get_tree(), aim.origin, data.noise_radius, player, Hearing.Kind.GUNSHOT)
	if _clock - _last_bleed_shot >= BLEED_SHOT_INTERVAL:
		_last_bleed_shot = _clock
		player.apply_action_bleed()
	if gun.overheated:
		Sfx.play(&"overheat", -4.0)
		overheated.emit()
	ammo_changed.emit()
	fired.emit(data)
	if gun.is_empty():
		try_reload()


func _muzzle_position(aim: Transform3D) -> Vector3:
	var gun := current_gun()
	if gun and _views.has(gun.data.id):
		var m: Marker3D = _views[gun.data.id].muzzle
		if m.is_inside_tree():
			return m.global_position
	return aim.origin + (-aim.basis.z) * 0.6 + aim.basis.x * 0.15 - aim.basis.y * 0.1


func _gun_damage(data: WeaponData, distance: float, position: Vector3, dir: Vector3) -> DamageInfo:
	var mult := DamageMath.falloff(distance, data.falloff_start, data.falloff_end, data.falloff_min_mult)
	var item := item_for_gun(data)
	# 기교(능력치)가 총 피해를 올린다(근접의 근력과 같은 곡선, PlayerProgress.weapon_stat_mult).
	mult *= GameState.progress.gun_damage_mult()
	if item:
		mult *= item.damage_mult()
		var st: GunState = _states.get(data.id)
		# 「마지막 탄」: 탄창의 마지막 30%(방금 쏜 탄 포함)
		if item.has_perk(&"last_rounds") and st and not data.uses_heat and st.mag < int(ceil(st.capacity * 0.3)):
			mult *= 1.4
		if item.has_perk(&"one_eye") and ads_blend > 0.9:
			mult *= 1.3
	var info := DamageInfo.create(data.damage * mult, DamageInfo.Kind.GUN, player)
	info.stagger = data.stagger * (item.stagger_mult() if item else 1.0)
	info.armor_damage_mult = data.armor_damage_mult
	info.status_buildup = data.status_buildup()
	if item:
		_add_buildup(info, item.extra_buildup(), 1.0 / float(maxi(data.pellets, 1)))
		if item.has_perk(&"pack_breaker"):
			info.bonus_vs_staggered = 0.35
	info.hit_position = position
	info.direction = dir
	info.resonance_mult = 1.0 / float(maxi(data.pellets, 1))
	info.knockback = 0.0
	return info


func _hitscan(data: WeaponData, origin: Vector3, dir: Vector3, muzzle_pos: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var to := origin + dir * data.max_range
	var exclude: Array[RID] = [player.get_rid()]
	var seen := {}
	var pierce_left := data.pierce
	var end_point := to
	for i in 8:
		var q := PhysicsRayQueryParameters3D.create(origin, to, CombatLayers.PLAYER_ATTACK_MASK, exclude)
		q.collide_with_areas = true
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		var hb := hit.collider as Hurtbox
		if hb == null:
			end_point = hit.position
			CombatFx.impact(self, hit.position, Color(0.85, 0.8, 0.7), 0.045, 0.12)
			break
		exclude.append(hit.rid)
		if seen.has(hb.entity):
			continue
		seen[hb.entity] = true
		var result := hb.hit(_gun_damage(data, origin.distance_to(hit.position), hit.position, dir))
		handle_hit_result(result, item_for_gun(data))
		if pierce_left <= 0:
			end_point = hit.position
			break
		pierce_left -= 1
	if end_point == to:
		# 사거리(max_range) 끝까지 아무것도 못 맞혔다: 탄이 힘을 잃고 흩어진다(그보다 먼 것은 맞지 않는다).
		CombatFx.impact(self, to, Color(0.7, 0.7, 0.72, 0.5), 0.12, 0.35)
	var from := muzzle_pos
	if ads_blend > 0.5:
		# 정조준: 총구는 조준선 바로 아래라 예광선이 조준기 앞을 세로로 긋는 흰 선이 된다. 탄이 나가는 축 위의 먼 곳에서 시작한다.
		if origin.distance_to(end_point) <= ADS_TRACER_SKIP + 0.3:
			return
		from = origin + dir * ADS_TRACER_SKIP
	CombatFx.tracer(self, from, end_point, data.tracer_color)


func _fire_projectile(data: WeaponData, origin: Vector3, dir: Vector3) -> void:
	var p := Projectile.create(data.tracer_color, 0.055, 4.0)
	p.collision_mask = CombatLayers.PLAYER_ATTACK_MASK
	p.exclude = [player.get_rid()]
	p.gravity = data.projectile_gravity
	p.life = data.max_range / maxf(data.projectile_speed, 1.0)
	p.on_hit = func(hit: Dictionary) -> void: _on_projectile_hit(data, origin, dir, hit)
	p.launch(_world_root(), origin + dir * 0.5, dir * data.projectile_speed)


func _on_projectile_hit(data: WeaponData, origin: Vector3, dir: Vector3, hit: Dictionary) -> void:
	if not is_instance_valid(player):
		return
	var hb := hit.collider as Hurtbox
	if hb:
		handle_hit_result(hb.hit(_gun_damage(data, origin.distance_to(hit.position), hit.position, dir)), item_for_gun(data))
		CombatFx.impact(self, hit.position, data.tracer_color, 0.1, 0.15)
	else:
		CombatFx.impact(self, hit.position, data.tracer_color, 0.07, 0.15)


## 명중 결과를 공명·교전 상태·HUD 피드백에 반영한다. 스킬과 투사체도 이 함수를 쓴다.
## source는 맞힌 무기(스킬이면 null). 무기 특성(공명 각인·연쇄 약점·알뜰한 사냥꾼·도살자)을 여기서 적용한다.
func handle_hit_result(result: HitResult, source: WeaponItem = null) -> void:
	if result == null:
		return
	player.stats.add_resonance(DamageMath.resonance_for_hit(result) * GameState.progress.resonance_gain_mult())
	player.mark_combat()
	GameEvents.hit_confirmed.emit(result)
	if source:
		_apply_perks(result, source)


func _apply_perks(result: HitResult, item: WeaponItem) -> void:
	var weak := result.zone == Hurtbox.Zone.WEAK_POINT
	if weak and item.has_perk(&"resonant"):
		player.stats.add_resonance(3.0)
	if item.has_perk(&"chain_weak"):
		_weak_chain = _weak_chain + 1 if weak else 0
		if _weak_chain >= 3:
			_weak_chain = 0
			_resonance_burst(result.position, item)
	if result.killed:
		if item.has_perk(&"scavenger") and item.is_gun():
			var g := item.gun_data()
			player.ammo.add(g.ammo_type, maxi(1, int(ceil(item.mag_capacity() * 0.15))))
		if item.has_perk(&"butcher"):
			player.stats.heal(8.0)


## 「연쇄 약점」 공명 폭발: 맞힌 자리 둘레 3m
func _resonance_burst(center: Vector3, item: WeaponItem) -> void:
	CombatFx.impact(self, center, Color(0.45, 0.9, 1.0), 0.8, 0.35)
	Sfx.play_at(&"shock", center, 2.0)
	var space := get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = 3.0
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = shape
	sq.transform = Transform3D(Basis(), center)
	sq.collision_mask = CombatLayers.HURTBOX
	sq.collide_with_areas = true
	sq.collide_with_bodies = false
	var seen := {}
	for r in space.intersect_shape(sq, 32):
		var hb := r.collider as Hurtbox
		if hb == null or hb.entity == null or seen.has(hb.entity):
			continue
		seen[hb.entity] = true
		var info := DamageInfo.create(30.0 * item.damage_mult(), DamageInfo.Kind.EXPLOSION, player)
		info.ignore_zones = true
		info.stagger = 20.0
		info.hit_position = hb.global_position
		info.direction = (hb.global_position - center).normalized()
		handle_hit_result(hb.hit(info))


static func _add_buildup(info: DamageInfo, extra: Dictionary, scale: float) -> void:
	for k in extra:
		if float(extra[k]) > 0.0:
			info.status_buildup[k] = float(info.status_buildup.get(k, 0.0)) + float(extra[k]) * scale


## 근접 무기를 들고 가만히 있을 때 무기를 살펴본다(카람빗은 손가락 고리로 돌린다).
func try_inspect() -> bool:
	if not is_melee_equipped() or not player.can_act() or not is_ready() or is_blocking() \
			or _melee_phase != MeleePhase.NONE or _technique != Technique.NONE:
		return false
	_inspect_left = INSPECT_TIME
	Sfx.play(&"melee_swing", -14.0, 1.35)
	return true


func is_inspecting() -> bool:
	return _inspect_left > 0.0


func try_reload() -> bool:
	var gun := current_gun()
	if gun == null or not player.can_act() or not is_ready():
		return false
	var gi := item_for_gun(gun.data)
	gun.reload_speed = GameState.progress.reload_speed_mult() * (gi.reload_mult() if gi else 1.0)
	if not gun.start_reload(player.ammo):
		if not gun.data.uses_heat and gun.mag < gun.capacity \
				and player.ammo.get_count(gun.data.ammo_type) <= 0:
			GameEvents.notify("%s이(가) 없습니다." % AmmoInventory.type_name(gun.data.ammo_type),
				GameEvents.NoticeKind.WARNING)
		return false
	Sfx.play(&"reload_out", -4.0)
	reload_started.emit(gun.reload_total)
	return true


func _on_reload_done(gun: GunState) -> void:
	if gun == current_gun():
		Sfx.play(&"reload_in", -4.0)
	reload_finished.emit()
	ammo_changed.emit()


# --- 교체 ---

func select_slot(slot: int) -> void:
	if slot == current_slot or player == null or not player.can_act():
		return
	if _melee_phase != MeleePhase.NONE or _quick_left > 0.0:
		return
	_switch_to(slot)


func cycle(direction: int) -> void:
	select_slot(posmod(current_slot + direction, 3))


func _switch_to(slot: int) -> void:
	_cancel_actions()
	current_slot = slot
	_equip_left = _equip_time_for(slot)
	_refresh_views()
	Sfx.play(&"reload_out", -10.0)
	weapon_changed.emit(slot)
	ammo_changed.emit()


func _equip_time_for(slot: int) -> float:
	match slot:
		Slot.PRIMARY:
			return primary.equip_time
		Slot.SECONDARY:
			return secondary.equip_time
	return MELEE_EQUIP_TIME


func _cancel_actions() -> void:
	var gun := current_gun()
	if gun and gun.reloading:
		gun.cancel_reload()
	_block_started = -1.0
	_aim_toggled = false
	ads_blend = 0.0
	_melee_phase = MeleePhase.NONE
	_combo = 0
	_quick_left = 0.0
	_quick_hit_done = true
	_technique = Technique.NONE
	_inspect_left = 0.0
	_kstep = null
	_kstep_index = -1
	_hits_left = 0
	_queued_attack = false
	_twirl_left = 0.0
	_twirl_delay = 0.0


# --- 근접 ---

func _update_melee(delta: float) -> void:
	_combo_timer = maxf(0.0, _combo_timer - delta)
	if _technique != Technique.NONE:
		_update_technique(delta)
		return
	if _combo_timer <= 0.0 and _melee_phase == MeleePhase.NONE:
		_combo = 0
	match _melee_phase:
		MeleePhase.NONE:
			if _trigger_fresh:
				_begin_attack_input()
		MeleePhase.CHARGING:
			_melee_hold += delta
			if not _trigger_held:
				_start_melee_attack(false)
			elif _melee_hold >= melee.heavy_charge_time:
				_start_melee_attack(true)
		MeleePhase.WINDUP:
			_melee_timer -= delta
			_queue_attack_input()
			if _melee_timer <= 0.0:
				var step := _kstep
				_perform_melee_hit()
				_melee_phase = MeleePhase.RECOVERY
				_melee_timer = _recovery_time(_melee_heavy)
				_strike_elapsed = 0.0
				if step:
					# 연타: 첫 타 뒤 간격마다 한 번씩 더 찌른다. 회복은 마지막 연타 뒤부터 센다.
					_hits_left = step.hits - 1
					_hit_gap_left = _hit_gap(step)
					_melee_timer += _hit_gap(step) * float(_hits_left)
					if step.spin_recovery > 0.0:
						# 맞힌 순간의 칼끝을 잠깐 보여 준 뒤 회복 동안 고리로 돌린다.
						_twirl(step.spin_recovery, _melee_timer * 0.6, _melee_timer * 0.25)
				_recovery_total = _melee_timer
		MeleePhase.RECOVERY:
			_melee_timer -= delta
			_strike_elapsed += delta
			_queue_attack_input()
			if _hits_left > 0 and _kstep:
				_hit_gap_left -= delta
				if _hit_gap_left <= 0.0:
					_hits_left -= 1
					_hit_gap_left += _hit_gap(_kstep)
					Sfx.play(&"melee_swing", -6.0, _kstep.swing_pitch)
					_karambit_strike()
			if _melee_timer <= 0.0:
				_melee_phase = MeleePhase.NONE
				_combo_timer = COMBO_RESET
				_hits_left = 0
				if _queued_attack:
					_queued_attack = false
					_begin_attack_input()


## 공격 입력을 받아 시작한다: 상황 기술(돌진·낙하·질주)이 먼저이고, 아니면 버튼을 얼마나 누르는지 본다(짧게 약공격, 길게 강공격).
func _begin_attack_input() -> void:
	if not player.can_act() or not is_ready() or _guard_broken_left > 0.0 \
			or player.is_busy_healing() or is_blocking():
		return
	if _try_technique():
		return
	_melee_phase = MeleePhase.CHARGING
	_melee_hold = 0.0


## 갈고리 단검: 공격 도중에 누른 버튼은 기억해 두었다가 이 공격이 끝나는 대로 다음 단계를 낸다.
func _queue_attack_input() -> void:
	if _trigger_fresh and melee.karambit_combo:
		_queued_attack = true


func _hit_gap(step: KarambitCombo.Step) -> float:
	return step.gap / _melee_speed()


func _start_melee_attack(heavy: bool) -> void:
	if heavy and not player.stats.use_stamina(melee.heavy_stamina):
		heavy = false
	if not heavy:
		player.stats.drain_stamina(melee.light_stamina)
		_combo += 1
	_melee_heavy = heavy
	_kstep = null
	_kstep_index = -1
	_hits_left = 0
	if melee.karambit_combo:
		_kstep_index = -1 if heavy else posmod(_combo - 1, KarambitCombo.count())
		_kstep = KarambitCombo.heavy() if heavy else KarambitCombo.step(_kstep_index)
	_melee_phase = MeleePhase.WINDUP
	_melee_timer = _windup_time(heavy)
	_anim_time = 0.0
	player.cancel_sprint()
	player.apply_action_bleed()
	if _kstep:
		Sfx.play(&"melee_swing", 0.0 if heavy else -3.0, _kstep.swing_pitch)
		if _kstep.spin_windup > 0.0:
			# 찌르기 직전에 손가락 고리로 칼을 휙 돌린다.
			_twirl(_kstep.spin_windup, _melee_timer)
	else:
		Sfx.play(&"melee_swing", 0.0 if heavy else -3.0, 0.85 if heavy else 1.0)


func _perform_melee_hit() -> void:
	if _kstep:
		_karambit_strike()
		if _kstep.move == KarambitCombo.Move.UPPERCUT and not _melee_heavy:
			_combo = 0
		return
	var finisher := not _melee_heavy and _combo >= 3
	var damage := melee.heavy_damage if _melee_heavy else melee.light_damage
	var stagger := melee.heavy_stagger if _melee_heavy else melee.light_stagger
	if finisher:
		damage *= melee.combo_finisher_mult
		stagger *= 1.5
		_combo = 0
	var bleed := melee.heavy_bleed_buildup if _melee_heavy else melee.bleed_buildup
	if _melee_heavy and melee.spin_heavy:
		# 쌍검 강공격: 몸을 돌려 주위를 모두 벤다.
		var center := player.global_position + Vector3.UP * 1.0
		CombatFx.ring(self, player.global_position + Vector3.UP * 0.6, melee.reach + 0.3, Color(0.75, 0.9, 1.0), 0.3)
		Sfx.play(&"spin_slash", -2.0)
		melee_area(center, melee.reach + 0.3, damage, stagger, bleed, true)
		return
	melee_strike(damage, stagger, bleed, _melee_heavy, melee.reach, melee.hit_radius)


## 갈고리 단검 콤보 한 타: 단계마다 피해·경직·출혈·사거리·띄우기·소리·흔들림이 다르다. 강공격(올려 베기)은 강공격 값을 쓴다.
func _karambit_strike() -> int:
	var s := _kstep
	var damage := melee.heavy_damage if _melee_heavy else melee.light_damage * s.damage
	var stagger := melee.heavy_stagger if _melee_heavy else melee.light_stagger * s.stagger
	var bleed := melee.heavy_bleed_buildup if _melee_heavy else melee.bleed_buildup * s.bleed
	return melee_strike(damage, stagger, bleed, s.heavy, melee.reach * s.reach, melee.hit_radius * s.radius,
		s.launch, s.shake, s.hit_sound, s.hit_pitch, s.knockback)


## 지금 내는 갈고리 단검 콤보 단계 번호(0부터, 강공격·다른 무기·공격 중이 아니면 -1)
func karambit_step_index() -> int:
	return _kstep_index if _kstep != null and _melee_phase != MeleePhase.NONE else -1


## 지금 내는 갈고리 단검 동작 이름(공격 중이 아니면 "")
func karambit_move_name() -> String:
	return _kstep.name if _kstep != null and _melee_phase != MeleePhase.NONE else ""


## 근접 판정. 조준선이 향한 부위를 우선하고, 전방을 휩쓸어 여러 적을 맞힐 수 있다. 맞힌 수를 돌려준다.
## launch: 띄우는 속도(어퍼컷), shake: 맞혔을 때 화면 흔들림(음수면 기본), hit_sound·hit_pitch: 맞힌 소리,
## knockback: 밀어내는 속도(음수면 기본: 강공격 4, 약공격 1.5)
func melee_strike(damage: float, stagger: float, bleed: float, heavy: bool, reach: float, radius: float,
		launch: float = 0.0, shake: float = -1.0, hit_sound: StringName = &"melee_hit", hit_pitch: float = 1.0,
		knockback: float = -1.0) -> int:
	var aim := player.get_aim_transform()
	var origin := aim.origin
	var fwd := -aim.basis.z
	var space := get_world_3d().direct_space_state
	var targets := {}
	var q := PhysicsRayQueryParameters3D.create(origin, origin + fwd * reach,
		CombatLayers.PLAYER_ATTACK_MASK, [player.get_rid()])
	q.collide_with_areas = true
	var ray_hit := space.intersect_ray(q)
	if not ray_hit.is_empty() and ray_hit.collider is Hurtbox:
		var hb: Hurtbox = ray_hit.collider
		if hb.entity:
			targets[hb.entity] = hb
	var shape := SphereShape3D.new()
	shape.radius = radius + reach * 0.25
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = shape
	sq.transform = Transform3D(Basis(), origin + fwd * (reach * 0.55))
	sq.collision_mask = CombatLayers.HURTBOX
	sq.collide_with_areas = true
	sq.collide_with_bodies = false
	var candidates := {}
	for r in space.intersect_shape(sq, 32):
		var hb := r.collider as Hurtbox
		if hb == null or hb.entity == null or targets.has(hb.entity):
			continue
		if not CombatQuery.has_line_of_sight(get_world_3d(), origin, hb.global_position):
			continue
		# 휩쓸기로는 약점을 고르지 않는다. 약점은 조준해서 맞혀야 한다.
		var prev: Hurtbox = candidates.get(hb.entity)
		if prev == null or (prev.zone == Hurtbox.Zone.WEAK_POINT and hb.zone != Hurtbox.Zone.WEAK_POINT):
			candidates[hb.entity] = hb
	for e in candidates:
		targets[e] = candidates[e]
	var hits := 0
	var status_buildup := StatusEffects.buildup_from(0.0, 0.0, 0.0, bleed)
	if not targets.is_empty() and player.consume_counter():
		damage *= COUNTER_DAMAGE_MULT * (melee_item.counter_mult() if melee_item else 1.0)
		stagger *= 2.0
		heavy = true
		technique_used.emit("반격")
	for entity in targets:
		var hb: Hurtbox = targets[entity]
		var info := DamageInfo.create(damage * GameState.progress.melee_damage_mult() * _melee_damage_mult(),
			DamageInfo.Kind.MELEE, player)
		info.stagger = stagger * (melee_item.stagger_mult() if melee_item else 1.0)
		info.armor_damage_mult = melee.armor_damage_mult
		info.status_buildup = status_buildup.duplicate()
		if melee_item:
			_add_buildup(info, melee_item.extra_buildup(), 1.0)
		info.heavy = heavy
		info.hit_position = hb.global_position
		info.direction = fwd
		info.knockback = knockback if knockback >= 0.0 else (4.0 if heavy else 1.5)
		info.launch = launch
		var result := hb.hit(info)
		if result:
			hits += 1
			handle_hit_result(result, melee_item)
	if hits > 0:
		Sfx.play(hit_sound, 0.0 if heavy else -2.0, hit_pitch)
		player.camera_rig.add_trauma(shake if shake >= 0.0 else (0.3 if heavy else 0.12))
		Hearing.emit(get_tree(), origin, 10.0, player, Hearing.Kind.IMPACT)
		_hitstop(0.07 if heavy else 0.035)
	return hits


func _melee_damage_mult() -> float:
	return melee_item.damage_mult() if melee_item else 1.0


func _melee_speed() -> float:
	return melee_item.melee_speed_mult() if melee_item else 1.0


func _windup_time(heavy: bool) -> float:
	if heavy:
		return melee.heavy_windup / _melee_speed()
	var mult := _kstep.windup if _kstep else 1.0
	return melee.light_windup * mult / _melee_speed()


func _recovery_time(heavy: bool) -> float:
	if heavy:
		return melee.heavy_recovery / _melee_speed()
	var mult := _kstep.recovery if _kstep else 1.0
	return melee.light_recovery * mult / _melee_speed()


## 근접 명중의 멈칫(히트스톱): 손에 든 무기 모델만 duration초(실제 시간) 그 자리에 멈춘다.
## 맞은 적의 동작 멈칫은 HitFeel이 Enemy.hit_react로 따로 건다. 게임 전체 시간(Engine.time_scale)은 건드리지 않아
## 판정·타이머·다른 플레이어(멀티플레이)에 영향이 없다(예전에는 강공격 때 게임 전체를 0.08배로 늦췄다).
func _hitstop(duration: float) -> void:
	_vm_freeze = maxf(_vm_freeze, duration)


## 한 점을 중심으로 둘레를 모두 치는 근접 판정(회전 베기, 낙하 베기). 맞힌 수를 돌려준다.
func melee_area(center: Vector3, radius: float, damage: float, stagger: float, bleed: float, heavy: bool) -> int:
	var space := get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = radius
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = shape
	sq.transform = Transform3D(Basis(), center)
	sq.collision_mask = CombatLayers.HURTBOX
	sq.collide_with_areas = true
	sq.collide_with_bodies = false
	var targets := {}
	for r in space.intersect_shape(sq, 48):
		var hb := r.collider as Hurtbox
		if hb == null or hb.entity == null:
			continue
		if not CombatQuery.has_line_of_sight(get_world_3d(), center, hb.global_position):
			continue
		var prev: Hurtbox = targets.get(hb.entity)
		if prev == null or (prev.zone == Hurtbox.Zone.WEAK_POINT and hb.zone != Hurtbox.Zone.WEAK_POINT):
			targets[hb.entity] = hb
	if not targets.is_empty() and player.consume_counter():
		damage *= COUNTER_DAMAGE_MULT * (melee_item.counter_mult() if melee_item else 1.0)
		stagger *= 2.0
		technique_used.emit("반격")
	var hits := 0
	var status_buildup := StatusEffects.buildup_from(0.0, 0.0, 0.0, bleed)
	for entity in targets:
		var hb: Hurtbox = targets[entity]
		var dir := hb.global_position - center
		dir.y = 0.0
		var info := DamageInfo.create(damage * GameState.progress.melee_damage_mult() * _melee_damage_mult(),
			DamageInfo.Kind.MELEE, player)
		info.stagger = stagger * (melee_item.stagger_mult() if melee_item else 1.0)
		info.armor_damage_mult = melee.armor_damage_mult
		info.status_buildup = status_buildup.duplicate()
		if melee_item:
			_add_buildup(info, melee_item.extra_buildup(), 1.0)
		info.heavy = heavy
		info.hit_position = hb.global_position
		info.direction = dir.normalized() if dir.length_squared() > 0.001 else -player.look_basis().z
		info.knockback = 5.0 if heavy else 2.0
		var result := hb.hit(info)
		if result:
			hits += 1
			handle_hit_result(result, melee_item)
	if hits > 0:
		Sfx.play(&"melee_hit", 0.0)
		player.camera_rig.add_trauma(0.3)
		Hearing.emit(get_tree(), center, 12.0, player, Hearing.Kind.IMPACT)
		_hitstop(0.06 if heavy else 0.035)
	return hits


# --- 근접 기술 ---

## 상황에 맞는 기술을 쓴다: 회피 중·직후 → 돌진 베기, 높은 곳에서 떨어지는 중 → 낙하 베기, 달리기·미끄러지기 중 → 질주 찌르기.
func _try_technique() -> bool:
	if current_slot != Slot.MELEE:
		return false
	var p := player
	if p.time_since_dodge() <= Player.DODGE_TIME + DASH_INPUT_GRACE:
		return _start_technique(Technique.DASH)
	if not p.is_on_floor() and p.velocity.y < 2.0 and p.height_above_ground() > PLUNGE_MIN_HEIGHT:
		return _start_technique(Technique.PLUNGE)
	if p.sprinting or p.is_sliding():
		return _start_technique(Technique.THRUST)
	return false


func _start_technique(t: int) -> bool:
	if not player.stats.use_stamina(TECHNIQUE_COSTS[t]):
		return false
	_technique = t
	_tech_elapsed = 0.0
	_tech_hit_done = false
	_anim_time = 0.0
	var fwd := -player.look_basis().z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
	match t:
		Technique.DASH:
			player.start_forced_motion(fwd * 15.0, 0.2, 0.12)
			_tech_left = 0.55
		Technique.PLUNGE:
			player.velocity = Vector3(player.velocity.x * 0.3, -24.0, player.velocity.z * 0.3)
			_tech_left = 3.0
		Technique.THRUST:
			player.start_forced_motion(fwd * 9.5, 0.18, 0.0)
			_tech_left = 0.5
	player.cancel_sprint(0.4)
	player.apply_action_bleed()
	Sfx.play(&"technique", -3.0)
	Sfx.play(&"melee_swing", 0.0, 0.9)
	technique_used.emit(TECHNIQUE_NAMES[t])
	return true


func _update_technique(delta: float) -> void:
	_tech_elapsed += delta
	_tech_left -= delta
	match _technique:
		Technique.DASH:
			if not _tech_hit_done and _tech_elapsed >= 0.12:
				_tech_hit_done = true
				melee_strike(melee.light_damage * 1.8 + melee.heavy_damage * 0.3, melee.heavy_stagger * 0.8,
					melee.bleed_buildup, true, melee.reach + 0.9, melee.hit_radius + 0.35)
		Technique.THRUST:
			if not _tech_hit_done and _tech_elapsed >= 0.08:
				_tech_hit_done = true
				melee_strike(melee.light_damage * 1.5, melee.light_stagger * 2.0, melee.bleed_buildup * 1.5,
					false, melee.reach + 1.4, melee.hit_radius * 0.7)
	if _tech_left <= 0.0:
		_technique = Technique.NONE
		_melee_phase = MeleePhase.NONE
		_combo_timer = COMBO_RESET


func _on_player_landed(fall_speed: float) -> void:
	if _technique != Technique.PLUNGE or _tech_hit_done:
		return
	_tech_hit_done = true
	_tech_left = 0.35
	var center := player.global_position + Vector3.UP * 0.6
	CombatFx.ring(self, player.global_position + Vector3.UP * 0.05, PLUNGE_RADIUS, Color(0.95, 0.85, 0.5), 0.4)
	Sfx.play(&"plunge_impact", 0.0)
	player.camera_rig.add_trauma(0.45)
	melee_area(center, PLUNGE_RADIUS, melee.heavy_damage * 1.1 + fall_speed * 1.5, melee.heavy_stagger * 1.2,
		melee.heavy_bleed_buildup * 0.5, true)


func is_using_technique() -> bool:
	return _technique != Technique.NONE


## 적 공격을 막는다(앞쪽 70도 안). 결과: {} 또는 { blocked, reduction, stamina_per_damage }
## 막기는 피해를 줄일 뿐이다: 예전의 「막기 시작 직후 패링」은 없앴고, 받아치기는 스킬 「패리」가 맡는다(사장님 결정).
## 가벼운 공격(info.parryable)은 block_reduction만큼, 강한 공격은 unparryable_block_reduction만큼 줄인다.
func try_block(info: DamageInfo, source_position: Vector3) -> Dictionary:
	if current_slot != Slot.MELEE or not is_blocking() or not melee.can_block:
		return {}
	var fwd := -player.look_basis().z
	fwd.y = 0.0
	var to_source := source_position - player.global_position
	to_source.y = 0.0
	if fwd.length_squared() > 0.0001 and to_source.length_squared() > 0.0001:
		if fwd.normalized().dot(to_source.normalized()) < cos(deg_to_rad(70.0)):
			return {}
	var reduction := melee.block_reduction if info.parryable else melee.unparryable_block_reduction
	return {"blocked": true, "reduction": reduction,
		"stamina_per_damage": melee.block_stamina_per_damage * GameState.progress.guard_cost_mult()}


func guard_break() -> void:
	_guard_broken_left = GUARD_BREAK_TIME
	_block_started = -1.0
	GameEvents.notify("방어가 무너졌습니다.", GameEvents.NoticeKind.WARNING)
	guard_broken.emit()


func try_quick_melee() -> void:
	if player == null or not player.can_act() or _quick_left > 0.0 or not is_ready() \
			or _melee_phase != MeleePhase.NONE or player.is_busy_healing():
		return
	if current_slot == Slot.MELEE:
		_start_melee_attack(false)
		return
	var gun := current_gun()
	if gun and gun.reloading:
		gun.cancel_reload()
	_quick_left = melee.quick_time
	_quick_hit_done = false
	_anim_time = 0.0
	ads_blend = 0.0
	player.cancel_sprint()
	player.apply_action_bleed()
	Sfx.play(&"melee_swing", -3.0)
	_refresh_views()


func _update_quick_melee(delta: float) -> void:
	if _quick_left <= 0.0:
		return
	_quick_left -= delta
	if not _quick_hit_done and melee.quick_time - _quick_left >= QUICK_MELEE_HIT_TIME:
		_quick_hit_done = true
		melee_strike(melee.quick_damage, melee.quick_stagger, melee.bleed_buildup * 0.5, false,
			melee.reach * 0.9, melee.hit_radius)
	if _quick_left <= 0.0:
		_quick_left = 0.0
		_refresh_views()


# --- 외부 사건 ---

func on_consumable_used(duration: float) -> void:
	var gun := current_gun()
	if gun and gun.reloading:
		gun.cancel_reload()
	_lowered_left = maxf(_lowered_left, duration)
	ads_blend = 0.0
	_block_started = -1.0


func on_owner_died() -> void:
	_cancel_actions()
	if _vm_root:
		_vm_root.visible = false
	_trigger_held = false
	_aim_held = false
	_simulated_hold = false
	_simulated_aim = false


func on_respawn() -> void:
	_cancel_actions()
	if _vm_root:
		_vm_root.visible = true
	for state: GunState in _states.values():
		state.heat = 0.0
		state.overheated = false
		state.bloom = 0.0
	_equip_left = _equip_time_for(current_slot)
	ammo_changed.emit()


## 거점 휴식: 모든 총기의 탄창을 채우고 과열을 식힌다.
func on_rest() -> void:
	for state: GunState in _states.values():
		state.cancel_reload()
		state.heat = 0.0
		state.overheated = false
		if not state.data.uses_heat:
			state.mag = state.capacity
	ammo_changed.emit()


# --- 화면 표시 ---

func _world_root() -> Node:
	var tree := get_tree()
	return tree.current_scene if tree.current_scene else tree.root


func _refresh_views() -> void:
	var show_key: StringName = melee.id
	if current_slot == Slot.PRIMARY:
		show_key = primary.id
	elif current_slot == Slot.SECONDARY:
		show_key = secondary.id
	if _quick_left > 0.0:
		show_key = melee.id
	for key in _views:
		_views[key].root.visible = key == show_key
	var gun := current_gun()
	if gun and _views.has(gun.data.id):
		var muzzle: Marker3D = _views[gun.data.id].muzzle
		if _flash.get_parent() != muzzle:
			if _flash.get_parent():
				_flash.get_parent().remove_child(_flash)
			muzzle.add_child(_flash)
	_flash.visible = false


func _show_flash(data: WeaponData) -> void:
	var strength := float(Settings.get_value(&"muzzle_flash"))
	if strength <= 0.01:
		return
	_flash_left = FLASH_TIME
	_flash.visible = true
	# 정조준 중에는 불꽃이 가늠쇠 바로 앞에서 터지므로 작게(조준점이 가려지지 않게).
	_flash.scale = Vector3.ONE * lerpf(0.6, 1.2, strength) * (1.4 if data.pellets > 1 else 1.0) * lerpf(1.0, 0.5, ads_blend)
	_flash.rotation.z = randf() * TAU
	for child in _flash.get_children():
		var mat: ShaderMaterial = child.material_override
		mat.set_shader_parameter("color", data.tracer_color)
		mat.set_shader_parameter("intensity", strength)
	_flash_light.global_position = _flash.global_position
	_flash_light.light_color = data.tracer_color
	_flash_light.light_energy = 2.5 * strength


func _process(delta: float) -> void:
	if player == null or _vm_root == null:
		return
	_anim_time += delta
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_flash.visible = false
			_flash_light.light_energy = 0.0
	if _vm_freeze > 0.0:
		_vm_freeze -= delta
		return
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-12.0 * delta))
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta))
	_update_run_pose(delta)
	var pos := HIP_POSITION
	var rot := Vector3.ZERO
	# 총기: 지향 자세 → 정조준 자세(모델의 조준기 소켓에서 계산)를 섞은 바탕 자세. pos·rot는 그 위에 얹는 움직임이다.
	var base := Transform3D.IDENTITY
	# 정조준 정도(0~1). 정조준할수록 조준선을 벗어나게 하는 흔들림을 줄이고, 남는 움직임은 조준 축을 따르게 한다.
	var aim_w := 0.0
	var gun := current_gun()
	if _quick_left > 0.0:
		var t := 1.0 - _quick_left / maxf(melee.quick_time, 0.01)
		pos = MELEE_POSITION + Vector3(-0.1 * sin(t * PI), 0.08 * sin(t * PI), -0.1 * sin(t * PI))
		rot = Vector3(-60.0, lerpf(30.0, -40.0, t), lerpf(-40.0, 60.0, t))
	elif current_slot == Slot.MELEE and melee.dual:
		pos = TWIN_POSITION
		_animate_twin(delta)
	elif current_slot == Slot.MELEE and _technique != Technique.NONE:
		pos = MELEE_POSITION
		var t := clampf(_tech_elapsed / 0.2, 0.0, 1.0)
		match _technique:
			Technique.PLUNGE:
				rot = Vector3(lerpf(30.0, -95.0, 1.0 if _tech_hit_done else t * 0.4), 5.0, -10.0)
			_:
				rot = Vector3(lerpf(-40.0, -88.0, t), 0.0, -10.0)
				pos += Vector3(-0.12, 0.08, -0.12 * t)
	elif current_slot == Slot.MELEE:
		var mview: Dictionary = _views.get(melee.id, {})
		pos = mview.get("rest_pos", MELEE_POSITION)
		rot = mview.get("rest_rot", MELEE_REST_ROT)
		var melee_run := _run_offset(false)
		pos += melee_run[0] as Vector3
		rot += melee_run[1] as Vector3
		if _inspect_left > 0.0:
			# 살펴보기: 화면 가운데 쪽으로 조금 들어 날 옆면을 보인다(카람빗은 고리로 돌린다).
			var ins := sin((1.0 - _inspect_left / INSPECT_TIME) * PI)
			pos += Vector3(-0.06, 0.04, 0.02) * ins
			rot += (Vector3(4.0, -8.0, 12.0) if mview.has("spin") else Vector3(10.0, 65.0, 30.0)) * ins
		if is_blocking():
			pos = mview.get("block_pos", MELEE_BLOCK_POS)
			rot = mview.get("block_rot", MELEE_BLOCK_ROT)
		if melee.karambit_combo:
			var off := _karambit_offset()
			pos += off[0] as Vector3
			rot += off[1] as Vector3
			if _twirl_left > 0.0 and _twirl_delay <= 0.0:
				# 칼을 돌리는 동안 손을 살짝 들고 손목을 세워, 고리로 도는 칼이 화면 안에서 보이게 한다.
				var lift := sin((1.0 - _twirl_left / maxf(_twirl_total, 0.01)) * PI)
				pos += Vector3(-0.03, 0.06, -0.02) * lift
				rot += Vector3(-8.0, 0.0, 12.0) * lift
		else:
			match _melee_phase:
				MeleePhase.CHARGING:
					var c := clampf(_melee_hold / maxf(melee.heavy_charge_time, 0.01), 0.0, 1.0)
					rot += Vector3(25.0 * c, 0.0, -20.0 * c)
					pos += Vector3(0.05 * c, 0.05 * c, 0.05 * c)
				MeleePhase.WINDUP:
					var w := 1.0 - _melee_timer / maxf(_windup_time(_melee_heavy), 0.01)
					if _melee_heavy:
						rot += Vector3(lerpf(30.0, -70.0, w), 0.0, 0.0)
					else:
						rot += Vector3(0.0, lerpf(25.0, -35.0, w), lerpf(-30.0, 55.0, w))
						if _combo % 2 == 0:
							rot.y = -rot.y
							rot.z = -rot.z + 40.0
				MeleePhase.RECOVERY:
					var r := _melee_timer / maxf(_recovery_time(_melee_heavy), 0.01)
					rot += Vector3(-40.0 * r if _melee_heavy else 0.0, -30.0 * r, 50.0 * r)
	elif gun:
		var view: Dictionary = _views.get(gun.data.id, {})
		var hip := Transform3D(Basis.IDENTITY, HIP_POSITION)
		var ads_pose: Transform3D = view.get("ads_pose", hip)
		# 총을 눈앞 가운데로 끌어올린다: 처음과 끝이 부드러운 곡선으로 옮기고, 도중에는 살짝 기울였다가 조준선에 붙인다.
		var e := ads_ease()
		base = hip.interpolate_with(ads_pose, e)
		pos = Vector3.ZERO
		var raise := sin(e * PI)
		pos += ADS_RAISE_DIP * raise
		rot += Vector3(ADS_RAISE_PITCH, 0.0, ADS_RAISE_ROLL) * raise
		aim_w = ads_blend
		if gun.reloading:
			var p := gun.reload_progress()
			var dip := sin(p * PI)
			pos += Vector3(0.0, -0.08 * dip, 0.0)
			rot += Vector3(-15.0 * dip, 0.0, 25.0 * dip)
		if gun.overheated:
			rot += Vector3(-10.0, 0.0, 10.0)
		var gun_run := _run_offset(true)
		pos += gun_run[0] as Vector3
		rot += gun_run[1] as Vector3
		var scope := scope_amount()
		if scope > 0.0:
			# 조준경에 눈을 대면 조준경 화면이 덮이고, 모델은 그 사이 화면 밖으로 내려 둔다.
			base = base.interpolate_with(Transform3D(Basis.IDENTITY, SCOPED_POSITION), smoothstep(0.4, 1.0, scope))
	# 패리(받아치기 자세): 들고 있는 무기를 비스듬히 앞으로 홱 들어 공격을 쳐 내는 몸짓.
	_update_free_hand(delta)
	var parrying := player.is_parrying()
	_parry_pose = move_toward(_parry_pose, 1.0 if parrying else 0.0, delta * (16.0 if parrying else 3.5))
	if _parry_pose > 0.0:
		var k := smoothstep(0.0, 1.0, _parry_pose)
		if current_slot == Slot.MELEE and melee.dual:
			# 쌍검: 두 날을 함께 앞으로 들어 올려 막아 낸다(화면 가운데를 가리지 않게 작게).
			pos += Vector3(0.0, 0.05, -0.06) * k
			rot += Vector3(16.0, 0.0, 0.0) * k
		elif current_slot == Slot.MELEE:
			pos += Vector3(-0.06, 0.08, -0.06) * k
			rot += Vector3(15.0, -15.0, 40.0) * k
		else:
			pos += Vector3(-0.07, 0.07, 0.05) * k
			rot += Vector3(18.0, 10.0, 38.0) * k
		aim_w *= 1.0 - k
	if _equip_left > 0.0 or _lowered_left > 0.0 or _guard_broken_left > 0.0:
		pos += Vector3(0.0, -0.25, 0.0)
		rot += Vector3(-30.0, 0.0, 0.0)
	# 마우스를 따라 늦게 따라오는 흔들림과 반동의 들림: 정조준하면 사라진다(조준선이 화면 정중앙을 벗어나지 않게).
	var loose := 1.0 - aim_w
	pos += Vector3(-_sway.x, _sway.y, 0.0) * 0.0004 * loose
	rot += Vector3(_sway.y * 0.02, _sway.x * 0.02, 0.0) * loose
	rot.x += 6.5 * _kick * loose
	pos.y += 0.012 * _kick * loose
	# 반동으로 뒤로 밀리는 움직임은 카메라 정면 축을 따르므로 정조준 중에도 그대로 둔다.
	pos.z += 0.06 * _kick
	var target := Transform3D(Basis.from_euler(rot * (PI / 180.0)) * base.basis, base.origin + pos)
	# 정조준 중의 흔들림: 조준 축(화면 정중앙을 지나는 카메라 정면 축)을 중심으로 살짝 기울기만 한다.
	if aim_w > 0.0:
		var roll := deg_to_rad(clampf(-_sway.x * 0.03, -3.0, 3.0)) * aim_w
		target = Transform3D(Basis(Vector3.FORWARD, roll), Vector3.ZERO) * target
	var follow := 22.0
	if current_slot == Slot.MELEE and melee.karambit_combo \
			and (_melee_phase == MeleePhase.WINDUP or _melee_phase == MeleePhase.RECOVERY):
		follow = KARAMBIT_FOLLOW
	_vm_root.transform = _vm_root.transform.interpolate_with(target, 1.0 - exp(-follow * delta))
	_update_twirl(delta)
	_spin_melee()


## 카람빗: 꺼낼 때 한 바퀴, 살펴볼 때 두 바퀴 손가락 고리를 축으로 칼을 돌린다(손은 그대로).
func _spin_melee() -> void:
	var view: Dictionary = _views.get(melee.id, {}) if melee else {}
	var spin: Node3D = view.get("spin")
	if spin == null:
		return
	var turns := 0.0
	if current_slot == Slot.MELEE and _quick_left <= 0.0:
		if _equip_left > 0.0:
			turns = EQUIP_SPINS * _ease_spin(1.0 - _equip_left / MELEE_EQUIP_TIME)
		elif _inspect_left > 0.0:
			turns = INSPECT_SPINS * _ease_spin(1.0 - _inspect_left / INSPECT_TIME)
		elif _twirl_left > 0.0 and _twirl_delay <= 0.0:
			turns = _twirl_turns * _ease_spin(1.0 - _twirl_left / maxf(_twirl_total, 0.01))
	spin.rotation.z = -TAU * turns


## 갈고리 단검: 손가락 고리로 칼을 turns바퀴 duration초 동안 돌린다(공격 사이사이·찌르기 직전·대기 잔동작).
## delay초 뒤에 돌기 시작한다.
func _twirl(turns: float, duration: float, delay: float = 0.0) -> void:
	_twirl_turns = turns
	_twirl_total = maxf(duration, 0.05)
	_twirl_left = _twirl_total
	_twirl_delay = delay
	if delay <= 0.0:
		Sfx.play(&"blade_twirl", -10.0, randf_range(0.95, 1.1))


func is_twirling() -> bool:
	return _twirl_left > 0.0


## 칼 돌리기 시간을 흘리고, 갈고리 단검을 들고 가만히 있으면 가끔 한 바퀴 돌린다.
func _update_twirl(delta: float) -> void:
	if _twirl_delay > 0.0:
		_twirl_delay -= delta
		if _twirl_delay <= 0.0:
			Sfx.play(&"blade_twirl", -10.0, randf_range(0.95, 1.1))
		return
	_twirl_left = maxf(0.0, _twirl_left - delta)
	if current_slot != Slot.MELEE or not melee.karambit_combo or _twirl_left > 0.0:
		return
	if _melee_phase != MeleePhase.NONE or is_blocking() or _inspect_left > 0.0 or _equip_left > 0.0 \
			or _technique != Technique.NONE or _quick_left > 0.0 or _guard_broken_left > 0.0:
		_idle_twirl_in = maxf(_idle_twirl_in, 1.0)
		return
	_idle_twirl_in -= delta
	if _idle_twirl_in <= 0.0:
		_idle_twirl_in = randf_range(IDLE_TWIRL_MIN, IDLE_TWIRL_MAX)
		_twirl(1.0, IDLE_TWIRL_TIME)


## 갈고리 단검 콤보의 1인칭 움직임(기본 자세에 더할 [위치, 회전]).
## 준비 동안 앞 절반은 당겨 모으고 뒤 절반에 내지르며, 회복 동안 잠깐 버텼다가 돌아온다.
## 회전 연타는 첫 타 뒤 간격마다 다시 내질렀다 당긴다. 버튼을 모으는 동안(강공격)은 어퍼컷 준비 자세로 낮게 웅크린다.
func _karambit_offset() -> Array:
	var none := [Vector3.ZERO, Vector3.ZERO]
	if _melee_phase == MeleePhase.CHARGING:
		var low: Array = KARAMBIT_POSES[KarambitCombo.Move.UPPERCUT]
		# 짧게 눌러 약공격이 나갈 때는 거의 움직이지 않게, 오래 누를수록 웅크린다.
		var c := smoothstep(0.3, 1.0, _melee_hold / maxf(melee.heavy_charge_time, 0.01))
		return [(low[0] as Vector3) * c, (low[1] as Vector3) * c]
	if _kstep == null or _melee_phase == MeleePhase.NONE:
		return none
	var keys: Array = KARAMBIT_POSES[_kstep.move]
	var c_pos: Vector3 = keys[0]
	var c_rot: Vector3 = keys[1]
	var s_pos: Vector3 = keys[2]
	var s_rot: Vector3 = keys[3]
	if _melee_phase == MeleePhase.WINDUP:
		var w := clampf(1.0 - _melee_timer / maxf(_windup_time(_melee_heavy), 0.01), 0.0, 1.0)
		if _melee_heavy:
			# 강공격은 모으는 동안 이미 웅크렸으므로 바로 올려 친다.
			w = maxf(w, 0.45)
		var a := smoothstep(0.0, 0.45, w)
		var b := smoothstep(0.45, 1.0, w)
		return [(c_pos * a).lerp(s_pos, b), (c_rot * a).lerp(s_rot, b)]
	# 회복
	var gap := _hit_gap(_kstep)
	var flurry_time := gap * float(_kstep.hits - 1) + gap if _kstep.hits > 1 else 0.0
	if _strike_elapsed < flurry_time:
		var i := mini(int(_strike_elapsed / gap), _kstep.hits - 1)
		var ph := fmod(_strike_elapsed, gap) / gap
		var pulse := 1.0 - smoothstep(0.0, 0.75, ph)
		if i == _kstep.hits - 1:
			pulse = 1.0 - smoothstep(0.0, 1.0, ph) * 0.5
		var tip := s_pos + FLURRY_JITTER[i % FLURRY_JITTER.size()]
		return [c_pos.lerp(tip, pulse), c_rot.lerp(s_rot, pulse)]
	var rest_left := _recovery_total - flurry_time
	var r := clampf(_melee_timer / maxf(rest_left, 0.01), 0.0, 1.0)
	var back := smoothstep(0.0, 0.8, r)
	if _kstep.hits > 1:
		# 회전 연타는 마지막 찌르기를 반쯤 당긴 데서 돌아온다.
		return [s_pos.lerp(c_pos, 0.5) * back, s_rot.lerp(c_rot, 0.5) * back]
	return [s_pos * back, s_rot * back]


## 빠르게 돌다가 끝에서 부드럽게 멈춘다.
static func _ease_spin(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 2.2)


## 쌍검 양손 동작: 약공격은 좌우를 번갈아, 강공격은 두 손을 크게 돌려 벤다.
func _animate_twin(delta: float) -> void:
	var view: Dictionary = _views.get(melee.id, {})
	var right: Node3D = view.get("right")
	var left: Node3D = view.get("left")
	if right == null or left == null:
		return
	var r_rot := TWIN_R_REST_ROT
	var l_rot := TWIN_L_REST_ROT
	var r_pos := TWIN_R_REST_POS
	var l_pos := TWIN_L_REST_POS
	if is_blocking():
		# 방어: 두 초승달의 끝을 맞대어 가슴 앞에 둥근 달을 세운다(왼손은 거울에 비춘 자세).
		r_rot = TWIN_R_BLOCK_ROT
		l_rot = TWIN_R_BLOCK_ROT * Vector3(1.0, -1.0, -1.0)
		r_pos = TWIN_R_BLOCK_POS
		l_pos = TWIN_R_BLOCK_POS * Vector3(-1.0, 1.0, 1.0)
	elif _inspect_left > 0.0:
		# 살펴보기: 두 날을 손목으로 비틀어 옆면과 날등을 번갈아 보인다(달이 찼다 기우는 것처럼).
		var ins := sin((1.0 - _inspect_left / INSPECT_TIME) * PI)
		r_rot += Vector3(-6.0, -75.0, 8.0) * ins
		l_rot += Vector3(-6.0, 75.0, -8.0) * ins
		r_pos += Vector3(-0.03, 0.04, 0.0) * ins
		l_pos += Vector3(0.03, 0.04, 0.0) * ins
	# 달리기: 두 손을 번갈아 앞뒤로 힘차게 흔든다(오른손이 앞일 때 왼손은 뒤).
	if run_pose > 0.0 or _walk_pose > 0.0:
		var arm := _arm_swing()
		var amp := run_pose + _walk_pose * 0.3
		r_pos += Vector3(-0.015 * arm, 0.05 * arm - 0.04 * run_pose, -0.11 * arm) * amp
		r_rot += Vector3(28.0 * arm - 14.0 * run_pose, 0.0, 6.0 * arm) * amp
		l_pos += Vector3(0.015 * arm, -0.05 * arm - 0.04 * run_pose, 0.11 * arm) * amp
		l_rot += Vector3(-28.0 * arm - 14.0 * run_pose, 0.0, 6.0 * arm) * amp
	var swing_right := _combo % 2 == 1
	match _melee_phase:
		MeleePhase.CHARGING:
			var c := clampf(_melee_hold / maxf(melee.heavy_charge_time, 0.01), 0.0, 1.0)
			r_rot += Vector3(28.0 * c, 20.0 * c, 0.0)
			l_rot += Vector3(28.0 * c, -20.0 * c, 0.0)
		MeleePhase.WINDUP:
			var w := 1.0 - _melee_timer / maxf(_windup_time(_melee_heavy), 0.01)
			if _melee_heavy:
				r_rot += Vector3(-10.0, lerpf(40.0, -120.0, w), lerpf(-20.0, 70.0, w))
				l_rot += Vector3(-10.0, lerpf(-40.0, 120.0, w), lerpf(20.0, -70.0, w))
			elif swing_right:
				r_rot += Vector3(0.0, lerpf(30.0, -45.0, w), lerpf(-40.0, 65.0, w))
				r_pos += Vector3(-0.08 * w, 0.05 * w, -0.08 * w)
			else:
				l_rot += Vector3(0.0, lerpf(-30.0, 45.0, w), lerpf(40.0, -65.0, w))
				l_pos += Vector3(0.08 * w, 0.05 * w, -0.08 * w)
		MeleePhase.RECOVERY:
			var r := _melee_timer / maxf(_recovery_time(_melee_heavy), 0.01)
			if _melee_heavy:
				r_rot += Vector3(0.0, -60.0 * r, 40.0 * r)
				l_rot += Vector3(0.0, 60.0 * r, -40.0 * r)
			elif swing_right:
				r_rot += Vector3(0.0, -35.0 * r, 55.0 * r)
			else:
				l_rot += Vector3(0.0, 35.0 * r, -55.0 * r)
	if _technique != Technique.NONE:
		var t := clampf(_tech_elapsed / 0.2, 0.0, 1.0)
		match _technique:
			Technique.PLUNGE:
				var down := 1.0 if _tech_hit_done else t * 0.3
				r_rot = Vector3(lerpf(35.0, -100.0, down), 10.0, -10.0)
				l_rot = Vector3(lerpf(35.0, -100.0, down), -10.0, 10.0)
			Technique.THRUST:
				r_rot = Vector3(lerpf(-40.0, -88.0, t), 0.0, 0.0)
				r_pos = Vector3(0.12, 0.05, -0.16 * t)
			_:
				r_rot = Vector3(lerpf(-40.0, -85.0, t), -25.0 * t, 0.0)
				l_rot = Vector3(lerpf(-40.0, -85.0, t), 25.0 * t, 0.0)
				r_pos = Vector3(0.16, 0.04, -0.1 * t)
				l_pos = Vector3(-0.16, 0.04, -0.1 * t)
	var k := 1.0 - exp(-26.0 * delta)
	right.transform = right.transform.interpolate_with(Transform3D(Basis.from_euler(r_rot * (PI / 180.0)), r_pos), k)
	left.transform = left.transform.interpolate_with(Transform3D(Basis.from_euler(l_rot * (PI / 180.0)), l_pos), k)


# --- 달리기 자세(보이는 것만) ---

## 달리기·걷기 자세의 정도를 갱신한다. 공격·방어·기술·살펴보기·꺼내기 중에는 풀린다.
func _update_run_pose(delta: float) -> void:
	var on_ground := player.is_on_floor() and player.move_ratio() > 0.12
	var free := _melee_phase == MeleePhase.NONE and _technique == Technique.NONE and _quick_left <= 0.0 \
		and not is_blocking() and _inspect_left <= 0.0 and _equip_left <= 0.0 and ads_blend < 0.05 \
		and not player.is_busy_healing() and not player.is_parrying()
	var running := free and on_ground and player.sprinting
	var walking := free and on_ground and not player.sprinting
	run_pose = move_toward(run_pose, 1.0 if running else 0.0, delta * (5.0 if running else 6.0))
	_walk_pose = move_toward(_walk_pose, 1.0 if walking else 0.0, delta * 4.0)


## 오른팔이 앞으로 나간 정도(-1 뒤 ~ 1 앞). 왼발을 디딜 때(걸음 위상 0.5) 오른팔이 가장 앞이다.
func _arm_swing() -> float:
	var ph := player.fp_body.gait_phase if player.fp_body else _anim_time * 1.3
	return -cos(ph * TAU)


## 걸음에 맞춰 위아래로 튀는 양(-1 ~ 1, 한 주기에 두 번). 발을 디딘 직후 가장 낮다.
func _arm_bounce() -> float:
	var ph := player.fp_body.gait_phase if player.fp_body else _anim_time * 1.3
	return cos((ph - 0.08) * TAU * 2.0)


## 달리기 자세로 더할 [위치, 회전(도)].
## 총: 가슴 앞에 비스듬히(총구는 왼쪽 위) 끌어안고 걸음마다 튄다. 한 손 근접 무기: 주먹을 앞뒤로 힘차게 흔든다.
func _run_offset(is_gun: bool) -> Array:
	var arm := _arm_swing()
	var bounce := _arm_bounce()
	var r := run_pose
	var wk := _walk_pose * (1.0 - ads_blend)
	var pos := Vector3.ZERO
	var rot := Vector3.ZERO
	if is_gun:
		var pistol := current_gun() != null and current_gun().data.viewmodel_style == &"pistol"
		if pistol:
			pos += Vector3(-0.03, -0.08, 0.05) * r + Vector3(0.0, 0.03 * arm, -0.06 * arm) * r
			rot += Vector3(-22.0 + 14.0 * arm, 18.0, 10.0) * r
		else:
			pos += Vector3(-0.08, -0.09, 0.06) * r + Vector3(0.018 * arm, -0.016 * bounce, 0.012 * arm) * r
			rot += Vector3(14.0, 34.0, 30.0) * r + Vector3(3.0 * bounce, 2.5 * arm, 5.0 * arm) * r
		pos += Vector3(0.006 * arm, -0.006 * bounce, 0.0) * wk
		rot += Vector3(0.8 * bounce, 0.8 * arm, 1.2 * arm) * wk
	else:
		# 오른손(무기 든 손): 앞으로 나갈 때 높이 들고 손목을 세운다.
		pos += Vector3(0.0, -0.035, 0.04) * r + Vector3(-0.02 * arm, 0.05 * arm - 0.012 * bounce, -0.12 * arm) * r
		rot += Vector3(-10.0, 0.0, -6.0) * r + Vector3(26.0 * arm, 4.0 * arm, -6.0 * arm) * r
		pos += Vector3(-0.006 * arm, -0.006 * bounce, -0.02 * arm) * wk
		rot += Vector3(4.0 * arm, 0.0, 0.0) * wk
	return [pos, rot]


## 빈 왼손(주먹과 소매). 손 모델을 거울로 뒤집어 왼손으로 쓴다.
func _build_free_hand() -> void:
	if _free_hand:
		_free_hand.queue_free()
	_free_hand = Node3D.new()
	_free_hand.name = "FreeHand"
	add_child(_free_hand)
	var cols := ViewmodelFactory.hand_colors()
	var hand := ViewmodelFactory.attach_hand(_free_hand,
		HandModel.grip(0.006, cols[0], cols[1], ViewmodelFactory.RIGHT_SLEEVE, false), Vector3.ZERO, Vector3.ZERO)
	hand.scale = Vector3(-1.0, 1.0, 1.0)
	_free_hand.visible = false


## 한 손 근접 무기로 달릴 때만 빈 왼손이 화면 왼쪽 아래에서 오른손과 엇갈려 앞뒤로 흔들린다.
func _update_free_hand(_delta: float) -> void:
	if _free_hand == null:
		return
	var single := current_slot == Slot.MELEE and not melee.dual and _quick_left <= 0.0
	var amount := run_pose if single else 0.0
	_free_hand.visible = amount > 0.02
	if not _free_hand.visible:
		return
	var arm := -_arm_swing()
	var bounce := _arm_bounce()
	# 뒤(화면 밖 아래) → 앞(화면 왼쪽 아래 안). 주먹 등이 앞을 보도록 세운다.
	var fwd := smoothstep(-0.6, 1.0, arm)
	# 앞으로 나왔을 때 주먹과 손목이 화면 왼쪽 아래에 또렷이 들어오게(끝에 작게 걸치지 않게)
	var p := Vector3(-0.29, -0.44, -0.28).lerp(Vector3(-0.17, -0.15, -0.38), fwd)
	p.y += -0.012 * bounce
	p.y -= (1.0 - amount) * 0.4
	var r := Vector3(lerpf(-20.0, 40.0, fwd), lerpf(-10.0, 20.0, fwd), lerpf(-35.0, -10.0, fwd))
	_free_hand.transform = Transform3D(Basis.from_euler(r * (PI / 180.0)), p)
