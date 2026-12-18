class_name MaterialLoot
extends RefCounted
## 몬스터가 떨어뜨린 재료의 모양(사장님 결정: 전리품을 실제 물건처럼). 재료 100여 종을 하나하나 만들지 않고
## 형태군(Form) 14개로 나눠, 같은 형태군은 메시 하나를 나눠 쓰고 재료 고유 색으로 물들인다(LootMesh).
## 이름표·빛기둥은 재료 등급 색이다(희귀도별 색, 종류별 모양 — 한눈에 구분된다).
## 재료 id → 형태군은 이 파일의 표(FORMS) 한 곳에서 정한다. 새 재료를 넣으면 여기에도 적는다
## (모든 재료에 형태군이 있는지 tests/unit/test_material_loot.gd가 본다).
## 모델은 코드로 만든 오리지널이다. 블록은 돌기 달린 조립 블록일 뿐 실제 장난감 상표·로고는 없다.

enum Form { FUR, SCALE, BONE, FLESH, FEATHER, PLANT, STONE, CORE, CLOTH, GEAR, CIRCUIT, CELL, BLOCK, TRINKET }

const FORM_NAMES: Array[String] = ["털·가죽 뭉치", "비늘·껍질 판", "뼈·이빨·뿔·가시", "살·점액·독주머니", "깃털·날개막",
	"식물·열매·꽃", "돌·결정", "핵", "천·붕대·실", "쇠붙이 부품", "회로판·칩", "전지", "조립 블록", "장신구·증표"]

## 재료 id → 형태군(빠짐없이: 테스트가 ItemDB.ITEMS 전부를 확인한다)
const FORMS := {
	# 털·가죽 뭉치(둘둘 말아 끈으로 묶은 털가죽)
	&"rabbit_fur": Form.FUR, &"wolf_pelt": Form.FUR, &"alpha_mane": Form.FUR, &"moss_hide": Form.FUR,
	&"thorn_bristle": Form.FUR, &"silver_mane": Form.FUR, &"fox_ear_tuft": Form.FUR, &"sphinx_mane": Form.FUR,
	&"sphinx_whisker": Form.FUR, &"monkey_tuft": Form.FUR, &"jaguar_pelt": Form.FUR, &"chimera_mane": Form.FUR,
	&"drum_hide": Form.FUR, &"saber_pelt": Form.FUR, &"bear_pelt": Form.FUR, &"mammoth_wool": Form.FUR, &"rhino_wool": Form.FUR,
	&"dog_collar": Form.FUR, &"grey_fur": Form.FUR,
	# 비늘·껍질 판(겹쳐 놓인 굽은 판 세 장)
	&"stone_scale": Form.SCALE, &"maw_scale": Form.SCALE, &"scorpion_carapace": Form.SCALE, &"scarab_shell": Form.SCALE,
	&"vine_scale": Form.SCALE, &"beak_shell": Form.SCALE, &"beetle_shell": Form.SCALE, &"tortoise_scute": Form.SCALE,
	&"dino_scale": Form.SCALE,
	# 뼈·이빨·뿔·가시(굽은 뿔 하나와 이빨 둘)
	&"rabbit_fang": Form.BONE, &"charger_horn": Form.BONE, &"rabbit_horn": Form.BONE, &"wolf_fang": Form.BONE,
	&"boar_tusk": Form.BONE, &"mantis_blade": Form.BONE, &"serial_fang": Form.BONE, &"gold_horn": Form.BONE,
	&"cactus_spine": Form.BONE, &"worm_tooth": Form.BONE, &"crayfish_claw": Form.BONE, &"jaguar_fang": Form.BONE,
	&"trap_tooth": Form.BONE, &"beetle_horn": Form.BONE, &"goblin_dart": Form.BONE,
	&"saber_fang": Form.BONE, &"bear_claw": Form.BONE, &"mammoth_tusk": Form.BONE, &"elk_antler": Form.BONE,
	&"elk_crown": Form.BONE, &"rhino_horn": Form.BONE, &"frill_shard": Form.BONE, &"club_knob": Form.BONE, &"long_neck_bone": Form.BONE,
	&"dog_fang": Form.BONE, &"null_fang": Form.BONE, &"pose_joint": Form.BONE, &"lowpoly_tusk": Form.BONE,
	&"copy_ear": Form.BONE,
	# 살·점액·독주머니(젖은 주머니와 웅덩이)
	&"spore_sac": Form.FLESH, &"toad_gland": Form.FLESH, &"venom_sac": Form.FLESH, &"venom_gland": Form.FLESH,
	&"mimic_tongue": Form.FLESH, &"frog_slime": Form.FLESH, &"trap_nectar": Form.FLESH,
	&"chief_gochujang": Form.FLESH, &"vinegar_gochujang": Form.FLESH,
	# 깃털·날개막(엇갈려 놓인 깃 두 개)
	&"bat_wing": Form.FEATHER, &"vulture_feather": Form.FEATHER, &"owl_feather": Form.FEATHER,
	&"beak_feather": Form.FEATHER, &"lizard_frill": Form.FEATHER,
	# 식물·열매·꽃(잎 달린 줄기 끝의 열매·알뿌리)
	&"fire_spore": Form.PLANT, &"herb_basket": Form.PLANT, &"cactus_flesh": Form.PLANT, &"giant_heartbloom": Form.PLANT,
	&"vine_bulb": Form.PLANT, &"jungle_fruit": Form.PLANT, &"tortoise_moss": Form.PLANT,
	# 돌·결정(깨진 돌덩이에 박힌 결정)
	&"guardian_core": Form.STONE, &"guardian_rubble": Form.STONE,
	&"flint_spearhead": Form.STONE, &"ochre_paint": Form.STONE, &"sling_stone": Form.STONE,
	# 핵(속에서 빛나며 뛰는 심장 같은 덩어리)
	&"mother_core": Form.CORE, &"maw_core": Form.CORE, &"sphinx_core": Form.CORE, &"kingdom_core": Form.CORE,
	&"ruin_core": Form.CORE, &"reko_core": Form.CORE, &"cho_core": Form.CORE, &"warden_core": Form.CORE, &"error_core": Form.CORE,
	# 천·붕대·실(풀려 나온 두루마리)
	&"old_bandage": Form.CLOTH, &"turban_cloth": Form.CLOTH, &"spider_silk": Form.CLOTH, &"sling_cord": Form.CLOTH, &"wire_thread": Form.CLOTH,
	# 쇠붙이 부품(톱니바퀴와 볼트·너트)
	&"scrap_parts": Form.GEAR, &"spider_leg_part": Form.GEAR, &"drone_rotor": Form.GEAR, &"cooling_fin": Form.GEAR,
	&"turret_barrel": Form.GEAR, &"scrap_chunk": Form.GEAR, &"gold_bolt": Form.GEAR, &"ruin_gear": Form.GEAR,
	&"windup_key": Form.GEAR, &"oneeye_lens": Form.GEAR,
	&"guard_button": Form.GEAR, &"shield_shard": Form.GEAR, &"jailer_keyring": Form.GEAR, &"taser_coil": Form.GEAR,
	&"lag_leg": Form.GEAR,
	# 회로판·칩(모서리가 깨진 기판)
	&"broken_circuit": Form.CIRCUIT, &"glitch_chip": Form.CIRCUIT, &"drone_lens": Form.CIRCUIT,
	&"broken_radio": Form.CIRCUIT, &"visor_glass": Form.CIRCUIT, &"searchlight_lens": Form.CIRCUIT,
	&"frame_shard": Form.CIRCUIT, &"missing_core": Form.CIRCUIT,
	# 전지(쇠 마개와 빛나는 띠가 있는 원통 전지)
	&"mini_battery": Form.CELL, &"shock_cell": Form.CELL, &"magnet_core": Form.CELL, &"stun_cell": Form.CELL,
	# 조립 블록(돌기 달린 2×4 블록과 옆으로 누운 1×2 블록)
	&"soldier_brick": Form.BLOCK, &"checker_tile": Form.BLOCK, &"assembly_core": Form.BLOCK, &"tiny_brick": Form.BLOCK, &"shiny_stud": Form.BLOCK,
	&"merge_seam": Form.BLOCK, &"big_brick": Form.BLOCK, &"ouch_brick": Form.BLOCK, &"bag_strap": Form.BLOCK,
	&"tail_stud": Form.BLOCK, &"brick_fang": Form.BLOCK, &"wing_plate": Form.BLOCK, &"tower_brick": Form.BLOCK,
	&"cornerstone": Form.BLOCK, &"rainbow_stud": Form.BLOCK, &"rainbow_scale": Form.BLOCK, &"giant_brick": Form.BLOCK,
	# 장신구·증표(끈 달린 메달)
	&"goblin_trinket": Form.TRINKET, &"hex_bead": Form.TRINKET, &"chief_seal": Form.TRINKET,
	&"cursed_amulet": Form.TRINKET, &"old_gold_coin": Form.TRINKET, &"priest_mask": Form.TRINKET,
	&"wood_mask_shard": Form.TRINKET, &"guard_badge": Form.TRINKET, &"golden_parcel": Form.TRINKET,
	&"bone_mask": Form.TRINKET, &"chief_chili": Form.TRINKET,
	&"guard_badge_7": Form.TRINKET, &"golden_whistle": Form.TRINKET,
	&"broken_glyph": Form.TRINKET, &"stolen_button": Form.TRINKET,
}

