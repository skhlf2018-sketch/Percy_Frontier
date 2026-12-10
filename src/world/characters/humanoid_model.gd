class_name HumanoidModel
extends Node3D
## 절차적 인물 모델(캐릭터 생성 미리보기, 퍼시 주민). 기획서 §23.1 "사실적 재질과 조명의 스타일화된 리얼리즘".
## 몸은 RigBuilder의 관(loft)으로 둥글게 만들고 뼈대에 입힌다: 머리(눈·눈꺼풀·눈썹·코·입술·귀), 외투(옷깃, 단추,
## 주름진 자락, 소매 끝단), 허리띠와 버클, 가방끈과 가방, 바지와 장화, 손가락이 있는 손.
## 재질은 생물 재질(피부의 빛 번짐, 천·가죽·금속의 결)을 그대로 쓴다. 외형은 사전(appearance)으로 정하고,
## 같은 외형의 모델은 한 번만 만들어 나눠 쓴다. 숨쉬기·팔 흔들기·고개 돌리기·말하기 몸짓은 뼈를 돌려 만든다.
## 좌표: 앞 = +Z(주민이 바라보는 쪽), 위 = +Y, 원점 = 발밑.

const K := CreatureMaterials.Kind

const SKIN_TONES: Array[Color] = [
	Color(0.96, 0.8, 0.68), Color(0.9, 0.7, 0.55), Color(0.76, 0.55, 0.4), Color(0.55, 0.38, 0.27), Color(0.99, 0.88, 0.8),
]
const HAIR_COLORS: Array[Color] = [
	Color(0.1, 0.09, 0.08), Color(0.33, 0.21, 0.12), Color(0.72, 0.56, 0.3), Color(0.86, 0.86, 0.9),
	Color(0.58, 0.16, 0.12), Color(0.22, 0.32, 0.58),
]
const OUTFIT_COLORS: Array[Color] = [
	Color(0.3, 0.38, 0.3), Color(0.24, 0.3, 0.42), Color(0.48, 0.34, 0.22), Color(0.55, 0.2, 0.18),
	Color(0.34, 0.34, 0.36), Color(0.72, 0.68, 0.58), Color(0.2, 0.44, 0.46), Color(0.42, 0.28, 0.46),
]
const ACCENT_COLORS: Array[Color] = [
	Color(0.92, 0.55, 0.2), Color(0.3, 0.8, 0.85), Color(0.85, 0.82, 0.3), Color(0.9, 0.3, 0.35), Color(0.9, 0.9, 0.92),
]
const HAIR_STYLES: Array[String] = ["짧은 머리", "묶은 머리", "긴 머리", "짧게 민 머리", "탐사 모자"]
const GEAR_NAMES: Array[String] = ["없음", "탐사 고글", "두건", "반가면"]
const BUILD_NAMES: Array[String] = ["표준", "호리호리", "다부진"]

## 선택지 이름과 개수(캐릭터 생성 화면에서 쓴다)
const OPTIONS := [
	["build", "체형", 3],
	["skin", "피부색", 5],
	["hair_style", "머리 모양", 5],
	["hair_color", "머리 색", 6],
	["outfit", "옷 색", 8],
	["accent", "포인트 색", 5],
	["gear", "장비", 4],
]

const LEATHER := Color(0.27, 0.19, 0.13)
const BOOT := Color(0.2, 0.15, 0.11)
const BRASS := Color(0.62, 0.5, 0.3)
const IRON := Color(0.32, 0.32, 0.34)

## 외형 열쇠 → RigTemplate(같은 외형은 한 번만 만든다)
static var _templates: Dictionary = {}

var appearance: Dictionary = {}
var look_target: Node3D
var talking: bool = false

var _rig: CreatureRig
var _time: float = 0.0
var _phase: float = 0.0
var _head_yaw: float = 0.0
var _talk_blend: float = 0.0


static func default_appearance() -> Dictionary:
	return {"build": 0, "skin": 1, "hair_style": 0, "hair_color": 1, "outfit": 0, "accent": 0, "gear": 1}


static func random_appearance(rng: RandomNumberGenerator) -> Dictionary:
	var a := {}
	for opt in OPTIONS:
		a[opt[0]] = rng.randi() % int(opt[2])
	return a


static func option_label(key: String, index: int) -> String:
	match key:
		"build":
			return BUILD_NAMES[index]
		"hair_style":
			return HAIR_STYLES[index]
		"gear":
			return GEAR_NAMES[index]
	return "%d" % (index + 1)


static func clear_cache() -> void:
	_templates.clear()


func _init(look: Dictionary = {}) -> void:
	appearance = default_appearance()
	appearance.merge(look, true)
	_phase = randf() * TAU


func _ready() -> void:
	rebuild()


func set_appearance(look: Dictionary) -> void:
	appearance.merge(look, true)
	rebuild()


func _get_idx(key: String, count: int) -> int:
	return clampi(int(appearance.get(key, 0)), 0, count - 1)


func rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_rig = template_for(appearance).instantiate()
	add_child(_rig)


## 외형의 모델(뼈대·피부 메시). 같은 외형은 한 번만 만든다. 1인칭 몸(FirstPersonBody)이 그림자용으로도 쓴다.
static func template_for(look: Dictionary) -> RigTemplate:
	var idx: Array[int] = [_idx_of(look, "build", 3), _idx_of(look, "skin", SKIN_TONES.size()),
		_idx_of(look, "hair_style", HAIR_STYLES.size()), _idx_of(look, "hair_color", HAIR_COLORS.size()),
		_idx_of(look, "outfit", OUTFIT_COLORS.size()), _idx_of(look, "accent", ACCENT_COLORS.size()),
		_idx_of(look, "gear", GEAR_NAMES.size())]
	var key := "%d_%d_%d_%d_%d_%d_%d" % idx
	var t: RigTemplate = _templates.get(key)
	if t == null:
		t = _make_template(idx[0], idx[1], idx[2], idx[3], idx[4], idx[5], idx[6])
		_templates[key] = t
	return t


