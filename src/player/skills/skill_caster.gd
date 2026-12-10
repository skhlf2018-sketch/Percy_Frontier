class_name SkillCaster
extends Node
## 몬스터 스킬 시전(기획서 §8.5). 장착 슬롯 4개(기본 키 4~7), Q는 마지막으로 쓴 스킬.
## 스킬은 공명을 소모하고 짧은 재사용 시간을 가진다. 역할: 피해·이동·제어·방어·탐지.
## 종류별 동작은 SkillData.Kind 설명을 따른다. 쓸 수 없는 상황(끌어올 대상이 없다 등)이면 공명을 쓰지 않고 알린다.
## 치유 스킬(사장님 결정: 「봉합」 대신)은 슬롯과 따로 키 8에서 쓴다(cast_heal).
## 스킬 진화(사장님 결정): 시전은 진화 단계에 맞게 고친 자료(SkillEvolution.evolved)로 하고, 실제로 시전되면 진화를 굴린다.

## 혀 당기기: 조준선에서 이 각도 안의 적을 고른다. 끌려온 적이 멈추는 거리
const PULL_AIM_DEG := 9.0
const PULL_STOP_DISTANCE := 2.2
## 사마귀 낫: 연속 베기 사이 간격
const SLASH_INTERVAL := 0.14
## 패리: 받아친 공격 피해 가운데 공격한 적에게 돌려주는 몫(사장님 결정: 20%)
const PARRY_REFLECT_RATIO := 0.2

signal skill_cast(slot: int, skill: SkillData)
signal cast_failed(slot: int, reason: String)

var player: Player
var cooldowns: Dictionary = {}
## Q로 다시 쓸 슬롯(-1이면 없음)
var last_slot: int = -1

var _dash_skill: SkillData
var _dash_hit: Dictionary = {}
## 사마귀 낫의 남은 베기: [{"skill", "left"}]
var _pending_slashes: Array[Dictionary] = []
## 모래 숨기: 숨어 있는 스킬(끝나면 솟구친다)
var _burrow_skill: SkillData


func setup(p: Player) -> void:
	player = p


func _unhandled_input(event: InputEvent) -> void:
	if player == null or not player.can_act() or player.is_answering_quiz():
		return
	for i in GameState.SKILL_SLOT_COUNT:
		if event.is_action_pressed(StringName("skill_%d" % (i + 1))):
			cast_slot(i)
			return
	if event.is_action_pressed(&"skill_quick"):
		if last_slot >= 0:
			cast_slot(last_slot)
		else:
			cast_failed.emit(-1, "아직 사용한 스킬이 없습니다.")


func skill_in_slot(slot: int) -> SkillData:
	if slot < 0 or slot >= GameState.skill_slots.size():
		return null
	var id: StringName = GameState.skill_slots[slot]
	return GameDB.skill(id) if id != &"" else null


## 치유 스킬(진화 전 자료)
func heal_skill() -> SkillData:
	return GameDB.skill(GameState.HEAL_SKILL)


## 진화 단계에 맞게 고친 자료(이름·위력·재사용·공명이 단계마다 다르다)
func evolved(skill: SkillData) -> SkillData:
	return SkillEvolution.evolved(skill, GameState.skill_stage(skill.id)) if skill else null


func cooldown_left(skill: SkillData) -> float:
	return cooldowns.get(skill.id, 0.0) if skill else 0.0


func cooldown_ratio(skill: SkillData) -> float:
	var e := evolved(skill)
	if e == null or e.cooldown <= 0.0:
		return 0.0
	return clampf(cooldown_left(skill) / e.cooldown, 0.0, 1.0)


## 지금 쓰면 드는 공명. 치유 스킬은 전투 밖이면 공명 없이 쓴다(쉬거나 부활하면 공명이 0이라 회복을 못 하는 일이 없게).
func resonance_cost(skill: SkillData) -> float:
	var e := evolved(skill)
	if e == null:
		return 0.0
	if e.kind == SkillData.Kind.HEAL and not player.is_in_combat():
		return 0.0
	return e.resonance_cost