## 형태군마다 이름표 높이(m, 모양 위)
const LABEL_Y: Array[float] = [0.3, 0.26, 0.26, 0.28, 0.24, 0.3, 0.3, 0.36, 0.26, 0.26, 0.24, 0.26, 0.28, 0.24]

## 끈·줄기처럼 재료 색으로 물들이지 않는 부분의 색(sRGB)
const CORD := Color(0.34, 0.23, 0.13)
const HIDE_INNER := Color(0.7, 0.56, 0.44)
const STEM := Color(0.3, 0.44, 0.17)
const LEAF := Color(0.33, 0.5, 0.2)
const SHAFT := Color(0.86, 0.83, 0.74)
const VESSEL := Color(0.32, 0.09, 0.08)
const COPPER := Color(0.86, 0.6, 0.3)
const STEEL := Color(0.72, 0.73, 0.76)
const CHIP := Color(0.07, 0.07, 0.08)


static func form_of(id: StringName) -> int:
	return int(FORMS.get(id, -1))


static func form_name(form: int) -> String:
	return FORM_NAMES[clampi(form, 0, FORM_NAMES.size() - 1)]


## 이름표 글: "살인토끼 털 ×2"(하나면 이름만)
static func label_text(id: StringName, amount: int) -> String:
	return ItemDB.name_of(id) if amount <= 1 else "%s ×%d" % [ItemDB.name_of(id), amount]


## 형태군의 모양(한 번 만들어 나눠 쓴다)
static func shape(form: int) -> LootMesh.Shape:
	var f := clampi(form, 0, Form.size() - 1)
	return LootMesh.shape_of(StringName("mat_%d" % f), func(p: LootMesh.Parts) -> void: _build(p, f))


## 털가죽 뭉치의 털 겉(재료 색을 정점에 구웠다). 그 위에 털 껍질을 덮어 진짜 털처럼 보이게 한다.
static func fur_skin_mesh(tint: Color) -> ArrayMesh:
	var key := StringName("mat_fur_skin_%s" % tint.to_html(false))
	return LootMesh.shape_of(key, func(p: LootMesh.Parts) -> void: _fur(p, Color(tint, 1.0))).mesh


## 털 껍질 길이·촘촘함(작은 털가죽에 맞춘 값)
const FUR_LENGTH := 0.011
const FUR_DENSITY := 24.0


## 모양만(원점 = 바닥 가운데). 물들이는 칸은 재료 고유 색으로 칠한다. 형태군이 없는 재료는 돌로 둔다.
## 털가죽 뭉치는 그래픽 설정이 생물 털을 그릴 때 털 껍질을 덮는다(생물과 같은 기준).
static func build_model(id: StringName) -> Node3D:
	var form := form_of(id)
	if form < 0:
		form = Form.STONE
	var root := Node3D.new()
	var mi := LootMesh.instance(shape(form), ItemDB.color_of(id))
	mi.name = "Mesh"
	root.add_child(mi)
	if form == Form.FUR and Settings.creature_fur_enabled():
		var fur := MeshInstance3D.new()
		fur.name = "Fur"
		fur.mesh = fur_skin_mesh(ItemDB.color_of(id))
		fur.material_override = CreatureMaterials.fur_shells(FUR_LENGTH, FUR_DENSITY)
		fur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fur.visibility_range_end = 25.0
		fur.visibility_range_end_margin = 4.0
		fur.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		root.add_child(fur)
	return root


## 땅에 놓인 재료: 모양 + 등급 색의 낮은 빛기둥 + 이름표. 핵은 속에서 빛나며 심장처럼 뛴다.
static func build(id: StringName, amount: int) -> LootMesh.View:
	var v := LootMesh.View.new()
	var form := form_of(id)
	var tier := ItemDB.tier_of(id)
	var lv := ItemRarity.level(tier)
	# 무기 빛기둥(일반 1.1m)보다 낮고 옅다. 등급이 높을수록 조금 높고 진하다.
	var spec := Vector3(0.5 + 0.9 * lv, 0.05 + 0.08 * lv, 0.1 + 0.25 * lv)
	v.setup(build_model(id), label_text(id, amount), ItemDB.tier_color_of(id), spec,
		LABEL_Y[clampi(form, 0, LABEL_Y.size() - 1)], tier)
	v.form = form
	if form == Form.CORE:
		v.pulse = true
		v.add_glow(ItemDB.color_of(id), 0.7, 1.6, 0.12)
	return v


# --- 모양 만들기 ---

