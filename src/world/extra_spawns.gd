class_name ExtraSpawns
extends Node3D
## 새 종의 야외 무리(1지역 퍼시 외곽권, 2지역 세디아). 기존 무리 표(FieldLayout·DesertLayout)와 따로 둔다.
## 자리는 "지역 크기에 대한 비율 좌표"(-1..1, 지도 가운데가 0, 가장자리가 ±1)로 적는다.
## 지역이 시작할 때 RegionWorld가 비율 × 지역 반쪽 크기(map_half_size)로 실제 자리를 정하므로,
## 지역 크기가 바뀌어도(넓히기) 같은 비율의 자리에 생긴다. 물속이면 가까운 마른 땅으로 옮긴다.
## 규칙은 야외 무리와 같다: 휴식하면 다시 나타나고, 쓰러지면 교전 중이던 무리만 처음으로 돌아간다(GameWorld).
## 멀리 떨어진 무리는 멈춰 두고, 다 쓰러진 무리는 시간(EncounterGroup.RESPAWN_SECONDS)이 지나 플레이어가 멀리 있고
## 그 자리를 보고 있지 않을 때 다시 나타난다.

const ACTIVE_DISTANCE := 110.0
## 다시 생기는 시간은 EncounterGroup.RESPAWN_SECONDS 한 곳에서 정한다. 이 거리 안이면 다시 생기지 않는다.
const RESPAWN_DISTANCE := 80.0
const CHECK_INTERVAL := 1.0

## 지역 id → [[비율 x, 비율 z, 구성, 설정], ...]. 구성·설정은 FieldLayout.ENCOUNTERS와 같다
## (구성 [[종 id, 수], [종 id, 수, "night"|"day"]], 설정 {spread, cond, ambush}).
const SPAWNS := {
	&"percy_outskirts": [
		# 그늘 숲(밤): 그늘 올빼미가 소리 없이 내리꽂힌다.
		[-0.28, -0.55, [[&"gloom_owl", 2]], {"cond": "night", "spread": 5.0}],
		[-0.43, -0.62, [[&"gloom_owl", 1]], {"cond": "night"}],
		[-0.16, -0.70, [[&"gloom_owl", 1]], {"cond": "night"}],
		# 그늘 숲 바닥: 덩굴 아귀꽃(꽃인 척 숨어 있다)
		[-0.23, -0.47, [[&"snap_vine", 1]], {}],
		[-0.37, -0.59, [[&"snap_vine", 1]], {}],
		[-0.31, -0.40, [[&"snap_vine", 1]], {}],
		# 강가: 강 가재(집게로 막고 되받아친다)
		[-0.115, -0.31, [[&"river_crayfish", 1]], {}],
		[-0.08, 0.47, [[&"river_crayfish", 2]], {"spread": 3.0}],
		[-0.06, 0.20, [[&"river_crayfish", 1]], {}],
	],
	&"sedia": [
		# 모래 언덕 바다(낮): 모래 도마뱀
		[0.125, 0.125, [[&"sand_lizard", 2]], {"cond": "day", "spread": 4.0}],
		[-0.19, 0.44, [[&"sand_lizard", 1]], {"cond": "day"}],
		[0.25, 0.375, [[&"sand_lizard", 2]], {"cond": "day", "spread": 4.0}],
		# 언덕과 바위 탁자(밤): 사막 여우
		[-0.375, 0.25, [[&"dune_fox", 2]], {"cond": "night", "spread": 4.0}],
		[-0.5, -0.125, [[&"dune_fox", 1]], {"cond": "night"}],
		[0.19, 0.06, [[&"dune_fox", 2]], {"cond": "night", "spread": 4.0}],
		# 무너진 신전: 모래 풍뎅이, 석상 수호자, 밤에는 미라 사제
		[0.41, -0.29, [[&"sand_scarab", 2]], {"spread": 3.0}],
		[0.25, -0.19, [[&"sand_scarab", 1]], {}],
		[0.36, -0.31, [[&"stone_guardian", 1]], {}],
		[0.39, -0.19, [[&"mummy_priest", 1], [&"bandage_mummy", 2]], {"cond": "night", "spread": 3.0}],
		# 바위 탁자 대지와 동쪽 모래밭: 사막 고블린 야영 무리
		[-0.31, -0.375, [[&"desert_goblin", 3]], {"spread": 3.0}],
		[0.56, 0.25, [[&"desert_goblin", 2]], {"spread": 3.0}],
	],
}