func can_afford(skill: SkillData) -> bool:
	return skill != null and player.stats.resonance >= resonance_cost(skill)


func cast_slot(slot: int) -> bool:
	var skill := skill_in_slot(slot)
	if skill == null:
		_fail(slot, "스킬 슬롯 %d이(가) 비어 있습니다." % (slot + 1))
		return false
	return cast_skill(skill, slot)


## 치유 스킬을 쓴다(키 8). slot은 -1로 알린다.
func cast_heal() -> bool:
	return cast_skill(heal_skill(), -1)


## 스킬을 쓴다(base: 진화 전 자료). 실제로 시전되면 true이고, 그때 진화를 굴린다.
func cast_skill(base: SkillData, slot: int) -> bool:
	if base == null or not player.can_act() or player.is_busy_healing():
		return false
	var skill := evolved(base)
	if cooldown_left(skill) > 0.0:
		_fail(slot, "%s 재사용 대기 중" % skill.display_name)
		return false
	var why := _precheck(skill)
	if why != "":
		_fail(slot, why)
		return false
	var cost := resonance_cost(base)
	if not player.stats.spend_resonance(cost):
		_fail(slot, "공명이 부족합니다 (%d 필요)" % int(cost))
		return false
	cooldowns[skill.id] = skill.cooldown
	if slot >= 0:
		last_slot = slot
	# 출혈 중 행동 피해. 이끼 재생과 치유 스킬은 상처부터 덮으므로 받지 않는다.
	if skill.kind != SkillData.Kind.REGEN and skill.kind != SkillData.Kind.HEAL:
		player.apply_action_bleed()
	match skill.kind:
		SkillData.Kind.PULSE:
			_cast_pulse(skill)
		SkillData.Kind.DASH:
			_cast_dash(skill)
		SkillData.Kind.SHIELD:
			_cast_shield(skill)
		SkillData.Kind.PROJECTILE:
			_cast_projectile(skill)
		SkillData.Kind.HOWL:
			_cast_howl(skill)
		SkillData.Kind.PULL:
			_cast_pull(skill)
		SkillData.Kind.TRAP:
			_cast_trap(skill)
		SkillData.Kind.CHARGE:
			_cast_charge(skill)
		SkillData.Kind.SONAR:
			_cast_sonar(skill)
		SkillData.Kind.MINE:
			_cast_mine(skill)
		SkillData.Kind.REGEN:
			_cast_regen(skill)
		SkillData.Kind.SLASH:
			_cast_slash(skill)
		SkillData.Kind.THORNS:
			_cast_thorns(skill)
		SkillData.Kind.VENOM:
			_cast_venom(skill)
		SkillData.Kind.BURROW:
			_cast_burrow(skill)
		SkillData.Kind.PARRY:
			_cast_parry(skill)
		SkillData.Kind.HEAL:
			_cast_heal(skill)
	skill_cast.emit(slot, skill)
	# 스킬 진화(사장님 결정): 실제로 시전된 스킬마다 한 번 굴린다(모든 스킬 같은 확률, SkillEvolution.CHANCES).
	# 알림 띠와 소리는 GameState가 띄우고, 여기서는 몸 둘레에 금빛 고리를 두 번 퍼뜨린다.
	if GameState.on_skill_used(skill.id):
		_evolve_fx()
	return true


## 스킬이 진화한 순간의 연출: 금빛 고리 두 겹과 레벨업 소리
func _evolve_fx() -> void:
	var gold := Color(1.0, 0.84, 0.3)
	CombatFx.ring(player, player.global_position + Vector3.UP * 0.1, 2.2, gold, 0.8)
	CombatFx.ring(player, player.global_position + Vector3.UP * 1.0, 1.4, gold, 0.6)
	Sfx.play(&"level_up", -6.0)
	player.camera_rig.add_trauma(0.1)