static func _idx_of(look: Dictionary, key: String, count: int) -> int:
	return clampi(int(look.get(key, 0)), 0, count - 1)


## 체형의 너비 배율(표준·호리호리·다부진)
static func build_width(build: int) -> float:
	var widths: Array[float] = [1.0, 0.88, 1.16]
	return widths[clampi(build, 0, 2)]


# --- 모델 만들기 ---

static func _make_template(build: int, skin_i: int, hair_style: int, hair_i: int, outfit_i: int, accent_i: int, gear: int) -> RigTemplate:
	var skin := SKIN_TONES[skin_i]
	var hair := HAIR_COLORS[hair_i]
	var outfit := OUTFIT_COLORS[outfit_i]
	var accent := ACCENT_COLORS[accent_i]
	var w: float = [1.0, 0.88, 1.16][build]
	var b := RigBuilder.new()
	b.fur = 0.0
	_bones(b, w)
	_body(b, w, skin, outfit, accent)
	_head(b, skin, hair)
	_hair(b, hair_style, hair, gear == 2)
	_gear(b, gear, accent, outfit)
	var t := b.build()
	# 머리카락은 털 재질의 윤기만 빌린다(털 껍질은 쓰지 않는다).
	t.fur_mesh = null
	return t


static func _bones(b: RigBuilder, w: float) -> void:
	b.bone(&"root", &"", Vector3(0, 0.95, 0))
	b.bone(&"spine", &"root", Vector3(0, 1.12, 0))
	b.bone(&"chest", &"spine", Vector3(0, 1.32, 0))
	b.bone(&"neck", &"chest", Vector3(0, 1.49, 0))
	b.bone(&"head", &"neck", Vector3(0, 1.57, 0.005))
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		b.bone(StringName("arm_upper_" + sn), &"chest", Vector3(side * 0.2 * w, 1.44, 0.0))
		b.bone(StringName("arm_lower_" + sn), StringName("arm_upper_" + sn), Vector3(side * 0.235 * w, 1.165, -0.01))
		b.bone(StringName("hand_" + sn), StringName("arm_lower_" + sn), Vector3(side * 0.25 * w, 0.93, 0.025))
		b.bone(StringName("leg_upper_" + sn), &"root", Vector3(side * 0.1 * w, 0.93, 0.0))
		b.bone(StringName("leg_lower_" + sn), StringName("leg_upper_" + sn), Vector3(side * 0.105 * w, 0.51, 0.015))
		b.bone(StringName("foot_" + sn), StringName("leg_lower_" + sn), Vector3(side * 0.105 * w, 0.09, 0.0))


## 천 주름: 세로 골(옷자락이 늘어진 결)과 가는 가로 구김을 정점 색 명암으로 낸다.
static func _folds(strength: float, vertical: float = 26.0) -> Callable:
	return func(v: Vector3, n: Vector3, c: Color) -> Color:
		var ang := atan2(n.x, n.z)
		var fold := sin(ang * vertical * 0.25 + SpeciesModels.noise3(v * 6.0) * 2.0)
		var crease := SpeciesModels.noise3(Vector3(v.x * 9.0, v.y * 30.0, v.z * 9.0))
		var k := 1.0 + fold * strength * 0.5 + crease * strength * 0.35
		return Color(c.r * k, c.g * k, c.b * k, c.a)


