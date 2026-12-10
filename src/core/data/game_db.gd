class_name GameDB
extends RefCounted
## data/ 폴더의 정의 리소스를 id로 조회한다.
## 내보내기 빌드에서도 빠지지 않도록 preload로 명시한다.

const WEAPONS := [
	preload("res://data/weapons/rifle_bfa3.tres"),
	preload("res://data/weapons/shotgun_logger.tres"),
	preload("res://data/weapons/energy_re2.tres"),
	preload("res://data/weapons/sniper_l14.tres"),
	preload("res://data/weapons/pistol_bf9.tres"),
	preload("res://data/weapons/pipe_shotgun.tres"),
	preload("res://data/weapons/bolt_rifle.tres"),
	preload("res://data/weapons/scrap_smg.tres"),
]
const MELEE := [
	preload("res://data/melee/sword_survey.tres"),
	preload("res://data/melee/karambit_hook.tres"),
	preload("res://data/melee/twin_moon.tres"),
	preload("res://data/melee/goblin_cleaver.tres"),
	preload("res://data/melee/bone_spear.tres"),
	preload("res://data/melee/hand_axe.tres"),
	preload("res://data/melee/chief_greatblade.tres"),
	preload("res://data/melee/maw_fang.tres"),
	preload("res://data/melee/blood_dagger.tres"),
	preload("res://data/melee/blood_dagger_twin.tres"),
	# 세비 보스 「교도관 대표」를 처음 쓰러뜨리면 떨어뜨리는 열쇠 카람빗(이름은 사장님이 지은 그대로)
	preload("res://data/melee/kiramki.tres"),
	# meme 등급: 살인토끼가 아주 드물게 떨어뜨리는 무지개 뿅망치(지금 얻을 수 있는 가장 비싼 무기)
	preload("res://data/melee/rainbow_mallet.tres"),
	# GOD 등급: 끝 지역(나중에 만든다) 몬스터만 아주아주 드물게 떨어뜨리는 「창세의 새벽」(게임 전체에서 가장 비싼 무기)
	preload("res://data/melee/genesis_dawn.tres"),
]
const SKILLS := [
	preload("res://data/skills/frost_pulse.tres"),
	# 공명 장치 기본 기록: 처음부터 가진 받아치기(사장님 결정, 공명 50)
	preload("res://data/skills/parry.tres"),
	preload("res://data/skills/ambush_leap.tres"),
	preload("res://data/skills/carapace_guard.tres"),
	preload("res://data/skills/fire_spore.tres"),
	preload("res://data/skills/wolf_howl.tres"),
	preload("res://data/skills/tongue_pull.tres"),
	preload("res://data/skills/web_snare.tres"),
	preload("res://data/skills/boar_rush.tres"),
	preload("res://data/skills/echo_sonar.tres"),
	preload("res://data/skills/spore_mine.tres"),
	preload("res://data/skills/moss_regen.tres"),
	preload("res://data/skills/mantis_scythe.tres"),
	# 2지역 세디아
	preload("res://data/skills/thorn_armor.tres"),
	preload("res://data/skills/venom_sting.tres"),
	preload("res://data/skills/sand_hide.tres"),
]
const ENEMIES := [
	preload("res://data/enemies/killer_rabbit.tres"),
	preload("res://data/enemies/rock_charger.tres"),
	preload("res://data/enemies/spore_spitter.tres"),
	preload("res://data/enemies/training_dummy.tres"),
	preload("res://data/enemies/horn_rabbit.tres"),
	preload("res://data/enemies/serial_rabbit.tres"),
	preload("res://data/enemies/ash_wolf.tres"),
	preload("res://data/enemies/wolf_alpha.tres"),
	preload("res://data/enemies/silvermane.tres"),
	preload("res://data/enemies/goblin_scout.tres"),
	preload("res://data/enemies/goblin_brute.tres"),
	preload("res://data/enemies/goblin_gunner.tres"),
	preload("res://data/enemies/goblin_thrower.tres"),
	preload("res://data/enemies/goblin_shaman.tres"),
	preload("res://data/enemies/goblin_chief.tres"),
	preload("res://data/enemies/oneeye_sniper.tres"),
	preload("res://data/enemies/mossback_calf.tres"),
	preload("res://data/enemies/goldhorn_charger.tres"),
	preload("res://data/enemies/thorn_boar.tres"),
	preload("res://data/enemies/bog_toad.tres"),
	preload("res://data/enemies/bark_mantis.tres"),
	preload("res://data/enemies/cave_spider.tres"),
	preload("res://data/enemies/cave_bat.tres"),
	preload("res://data/enemies/bloat_pod.tres"),
	preload("res://data/enemies/spore_mother.tres"),
	preload("res://data/enemies/mire_maw.tres"),
	# 1지역 새 종(그늘 숲·강가)
	preload("res://data/enemies/gloom_owl.tres"),
	preload("res://data/enemies/river_crayfish.tres"),
	preload("res://data/enemies/snap_vine.tres"),
	# 2지역 세디아
	preload("res://data/enemies/needle_cactus.tres"),
	preload("res://data/enemies/barrel_cactus.tres"),
	preload("res://data/enemies/cactus_giant.tres"),
	preload("res://data/enemies/venom_scorpion.tres"),
	preload("res://data/enemies/baby_sphinx.tres"),
	preload("res://data/enemies/sand_worm.tres"),
	preload("res://data/enemies/dune_vulture.tres"),
	preload("res://data/enemies/bandage_mummy.tres"),
	preload("res://data/enemies/sphinx.tres"),
	# 2지역 세디아 새 종(대피라미드 안·야외)
	preload("res://data/enemies/chest_mimic.tres"),
	preload("res://data/enemies/desert_goblin.tres"),
	preload("res://data/enemies/sand_scarab.tres"),
	preload("res://data/enemies/stone_guardian.tres"),
	preload("res://data/enemies/mummy_priest.tres"),
	preload("res://data/enemies/sand_lizard.tres"),
	preload("res://data/enemies/dune_fox.tres"),
] + JungleSpecies.ENEMIES + CitySpecies.ENEMIES + ParegoSpecies.ENEMIES + SikSpecies.ENEMIES + PrisonSpecies.ENEMIES
const CONSUMABLES := [
	preload("res://data/consumables/field_suture.tres"),
	preload("res://data/consumables/purge_ampoule.tres"),
]


static func _find(list: Array, id: StringName) -> Resource:
	for item in list:
		if item.id == id:
			return item
	return null


static func weapon(id: StringName) -> WeaponData:
	return _find(WEAPONS, id)


static func melee(id: StringName) -> MeleeData:
	return _find(MELEE, id)


static func skill(id: StringName) -> SkillData:
	return _find(SKILLS, id)


static func enemy(id: StringName) -> EnemyData:
	return _find(ENEMIES, id)


static func consumable(id: StringName) -> ConsumableData:
	return _find(CONSUMABLES, id)


static func weapons_for_slot(slot: WeaponData.Slot) -> Array[WeaponData]:
	var out: Array[WeaponData] = []
	for w: WeaponData in WEAPONS:
		if w.slot == slot:
			out.append(w)
	return out


static func all_melee() -> Array[MeleeData]:
	var out: Array[MeleeData] = []
	for m: MeleeData in MELEE:
		out.append(m)
	return out



static func analyzable_enemies() -> Array[EnemyData]:
	var out: Array[EnemyData] = []
	for e: EnemyData in ENEMIES:
		if e.is_analyzable():
			out.append(e)
	return out
