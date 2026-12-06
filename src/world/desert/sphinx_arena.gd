class_name SphinxArena
extends Node3D
## 2지역 보스 전장 「스핑크스의 방」: 대피라미드 안(실내 구역 PyramidWorld) 미로 북쪽 끝의 큰 방(45m × 30m).
## 늪턱 구렁과 같은 규칙(기획서 §16):
## - 방 북쪽에 스핑크스가 석상처럼 엎드려 잠들어 있다. 방 안으로 들어서면 깨어나 싸움이 시작된다(보스 체력바).
## - 깨어나자마자 미라 3마리와 사막 고블린 5마리를 불러낸다. 소환수가 남아 있는 동안 스핑크스는 금빛 결계 안에서
##   맞지 않는다. 소환수를 다 쓰러뜨리면 결계가 깨져 잠깐(12초) 공격할 수 있고, 그 뒤 다시 불러낸다(Sphinx).
## - 돌기둥 넷: 덮치기가 여기(또는 벽)에 부딪히면 스핑크스가 한참 정신을 잃는다.
## - 상대가 방을 떠나 6초가 지나거나 쓰러지면 싸움이 처음으로 돌아간다(소환수도 사라진다).
##   처치 기록은 저장되고 다시 나타나지 않는다.
## - 처음 쓰러뜨리면 전용 보상(유니크 반달 단검 「모래왕의 발톱」은 공방 창고로, 핵, 칭호)을 확정으로 주고,
##   그 자리에 유니크 볼트 소총 「수수께끼의 눈」을 떨어뜨린다. 줍지 않고 떠나도 다시 오면 방 가운데에 놓여 있다.

signal fight_started
signal fight_reset
signal boss_defeated(first: bool)

const BOSS_ID := &"sphinx"
## 문턱에서 방 안으로 이만큼 들어서면 깨어난다.
const TRIGGER_INSET := 3.0
## 방에서 이만큼 벗어난 채 LEAVE_TIME이 지나면 싸움이 처음으로 돌아간다.
const LEAVE_MARGIN := 4.0
const LEAVE_TIME := 6.0
## 바깥 거점·출입구가 싸움터에서 떨어져 있어야 하는 거리(예전 원형 뜰의 싸움 반경)
const FIGHT_RADIUS := 26.0
const PILLAR_RADIUS := 1.3
const FIRST_KILL_SILVER := 450

var world: RegionWorld
var player: Player
var boss: Sphinx
## 방 바닥(x, z)
var rect := Rect2()
var center := Vector3.ZERO
## 스핑크스가 엎드린 자리
var lair := Vector3.ZERO
var pillars: Array[Vector3] = []
## 소환수가 나오는 자리(미라는 석관, 고블린은 방 앞쪽)
var mummy_points: Array[Vector3] = []
var goblin_points: Array[Vector3] = []
var fighting: bool = false

var _leave_timer: float = 0.0
var _stone: StandardMaterial3D


func setup_chamber(w: RegionWorld, chamber: Rect2) -> void:
	world = w
	name = "SphinxArena"
	rect = chamber
	center = Vector3(rect.get_center().x, 0.0, rect.get_center().y)
	lair = Vector3(center.x, 0.0, rect.position.y + 7.0)
	for s: float in [-1.0, 1.0]:
		pillars.append(Vector3(center.x + s * 11.0, 0.0, rect.position.y + 11.0))
		pillars.append(Vector3(center.x + s * 11.0, 0.0, rect.end.y - 8.0))
	mummy_points = [Vector3(rect.position.x + 2.2, 0.0, rect.position.y + 9.0),
		Vector3(rect.end.x - 2.2, 0.0, rect.position.y + 9.0), Vector3(center.x, 0.0, rect.position.y + 2.4)]
	for k in 5:
		var a := lerpf(-1.0, 1.0, float(k) / 4.0)
		goblin_points.append(Vector3(center.x + a * 12.0, 0.0, lair.z + 9.0 + absf(a) * 2.0))


func _ready() -> void:
	if world == null:
		return
	_stone = DesertDecor.stone_material(Color(0.8, 0.68, 0.5))
	_build_pillars()
	_build_decor()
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
	boss.set_arena_rect(rect.grow(-2.5))
	boss.mummy_points = mummy_points.duplicate()
	boss.goblin_points = goblin_points.duplicate()
	add_child(boss)
	# 문(남쪽)을 바라보고 엎드려 있다.
	boss.global_position = lair + Vector3.UP * 0.1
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