## 시전하기 전에 확인한다. 쓸 수 없으면 그 이유(이때는 공명과 재사용 시간을 쓰지 않는다).
func _precheck(skill: SkillData) -> String:
	match skill.kind:
		SkillData.Kind.PULL:
			if pull_target(skill) == null:
				return "%s: 끌어올 적이 없습니다 — 적을 조준하세요" % skill.display_name
		SkillData.Kind.REGEN:
			if player.stats.hp >= player.stats.max_hp and not player.status.is_active(StatusEffects.Type.BLEED):
				return "HP가 이미 가득 찼습니다."
		SkillData.Kind.HEAL:
			if player.stats.hp >= player.stats.max_hp:
				return "HP가 이미 가득 찼습니다."
	return ""


func _fail(slot: int, reason: String) -> void:
	Sfx.play(&"dry_fire", -6.0)
	cast_failed.emit(slot, reason)


func reset_cooldowns() -> void:
	cooldowns.clear()
	_dash_skill = null
	_burrow_skill = null
	_pending_slashes.clear()


func _physics_process(delta: float) -> void:
	for id in cooldowns.keys():
		cooldowns[id] = maxf(0.0, cooldowns[id] - delta)
		if cooldowns[id] <= 0.0:
			cooldowns.erase(id)
	if _dash_skill:
		_update_dash()
	if not _pending_slashes.is_empty():
		_update_slashes(delta)
	if _burrow_skill and not player.is_burrowed():
		_burrow_erupt(_burrow_skill)
		_burrow_skill = null


func _skill_damage(skill: SkillData, position: Vector3, direction: Vector3) -> DamageInfo:
	var info := DamageInfo.create(skill.damage * GameState.progress.skill_power_mult(), DamageInfo.Kind.SKILL, player)
	info.stagger = skill.stagger
	info.status_buildup = skill.status_buildup()
	info.hit_position = position
	info.direction = direction
	info.knockback = skill.knockback
	info.armor_damage_mult = skill.armor_damage_mult
	return info


func _hit_entity(entity: Node, info: DamageInfo) -> void:
	if entity == null or not is_instance_valid(entity) or not entity.has_method("receive_hit"):
		return
	var result: HitResult = entity.receive_hit(info, null)
	player.weapons.handle_hit_result(result)


# 서리 파동: 주변 범위 제어
func _cast_pulse(skill: SkillData) -> void:
	var center := player.global_position + Vector3.UP * 0.9
	for entity in CombatQuery.entities_in_radius(player.get_world_3d(), center, skill.radius):
		var dir: Vector3 = (entity.global_position - player.global_position)
		dir.y = 0.0
		_hit_entity(entity, _skill_damage(skill, entity.global_position, dir.normalized()))
	CombatFx.ring(player, player.global_position + Vector3.UP * 0.1, skill.radius, skill.color, 0.45)
	Sfx.play(&"skill_frost")
	player.camera_rig.add_trauma(0.15)
	Hearing.emit(player.get_tree(), center, 15.0, player, Hearing.Kind.IMPACT)


# 습격 도약: 전방 돌진, 도약 중 무적, 지나친 적에게 피해와 출혈
func _cast_dash(skill: SkillData) -> void:
	var fwd := -player.look_basis().z
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	var speed := skill.distance / maxf(skill.duration, 0.05)
	player.start_forced_motion(fwd * speed + Vector3.UP * 2.0, skill.duration, skill.duration + 0.08)
	player.cancel_sprint()
	_dash_skill = skill
	_dash_hit.clear()
	Sfx.play(&"skill_leap")
	player.camera_rig.add_trauma(0.1)


