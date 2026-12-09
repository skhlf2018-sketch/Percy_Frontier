"""6지역 식시티(옛날 세상)의 몬스터 데이터 표. tools/gen_enemy_data.py가 불러 SPECIES에 더한다.

사장님 결정: 과거(옛날) 형식의 세상. 몬스터는 원시 부족 전사들과 옛날 동물(매머드·검치호랑이 같은 것), 레벨은 전부 Lv 100~136.
부하 보스 「추장추장 고~추장」 Lv 140(진짜 보스 아님, 고추장 항아리를 든 부족 추장)과 진짜 보스 「고추장고추장 초~고추장」 Lv 150
(고~추장을 잡으면 나온다, 초고추장을 들고 있다). 두 보스의 필살기 수치(공격력·공격속도·이동속도와 박치기)는 GochujangBoss.BUFFS에 있다.
부족은 특정 실제 민족을 흉내 내지 않는 가상의 선사 부족이다(뼈·돌·가죽 차림, 흰 흙과 붉은 흙 칠).

경험치: 파레고(×62)에서 지역 레벨이 오른 만큼(가운데 Lv 86 → 118, ×1.37) 올려 지역 배수 ×85(RegionDB.XP_SCALE)에 맞췄다.
체력: 지역 사이 비율(포르스 시티 → 파레고 일반 평균 ×1.35)대로 일반 평균 약 1,300. 강화·희귀는 그 몇 배.
체력과 공격력은 사장님 결정(2026-12): 두 추장 모두 체력 250,000. 「보스 체력 3배」 공용 규칙(BOSS_HP_MULT)은 쓰지 않고 여기서 숫자를 정한다.
  고~추장: 박치기 150(약한 공격) · 항아리 휘두르기 200(센 공격) · 고추장 뿌리기 170(수석이 150~200 사이로).
  초~고추장: 박치기 230 · 병 내려치기 300 · 초고추장 뿜기 250 · 쿵 발 구르기 270(수석이 230~300 사이로).
  필살기는 곱으로 겹친다(GochujangBoss): 필살기 뒤 고~추장 박치기 150×1.75×1.3 ≈ 341 · 휘두르기 350,
  초~고추장 박치기 230×2.25×1.5 ≈ 776 · 내려치기 675.
초~고추장을 처음 잡을 때 한 번 되살아난다(체력 300,000, ChoArena). 그때 「스포츠카」 3대(체력 5,000, 들이받기 한 번에 30)가 같이 나온다.
경험치는 체력이 늘어난 만큼 올리지 않고 레벨 곡선(최고 Lv 120)에 맞춘 예전 값을 그대로 둔다.

공룡 셋(사장님 결정: 고추장 무기를 가방에 넣으면 떨어지는 더 옛날 세상 「식#@싯2347..?티」, 전부 Lv 130~135):
세뿔 방패룡(돌진·프릴 방패, 약점 꼬리 뿌리) · 곤봉꼬리 갑옷룡(꼬리 곤봉 돌려 치기·등 골판, 약점 목 밑) ·
긴목 땅울림룡(강화, 땅 구르기·긴 목 휘두르기, 약점 높이 달린 작은 머리). 경험치는 식시티 짐승과 같은 비율로 레벨에 맞췄다.
"""
from __future__ import annotations

# 위협 등급(EnemyData.ThreatTier)
NORMAL, ENHANCED, RARE, ELITE, BOSS = range(5)
# 공격 종류(EnemyAttackData.Kind)
STRIKE, LUNGE, CHARGE, PROJECTILE, SHOT, SPECIAL = range(6)
# 공격권 그룹(EnemyAttackData.TokenGroup)
TOKEN_NONE, TOKEN_MELEE, TOKEN_RANGED = range(3)

# 털짐승(빙하기 짐승)은 추위에 강하고 불에 약하다.
FUR = dict(chill_mult=0.6, burn_mult=1.2)


def atk(aid: str, name: str, kind: int, **kw) -> dict:
    d = {"id": aid, "display_name": name, "kind": kind}
    d.update(kw)
    return d