static func _build(p: LootMesh.Parts, form: int) -> void:
	match form:
		Form.FUR:
			_fur(p)
		Form.SCALE:
			_scales(p)
		Form.BONE:
			_bones(p)
		Form.FLESH:
			_flesh(p)
		Form.FEATHER:
			_feathers(p)
		Form.PLANT:
			_plant(p)
		Form.STONE:
			_stone(p)
		Form.CORE:
			_core(p)
		Form.CLOTH:
			roll(p, LootMesh.Mat.CLOTH, true, Transform3D.IDENTITY, 0.046, 0.085, 0.26, Color.WHITE)
		Form.GEAR:
			_gear(p)
		Form.CIRCUIT:
			_circuit(p)
		Form.CELL:
			_cell(p)
		Form.BLOCK:
			_blocks(p)
		Form.TRINKET:
			_trinket(p)


## X축으로 눕힌 변환(지역 Y축 → X축), 가운데가 at
static func _along_x(at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, -PI * 0.5), at)


## 털가죽 뭉치: 털이 밖으로 오게 둘둘 만 가죽을 끈 두 줄로 묶었다. 끝에는 말린 가죽 속(살 쪽)이 소용돌이로 보이고,
## 덜 말린 끝자락이 땅에 늘어져 있다.
## skin_tint를 주면 털 겉(몸통·끝자락)만 그 색을 정점에 구워 그린다: 털 껍질(CreatureMaterials.fur_shells)이
## 정점 색으로 털 가닥을 칠하기 때문이다(재료 색마다 하나, fur_skin_mesh).
static func _fur(p: LootMesh.Parts, skin_tint: Color = Color(0, 0, 0, 0)) -> void:
	var baked := skin_tint.a > 0.0
	var fur := p.st(LootMesh.Mat.FUR, not baked)
	var tint := skin_tint if baked else Color.WHITE
	var r := 0.068
	var half := 0.15
	var sq := 0.82
	var cy := r * sq * 1.05
	# 눕힌 틀에서 지역 x가 세로(-y)다: 세로로 조금 눌린 둥근 말이
	var xf := _along_x(Vector3(0.0, cy, 0.0))
	# 몸통(털): 뭉친 털결로 울퉁불퉁하다.
	var body := func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var s := (v - 0.5) * 2.0 * half
		var d := Vector3(cos(a), 0.0, sin(a))
		var k := 1.0 + 0.07 * LootMesh.noise3(Vector3(cos(a) * 3.0, s * 14.0, sin(a) * 3.0), 1.3) \
			- 0.1 * smoothstep(0.8, 1.0, absf(v - 0.5) * 2.0)
		# 끈 자리는 조여 들어간다.
		for c: float in [-0.075, 0.075]:
			k -= 0.08 * exp(-pow((s - c) / 0.012, 2.0))
		var q := d * r * k
		return Vector3(q.x * sq, s, q.z)
	var fur_col := func(u: float, v: float) -> Color:
		var a := TAU * u
		var top := 0.5 - 0.5 * cos(a)
		var k := lerpf(0.62, 1.0, top) * (0.9 + 0.1 * sin(v * 60.0 + u * 20.0))
		return Color(tint.r * k, tint.g * k, tint.b * k)
	LootMesh.surf(fur, xf, body, 22, 12, Color.WHITE, fur_col, true)
	var flap := func(u: float, v: float) -> Vector3:
		var x := (u - 0.5) * 0.25
		var reach := 0.075 + 0.025 * sin(u * 7.0 + 0.5) + 0.012 * sin(u * 19.0)
		var z := -r * 0.35 - v * reach
		var y := 0.006 + 0.03 * pow(1.0 - v, 2.0) * smoothstep(0.0, 0.2, 1.0 - v) + 0.004 * sin(u * 13.0) * v
		return Vector3(x, y, z)
	var flap_col := func(u: float, v: float) -> Color:
		var k := lerpf(0.55, 0.92, v) * (0.92 + 0.08 * sin(u * 40.0))
		return Color(tint.r * k, tint.g * k, tint.b * k)
	# 땅에 늘어진 끝자락(털이 위)
	LootMesh.surf(fur, Transform3D.IDENTITY, flap, 12, 4, Color.WHITE, flap_col, false)
	if baked:
		return
	# 끝의 소용돌이(말린 가죽의 살 쪽과 털이 번갈아 보인다)
	var hide := p.st(LootMesh.Mat.HIDE)
	for side: float in [-1.0, 1.0]:
		var end := func(u: float, v: float) -> Vector3:
			var a := TAU * u
			var rr := r * 0.93 * v
			return Vector3(cos(a) * rr * sq, side * half * 0.985, sin(a) * rr)
		var swirl := func(u: float, v: float) -> Color:
			var t := fposmod(v * 3.2 - u, 1.0)
			var k := 0.55 + 0.45 * smoothstep(0.15, 0.35, t) * (1.0 - smoothstep(0.75, 0.95, t))
			return HIDE_INNER * k
		LootMesh.surf(hide, xf, end, 22, 4, HIDE_INNER, swirl, side < 0.0)
	# 끈 두 줄
	var cord := p.st(LootMesh.Mat.LEATHER)
	for c: float in [-0.075, 0.075]:
		var loop: Array[Vector3] = []
		var radii: Array[float] = []
		for i in 16:
			var a := TAU * float(i) / 16.0
			loop.append(Vector3(c, cy + sin(a) * r * sq * 0.97, cos(a) * r * 0.97))
			radii.append(0.0055)
		LootMesh.tube(cord, Transform3D.IDENTITY, loop, radii, 6, CORD, true)


## 비늘·껍질 판 하나(위가 볼록하고 옆이 아래로 굽은 방패꼴). 가운데가 at, 위로 dome만큼 솟는다.
static func _plate(st: SurfaceTool, xf: Transform3D, length: float, width: float, thick: float, dome: float, curve: float) -> void:
	var outline := func(a: float) -> Vector2:
		# 앞은 둥글고 뒤(밑동)는 좁다.
		var c := cos(a)
		var w := width * 0.5 * (1.0 - 0.38 * smoothstep(0.0, 1.0, -c))
		# 앞 가장자리는 잔 톱니처럼 깔쭉하다.
		var notch := 1.0 - 0.05 * maxf(c, 0.0) * absf(sin(a * 9.0))
		return Vector2(c * length * 0.5, sin(a) * w) * notch
	var top_y := func(x: float, z: float, v: float) -> float:
		var s := clampf(z / (width * 0.5), -1.0, 1.0)
		# 가운데 등줄기(용골)가 밑동에서 앞으로 도드라진다.
		var keel := thick * 0.9 * exp(-pow(s / 0.16, 2.0)) * (1.0 - v * 0.6)
		return curve + thick * 0.3 + dome * (1.0 - v * v) - curve * s * s + keel + 0.12 * thick * sin(x * 60.0)
	var top := func(u: float, v: float) -> Vector3:
		var o: Vector2 = outline.call(TAU * u)
		var x := o.x * v
		var z := o.y * v
		return Vector3(x, float(top_y.call(x, z, v)), z)
	var bot := func(u: float, v: float) -> Vector3:
		var q: Vector3 = top.call(u, v)
		return q - Vector3(0.0, thick * (1.0 - 0.7 * pow(v, 4.0)), 0.0)
	var rings := func(u: float, v: float) -> Color:
		# 자란 테(둥근 결)와 닳아 밝은 가장자리
		var ring := 0.5 + 0.5 * sin(v * 30.0)
		var k := 0.62 + 0.22 * ring * v + 0.24 * smoothstep(0.78, 1.0, v) + 0.1 * (1.0 - v)
		return LootMesh.grey(k)
	LootMesh.surf(st, xf, top, 27, 9, Color.WHITE, rings, false)
	LootMesh.surf(st, xf, bot, 27, 3, LootMesh.grey(0.5), Callable(), true)
	var edge := func(u: float, v: float) -> Vector3:
		var a: Vector3 = top.call(u, 1.0)
		var b: Vector3 = bot.call(u, 1.0)
		return a.lerp(b, v)
	LootMesh.surf(st, xf, edge, 27, 1, LootMesh.grey(0.85), Callable(), false)