func _update_dash() -> void:
	if not player.is_in_forced_motion():
		_dash_skill = null
		return
	var center := player.global_position + Vector3.UP * 0.9
	var fwd := -player.look_basis().z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
	for entity in CombatQuery.entities_in_radius(player.get_world_3d(), center, _dash_skill.radius + 0.6):
		if _dash_hit.has(entity):
			continue
		_dash_hit[entity] = true
		var dir := fwd
		if _dash_skill.kind == SkillData.Kind.CHARGE:
			# 돌진: 길을 막은 적을 앞쪽과 옆으로 튕겨 낸다.
			var away: Vector3 = entity.global_position - player.global_position
			away.y = 0.0
			dir = (fwd + away.normalized()).normalized() if away.length_squared() > 0.001 else fwd
		_hit_entity(entity, _skill_damage(_dash_skill, entity.global_position, dir))
		CombatFx.impact(player, entity.global_position + Vector3.UP * 0.5, _dash_skill.color, 0.15, 0.2)
		if _dash_skill.kind == SkillData.Kind.CHARGE:
			player.camera_rig.add_trauma(0.18)
			Sfx.play_at(&"wall_crash", entity.global_position, -4.0)


# 갑각 방벽: 피해 흡수 보호막, 지속 중 밀려나지 않음
func _cast_shield(skill: SkillData) -> void:
	player.stats.add_shield(skill.shield_amount, skill.duration)
	player.set_knockback_immunity(skill.duration)
	CombatFx.ring(player, player.global_position + Vector3.UP * 1.0, 1.6, skill.color, 0.5)
	Sfx.play(&"skill_shield")


# 화염 포자탄: 곡선으로 날아가 터지는 범위 피해·화상
func _cast_projectile(skill: SkillData) -> void:
	var aim := player.get_aim_transform()
	var dir := -aim.basis.z
	var p := Projectile.create(skill.color, 0.14, 1.2)
	p.collision_mask = CombatLayers.PLAYER_ATTACK_MASK
	p.exclude = [player.get_rid()]
	p.gravity = skill.gravity
	p.life = 4.0
	var explode := func(position: Vector3) -> void: _spore_explode(skill, position)
	p.on_hit = func(hit: Dictionary) -> void: explode.call(hit.position)
	p.on_expire = func() -> void: explode.call(p.global_position)
	var parent: Node = player.get_tree().current_scene if player.get_tree().current_scene else player.get_tree().root
	p.launch(parent, aim.origin + dir * 0.6, dir * skill.speed + Vector3.UP * 2.5)
	Sfx.play(&"skill_launch")


func _spore_explode(skill: SkillData, position: Vector3) -> void:
	if not is_instance_valid(player):
		return
	var center := position + Vector3.UP * 0.3
	for entity in CombatQuery.entities_in_radius(player.get_world_3d(), center, skill.radius):
		var dir: Vector3 = entity.global_position - position
		dir.y = 0.0
		_hit_entity(entity, _skill_damage(skill, entity.global_position, dir.normalized()))
	CombatFx.explosion(player, position, skill.radius, skill.color)
	Sfx.play_at(&"explosion", position)
	Hearing.emit(player.get_tree(), position, 30.0, player, Hearing.Kind.EXPLOSION)


# --- 1지역 몬스터 분석 스킬 ---

func _flat_forward() -> Vector3:
	var fwd := -player.look_basis().z
	fwd.y = 0.0
	return fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD


func _world_parent() -> Node:
	var tree := player.get_tree()
	return tree.current_scene if tree.current_scene else tree.root


## 점 아래의 땅(없으면 그 점)
func _ground_below(point: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 1.0, point + Vector3.DOWN * 8.0, CombatLayers.WORLD)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else point


# 늑대의 울음: 주변 적을 겁먹게 해 한동안 경직시킨다(소리라서 벽 너머까지). 보스는 굳지 않고 경직 누적만 받는다.
func _cast_howl(skill: SkillData) -> void:
	var center := player.global_position + Vector3.UP * 0.9
	for entity in CombatQuery.entities_in_radius(player.get_world_3d(), center, skill.radius, false):
		var dir: Vector3 = entity.global_position - player.global_position
		dir.y = 0.0
		_hit_entity(entity, _skill_damage(skill, entity.global_position, dir.normalized()))
		if entity is Enemy and is_instance_valid(entity):
			var e := entity as Enemy
			if e.is_alive() and not e.is_boss():
				e.stagger(skill.linger, true)
	CombatFx.ring(player, player.global_position + Vector3.UP * 0.1, skill.radius, skill.color, 0.6)
	Sfx.play(&"wolf_howl")
	player.camera_rig.add_trauma(0.12)
	Hearing.emit(player.get_tree(), center, 40.0, player, Hearing.Kind.VOICE)