static func _body(b: RigBuilder, w: float, skin: Color, outfit: Color, accent: Color) -> void:
	var coat := outfit
	var coat_dark := outfit.darkened(0.22)
	var pants := outfit.darkened(0.5).lerp(Color(0.2, 0.18, 0.16), 0.35)
	var folds := _folds(0.14)
	# 몸통(외투): 골반 → 허리 → 가슴 → 어깨 → 목 밑동. ry는 앞뒤 두께.
	var torso: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 0.97, 0.0), 0.135 * w, 0.095, &"root"),
		RigBuilder.pt(Vector3(0, 1.03, 0.0), 0.148 * w, 0.104, &"root"),
		RigBuilder.pt(Vector3(0, 1.12, 0.005), 0.145 * w, 0.1, &"spine"),
		RigBuilder.pt(Vector3(0, 1.26, 0.01), 0.162 * w, 0.115, &"chest"),
		RigBuilder.pt(Vector3(0, 1.38, 0.0), 0.172 * w, 0.112, &"chest"),
		RigBuilder.pt(Vector3(0, 1.455, -0.005), 0.14 * w, 0.085, &"chest"),
		RigBuilder.pt(Vector3(0, 1.5, 0.0), 0.065, 0.06, &"neck"),
	]
	var front_line := func(v: Vector3, n: Vector3, c: Color) -> Color:
		var col: Color = folds.call(v, n, c)
		# 앞섶: 가운데 여밈 선과 그 옆의 겹친 천 그늘
		if n.z > 0.3 and v.y < 1.43:
			var d := absf(v.x - 0.012)
			col = col.lerp(col.darkened(0.45), smoothstep(0.012, 0.002, d) * 0.8)
			col = col.lerp(col.darkened(0.15), smoothstep(0.05, 0.015, d) * 0.4)
		return col
	b.loft(torso, K.CLOTH, coat, coat_dark, 22, 4, Vector3.BACK, true, false, front_line)
	# 외투 자락: 허리띠 아래로 넓게 퍼지며 주름진다(단면을 물결지게).
	b.section = func(th: float, c: Vector3) -> float:
		var depth := clampf((1.0 - c.y) / 0.36, 0.0, 1.0)
		return 1.0 + sin(th * 9.0 + 0.7) * 0.035 * depth + sin(th * 5.0 + 2.1) * 0.025 * depth
	var skirt: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 1.0, 0.0), 0.153 * w, 0.108, &"root"),
		RigBuilder.pt(Vector3(0, 0.86, 0.0), 0.172 * w, 0.125, &"root"),
		RigBuilder.pt(Vector3(0, 0.72, -0.005), 0.192 * w, 0.14, &"root"),
		RigBuilder.pt(Vector3(0, 0.64, -0.01), 0.2 * w, 0.148, &"root"),
	]
	var hem := func(v: Vector3, n: Vector3, c: Color) -> Color:
		var col: Color = folds.call(v, n, c)
		# 앞트임(다리 사이로 갈라진 자락)과 단 끝의 짙은 띠
		if n.z > 0.5:
			col = col.lerp(col.darkened(0.5), smoothstep(0.02, 0.004, absf(v.x)) * 0.85)
		col = col.lerp(coat_dark.darkened(0.2), smoothstep(0.675, 0.645, v.y) * 0.7)
		return col
	b.loft(skirt, K.CLOTH, coat, coat_dark, 22, 3, Vector3.BACK, false, false, hem)
	b.section = Callable()
	# 옷깃(목을 두르는 세운 깃)과 어깨
	var collar: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 1.44, -0.005), 0.1, 0.085, &"chest"),
		RigBuilder.pt(Vector3(0, 1.5, -0.01), 0.078, 0.07, &"neck"),
		RigBuilder.pt(Vector3(0, 1.535, -0.015), 0.074, 0.066, &"neck"),
	]
	b.loft(collar, K.CLOTH, coat_dark, coat_dark.darkened(0.15), 18, 2, Vector3.BACK, false, false)
	# 단추(앞섶을 따라)
	for i in 4:
		var y := 1.08 + i * 0.09
		var zf := 0.105 + 0.012 * sin(float(i) / 3.0 * PI)
		b.ellipsoid(Vector3(0.03, y, zf), Vector3(0.009, 0.009, 0.005), &"chest" if y > 1.2 else &"spine", K.METAL, BRASS, BRASS)
	# 가슴 주머니 덮개
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(Vector3(side * 0.085 * w, 1.315, 0.112), Vector3(0.045, 0.012, 0.008), &"chest", K.CLOTH, coat_dark, coat_dark)
	# 공명 장치(왼가슴의 작은 빛나는 판)
	var plate := Vector3(-0.085 * w, 1.37, 0.108)
	b.ellipsoid(plate, Vector3(0.032, 0.022, 0.009), &"chest", K.METAL, IRON, IRON)
	b.ellipsoid(plate + Vector3(0, 0, 0.006), Vector3(0.022, 0.013, 0.006), &"chest", K.GLOW, accent.lightened(0.35), accent.lightened(0.35))
	# 허리띠와 버클
	var belt: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0, 1.045, 0.0), 0.157 * w, 0.113, &"root"),
		RigBuilder.pt(Vector3(0, 0.995, 0.0), 0.159 * w, 0.115, &"root"),
	]
	b.loft(belt, K.LEATHER, LEATHER, LEATHER.darkened(0.2), 22, 2, Vector3.BACK, false, false)
	b.ellipsoid(Vector3(0, 1.02, 0.118), Vector3(0.028, 0.026, 0.008), &"root", K.METAL, BRASS, BRASS)
	b.ellipsoid(Vector3(0, 1.02, 0.124), Vector3(0.016, 0.014, 0.004), &"root", K.LEATHER, LEATHER, LEATHER)
	# 가방끈(오른어깨 → 왼허리)과 허리의 가죽 가방
	var strap: Array[RigBuilder.P] = [
		RigBuilder.pt(Vector3(0.12 * w, 1.47, -0.02), 0.022, 0.007, &"chest"),
		RigBuilder.pt(Vector3(0.07 * w, 1.42, 0.098), 0.024, 0.007, &"chest"),
		RigBuilder.pt(Vector3(-0.03 * w, 1.27, 0.122), 0.024, 0.007, &"chest"),
		RigBuilder.pt(Vector3(-0.12 * w, 1.1, 0.105), 0.024, 0.007, &"spine"),
		RigBuilder.pt(Vector3(-0.17 * w, 0.98, 0.06), 0.022, 0.007, &"root"),
	]
	b.loft(strap, K.LEATHER, LEATHER.lightened(0.1), LEATHER, 8, 3, Vector3.BACK)
	var bag := Vector3(-0.19 * w, 0.92, 0.04)
	b.ellipsoid(bag, Vector3(0.04, 0.075, 0.085), &"root", K.LEATHER, LEATHER.lightened(0.15), LEATHER.darkened(0.1))
	b.ellipsoid(bag + Vector3(-0.022, 0.035, 0.0), Vector3(0.026, 0.04, 0.083), &"root", K.LEATHER, LEATHER, LEATHER.darkened(0.2))
	b.ellipsoid(bag + Vector3(-0.042, 0.0, 0.0), Vector3(0.004, 0.012, 0.01), &"root", K.METAL, BRASS, BRASS)
	# 팔: 어깨 → 팔꿈치 → 손목(소매), 끝단은 포인트 색 띠
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var au := StringName("arm_upper_" + sn)
		var al := StringName("arm_lower_" + sn)
		var hd := StringName("hand_" + sn)
		var a0 := b.bone_pos(au)
		var a1 := b.bone_pos(al)
		var a2 := b.bone_pos(hd)
		# 어깨: 몸통과 소매를 잇는 둥근 덮개(가슴뼈에 붙여 팔을 흔들어도 어깨선이 무너지지 않게)
		b.ellipsoid(Vector3(side * 0.165 * w, 1.425, -0.003), Vector3(0.075 * w, 0.05, 0.078), &"chest", K.CLOTH, coat, coat_dark, 16)
		var sleeve: Array[RigBuilder.P] = [
			RigBuilder.pt(a0 + Vector3(-side * 0.012, -0.05, 0), 0.058 * w, 0.062, au),
			RigBuilder.pt(a0 + Vector3(0, -0.09, 0), 0.058 * w, 0.061, au),
			RigBuilder.pt(a0.lerp(a1, 0.5), 0.054 * w, 0.056, au),
			RigBuilder.pt(a1, 0.05 * w, 0.051, al),
			RigBuilder.pt(a1.lerp(a2, 0.5), 0.047 * w, 0.046, al),
			RigBuilder.pt(a2 + Vector3(0, 0.035, 0), 0.045, 0.044, al),
		]
		var sleeve_fn := func(v: Vector3, n: Vector3, c: Color) -> Color:
			var col: Color = folds.call(v, n, c)
			# 팔꿈치 안쪽의 구김
			var e := smoothstep(0.06, 0.0, absf(v.y - a1.y)) * smoothstep(0.0, 0.6, n.z)
			return col.lerp(col.darkened(0.3), e * 0.5 * (0.5 + 0.5 * sin(v.y * 160.0)))
		b.loft(sleeve, K.CLOTH, coat, coat_dark, 14, 3, Vector3.BACK, true, false, sleeve_fn)
		var cuff: Array[RigBuilder.P] = [
			RigBuilder.pt(a2 + Vector3(0, 0.075, 0), 0.05, 0.049, al),
			RigBuilder.pt(a2 + Vector3(0, 0.03, 0), 0.049, 0.048, al),
		]
		b.loft(cuff, K.CLOTH, accent.darkened(0.25), accent.darkened(0.4), 14, 2, Vector3.BACK, false, false)
		_hand(b, a2, side, hd, skin)
	# 다리: 바지(무릎에 구김) + 장화
	for side: float in [-1.0, 1.0]:
		var sn := "l" if side < 0.0 else "r"
		var lu := StringName("leg_upper_" + sn)
		var ll := StringName("leg_lower_" + sn)
		var ft := StringName("foot_" + sn)
		var l0 := b.bone_pos(lu)
		var l1 := b.bone_pos(ll)
		var l2 := b.bone_pos(ft)
		var leg: Array[RigBuilder.P] = [
			RigBuilder.pt(l0 + Vector3(-side * 0.02, 0.04, 0), 0.085 * w, 0.09, &"root"),
			RigBuilder.pt(l0, 0.08 * w, 0.085, lu),
			RigBuilder.pt(l0.lerp(l1, 0.5), 0.068 * w, 0.072, lu),
			RigBuilder.pt(l1, 0.056 * w, 0.06, ll),
			RigBuilder.pt(l1.lerp(l2, 0.45), 0.055 * w, 0.058, ll),
			RigBuilder.pt(l2 + Vector3(0, 0.22, 0), 0.05 * w, 0.052, ll),
		]
		var knee := func(v: Vector3, n: Vector3, c: Color) -> Color:
			var col: Color = folds.call(v, n, c)
			var kd := smoothstep(0.07, 0.0, absf(v.y - l1.y)) * smoothstep(-0.2, 0.6, n.z)
			return col.lerp(col.lightened(0.12), kd * 0.4).lerp(col.darkened(0.3), kd * 0.4 * (0.5 + 0.5 * sin(v.y * 140.0)))
		b.loft(leg, K.CLOTH, pants, pants.darkened(0.15), 14, 3, Vector3.BACK, false, false, knee)
		# 장화: 목(종아리까지) + 발등과 굽 + 밑창
		var boot_top := l2 + Vector3(0, 0.27, 0)
		var shaft: Array[RigBuilder.P] = [
			RigBuilder.pt(boot_top, 0.06 * w, 0.064, ll),
			RigBuilder.pt(boot_top + Vector3(0, -0.02, 0), 0.058 * w, 0.062, ll),
			RigBuilder.pt(l2 + Vector3(0, 0.09, 0), 0.053, 0.056, ft),
			RigBuilder.pt(l2 + Vector3(0, 0.02, 0.0), 0.055, 0.06, ft),
		]
		b.loft(shaft, K.LEATHER, BOOT.lightened(0.08), BOOT, 14, 3, Vector3.BACK, false, true)
		b.loft([
			RigBuilder.pt(l2 + Vector3(0, -0.02, -0.045), 0.045, 0.045, ft),
			RigBuilder.pt(l2 + Vector3(0, -0.035, 0.04), 0.05, 0.042, ft),
			RigBuilder.pt(l2 + Vector3(0, -0.05, 0.13), 0.042, 0.03, ft),
		] as Array[RigBuilder.P], K.LEATHER, BOOT.lightened(0.1), BOOT, 14, 3, Vector3.UP)
		b.ellipsoid(l2 + Vector3(0, -0.078, 0.035), Vector3(0.05, 0.012, 0.115), ft, K.LEATHER, Color(0.12, 0.1, 0.08),
			Color(0.1, 0.08, 0.07))
		b.loft([
			RigBuilder.pt(boot_top + Vector3(0, 0.004, 0), 0.064 * w, 0.068, ll),
			RigBuilder.pt(boot_top + Vector3(0, -0.03, 0), 0.064 * w, 0.068, ll),
		] as Array[RigBuilder.P], K.LEATHER, BOOT.lightened(0.15), BOOT, 14, 2, Vector3.BACK, false, false)