## 비늘·껍질 판: 크기가 다른 판 세 장이 겹쳐 놓였다.
static func _scales(p: LootMesh.Parts) -> void:
	var st := p.st(LootMesh.Mat.CHITIN, true)
	_plate(st, Transform3D(Basis(Vector3.UP, 0.2), Vector3(0.0, 0.0, 0.0)), 0.21, 0.15, 0.016, 0.026, 0.016)
	_plate(st, Transform3D(Basis(Vector3.UP, 1.1) * Basis(Vector3.RIGHT, 0.1), Vector3(0.07, 0.024, 0.05)), 0.17, 0.12, 0.014, 0.022, 0.013)
	_plate(st, Transform3D(Basis(Vector3.UP, -0.9) * Basis(Vector3.BACK, 0.12), Vector3(-0.08, 0.016, -0.04)), 0.14, 0.1, 0.012, 0.018, 0.01)


## 굽은 뿔·이빨 하나: 옆으로 누워 땅에 닿는다. 밑동은 부러진 면(어둡다)이고 끝은 뾰족하다.
static func _horn(st: SurfaceTool, xf: Transform3D, length: float, base_r: float, bend: float, ridges: bool) -> void:
	var pts: Array[Vector3] = []
	var radii: Array[float] = []
	var n := 16
	var rc := length / maxf(bend, 0.01)
	for k in n + 1:
		var t := float(k) / float(n)
		var th := bend * t
		var r := base_r * pow(1.0 - t, 0.75) + 0.0015
		if ridges and t < 0.75:
			r *= 1.0 + 0.07 * sin(t * 46.0)
		if k == n:
			r = 0.0
		pts.append(Vector3(rc * sin(th) - length * 0.45, r + 0.012 * t * t, rc * (1.0 - cos(th)) - length * 0.12))
		radii.append(r)
	var shade := func(t: float) -> Color:
		# 밑동은 짙고 끝으로 갈수록 밝아진다(닳아 반들한 끝).
		return LootMesh.grey(lerpf(0.62, 1.05, smoothstep(0.0, 0.9, t)))
	LootMesh.tube(st, xf, pts, radii, 9, Color.WHITE, false, true, LootMesh.grey(0.4), shade)


## 뼈·이빨·뿔·가시: 굽은 뿔 하나와 작은 이빨 둘
static func _bones(p: LootMesh.Parts) -> void:
	_horn(p.st(LootMesh.Mat.HORN, true), Transform3D.IDENTITY, 0.27, 0.03, 1.15, true)
	var teeth := p.st(LootMesh.Mat.TEETH, true)
	_horn(teeth, Transform3D(Basis(Vector3.UP, 2.4), Vector3(0.03, 0.0, 0.1)), 0.085, 0.012, 0.7, false)
	_horn(teeth, Transform3D(Basis(Vector3.UP, -2.0), Vector3(0.1, 0.0, -0.06)), 0.07, 0.01, 0.6, false)


## 살·점액·독주머니: 번들한 주머니에 핏줄이 지나고, 짧은 관이 잘린 채 붙어 있다. 아래에 젖은 웅덩이.
static func _flesh(p: LootMesh.Parts) -> void:
	var wet := p.st(LootMesh.Mat.WET, true)
	var r := Vector3(0.085, 0.056, 0.07)
	var c := Vector3(0.0, 0.05, 0.0)
	var xf := Transform3D(Basis.IDENTITY, c)
	var seed := 2.1
	var mottle := func(u: float, v: float) -> Color:
		var d := Vector3(cos(TAU * u), v * 2.0 - 1.0, sin(TAU * u))
		var k := lerpf(0.58, 1.0, smoothstep(0.1, 0.8, v)) * (0.88 + 0.12 * LootMesh.noise3(d * 3.0, 4.0))
		return LootMesh.grey(k)
	LootMesh.blob(wet, xf, r, 0.12, seed, Color.WHITE, mottle, -0.85, 16, 10)
	# 핏줄(겉에 붙어 지나간다, 짙은 색)
	for k in 3:
		var pts: Array[Vector3] = []
		var radii: Array[float] = []
		for i in 9:
			var t := float(i) / 8.0
			var u := 0.1 + 0.33 * float(k) + 0.12 * t + 0.03 * sin(t * 7.0 + float(k))
			var v := 0.25 + 0.6 * t
			var q := LootMesh.blob_point(u, v, r, 0.12, seed, -0.85)
			pts.append(c + q * 1.015)
			radii.append(0.0032 * (1.0 - 0.5 * t))
		LootMesh.tube(wet, Transform3D.IDENTITY, pts, radii, 5, LootMesh.grey(0.42))
	# 잘린 관
	var duct: Array[Vector3] = [c + Vector3(0.06, 0.012, 0.0), c + Vector3(0.095, 0.0, 0.01), c + Vector3(0.12, -0.022, 0.025)]
	var dr: Array[float] = [0.017, 0.014, 0.013]
	LootMesh.tube(wet, Transform3D.IDENTITY, duct, dr, 9, LootMesh.grey(0.85), false, true, LootMesh.grey(0.35))
	# 젖은 웅덩이(옅게 번진다)
	var puddle := func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var rr := v * (0.12 + 0.018 * sin(a * 3.0 + 0.7) + 0.01 * sin(a * 7.0))
		return Vector3(cos(a) * rr, 0.002 + 0.002 * (1.0 - v), sin(a) * rr * 0.85)
	LootMesh.surf(wet, Transform3D.IDENTITY, puddle, 20, 2, LootMesh.grey(0.32), Callable(), false)