## 혀 당기기의 대상: 사거리 안에서 조준선에 가장 가까운(PULL_AIM_DEG 안) 보이는 적
func pull_target(skill: SkillData) -> Enemy:
	var world := player.get_world_3d()
	var aim := player.get_aim_transform()
	var eye := aim.origin
	var dir := -aim.basis.z
	var best: Enemy = null
	var best_angle := deg_to_rad(PULL_AIM_DEG)
	for entity in CombatQuery.entities_in_radius(world, eye, skill.distance, false):
		if not (entity is Enemy):
			continue
		var e := entity as Enemy
		if not e.is_alive():
			continue
		var c := e.global_position + Vector3.UP * e.eye_height * 0.6
		var angle := dir.angle_to(c - eye)
		if angle > best_angle or not CombatQuery.has_line_of_sight(world, eye, c):
			continue
		best = e
		best_angle = angle
	return best


# 혀 당기기: 조준한 적을 눈앞으로 끌어와 굳힌다. 무거운 적이면 혀를 걸고 내가 끌려간다(무적은 없다).
func _cast_pull(skill: SkillData) -> void:
	var e := pull_target(skill)
	if e == null:
		return
	var c := e.global_position + Vector3.UP * e.eye_height * 0.6
	CombatFx.tracer(player, player.get_eye_position() + Vector3.DOWN * 0.3, c, skill.color, 0.035, 0.25)
	var flat := e.global_position - player.global_position
	flat.y = 0.0
	var dir := flat.normalized() if flat.length_squared() > 0.001 else _flat_forward()
	var info := _skill_damage(skill, c, -dir)
	info.knockback = 0.0
	_hit_entity(e, info)
	Sfx.play(&"mud_spit")
	if not is_instance_valid(e) or not e.is_alive():
		return
	if e.can_be_pulled():
		e.pull_toward(player.global_position + dir * PULL_STOP_DISTANCE, skill.duration)
	else:
		var travel := flat.length() - PULL_STOP_DISTANCE - 1.0
		if travel > 0.5:
			player.start_forced_motion(dir * (travel / skill.duration) + Vector3.UP * 1.5, skill.duration, 0.0)
			player.cancel_sprint()


# 거미줄 덫: 거미줄 뭉치를 던져 떨어진 땅에 속박 지대를 깐다.
func _cast_trap(skill: SkillData) -> void:
	var aim := player.get_aim_transform()
	var dir := -aim.basis.z
	var p := Projectile.create(skill.color, 0.16, 1.0)
	p.collision_mask = CombatLayers.PLAYER_ATTACK_MASK
	p.exclude = [player.get_rid()]
	p.gravity = skill.gravity
	p.life = 3.0
	var place := func(position: Vector3) -> void: place_zone(SkillZone.Mode.WEB, skill, position)
	p.on_hit = func(hit: Dictionary) -> void: place.call(hit.position)
	p.on_expire = func() -> void: place.call(p.global_position)
	p.launch(_world_parent(), aim.origin + dir * 0.6, dir * skill.speed + Vector3.UP * 2.0)
	Sfx.play(&"skill_launch")


## 땅에 덫·포자낭을 놓는다.
func place_zone(mode: int, skill: SkillData, position: Vector3) -> SkillZone:
	if not is_instance_valid(player) or not player.is_inside_tree():
		return null
	var z := SkillZone.spawn(player, mode, skill, self, _ground_below(position))
	if mode == SkillZone.Mode.WEB:
		Sfx.play_at(&"spit_charge", position, -4.0)
	return z


