class_name PrisonHints
extends Node3D
## 세비(감옥)의 힌트(사장님 말 "약간씩 힌트를 줘"). 한꺼번에 다 알려 주지 않고 상황에 맞춰 한 줄씩:
##  - 처음 한 번 힌트(FIRST): 감방을 처음 나설 때, 처음 「?」가 떴을 때, 처음 들켰을 때, 처음 추격자가 나왔을 때,
##    처음 환기구·사물함 가까이 갔을 때, 빈 감방에 처음 들어갔을 때, 마당에 처음 나갔을 때, 곧은 정문 길 들머리에 다가갔을 때.
##    본 힌트는 이야기 기록(GameState.story_flag)에 남아 저장되고 다시 뜨지 않는다.
##  - 붙잡힐 때마다(교도관에게 쓰러질 뻔해 끌려와도) 한 단계씩 더 자세해진다(CAUGHT_TIERS: 방향 → 숨을 곳 → 구체적인 길).
##    몇 번 붙잡혔는지도 이야기 기록(prison_caught_1..4)에 남는다.
##  - 길 안내 표지판(SIGNS): 갈림길 벽에 「↑ 마당 · 정문」 같은 글과 화살표(어둠 속에서도 보이게 빛난다).
## 힌트 글은 11살이 읽기 쉬운 짧은 말로 쓴다.

signal hint_shown(id: StringName, text: String)

const FLAG_PREFIX := "prison_hint_"
const CAUGHT_PREFIX := "prison_caught_"
const MAX_TIER := 4
const CHECK_EVERY := 0.25
## 환기구·사물함·곧은 길 들머리에 「가까이」 간 거리(m)
const NEAR_VENT := 6.0
const NEAR_LOCKER := 4.0
const NEAR_ROAD := 16.0

## 붙잡힌 횟수(1..MAX_TIER)마다 보여 주는 힌트: 1번째 방향만 / 2~3번째 숨을 곳 / 그 뒤 구체적인 길
const CAUGHT_TIERS := [
	"힌트: 정문은 북쪽 끝이야. 나침반의 해골이 정문 앞 광장을 가리켜.",
	"힌트: 숨을 곳 — 빈 감방, 환기구, 사물함 안, 어두운 구석(웅크리기). 교도관은 감방과 환기구에 못 들어와.",
	"힌트: 추격자(「!!」)는 감방이나 환기구에 들어가면 놓쳐. 복도 끝 환기구로 기어가면 교도관 없이 은신처와 작업장까지 갈 수 있어.",
	"힌트: 길 — 감방 복도 동쪽 끝 환기구 → 작업장 → 북쪽 문 → 마당 → 가운데 곧은 길 → 정문. 곧은 길 옆 환기구 구멍에서 스태미나를 채우고 쉬지 말고 달려.",
]

## 길 안내 표지판: [칸, 붙는 벽(N·S·E·W), 높이(m), 글]. 글은 표지판을 마주 본 사람 기준 화살표다.
const SIGNS := [
	[Vector2i(6, 19), "N", 2.2, "← 식당 · 정문 (큰길)\n환기구 → (몰래 가는 길)"],
	[Vector2i(3, 17), "N", 3.5, "↑ 식당 · 마당 · 정문"],
	[Vector2i(1, 17), "N", 1.9, "↑ 환기구: 식당 (웅크려서)"],
	[Vector2i(7, 19), "E", 1.9, "↑ 환기구: 은신처 · 작업장 (웅크려서)"],
	[Vector2i(3, 13), "N", 3.5, "↑ 마당 · 정문"],
	[Vector2i(11, 13), "N", 3.5, "↑ 마당 · 정문"],
	[Vector2i(6, 11), "N", 3.0, "정문 길 →\n들어서면 모든 교도관이 쫓아온다!"],
	[Vector2i(8, 11), "N", 3.0, "← 정문 길\n들어서면 모든 교도관이 쫓아온다!"],
	[Vector2i(6, 11), "S", 1.9, "↑ 숨 고르는 환기구 (웅크려서)"],
]

var world: Node3D
var player: Player
## 이번에 보여 준 힌트(시험용, 차례대로)
var shown: Array[StringName] = []

var _check: float = 0.0
var _left_start: bool = false


func _ready() -> void:
	_build_signs()


## 처음 한 번 힌트 id를 이미 봤는지
static func seen(id: StringName) -> bool:
	return GameState.story_flag(StringName(FLAG_PREFIX + String(id)))


## 지금까지 붙잡힌 단계(0..MAX_TIER, 저장에 남는다)
static func caught_tier() -> int:
	var n := 0
	for i in range(1, MAX_TIER + 1):
		if GameState.story_flag(StringName(CAUGHT_PREFIX + str(i))):
			n = i
	return n


## 처음 한 번 힌트를 보여 준다(이미 봤으면 false).
func show_once(id: StringName, text: String) -> bool:
	if seen(id):
		return false
	GameState.set_story_flag(StringName(FLAG_PREFIX + String(id)))
	_show(id, text)
	return true


func _show(id: StringName, text: String) -> void:
	shown.append(id)
	GameEvents.notify(text, GameEvents.NoticeKind.INFO)
	hint_shown.emit(id, text)


## 붙잡혔다(PrisonWorld.on_player_caught): 단계를 하나 올리고 그 단계의 힌트를 보여 준다.
func on_caught() -> void:
	var tier := mini(caught_tier() + 1, MAX_TIER)
	GameState.set_story_flag(StringName(CAUGHT_PREFIX + str(tier)))
	_show(StringName("caught_%d" % tier), String(CAUGHT_TIERS[tier - 1]))


