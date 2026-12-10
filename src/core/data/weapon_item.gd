class_name WeaponItem
extends RefCounted
## 무기 한 자루(기획서 §9.4 등급, §9.5 강화). 같은 기본 무기라도 등급과 특성, 강화 단계가 다를 수 있다.
## 피해는 기본 무기 데이터의 피해 × 등급 배수(일반 ×1 · 전설 ×3, ItemRarity.damage_mult) × 강화 × 특성이다.
## 시장가치는 기준값(데이터의 price, 일반 등급일 때 값) × 등급 배수로 정한다(ItemRarity, 표는 docs/design/아이템_등급_화폐_시장가치.md).
## 플레이어는 주무기·보조 총기·근접 무기를 한 자루씩만 든다(§11.5 슬롯 제한). 주운 무기는 가방(GameState.bag)에
## 들어가고, 가방에서 골라 바꿔 든다.

enum Slot { PRIMARY, SECONDARY, MELEE }

const SLOT_NAMES := ["주무기", "보조 총기", "근접 무기"]
const UPGRADE_STEP := 0.08
## 강화 단계별 은화(무기 공방, +1·+2·+3). 팔 때는 강화에 쓴 은화도 절반을 쳐 준다.
const UPGRADE_SILVER: Array[int] = [400, 800, 1500]
## 값이 정해진 무기(기본 무기 id → 시장가치 은화). 그 등급 범위 안에서만 쓴다.
## 무지개 뿅망치(meme)는 지금 얻을 수 있는 가장 비싼 무기다: 은화 3,508,200 = 3억 5082만 원.
const FIXED_VALUES := {&"rainbow_mallet": 3_508_200}
## 값이 원으로 정해진 무기(기본 무기 id → 시장가치 원, int64). 은화로 나누어떨어지지 않는 값이라 원으로 둔다.
## 그 등급 범위(ItemRarity.value_range_won) 안에서만 쓴다.
## GOD 「창세의 새벽」은 게임 전체에서 가장 비싼 무기다: 1조 2003억 8226만 7344원(= 은화 12,003,822,673.44, 사장님 결정).
## 끝 지역(나중에 만든다)의 몬스터만 떨어뜨린다(WeaponDrops.roll_end_region).
const FIXED_WON := {&"genesis_dawn": ItemRarity.GOD_TOP_WON}

static var _next_uid: int = 1

var uid: int = 0
var base_id: StringName
var rarity: int = ItemRarity.Tier.STANDARD
var perks: Array[StringName] = []
var upgrade: int = 0
## 전설·유니크 같은 고유 이름. 비어 있으면 기본 이름을 쓴다.
var custom_name: String = ""


static func create(base: StringName, tier: int = ItemRarity.Tier.STANDARD, perk_ids: Array[StringName] = [],
		name_override: String = "") -> WeaponItem:
	var it := WeaponItem.new()
	it.uid = _next_uid
	_next_uid += 1
	it.base_id = base
	it.rarity = ItemRarity.clamp_tier(tier)
	it.perks = perk_ids.duplicate()
	it.custom_name = name_override
	return it


## 등급에 맞춰 특성을 굴려 만든다(전설 이상이면 고유 이름이 붙는다. 신화 이상은 대장간에서 보스 핵으로만 굴린다).
static func roll(base: StringName, tier: int, rng: RandomNumberGenerator) -> WeaponItem:
	var gun := GameDB.weapon(base)
	var perks_rolled := WeaponPerks.roll(tier, base, gun != null, gun != null and not gun.uses_heat, rng)
	var it := create(base, tier, perks_rolled)
	if tier >= ItemRarity.Tier.LEGENDARY:
		var sig: Array = WeaponPerks.SIGNATURES.get(base, [])
		if not sig.is_empty():
			it.custom_name = String(sig[1])
	return it


func gun_data() -> WeaponData:
	return GameDB.weapon(base_id)


func melee_data() -> MeleeData:
	return GameDB.melee(base_id)


func is_gun() -> bool:
	return gun_data() != null


func is_valid() -> bool:
	return gun_data() != null or melee_data() != null