# 멧돼지 돌진: 밀려나지 않고 길게 내달리며 부딪힌 적을 튕겨 낸다(무적 없음). 부딪힘은 _update_dash에서.
func _cast_charge(skill: SkillData) -> void:
	var speed := skill.distance / maxf(skill.duration, 0.05)
	player.start_forced_motion(_flat_forward() * speed, skill.duration, 0.0)
	player.set_knockback_immunity(skill.duration + 0.2)
	player.cancel_sprint()
	_dash_skill = skill
	_dash_hit.clear()
	Sfx.play(&"skill_leap")
	Sfx.play(&"charger_roar", -8.0)
	player.camera_rig.add_trauma(0.15)


# 음파 탐지: 주변 적을 한동안 노출시킨다(벽 너머 윤곽, 받는 피해 증가).
func _cast_sonar(skill: SkillData) -> void:
	var center := player.global_position + Vector3.UP * 1.0
	var found := 0
	for entity in CombatQuery.entities_in_radius(player.get_world_3d(), center, skill.radius, false):
		if entity is Enemy and (entity as Enemy).is_alive():
			(entity as Enemy).status.expose(skill.linger)
			found += 1
	CombatFx.ring(player, player.global_position + Vector3.UP * 0.2, minf(skill.radius, 14.0), skill.color, 0.7)
	Sfx.play(&"tele_parry", -6.0)
	GameEvents.notify("음파 탐지 — 주변 %dm 안에서 적 %d 감지" % [int(skill.radius), found] if found > 0
		else "음파 탐지 — 주변 %dm 안에 적이 없다" % int(skill.radius), GameEvents.NoticeKind.INFO)


# 포자낭 심기: 조준한 땅(사거리 안)에 포자낭을 심는다. 터지는 것은 SkillZone이 정한다.
func _cast_mine(skill: SkillData) -> void:
	var aim := player.get_aim_transform()
	var to := aim.origin - aim.basis.z * skill.distance
	var q := PhysicsRayQueryParameters3D.create(aim.origin, to, CombatLayers.WORLD)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	var at: Vector3 = hit.position if not hit.is_empty() else to
	place_zone(SkillZone.Mode.MINE, skill, at)
	Sfx.play(&"spit_charge", -4.0)


## 포자낭이 터진다: 넓은 범위 피해·넉백·경직·화상
func mine_explode(skill: SkillData, position: Vector3) -> void:
	if not is_instance_valid(player) or not player.is_inside_tree():
		return
	var center := position + Vector3.UP * 0.5
	for entity in CombatQuery.entities_in_radius(player.get_world_3d(), center, skill.radius):
		var dir: Vector3 = entity.global_position - position
		dir.y = 0.0
		_hit_entity(entity, _skill_damage(skill, entity.global_position, dir.normalized()))
	CombatFx.explosion(player, position, skill.radius, skill.color)
	Sfx.play_at(&"sac_burst", position)
	Sfx.play_at(&"explosion", position, -4.0)
	Hearing.emit(player.get_tree(), position, 30.0, player, Hearing.Kind.EXPLOSION)


# 이끼 재생: 출혈을 멎게 하고 시간에 걸쳐 회복한다.
func _cast_regen(skill: SkillData) -> void:
	player.status.clear_type(StatusEffects.Type.BLEED)
	player.start_regen(skill.heal_amount, skill.duration)
	CombatFx.ring(player, player.global_position + Vector3.UP * 0.1, 1.4, skill.color, 0.6)
	Sfx.play(&"heal_chime")


# 사마귀 낫: 들고 있는 무기와 상관없이 앞쪽 부채꼴을 연달아 벤다.
func _cast_slash(skill: SkillData) -> void:
	_slash_once(skill)
	for i in range(1, maxi(skill.hits, 1)):
		_pending_slashes.append({"skill": skill, "left": SLASH_INTERVAL * i})


