"""3지역 써디 정글의 몬스터 데이터 표. tools/gen_enemy_data.py가 불러 SPECIES에 더한다.

정글투숭이 + 7종(희귀 1: 이끼섬 거북) + 보스 「동물의 왕-국」과 보스가 부르는 것들(정글 고블린, 카탈로그에 세지 않는 분신).
레벨대는 Lv 37~48(사장님 결정). 보스와 보스가 부르는 모든 것은 Lv 50 고정(사장님 결정, 처음에는 Lv 20이었다):
보스·분신은 데이터가 Lv 50이고, 불려 온 밀림의 생물과 정글 고블린(데이터는 Lv 48)은 BeastKingdom이 EnemyLevel로 Lv 50에 맞춘다.
경험치는 예전(Lv 16~20 때) 값의 17배(레벨 곡선에 맞춤, 몬스터_카탈로그.md 「레벨과 경험치」).
"""
from __future__ import annotations

# 위협 등급(EnemyData.ThreatTier)
NORMAL, ENHANCED, RARE, ELITE, BOSS = range(5)
# 공격 종류(EnemyAttackData.Kind)
STRIKE, LUNGE, CHARGE, PROJECTILE, SHOT, SPECIAL = range(6)
# 공격권 그룹(EnemyAttackData.TokenGroup)
TOKEN_NONE, TOKEN_MELEE, TOKEN_RANGED = range(3)
# 보스 체력 배수(gen_enemy_data.py의 BOSS_HP_MULT와 같다: 사장님 결정 2026-12, 보스 체력 3배. 소환수·분신은 그대로)
BOSS_HP_MULT = 3


def atk(aid: str, name: str, kind: int, **kw) -> dict:
    d = {"id": aid, "display_name": name, "kind": kind}
    d.update(kw)
    return d