## 깃털 하나(깃대 + 양쪽 깃판). 깃판은 얇은 막이라 양면이 보인다. notch면 깃판이 한 군데 갈라졌다.
static func _feather(vane: SurfaceTool, shaft: SurfaceTool, xf: Transform3D, length: float, width: float, notch: bool) -> void:
	var start := 0.16
	var w_of := func(u: float, side: float) -> float:
		var w := width * pow(sin(PI * clampf(u, 0.0, 1.0)), 0.55) * (1.0 - 0.2 * u)
		if side < 0.0:
			w *= 0.7
		elif notch:
			w *= 1.0 - 0.45 * exp(-pow((u - 0.56) / 0.025, 2.0))
		return w
	var f := func(u: float, v: float) -> Vector3:
		var s := v * 2.0 - 1.0
		var x := length * (start + (1.0 - start) * u)
		var w: float = w_of.call(u, signf(s) if absf(s) > 1e-4 else 1.0)
		var z := s * w
		# 깃대에서 깃판 끝으로 갈수록 땅으로 처진다(가운데가 살짝 뜬 활 모양).
		var y := 0.005 + 0.012 * sin(PI * u) - 0.4 * absf(z) * absf(z) / maxf(width, 0.01)
		return Vector3(x, maxf(y, 0.0015), z - 0.25 * absf(s) * w * u)
	var barbs := func(u: float, v: float) -> Color:
		var s := absf(v * 2.0 - 1.0)
		# 깃가지 결(비스듬한 줄)과 깃대 쪽이 짙은 빛
		var k := (0.8 + 0.12 * sin(u * 70.0 + s * 9.0)) * lerpf(0.82, 1.0, s) * lerpf(0.9, 1.05, u)
		return LootMesh.grey(k)
	LootMesh.surf(vane, xf, f, 16, 6, Color.WHITE, barbs, true)
	var pts: Array[Vector3] = []
	var radii: Array[float] = []
	for k in 9:
		var t := float(k) / 8.0
		pts.append(Vector3(length * t, 0.004 + 0.012 * sin(PI * clampf((t - start) / (1.0 - start), 0.0, 1.0)), 0.0))
		radii.append(lerpf(0.0042, 0.0008, t))
	LootMesh.tube(shaft, xf, pts, radii, 6, SHAFT, false, true)


## 깃털·날개막: 엇갈려 놓인 깃 두 개
static func _feathers(p: LootMesh.Parts) -> void:
	var vane := p.st(LootMesh.Mat.THIN, true)
	var shaft := p.st(LootMesh.Mat.TEETH)
	_feather(vane, shaft, Transform3D(Basis(Vector3.UP, 0.25), Vector3(-0.15, 0.0, 0.03)), 0.31, 0.042, true)
	_feather(vane, shaft, Transform3D(Basis(Vector3.UP, -0.55), Vector3(-0.1, 0.006, -0.07)), 0.25, 0.036, false)


## 잎 하나(가운데 잎맥이 접혀 가장자리가 들린다)
static func _leaf(st: SurfaceTool, xf: Transform3D, length: float, width: float) -> void:
	var f := func(u: float, v: float) -> Vector3:
		var s := v * 2.0 - 1.0
		var w := width * pow(maxf(sin(PI * u), 0.0), 0.85) * (1.0 - 0.25 * u)
		return Vector3(length * u, 0.004 + 0.35 * absf(s) * w + 0.01 * sin(PI * u), s * w)
	var vein := func(u: float, v: float) -> Color:
		var s := absf(v * 2.0 - 1.0)
		var k := lerpf(1.15, 0.85, smoothstep(0.0, 0.25, s)) * (0.95 + 0.05 * sin(u * 30.0 + s * 12.0))
		return LEAF * k
	LootMesh.surf(st, xf, f, 8, 4, LEAF, vein, true)


## 식물·열매·꽃: 땅에 누운 줄기에 잎 셋, 끝에 열매(알뿌리·꽃송이)가 달렸다.
static func _plant(p: LootMesh.Parts) -> void:
	var leaf := p.st(LootMesh.Mat.LEAF)
	var stem_pts: Array[Vector3] = []
	var stem_r: Array[float] = []
	for k in 9:
		var t := float(k) / 8.0
		stem_pts.append(Vector3(-0.15 + 0.2 * t, 0.006 + 0.022 * t * t, 0.03 * sin(t * 2.6)))
		stem_r.append(lerpf(0.0045, 0.0065, t))
	LootMesh.tube(leaf, Transform3D.IDENTITY, stem_pts, stem_r, 6, STEM, false, true, STEM.darkened(0.3))
	_leaf(leaf, Transform3D(Basis(Vector3.UP, 0.9), stem_pts[2]), 0.1, 0.026)
	_leaf(leaf, Transform3D(Basis(Vector3.UP, -1.0), stem_pts[4]), 0.11, 0.028)
	_leaf(leaf, Transform3D(Basis(Vector3.UP, 1.3), stem_pts[6]), 0.085, 0.024)
	# 열매: 매끈하고 조금 일그러진 공(아래가 땅에 눌렸다)
	var fruit := p.st(LootMesh.Mat.SKIN, true)
	var c := Vector3(0.1, 0.05, 0.022)
	var shade := func(u: float, v: float) -> Color:
		var k := lerpf(0.66, 1.05, smoothstep(0.0, 0.9, v)) * (0.94 + 0.06 * sin(u * 31.0))
		return LootMesh.grey(k)
	LootMesh.blob(fruit, Transform3D(Basis.IDENTITY, c), Vector3(0.056, 0.05, 0.052), 0.06, 7.7, Color.WHITE, shade, -0.92, 16, 10)
	# 꼭지의 꽃받침(짙은 초록 다섯 잎)
	for k in 5:
		var a := TAU * float(k) / 5.0
		var base := c + Vector3(-0.046, 0.012, 0.0)
		var xf := Transform3D(Basis(Vector3.RIGHT, a) * Basis(Vector3.UP, PI * 0.5 + 0.9), base)
		_leaf(leaf, xf, 0.017, 0.005)


