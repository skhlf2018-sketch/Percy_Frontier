class_name SphinxArena
extends Node3D
## 2지역 보스 전장 「스핑크스의 뜰」(늪턱 구렁과 같은 규칙, 기획서 §16).
## - 세디아 북쪽 끝, 둘레보다 낮은 둥근 돌바닥. 가운데에 스핑크스가 석상처럼 엎드려 잠들어 있다.
##   뜰 안으로 들어서면 깨어나 싸움이 시작된다(보스 체력바).
## - 오벨리스크 넷: 덮치기가 여기에 부딪히면 스핑크스가 한참 정신을 잃는다.
## - 뜰 남쪽에 보스전 직전 거점(휴식·보급·부활)이 있다.
## - 상대가 싸움터를 떠나거나 쓰러지면 싸움이 처음으로 돌아간다. 처치 기록은 저장되고 다시 나타나지 않는다.
## - 처음 쓰러뜨리면 전용 보상(유니크 반달 단검 「모래왕의 발톱」은 공방 창고로, 핵, 칭호)을 확정으로 주고,
##   그 자리에 유니크 저격총 「수수께끼의 눈」을 떨어뜨린다. 줍지 않고 떠나도 다시 오면 뜰 가운데에 놓여 있다.

signal fight_started
signal fight_reset
signal boss_defeated(first: bool)

const BOSS_ID := &"sphinx"
const TRIGGER_RADIUS := 18.0
const FIGHT_RADIUS := 30.0
const LEAVE_RADIUS := 46.0
const LEAVE_TIME := 6.0
const FLOOR_RADIUS := 21.0
const OBELISK_RING := 14.0
const OBELISK_RADIUS := 1.1
## 오벨리스크 자리(가운데에서 본 각도, 도). 입구(남쪽, 90도)는 비워 둔다.
const OBELISK_ANGLES: Array[float] = [25.0, 155.0, 215.0, 325.0]
const FIRST_KILL_SILVER := 450

var desert: DesertWorld
var player: Player
var boss: Sphinx
var center := Vector3.ZERO
var obelisks: Array[Vector3] = []
var fighting: bool = false
var supply: SupplyPoint

var _leave_timer: float = 0.0
var _stone: StandardMaterial3D


func setup(d: DesertWorld) -> void:
	desert = d
	name = "SphinxArena"
	center = d.terrain.point_at(DesertLayout.SPHINX_CENTER)


func _ready() -> void:
	if desert == null:
		return
	_stone = DesertDecor.stone_material(Color(0.8, 0.68, 0.5))
	_build_obelisks()
	_build_decor()
	_place_supply()
	if not GameState.boss_defeated(BOSS_ID):
		spawn_boss()
	elif GameState.boss_loot_pending(BOSS_ID):
		_place_loot.call_deferred(Vector2(center.x, center.z))


func spawn_boss() -> void:
	if boss and is_instance_valid(boss):
		return
	boss = EnemyBody.create(BOSS_ID) as Sphinx
	if boss == null:
		return
	boss.set_arena(center, FLOOR_RADIUS, FIGHT_RADIUS)
	add_child(boss)
	# 입구(남쪽)를 바라보고 엎드려 있다.
	boss.global_position = center + Vector3.UP * 0.1
	boss.rotation.y = atan2(0.0, 1.0) + PI
	boss.home_position = boss.global_position
	boss.home_yaw = boss.rotation.y
	boss.reset_physics_interpolation()
	boss.died.connect(_on_boss_died)
	boss.awakened.connect(_on_boss_awakened)


func is_boss_alive() -> bool:
	return boss != null and is_instance_valid(boss) and boss.is_alive()


func shows_boss_bar() -> bool:
	return fighting and is_boss_alive()


