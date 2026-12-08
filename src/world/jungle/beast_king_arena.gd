class_name BeastKingArena
extends Node3D
## 3지역 보스 전장 「짐승왕의 광장」: 써디 정글 북쪽 깊은 곳, 덩굴에 덮인 옛 돌 광장(반경 26m).
## 늪턱 구렁·스핑크스의 방과 같은 규칙(기획서 §16):
## - 광장 북쪽 왕좌 앞에 「동물의 왕-국」(Lv 50)이 웅크려 잠들어 있다. 광장 안으로 들어서면 깨어나 싸움이 시작된다(보스 체력바).
##   왕이 부른 것이 남아 있으면 방벽이 모든 공격을 막는다(1단계 밀림의 생물, 2단계 정예 근위대, 3단계 분신 → 정글 고블린).
##   광장은 야외라 스핑크스의 방처럼 문이 잠기거나 밖에서 쏜 공격이 무효가 되지는 않는다.
## - 광장 둘레의 짐승 석상 넷: 뿔 돌진이 여기에 부딪히면 보스가 한참 정신을 잃는다(가슴의 「왕국의 심장」이 드러난다).
## - 광장 남쪽에 보스전 직전 거점(휴식·보급·부활). 상대가 광장을 떠나 6초가 지나거나 쓰러지면 싸움이 처음으로 돌아간다
##   (불러낸 것도 모두 사라진다). 처치 기록은 저장되고 다시 나타나지 않는다.
## - 처음 쓰러뜨리면 전용 보상(유니크 대도 「짐승왕의 송곳니」는 공방 창고로, 핵, 칭호)을 확정으로 주고,
##   그 자리에 유니크 산탄총 「만물의 포효」를 떨어뜨린다. 줍지 않고 떠나도 다시 오면 광장 가운데에 놓여 있다.

signal fight_started
signal fight_reset
signal boss_defeated(first: bool)

const BOSS_ID := &"beast_kingdom"
const TRIGGER_RADIUS := 18.0
const FLOOR_RADIUS := 22.0
const FIGHT_RADIUS := 30.0
const LEAVE_RADIUS := 44.0
const LEAVE_TIME := 6.0
const STATUE_RING := 15.0
const STATUE_RADIUS := 1.4
## 석상 자리(광장 가운데에서 본 각도, 도). 남쪽 입구(90도)는 비워 둔다.
const STATUE_ANGLES: Array[float] = [20.0, 160.0, 230.0, 310.0]
## 첫 처치 은화(스핑크스 2,250보다 높게)
const FIRST_KILL_SILVER := 3500
const TITLE := &"kingdom_breaker"

var world: JungleWorld
var player: Player
var boss: BeastKingdom
var center := Vector3.ZERO
var statues: Array[Vector3] = []
var fighting: bool = false
var supply: SupplyPoint

var _leave_timer: float = 0.0


func setup(w: JungleWorld) -> void:
	world = w
	name = "BeastKingArena"
	center = w.terrain.point_at(JungleLayout.PLAZA)
	for deg in STATUE_ANGLES:
		var a := deg_to_rad(deg)
		var p := JungleLayout.PLAZA + Vector2(cos(a), sin(a)) * STATUE_RING
		statues.append(w.terrain.point_at(p))


func _ready() -> void:
	if world == null:
		return
	_build_plaza()
	_place_supply()
	if not GameState.boss_defeated(BOSS_ID):
		spawn_boss()
	elif GameState.boss_loot_pending(BOSS_ID):
		_place_loot.call_deferred(Vector2(center.x, center.z))