## 플레이어가 방 안에 있는지(문턱 안쪽)
func contains(p: Vector3, inset: float = 0.0) -> bool:
	return rect.grow(-inset).has_point(Vector2(p.x, p.z))


## HUD 보스 체력바 정보(RegionWorld.boss_bar_state)
func boss_bar_state() -> Dictionary:
	if not shows_boss_bar():
		return {}
	var hint := ""
	var hot := false
	if boss.is_quizzing():
		hint = "퀴즈타임! 숫자 키 1·2·3 또는 보기를 눌러 답하라"
		hot = true
	elif boss.guarded:
		hint = "금빛 결계 — 소환된 미라·사막 고블린을 모두 쓰러뜨려라 (남은 %d)" % boss.minions_alive()
	elif boss.gem_exposed():
		hint = "이마의 보석이 드러났다 — 지금 노려라 (%d초)" % ceili(boss.window_left())
		hot = true
	elif boss.window_left() > 0.0:
		hint = "결계가 깨졌다 — 공격하라! 다시 부르기까지 %d초" % ceili(boss.window_left())
		hot = true
	return {"name": boss.data.display_name, "ratio": boss.health_ratio(), "phase": boss.phase,
		"thresholds": [Sphinx.PHASE2_RATIO, Sphinx.PHASE3_RATIO] as Array[float], "hint": hint, "hot": hot}


func _process(delta: float) -> void:
	if not is_boss_alive() or player == null or not is_instance_valid(player):
		return
	if not fighting:
		if player.alive and boss.dormant and contains(player.global_position, TRIGGER_INSET):
			boss.awaken(player)
		return
	if not player.alive:
		reset_fight()
		return
	if not contains(player.global_position, -LEAVE_MARGIN):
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
	var sub := "소환수를 모두 쓰러뜨리면 결계가 깨진다 · 30초마다 「퀴즈타임」" if first_sight else "세디아 보스"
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
	if item == null or world == null or not is_inside_tree():
		return null
	var p := WeaponPickup.drop(self, item, world.ground_point(at) + Vector3.UP * 0.05)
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

## 돌기둥 넷(덮치기가 부딪히면 기절): 천장까지 닿는 연꽃 머리 기둥
func _build_pillars() -> void:
	var body := StaticBody3D.new()
	body.name = "PillarColliders"
	body.collision_layer = CombatLayers.WORLD
	body.collision_mask = 0
	add_child(body)
	var b := MeshKit.Builder.new()
	b.tangents = true
	b.grain = false
	for p in pillars:
		b.frustum(p, p + Vector3.UP * 11.0, PILLAR_RADIUS, PILLAR_RADIUS * 0.88, 16, Color(0.76, 0.64, 0.46))
		b.frustum(p + Vector3.UP * 10.2, p + Vector3.UP * 12.0, PILLAR_RADIUS * 0.9, PILLAR_RADIUS * 1.35, 16, Color(0.7, 0.6, 0.42))
		b.box(p + Vector3.UP * 0.3, Vector3(PILLAR_RADIUS * 2.6, 0.6, PILLAR_RADIUS * 2.6), Color(0.66, 0.56, 0.4))
		# 색 띠(옛 안료)
		for k in 3:
			b.frustum(p + Vector3.UP * (2.0 + k * 3.0), p + Vector3.UP * (2.35 + k * 3.0), PILLAR_RADIUS * 1.01,
				PILLAR_RADIUS * 1.0, 16, Color(0.2, 0.36, 0.5) if k % 2 == 0 else Color(0.62, 0.22, 0.14))
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = PILLAR_RADIUS
		cyl.height = 12.0
		cs.shape = cyl
		cs.position = p + Vector3.UP * 6.0
		body.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.name = "Pillars"
	mi.mesh = b.commit()
	mi.material_override = PyramidWorld._stone_material(3.0, 0.3)
	add_child(mi)