func _key(action: StringName) -> String:
	return Settings.binding_text(action)


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0 or player == null or not is_instance_valid(player) or not player.alive:
		return
	_check = CHECK_EVERY
	var p := Vector2(player.global_position.x, player.global_position.z)
	var c := PrisonLayout.cell_at(p)
	var k := PrisonLayout.kind_at(c)
	if k == "S":
		_left_start = false
	elif not _left_start:
		_left_start = true
		if PrisonLayout.area_at(p) == &"cell_block":
			show_once(&"leave_cell", "창살 틈으로 빠져나왔다. 천장 등 밑은 밝아서 잘 들켜 — 어두운 데로 다니자.")
	if k == "c":
		show_once(&"cell_safe", "빈 감방 안은 안전해. 교도관은 감방 안까지 못 들어오고, 쫓던 교도관도 곧 포기해.")
	if k == "Y":
		show_once(&"yard", "마당은 감시탑 탐조등이 훑어. 밝은 원 밖으로, 상자 뒤로 다녀.")
	var mouth := PrisonLayout.cell_center(PrisonLayout.ROAD_MOUTH)
	if k == "Y" and p.distance_to(mouth) < NEAR_ROAD:
		show_once(&"road", "가운데 곧은 길이 정문으로 가. 들어서면 감옥의 모든 교도관이 쫓아와! 스태미나를 꽉 채우고 들어가.")
	if k != "V" and _near_kind(c, "V", p, NEAR_VENT):
		show_once(&"vent", "낮은 환기구다. 웅크리면(%s) 들어갈 수 있고, 교도관은 못 따라와." % _key(&"crouch"))
	if _near_locker(p):
		show_once(&"locker", "사물함 안에 들어가 서 있으면 손전등에 안 보여.")
	if world == null:
		return
	var chase: PrisonChase = world.get(&"chase")
	var alarm: PrisonAlarm = world.get(&"alarm")
	if chase and chase.is_active():
		show_once(&"chaser", "「!!」 추격자는 닿으면 붙잡혀! 멈추지 말고 달려 — 구르기(%s)로 빠져나갈 수 있어. 감방·환기구에 들어가면 놓쳐." % _key(&"dodge"))
	elif alarm and alarm.is_active():
		show_once(&"spotted", "들켰다! 감방·환기구·사물함에 숨거나 멀리 달아나. 한동안 안 보이면 경보가 풀려.")
	elif _anyone_suspicious():
		show_once(&"suspicious", "머리 위 「?」는 교도관이 수상해한다는 뜻이야. 웅크리고(%s) 불빛 밖으로 비켜 서!" % _key(&"crouch"))


func _anyone_suspicious() -> bool:
	for e in get_tree().get_nodes_in_group(Hearing.ENEMY_GROUP):
		var g := e as PrisonGuard
		if g and g.is_alive() and g.is_suspicious():
			return true
	return false


## 둘레 칸 가운데 kind 칸이 있고, 그 칸 가운데까지 dist m 안인지
func _near_kind(c: Vector2i, kind: String, p: Vector2, dist: float) -> bool:
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var n := c + Vector2i(dx, dz)
			if PrisonLayout.kind_at(n) != kind:
				continue
			# 칸 사각형까지의 거리
			var ctr := PrisonLayout.cell_center(n)
			var half := PrisonLayout.CELL * 0.5
			var q := Vector2(clampf(p.x, ctr.x - half, ctr.x + half), clampf(p.y, ctr.y - half, ctr.y + half))
			if q.distance_to(p) <= dist:
				return true
	return false


func _near_locker(p: Vector2) -> bool:
	for i in PrisonLayout.LOCKERS.size():
		if PrisonLayout.locker_rect(i).get_center().distance_to(p) <= NEAR_LOCKER:
			return true
	return false


# --- 길 안내 표지판 ---

## 표지판 i의 자리와 바라보는 쪽(바깥쪽, x z)
static func sign_place(i: int) -> Dictionary:
	var spec: Array = SIGNS[i]
	var c: Vector2i = spec[0]
	var ctr := PrisonLayout.cell_center(c)
	var half := PrisonLayout.CELL * 0.5 - 0.06
	var out := Vector2.ZERO
	match String(spec[1]):
		"N":
			out = Vector2(0, -1)
		"S":
			out = Vector2(0, 1)
		"E":
			out = Vector2(1, 0)
		"W":
			out = Vector2(-1, 0)
	var at := ctr + out * half
	return {"at": Vector3(at.x, float(spec[2]), at.y), "facing": -out, "text": String(spec[3])}


func _build_signs() -> void:
	for i in SIGNS.size():
		var pl := sign_place(i)
		var facing: Vector2 = pl.facing
		var l := Label3D.new()
		l.name = "Sign_%d" % i
		l.text = pl.text
		l.font_size = 72
		l.pixel_size = 0.0075
		l.outline_size = 14
		l.modulate = Color(1.0, 0.86, 0.45)
		l.outline_modulate = Color(0.05, 0.04, 0.03)
		l.double_sided = false
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = pl.at
		# Label3D는 +Z 쪽에서 읽힌다: 바라보는 쪽(facing)으로 돌린다.
		l.rotation.y = atan2(facing.x, facing.y)
		add_child(l)
		# 글 뒤의 어두운 판(벽에서 조금 띄운다)
		var plate := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var lines := String(pl.text).split("\n").size()
		bm.size = Vector3(4.2, 0.62 * float(lines) + 0.2, 0.04)
		plate.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.1, 0.09, 0.08)
		plate.material_override = m
		plate.position = pl.at - Vector3(facing.x, 0, facing.y) * 0.03
		plate.rotation.y = l.rotation.y
		plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(plate)