SPECIES: list[dict] = [
    dict(
        id="spear_warrior", display_name="돌창 전사", family="원시 부족", threat_tier=NORMAL, combat_role="근접·돌격",
        description="흰 흙으로 얼굴에 줄을 긋고 짐승 가죽을 두른 부족 전사. 돌촉 창으로 찌르고(막을 수 있다), 창을 앞세워 곧게 "
        "달려든다(막을 수 없다 — 옆으로 비켜라). 붉게 칠한 이마가 약점이다. 둘이나 셋이 함께 다닌다.",
        level=104, max_hp=1450, defense=0.1, walk_speed=2.3, run_speed=5.6, turn_speed_deg=400, poise=45,
        stagger_duration=0.9, mass_kg=85, sight_range=30, sight_fov_deg=150, proximity_sense=4.0, hearing_mult=1.1,
        leash_radius=45, pack_alert_radius=18,
        attacks=[
            atk("spear_thrust", "돌창 찌르기", STRIKE, max_range=2.8, windup=0.55, active_time=0.15, recovery=0.6,
                cooldown=1.6, damage=28, reach=2.7, hit_angle_deg=60, knockback=3),
            atk("spear_rush", "돌창 돌격", LUNGE, parryable=False, min_range=3.0, max_range=8.0, windup=0.85,
                active_time=0.45, recovery=0.8, cooldown=4.5, damage=34, reach=1.8, hit_angle_deg=50, move_speed=13,
                knockback=6),
        ],
        xp_reward=17500, resonance_on_kill=8, ammo_drop_chance=0.4, heal_drop_chance=0.1,
        model_id="spear_warrior",
    ),
    dict(
        id="sling_hunter", display_name="돌팔매꾼", family="원시 부족", threat_tier=NORMAL, combat_role="사격",
        description="가죽 끈 팔매를 머리 위로 빙빙 돌리다 주먹만 한 돌을 날리는 부족 사냥꾼(막을 수 없다, 날아오는 돌을 보고 비켜라). "
        "가까이 오면 뒤로 물러나고, 곁에 붙으면 나무 몽둥이를 휘두른다(막을 수 있다). 허리에 찬 불룩한 돌주머니가 약점이다.",
        level=100, max_hp=1150, defense=0.06, walk_speed=2.3, run_speed=5.2, turn_speed_deg=380, poise=30,
        stagger_duration=1.0, mass_kg=70, sight_range=34, sight_fov_deg=150, proximity_sense=4.0, hearing_mult=1.1,
        leash_radius=45, pack_alert_radius=20,
        attacks=[
            atk("sling_stone", "팔매 돌", PROJECTILE, parryable=False, min_range=5.0, max_range=26.0, windup=0.9,
                active_time=0.1, recovery=0.6, cooldown=2.6, damage=20, projectile_speed=26, projectile_gravity=9,
                projectile_blast_radius=0.9, knockback=2, token_group=TOKEN_RANGED),
            atk("club_swing", "몽둥이 휘두르기", STRIKE, max_range=2.2, windup=0.55, active_time=0.15, recovery=0.65,
                cooldown=2.0, damage=22, reach=2.1, hit_angle_deg=100, knockback=4),
        ],
        xp_reward=14000, resonance_on_kill=7, ammo_drop_chance=0.5, heal_drop_chance=0.1,
        model_id="sling_hunter",
    ),
    dict(
        id="drum_shaman", display_name="북 치는 주술사", family="원시 부족", threat_tier=NORMAL, combat_role="지원·충격파",
        description="짐승 뼈 가면을 쓰고 가슴에 큰 가죽 북을 멘 부족 주술사. 둥둥 「전쟁 북」을 울리면 둘레 18m의 몬스터가 10초 동안 "
        "붉게 달아올라 더 세게 친다(공격력 +30%). 곁에 오면 북을 세게 쳐서 둘레를 밀어내는 충격파를 내고(막을 수 없다), 뼈 지팡이로 "
        "찌른다(막을 수 있다). 가슴의 가죽 북이 약점이다 — 주술사부터 쓰러뜨려라.",
        level=112, max_hp=1300, defense=0.06, walk_speed=2.0, run_speed=4.6, turn_speed_deg=340, poise=35,
        stagger_duration=1.0, mass_kg=75, sight_range=32, sight_fov_deg=160, proximity_sense=5.0, hearing_mult=1.2,
        leash_radius=45, pack_alert_radius=22,
        attacks=[
            atk("war_drum", "전쟁 북", SPECIAL, parryable=False, min_range=0.0, max_range=30.0, windup=1.0, active_time=0.3,
                recovery=0.8, cooldown=9.0, weight=1.4, token_group=TOKEN_NONE),
            atk("drum_boom", "북소리 충격파", SPECIAL, parryable=False, min_range=0.0, max_range=5.0, windup=1.0,
                active_time=0.2, recovery=0.9, cooldown=5.0, damage=24, knockback=8, token_group=TOKEN_NONE),
            atk("staff_poke", "뼈 지팡이 찌르기", STRIKE, max_range=2.0, windup=0.5, active_time=0.15, recovery=0.6,
                cooldown=1.8, damage=18, reach=1.9, hit_angle_deg=70, knockback=3),
        ],
        xp_reward=21000, resonance_on_kill=9, ammo_drop_chance=0.45, heal_drop_chance=0.15,
        model_id="drum_shaman",
    ),
    dict(
        id="sabertooth", display_name="검치호랑이", family="옛날 짐승", threat_tier=NORMAL, combat_role="빠른 근접",
        description="윗입술 밖으로 단검 같은 송곳니 두 개가 길게 내려온 황갈색 큰 고양이. 낮게 엎드려 다가오다 덮친다(막을 수 없다). "
        "송곳니 물기는 피를 흘리게 한다(막을 수 있다). 앞에서만 보이는 긴 송곳니가 약점이다 — 덮치기를 비킨 뒤 얼굴을 노려라.",
        level=118, max_hp=1400, defense=0.08, walk_speed=2.6, run_speed=8.0, turn_speed_deg=480, poise=34,
        stagger_duration=0.9, mass_kg=280, sight_range=34, sight_fov_deg=170, proximity_sense=5.0, hearing_mult=1.2,
        leash_radius=50, pack_alert_radius=18,
        attacks=[
            atk("saber_bite", "송곳니 물기", STRIKE, max_range=2.4, windup=0.5, active_time=0.15, recovery=0.55,
                cooldown=1.4, damage=30, reach=2.3, hit_angle_deg=70, knockback=3, bleed_buildup=30),
            atk("pounce", "덮치기", LUNGE, parryable=False, min_range=3.0, max_range=9.0, windup=0.85, active_time=0.5,
                recovery=0.7, cooldown=4.0, damage=36, reach=1.6, hit_angle_deg=60, move_speed=14.5, knockback=6),
        ],
        **FUR, xp_reward=23000, resonance_on_kill=9, ammo_drop_chance=0.35, heal_drop_chance=0.1,
        model_id="sabertooth",
    ),
    dict(
        id="cave_bear", display_name="동굴곰", family="옛날 짐승", threat_tier=NORMAL, combat_role="근접·내리찍기",
        description="어깨에 큰 혹이 솟은 짙은 갈색 곰(서면 3m). 앞발로 할퀴고(막을 수 있다), 뒷발로 일어서서 두 앞발로 땅을 "
        "내리찍는다(막을 수 없다 — 일어서는 것이 보이면 물러나라). 어깨 혹의 빽빽한 털 사이가 약점이다(옆이나 위에서 보인다).",
        level=122, max_hp=2200, defense=0.12, walk_speed=2.0, run_speed=5.6, turn_speed_deg=260, poise=90,
        stagger_duration=1.0, mass_kg=600, sight_range=26, sight_fov_deg=150, proximity_sense=5.0, hearing_mult=1.0,
        leash_radius=45, pack_alert_radius=10,
        attacks=[
            atk("claw_swipe", "앞발 할퀴기", STRIKE, max_range=2.8, windup=0.55, active_time=0.18, recovery=0.6,
                cooldown=1.6, damage=30, reach=2.7, hit_angle_deg=90, knockback=4, bleed_buildup=20),
            atk("rear_slam", "일어서 내리찍기", STRIKE, parryable=False, max_range=3.4, windup=1.0, active_time=0.2,
                recovery=1.0, cooldown=5.0, damage=42, reach=3.3, hit_angle_deg=120, knockback=9),
        ],
        **FUR, xp_reward=26000, resonance_on_kill=10, ammo_drop_chance=0.4, heal_drop_chance=0.15,
        model_id="cave_bear",
    ),
    dict(
        id="woolly_rhino", display_name="털코뿔소", family="옛날 짐승", threat_tier=NORMAL, combat_role="연속 돌진",
        description="긴 털에 덮인 땅딸막한 코뿔소. 콧등의 긴 뿔과 짧은 뿔을 낮추고 세 번까지 연달아 돌진한다(막을 수 없다 — 돌진이 "
        "끝날 때마다 방향을 다시 잡으니 마지막 돌진까지 비켜라. 바위나 고인돌에 부딪히면 어지러워하며 연속 돌진이 끊긴다). 가까우면 뿔로 "
        "걷어올린다(막을 수 있다). 둘이 함께 풀을 뜯는다. 목덜미의 긴 갈기 밑이 약점이다(옆이나 위에서).",
        level=124, max_hp=2600, defense=0.16, walk_speed=1.8, run_speed=5.4, turn_speed_deg=200, poise=150,
        stagger_duration=1.0, mass_kg=2500, sight_range=26, sight_fov_deg=140, proximity_sense=5.0, hearing_mult=1.0,
        leash_radius=50, pack_alert_radius=16,
        attacks=[
            atk("rhino_charge", "코뿔 연속 돌진", CHARGE, parryable=False, min_range=4.0, max_range=14.0, windup=0.9,
                active_time=0.9, recovery=0.6, cooldown=6.0, damage=36, reach=2.0, hit_angle_deg=60, move_speed=14,
                knockback=9, wall_stun=2.2),
            atk("horn_toss", "뿔 걷어올리기", STRIKE, max_range=2.8, windup=0.6, active_time=0.2, recovery=0.7,
                cooldown=2.0, damage=30, reach=2.7, hit_angle_deg=80, knockback=8),
        ],
        **FUR, xp_reward=27000, resonance_on_kill=10, ammo_drop_chance=0.45, heal_drop_chance=0.15,
        model_id="woolly_rhino",
    ),
    dict(
        id="woolly_mammoth", display_name="털북숭이 매머드", family="옛날 짐승", threat_tier=ENHANCED, combat_role="큰 돌진",
        description="긴 적갈색 털에 덮인 등높이 3.4m의 매머드. 둥글게 휜 두 상아를 앞세워 멀리서부터 땅을 울리며 돌진한다(막을 수 없다 — "
        "고인돌이나 바위에 부딪히게 하면 한참 어지러워한다). 긴 코로 내려치고(막을 수 없다), 상아를 옆으로 휘두른다(막을 수 있다). "
        "엉덩이의 짧은 꼬리 밑이 약점이다 — 돌진을 비킨 뒤 뒤로 돌아가라.",
        level=128, max_hp=5600, defense=0.16, walk_speed=1.8, run_speed=5.0, turn_speed_deg=120, poise=260,
        stagger_duration=1.2, mass_kg=6000, sight_range=34, sight_fov_deg=160, proximity_sense=6.0, hearing_mult=0.9,
        leash_radius=55, pack_alert_radius=20,
        attacks=[
            atk("tusk_charge", "상아 돌진", CHARGE, parryable=False, min_range=6.0, max_range=18.0, windup=1.2,
                active_time=1.3, recovery=1.0, cooldown=6.0, damage=44, reach=2.6, hit_angle_deg=70, move_speed=13,
                knockback=10, wall_stun=2.6),
            atk("trunk_slam", "코 내려치기", STRIKE, parryable=False, max_range=4.5, windup=0.95, active_time=0.2,
                recovery=0.9, cooldown=3.2, damage=38, reach=4.4, hit_angle_deg=80, knockback=7),
            atk("tusk_sweep", "상아 휘두르기", STRIKE, max_range=3.6, windup=0.6, active_time=0.2, recovery=0.7,
                cooldown=2.2, damage=30, reach=3.5, hit_angle_deg=120, knockback=5),
        ],
        **FUR, xp_reward=48000, resonance_on_kill=18, ammo_drop_chance=0.8, heal_drop_chance=0.3,
        model_id="woolly_mammoth",
    ),
    dict(
        id="giant_elk", display_name="큰뿔사슴", family="옛날 짐승", threat_tier=RARE, combat_role="돌진·내리찍기",
        description="양쪽으로 3m 넘게 펼친 손바닥 모양 큰 뿔을 인 옛날 사슴. 밤에만 고인돌 들판에 나타난다. 큰 뿔을 낮추고 돌진하고"
        "(막을 수 없다 — 바위에 부딪히면 뿔이 걸려 어지러워한다), 앞발로 일어서 내리찍고(막을 수 없다), 뿔로 걷어올린다(막을 수 있다). "
        "두 뿔 사이의 하얀 이마가 약점이다. 처음 쓰러뜨리면 「큰뿔 손도끼」를 반드시 떨어뜨린다.",
        level=136, max_hp=7600, defense=0.15, walk_speed=2.4, run_speed=7.0, turn_speed_deg=200, poise=220,
        stagger_duration=1.1, mass_kg=700, sight_range=40, sight_fov_deg=200, proximity_sense=6.0, hearing_mult=1.2,
        leash_radius=60,
        attacks=[
            atk("antler_charge", "큰뿔 돌진", CHARGE, parryable=False, min_range=5.0, max_range=16.0, windup=1.1,
                active_time=1.1, recovery=0.9, cooldown=5.0, damage=40, reach=2.8, hit_angle_deg=70, move_speed=13,
                knockback=9, wall_stun=2.4),
            atk("hoof_stamp", "앞발 내려찍기", STRIKE, parryable=False, max_range=3.0, windup=0.9, active_time=0.2,
                recovery=0.8, cooldown=3.0, damage=34, reach=3.0, hit_angle_deg=90, knockback=6),
            atk("antler_toss", "뿔 걷어올리기", STRIKE, max_range=3.4, windup=0.6, active_time=0.2, recovery=0.7,
                cooldown=2.0, damage=28, reach=3.3, hit_angle_deg=100, knockback=7),
        ],
        **FUR, xp_reward=72000, resonance_on_kill=28, ammo_drop_chance=1.0, heal_drop_chance=0.5,
        model_id="giant_elk", appears="night",
    ),
    # --- 공룡(식#@싯2347..?티, SikDeepWorld) ---
    dict(
        id="tri_horn", display_name="세뿔 방패룡", family="공룡", threat_tier=NORMAL, combat_role="돌진·방패",
        description="머리 뒤로 커다란 뼈 프릴을 방패처럼 펼친 네발 공룡(등높이 2.4m). 이마의 긴 뿔 둘과 콧등의 짧은 뿔 하나를 "
        "낮추고 곧게 돌진한다(막을 수 없다 — 벼랑에 부딪히면 한참 어지러워한다). 가까우면 프릴로 후려친다(막을 수 있다). "
        "앞에서 쏘면 두꺼운 프릴이 피해를 크게 줄인다. 꼬리 뿌리가 약점이다 — 돌진을 비킨 뒤 뒤로 돌아가라. 둘이 함께 다닌다.",
        level=131, max_hp=2900, defense=0.18, walk_speed=1.9, run_speed=5.6, turn_speed_deg=170, poise=200,
        stagger_duration=1.0, mass_kg=6000, sight_range=30, sight_fov_deg=140, proximity_sense=5.0, hearing_mult=1.0,
        leash_radius=45, pack_alert_radius=16,
        attacks=[
            atk("horn_charge", "세뿔 돌진", CHARGE, parryable=False, min_range=4.0, max_range=16.0, windup=1.0,
                active_time=1.0, recovery=0.8, cooldown=5.5, damage=40, reach=2.4, hit_angle_deg=60, move_speed=15,
                knockback=10, wall_stun=2.6),
            atk("frill_bash", "프릴 후려치기", STRIKE, max_range=3.2, windup=0.6, active_time=0.2, recovery=0.7,
                cooldown=2.0, damage=32, reach=3.2, hit_angle_deg=90, knockback=7),
        ],
        xp_reward=31000, resonance_on_kill=11, ammo_drop_chance=0.45, heal_drop_chance=0.15,
        model_id="tri_horn",
    ),
    dict(
        id="club_tail", display_name="곤봉꼬리 갑옷룡", family="공룡", threat_tier=NORMAL, combat_role="꼬리 돌려 치기",
        description="등이 뼈 골판과 가시로 덮인 낮고 넓적한 공룡. 꼬리 끝의 무거운 뼈 곤봉을 몸째 한 바퀴 돌려 둘레를 다 친다"
        "(막을 수 없다 — 몸을 낮추고 꼬리를 드는 것이 보이면 멀리 물러나라, 뒤에 있어도 맞는다). 앞에서는 부리로 문다(막을 수 있다). "
        "등 골판은 단단해 피해가 크게 준다. 목 밑의 부드러운 살이 약점이다(앞에서 낮게 노려라). 느리다.",
        level=133, max_hp=3300, defense=0.26, walk_speed=1.5, run_speed=3.9, turn_speed_deg=150, poise=260,
        stagger_duration=1.0, mass_kg=5000, sight_range=24, sight_fov_deg=150, proximity_sense=6.0, hearing_mult=1.0,
        leash_radius=40, pack_alert_radius=12,
        attacks=[
            atk("club_spin", "꼬리 곤봉 돌려 치기", STRIKE, parryable=False, max_range=5.2, windup=0.95, active_time=0.3,
                recovery=0.9, cooldown=3.6, damage=46, reach=5.4, hit_angle_deg=360, knockback=11),
            atk("beak_bite", "부리 물기", STRIKE, max_range=2.6, windup=0.5, active_time=0.15, recovery=0.6,
                cooldown=1.6, damage=30, reach=2.6, hit_angle_deg=70, knockback=4, bleed_buildup=15),
        ],
        xp_reward=34000, resonance_on_kill=12, ammo_drop_chance=0.45, heal_drop_chance=0.15,
        model_id="club_tail",
    ),
    dict(
        id="long_neck", display_name="긴목 땅울림룡", family="공룡", threat_tier=ENHANCED, combat_role="땅 구르기·목 휘두르기",
        description="목과 꼬리가 아주 긴 거대한 네발 공룡(머리 높이 7m). 앞발을 높이 들었다 내리찍어 땅을 울린다(막을 수 없다 — "
        "둘레가 다 맞는다, 앞발이 들리면 멀리 달아나라). 긴 목을 옆으로 크게 휘둘러 앞쪽을 쓸어 낸다(막을 수 없다, 뛰어넘거나 "
        "물러나라). 높이 달린 작은 머리가 약점이다(총으로 노려라). 몸이 커서 좁은 골짜기를 막아선다.",
        level=135, max_hp=7400, defense=0.15, walk_speed=1.4, run_speed=3.6, turn_speed_deg=90, poise=400,
        stagger_duration=1.2, mass_kg=30000, sight_range=34, sight_fov_deg=180, proximity_sense=8.0, hearing_mult=0.9,
        leash_radius=45, pack_alert_radius=20,
        attacks=[
            atk("quake_stomp", "땅울림 구르기", STRIKE, parryable=False, max_range=6.8, windup=1.35, active_time=0.3,
                recovery=1.1, cooldown=5.0, damage=48, reach=7.0, hit_angle_deg=360, knockback=12),
            atk("neck_sweep", "긴 목 휘두르기", STRIKE, parryable=False, max_range=8.0, windup=1.0, active_time=0.3,
                recovery=0.9, cooldown=3.4, damage=40, reach=8.0, hit_angle_deg=140, knockback=9),
        ],
        xp_reward=64000, resonance_on_kill=20, ammo_drop_chance=0.8, heal_drop_chance=0.3,
        model_id="long_neck",
    ),
    # --- 보스 둘(고인돌 제단 싸움터 GochujangArena · 둥지 ChoArena) ---
    # 부하 보스: 진짜 보스가 아니라 카탈로그에서는 일반(정예처럼)으로 센다(MonsterCatalog.SUB_BOSSES). 패리는 통하지 않는다(보스 등급).
    dict(
        id="gochu_chief", display_name="추장추장 고~추장", family="원시 부족", threat_tier=BOSS, combat_role="부하 보스·박치기",
        description="고인돌 제단을 지키는 부족 추장(키 2.6m). 커다란 붉은 고추장 항아리를 끌어안고 다닌다. 항아리를 휘두르고"
        "(막을 수 있다), 고개를 숙이고 머리로 들이받는 「박치기」로 달려들고(막을 수 없다), 항아리의 고추장을 퍼서 뿌린다(화상). "
        "체력이 절반쯤 되면 필살기 — 항아리의 고추장을 퍼먹고 얼굴이 새빨개진다: 공격력 +75% · 공격속도 +25% · 이동속도와 박치기 +30% "
        "(끝까지 간다). 먹는 동안(약 2초)은 빈틈이다. 머리 위의 붉은 고추 장식이 약점이다. 진짜 보스는 아니다 — 쓰러뜨리면 "
        "항아리가 깨진 자리에 무기 하나가 떨어진다.",
        level=140, max_hp=250000, defense=0.15, walk_speed=2.0, run_speed=4.8, turn_speed_deg=150, poise=700,
        stagger_duration=1.2, mass_kg=400, sight_range=70, sight_fov_deg=360, proximity_sense=12.0, hearing_mult=1.0,
        leash_radius=80, boss_status_rules=True,
        attacks=[
            atk("jar_swing", "항아리 휘두르기", STRIKE, max_range=3.6, windup=0.75, active_time=0.2, recovery=0.8,
                cooldown=2.0, damage=200, reach=3.5, hit_angle_deg=110, knockback=6),
            atk("headbutt", "박치기", CHARGE, parryable=False, min_range=3.0, max_range=14.0, windup=1.0, active_time=0.9,
                recovery=0.9, cooldown=4.5, damage=150, reach=1.8, hit_angle_deg=60, move_speed=14, knockback=10,
                wall_stun=2.0),
            atk("paste_splash", "고추장 뿌리기", PROJECTILE, parryable=False, min_range=5.0, max_range=26.0, windup=0.95,
                active_time=0.1, recovery=0.8, cooldown=5.0, damage=170, projectile_speed=18, projectile_gravity=10,
                projectile_blast_radius=2.0, knockback=3, burn_buildup=35, token_group=TOKEN_RANGED),
            atk("feast", "고추장 먹기", SPECIAL, parryable=False, min_range=0.0, max_range=80.0, windup=1.2,
                active_time=0.4, recovery=0.4, cooldown=99.0, weight=0.0, token_group=TOKEN_NONE),
        ],
        burn_mult=0.5, chill_mult=0.8, xp_reward=90000, resonance_on_kill=40, ammo_drop_chance=1.0,
        heal_drop_chance=1.0, model_id="gochu_chief",
    ),
    dict(
        id="cho_gochujang", display_name="고추장고추장 초~고추장", family="원시 부족", threat_tier=BOSS,
        combat_role="보스·박치기",
        description="고인돌 제단 밑 더 옛날 세상의 끝, 공룡 뼈로 둘러친 둥지에 사는 큰 추장(키 3m). 새콤한 냄새가 나는 주홍빛 "
        "초고추장 병을 들고 있다. 병을 내려치고(막을 수 있다), 머리로 들이받는 「박치기」로 달려들고(막을 수 없다), 초고추장을 다섯 갈래로 "
        "뿜고(화상), 쿵 발을 굴러 둘레의 땅을 친다(뛰어오르면 피한다). 체력이 절반쯤 되면 필살기 — 초고추장을 들이켜고 얼굴이 "
        "새빨개진다: 공격력 +125% · 공격속도 +50% · 이동속도와 박치기 +50%(끝까지 간다). 먹는 동안(약 2초)은 빈틈이다. 머리 위의 "
        "붉은 고추 장식이 약점이다. 둥지에 들어서면 들어온 문이 통나무 창살로 잠기고, 둥지 밖에서 한 공격은 닿지 않는다. "
        "처음 쓰러뜨리면 고추장 무기를 훔쳐 갔던 유령이 나타나 마법으로 되살린다 — 체력 300,000으로 다시 일어나고 스포츠카 3대가 달려온다.",
        level=150, max_hp=250000, defense=0.18, walk_speed=2.1, run_speed=5.0, turn_speed_deg=140, poise=900,
        stagger_duration=1.3, mass_kg=600, sight_range=70, sight_fov_deg=360, proximity_sense=12.0, hearing_mult=1.0,
        leash_radius=80, boss_status_rules=True,
        attacks=[
            atk("bottle_smash", "초고추장 병 내려치기", STRIKE, max_range=4.0, windup=0.8, active_time=0.2, recovery=0.9,
                cooldown=2.2, damage=300, reach=3.9, hit_angle_deg=90, knockback=7),
            atk("headbutt", "박치기", CHARGE, parryable=False, min_range=3.0, max_range=16.0, windup=1.0, active_time=1.0,
                recovery=0.9, cooldown=4.0, damage=230, reach=2.0, hit_angle_deg=60, move_speed=15, knockback=11,
                wall_stun=2.0),
            atk("sour_spray", "초고추장 뿜기", PROJECTILE, parryable=False, min_range=5.0, max_range=30.0, windup=1.0,
                active_time=0.1, recovery=0.8, cooldown=5.0, damage=250, projectile_speed=20, projectile_gravity=8,
                projectile_blast_radius=2.0, knockback=3, burn_buildup=40, token_group=TOKEN_RANGED),
            atk("ground_stomp", "쿵 발 구르기", SPECIAL, parryable=False, min_range=0.0, max_range=7.0, windup=1.1,
                active_time=0.3, recovery=1.0, cooldown=7.0, damage=270, knockback=9, token_group=TOKEN_NONE),
            atk("feast", "초고추장 들이켜기", SPECIAL, parryable=False, min_range=0.0, max_range=80.0, windup=1.2,
                active_time=0.4, recovery=0.4, cooldown=99.0, weight=0.0, token_group=TOKEN_NONE),
        ],
        burn_mult=0.5, chill_mult=0.8, xp_reward=290000, resonance_on_kill=80, ammo_drop_chance=1.0,
        heal_drop_chance=1.0, model_id="cho_gochujang",
    ),
    # 초~고추장이 되살아날 때 같이 나오는 스포츠카(사장님 결정: 옛날 세상에 뜬금없이 나온다). 코드로 만든 오리지널 모양,
    # 실제 상표·차 이름은 쓰지 않는다. 체력 5,000, 들이받기 한 번에 30(사장님 결정). 레벨은 보스와 같은 150(본부장 제안).
    # 보스가 부르는 소환수라 카탈로그 종으로 세지 않는다.
    dict(
        id="sports_car", display_name="스포츠카", family="수수께끼", threat_tier=ELITE, combat_role="보스 소환·들이받기",
        in_catalog=False,
        description="초~고추장이 되살아날 때 어디선가 굉음을 내며 달려온 빨간 스포츠카. 옛날 세상에 왜 있는지 아무도 모른다. "
        "낮고 납작한 몸으로 빙 돌다 곧게 들이받는다(막을 수 없다 — 옆으로 비켜라). 가까우면 앞범퍼로 받는다. "
        "뒤의 뜨거운 배기구가 약점이다.",
        level=150, max_hp=5000, defense=0.1, walk_speed=4.0, run_speed=9.0, turn_speed_deg=220, poise=400,
        stagger_duration=0.6, mass_kg=1300, sight_range=70, sight_fov_deg=360, proximity_sense=12.0, hearing_mult=1.0,
        leash_radius=80,
        attacks=[
            atk("car_ram", "들이받기", CHARGE, parryable=False, min_range=4.0, max_range=22.0, windup=0.9, active_time=1.0,
                recovery=0.8, cooldown=3.0, damage=30, reach=2.2, hit_angle_deg=70, move_speed=20, knockback=9,
                wall_stun=1.5),
            atk("bumper_bump", "앞범퍼 받기", STRIKE, parryable=False, max_range=3.0, windup=0.5, active_time=0.15,
                recovery=0.6, cooldown=1.6, damage=30, reach=3.0, hit_angle_deg=80, knockback=6),
        ],
        burn_mult=0.6, chill_mult=0.8, shock_mult=1.3, bleed_mult=0.0, poison_mult=0.0, xp_reward=8000,
        resonance_on_kill=10, ammo_drop_chance=0.6, heal_drop_chance=0.3, model_id="sports_car",
    ),
]