var groups: Array[EncounterGroup] = []
var _region: RegionWorld
var _stale: Dictionary = {}
var _clock: float = 0.0
var _check: float = 0.0
var _was_night: bool = false


static func has_spawns(region_id: StringName) -> bool:
	return SPAWNS.has(region_id) and not (SPAWNS[region_id] as Array).is_empty()


## 비율 좌표 → 실제 자리(x, z)
static func to_world(ratio: Vector2, half_size: float) -> Vector2:
	return ratio * half_size


func build(region: RegionWorld) -> void:
	_region = region
	_was_night = _is_night()
	var half := region.map_half_size()
	var i := 0
	for spec: Array in SPAWNS.get(region.region_id(), []):
		var ratio := Vector2(float(spec[0]), float(spec[1]))
		var mix: Array = spec[2]
		var opts: Dictionary = spec[3]
		var p := _dry_spot(region, to_world(ratio, half))
		var g := EncounterGroup.new()
		g.name = "Extra_%s_%d" % [String((mix[0] as Array)[0]), i]
		g.mix = mix
		g.ambush = bool(opts.get("ambush", false))
		g.condition = String(opts.get("cond", ""))
		g.is_night = _is_night
		var total := 0
		for m: Array in mix:
			total += int(m[1])
		g.spread = float(opts.get("spread", 3.0 if total > 1 else 0.0))
		g.position = region.ground_point(p)
		g.rotation.y = float(i) * 2.39
		add_child(g)
		groups.append(g)
		i += 1


## 물속이거나 세울 수 없는 자리면 둘레에서 가장 가까운 마른 땅을 찾는다.
static func _dry_spot(region: RegionWorld, p: Vector2) -> Vector2:
	if region.is_spawnable(p):
		return p
	for r: float in [4.0, 8.0, 12.0, 18.0, 26.0]:
		for k in 8:
			var a := TAU * float(k) / 8.0
			var q := p + Vector2(cos(a), sin(a)) * r
			if region.is_spawnable(q):
				return q
	return p


func _is_night() -> bool:
	return _region != null and _region.day_night != null and _region.day_night.is_night()


func _process(delta: float) -> void:
	_clock += delta
	_check -= delta
	if _check > 0.0:
		return
	_check = CHECK_INTERVAL
	var players := get_tree().get_nodes_in_group(&"player")
	if players.is_empty():
		return
	var viewer := players[0] as Node3D
	var p := viewer.global_position
	var night := _is_night()
	if night != _was_night:
		_was_night = night
		for g in groups:
			if g.has_time_condition():
				_stale[g] = true
	var now := GameState.play_time
	for g in groups:
		var d := Vector2(p.x - g.global_position.x, p.z - g.global_position.z).length()
		# 낮·밤이 바뀌면 처음 그대로인 무리만 새 구성으로 바꾼다(쓰러뜨린 무리는 다시 생기는 시간을 기다린다).
		if _stale.has(g) and not g.is_engaged():
			if not g.is_pristine():
				_stale.erase(g)
			elif d > RESPAWN_DISTANCE and not g.seen_by(viewer, RESPAWN_DISTANCE):
				_stale.erase(g)
				g.reset()
		var active := d < ACTIVE_DISTANCE or g.is_engaged()
		for e in g.members:
			if is_instance_valid(e):
				e.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
		g.update_wiped(now)
		if g.respawn_due(now) and not g.seen_by(viewer, RESPAWN_DISTANCE):
			g.reset()