## 돌·결정: 깨진 돌덩이에 결정 세 개가 박혀 있다.
static func _stone(p: LootMesh.Parts) -> void:
	var rock := p.kit(LootMesh.Mat.STONE, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3307
	rock.blob(Vector3(0.0, 0.05, 0.0), 0.09, Color.WHITE, 0.0, rng, 0.2, Vector3(1.25, 0.72, 1.0), -0.62, 0.1, 0.35)
	var crystal := p.kit(LootMesh.Mat.CRYSTAL, true)
	var tips: Array[Vector3] = [Vector3(0.015, 0.095, 0.005), Vector3(-0.05, 0.08, 0.03), Vector3(0.06, 0.07, -0.035)]
	var dirs: Array[Vector3] = [Vector3(0.15, 1.0, 0.1), Vector3(-0.7, 0.75, 0.3), Vector3(0.6, 0.6, -0.5)]
	var sizes: Array[float] = [0.085, 0.06, 0.055]
	for k in 3:
		var d := dirs[k].normalized()
		var r := sizes[k] * 0.3
		var base := tips[k] - d * 0.02
		var top := base + d * sizes[k]
		crystal.frustum(base, top, r, r * 0.9, 6, LootMesh.grey(1.0), 0.0, 0.0, false)
		crystal.frustum(top, top + d * r * 1.6, r * 0.9, 0.0, 6, LootMesh.grey(1.1))


## 핵: 속에서 빛나는 심장 같은 덩어리. 짙은 핏줄이 감싸고, 위로 잘린 큰 관 둘이 솟는다.
static func _core(p: LootMesh.Parts) -> void:
	var glow := p.st(LootMesh.Mat.CORE, true)
	var r := Vector3(0.075, 0.08, 0.068)
	var c := Vector3(0.0, 0.07, 0.0)
	var seed := 5.3
	# 아래로 갈수록 좁아지는 심장꼴(위는 두 둥근 방)
	var heart := func(d: Vector3) -> float:
		return 1.0 - 0.22 * smoothstep(0.0, -1.0, d.y) + 0.08 * sin(atan2(d.z, d.x) * 2.0) * maxf(d.y, 0.0)
	var shade := func(u: float, v: float) -> Color:
		return LootMesh.grey(lerpf(0.45, 1.0, v) * (0.75 + 0.25 * sin(u * 25.0 + v * 9.0)))
	LootMesh.blob(glow, Transform3D(Basis.IDENTITY, c), r, 0.08, seed, Color.WHITE, shade, -0.8, 18, 12, heart)
	var wet := p.st(LootMesh.Mat.WET)
	for k in 4:
		var pts: Array[Vector3] = []
		var radii: Array[float] = []
		for i in 11:
			var t := float(i) / 10.0
			var u := 0.05 + 0.25 * float(k) + 0.1 * sin(t * 3.0 + float(k) * 1.7)
			var v := 0.95 - 0.75 * t
			var q := LootMesh.blob_point(u, v, r, 0.08, seed, -0.8, heart)
			pts.append(c + q * 1.02)
			radii.append(lerpf(0.008, 0.003, t))
		LootMesh.tube(wet, Transform3D.IDENTITY, pts, radii, 6, VESSEL)
	for k in 2:
		var s := -1.0 if k == 0 else 1.0
		var base := c + Vector3(0.018 * s, r.y * 0.82, 0.01 * s)
		var arc: Array[Vector3] = [base, base + Vector3(0.008 * s, 0.025, 0.0), base + Vector3(0.03 * s, 0.04, 0.006 * s)]
		var ar: Array[float] = [0.017, 0.015, 0.014]
		LootMesh.tube(wet, Transform3D.IDENTITY, arc, ar, 10, VESSEL.lightened(0.1), false, true, VESSEL.darkened(0.5))


## 두루마리(붕대·천·실): X축으로 누운 둥근 말이와 땅으로 풀려 나온 자락. 다른 곳에서도 쓸 수 있다.
## r: 말이 반지름, w: 폭, tail: 풀린 자락 길이, col: 정점 색(물들이는 칸이면 회색 음영에 곱해진다)
static func roll(p: LootMesh.Parts, mat: int, tinted: bool, xf: Transform3D, r: float, w: float, tail: float, col: Color) -> void:
	var st := p.st(mat, tinted)
	var at := xf * Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.0, r, 0.0))
	# 겉: 한 바퀴 돌 때마다 한 겹 두꺼워지고, 자락이 풀려 나가는 곳에서 한 겹 내려앉는다.
	var outer := func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var s := (v - 0.5) * w
		var rr := r * (0.975 + 0.025 * u) * (1.0 - 0.04 * smoothstep(0.85, 1.0, absf(v - 0.5) * 2.0))
		return Vector3(cos(a) * rr, s, sin(a) * rr)
	var weave := func(u: float, v: float) -> Color:
		var k := (0.86 + 0.1 * sin(v * 40.0) * sin(u * 30.0)) * (0.92 + 0.08 * LootMesh.noise3(Vector3(u * 5.0, v * 3.0, 0.0), 2.0))
		return col * k
	LootMesh.surf(st, at, outer, 22, 6, col, weave, true)
	# 양 끝: 감긴 켜가 동심원으로 보인다(가운데는 빈 심).
	for side: float in [-1.0, 1.0]:
		var end := func(u: float, v: float) -> Vector3:
			var a := TAU * u
			var rr := lerpf(r * 0.28, r * 0.97, v)
			return Vector3(cos(a) * rr, side * w * 0.5 * 0.985, sin(a) * rr)
		var layers := func(_u: float, v: float) -> Color:
			return col * (0.7 + 0.25 * absf(sin(v * 18.0)))
		LootMesh.surf(st, at, end, 22, 5, col, layers, side < 0.0)
	# 풀려 나온 자락: 말이 아래에서 나와 땅에 구불구불 늘어지고, 끝은 올이 풀렸다.
	var strip := func(u: float, v: float) -> Vector3:
		var s := (v - 0.5) * w * 0.94
		var x := s
		var z := -0.004 - u * tail
		var y := 0.0025 + 0.004 * absf(sin(u * 14.0)) * u + 0.0015 * sin(v * 9.0 + u * 30.0)
		x += 0.03 * sin(u * 4.5) * u
		var fray := smoothstep(0.92, 1.0, u) * 0.012 * sin(v * 47.0)
		return Vector3(x, y, z - fray)
	var strip_col := func(u: float, v: float) -> Color:
		return col * (0.84 + 0.1 * sin(v * 40.0) + 0.06 * sin(u * 60.0))
	LootMesh.surf(st, xf, strip, 16, 3, col, strip_col, true)