func _update_slashes(delta: float) -> void:
	var keep: Array[Dictionary] = []
	var due: Array[Dictionary] = []
	for s in _pending_slashes:
		s.left = float(s.left) - delta
		if float(s.left) <= 0.0:
			due.append(s)
		else:
			keep.append(s)
	_pending_slashes = keep
	for s in due:
		if is_instance_valid(player) and player.alive:
			_slash_once(s.skill)


func _slash_once(skill: SkillData) -> void:
	var fwd := _flat_forward()
	var center := player.global_position + Vector3.UP * 0.9
	for entity in CombatQuery.entities_in_radius(player.get_world_3d(), center, skill.distance):
		var to: Vector3 = entity.global_position - player.global_position
		to.y = 0.0
		if to.length() > 0.4 and rad_to_deg(fwd.angle_to(to)) > skill.arc_deg:
			continue
		var dir := to.normalized() if to.length_squared() > 0.001 else fwd
		_hit_entity(entity, _skill_damage(skill, entity.global_position + Vector3.UP * 0.5, dir))
		CombatFx.impact(player, entity.global_position + Vector3.UP * 0.6, skill.color, 0.14, 0.18)
	var tip := player.global_position + Vector3.UP * 1.1 + fwd * (skill.distance * 0.6)
	CombatFx.tracer(player, tip - fwd.cross(Vector3.UP) * 1.1, tip + fwd.cross(Vector3.UP) * 1.1, skill.color, 0.03, 0.12)
	Sfx.play(&"spin_slash", -2.0)


# --- 2지역 세디아 몬스터 분석 스킬 ---

# 가시 갑옷: 한동안 나를 근접으로 때린 적에게 가시를 되돌린다(Player.receive_enemy_attack이 부른다).
func _cast_thorns(skill: SkillData) -> void:
	player.thorns_left = skill.duration
	player.thorns_skill = skill
	CombatFx.ring(player, player.global_position + Vector3.UP * 0.5, 1.5, skill.color, 0.6)
	Sfx.play(&"skill_shield")


## 가시 갑옷이 근접 공격한 적을 찌른다.
func thorns_reflect(attacker: Enemy, skill: SkillData) -> void:
	if attacker == null or not is_instance_valid(attacker) or not attacker.is_alive():
		return
	var dir := attacker.global_position - player.global_position
	dir.y = 0.0
	var info := _skill_damage(skill, attacker.global_position + Vector3.UP * attacker.eye_height * 0.6, dir.normalized())
	_hit_entity(attacker, info)
	CombatFx.impact(player, attacker.global_position + Vector3.UP * attacker.eye_height * 0.6, skill.color, 0.2, 0.2)
	Sfx.play(&"melee_hit", -4.0, 1.4)


# 독침 쏘기: 조준한 곳으로 곧게 날아가 처음 맞은 적 하나에 박힌다(약점 배율 적용).
func _cast_venom(skill: SkillData) -> void:
	var aim := player.get_aim_transform()
	var dir := -aim.basis.z
	var origin := aim.origin
	var to := origin + dir * skill.distance
	var q := PhysicsRayQueryParameters3D.create(origin, to, CombatLayers.PLAYER_ATTACK_MASK, [player.get_rid()])
	q.collide_with_areas = true
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	var end := to
	if not hit.is_empty():
		end = hit.position
		var hb := hit.collider as Hurtbox
		if hb:
			var result := hb.hit(_skill_damage(skill, hit.position, dir))
			player.weapons.handle_hit_result(result)
	CombatFx.tracer(player, origin + dir * 0.5 + Vector3.DOWN * 0.15, end, skill.color, 0.03, 0.2)
	CombatFx.impact(player, end, skill.color, 0.12, 0.15)
	Sfx.play(&"spear_whoosh", -2.0, 1.4)


# 모래 숨기: 땅속에 숨는다(무적, 보이지 않음). 끝나면 솟구친다(_burrow_erupt).
func _cast_burrow(skill: SkillData) -> void:
	player.start_burrow(skill.duration)
	player.cancel_sprint()
	_burrow_skill = skill
	CombatFx.explosion(player, player.global_position + Vector3.UP * 0.2, 1.4, skill.color)
	Sfx.play(&"mud_dive")