## HUD 보스 체력바 정보(RegionWorld.boss_bar_state)
func boss_bar_state() -> Dictionary:
	if not shows_boss_bar():
		return {}
	var hint := ""
	var hot := false
	if boss.is_quizzing():
		hint = "퀴즈타임! 숫자 키 1·2·3 또는 보기를 눌러 답하라"
		hot = true
	elif boss.gem_exposed():
		hint = "이마의 보석이 드러났다 — 지금 노려라"
		hot = true
	elif not boss.dormant:
		hint = "다음 퀴즈타임까지 %d초" % ceili(boss.quiz_time_left())
	return {"name": boss.data.display_name, "ratio": boss.health_ratio(), "phase": boss.phase,
		"thresholds": [Sphinx.PHASE2_RATIO, Sphinx.PHASE3_RATIO] as Array[float], "hint": hint, "hot": hot}


func _process(delta: float) -> void:
	if not is_boss_alive() or player == null or not is_instance_valid(player):
		return
	var d := Vector2(player.global_position.x - center.x, player.global_position.z - center.z).length()
	if not fighting:
		if player.alive and d < TRIGGER_RADIUS and boss.dormant:
			boss.awaken(player)
		return
	if not player.alive:
		reset_fight()
		return
	if d > LEAVE_RADIUS:
		_leave_timer += delta
		if _leave_timer > LEAVE_TIME:
			GameEvents.notify("스핑크스가 다시 석상처럼 엎드렸다", GameEvents.NoticeKind.INFO)
			reset_fight()
	else:
		_leave_timer = 0.0


func _on_boss_awakened() -> void:
	if fighting:
		return
	fighting = true
	_leave_timer = 0.0
	GameState.record_boss(BOSS_ID, "attempts")
	var first_sight := GameState.record_boss(BOSS_ID, "seen")
	var sub := "30초마다 「퀴즈타임」 — 맞히면 흔들리며 이마의 보석이 드러난다" if first_sight else "세디아 보스"
	GameEvents.announce("보스 · %s" % boss.data.display_name, sub, GameEvents.AnnounceKind.SYSTEM)
	Sfx.play_ui(&"boss_sting")
	fight_started.emit()


func reset_fight() -> void:
	_leave_timer = 0.0
	if is_boss_alive():
		boss.reset_fight()
	if fighting:
		fighting = false
		fight_reset.emit()


func reset_if_idle() -> void:
	if not fighting and is_boss_alive() and not boss.dormant:
		boss.reset_fight()


func _on_boss_died(_e: Enemy) -> void:
	fighting = false
	var first := GameState.record_boss(BOSS_ID, "defeated")
	if first:
		_grant_first_kill()
		var at := boss.global_position if is_instance_valid(boss) else center
		GameState.set_boss_loot(BOSS_ID, true)
		_place_loot(Vector2(at.x, at.z))
	boss_defeated.emit(first)


func _place_loot(at: Vector2) -> WeaponPickup:
	var item := WeaponDrops.boss_first_kill(BOSS_ID)
	if item == null or desert == null or not is_inside_tree():
		return null
	var p := WeaponPickup.drop(self, item, desert.terrain.point_at(at) + Vector3.UP * 0.05)
	if p:
		p.boss_loot = BOSS_ID
		GameEvents.notify("스핑크스가 %s [%s]을(를) 떨어뜨렸다" % [item.display_name(), item.rarity_name()],
			GameEvents.NoticeKind.PICKUP)
	return p


## 최초 처치 확정 보상: 유니크 반달 단검(창고), 핵, 금빛 갈기, 은화, 칭호
func _grant_first_kill() -> void:
	var stored := WeaponDrops.named_item(WeaponDrops.BOSS_STORED[BOSS_ID])
	GameState.store_reward(stored)
	GameState.add_item(&"sphinx_core", 1)
	GameState.add_item(&"sphinx_mane", 3)
	GameState.add_silver(FIRST_KILL_SILVER)
	GameState.grant_title(&"riddle_solver")
	GameEvents.announce("보스 처치 · 스핑크스",
		"유니크 반달 단검 「모래왕의 발톱」(무기 공방 창고) · 스핑크스의 핵 · 금빛 갈기 3 · 은화 %d · 칭호 「%s」" % [
			FIRST_KILL_SILVER, TitleDB.title_name(&"riddle_solver")], GameEvents.AnnounceKind.DISCOVERY)
	Sfx.play_ui(&"unlock")