## 톱니바퀴(바퀴통·살·톱니 테)와 나사산이 감긴 볼트·너트
static func _gear(p: LootMesh.Parts) -> void:
	var st := p.st(LootMesh.Mat.RUST, true)
	var teeth := 12
	var ro := 0.098
	var rr := 0.082
	var rw := 0.07
	var hr := 0.022
	var xf := Transform3D(Basis.IDENTITY, Vector3(-0.03, 0.0, 0.0))
	# 바퀴통·살(회전체, 모서리가 또렷하다): 구멍 벽 → 바퀴통 윗면 → 바퀴통 옆 → 살 윗면 → 테 안쪽 벽
	var prof: Array[Vector2] = [Vector2(0.016, 0.0), Vector2(0.016, 0.028), Vector2(0.03, 0.028), Vector2(0.03, 0.013),
		Vector2(rw, 0.013), Vector2(rw, hr)]
	LootMesh.lathe_hard(st, xf, prof, 36, LootMesh.grey(0.85), 1.0)
	# 톱니 테(윗면은 닳아 밝은 가장자리)
	var outline := PackedVector2Array()
	var inner := PackedVector2Array()
	for k in teeth:
		var a0 := TAU * float(k) / float(teeth)
		var pitch := TAU / float(teeth)
		for q: Vector2 in [Vector2(rr, 0.0), Vector2(ro, 0.14), Vector2(ro, 0.4), Vector2(rr, 0.54), Vector2(rr, 0.77)]:
			var a := a0 + q.y * pitch
			outline.append(Vector2(cos(a), sin(a)) * q.x)
			inner.append(Vector2(cos(a), sin(a)) * rw)
	var nb := Vector3.UP
	var n := outline.size()
	for i in n:
		var j := (i + 1) % n
		var o0 := xf * Vector3(outline[i].x, hr, outline[i].y)
		var o1 := xf * Vector3(outline[j].x, hr, outline[j].y)
		var i0 := xf * Vector3(inner[i].x, hr, inner[i].y)
		var i1 := xf * Vector3(inner[j].x, hr, inner[j].y)
		var ce := LootMesh.grey(1.0)
		var ci := LootMesh.grey(0.86)
		LootMesh.tri(st, i0, i1, o1, nb, nb, nb, ci, ci, ce)
		LootMesh.tri(st, i0, o1, o0, nb, nb, nb, ci, ce, ce)
		var e := outline[j] - outline[i]
		var out2 := Vector2(e.y, -e.x).normalized()
		if out2.dot(outline[i] + outline[j]) < 0.0:
			out2 = -out2
		var on := Vector3(out2.x, 0.0, out2.y)
		var b0 := xf * Vector3(outline[i].x, 0.0, outline[i].y)
		var b1 := xf * Vector3(outline[j].x, 0.0, outline[j].y)
		var cs := LootMesh.grey(0.72)
		LootMesh.tri(st, b0, b1, o1, on, on, on, cs, cs, cs)
		LootMesh.tri(st, b0, o1, o0, on, on, on, cs, cs, cs)
	# 볼트: 육각 머리(옆으로 누워 한 면이 땅에 닿는다) + 나사산 + 너트
	var kit := p.kit(LootMesh.Mat.RUST, true)
	var head_r := 0.017
	var y := head_r * cos(PI / 6.0)
	var axis := Vector3(0.0, 0.0, 1.0)
	var bx := Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.1, y, 0.06))
	var hb := bx * Vector3(0.0, 0.0, -0.035)
	var ht := bx * Vector3(0.0, 0.0, -0.022)
	_hex(kit, hb, ht, head_r, bx.basis * axis, LootMesh.grey(0.9))
	var thread := func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var rr2 := 0.0085 + 0.0012 * sin(TAU * (u + v * 14.0))
		return Vector3(cos(a) * rr2, sin(a) * rr2, -0.022 + v * 0.075)
	LootMesh.surf(st, bx, thread, 14, 24, LootMesh.grey(0.8), Callable(), false)
	_hex(kit, bx * Vector3(0.0, 0.0, 0.02), bx * Vector3(0.0, 0.0, 0.031), 0.015, bx.basis * axis, LootMesh.grey(0.75))


## 육각 기둥(머리·너트): base → top 축, 한 면이 아래를 보게 돌려 놓는다.
static func _hex(kit: MeshKit.Builder, base: Vector3, top: Vector3, r: float, axis: Vector3, col: Color) -> void:
	var ax := axis.normalized()
	var side := Vector3.DOWN - ax * Vector3.DOWN.dot(ax)
	side = side.normalized()
	var fwd := ax.cross(side).normalized()
	var ring0: Array[Vector3] = []
	var ring1: Array[Vector3] = []
	for i in 6:
		var a := TAU * float(i) / 6.0 + PI / 6.0
		var d := side * cos(a) + fwd * sin(a)
		ring0.append(base + d * r)
		ring1.append(top + d * r)
	for i in 6:
		var k := (i + 1) % 6
		var mid := (ring0[i] + ring0[k] + ring1[i] + ring1[k]) * 0.25
		kit.quad(ring0[i], ring0[k], ring1[k], ring1[i], col * (0.9 + 0.08 * float(i % 2)), mid - (base + top) * 0.5)
		kit.tri(top, ring1[i], ring1[k], col, ax)
		kit.tri(base, ring0[k], ring0[i], col * 0.8, -ax)


## 회로판·칩: 한 귀퉁이가 깨진 기판 위에 구리 길, 검은 칩과 다리, 원통 부품, 핀 줄
static func _circuit(p: LootMesh.Parts) -> void:
	var board := p.st(LootMesh.Mat.PLASTIC, true)
	var hw := 0.1
	var hd := 0.065
	var outline := PackedVector2Array([Vector2(-hw, -hd), Vector2(hw, -hd), Vector2(hw, hd * 0.1), Vector2(hw * 0.82, hd * 0.22),
		Vector2(hw * 0.86, hd * 0.45), Vector2(hw * 0.62, hd * 0.58), Vector2(hw * 0.55, hd), Vector2(-hw, hd)])
	var th := 0.007
	var lift := 0.0
	var spots := func(q: Vector3) -> Color:
		return LootMesh.grey(0.9 + 0.1 * sin(q.x * 90.0) * sin(q.z * 70.0))
	LootMesh.extrude(board, Transform3D.IDENTITY, outline, lift, lift + th, Color.WHITE, LootMesh.grey(0.6), false, spots)
	var top := lift + th
	var metal := p.kit(LootMesh.Mat.METAL)
	# 구리 길(꺾인 선)
	var traces: Array = [[Vector2(-0.09, -0.04), Vector2(-0.03, -0.04), Vector2(-0.03, 0.0)],
		[Vector2(-0.09, 0.045), Vector2(0.0, 0.045), Vector2(0.03, 0.02)], [Vector2(0.03, -0.05), Vector2(0.085, -0.05)],
		[Vector2(-0.06, -0.055), Vector2(-0.06, 0.02)], [Vector2(0.06, -0.02), Vector2(0.09, -0.02)]]
	for path: Array in traces:
		for i in path.size() - 1:
			var a: Vector2 = path[i]
			var b: Vector2 = path[i + 1]
			var mid := (a + b) * 0.5
			var length := a.distance_to(b) + 0.003
			var ang := atan2(b.y - a.y, b.x - a.x)
			metal.box(Vector3(mid.x, top + 0.0006, mid.y), Vector3(length, 0.0012, 0.0035), COPPER, Basis(Vector3.UP, -ang))
	# 칩과 다리
	var dark := p.kit(LootMesh.Mat.PLASTIC)
	dark.box(Vector3(0.0, top + 0.004, -0.01), Vector3(0.046, 0.008, 0.046), CHIP)
	for s: float in [-1.0, 1.0]:
		for i in 6:
			var x := -0.019 + 0.0076 * float(i)
			metal.box(Vector3(x, top + 0.0015, -0.01 + s * 0.026), Vector3(0.003, 0.003, 0.008), STEEL)
	# 원통 부품(축전기) 둘과 핀 줄
	var cap := p.st(LootMesh.Mat.PLASTIC)
	for c: Vector3 in [Vector3(0.055, top, 0.035), Vector3(-0.07, top, -0.01)]:
		var prof: Array[Vector2] = [Vector2(0.0085, 0.0), Vector2(0.0085, 0.02), Vector2(0.0, 0.021)]
		LootMesh.lathe_hard(cap, Transform3D(Basis.IDENTITY, c), prof, 12, Color(0.14, 0.2, 0.42))
		var lid: Array[Vector2] = [Vector2(0.0, 0.0006), Vector2(0.0084, 0.0006)]
		LootMesh.lathe_hard(cap, Transform3D(Basis.IDENTITY, c + Vector3(0.0, 0.0205, 0.0)), lid, 12, STEEL, 1.0)
	for i in 5:
		metal.box(Vector3(-0.085 + 0.008 * float(i), top + 0.006, 0.0), Vector3(0.0022, 0.012, 0.0022), Color(0.9, 0.75, 0.35))
	dark.box(Vector3(-0.069, top + 0.0015, 0.0), Vector3(0.042, 0.003, 0.007), CHIP)