SPECIES: list[dict] = [
    # --- 3지역 써디 정글 ---
    dict(
        id="jungle_monkey", display_name="정글투숭이", family="원숭이", threat_tier=NORMAL, combat_role="협공",
        description="긴 팔과 둥글게 말린 꼬리의 밀림 원숭이. 무조건 둘이 붙어 다닌다. 싸움이 붙으면 한 마리가 앞에서 "
        "손뼉을 치고 열매를 던지며 시선을 끄는 동안, 다른 하나가 등 뒤로 돌아가 덮친다(등 뒤 덮치기는 막을 수 없다). "
        "앞에 선 녀석만 보지 말고 뒤를 살펴라. 짝을 잃으면 남은 하나가 분노해 빨라지고 사나워진다. 머리가 약점이다.",
        level=38, max_hp=150, defense=0.05, walk_speed=2.8, run_speed=7.4, turn_speed_deg=540, poise=30,
        stagger_duration=0.8, mass_kg=22, sight_range=30, sight_fov_deg=200, proximity_sense=4.0, hearing_mult=1.4,
        leash_radius=40, pack_alert_radius=18,
        attacks=[
            atk("claw_swipe", "할퀴기", STRIKE, max_range=1.9, windup=0.45, active_time=0.15, recovery=0.55, cooldown=1.4,
                damage=12, reach=1.7, hit_angle_deg=90, knockback=2, bleed_buildup=14),
            atk("fruit_throw", "열매 던지기", PROJECTILE, parryable=False, min_range=4.0, max_range=16.0, windup=0.8,
                active_time=0.1, recovery=0.5, cooldown=2.8, damage=9, projectile_speed=16, projectile_gravity=9,
                projectile_blast_radius=1.6, token_group=TOKEN_RANGED),
            atk("back_pounce", "등 뒤 덮치기", LUNGE, parryable=False, min_range=1.8, max_range=7.0, windup=0.8,
                active_time=0.45, recovery=0.6, cooldown=3.0, damage=17, reach=1.4, hit_angle_deg=70, move_speed=12,
                knockback=5, token_group=TOKEN_NONE),
            atk("taunt", "손뼉 약 올리기", SPECIAL, parryable=False, min_range=0.0, max_range=14.0, windup=0.8,
                active_time=0.8, recovery=0.4, cooldown=7.0, weight=0.6, token_group=TOKEN_NONE),
        ],
        burn_mult=1.2, xp_reward=1190, resonance_on_kill=6, ammo_drop_chance=0.35, heal_drop_chance=0.08,
        model_id="jungle_monkey",
    ),
    dict(
        id="dart_frog", display_name="방울독 개구리", family="양서류", threat_tier=NORMAL, combat_role="견제·독",
        description="파란 바탕에 검은 점이 박힌 손바닥만 한... 아니, 강아지만 한 독개구리. 낮에만 물가에 나온다. "
        "목의 울음주머니를 방울처럼 부풀렸다가 독 점액을 뱉고(독), 긴 혀로 채찍처럼 휘감아 끌어당긴다. "
        "부풀어 오른 울음주머니가 약점이다. 공격한 뒤에는 폴짝 뛰어 물러난다. 독은 듣지 않고 냉기에 약하다.",
        level=37, max_hp=110, defense=0.0, walk_speed=2.0, run_speed=6.0, turn_speed_deg=480, poise=20,
        stagger_duration=0.8, mass_kg=6, sight_range=22, sight_fov_deg=220, proximity_sense=3.5, hearing_mult=1.0,
        leash_radius=30, pack_alert_radius=12,
        attacks=[
            atk("poison_spit", "독 점액 뱉기", PROJECTILE, parryable=False, min_range=3.0, max_range=15.0, windup=0.9,
                active_time=0.1, recovery=0.5, cooldown=2.6, damage=9, projectile_speed=15, projectile_gravity=8,
                projectile_blast_radius=1.6, poison_buildup=34, token_group=TOKEN_RANGED),
            atk("toxic_lick", "독혀 채찍", STRIKE, parryable=False, max_range=4.0, windup=0.8, active_time=0.2,
                recovery=0.7, cooldown=3.6, damage=8, reach=4.0, hit_angle_deg=30, knockback=-4, poison_buildup=28),
        ],
        burn_mult=1.3, chill_mult=1.5, poison_mult=0.0, xp_reward=1050, resonance_on_kill=5, ammo_drop_chance=0.35,
        heal_drop_chance=0.08, model_id="dart_frog", appears="day",
    ),
    dict(
        id="vine_snake", display_name="덩굴흉내 뱀", family="뱀", threat_tier=NORMAL, combat_role="매복",
        description="나무뿌리와 덩굴 사이에 늘어져 덩굴인 척하는 초록 뱀. 가까이 오면 고개를 쳐들고 멀리서 튀어 물며(독), "
        "곁에 붙으면 몸으로 휘감아 조인다(막을 수 없다, 잠깐 움직임이 느려진다). 튀어 문 뒤 몸을 거두는 틈에 "
        "머리를 노려라. 불에 잘 탄다.",
        level=40, max_hp=140, defense=0.05, walk_speed=1.6, run_speed=6.0, turn_speed_deg=400, poise=30,
        stagger_duration=0.9, mass_kg=14, sight_range=16, sight_fov_deg=360, proximity_sense=4.5, hearing_mult=0.8,
        leash_radius=30,
        attacks=[
            atk("strike_bite", "독니 튀어 물기", LUNGE, min_range=2.5, max_range=7.0, windup=0.55, active_time=0.35,
                recovery=0.8, cooldown=2.4, damage=15, reach=1.4, hit_angle_deg=60, move_speed=16, knockback=3,
                poison_buildup=30),
            atk("coil_squeeze", "휘감아 조이기", STRIKE, parryable=False, max_range=2.2, windup=0.8, active_time=0.25,
                recovery=0.9, cooldown=4.0, damage=18, reach=2.2, hit_angle_deg=80, knockback=0),
        ],
        burn_mult=1.6, chill_mult=1.2, bleed_mult=0.8, xp_reward=1120, resonance_on_kill=5, ammo_drop_chance=0.3,
        heal_drop_chance=0.08, model_id="vine_snake",
    ),
    dict(
        id="shadow_jaguar", display_name="밤그늘 표범", family="고양잇과", threat_tier=ELITE, combat_role="기습",
        description="밤에만 밀림을 거니는 검은 표범. 어둠 속 검은 털에 희미한 고리 무늬가 비친다. 그늘 속으로 녹아들 듯 "
        "사라졌다가(그동안은 맞지 않는다) 등 뒤에서 나타나 덮친다(막을 수 없다, 출혈). 사라질 때 풀숲이 흔들리는 소리와 "
        "다시 나타나기 직전 빛나는 두 눈이 단서다. 덮친 뒤에는 잠깐 물러난다. 머리가 약점이다.",
        level=45, max_hp=620, defense=0.08, walk_speed=2.4, run_speed=9.2, turn_speed_deg=480, poise=70,
        stagger_duration=1.0, mass_kg=90, sight_range=36, sight_fov_deg=160, proximity_sense=5.0, hearing_mult=1.5,
        leash_radius=50,
        attacks=[
            atk("shadow_pounce", "그늘 덮치기", LUNGE, parryable=False, min_range=3.0, max_range=9.0, windup=0.8,
                active_time=0.5, recovery=0.8, cooldown=3.4, damage=28, reach=1.6, hit_angle_deg=70, move_speed=15,
                knockback=7, bleed_buildup=30),
            atk("rake", "앞발 할퀴기", STRIKE, max_range=2.4, windup=0.5, active_time=0.18, recovery=0.6, cooldown=1.6,
                damage=18, reach=2.2, hit_angle_deg=100, knockback=3, bleed_buildup=22),
            atk("fade", "그늘 숨기", SPECIAL, parryable=False, min_range=0.0, max_range=30.0, windup=0.8, active_time=0.6,
                recovery=0.2, cooldown=10.0, weight=0.6, token_group=TOKEN_NONE),
        ],
        burn_mult=1.1, chill_mult=0.9, xp_reward=5100, resonance_on_kill=16, ammo_drop_chance=0.8, heal_drop_chance=0.3,
        model_id="shadow_jaguar", appears="night",
    ),
    dict(
        id="great_beak", display_name="왕부리새", family="큰부리새", threat_tier=NORMAL, combat_role="사격·교란",
        description="몸통만 한 귤빛 부리를 단 검은 새. 낮에만 강가와 숲 가장자리를 맴돈다. 큰 부리로 씨앗을 세 알씩 "
        "기관총처럼 뱉고, 부리를 앞세워 내리꽂는다(막을 수 있다). 단단한 부리는 총알을 튕겨 낸다 — "
        "부리 말고 머리와 몸통을 노려라.",
        level=40, max_hp=95, defense=0.0, walk_speed=3.0, run_speed=8.0, turn_speed_deg=520, poise=18,
        stagger_duration=0.8, mass_kg=3, sight_range=34, sight_fov_deg=300, proximity_sense=5.0, hearing_mult=1.3,
        leash_radius=40, pack_alert_radius=18,
        attacks=[
            atk("seed_volley", "씨앗 연발", PROJECTILE, parryable=False, min_range=5.0, max_range=22.0, windup=0.8,
                active_time=0.1, recovery=0.6, cooldown=3.0, damage=7, projectile_speed=22, projectile_gravity=4,
                projectile_blast_radius=1.2, token_group=TOKEN_RANGED),
            atk("beak_dive", "부리 내리꽂기", LUNGE, min_range=1.8, max_range=8.0, windup=0.6, active_time=0.5,
                recovery=0.9, cooldown=3.2, damage=14, reach=1.4, hit_angle_deg=80, move_speed=13, knockback=3),
        ],
        burn_mult=1.3, xp_reward=985, resonance_on_kill=5, ammo_drop_chance=0.35, heal_drop_chance=0.08,
        model_id="great_beak", appears="day",
    ),
    dict(
        id="gulp_trap", display_name="꿀꺽 파리지옥", family="포식 식물", threat_tier=NORMAL, combat_role="함정",
        description="늪과 강가 진흙에 넓게 펼친 붉은 덫 잎. 평범한 풀숲처럼 보이지만 바로 곁(3m)을 밟으면 가시 돋친 덫이 "
        "덥석 닫힌다(막을 수 없다, 잠깐 붙잡힌다). 멀리 있으면 소화액을 뿌린다(독). 덫을 닫은 뒤 다시 벌리는 동안 "
        "붉은 속살이 드러난다(약점). 움직이지 못하고 불에 아주 약하다. 1지역 덩굴 아귀꽃과 달리 줄기를 뻗지 않는다.",
        level=41, max_hp=220, defense=0.08, walk_speed=0.0, run_speed=0.0, turn_speed_deg=220, poise=60,
        stagger_duration=0.9, mass_kg=120, sight_range=14, sight_fov_deg=360, proximity_sense=3.0, hearing_mult=0.5,
        leash_radius=20,
        attacks=[
            atk("trap_snap", "덫 덥석", STRIKE, parryable=False, max_range=3.0, windup=0.8, active_time=0.2, recovery=1.6,
                cooldown=2.6, damage=26, reach=3.0, hit_angle_deg=140, knockback=-2),
            atk("acid_spray", "소화액 뿌리기", PROJECTILE, parryable=False, min_range=3.0, max_range=12.0, windup=1.0,
                active_time=0.1, recovery=0.7, cooldown=3.4, damage=10, projectile_speed=12, projectile_gravity=9,
                projectile_blast_radius=2.4, poison_buildup=22, token_group=TOKEN_RANGED),
        ],
        burn_mult=2.0, chill_mult=1.2, bleed_mult=0.3, poison_mult=0.2, xp_reward=1190, resonance_on_kill=5,
        ammo_drop_chance=0.3, heal_drop_chance=0.1, model_id="gulp_trap",
    ),
    dict(
        id="rhino_beetle", display_name="뿔장수 철갑충", family="갑충", threat_tier=ENHANCED, combat_role="돌격·방어",
        description="큰 뿔을 단 검푸른 철갑 딱정벌레(키가 사람 허리만 하다). 신전과 뿌리 둘레를 지킨다. 머리와 뿔은 "
        "총알이 박히지 않을 만큼 단단하다. 뿔을 낮추고 돌진하다 나무·바위·기둥에 부딪히면 뒤집혀 배(약점)를 드러낸다. "
        "딱지날개를 펴고 뛰어오를 때는 날개 밑(약점)이 드러난다. 감전에 약하다. 2지역 모래 풍뎅이와 달리 공을 굴리지 않는다.",
        level=43, max_hp=380, defense=0.18, walk_speed=1.8, run_speed=6.5, turn_speed_deg=220, poise=90,
        stagger_duration=1.0, mass_kg=160, sight_range=22, sight_fov_deg=140, proximity_sense=3.0, hearing_mult=0.8,
        leash_radius=35,
        attacks=[
            atk("horn_charge", "뿔 돌진", CHARGE, parryable=False, min_range=4.0, max_range=14.0, windup=1.0, active_time=1.0,
                recovery=0.8, cooldown=4.0, damage=22, reach=1.6, hit_angle_deg=60, move_speed=13, knockback=10,
                wall_stun=3.0),
            atk("horn_toss", "뿔 퍼올리기", STRIKE, max_range=2.6, windup=0.7, active_time=0.2, recovery=0.8, cooldown=2.2,
                damage=18, reach=2.6, hit_angle_deg=80, knockback=9),
            atk("wing_hop", "날개 펴고 뛰기", LUNGE, parryable=False, min_range=5.0, max_range=9.5, windup=0.9,
                active_time=0.8, recovery=0.8, cooldown=6.0, damage=14, reach=1.8, hit_angle_deg=80, move_speed=10,
                knockback=6, weight=0.7),
        ],
        burn_mult=0.9, chill_mult=1.2, shock_mult=1.6, bleed_mult=0.4, xp_reward=2720, resonance_on_kill=10,
        ammo_drop_chance=0.5, heal_drop_chance=0.15, model_id="rhino_beetle",
    ),
    dict(
        id="moss_tortoise", display_name="이끼섬 거북", family="거북", threat_tier=RARE, combat_role="방어·버티기",
        description="등딱지 위에 이끼와 고사리, 작은 나무까지 자라 걸어 다니는 섬처럼 보이는 늙은 거북. 천둥 폭포 웅덩이 "
        "가에만 한 마리 산다. 등딱지는 거의 뚫리지 않는다. 물줄기를 뿜고, 몸을 들었다 내리찍어 둘레를 흔들며(막을 수 없다), "
        "다치면 등딱지 속에 숨어 상처를 아문다. 머리를 내밀었을 때만 머리(약점)를 맞힐 수 있다. "
        "처음 쓰러뜨리면 「거북섬의 작살」을 반드시 떨어뜨린다.",
        level=47, max_hp=1500, defense=0.2, walk_speed=1.0, run_speed=2.2, turn_speed_deg=120, poise=200,
        stagger_duration=1.2, mass_kg=900, sight_range=24, sight_fov_deg=240, proximity_sense=5.0, hearing_mult=0.7,
        leash_radius=40,
        attacks=[
            atk("snap_bite", "부리 물기", STRIKE, max_range=3.0, windup=0.7, active_time=0.2, recovery=0.9, cooldown=2.2,
                damage=24, reach=2.8, hit_angle_deg=60, knockback=6),
            atk("shell_slam", "등딱지 내려찍기", STRIKE, parryable=False, max_range=4.5, windup=1.2, active_time=0.25,
                recovery=1.1, cooldown=5.0, damage=26, reach=4.5, hit_angle_deg=360, knockback=10),
            atk("water_jet", "물줄기 뿜기", PROJECTILE, parryable=False, min_range=5.0, max_range=20.0, windup=1.0,
                active_time=0.1, recovery=0.8, cooldown=4.0, damage=14, projectile_speed=20, projectile_gravity=5,
                projectile_blast_radius=2.2, knockback=8, token_group=TOKEN_RANGED),
            atk("withdraw", "등딱지에 숨기", SPECIAL, parryable=False, min_range=0.0, max_range=30.0, windup=0.8,
                active_time=0.4, recovery=0.3, cooldown=14.0, weight=0.5, token_group=TOKEN_NONE),
        ],
        burn_mult=0.8, chill_mult=0.8, shock_mult=1.3, bleed_mult=0.3, poison_mult=0.5, xp_reward=8840,
        resonance_on_kill=24, ammo_drop_chance=1.0, heal_drop_chance=0.5, model_id="moss_tortoise",
    ),
    # --- 3지역 보스 ---
    dict(
        id="beast_kingdom", display_name="동물의 왕-국", family="키메라", threat_tier=BOSS, combat_role="보스·소환",
        description="밀림의 모든 생물이 하나로 합쳐진 짐승의 왕. 사자의 머리와 갈기, 철갑충의 뿔, 표범 무늬 앞발, "
        "왕부리새의 머리와 날개, 거북의 등딱지, 뱀 꼬리가 한 몸에 붙어 있다. 짐승왕의 광장 왕좌에 웅크려 잠들어 있다. "
        "깨어나면 「왕국의 부름」으로 밀림의 생물을 종류마다 한 마리씩(정글투숭이는 한 쌍) 모두 불러내고, "
        "부른 것이 하나라도 남아 있으면 「백성의 방패」(방벽)가 모든 공격을 막는다. 2단계에는 정예 근위대 다섯을, "
        "3단계에는 분신 셋을 만들고 분신이 다 쓰러지면 정글 고블린 열을 부른다. 방벽이 풀리면 왕국이 흔들려 "
        "가슴의 「왕국의 심장」(약점)이 드러난다. 왕과 왕이 부르는 것은 모두 Lv 50이다. "
        "부위마다 공격이 다르다: 사자 발톱, 철갑충 뿔 돌진(돌 석상에 부딪히면 기절), 뒤쪽을 노리는 뱀 꼬리 독, "
        "날개 돌풍과 왕부리 씨앗 세례(2단계), 등딱지 지진(3단계).",
        # 체력 5,200 × 3(보스 체력 3배, 사장님 결정 2026-12). 단계 문턱(%)·부르는 것(분신 포함)의 체력은 그대로다.
        level=50, max_hp=5200 * BOSS_HP_MULT, defense=0.2, walk_speed=2.8, run_speed=7.0, turn_speed_deg=110, poise=420,
        stagger_duration=1.6, mass_kg=3600, sight_range=55, sight_fov_deg=240, proximity_sense=9.0, hearing_mult=1.0,
        leash_radius=44, boss_status_rules=True,
        attacks=[
            atk("lion_claw", "사자 발톱", STRIKE, max_range=4.8, windup=0.75, active_time=0.2, recovery=0.9, cooldown=2.2,
                damage=32, reach=4.8, hit_angle_deg=100, knockback=6, bleed_buildup=20),
            atk("horn_charge", "철갑충 뿔 돌진", CHARGE, parryable=False, min_range=6.0, max_range=18.5, windup=1.1,
                active_time=0.9, recovery=1.3, cooldown=5.5, damage=42, reach=3.6, hit_angle_deg=60, move_speed=17,
                knockback=12, wall_stun=3.6),
            atk("serpent_tail", "뱀 꼬리 독", STRIKE, parryable=False, max_range=7.5, windup=0.85, active_time=0.3,
                recovery=1.0, cooldown=4.0, damage=20, reach=7.5, hit_angle_deg=360, knockback=6, weight=1.2,
                poison_buildup=45),
            atk("wing_gale", "날개 돌풍", SPECIAL, parryable=False, min_range=0.0, max_range=15.0, windup=1.1,
                active_time=0.6, recovery=0.8, cooldown=9.0, damage=14, knockback=15, token_group=TOKEN_NONE),
            atk("seed_barrage", "왕부리 씨앗 세례", PROJECTILE, parryable=False, min_range=6.0, max_range=34.0, windup=1.0,
                active_time=0.1, recovery=0.8, cooldown=5.0, damage=15, projectile_speed=20, projectile_gravity=6,
                projectile_blast_radius=2.4, token_group=TOKEN_RANGED),
            atk("shell_quake", "등딱지 지진", SPECIAL, parryable=False, min_range=0.0, max_range=14.0, windup=1.4,
                active_time=0.4, recovery=1.0, cooldown=8.0, damage=30, knockback=10, token_group=TOKEN_NONE),
            atk("roar", "포효", SPECIAL, parryable=False, min_range=0.0, max_range=60.0, windup=1.2, active_time=0.8,
                recovery=0.5, cooldown=99.0, weight=0.0, token_group=TOKEN_NONE),
        ],
        burn_mult=0.8, chill_mult=0.9, shock_mult=1.1, bleed_mult=0.9, poison_mult=0.6, xp_reward=37400,
        resonance_on_kill=60, ammo_drop_chance=1.0, heal_drop_chance=1.0, model_id="beast_kingdom",
    ),
    # --- 보스가 부르는 것 ---
    dict(
        id="jungle_goblin", display_name="정글 고블린", family="고블린", threat_tier=NORMAL, combat_role="사격·독(바람총)",
        description="얼굴을 통째로 가리는 긴 코의 나무 가면을 쓰고, 머리 뒤로 큰 잎을 부채처럼 펼치고 잎 망토를 두른 밀림의 고블린. "
        "1지역 고블린·사막 고블린과 달리 칼이나 총 대신 긴 바람총을 든다. 「동물의 왕-국」이 마지막 단계에 부르는 왕국의 근위대로, "
        "왕이 부를 때만 나타난다. 거리를 두고 독침을 불고(독), 곁에 붙으면 독침으로 찌르거나(막을 수 있다) 뒤로 재주를 넘어 "
        "물러난다. 나무 가면은 총알을 막는다(부수면 맨얼굴이 약점이 된다). 허리 뒤에 찬 독 박이 큰 약점이다 — 옆이나 뒤로 돌아 "
        "노려라. 잎 망토 때문에 불에 약하다.",
        level=48, max_hp=170, defense=0.05, walk_speed=2.6, run_speed=6.6, turn_speed_deg=520, poise=28,
        stagger_duration=0.8, mass_kg=30, sight_range=32, sight_fov_deg=170, proximity_sense=4.0, hearing_mult=1.2,
        leash_radius=40, pack_alert_radius=20,
        attacks=[
            atk("blow_dart", "독침 바람총", PROJECTILE, parryable=False, min_range=4.0, max_range=22.0, windup=0.85,
                active_time=0.1, recovery=0.55, cooldown=2.6, damage=8, projectile_speed=34, projectile_gravity=1.5,
                projectile_blast_radius=0.9, poison_buildup=24, token_group=TOKEN_RANGED),
            atk("dart_stab", "독침 찌르기", STRIKE, max_range=1.9, windup=0.5, active_time=0.15, recovery=0.6, cooldown=1.8,
                damage=12, reach=1.7, hit_angle_deg=80, knockback=2, poison_buildup=18),
            # 뒤로 재주넘기는 공격이 아니라 몸짓이다(JungleGoblin.start_flip: 곁에 붙으면 뒤로 넘어 물러난다).
        ],
        burn_mult=1.5, poison_mult=0.3, xp_reward=1530, resonance_on_kill=6, ammo_drop_chance=0.35,
        heal_drop_chance=0.08, model_id="jungle_goblin",
    ),
    dict(
        id="beast_kingdom_clone", display_name="동물의 왕-국의 분신", family="키메라", threat_tier=ELITE,
        combat_role="보스 분신", in_catalog=False,
        description="「동물의 왕-국」이 마지막 단계에서 스스로를 나누어 만든 분신. 본체를 꼭 닮았지만 작고, 몸빛이 짙은 이끼색이며 "
        "초록 그림자 같은 기운에 싸여 있다. 사자 발톱·철갑충 뿔 돌진·뱀 꼬리 독을 쓴다. 가슴의 심장이 늘 드러나 있어(약점) "
        "본체보다 훨씬 무르다. 분신이 하나라도 남아 있으면 본체는 방벽 안에 있다.",
        level=50, max_hp=650, defense=0.1, walk_speed=3.0, run_speed=7.4, turn_speed_deg=160, poise=150,
        stagger_duration=1.2, mass_kg=900, sight_range=55, sight_fov_deg=240, proximity_sense=8.0, hearing_mult=1.0,
        leash_radius=44,
        attacks=[
            atk("lion_claw", "사자 발톱", STRIKE, max_range=3.0, windup=0.7, active_time=0.2, recovery=0.8, cooldown=2.0,
                damage=18, reach=3.0, hit_angle_deg=100, knockback=5, bleed_buildup=16),
            atk("horn_charge", "철갑충 뿔 돌진", CHARGE, parryable=False, min_range=5.0, max_range=14.0, windup=1.0,
                active_time=0.8, recovery=1.1, cooldown=5.0, damage=24, reach=2.2, hit_angle_deg=60, move_speed=15,
                knockback=9, wall_stun=3.0),
            atk("serpent_tail", "뱀 꼬리 독", STRIKE, parryable=False, max_range=4.6, windup=0.8, active_time=0.3,
                recovery=0.9, cooldown=3.6, damage=12, reach=4.6, hit_angle_deg=360, knockback=5, weight=1.2,
                poison_buildup=30),
        ],
        burn_mult=0.9, chill_mult=0.9, shock_mult=1.1, bleed_mult=0.9, poison_mult=0.6, xp_reward=5100,
        resonance_on_kill=12, ammo_drop_chance=0.6, heal_drop_chance=0.3, model_id="beast_kingdom_clone",
    ),
]