## 손: 손바닥 + 굽은 손가락 넷 + 엄지. 손바닥은 몸 쪽을 본다.
static func _hand(b: RigBuilder, wrist: Vector3, side: float, bone_name: StringName, skin: Color) -> void:
	var palm_col := skin.lerp(Color(0.85, 0.55, 0.5), 0.12)
	b.ellipsoid(wrist + Vector3(0, -0.005, 0), Vector3(0.028, 0.025, 0.033), bone_name, K.SKIN, skin, palm_col)
	b.ellipsoid(wrist + Vector3(0, -0.052, 0.002), Vector3(0.019, 0.046, 0.042), bone_name, K.SKIN, skin, palm_col)
	# 손가락: 끝이 둥근 짧은 관 세 마디, 몸 쪽으로 조금 굽는다.
	for f in 4:
		var z := 0.026 - f * 0.0165
		var base := wrist + Vector3(0.0, -0.084, z)
		var length := 0.062 - absf(f - 1.3) * 0.008
		var r := 0.0085 - f * 0.0005
		b.loft([
			RigBuilder.pt(base, r, r, bone_name),
			RigBuilder.pt(base + Vector3(-side * 0.006, -length * 0.5, 0.0), r * 0.95, r * 0.95, bone_name),
			RigBuilder.pt(base + Vector3(-side * 0.018, -length * 0.9, 0.001), r * 0.85, r * 0.85, bone_name),
		] as Array[RigBuilder.P], K.SKIN, skin, palm_col, 7, 2, Vector3.BACK, false, true)
	var tb := wrist + Vector3(-side * 0.012, -0.03, 0.03)
	b.loft([
		RigBuilder.pt(tb, 0.011, 0.01, bone_name),
		RigBuilder.pt(tb + Vector3(-side * 0.012, -0.028, 0.014), 0.0095, 0.009, bone_name),
		RigBuilder.pt(tb + Vector3(-side * 0.02, -0.05, 0.02), 0.0085, 0.008, bone_name),
	] as Array[RigBuilder.P], K.SKIN, skin, palm_col, 7, 2, Vector3.BACK, false, true)