func _burrow_erupt(skill: SkillData) -> void:
	if not is_instance_valid(player) or not player.alive:
		return
	var center := player.global_position + Vector3.UP * 0.5
	for entity in CombatQuery.entities_in_radius(player.get_world_3d(), center, skill.radius):
		var dir: Vector3 = entity.global_position - player.global_position
		dir.y = 0.0
		var info := _skill_damage(skill, entity.global_position, dir.normalized())
		_hit_entity(entity, info)
	CombatFx.explosion(player, player.global_position + Vector3.UP * 0.3, skill.radius, skill.color)
	Sfx.play(&"mud_burst")
	player.camera_rig.add_trauma(0.2)
	Hearing.emit(player.get_tree(), center, 20.0, player, Hearing.Kind.IMPACT)


# --- 공명 장치 기본 기록: 치유 스킬(사장님 결정: 「봉합」 대신) ---

# 치유: 단계마다 이름과 방식이 다르다(SkillEvolution.HEAL_STAGES). 재생은 서서히, 회복은 바로, 부활은 크게 회복하고
# 잠깐 쓰러지지 않으며, 완전회복은 HP를 모두 채운다. 화상 중에는 덜 회복한다. 상태이상은 풀지 않는다(사장님 결정: 저절로 풀림).
func _cast_heal(skill: SkillData) -> void:
	player.begin_heal_cast(skill.cast_time)
	player.heal_ratio(skill.heal_instant_ratio)
	if skill.heal_over_time_ratio > 0.0:
		player.start_regen(player.stats.max_hp * skill.heal_over_time_ratio, skill.duration)
	if skill.last_stand_time > 0.0:
		player.start_last_stand(skill.last_stand_time)
	CombatFx.ring(player, player.global_position + Vector3.UP * 0.1, 1.4, skill.color, 0.6)
	Sfx.play(&"heal_chime")


# --- 공명 장치 기본 기록: 패리(사장님 결정) ---

# 패리: 짧은 받아치기 자세를 잡는다. 그 사이 들어온 보스가 아닌 적의 공격은 피해 없이 받아치고(Player.receive_enemy_attack·
# receive_area_damage), 그 피해의 20%를 공격한 적에게 돌려준다(parry_reflect). 들고 있는 무기와 상관없이 쓴다.
func _cast_parry(skill: SkillData) -> void:
	player.start_parry(parry_window(skill))
	CombatFx.ring(player, player.global_position + Vector3.UP * 1.0, 1.1, skill.color, maxf(skill.duration, 0.2))
	Sfx.play(&"block", -8.0, 1.5)


## 패리 자세 시간(초): 스킬 기본 시간 + 근접 칸 무기의 보너스(특성 「균형 잡힌 날」 +0.05초, WeaponItem.parry_bonus)
func parry_window(skill: SkillData) -> float:
	var item: WeaponItem = player.weapons.melee_item if player and player.weapons else null
	return skill.duration + (item.parry_bonus() if item else 0.0)


## 패리로 받아친 공격 피해의 몫(amount)을 공격한 적에게 돌려준다. 방어력·부위와 상관없이 그 양 그대로 들어간다.
func parry_reflect(attacker: Enemy, amount: float) -> void:
	if attacker == null or not is_instance_valid(attacker) or not attacker.is_alive() or amount <= 0.0:
		return
	var at := attacker.global_position + Vector3.UP * attacker.eye_height * 0.6
	var dir := attacker.global_position - player.global_position
	dir.y = 0.0
	var info := DamageInfo.create(amount, DamageInfo.Kind.SKILL, player)
	info.hit_position = at
	info.direction = dir.normalized() if dir.length_squared() > 0.0001 else _flat_forward()
	info.ignore_zones = true
	info.ignore_defense = true
	_hit_entity(attacker, info)
	CombatFx.impact(player, at, Color(1.0, 0.82, 0.2), 0.22, 0.2)