## 북쪽 벽의 해 원반, 석관 셋, 화로 여섯, 스핑크스 자리의 금빛 바닥 무늬
func _build_decor() -> void:
	var b := MeshKit.Builder.new()
	for p in mummy_points:
		var out := (Vector3(center.x, 0, center.z) - p)
		out.y = 0.0
		out = out.normalized()
		var basis := Basis(Vector3.UP, atan2(out.x, out.z))
		b.box(p - out * 0.6 + Vector3.UP * 1.1, Vector3(1.3, 2.2, 0.7), Color(0.55, 0.42, 0.26), basis)
		b.box(p - out * 0.2 + Vector3.UP * 1.25, Vector3(0.9, 1.8, 0.2), Color(0.85, 0.64, 0.28), basis)
	for s: float in [-1.0, 1.0]:
		for z: float in [rect.position.y + 4.0, rect.get_center().y, rect.end.y - 5.0]:
			var at := Vector3(center.x + s * (rect.size.x * 0.5 - 1.8), 0.0, z)
			b.frustum(at, at + Vector3.UP * 1.3, 0.4, 0.3, 10, Color(0.5, 0.42, 0.3))
			b.frustum(at + Vector3.UP * 1.3, at + Vector3.UP * 1.75, 0.45, 0.8, 12, Color(0.28, 0.2, 0.14))
			_fire(at + Vector3.UP * 2.0, 0.45, 15.0, 3.0)
	var mi := MeshInstance3D.new()
	mi.name = "ChamberDecor"
	mi.mesh = b.commit()
	mi.material_override = MeshKit.solid_material()
	add_child(mi)
	# 북쪽 벽의 금빛 해 문장: 볼록한 원반 + 테두리 고리 + 햇살 16가닥.
	# (예전의 큰 민무늬 원반은 스핑크스 뒤에서 주황색 덩어리처럼 보였다)
	var sun := MeshKit.Builder.new()
	var wall_z := rect.position.y + PyramidLayout.WALL_T * 0.5
	var sun_at := Vector3(center.x, 7.6, wall_z)
	var gold_col := Color(0.86, 0.66, 0.3)
	sun.frustum(sun_at, sun_at + Vector3(0, 0, 0.22), 1.5, 1.3, 32, gold_col)
	for k in 24:
		var a := TAU * float(k) / 24.0
		sun.box(sun_at + Vector3(cos(a), sin(a), 0.0) * 2.05 + Vector3(0, 0, 0.06),
			Vector3(0.58, 0.16, 0.12), gold_col * 0.9, Basis(Vector3.BACK, a + PI * 0.5))
	for k in 16:
		var a := TAU * (float(k) + 0.5) / 16.0
		var length := 1.2 if k % 2 == 0 else 0.75
		sun.box(sun_at + Vector3(cos(a), sin(a), 0.0) * (2.45 + length * 0.5) + Vector3(0, 0, 0.04),
			Vector3(length, 0.22, 0.08), gold_col * 0.82, Basis(Vector3.BACK, a))
	var disc := MeshInstance3D.new()
	disc.name = "SunDisc"
	disc.mesh = sun.commit()
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.95, 0.74, 0.36)
	gold.vertex_color_use_as_albedo = true
	gold.vertex_color_is_srgb = true
	gold.metallic = 0.85
	gold.roughness = 0.38
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.68, 0.28)
	gold.emission_energy_multiplier = 0.18
	disc.material_override = gold
	add_child(disc)
	var inlay := MeshInstance3D.new()
	inlay.name = "LairInlay"
	var im := CylinderMesh.new()
	im.top_radius = 6.0
	im.bottom_radius = 6.0
	im.height = 0.02
	im.radial_segments = 48
	inlay.mesh = im
	var im_mat := StandardMaterial3D.new()
	im_mat.albedo_color = Color(0.62, 0.46, 0.2)
	im_mat.metallic = 0.6
	im_mat.roughness = 0.5
	inlay.material_override = im_mat
	inlay.position = lair + Vector3.UP * 0.01
	add_child(inlay)
	# 천장 쪽의 넓고 약한 채움빛: 화로 사이의 어둠 속에서도 소환수와 스핑크스가 보이게 한다.
	for z: float in [rect.position.y + rect.size.y * 0.3, rect.position.y + rect.size.y * 0.72]:
		var fill := OmniLight3D.new()
		fill.name = "ChamberFill"
		fill.light_color = Color(1.0, 0.8, 0.58)
		fill.light_energy = 0.9
		fill.omni_range = maxf(rect.size.x, rect.size.y) * 0.75
		fill.omni_attenuation = 0.6
		fill.light_specular = 0.2
		fill.shadow_enabled = false
		fill.position = Vector3(center.x, 9.5, z)
		add_child(fill)


func _fire(at: Vector3, size: float, light_range: float, energy: float) -> void:
	var fire := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 1.8
	fire.mesh = sm
	fire.material_override = CombatFx.glow_material(Color(1.0, 0.55, 0.2), 3.0)
	fire.position = at
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fire)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.62, 0.3)
	l.light_energy = energy
	l.omni_range = light_range
	l.position = at + Vector3.UP * 0.4
	add_child(l)