## 전지: 물들인 몸통에 쇠 마개, 양극 꼭지, 빛나는 띠(충전 표시)와 짙은 상표 띠. 옆으로 누웠다.
static func _cell(p: LootMesh.Parts) -> void:
	var r := 0.042
	var half := 0.1
	var xf := _along_x(Vector3(0.0, r, 0.0))
	var body := p.st(LootMesh.Mat.PLASTIC, true)
	var prof: Array[Vector2] = [Vector2(r * 0.94, -half + 0.012), Vector2(r, -half + 0.016), Vector2(r, half - 0.016),
		Vector2(r * 0.94, half - 0.012)]
	var label := func(_u: float, v: float) -> Color:
		return LootMesh.grey(lerpf(1.0, 0.45, LootMesh.band(v, 0.2, 0.55, 0.02)))
	LootMesh.lathe(body, xf, prof, 22, Color.WHITE, label)
	var metal := p.st(LootMesh.Mat.METAL)
	var neg: Array[Vector2] = [Vector2(0.0, -half), Vector2(r * 0.9, -half), Vector2(r * 0.96, -half + 0.004),
		Vector2(r * 0.96, -half + 0.014)]
	LootMesh.lathe_hard(metal, xf, neg, 22, STEEL)
	var pos: Array[Vector2] = [Vector2(r * 0.96, half - 0.014), Vector2(r * 0.96, half - 0.004), Vector2(r * 0.9, half),
		Vector2(0.014, half), Vector2(0.014, half + 0.009), Vector2(0.0, half + 0.009)]
	LootMesh.lathe_hard(metal, xf, pos, 22, STEEL)
	# 빛나는 띠(재료 색으로 빛난다)
	var glow := p.st(LootMesh.Mat.CORE, true)
	var ring: Array[Vector2] = [Vector2(r * 1.01, 0.035), Vector2(r * 1.03, 0.04), Vector2(r * 1.03, 0.06), Vector2(r * 1.01, 0.065)]
	LootMesh.lathe_hard(glow, xf, ring, 22, Color.WHITE)


## 조립 블록 하나(돌기 nx×nz, 원점 = 밑면 가운데). 단위 0.048m(실제의 6배쯤), 높이 0.058m.
static func _brick(kit: MeshKit.Builder, stud: SurfaceTool, xf: Transform3D, nx: int, nz: int) -> void:
	var u := 0.048
	var h := 0.058
	kit.box(xf * Vector3(0.0, h * 0.5, 0.0), Vector3(u * nx - 0.0008, h, u * nz - 0.0008), LootMesh.grey(0.95), xf.basis, Color(0, 0, 0, 0), 0.0022)
	var prof: Array[Vector2] = [Vector2(0.0144, 0.0), Vector2(0.0144, 0.0088), Vector2(0.0128, 0.0102), Vector2(0.0, 0.0102)]
	for i in nx:
		for j in nz:
			var c := Vector3((float(i) - float(nx - 1) * 0.5) * u, h, (float(j) - float(nz - 1) * 0.5) * u)
			LootMesh.lathe_hard(stud, xf * Transform3D(Basis.IDENTITY, c), prof, 14, LootMesh.grey(0.97))


## 조립 블록: 돌기 달린 2×4 블록과, 옆으로 넘어진 1×2 블록
static func _blocks(p: LootMesh.Parts) -> void:
	var kit := p.kit(LootMesh.Mat.PLASTIC, true)
	var stud := p.st(LootMesh.Mat.PLASTIC, true)
	_brick(kit, stud, Transform3D(Basis(Vector3.UP, 0.15), Vector3(-0.03, 0.0, 0.0)), 4, 2)
	# 옆으로 넘어진 1×2(돌기가 옆을 본다)
	var lay := Transform3D(Basis(Vector3.UP, -0.7) * Basis(Vector3.BACK, PI * 0.5), Vector3(0.13, 0.024, 0.07))
	_brick(kit, stud, lay, 1, 2)


## 장신구·증표: 테두리가 도드라진 메달(가운데 별 무늬)에 고리가 달렸고, 가죽 끈이 땅에 느슨하게 감겨 있다.
static func _trinket(p: LootMesh.Parts) -> void:
	var metal := p.st(LootMesh.Mat.METAL, true)
	var r := 0.046
	var t := 0.009
	var c := Vector3(0.0, t * 0.5 + 0.004, 0.0)
	var tilt := Basis(Vector3.RIGHT, 0.06)
	# 가운데 별(네 갈래) 무늬. 동전(SilverLoot.emit_coin)은 UV를 적지 않으므로 UV를 적는 별을 먼저 그린다.
	var star := PackedVector2Array()
	for k in 8:
		var a := TAU * float(k) / 8.0 + PI * 0.25
		var rr := 0.026 if k % 2 == 0 else 0.009
		star.append(Vector2(cos(a), sin(a)) * rr)
	var face := Transform3D(tilt, c + tilt * Vector3(0.0, t * 0.5 - t * 0.14, 0.0))
	LootMesh.extrude(metal, face, star, 0.0, 0.0028, LootMesh.grey(1.05), LootMesh.grey(0.85))
	SilverLoot.emit_coin(metal, Transform3D(tilt, c), r, t, LootMesh.grey(0.95), 0, 30)
	# 고리(세운 작은 고리)
	var bail: Array[Vector3] = []
	var br: Array[float] = []
	for k in 12:
		var a := TAU * float(k) / 12.0
		bail.append(c + Vector3(-r - 0.007 + cos(a) * 0.009, sin(a) * 0.009 + 0.004, 0.0))
		br.append(0.0024)
	LootMesh.tube(metal, Transform3D.IDENTITY, bail, br, 5, LootMesh.grey(0.9), true)
	# 가죽 끈: 고리에서 나와 느슨하게 한 바퀴 돌고 끝이 늘어진다.
	var cord := p.st(LootMesh.Mat.LEATHER)
	var pts: Array[Vector3] = []
	var cr: Array[float] = []
	var start := c + Vector3(-r - 0.016, 0.0, 0.0)
	var loop_c := start - Vector3(0.075, 0.0, 0.0)
	for k in 22:
		var s := float(k) / 21.0
		var a := s * TAU * 0.85
		var rad := 0.075 + 0.02 * sin(s * 5.0)
		var q := loop_c + Vector3(cos(a) * rad, 0.0, sin(a) * rad * 0.9)
		pts.append(Vector3(q.x, 0.0035 + 0.006 * exp(-s * 8.0), q.z))
		cr.append(0.0032)
	LootMesh.tube(cord, Transform3D.IDENTITY, pts, cr, 6, CORD, false, true)