func slot() -> int:
	var g := gun_data()
	if g:
		return Slot.PRIMARY if g.slot == WeaponData.Slot.PRIMARY else Slot.SECONDARY
	return Slot.MELEE


func base_name() -> String:
	var g := gun_data()
	if g:
		return g.display_name
	var m := melee_data()
	return m.display_name if m else String(base_id)


func display_name() -> String:
	var n := custom_name if custom_name != "" else base_name()
	return "%s +%d" % [n, upgrade] if upgrade > 0 else n


func rarity_name() -> String:
	return ItemRarity.tier_name(rarity)


func color() -> Color:
	return ItemRarity.tier_color(rarity)


## t초일 때의 등급 색(위 등급은 반짝이거나 무지개로 돈다)
func color_at(t: float) -> Color:
	return ItemRarity.animated_color(rarity, t)


func class_label() -> String:
	var g := gun_data()
	return g.class_label() if g else "근접 무기"


func has_perk(id: StringName) -> bool:
	return perks.has(id)


## 기준값: 일반 등급일 때의 시장가치(은화, 데이터의 price)
func price() -> int:
	return base_price_of(base_id)


## 시장가치(은화): 기준값 × 등급 배수. 강화는 넣지 않는다(같은 무기·같은 등급이면 값이 같다).
## 원으로 값이 정해진 무기(FIXED_WON)는 100원 아래를 버린 은화다. 정확한 값은 market_value_won.
func market_value() -> int:
	return value_of(base_id, rarity)


## 시장가치(원, int64): 은화로 나누어떨어지지 않는 값(가장 비싼 GOD 무기)도 정확히 센다. 화면에 적을 때는 이것을 쓴다.
func market_value_won() -> int:
	return value_won_of(base_id, rarity)


## 기본 무기의 기준값(일반 등급일 때의 시장가치). 모르는 무기면 가장 낮은 기준값.
static func base_price_of(base: StringName) -> int:
	var g := GameDB.weapon(base)
	if g:
		return g.price
	var m := GameDB.melee(base)
	return m.price if m else ItemRarity.BASE_VALUE_MIN


## 기본 무기가 그 등급일 때의 시장가치(은화, 강화 전. 원으로 값이 정해진 무기는 100원 아래를 버린다)
static func value_of(base: StringName, tier: int) -> int:
	if FIXED_WON.has(base):
		return value_won_of(base, tier) / Money.WON_PER_SILVER
	return ItemRarity.weapon_value(base_price_of(base), tier, int(FIXED_VALUES.get(base, 0)))


## 기본 무기가 그 등급일 때의 시장가치(원, int64, 강화 전)
static func value_won_of(base: StringName, tier: int) -> int:
	if FIXED_WON.has(base):
		return ItemRarity.weapon_value_won(base_price_of(base), tier, int(FIXED_WON[base]))
	return value_of(base, tier) * Money.WON_PER_SILVER


## 지금까지 강화에 쓴 은화
func upgrade_spent() -> int:
	var total := 0
	for i in mini(upgrade, UPGRADE_SILVER.size()):
		total += UPGRADE_SILVER[i]
	return total


## 공방에 되팔 때 받는 은화: (시장가치 + 강화에 쓴 은화)의 절반
func sell_value() -> int:
	return Money.sell_price(market_value() + upgrade_spent())


## 설명에 붙이는 값 한 줄: "시장가치 금화 9 · 은화 0 (9만 원)". 원은 market_value_won으로 정확히 적는다.
func value_line() -> String:
	return "시장가치 %s" % Money.full_text_won(market_value_won())


# --- 효과 ---

## 등급 피해 배수(일반 ×1 → 전설 ×3 → meme ×34, ItemRarity.damage_mult). 저장에는 등급만 있으므로 예전 무기도 이 값을 따른다.
func grade_damage_mult() -> float:
	return ItemRarity.damage_mult(rarity)


## 피해 배율: 등급 배수 × 강화 단계 × 예리함. 총·근접·연쇄 약점 폭발이 모두 이 값을 곱한다.
func damage_mult() -> float:
	var m := grade_damage_mult() * (1.0 + UPGRADE_STEP * upgrade)
	if has_perk(&"keen"):
		m *= 1.1
	return m