static func _head(b: RigBuilder, skin: Color, hair: Color) -> void:
	var under := skin.darkened(0.1)
	var blush := skin.lerp(Color(0.85, 0.45, 0.4), 0.18)
	var lip := skin.lerp(Color(0.62, 0.3, 0.28), 0.42)
	# 목
	b.loft([
		RigBuilder.pt(Vector3(0, 1.47, -0.005), 0.055, 0.056, &"neck"),
		RigBuilder.pt(Vector3(0, 1.56, -0.005), 0.05, 0.052, &"head"),
		RigBuilder.pt(Vector3(0, 1.6, -0.01), 0.052, 0.055, &"head"),
	] as Array[RigBuilder.P], K.SKIN, skin, under, 14, 2, Vector3.BACK, false, false)
	# 두개골, 얼굴(턱까지), 광대, 턱끝, 눈두덩
	b.ellipsoid(Vector3(0, 1.705, -0.012), Vector3(0.088, 0.104, 0.1), &"head", K.SKIN, skin, under, 20)
	b.ellipsoid(Vector3(0, 1.632, 0.02), Vector3(0.076, 0.08, 0.08), &"head", K.SKIN, skin, under, 18, Basis.IDENTITY,
		func(v: Vector3, _n: Vector3, c: Color) -> Color:
			# 볼의 옅은 홍조
			var k := smoothstep(0.035, 0.0, Vector2(absf(v.x) - 0.042, v.y - 1.643).length())
			return c.lerp(blush, k * 0.6))
	b.ellipsoid(Vector3(0, 1.576, 0.045), Vector3(0.032, 0.022, 0.03), &"head", K.SKIN, skin, under, 12)
	for side: float in [-1.0, 1.0]:
		# 귀
		b.ellipsoid(Vector3(side * 0.088, 1.665, -0.008), Vector3(0.012, 0.03, 0.021), &"head", K.SKIN, skin, under, 10,
			Basis(Vector3.UP, side * 0.25))
		b.ellipsoid(Vector3(side * 0.092, 1.665, -0.004), Vector3(0.006, 0.018, 0.012), &"head", K.SKIN, under.darkened(0.15),
			under, 8, Basis(Vector3.UP, side * 0.25))
	b.ellipsoid(Vector3(0, 1.703, 0.064), Vector3(0.07, 0.016, 0.03), &"head", K.SKIN, skin, under, 14)
	# 코: 콧등 → 코끝, 콧볼
	b.loft([
		RigBuilder.pt(Vector3(0, 1.684, 0.078), 0.01, 0.009, &"head"),
		RigBuilder.pt(Vector3(0, 1.662, 0.097), 0.011, 0.011, &"head"),
		RigBuilder.pt(Vector3(0, 1.64, 0.108), 0.014, 0.014, &"head"),
		RigBuilder.pt(Vector3(0, 1.631, 0.104), 0.012, 0.009, &"head"),
	] as Array[RigBuilder.P], K.SKIN, skin, blush, 10, 3, Vector3.BACK, false, true)
	for side: float in [-1.0, 1.0]:
		b.ellipsoid(Vector3(side * 0.014, 1.632, 0.097), Vector3(0.009, 0.008, 0.009), &"head", K.SKIN, blush, skin, 8)
		b.ellipsoid(Vector3(side * 0.007, 1.627, 0.103), Vector3(0.0035, 0.0025, 0.0035), &"head", K.SKIN, Color(0.15, 0.08, 0.07),
			Color(0.15, 0.08, 0.07), 6)
	# 입술과 입 선
	b.ellipsoid(Vector3(0, 1.603, 0.092), Vector3(0.022, 0.006, 0.01), &"head", K.SKIN, lip, lip, 10)
	b.ellipsoid(Vector3(0, 1.594, 0.09), Vector3(0.019, 0.006, 0.01), &"head", K.SKIN, lip.lightened(0.05), lip, 10)
	b.ellipsoid(Vector3(0, 1.599, 0.098), Vector3(0.019, 0.002, 0.004), &"head", K.SKIN, Color(0.25, 0.12, 0.1),
		Color(0.25, 0.12, 0.1), 8)
	# 눈(흰자 + 홍채 + 동공), 윗눈꺼풀, 눈썹
	var iris := hair.lerp(Color(0.3, 0.22, 0.14), 0.5)
	for side: float in [-1.0, 1.0]:
		var ep := Vector3(side * 0.033, 1.674, 0.078)
		b.eye(ep, 0.0135, &"head", Vector3(side * 0.08, 0.0, 1.0), iris, Color(0.9, 0.88, 0.84), 0.35, 0.62)
		b.ellipsoid(ep + Vector3(0, 0.01, 0.004), Vector3(0.018, 0.0065, 0.013), &"head", K.SKIN, skin, under, 10)
		b.ellipsoid(ep + Vector3(0, -0.011, 0.003), Vector3(0.016, 0.004, 0.011), &"head", K.SKIN, under, under, 8)
		b.ellipsoid(Vector3(side * 0.036, 1.697, 0.094), Vector3(0.022, 0.0045, 0.008), &"head", K.FUR, hair.darkened(0.15),
			hair.darkened(0.15), 8, Basis(Vector3.BACK, side * -0.12))