func spawn_boss() -> void:
	if boss and is_instance_valid(boss):
		return
	boss = EnemyBody.create(BOSS_ID) as BeastKingdom
	if boss == null:
		return
	boss.set_arena(center, FLOOR_RADIUS, FIGHT_RADIUS)
	add_child(boss)
	# 왕좌(북쪽) 앞에 남쪽 입구를 바라보고 웅크려 있다.
	boss.global_position = center + Vector3(0, 0.1, -6.0)
	boss.rotation.y = PI
	boss.home_position = boss.global_position
	boss.home_yaw = boss.rotation.y
	boss.reset_physics_interpolation()
	boss.died.connect(_on_boss_died)
	boss.awakened.connect(_on_boss_awakened)


func is_boss_alive() -> bool:
	return boss != null and is_instance_valid(boss) and boss.is_alive()


func shows_boss_bar() -> bool:
	return fighting and is_boss_alive()


func boss_bar_state() -> Dictionary:
	if not shows_boss_bar():
		return {}
	var hint := ""
	var hot := false
	if boss.guarded:
		if boss.minions_alive() > 0:
			hint = "백성의 방패 — %s을(를) 모두 쓰러뜨려라 (남은 %d)" % [boss.stage_target_name(), boss.minions_alive()]
		else:
			hint = "백성의 방패 — %s이(가) 온다" % boss.stage_target_name()
	elif boss.heart_exposed():
		hint = "「왕국의 심장」이 드러났다 — 가슴을 노려라%s" % (" (%d초)" % ceili(boss.heart_time_left()) if boss.heart_time_left() > 0.0 else "")
		hot = true
	return {"name": boss.data.display_name, "ratio": boss.health_ratio(), "phase": boss.phase,
		"thresholds": [BeastKingdom.PHASE2_RATIO, BeastKingdom.PHASE3_RATIO] as Array[float], "hint": hint, "hot": hot}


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
			GameEvents.notify("%s이(가) 왕좌 앞에 다시 웅크렸다" % boss.data.display_name, GameEvents.NoticeKind.INFO)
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
	var sub := "왕이 부른 것을 모두 쓰러뜨려야 방벽이 풀린다 · 뿔 돌진을 석상에 부딪히게 하라" if first_sight \
		else "%s 보스 · Lv %d" % [RegionDB.region_name(RegionDB.JUNGLE), BeastKingdom.FIXED_LEVEL]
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
	var item := JungleDrops.boss_first_kill(BOSS_ID)
	if item == null or world == null or not is_inside_tree():
		return null
	var p := WeaponPickup.drop(self, item, world.ground_point(at) + Vector3.UP * 0.05)
	if p:
		p.boss_loot = BOSS_ID
		GameEvents.notify("%s이(가) %s [%s]을(를) 떨어뜨렸다" % [GameDB.enemy(BOSS_ID).display_name, item.display_name(),
			item.rarity_name()], GameEvents.NoticeKind.PICKUP)
	return p


## 최초 처치 확정 보상: 대도(창고, 전설~유니크 가운데 하나 — 알림에는 실제 등급을 쓴다), 핵, 갈기 조각, 은화, 칭호
func _grant_first_kill() -> void:
	var stored := JungleDrops.boss_stored(BOSS_ID)
	if stored:
		GameState.store_reward(stored)
	GameState.add_item(&"kingdom_core", 1)
	GameState.add_item(&"chimera_mane", 3)
	GameState.add_silver(FIRST_KILL_SILVER)
	GameState.grant_title(TITLE)
	GameEvents.announce("보스 처치 · %s" % GameDB.enemy(BOSS_ID).display_name,
		"%s 대도 「%s」(무기 공방 창고) · 왕국의 핵 · 키메라 갈기 3 · %s · 칭호 「%s」" % [stored.rarity_name() if stored else "", stored.display_name() if stored else "",
			Money.text(FIRST_KILL_SILVER), TitleDB.title_name(TITLE)], GameEvents.AnnounceKind.DISCOVERY)
	Sfx.play_ui(&"unlock")


# --- 무대 ---