# --- 무대 ---

func _build_obelisks() -> void:
	var body := StaticBody3D.new()
	body.name = "ObeliskColliders"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	for i in OBELISK_ANGLES.size():
		var a := deg_to_rad(OBELISK_ANGLES[i])
		var p2 := DesertLayout.SPHINX_CENTER + Vector2(cos(a), sin(a)) * OBELISK_RING
		var base := desert.terrain.point_at(p2)
		var height := 7.5 + float(i % 2) * 1.2
		var shaft := MeshInstance3D.new()
		shaft.name = "Obelisk%d" % i
		var cm := CylinderMesh.new()
		cm.radial_segments = 4
		cm.rings = 1
		cm.top_radius = OBELISK_RADIUS * 0.62
		cm.bottom_radius = OBELISK_RADIUS * 1.0
		cm.height = height
		shaft.mesh = cm
		shaft.material_override = _stone
		shaft.position = base + Vector3.UP * (height * 0.5)
		shaft.rotation.y = PI * 0.25
		add_child(shaft)
		var tip := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.radial_segments = 4
		tm.rings = 1
		tm.top_radius = 0.0
		tm.bottom_radius = OBELISK_RADIUS * 0.62
		tm.height = 1.0
		tip.mesh = tm
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color(0.95, 0.75, 0.35)
		gold.metallic = 0.8
		gold.roughness = 0.35
		tip.material_override = gold
		tip.position = base + Vector3.UP * (height + 0.5)
		tip.rotation.y = PI * 0.25
		add_child(tip)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(OBELISK_RADIUS * 1.6, height + 1.0, OBELISK_RADIUS * 1.6)
		cs.shape = bs
		cs.position = base + Vector3.UP * (height * 0.5)
		cs.rotation.y = PI * 0.25
		body.add_child(cs)
		obelisks.append(base)


## 뜰 둘레의 부러진 기둥과 북쪽의 제단
func _build_decor() -> void:
	var body := StaticBody3D.new()
	body.name = "CourtColliders"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2207
	for i in 12:
		var a := TAU * float(i) / 12.0 + 0.13
		if absf(angle_difference(a, PI * 0.5)) < 0.45:
			continue
		var p := DesertLayout.SPHINX_CENTER + Vector2(cos(a), sin(a)) * (DesertLayout.SPHINX_RADIUS + 2.5)
		var base := desert.terrain.point_at(p)
		var h := rng.randf_range(1.5, 5.5)
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.55
		cm.bottom_radius = 0.65
		cm.height = h
		cm.radial_segments = 12
		mi.mesh = cm
		mi.material_override = _stone
		mi.position = base + Vector3.UP * (h * 0.5 - 0.2)
		add_child(mi)
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.62
		cyl.height = h
		cs.shape = cyl
		cs.position = mi.position
		body.add_child(cs)
	var altar_at := desert.terrain.point_at(DesertLayout.SPHINX_CENTER + Vector2(0, -(DesertLayout.SPHINX_RADIUS + 4.0)))
	var altar := MeshInstance3D.new()
	altar.mesh = Interactable.box(Vector3(9.0, 3.0, 3.0))
	altar.material_override = _stone
	altar.position = altar_at + Vector3.UP * 1.3
	add_child(altar)
	var acs := CollisionShape3D.new()
	var abox := BoxShape3D.new()
	abox.size = Vector3(9.0, 3.0, 3.0)
	acs.shape = abox
	acs.position = altar.position
	body.add_child(acs)


func _place_supply() -> void:
	supply = SupplyPoint.new()
	supply.name = "Supply_sphinx"
	supply.label_text = "스핑크스의 뜰 앞"
	var at := DesertLayout.SPHINX_REST
	var to_center := DesertLayout.SPHINX_CENTER - at
	supply.rotation.y = atan2(to_center.x, to_center.y)
	supply.position = desert.terrain.point_at(at + Vector2(3.0, 0))
	add_child(supply)