## 머리카락: 결(가는 줄무늬)이 보이도록 정점 색에 결을 넣는다.
static func _hair_fn(col: Color) -> Callable:
	return func(v: Vector3, n: Vector3, _c: Color) -> Color:
		var streak := sin(atan2(v.x, v.z - 0.02) * 55.0 + SpeciesModels.noise3(v * 25.0) * 3.0)
		var k := 0.88 + 0.12 * streak + 0.18 * smoothstep(0.2, 0.9, n.y)
		return Color(col.r * k, col.g * k, col.b * k)


static func _hair(b: RigBuilder, style: int, col: Color, hooded: bool) -> void:
	var fn := _hair_fn(col)
	var c := Vector3(0, 1.712, -0.014)
	if hooded:
		# 두건이 머리를 다 덮는다.
		return
	# 뒤통수와 목덜미를 덮는 머리(얼굴과 귀 앞은 비운다)
	if style != 3:
		b.ellipsoid(Vector3(0, 1.69, -0.032), Vector3(0.093, 0.102, 0.093), &"head", K.FUR, col, col.darkened(0.3), 18,
			Basis.IDENTITY, fn)
	# 머리 덮개: 정수리와 뒤통수를 덮고 이마 위에서 끝난다. 이마 쪽은 앞머리로 조금 내린다.
	var cap := func(scale: float, low: float) -> void:
		b.section = func(th: float, _c2: Vector3) -> float:
			return 1.0 + sin(th * 11.0) * 0.015
		b.loft([
			RigBuilder.pt(c + Vector3(0, -0.035, -0.035), 0.094 * scale, 0.11 * scale, &"head"),
			RigBuilder.pt(c + Vector3(0, 0.0, 0.01), 0.097 * scale, 0.112 * scale, &"head"),
			RigBuilder.pt(c + Vector3(0, 0.012, 0.055), 0.09 * scale, 0.1 * scale, &"head"),
		] as Array[RigBuilder.P], K.FUR, col, col.darkened(0.25), 20, 3, Vector3.UP, true, true, fn,
			Vector2(-low, PI + low))
		b.section = Callable()
		b.ellipsoid(c + Vector3(0, 0.03, -0.01), Vector3(0.093, 0.085, 0.104) * scale, &"head", K.FUR, col, col.darkened(0.2), 18,
			Basis.IDENTITY, fn)
	match style:
		0:
			cap.call(1.0, 0.25)
			# 앞머리
			b.ellipsoid(c + Vector3(0.012, 0.03, 0.07), Vector3(0.068, 0.024, 0.032), &"head", K.FUR, col, col.darkened(0.2), 12,
				Basis(Vector3.BACK, 0.2) * Basis(Vector3.RIGHT, 0.35), fn)
		1:
			cap.call(1.0, 0.25)
			b.ellipsoid(c + Vector3(0, 0.035, 0.07), Vector3(0.075, 0.03, 0.035), &"head", K.FUR, col, col.darkened(0.2), 12,
				Basis.IDENTITY, fn)
			# 묶은 머리: 뒤통수의 매듭과 늘어진 꽁지
			b.ellipsoid(c + Vector3(0, -0.02, -0.11), Vector3(0.035, 0.035, 0.03), &"head", K.FUR, col, col.darkened(0.2), 10,
				Basis.IDENTITY, fn)
			b.loft([
				RigBuilder.pt(c + Vector3(0, -0.03, -0.12), 0.026, 0.024, &"head"),
				RigBuilder.pt(c + Vector3(0, -0.09, -0.14), 0.03, 0.026, &"head"),
				RigBuilder.pt(c + Vector3(0, -0.17, -0.135), 0.022, 0.02, &"neck"),
				RigBuilder.pt(c + Vector3(0, -0.24, -0.12), 0.006, 0.006, &"neck"),
			] as Array[RigBuilder.P], K.FUR, col, col.darkened(0.2), 10, 3, Vector3.BACK, true, true, fn)
			b.loft([
				RigBuilder.pt(c + Vector3(0, -0.025, -0.125), 0.029, 0.027, &"head"),
				RigBuilder.pt(c + Vector3(0, -0.045, -0.128), 0.029, 0.027, &"head"),
			] as Array[RigBuilder.P], K.LEATHER, LEATHER, LEATHER, 10, 2, Vector3.BACK, false, false)
		2:
			cap.call(1.02, 0.35)
			b.ellipsoid(c + Vector3(-0.02, 0.04, 0.072), Vector3(0.075, 0.032, 0.036), &"head", K.FUR, col, col.darkened(0.2), 12,
				Basis(Vector3.BACK, -0.15), fn)
			# 어깨까지 늘어진 긴 머리(뒤와 옆을 두른 열린 관)
			b.loft([
				RigBuilder.pt(c + Vector3(0, -0.02, -0.02), 0.098, 0.1, &"head"),
				RigBuilder.pt(c + Vector3(0, -0.12, -0.035), 0.1, 0.095, &"head"),
				RigBuilder.pt(c + Vector3(0, -0.22, -0.05), 0.11, 0.085, &"neck"),
				RigBuilder.pt(c + Vector3(0, -0.29, -0.06), 0.12, 0.08, &"chest"),
			] as Array[RigBuilder.P], K.FUR, col, col.darkened(0.3), 18, 3, Vector3.BACK, false, false, fn,
				Vector2(PI * 1.06, PI * 1.94 + PI * 0.12))
		3:
			# 짧게 민 머리: 두피에 붙은 짧은 머리(옅게 비치는 살빛)
			var shaved := col.darkened(0.25).lerp(Color(0.5, 0.42, 0.36), 0.25)
			b.ellipsoid(c + Vector3(0, 0.012, -0.01), Vector3(0.091, 0.098, 0.103), &"head", K.FUR, shaved, shaved.darkened(0.2), 18,
				Basis.IDENTITY, _hair_fn(shaved))
		4:
			# 탐사 모자: 짧은 머리 + 둥근 모자(띠, 넓은 챙)
			cap.call(1.0, 0.0)
			var felt := Color(0.42, 0.33, 0.22)
			b.loft([
				RigBuilder.pt(c + Vector3(0, 0.02, 0.0), 0.104, 0.108, &"head"),
				RigBuilder.pt(c + Vector3(0, 0.08, 0.0), 0.096, 0.1, &"head"),
				RigBuilder.pt(c + Vector3(0, 0.125, 0.0), 0.075, 0.08, &"head"),
			] as Array[RigBuilder.P], K.LEATHER, felt, felt.darkened(0.15), 20, 3, Vector3.BACK, false, true)
			b.loft([
				RigBuilder.pt(c + Vector3(0, 0.045, 0.0), 0.106, 0.11, &"head"),
				RigBuilder.pt(c + Vector3(0, 0.022, 0.0), 0.106, 0.11, &"head"),
			] as Array[RigBuilder.P], K.LEATHER, Color(0.24, 0.17, 0.11), Color(0.2, 0.14, 0.1), 20, 2, Vector3.BACK, false, false)
			b.ellipsoid(c + Vector3(0, 0.022, 0.005), Vector3(0.2, 0.012, 0.2), &"head", K.LEATHER, felt.darkened(0.05),
				felt.darkened(0.3), 22, Basis(Vector3.RIGHT, -0.06))