## 광장: 이끼 낀 판석 바닥, 둘레의 돌 턱, 짐승 석상 넷(충돌, 뿔 돌진 기절), 북쪽의 왕좌, 늘어진 덩굴과 횃불
func _build_plaza() -> void:
	var body := StaticBody3D.new()
	body.name = "PlazaColliders"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	var set := StructureKit.Set.new()
	var stone := Color(0.56, 0.55, 0.48)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3131
	var floor_y := JungleLayout.PLAZA_FLOOR
	# 판석: 동심원으로 깐 돌(장식, 지형 위 몇 cm)
	for ring in 5:
		var r0 := 2.0 + ring * 4.6
		var n := 6 + ring * 7
		for k in n:
			var a := TAU * (float(k) + 0.5 * float(ring % 2)) / float(n)
			var p := Vector3(center.x + cos(a) * (r0 + 1.6), floor_y + 0.02, center.z + sin(a) * (r0 + 1.6))
			p.y = world.terrain.height_at(p.x, p.z) + 0.04
			var w := TAU * (r0 + 1.6) / float(n) * 0.92
			set.of(&"stone").box(p, Vector3(w, 0.12, 4.2), stone * rng.randf_range(0.82, 1.02), Basis(Vector3.UP, -a + PI * 0.5))
	# 둘레의 낮은 돌 턱(남쪽 입구는 연다)
	for k in 36:
		var a := TAU * float(k) / 36.0
		if absf(angle_difference(a, PI * 0.5)) < 0.35:
			continue
		var p := Vector3(center.x + cos(a) * (JungleLayout.PLAZA_RADIUS + 1.0), 0.0, center.z + sin(a) * (JungleLayout.PLAZA_RADIUS + 1.0))
		p.y = world.terrain.height_at(p.x, p.z) + 0.3
		set.of(&"stone").box(p, Vector3(4.4, 0.8, 0.9), stone.darkened(0.1), Basis(Vector3.UP, -a + PI * 0.5))
	# 짐승 석상: 받침 위에 앉은 짐승(사자·뱀·새·거북 머리 모양의 돌 덩이). 뿔 돌진이 부딪히면 기절한다.
	for i in statues.size():
		var s := statues[i]
		set.of(&"stone").box(s + Vector3(0, 0.6, 0), Vector3(2.8, 1.2, 2.8), stone.darkened(0.12))
		set.of(&"stone").frustum(s + Vector3(0, 1.2, 0), s + Vector3(0, 4.2, 0), STATUE_RADIUS, STATUE_RADIUS * 0.8, 10, stone)
		var head_at := s + Vector3(0, 4.9, 0)
		match i % 4:
			0:
				set.of(&"stone").box(head_at, Vector3(1.6, 1.4, 1.8), stone.lightened(0.05))
				set.of(&"stone").box(head_at + Vector3(0, -0.2, -1.1), Vector3(0.9, 0.7, 0.6), stone)
			1:
				set.of(&"stone").frustum(head_at - Vector3(0, 0.6, 0), head_at + Vector3(0, 1.2, 0), 0.6, 0.3, 8, stone.lightened(0.05))
				set.of(&"stone").box(head_at + Vector3(0, 1.3, -0.4), Vector3(0.7, 0.4, 1.1), stone)
			2:
				set.of(&"stone").box(head_at, Vector3(1.0, 1.0, 1.0), stone.lightened(0.05))
				set.of(&"stone").frustum(head_at + Vector3(0, 0.1, -0.5), head_at + Vector3(0, -0.3, -1.6), 0.35, 0.05, 6, stone)
			_:
				set.of(&"stone").box(head_at - Vector3(0, 0.3, 0), Vector3(2.0, 0.9, 2.2), stone.lightened(0.05))
				set.of(&"stone").box(head_at + Vector3(0, 0.2, -1.2), Vector3(0.6, 0.5, 0.6), stone)
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = STATUE_RADIUS + 0.2
		cyl.height = 6.0
		cs.shape = cyl
		cs.position = s + Vector3.UP * 3.0
		body.add_child(cs)
	# 북쪽 왕좌: 계단 셋과 높은 등받이(뿌리와 덩굴이 감싼다)
	var throne := center + Vector3(0, 0, -JungleLayout.PLAZA_RADIUS + 3.0)
	throne.y = world.terrain.height_at(throne.x, throne.z)
	for k in 3:
		set.of(&"stone").box(throne + Vector3(0, 0.25 + k * 0.5, -k * 0.8), Vector3(9.0 - k * 1.6, 0.5, 3.4 - k * 0.6), stone.darkened(0.05 * k))
	set.of(&"stone").box(throne + Vector3(0, 4.0, -2.4), Vector3(5.0, 7.0, 1.2), stone.darkened(0.1))
	set.of(&"stone").box(throne + Vector3(0, 7.8, -2.4), Vector3(6.4, 0.8, 1.6), stone.darkened(0.2))
	var tcs := CollisionShape3D.new()
	var tbs := BoxShape3D.new()
	tbs.size = Vector3(9.0, 1.5, 3.4)
	tcs.shape = tbs
	tcs.position = throne + Vector3(0, 0.75, -0.8)
	body.add_child(tcs)
	var bcs := CollisionShape3D.new()
	var bbs := BoxShape3D.new()
	bbs.size = Vector3(5.0, 7.0, 1.2)
	bcs.shape = bbs
	bcs.position = throne + Vector3(0, 4.0, -2.4)
	body.add_child(bcs)
	set.emit(self, "Plaza", floor_y)
	# 석상과 왕좌를 감싼 덩굴
	var vines := TreeKit.new()
	for s in statues:
		for k in 4:
			JungleTreeKit._liana(vines, rng, s + Vector3(rng.randf_range(-0.9, 0.9), 5.4, rng.randf_range(-0.9, 0.9)), rng.randf_range(2.0, 4.5))
	for k in 8:
		JungleTreeKit._liana(vines, rng, throne + Vector3(rng.randf_range(-3.0, 3.0), 8.0, -1.6), rng.randf_range(3.0, 7.0))
	var vm := MeshInstance3D.new()
	vm.name = "PlazaVines"
	vm.mesh = vines.commit()
	vm.material_override = TreeKit.material()
	add_child(vm)
	# 왕좌 양옆의 횃불(밤에도 광장이 보이게)
	for sx: float in [-1.0, 1.0]:
		var at := throne + Vector3(sx * 5.4, 0.0, 0.6)
		var b := MeshKit.Builder.new()
		b.frustum(at, at + Vector3.UP * 2.6, 0.12, 0.1, 8, Color(0.3, 0.22, 0.14))
		b.frustum(at + Vector3.UP * 2.6, at + Vector3.UP * 2.9, 0.22, 0.3, 10, Color(0.2, 0.18, 0.16), 0.0, 0.0, false)
		var mi := MeshInstance3D.new()
		mi.mesh = b.commit()
		mi.material_override = MeshKit.solid_material()
		add_child(mi)
		var fire := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.28
		sm.height = 0.7
		fire.mesh = sm
		fire.material_override = CombatFx.glow_material(Color(1.0, 0.55, 0.2), 3.0)
		fire.position = at + Vector3.UP * 3.15
		fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fire)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.62, 0.3)
		l.light_energy = 2.4
		l.omni_range = 16.0
		l.position = at + Vector3.UP * 3.4
		add_child(l)


## 보스전 직전 거점(광장 남쪽)
func _place_supply() -> void:
	supply = SupplyPoint.new()
	supply.name = "Supply_beast_plaza"
	supply.label_text = "짐승왕의 광장 앞"
	var at := JungleLayout.PLAZA_REST + Vector2(3.0, 0.0)
	supply.position = world.terrain.point_at(at)
	# 광장(북쪽)을 바라본다.
	supply.rotation.y = 0.0
	add_child(supply)