func reload_mult() -> float:
	return 1.2 if has_perk(&"quick_hands") and is_gun() else 1.0


## 근접 공격 속도(전조·회복 시간을 나눈다)
func melee_speed_mult() -> float:
	return 1.12 if has_perk(&"quick_hands") and not is_gun() else 1.0


func mag_capacity() -> int:
	var g := gun_data()
	if g == null or g.uses_heat:
		return g.magazine_size if g else 0
	return int(round(g.magazine_size * (1.3 if has_perk(&"extended_mag") else 1.0)))


func recoil_mult() -> float:
	return 0.75 if has_perk(&"steady") else 1.0


## 스킬 「패리」의 자세 시간 보너스(초). 근접 칸에 든 무기의 특성 「균형 잡힌 날」이면 +0.05초(SkillCaster.parry_window).
func parry_bonus() -> float:
	return 0.05 if has_perk(&"balanced") else 0.0


func stagger_mult() -> float:
	return 1.35 if has_perk(&"heavy_blow") else 1.0


func counter_mult() -> float:
	return 1.6 if has_perk(&"counter_edge") else 1.0


## 명중마다 더하는 상태이상 누적
func extra_buildup() -> Dictionary:
	return StatusEffects.buildup_from(12.0 if has_perk(&"incendiary") else 0.0, 0.0, 0.0,
		15.0 if has_perk(&"serrated") else 0.0, 14.0 if has_perk(&"venomous") else 0.0)


## 비교·툴팁에 쓰는 핵심 수치 한 줄. 피해는 등급·강화·특성을 곱한 값이고, 일반보다 높은 등급은 끝에 등급 배수를 붙인다.
func stat_line() -> String:
	var g := gun_data()
	var mult := damage_mult()
	var grade := "" if rarity == ItemRarity.Tier.STANDARD else " · 등급 피해 %s" % ItemRarity.damage_text(rarity)
	if g:
		var dmg := ("%d×%d" % [int(round(g.damage * mult)), g.pellets]) if g.pellets > 1 else "%d" % int(round(g.damage * mult))
		var feed := "과열식" if g.uses_heat else "탄창 %d" % mag_capacity()
		return "피해 %s · 분당 %d발 · 사거리 %dm · %s%s" % [dmg, int(g.rounds_per_minute), int(g.max_range), feed, grade]
	var m := melee_data()
	if m:
		return "약공격 %d · 강공격 %d%s" % [int(round(m.light_damage * mult)), int(round(m.heavy_damage * mult)), grade]
	return ""


## 특성 설명 목록
func perk_lines() -> Array[String]:
	var out: Array[String] = []
	for p in perks:
		out.append("%s — %s" % [WeaponPerks.name_of(p), WeaponPerks.desc_of(p)])
	return out


# --- 저장 ---

func to_dict() -> Dictionary:
	var ps: Array[String] = []
	for p in perks:
		ps.append(String(p))
	return {"base": String(base_id), "grade": rarity, "perks": ps, "upgrade": upgrade, "name": custom_name}


## 저장 문서에서 되살린다. 알 수 없는 무기면 null.
## 등급(지금 14단계)은 "grade"에 있다. 예전 저장(6단계 희귀도 "rarity")은 같은 이름의 등급으로 옮긴다(예전 유니크 → 유니크).
static func from_dict(d: Dictionary) -> WeaponItem:
	var base := StringName(d.get("base", ""))
	if GameDB.weapon(base) == null and GameDB.melee(base) == null:
		return null
	var ps: Array[StringName] = []
	for p in d.get("perks", []):
		if WeaponPerks.has(StringName(p)):
			ps.append(StringName(p))
	var tier := int(d.grade) if d.has("grade") else ItemRarity.from_legacy(int(d.get("rarity", 0)))
	var it := create(base, tier, ps, String(d.get("name", "")))
	it.upgrade = clampi(int(d.get("upgrade", 0)), 0, 3)
	return it