static func _gear(b: RigBuilder, gear: int, accent: Color, outfit: Color) -> void:
	var c := Vector3(0, 1.712, -0.014)
	match gear:
		1:
			# 탐사 고글: 이마에 걸친 두 렌즈와 머리를 두른 띠
			b.loft([
				RigBuilder.pt(c + Vector3(0, 0.035, 0.0), 0.1, 0.112, &"head"),
				RigBuilder.pt(c + Vector3(0, 0.012, 0.0), 0.1, 0.112, &"head"),
			] as Array[RigBuilder.P], K.LEATHER, Color(0.18, 0.15, 0.13), Color(0.14, 0.12, 0.1), 20, 2, Vector3.BACK, false, false)
			for side: float in [-1.0, 1.0]:
				var lp := Vector3(side * 0.038, 1.74, 0.084)
				var f := Vector3(side * 0.12, 0.25, 1.0).normalized()
				b.loft([
					RigBuilder.pt(lp - f * 0.01, 0.025, 0.022, &"head"),
					RigBuilder.pt(lp + f * 0.018, 0.024, 0.021, &"head"),
				] as Array[RigBuilder.P], K.METAL, Color(0.36, 0.34, 0.32), Color(0.24, 0.23, 0.22), 14, 2, Vector3.UP, false, false)
				b.ellipsoid(lp + f * 0.016, Vector3(0.02, 0.018, 0.006), &"head", K.EYE, accent.lightened(0.15).darkened(0.35),
					accent.darkened(0.5), 12, Basis.looking_at(-f, Vector3.UP))
			b.ellipsoid(Vector3(0, 1.735, 0.094), Vector3(0.012, 0.006, 0.006), &"head", K.METAL, IRON, IRON, 8)
		2:
			# 두건: 머리를 덮고 목 뒤로 늘어진 천
			var hood := outfit.lightened(0.15)
			b.ellipsoid(c + Vector3(0, -0.005, -0.03), Vector3(0.106, 0.118, 0.11), &"head", K.CLOTH, hood, hood.darkened(0.25), 18,
				Basis.IDENTITY, _folds(0.12))
			# 얼굴을 두른 두건 테(두툼하게 접힌 천)
			b.loft([
				RigBuilder.pt(c + Vector3(0, -0.01, 0.03), 0.107, 0.122, &"head"),
				RigBuilder.pt(c + Vector3(0, 0.0, 0.062), 0.1, 0.112, &"head"),
				RigBuilder.pt(c + Vector3(0, 0.005, 0.075), 0.094, 0.104, &"head"),
			] as Array[RigBuilder.P], K.CLOTH, hood.darkened(0.08), hood.darkened(0.3), 20, 2, Vector3.UP, false, false, _folds(0.1),
				Vector2(-0.55, PI + 0.55))
			b.loft([
				RigBuilder.pt(c + Vector3(0, -0.07, -0.07), 0.07, 0.03, &"head"),
				RigBuilder.pt(c + Vector3(0, -0.16, -0.1), 0.08, 0.025, &"neck"),
				RigBuilder.pt(c + Vector3(0, -0.24, -0.11), 0.09, 0.02, &"chest"),
			] as Array[RigBuilder.P], K.CLOTH, hood, hood.darkened(0.25), 12, 3, Vector3.BACK, true, true, _folds(0.15))
		3:
			# 반가면: 코와 입을 가리는 둥근 판(가운데 포인트 색 줄)
			var mask := Color(0.85, 0.83, 0.78)
			b.section = func(th: float, _c2: Vector3) -> float:
				return 1.0
			b.loft([
				RigBuilder.pt(Vector3(0, 1.655, 0.06), 0.078, 0.06, &"head"),
				RigBuilder.pt(Vector3(0, 1.61, 0.072), 0.074, 0.065, &"head"),
				RigBuilder.pt(Vector3(0, 1.57, 0.06), 0.058, 0.055, &"head"),
			] as Array[RigBuilder.P], K.LEATHER, mask, mask.darkened(0.2), 18, 3, Vector3.BACK, false, false, Callable(),
				Vector2(PI * 0.05, PI * 0.95))
			b.section = Callable()
			b.ellipsoid(Vector3(0, 1.625, 0.14), Vector3(0.008, 0.035, 0.006), &"head", K.LEATHER, accent, accent, 8)
			for side: float in [-1.0, 1.0]:
				b.ellipsoid(Vector3(side * 0.03, 1.6, 0.135), Vector3(0.012, 0.012, 0.006), &"head", K.METAL, IRON, IRON, 8)


# --- 움직임 ---

func _process(delta: float) -> void:
	if _rig == null:
		return
	_time += delta
	var t := _time + _phase
	# 숨쉬기: 가슴이 조금 부풀고 어깨가 오르내린다.
	var breath := sin(t * 1.8)
	_rig.scale_bone(&"chest", Vector3(1.0 + breath * 0.006, 1.0 + breath * 0.004, 1.0 + breath * 0.012))
	_rig.rot(&"spine", Vector3(0.02 + sin(t * 0.37) * 0.01, 0.0, sin(t * 0.5) * 0.012))
	# 팔: 천천히 흔들리고 팔꿈치는 살짝 굽힌다.
	var swing := sin(t * 1.1) * 0.04
	_talk_blend = move_toward(_talk_blend, 1.0 if talking else 0.0, delta * 3.0)
	_rig.rot(&"arm_upper_l", Vector3(swing, 0.0, -0.08))
	_rig.rot(&"arm_lower_l", Vector3(-0.12, 0.0, 0.0))
	var idle_r := Vector3(-swing, 0.0, 0.08)
	var talk_r := Vector3(-0.85 + sin(t * 4.0) * 0.2, -0.25, 0.1)
	_rig.rot(&"arm_upper_r", idle_r.lerp(talk_r, _talk_blend))
	_rig.rot(&"arm_lower_r", Vector3(lerpf(-0.12, -0.75 + sin(t * 4.0 + 0.6) * 0.15, _talk_blend), 0.0, 0.0))
	_rig.rot(&"hand_r", Vector3(lerpf(0.0, -0.25, _talk_blend), 0.0, 0.0))
	# 말 거는 사람이 있으면 그쪽으로 고개를 돌린다(목이 일부, 머리가 나머지를 돈다).
	var yaw_target := 0.0
	if look_target and is_instance_valid(look_target):
		var local := to_local(look_target.global_position)
		yaw_target = clampf(atan2(local.x, local.z), -1.0, 1.0)
	_head_yaw = lerp_angle(_head_yaw, yaw_target, 1.0 - exp(-5.0 * delta))
	var nod := sin(t * 0.7) * 0.03 + (sin(t * 5.0) * 0.04 * _talk_blend)
	_rig.rot(&"neck", Vector3(nod * 0.5, _head_yaw * 0.35, 0.0))
	_rig.rot(&"head", Vector3(nod, _head_yaw * 0.65, sin(t * 0.45) * 0.03))
