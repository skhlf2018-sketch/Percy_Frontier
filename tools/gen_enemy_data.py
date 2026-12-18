#!/usr/bin/env python3
"""몬스터 데이터 생성기.

몬스터 수가 많아지므로(목표: 일반 250 · 희귀 50 · 보스 12) 능력치와 공격 패턴을 이 표 한 곳에서 관리하고
data/enemies/<id>.tres를 만든다. 표를 고친 뒤 다시 실행한다:

    python3 tools/gen_enemy_data.py

손으로 만든 예전 데이터(살인토끼, 바위등 돌격수, 포자 사수, 훈련용 표적)는 건드리지 않는다.

레벨(사장님 결정): 1지역 퍼시 외곽권 Lv 1~14·보스 Lv 20, 2지역 세디아(대피라미드 포함) Lv 18~32·보스 Lv 40.
경험치는 예전(레벨이 약 1/3이던 때) 값에 1지역 5.4배, 2지역 16배를 곱해 레벨 곡선에 맞췄다(몬스터_카탈로그.md 「레벨과 경험치」).
"""
from __future__ import annotations

import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "data", "enemies")

# 위협 등급(EnemyData.ThreatTier)
NORMAL, ENHANCED, RARE, ELITE, BOSS = range(5)
# 공격 종류(EnemyAttackData.Kind)
STRIKE, LUNGE, CHARGE, PROJECTILE, SHOT, SPECIAL = range(6)
# 공격권 그룹(EnemyAttackData.TokenGroup)
TOKEN_NONE, TOKEN_MELEE, TOKEN_RANGED = range(3)
# 보스 체력 배수(사장님 결정 2026-12: 「늪턱 구렁」·「스핑크스」·「동물의 왕-국」·「파멸된 로봇」의 최대 체력 3배.
# 「거대 렉오」는 그대로 — "렉오는 냅두고"). 단계 문턱(%)과 보스가 부르는 소환수의 체력은 바꾸지 않는다.
# 정글·시티 표(gen_enemy_data_jungle.py·gen_enemy_data_city.py)도 같은 값을 쓴다.
BOSS_HP_MULT = 3


def atk(aid: str, name: str, kind: int, **kw) -> dict:
    d = {"id": aid, "display_name": name, "kind": kind}
    d.update(kw)
    return d


SPECIES: list[dict] = [
    # --- 토끼류 ---
    dict(
        id="horn_rabbit", display_name="뿔토끼", family="토끼 계열", threat_tier=ENHANCED, combat_role="돌격",
        description="이마에 짧은 뿔이 난 토끼. 숨지 않고 둘씩 다니며, 뒷발을 구르다 곧게 들이받는다. "
        "들이받기는 막을 수 없지만 옆으로 비키면 나무나 바위에 부딪혀 잠시 정신을 잃는다.",
        level=4, max_hp=65, walk_speed=2.5, run_speed=7.2, turn_speed_deg=480, poise=24, stagger_duration=0.8, mass_kg=8,
        sight_range=24, sight_fov_deg=130, proximity_sense=3.0, hearing_mult=1.1, leash_radius=32, pack_alert_radius=14,
        attacks=[
            atk("horn_charge", "뿔 들이받기", CHARGE, parryable=False, min_range=3.5, max_range=11.0, windup=0.85,
                active_time=0.8, recovery=0.9, cooldown=3.2, damage=15, reach=1.1, hit_angle_deg=60, move_speed=12,
                knockback=6, wall_stun=1.4),
            atk("horn_jab", "뿔 찌르기", STRIKE, max_range=1.9, windup=0.45, active_time=0.15, recovery=0.6, cooldown=1.6,
                damage=10, reach=1.5, hit_angle_deg=80, knockback=3, weight=1.2, bleed_buildup=20),
        ],
        burn_mult=1.2, xp_reward=130, resonance_on_kill=5, ammo_drop_chance=0.35, heal_drop_chance=0.05,
        model_id="horn_rabbit",
    ),
    dict(
        id="serial_rabbit", display_name="연쇄살인범토끼", family="토끼 계열", threat_tier=RARE, combat_role="매복·돌격",
        description="밤이면 토끼 무리에 섞여 다니는 검은 토끼. 한 번 뛰어들면 숨 돌릴 틈 없이 세 번까지 이어 덮친다. "
        "이어 뛰기 사이의 짧은 착지가 반격할 틈이다.",
        level=9, max_hp=150, defense=0.05, walk_speed=3.0, run_speed=8.5, turn_speed_deg=600, poise=40,
        stagger_duration=0.7, mass_kg=12, sight_range=26, sight_fov_deg=150, proximity_sense=3.5, hearing_mult=1.3,
        leash_radius=40, pack_alert_radius=20,
        attacks=[
            atk("chain_leap", "이어 덮치기", LUNGE, min_range=2.2, max_range=7.0, windup=0.55, active_time=0.42,
                recovery=0.35, cooldown=2.2, damage=12, reach=1.3, hit_angle_deg=70, move_speed=13, knockback=3,
                bleed_buildup=28),
            atk("rend", "할퀴기", STRIKE, max_range=1.7, windup=0.4, active_time=0.12, recovery=0.5, cooldown=1.4,
                damage=9, reach=1.5, hit_angle_deg=80, knockback=2, bleed_buildup=18),
        ],
        bleed_mult=0.8, xp_reward=595, resonance_on_kill=14, ammo_drop_chance=0.6, heal_drop_chance=0.2,
        model_id="serial_rabbit", appears="night",
    ),
    # --- 늑대류 ---
    dict(
        id="ash_wolf", display_name="잿빛 늑대", family="늑대 계열", threat_tier=NORMAL, combat_role="포위",
        description="잿빛 털의 늑대. 서너 마리가 함께 사냥하며, 한 마리가 앞에서 시선을 끄는 동안 나머지가 옆과 뒤로 돌아 문다. "
        "무리 한가운데로 뛰어들기보다 벽을 등지면 한쪽으로만 싸울 수 있다.",
        level=6, max_hp=95, walk_speed=2.6, run_speed=8.2, turn_speed_deg=420, poise=30, stagger_duration=0.9, mass_kg=45,
        sight_range=30, sight_fov_deg=150, proximity_sense=3.5, hearing_mult=1.2, leash_radius=45, pack_alert_radius=25,
        attacks=[
            atk("lunge_bite", "뛰어들어 물기", LUNGE, min_range=2.5, max_range=6.5, windup=0.55, active_time=0.44,
                recovery=0.7, cooldown=2.2, damage=13, reach=1.4, hit_angle_deg=70, move_speed=11, knockback=3.5,
                bleed_buildup=22),
            atk("snap", "물어뜯기", STRIKE, max_range=2.0, windup=0.4, active_time=0.15, recovery=0.55, cooldown=1.5,
                damage=9, reach=1.6, hit_angle_deg=80, knockback=2),
        ],
        burn_mult=1.1, chill_mult=0.9, xp_reward=185, resonance_on_kill=6, ammo_drop_chance=0.35, heal_drop_chance=0.06,
        model_id="ash_wolf",
    ),
    dict(
        id="wolf_alpha", display_name="늑대 우두머리", family="늑대 계열", threat_tier=ELITE, combat_role="지휘·돌격",
        description="무리를 이끄는 검은 늑대. 긴 울음으로 무리를 몰아세우면 늑대들이 더 빠르고 사나워진다. "
        "크게 몸을 낮춘 뒤의 덮치기는 막을 수 없다. 울기 시작할 때 경직시키면 울음이 끊긴다.",
        level=10, max_hp=360, defense=0.08, walk_speed=2.8, run_speed=8.6, turn_speed_deg=380, poise=80,
        stagger_duration=1.2, mass_kg=70, sight_range=34, sight_fov_deg=150, proximity_sense=4.0, hearing_mult=1.2,
        leash_radius=50, pack_alert_radius=30,
        attacks=[
            atk("howl", "울부짖기", SPECIAL, min_range=0.0, max_range=30.0, windup=0.9, active_time=0.8, recovery=0.4,
                cooldown=16.0, weight=0.6, token_group=TOKEN_NONE),
            atk("crushing_pounce", "짓누르는 덮치기", LUNGE, parryable=False, min_range=3.0, max_range=9.0, windup=0.95,
                active_time=0.54, recovery=1.0, cooldown=4.5, damage=24, reach=1.7, hit_angle_deg=70, move_speed=13,
                knockback=7),
            atk("savage_bite", "사나운 물기", STRIKE, max_range=2.3, windup=0.5, active_time=0.18, recovery=0.7,
                cooldown=1.8, damage=16, reach=1.9, hit_angle_deg=90, knockback=3, bleed_buildup=25),
        ],
        xp_reward=755, resonance_on_kill=12, ammo_drop_chance=0.8, heal_drop_chance=0.25,
        model_id="wolf_alpha", analysis_skill="wolf_howl",
    ),
    dict(
        id="silvermane", display_name="은갈기 늑대", family="늑대 계열", threat_tier=RARE, combat_role="기습",
        description="안개 낀 밤에만 모습을 드러내는 은빛 갈기의 늑대. 물린 자리가 얼어붙는다. "
        "안개 속으로 몸을 감췄다가 전혀 다른 쪽에서 덮친다. 발밑의 서리 자국이 다음 자리를 알려 준다.",
        level=11, max_hp=420, defense=0.1, walk_speed=3.0, run_speed=9.0, turn_speed_deg=420, poise=70,
        stagger_duration=1.0, mass_kg=60, sight_range=36, sight_fov_deg=160, proximity_sense=4.0, hearing_mult=1.3,
        leash_radius=55,
        attacks=[
            atk("frost_bite", "서리 물기", LUNGE, min_range=2.5, max_range=7.0, windup=0.6, active_time=0.43,
                recovery=0.6, cooldown=2.4, damage=16, reach=1.5, hit_angle_deg=70, move_speed=12, knockback=3,
                chill_buildup=45),
            atk("mist_step", "안개 걸음", SPECIAL, min_range=4.0, max_range=20.0, windup=0.4, active_time=0.6,
                recovery=0.2, cooldown=9.0, weight=0.5, token_group=TOKEN_NONE),
        ],
        chill_mult=0.3, burn_mult=1.3, xp_reward=970, resonance_on_kill=16, ammo_drop_chance=0.8, heal_drop_chance=0.3,
        model_id="silvermane", appears="night",
    ),
    # --- 고블린 ---
    dict(
        id="goblin_scout", display_name="고블린 척후병", family="고블린", threat_tier=NORMAL, combat_role="정찰",
        description="무리 앞에서 길을 살피는 작은 고블린. 사람을 보면 먼저 덤비지 않고 날카로운 휘파람을 불며 동료에게 달려간다. "
        "달아나는 척후병을 놓치면 곧 무리가 몰려온다. 들고 있던 식칼을 떨어뜨리기도 한다.",
        level=2, max_hp=55, walk_speed=2.4, run_speed=5.4, turn_speed_deg=480, poise=22, stagger_duration=0.9,
        mass_kg=30, sight_range=30, sight_fov_deg=140, proximity_sense=3.0, hearing_mult=1.3, leash_radius=50,
        pack_alert_radius=30,
        attacks=[
            atk("knife_slash", "식칼 베기", STRIKE, max_range=1.8, windup=0.45, active_time=0.15, recovery=0.55,
                cooldown=1.3, damage=9, reach=1.6, hit_angle_deg=90, knockback=2, bleed_buildup=15),
            atk("knife_lunge", "뛰어들어 찌르기", LUNGE, min_range=2.0, max_range=4.5, windup=0.5, active_time=0.33,
                recovery=0.7, cooldown=3.0, damage=11, reach=1.3, hit_angle_deg=70, move_speed=9, knockback=2),
        ],
        xp_reward=97, resonance_on_kill=4, ammo_drop_chance=0.4, heal_drop_chance=0.08,
        model_id="goblin_scout",
    ),
    dict(
        id="goblin_brute", display_name="고블린 도끼잡이", family="고블린", threat_tier=NORMAL, combat_role="방어·근접",
        description="나무 방패를 앞세우고 다가오는 고블린. 정면에서 쏜 탄은 방패에 박힌다. 방패는 부술 수 있고, "
        "도끼를 크게 치켜드는 순간 다리와 옆구리가 빈다. 쓰던 손도끼를 떨어뜨리기도 한다.",
        level=4, max_hp=120, defense=0.05, walk_speed=2.2, run_speed=4.6, turn_speed_deg=300, poise=45,
        stagger_duration=1.0, mass_kg=45, sight_range=26, sight_fov_deg=120, proximity_sense=3.0, leash_radius=45,
        pack_alert_radius=25,
        attacks=[
            atk("axe_chop", "도끼 내려찍기", STRIKE, max_range=2.2, windup=0.65, active_time=0.18, recovery=0.8,
                cooldown=1.8, damage=15, reach=2.0, hit_angle_deg=90, knockback=3),
            atk("shield_bash", "방패 밀치기", STRIKE, parryable=False, max_range=1.8, windup=0.8, active_time=0.15,
                recovery=0.7, cooldown=3.5, damage=8, reach=1.6, hit_angle_deg=70, knockback=7),
        ],
        xp_reward=150, resonance_on_kill=5, ammo_drop_chance=0.45, heal_drop_chance=0.1,
        model_id="goblin_brute",
    ),
    dict(
        id="goblin_gunner", display_name="고블린 사수", family="고블린", threat_tier=NORMAL, combat_role="사격",
        description="조잡한 총을 든 고블린. 조준하는 동안 총구에서 붉은 빛줄기가 뻗어 나온다. 빛줄기가 멈추는 순간 "
        "방아쇠를 당기니, 그때 옆으로 비켜라. 쓰던 총을 떨어뜨리기도 한다.",
        level=5, max_hp=65, walk_speed=2.3, run_speed=4.8, turn_speed_deg=360, poise=25, stagger_duration=1.0,
        mass_kg=32, sight_range=40, sight_fov_deg=130, proximity_sense=3.0, leash_radius=50, pack_alert_radius=25,
        attacks=[
            atk("crude_shot", "조잡한 사격", SHOT, parryable=False, min_range=3.5, max_range=32.0, windup=1.0,
                active_time=0.1, recovery=0.8, cooldown=2.8, damage=14, knockback=2, token_group=TOKEN_RANGED),
            atk("butt_strike", "개머리 치기", STRIKE, max_range=1.8, windup=0.45, active_time=0.15, recovery=0.6,
                cooldown=1.6, damage=8, reach=1.6, hit_angle_deg=80, knockback=4),
        ],
        xp_reward=140, resonance_on_kill=5, ammo_drop_chance=0.7, heal_drop_chance=0.08,
        model_id="goblin_gunner",
    ),
    dict(
        id="goblin_thrower", display_name="고블린 투척병", family="고블린", threat_tier=NORMAL, combat_role="사격",
        description="등에 뼈창 묶음을 멘 고블린. 멀리서 창을 던지고, 가까이 오면 연기 폭탄으로 시야를 가린 채 물러난다. "
        "뼈창을 떨어뜨리기도 한다.",
        level=5, max_hp=60, walk_speed=2.3, run_speed=5.0, turn_speed_deg=380, poise=22, stagger_duration=1.0,
        mass_kg=30, sight_range=34, sight_fov_deg=140, proximity_sense=3.0, leash_radius=50, pack_alert_radius=25,
        attacks=[
            atk("spear_throw", "뼈창 던지기", PROJECTILE, parryable=False, min_range=5.0, max_range=26.0, windup=0.8,
                active_time=0.1, recovery=0.8, cooldown=2.6, damage=13, projectile_speed=22, projectile_gravity=9,
                projectile_blast_radius=1.2, bleed_buildup=20, token_group=TOKEN_RANGED),
            atk("smoke_bomb", "연기 폭탄", PROJECTILE, parryable=False, min_range=3.0, max_range=16.0, windup=0.8,
                active_time=0.1, recovery=0.6, cooldown=12.0, damage=2, projectile_speed=14, projectile_gravity=9,
                projectile_blast_radius=4.0, weight=0.5, token_group=TOKEN_RANGED),
        ],
        xp_reward=130, resonance_on_kill=5, ammo_drop_chance=0.45, heal_drop_chance=0.08,
        model_id="goblin_thrower",
    ),
    dict(
        id="goblin_shaman", display_name="고블린 주술사", family="고블린", threat_tier=ENHANCED, combat_role="지원",
        description="짐승 두개골 가면을 쓴 고블린. 동료가 다치면 주문을 외워 상처를 아물게 한다. "
        "주문을 외는 동안 경직시키면 끊긴다. 가장 먼저 쓰러뜨려야 할 상대.",
        level=7, max_hp=90, walk_speed=2.1, run_speed=4.4, turn_speed_deg=360, poise=30, stagger_duration=1.1,
        mass_kg=30, sight_range=34, sight_fov_deg=150, proximity_sense=3.0, leash_radius=45, pack_alert_radius=25,
        attacks=[
            atk("heal_chant", "치유 주문", SPECIAL, min_range=0.0, max_range=30.0, windup=1.6, active_time=0.5,
                recovery=0.6, cooldown=7.0, weight=2.0, token_group=TOKEN_NONE),
            atk("hex_bolt", "저주 구슬", PROJECTILE, parryable=False, min_range=4.0, max_range=28.0, windup=0.9,
                active_time=0.1, recovery=0.7, cooldown=3.0, damage=12, projectile_speed=14, projectile_gravity=2,
                projectile_blast_radius=1.6, shock_buildup=30, token_group=TOKEN_RANGED),
        ],
        xp_reward=245, resonance_on_kill=9, ammo_drop_chance=0.5, heal_drop_chance=0.25,
        model_id="goblin_shaman",
    ),
    dict(
        id="goblin_chief", display_name="고블린 두목", family="고블린", threat_tier=ELITE, combat_role="근접·지휘",
        description="고블린 무리를 거느리는 덩치 큰 고블린. 양손 대도를 머리 위로 치켜드는 내려찍기는 막을 수 없지만, "
        "옆으로 휘두르는 베기는 흘려 낼 수 있다. 크게 다치면 함성을 질러 무리를 몰아세운다. 쓰러뜨리면 쓰던 대도를 반드시 떨어뜨린다.",
        level=12, max_hp=520, defense=0.12, walk_speed=2.4, run_speed=5.0, turn_speed_deg=260, poise=110,
        stagger_duration=1.4, mass_kg=110, sight_range=30, sight_fov_deg=130, proximity_sense=4.0, leash_radius=45,
        pack_alert_radius=35,
        attacks=[
            atk("overhead_cleave", "대도 내려찍기", STRIKE, parryable=False, max_range=3.2, windup=1.1, active_time=0.22,
                recovery=1.1, cooldown=3.2, damage=30, reach=3.0, hit_angle_deg=60, knockback=8),
            atk("sweep", "휩쓸기", STRIKE, max_range=3.0, windup=0.7, active_time=0.2, recovery=0.9, cooldown=2.2,
                damage=20, reach=2.9, hit_angle_deg=150, knockback=5),
            atk("war_cry", "함성", SPECIAL, min_range=0.0, max_range=30.0, windup=1.0, active_time=0.6, recovery=0.4,
                cooldown=20.0, weight=0.5, token_group=TOKEN_NONE),
        ],
        xp_reward=970, resonance_on_kill=16, ammo_drop_chance=0.9, heal_drop_chance=0.4,
        model_id="goblin_chief",
    ),
    dict(
        id="oneeye_sniper", display_name="외눈 고블린 저격수", family="고블린", threat_tier=RARE, combat_role="저격",
        description="한쪽 눈을 가린 고블린 저격수. 먼 곳에서 조준경을 번뜩이며 노리고, 한 발 쏠 때마다 자리를 옮긴다. "
        "번뜩임이 멎는 순간 방아쇠를 당긴다. 쓰러뜨리면 희귀 이상의 저격 무기를 반드시 떨어뜨린다.",
        level=13, max_hp=200, defense=0.05, walk_speed=2.6, run_speed=5.6, turn_speed_deg=360, poise=40,
        stagger_duration=1.1, mass_kg=35, sight_range=70, sight_fov_deg=140, proximity_sense=4.0, hearing_mult=1.4,
        leash_radius=70, pack_alert_radius=40,
        attacks=[
            atk("aimed_shot", "조준 사격", SHOT, parryable=False, min_range=6.0, max_range=65.0, windup=1.8,
                active_time=0.1, recovery=1.0, cooldown=3.5, damage=28, knockback=4, token_group=TOKEN_RANGED),
            atk("stock_bash", "개머리 치기", STRIKE, max_range=1.8, windup=0.45, active_time=0.15, recovery=0.6,
                cooldown=1.6, damage=10, reach=1.6, hit_angle_deg=80, knockback=4),
        ],
        xp_reward=1190, resonance_on_kill=18, ammo_drop_chance=1.0, heal_drop_chance=0.4,
        model_id="oneeye_sniper",
    ),
]

SPECIES += [
    # --- 갑각 짐승 ---
    dict(
        id="mossback_calf", display_name="이끼등 새끼", family="갑각 짐승", threat_tier=NORMAL, combat_role="방어",
        description="바위등 돌격수의 새끼. 돌진은 못 하고 머리로 들이받는 게 고작이지만, 크게 다치면 우는 소리로 가까운 "
        "어른을 부른다. 새끼 곁에서 싸우면 성체가 달려온다.",
        level=2, max_hp=80, defense=0.05, walk_speed=2.0, run_speed=4.0, turn_speed_deg=200, poise=40,
        stagger_duration=1.0, mass_kg=120, sight_range=20, sight_fov_deg=120, proximity_sense=3.0, leash_radius=30,
        attacks=[
            atk("calf_butt", "머리 받기", STRIKE, max_range=2.2, windup=0.6, active_time=0.18, recovery=0.8, cooldown=2.0,
                damage=9, reach=1.9, hit_angle_deg=80, knockback=4),
        ],
        burn_mult=0.9, chill_mult=0.8, bleed_mult=0.7, xp_reward=86, resonance_on_kill=4, ammo_drop_chance=0.3,
        heal_drop_chance=0.05, model_id="mossback_calf", analysis_skill="moss_regen",
    ),
    dict(
        id="goldhorn_charger", display_name="황금뿔 돌격수", family="갑각 짐승", threat_tier=RARE, combat_role="돌격",
        description="금빛 뿔이 난 드문 돌격수. 한 번 돌진하고 멈추지 않고 곧바로 한 번 더 돌진한다. 가까이 붙으면 앞발로 "
        "땅을 굴러 둘레를 모두 밀어낸다. 벽에 박히면 한참 정신을 못 차린다. 금빛 뿔은 공방에서 귀한 재료로 쓰인다.",
        level=14, max_hp=620, defense=0.18, walk_speed=3.0, run_speed=6.2, turn_speed_deg=140, poise=120,
        stagger_duration=1.5, mass_kg=520, sight_range=30, sight_fov_deg=110, proximity_sense=4.0, hearing_mult=0.9,
        leash_radius=55,
        attacks=[
            atk("gold_charge", "황금뿔 돌진", CHARGE, parryable=False, min_range=7.0, max_range=24.0, windup=1.0,
                active_time=1.6, recovery=1.0, cooldown=5.5, damage=30, reach=1.9, hit_angle_deg=60, move_speed=15,
                knockback=10, wall_stun=3.0),
            atk("stomp", "발구르기", STRIKE, parryable=False, max_range=4.5, windup=1.0, active_time=0.2, recovery=1.1,
                cooldown=6.0, damage=20, reach=4.5, hit_angle_deg=360, knockback=9),
            atk("gold_headbutt", "머리 받기", STRIKE, max_range=3.2, windup=0.7, active_time=0.2, recovery=0.9,
                cooldown=2.2, damage=18, reach=2.9, hit_angle_deg=80, knockback=6),
        ],
        burn_mult=0.8, chill_mult=0.7, shock_mult=1.2, bleed_mult=0.6, xp_reward=1400, resonance_on_kill=20,
        ammo_drop_chance=1.0, heal_drop_chance=0.5, model_id="goldhorn_charger",
    ),
    # --- 멧돼지 ---
    dict(
        id="thorn_boar", display_name="가시등 멧돼지", family="멧돼지", threat_tier=NORMAL, combat_role="돌격",
        description="등에 가시가 돋은 멧돼지. 들이받고 지나쳐 멀리 돌아선 뒤 다시 들이받는다. 등은 가시로 덮였지만 배는 "
        "무르다. 들이받기를 옆으로 흘리면 나무에 박혀 잠시 정신을 잃는다.",
        level=4, max_hp=90, defense=0.05, walk_speed=2.5, run_speed=6.5, turn_speed_deg=260, poise=35,
        stagger_duration=0.9, mass_kg=90, sight_range=24, sight_fov_deg=120, proximity_sense=3.0, hearing_mult=1.2,
        leash_radius=40, pack_alert_radius=12,
        attacks=[
            atk("tusk_charge", "엄니 돌진", CHARGE, parryable=False, min_range=5.0, max_range=16.0, windup=0.85,
                active_time=1.15, recovery=0.8, cooldown=3.5, damage=16, reach=1.3, hit_angle_deg=60, move_speed=13,
                knockback=7, wall_stun=1.8),
            atk("gore", "엄니 치받기", STRIKE, max_range=2.0, windup=0.5, active_time=0.15, recovery=0.6, cooldown=1.6,
                damage=11, reach=1.7, hit_angle_deg=90, knockback=4, bleed_buildup=18),
        ],
        burn_mult=1.1, xp_reward=160, resonance_on_kill=6, ammo_drop_chance=0.35, heal_drop_chance=0.08,
        model_id="thorn_boar", analysis_skill="boar_rush",
    ),
    # --- 늪 ---
    dict(
        id="bog_toad", display_name="늪 두꺼비", family="양서류", threat_tier=NORMAL, combat_role="견제",
        description="늪가에 웅크린 커다란 두꺼비. 길게 뻗는 혀로 사람을 끌어당긴 뒤 몸으로 덮친다. 혀가 뻗는 순간을 흘리거나 "
        "옆으로 비켜라. 젖은 피부라 불에는 강하지만 감전에 약하다.",
        level=3, max_hp=85, walk_speed=1.8, run_speed=4.0, turn_speed_deg=220, poise=30, stagger_duration=1.0,
        mass_kg=60, sight_range=22, sight_fov_deg=150, proximity_sense=3.0, leash_radius=30,
        attacks=[
            atk("tongue_lash", "혀 휘감기", STRIKE, min_range=2.5, max_range=7.0, windup=0.6, active_time=0.25,
                recovery=0.8, cooldown=3.0, damage=10, reach=7.0, hit_angle_deg=20, knockback=-6, weight=1.2),
            atk("belly_flop", "몸 덮치기", LUNGE, parryable=False, min_range=2.0, max_range=6.0, windup=0.9,
                active_time=0.5, recovery=1.0, cooldown=5.0, damage=16, reach=1.6, hit_angle_deg=90, move_speed=9,
                knockback=8),
            atk("bile_spit", "쓸개즙 뱉기", PROJECTILE, parryable=False, min_range=4.0, max_range=20.0, windup=0.8,
                active_time=0.1, recovery=0.7, cooldown=4.0, damage=8, projectile_speed=14, projectile_gravity=9,
                projectile_blast_radius=2.0, burn_buildup=30, token_group=TOKEN_RANGED),
        ],
        burn_mult=0.6, shock_mult=1.5, xp_reward=150, resonance_on_kill=5, ammo_drop_chance=0.35, heal_drop_chance=0.08,
        model_id="bog_toad", analysis_skill="tongue_pull",
    ),
    # --- 곤충·거미·박쥐 ---
    dict(
        id="bark_mantis", display_name="나무껍질 사마귀", family="곤충", threat_tier=ENHANCED, combat_role="매복",
        description="나뭇가지처럼 꼼짝 않고 서 있다가 가까이 오는 것을 낫 같은 앞다리로 벤다. 움직이지 않을 때는 나무껍질과 "
        "구별하기 어렵다. 낫질은 두 번 이어지니 첫 번째만 막고 방심하지 마라. 불에 약하다.",
        level=8, max_hp=110, defense=0.1, walk_speed=2.2, run_speed=6.0, turn_speed_deg=400, poise=35,
        stagger_duration=0.8, mass_kg=40, sight_range=20, sight_fov_deg=100, proximity_sense=4.0, hearing_mult=1.2,
        leash_radius=30,
        attacks=[
            atk("scythe_double", "두 번 베기", STRIKE, max_range=2.6, windup=0.55, active_time=0.3, recovery=0.7,
                cooldown=1.8, damage=14, reach=2.4, hit_angle_deg=70, knockback=3, bleed_buildup=25),
            atk("scythe_lunge", "뛰어들어 베기", LUNGE, min_range=2.5, max_range=7.0, windup=0.6, active_time=0.45,
                recovery=0.8, cooldown=3.2, damage=17, reach=1.8, hit_angle_deg=60, move_speed=12, knockback=4,
                bleed_buildup=20),
        ],
        burn_mult=1.4, xp_reward=245, resonance_on_kill=8, ammo_drop_chance=0.45, heal_drop_chance=0.1,
        model_id="bark_mantis", analysis_skill="mantis_scythe",
    ),
    dict(
        id="cave_spider", display_name="동굴 거미", family="거미류", threat_tier=NORMAL, combat_role="매복·견제",
        description="어두운 곳에 사는 커다란 거미. 끈적한 거미줄을 쏘아 발을 묶은 뒤 뛰어올라 문다. 거미줄에 맞으면 몸이 "
        "무거워진다. 불에 약하다.",
        level=6, max_hp=90, defense=0.08, walk_speed=2.5, run_speed=6.5, turn_speed_deg=480, poise=28,
        stagger_duration=0.8, mass_kg=30, sight_range=18, sight_fov_deg=180, proximity_sense=4.0, hearing_mult=1.4,
        leash_radius=30, pack_alert_radius=15,
        attacks=[
            atk("web_shot", "거미줄 쏘기", PROJECTILE, parryable=False, min_range=4.0, max_range=18.0, windup=0.8,
                active_time=0.1, recovery=0.6, cooldown=5.0, damage=3, projectile_speed=18, projectile_gravity=4,
                projectile_blast_radius=1.5, chill_buildup=55, token_group=TOKEN_RANGED),
            atk("venom_bite", "뛰어올라 물기", LUNGE, min_range=1.8, max_range=5.0, windup=0.5, active_time=0.35,
                recovery=0.7, cooldown=2.2, damage=12, reach=1.4, hit_angle_deg=70, move_speed=11, knockback=3,
                bleed_buildup=20),
        ],
        burn_mult=1.5, xp_reward=175, resonance_on_kill=6, ammo_drop_chance=0.4, heal_drop_chance=0.08,
        model_id="cave_spider", analysis_skill="web_snare",
    ),
    dict(
        id="cave_bat", display_name="동굴 박쥐", family="박쥐류", threat_tier=NORMAL, combat_role="교란",
        description="동굴 천장에 매달려 있다가 떼로 날아와 할퀴고 문다. 날 때는 맞히기 어렵지만 덮치려고 내려오는 순간 "
        "낮게 난다. 총소리를 들으면 한꺼번에 깨어난다.",
        level=3, max_hp=35, walk_speed=4.0, run_speed=8.0, turn_speed_deg=720, poise=12, stagger_duration=0.8,
        mass_kg=3, sight_range=25, sight_fov_deg=360, proximity_sense=6.0, hearing_mult=1.8, leash_radius=40,
        pack_alert_radius=20,
        attacks=[
            atk("dive_bite", "내리꽂혀 물기", LUNGE, min_range=2.0, max_range=7.0, windup=0.5, active_time=0.5,
                recovery=0.8, cooldown=2.5, damage=7, reach=1.2, hit_angle_deg=80, move_speed=12, knockback=2,
                bleed_buildup=15),
        ],
        xp_reward=76, resonance_on_kill=3, ammo_drop_chance=0.25, heal_drop_chance=0.04,
        model_id="cave_bat", analysis_skill="echo_sonar",
    ),
    # --- 포자 식생체 ---
    dict(
        id="bloat_pod", display_name="부푼 포자낭", family="포자 식생체", threat_tier=NORMAL, combat_role="함정",
        description="땅에 박힌 부푼 포자 주머니. 가까이 가면 부풀어 오르다 터져 불붙는 포자를 뿌린다. 멀리서 쏘면 안전하게 "
        "터뜨릴 수 있고, 터질 때 곁의 적과 다른 포자낭도 함께 휘말린다.",
        level=1, max_hp=30, walk_speed=0.0, run_speed=0.0, turn_speed_deg=0.0, poise=999, stagger_duration=0.1,
        mass_kg=50, sight_range=6, sight_fov_deg=360, proximity_sense=3.5, hearing_mult=0.0, leash_radius=0,
        attacks=[
            atk("swell_burst", "부풀어 터지기", SPECIAL, parryable=False, max_range=3.5, windup=1.2, active_time=0.1,
                recovery=0.1, cooldown=99.0, damage=18, projectile_blast_radius=3.5, burn_buildup=60,
                token_group=TOKEN_NONE),
        ],
        burn_mult=1.6, xp_reward=43, resonance_on_kill=2, ammo_drop_chance=0.1, heal_drop_chance=0.0,
        model_id="bloat_pod", analysis_skill="spore_mine",
    ),
    dict(
        id="spore_mother", display_name="포자 모체", family="포자 식생체", threat_tier=ELITE, combat_role="소환",
        description="숲 그늘에 뿌리내린 커다란 균체. 둘레에 포자낭을 낳고 불붙는 포자 구름을 뱉는다. 겉껍질은 질기지만, "
        "숨을 들이쉴 때 갓이 벌어지며 붉은 핵이 드러난다. 그때가 기회다.",
        level=10, max_hp=640, defense=0.1, walk_speed=0.0, run_speed=0.0, turn_speed_deg=60, poise=200,
        stagger_duration=1.2, mass_kg=800, sight_range=30, sight_fov_deg=360, proximity_sense=5.0, hearing_mult=0.8,
        leash_radius=0,
        attacks=[
            atk("spore_cloud", "포자 구름", PROJECTILE, parryable=False, min_range=3.0, max_range=26.0, windup=1.1,
                active_time=0.1, recovery=0.8, cooldown=3.4, damage=14, projectile_speed=13, projectile_gravity=6,
                projectile_blast_radius=3.0, burn_buildup=40, token_group=TOKEN_RANGED),
            atk("birth_pod", "포자낭 낳기", SPECIAL, max_range=30.0, windup=1.4, active_time=0.3, recovery=0.6,
                cooldown=9.0, token_group=TOKEN_NONE),
            atk("bloom", "숨 들이쉬기", SPECIAL, max_range=30.0, windup=0.6, active_time=3.0, recovery=0.6,
                cooldown=7.0, weight=0.8, token_group=TOKEN_NONE),
        ],
        burn_mult=1.4, chill_mult=1.2, xp_reward=1080, resonance_on_kill=16, ammo_drop_chance=0.9, heal_drop_chance=0.4,
        model_id="spore_mother",
    ),
]

SPECIES += [
    # --- 1지역 보스 ---
    dict(
        id="mire_maw", display_name="늪턱 구렁", family="파충류", threat_tier=BOSS, combat_role="보스",
        description="남서쪽 늪 깊은 구렁에 사는 포식자. 악어의 머리와 뱀의 긴 몸을 가졌다. 정해진 순서 없이 무엇을 할지 모른다: "
        "턱을 내리꽂고, 옆이나 뒤로 돌면 꼬리로 휩쓸고, 크게 뛰어들어 물고, 진흙을 뱉고, 진흙 속으로 숨어 발밑에서 솟구치고, "
        "몸을 굴리며 돌진한다. 전조가 짧고 한 방 한 방이 아프다. 벽에 부딪혀도 정신을 잃지 않는다. "
        "목 아래의 붉은 턱살이 약점이다.",
        # 사장님 결정(2026-12): 「겁나 어렵게, 패턴 없이」. 처음부터 모든 공격을 무작위로 고르고(MireMaw._try_start_attack),
        # 전조·쉬는 틈(회복·재사용)을 줄이고 피해를 올렸다. 패링할 수 없는 공격의 전조는 0.8초까지만 줄였다
        # (기획서 §8.7 "강한 공격은 충분한 전조", tests/unit/test_game_db.gd). 단계가 오르면 실제 전조는 더 짧아진다.
        # 가장 센 공격(솟구치기 90)이 도전 레벨 Lv 18 체력 202의 약 45%. 예전 값은 몬스터_카탈로그.md 「늪턱 구렁」 절의 표. 체력 2,600 × 3(보스 체력 3배).
        level=20, max_hp=18000, defense=0.15, walk_speed=2.8, run_speed=6.5, turn_speed_deg=110, poise=320,
        stagger_duration=1.6, mass_kg=2500, sight_range=40, sight_fov_deg=200, proximity_sense=6.0, hearing_mult=1.0,
        leash_radius=34, boss_status_rules=True,
        attacks=[
            atk("jaw_snap", "턱 내리꽂기", STRIKE, max_range=4.2, windup=0.5, active_time=0.2, recovery=0.45, cooldown=1.6,
                damage=55, reach=4.4, hit_angle_deg=70, knockback=6),
            atk("lunge_bite", "뛰어들어 물기", CHARGE, parryable=False, min_range=3.5, max_range=15.0, windup=0.8,
                active_time=0.75, recovery=0.7, cooldown=3.0, damage=80, reach=4.4, hit_angle_deg=60, move_speed=19,
                knockback=10),
            atk("tail_sweep", "꼬리 휩쓸기", STRIKE, parryable=False, max_range=8.5, windup=0.8, active_time=0.3,
                recovery=0.5, cooldown=2.6, damage=50, reach=8.5, hit_angle_deg=360, knockback=9, weight=1.4),
            atk("mud_spit", "진흙 뱉기", PROJECTILE, parryable=False, min_range=4.0, max_range=28.0, windup=0.8,
                active_time=0.1, recovery=0.35, cooldown=3.0, damage=30, projectile_speed=19, projectile_gravity=9,
                projectile_blast_radius=3.5, chill_buildup=50, token_group=TOKEN_RANGED),
            atk("submerge", "진흙 속으로", SPECIAL, parryable=False, min_range=0.0, max_range=40.0, windup=0.8,
                active_time=2.4, recovery=0.1, cooldown=8.0, damage=120, knockback=10, weight=1.2,
                token_group=TOKEN_NONE),
            atk("roar", "포효", SPECIAL, parryable=False, min_range=0.0, max_range=60.0, windup=0.9, active_time=0.8,
                recovery=0.5, cooldown=99.0, weight=0.0, token_group=TOKEN_NONE),
            atk("death_roll", "몸 굴려 돌진", CHARGE, parryable=False, min_range=3.0, max_range=18.0, windup=0.8,
                active_time=1.2, recovery=0.8, cooldown=4.5, damage=85, reach=4.0, hit_angle_deg=70, move_speed=16,
                knockback=12),
        ],
        burn_mult=0.9, chill_mult=1.1, shock_mult=1.2, bleed_mult=0.8, xp_reward=4860, resonance_on_kill=40,
        ammo_drop_chance=1.0, heal_drop_chance=1.0, model_id="mire_maw",
    ),
]

SPECIES += [
    # --- 2지역 세디아: 선인장 괴물(사막의 선인장은 모두 몬스터다) ---
    dict(
        id="needle_cactus", display_name="가시 선인장", family="선인장 괴물", threat_tier=NORMAL, combat_role="매복·사격",
        description="팔을 든 키 큰 선인장. 가만히 서 있으면 여느 선인장과 똑같지만, 가까이 가면 뿌리를 뽑고 일어나 "
        "가시를 부채꼴로 쏜다. 머리 위의 꽃봉오리가 약점이다. 불에 잘 타고, 질긴 섬유라 출혈은 잘 들지 않는다.",
        level=19, max_hp=110, defense=0.05, walk_speed=1.2, run_speed=2.0, turn_speed_deg=200, poise=40,
        stagger_duration=0.9, mass_kg=80, sight_range=26, sight_fov_deg=360, proximity_sense=6.0, hearing_mult=0.6,
        leash_radius=25,
        attacks=[
            atk("needle_volley", "가시 쏘기", PROJECTILE, parryable=False, min_range=4.0, max_range=24.0, windup=0.9,
                active_time=0.1, recovery=0.8, cooldown=3.2, damage=9, projectile_speed=26, projectile_gravity=3,
                projectile_blast_radius=1.2, bleed_buildup=22, token_group=TOKEN_RANGED),
            atk("arm_slap", "팔 후려치기", STRIKE, max_range=2.4, windup=0.6, active_time=0.15, recovery=0.7, cooldown=2.0,
                damage=13, reach=2.2, hit_angle_deg=100, knockback=4, bleed_buildup=15),
        ],
        burn_mult=1.5, bleed_mult=0.6, poison_mult=0.8, xp_reward=880, resonance_on_kill=6, ammo_drop_chance=0.4,
        heal_drop_chance=0.08, model_id="needle_cactus", analysis_skill="thorn_armor",
    ),
    dict(
        id="barrel_cactus", display_name="통선인장", family="선인장 괴물", threat_tier=NORMAL, combat_role="매복·돌격",
        description="둥글고 땅딸막한 통 모양 선인장. 가까이 가면 뿌리를 끊고 데굴데굴 굴러와 들이받는다. "
        "굴러오다 바위나 기둥에 부딪히면 뒤집혀 잠시 정신을 잃는다. 곁에 붙으면 온몸의 가시를 한꺼번에 세운다.",
        level=18, max_hp=95, defense=0.1, walk_speed=1.5, run_speed=3.0, turn_speed_deg=300, poise=30,
        stagger_duration=0.9, mass_kg=70, sight_range=22, sight_fov_deg=360, proximity_sense=5.5, hearing_mult=0.6,
        leash_radius=28,
        attacks=[
            atk("roll_charge", "굴러 들이받기", CHARGE, parryable=False, min_range=4.0, max_range=15.0, windup=0.9,
                active_time=1.3, recovery=1.0, cooldown=4.0, damage=18, reach=1.3, hit_angle_deg=60, move_speed=11,
                knockback=8, wall_stun=2.2, bleed_buildup=25),
            atk("spine_burst", "가시 세우기", STRIKE, parryable=False, max_range=3.0, windup=1.0, active_time=0.2,
                recovery=0.9, cooldown=5.0, damage=14, reach=3.2, hit_angle_deg=360, knockback=5, bleed_buildup=35),
        ],
        burn_mult=1.5, bleed_mult=0.6, poison_mult=0.8, xp_reward=800, resonance_on_kill=6, ammo_drop_chance=0.4,
        heal_drop_chance=0.08, model_id="barrel_cactus",
    ),
    dict(
        id="cactus_giant", display_name="선인장 거인", family="선인장 괴물", threat_tier=ELITE, combat_role="매복·근접",
        description="골짜기 한가운데 우뚝 선 거대한 선인장. 팔을 하늘로 쳐든 채 서 있다가 다가오면 두 다리로 걸어 나온다. "
        "두 팔을 들어 땅을 내리치면 둘레에 가시가 솟는다. 팔을 쳐드는 순간 가슴의 붉은 꽃이 드러난다. "
        "쓰러뜨리면 몸에 박혀 있던 탐사대의 손도끼를 떨어뜨리기도 한다.",
        level=28, max_hp=760, defense=0.15, walk_speed=1.8, run_speed=3.6, turn_speed_deg=140, poise=140,
        stagger_duration=1.4, mass_kg=600, sight_range=30, sight_fov_deg=360, proximity_sense=8.0, hearing_mult=0.6,
        leash_radius=40,
        attacks=[
            atk("ground_slam", "땅 내리치기", STRIKE, parryable=False, max_range=4.5, windup=1.2, active_time=0.25,
                recovery=1.2, cooldown=5.0, damage=30, reach=5.0, hit_angle_deg=360, knockback=10, bleed_buildup=30),
            atk("arm_sweep", "팔 휩쓸기", STRIKE, max_range=3.8, windup=0.75, active_time=0.2, recovery=0.9, cooldown=2.4,
                damage=22, reach=3.8, hit_angle_deg=140, knockback=6),
            atk("needle_storm", "가시 폭풍", PROJECTILE, parryable=False, min_range=6.0, max_range=28.0, windup=1.1,
                active_time=0.1, recovery=1.0, cooldown=6.0, damage=12, projectile_speed=24, projectile_gravity=4,
                projectile_blast_radius=1.6, bleed_buildup=25, weight=0.8, token_group=TOKEN_RANGED),
        ],
        burn_mult=1.4, bleed_mult=0.5, poison_mult=0.8, xp_reward=4800, resonance_on_kill=18, ammo_drop_chance=0.9,
        heal_drop_chance=0.4, model_id="cactus_giant",
    ),
    # --- 2지역 세디아: 전갈·벌레·새·미라·아기 스핑크스 ---
    dict(
        id="venom_scorpion", display_name="독전갈", family="전갈류", threat_tier=NORMAL, combat_role="견제",
        description="바위 그늘에 숨어 사는 커다란 전갈. 집게로 붙잡고 등 위로 치켜든 꼬리의 독침으로 찌른다. "
        "독침이 꽂히면 독이 오른다(걸려 있는 동안 HP가 꾸준히 준다 · 시간이 지나면 풀린다). 꼬리 끝 독주머니가 약점이고, "
        "등딱지는 단단하다. 독을 뱉어 웅덩이를 만들기도 한다.",
        level=22, max_hp=120, defense=0.12, walk_speed=2.6, run_speed=6.0, turn_speed_deg=360, poise=35,
        stagger_duration=0.8, mass_kg=50, sight_range=22, sight_fov_deg=160, proximity_sense=3.5, hearing_mult=1.2,
        leash_radius=35, pack_alert_radius=12,
        attacks=[
            atk("pincer", "집게 찝기", STRIKE, max_range=2.1, windup=0.5, active_time=0.15, recovery=0.6, cooldown=1.6,
                damage=12, reach=1.9, hit_angle_deg=80, knockback=3),
            atk("tail_sting", "독침 찌르기", STRIKE, parryable=False, max_range=2.6, windup=0.85, active_time=0.2,
                recovery=0.8, cooldown=3.0, damage=10, reach=2.6, hit_angle_deg=60, knockback=2, poison_buildup=60),
            atk("venom_spit", "독 뱉기", PROJECTILE, parryable=False, min_range=4.0, max_range=16.0, windup=0.9,
                active_time=0.1, recovery=0.7, cooldown=5.5, damage=6, projectile_speed=15, projectile_gravity=9,
                projectile_blast_radius=2.2, poison_buildup=40, weight=0.7, token_group=TOKEN_RANGED),
        ],
        chill_mult=1.3, poison_mult=0.2, xp_reward=960, resonance_on_kill=7, ammo_drop_chance=0.4, heal_drop_chance=0.1,
        model_id="venom_scorpion", analysis_skill="venom_sting",
    ),
    dict(
        id="baby_sphinx", display_name="습힝킁승", family="스핑크스", threat_tier=ENHANCED, combat_role="퀴즈",
        description="신전 둘레를 뛰어다니는 아기 스핑크스. 싸우다 말고 갑자기 아주 쉬운 덧셈·뺄셈 문제를 낸다"
        "(숫자 키 1·2·3 또는 보기를 눌러 답한다). 맞히면 어지러워 비틀거리고, 틀리면 깔깔 웃으며 모래를 끼얹는다. "
        "문제를 내는 동안에는 아무것도 맞지 않는다.",
        level=25, max_hp=160, defense=0.05, walk_speed=2.4, run_speed=6.5, turn_speed_deg=400, poise=40,
        stagger_duration=1.0, mass_kg=30, sight_range=26, sight_fov_deg=160, proximity_sense=4.0, hearing_mult=1.1,
        leash_radius=30,
        attacks=[
            atk("paw_swat", "앞발 톡톡", STRIKE, max_range=1.9, windup=0.55, active_time=0.15, recovery=0.6, cooldown=1.8,
                damage=11, reach=1.7, hit_angle_deg=90, knockback=3),
            atk("hop_pounce", "폴짝 덮치기", LUNGE, parryable=False, min_range=2.5, max_range=6.5, windup=0.85,
                active_time=0.45, recovery=0.8, cooldown=3.5, damage=14, reach=1.4, hit_angle_deg=70, move_speed=11,
                knockback=5),
            atk("riddle", "수수께끼", SPECIAL, min_range=0.0, max_range=40.0, windup=0.8, active_time=0.4, recovery=0.4,
                cooldown=99.0, weight=0.0, token_group=TOKEN_NONE),
        ],
        xp_reward=1440, resonance_on_kill=10, ammo_drop_chance=0.6, heal_drop_chance=0.2, model_id="baby_sphinx",
    ),
    dict(
        id="sand_worm", display_name="모래굴 벌레", family="모래벌레", threat_tier=NORMAL, combat_role="매복",
        description="울리는 모래밭 밑을 헤엄치는 둥근 입의 벌레. 모래 위에 물결만 보이다가 발밑에 붉은 고리가 생기면 "
        "솟구쳐 문다. 솟은 뒤에는 한동안 몸을 드러내고 모래를 뱉는다. 둥근 입 안이 약점이다. 진동을 느끼므로 "
        "앉아서 걸으면 늦게 알아챈다.",
        level=24, max_hp=140, defense=0.08, walk_speed=0.0, run_speed=0.0, turn_speed_deg=240, poise=50,
        stagger_duration=1.0, mass_kg=200, sight_range=30, sight_fov_deg=360, proximity_sense=6.0, hearing_mult=1.5,
        leash_radius=30,
        attacks=[
            atk("burrow_strike", "솟구쳐 물기", SPECIAL, parryable=False, min_range=0.0, max_range=30.0, windup=0.9,
                active_time=2.4, recovery=0.1, cooldown=7.0, damage=20, knockback=8, token_group=TOKEN_NONE),
            atk("sand_spit", "모래 뱉기", PROJECTILE, parryable=False, min_range=4.0, max_range=22.0, windup=0.8,
                active_time=0.1, recovery=0.7, cooldown=3.0, damage=10, projectile_speed=18, projectile_gravity=9,
                projectile_blast_radius=2.0, token_group=TOKEN_RANGED),
            atk("head_slam", "머리 내리치기", STRIKE, max_range=2.6, windup=0.6, active_time=0.2, recovery=0.8,
                cooldown=2.2, damage=15, reach=2.6, hit_angle_deg=70, knockback=5),
        ],
        burn_mult=1.1, chill_mult=1.2, xp_reward=1040, resonance_on_kill=7, ammo_drop_chance=0.45, heal_drop_chance=0.1,
        model_id="sand_worm", analysis_skill="sand_hide",
    ),
    dict(
        id="dune_vulture", display_name="모래 독수리", family="맹금류", threat_tier=NORMAL, combat_role="교란",
        description="모래 언덕 위를 높이 맴도는 커다란 독수리. 머리 위에서 돌을 떨어뜨리고, 틈이 보이면 내리꽂혀 "
        "발톱으로 할퀸다. 내리꽂힐 때는 가슴 높이까지 내려오니 그때 맞혀라. 둥지에 물어 간 물건을 떨어뜨리기도 한다.",
        level=21, max_hp=70, walk_speed=4.0, run_speed=8.0, turn_speed_deg=500, poise=18, stagger_duration=0.8,
        mass_kg=8, sight_range=40, sight_fov_deg=360, proximity_sense=6.0, hearing_mult=1.2, leash_radius=45,
        pack_alert_radius=20,
        attacks=[
            atk("dive_rake", "내리꽂혀 할퀴기", LUNGE, min_range=2.0, max_range=7.0, windup=0.6, active_time=0.5,
                recovery=0.9, cooldown=2.8, damage=11, reach=1.4, hit_angle_deg=80, move_speed=13, knockback=3,
                bleed_buildup=20),
            atk("stone_drop", "돌 떨어뜨리기", PROJECTILE, parryable=False, min_range=3.0, max_range=20.0, windup=0.9,
                active_time=0.1, recovery=0.6, cooldown=4.5, damage=14, projectile_speed=10, projectile_gravity=14,
                projectile_blast_radius=1.8, token_group=TOKEN_RANGED),
        ],
        xp_reward=640, resonance_on_kill=5, ammo_drop_chance=0.35, heal_drop_chance=0.06, model_id="dune_vulture",
    ),
    dict(
        id="bandage_mummy", display_name="붕대 미라", family="언데드", threat_tier=NORMAL, combat_role="근접·끌어당김",
        description="밤이 되면 무너진 신전에서 깨어나는 붕대 감은 미라. 늘 어두운 대피라미드 안에서는 밤낮없이 돌아다닌다. "
        "느리지만 붕대를 길게 뻗어 사람을 끌어당긴 뒤 두 손으로 움켜쥔다. 숨을 크게 들이쉬면 독이 섞인 저주 숨결을 내뿜는다. "
        "마른 붕대라 불에 아주 약하다.",
        level=24, max_hp=150, defense=0.1, walk_speed=1.6, run_speed=3.2, turn_speed_deg=220, poise=60,
        stagger_duration=1.1, mass_kg=70, sight_range=24, sight_fov_deg=140, proximity_sense=3.0, hearing_mult=1.0,
        leash_radius=35, pack_alert_radius=15,
        attacks=[
            atk("bandage_lash", "붕대 감아 당기기", STRIKE, min_range=2.5, max_range=8.0, windup=0.7, active_time=0.25,
                recovery=0.8, cooldown=3.5, damage=8, reach=8.0, hit_angle_deg=18, knockback=-7, weight=1.2),
            atk("crushing_grab", "움켜쥐기", STRIKE, max_range=2.1, windup=0.65, active_time=0.2, recovery=0.9,
                cooldown=2.0, damage=16, reach=2.0, hit_angle_deg=90, knockback=4),
            atk("curse_breath", "저주 숨결", PROJECTILE, parryable=False, min_range=3.0, max_range=14.0, windup=1.0,
                active_time=0.1, recovery=0.8, cooldown=7.0, damage=6, projectile_speed=9, projectile_gravity=2,
                projectile_blast_radius=3.0, poison_buildup=45, weight=0.6, token_group=TOKEN_RANGED),
        ],
        burn_mult=2.0, bleed_mult=0.3, poison_mult=0.0, xp_reward=1120, resonance_on_kill=8, ammo_drop_chance=0.45,
        heal_drop_chance=0.12, model_id="bandage_mummy", appears="night",
    ),
    # --- 2지역 보스 ---
    dict(
        id="sphinx", display_name="스핑크스", family="스핑크스", threat_tier=BOSS, combat_role="보스",
        description="세디아 북쪽 끝 대피라미드 안, 미로 끝 「스핑크스의 방」에 잠든 사자 몸의 수호자. 사람의 얼굴에 "
        "줄무늬 머릿수건을 쓰고, 등에 금빛 날개를 접고 있다. 깨어나면 미라와 사막 고블린을 불러내고 금빛 결계 안에 숨는다. "
        "소환수를 모두 쓰러뜨려야 결계가 깨져 잠깐 공격할 수 있다. 싸우는 동안 30초마다 「퀴즈타임」을 열어 수학 문제를 낸다. "
        "맞히면 크게 흔들리며 이마의 보석이 드러나고, 틀리면 모래 번개를 내린다. 덮치기는 옆으로 굴러 피한다. "
        "다치면 날갯바람과 모래 구슬을, 크게 다치면 이마의 보석에서 햇빛 광선을 쏜다.",
        # 체력 3,600 × 3(보스 체력 3배, 사장님 결정 2026-12). 단계 문턱(%)·소환수 체력은 그대로다.
        level=40, max_hp=30000, defense=0.18, walk_speed=2.6, run_speed=6.5, turn_speed_deg=120, poise=380,
        stagger_duration=1.6, mass_kg=2800, sight_range=50, sight_fov_deg=220, proximity_sense=8.0, hearing_mult=1.0,
        leash_radius=40, boss_status_rules=True,
        attacks=[
            atk("claw_swipe", "앞발 할퀴기", STRIKE, max_range=4.6, windup=0.75, active_time=0.2, recovery=0.9,
                cooldown=2.2, damage=60, reach=4.6, hit_angle_deg=100, knockback=6),
            atk("pounce", "덮치기", CHARGE, parryable=False, min_range=6.0, max_range=18.0, windup=1.1, active_time=0.8,
                recovery=1.3, cooldown=5.5, damage=100, reach=3.6, hit_angle_deg=60, move_speed=18, knockback=11),
            atk("tail_whip", "꼬리 채찍", STRIKE, parryable=False, max_range=7.0, windup=0.9, active_time=0.3,
                recovery=1.0, cooldown=4.0, damage=55, reach=7.0, hit_angle_deg=360, knockback=9, weight=1.2),
            atk("sand_orbs", "모래 구슬", PROJECTILE, parryable=False, min_range=6.0, max_range=34.0, windup=1.0,
                active_time=0.1, recovery=0.8, cooldown=5.0, damage=50, projectile_speed=17, projectile_gravity=7,
                projectile_blast_radius=3.0, token_group=TOKEN_RANGED),
            atk("wing_gust", "날갯바람", SPECIAL, parryable=False, min_range=0.0, max_range=14.0, windup=1.1,
                active_time=0.6, recovery=0.8, cooldown=9.0, damage=50, knockback=14, token_group=TOKEN_NONE),
            atk("sun_beam", "햇빛 광선", SHOT, parryable=False, min_range=6.0, max_range=40.0, windup=1.6,
                active_time=0.1, recovery=1.0, cooldown=6.0, damage=80, knockback=5, token_group=TOKEN_RANGED),
            atk("roar", "포효", SPECIAL, parryable=False, min_range=0.0, max_range=60.0, windup=1.2, active_time=0.8,
                recovery=0.5, cooldown=99.0, weight=0.0, token_group=TOKEN_NONE),
            atk("quiz_time", "퀴즈타임", SPECIAL, parryable=False, min_range=0.0, max_range=80.0, windup=1.4,
                active_time=0.3, recovery=0.4, cooldown=99.0, weight=0.0, token_group=TOKEN_NONE),
        ],
        burn_mult=0.8, chill_mult=0.9, shock_mult=1.1, bleed_mult=0.9, poison_mult=0.7, xp_reward=22400,
        resonance_on_kill=50, ammo_drop_chance=1.0, heal_drop_chance=1.0, model_id="sphinx",
    ),
]

SPECIES += [
    # --- 2지역 세디아 새 종: 대피라미드 안 ---
    dict(
        id="chest_mimic", display_name="보물상자 미믹", family="미믹", threat_tier=ENHANCED, combat_role="매복·추격",
        description="대피라미드 미로의 보물상자 방에 놓인 상자. 가까이 가면 뚜껑을 열고 이빨과 긴 혀를 내밀며 "
        "깡충깡충 쫓아온다. 그 순간 방의 문이 철창으로 잠겨, 쓰러뜨려야 나갈 수 있다. 덥석 물기는 막을 수 있고, "
        "혀 휘감기는 막을 수 없다(끌려간다). 혀가 약점이고 나무 상자는 단단하다. 쓰러뜨리면 은화와 보물을 쏟아 낸다.",
        level=27, max_hp=360, defense=0.15, walk_speed=2.0, run_speed=5.2, turn_speed_deg=300, poise=60,
        stagger_duration=1.0, mass_kg=90, sight_range=16, sight_fov_deg=360, proximity_sense=3.4, hearing_mult=0.4,
        leash_radius=30,
        attacks=[
            atk("chomp", "덥석 물기", LUNGE, min_range=0.0, max_range=5.5, windup=0.65, active_time=0.42, recovery=0.8,
                cooldown=2.2, damage=16, reach=1.5, hit_angle_deg=70, move_speed=10, knockback=4),
            atk("tongue_lash", "혀 휘감기", STRIKE, parryable=False, min_range=2.0, max_range=5.0, windup=0.8,
                active_time=0.2, recovery=0.9, cooldown=4.0, damage=9, reach=5.0, hit_angle_deg=22, knockback=-6),
            atk("coin_spit", "금화 뱉기", PROJECTILE, parryable=False, min_range=4.0, max_range=14.0, windup=0.8,
                active_time=0.1, recovery=0.7, cooldown=5.5, damage=8, projectile_speed=16, projectile_gravity=8,
                projectile_blast_radius=1.4, weight=0.7, token_group=TOKEN_RANGED),
        ],
        burn_mult=1.3, poison_mult=0.6, bleed_mult=0.8, xp_reward=1920, resonance_on_kill=12, ammo_drop_chance=0.7,
        heal_drop_chance=0.4, model_id="chest_mimic",
    ),
    dict(
        id="desert_goblin", display_name="사막 고블린", family="고블린", threat_tier=NORMAL, combat_role="근접·회피",
        description="터번을 높이 감고 얼굴을 천으로 가린 모래빛 고블린. 1지역 고블린과 달리 굽은 곡도 하나로 싸운다. "
        "빠르게 베어 들어오고(막을 수 있다), 곡도를 휘두르며 팽이처럼 돌아 둘레를 벤다(막을 수 없다). "
        "모래를 한 줌 뿌려 눈을 가리고, 맞으면 옆으로 재빠르게 굴러 피한다. 셋씩 무리 지어 다닌다.",
        level=27, max_hp=120, defense=0.05, walk_speed=2.6, run_speed=5.6, turn_speed_deg=420, poise=32,
        stagger_duration=0.85, mass_kg=38, sight_range=26, sight_fov_deg=150, proximity_sense=3.5, hearing_mult=1.2,
        leash_radius=40, pack_alert_radius=18,
        attacks=[
            atk("scimitar_slash", "곡도 베기", STRIKE, max_range=2.2, windup=0.45, active_time=0.15, recovery=0.55,
                cooldown=1.5, damage=12, reach=2.0, hit_angle_deg=90, knockback=2, bleed_buildup=15),
            atk("whirl_slash", "회전 베기", STRIKE, parryable=False, max_range=2.6, windup=0.85, active_time=0.35,
                recovery=0.9, cooldown=5.0, damage=16, reach=2.7, hit_angle_deg=360, knockback=5, weight=0.7),
            atk("sand_toss", "모래 뿌리기", STRIKE, parryable=False, min_range=2.5, max_range=6.0, windup=0.8,
                active_time=0.15, recovery=0.7, cooldown=7.0, damage=4, reach=6.0, hit_angle_deg=40, knockback=1,
                weight=0.6, token_group=TOKEN_RANGED),
        ],
        burn_mult=1.1, chill_mult=1.2, xp_reward=930, resonance_on_kill=7, ammo_drop_chance=0.45, heal_drop_chance=0.12,
        model_id="desert_goblin",
    ),
    dict(
        id="sand_scarab", display_name="모래 풍뎅이", family="갑충", threat_tier=NORMAL, combat_role="방어·투척",
        description="금빛이 도는 둥근 등딱지의 커다란 풍뎅이. 뒷다리로 굴리던 모래 공을 던지고, 이마의 뿔로 들이받는다"
        "(벽에 부딪히면 뒤집혀 기절). 등딱지는 단단해서 총알이 잘 박히지 않는다. 머리와 몸 사이 마디가 약점이다. "
        "피라미드 안과 무너진 신전에 산다.",
        level=26, max_hp=140, defense=0.12, walk_speed=1.8, run_speed=4.6, turn_speed_deg=260, poise=50,
        stagger_duration=0.9, mass_kg=60, sight_range=20, sight_fov_deg=160, proximity_sense=3.0, hearing_mult=1.0,
        leash_radius=30, pack_alert_radius=10,
        attacks=[
            atk("horn_ram", "뿔 들이받기", CHARGE, parryable=False, min_range=3.5, max_range=10.0, windup=0.9,
                active_time=0.9, recovery=0.9, cooldown=4.5, damage=15, reach=1.3, hit_angle_deg=60, move_speed=10,
                knockback=7, wall_stun=2.4),
            atk("sand_ball", "모래 공 던지기", PROJECTILE, parryable=False, min_range=4.0, max_range=16.0, windup=1.0,
                active_time=0.1, recovery=0.7, cooldown=4.0, damage=12, projectile_speed=14, projectile_gravity=10,
                projectile_blast_radius=1.8, token_group=TOKEN_RANGED),
            atk("mandible_snap", "큰턱 물기", STRIKE, max_range=1.9, windup=0.55, active_time=0.15, recovery=0.6,
                cooldown=1.8, damage=11, reach=1.8, hit_angle_deg=80, knockback=3),
        ],
        chill_mult=1.4, bleed_mult=0.5, poison_mult=0.6, xp_reward=895, resonance_on_kill=6, ammo_drop_chance=0.4,
        heal_drop_chance=0.08, model_id="sand_scarab",
    ),
    dict(
        id="stone_guardian", display_name="석상 수호자", family="석상", threat_tier=ELITE, combat_role="방어·근접",
        description="승냥이 머리를 한 사암 석상. 신전과 피라미드 통로에 우뚝 서 있다가 가까이 가면 눈에 푸른 빛이 들고 "
        "걸어 나온다. 돌 주먹으로 내려치고(막을 수 있다), 두 팔을 하늘로 쳐들었다가 땅을 내리쳐 둘레를 흔든다"
        "(막을 수 없다). 팔을 쳐드는 순간 가슴의 푸른 보석이 빛나며 드러난다(약점). 몸은 돌이라 아주 단단하고 "
        "불이 잘 듣지 않지만, 감전에는 금이 간다.",
        level=29, max_hp=820, defense=0.25, walk_speed=1.6, run_speed=3.0, turn_speed_deg=130, poise=160,
        stagger_duration=1.5, mass_kg=900, sight_range=22, sight_fov_deg=140, proximity_sense=5.0, hearing_mult=0.8,
        leash_radius=30,
        attacks=[
            atk("stone_fist", "돌 주먹", STRIKE, max_range=3.4, windup=0.8, active_time=0.2, recovery=1.0, cooldown=2.4,
                damage=24, reach=3.2, hit_angle_deg=100, knockback=7),
            atk("quake_slam", "땅 내리치기", STRIKE, parryable=False, max_range=4.5, windup=1.3, active_time=0.25,
                recovery=1.3, cooldown=6.0, damage=30, reach=5.2, hit_angle_deg=360, knockback=11, weight=0.8),
            atk("pillar_charge", "돌진", CHARGE, parryable=False, min_range=5.0, max_range=11.0, windup=1.1,
                active_time=1.0, recovery=1.2, cooldown=7.0, damage=26, reach=1.8, hit_angle_deg=60, move_speed=9,
                knockback=10, wall_stun=3.0, weight=0.6),
        ],
        burn_mult=0.4, chill_mult=0.8, shock_mult=1.6, bleed_mult=0.2, poison_mult=0.0, xp_reward=5120,
        resonance_on_kill=18, ammo_drop_chance=0.9, heal_drop_chance=0.4, model_id="stone_guardian",
    ),
    dict(
        id="mummy_priest", display_name="미라 사제", family="언데드", threat_tier=RARE, combat_role="소환·지원",
        description="금 가면과 줄무늬 머리쓰개를 쓴 늙은 미라. 피라미드 미로 깊은 곳과 밤의 무너진 신전에서 미라들을 이끈다. "
        "멀리서 저주의 구슬을 던지고, 모래 풍뎅이를 불러내며, 다친 미라를 되살리듯 치유한다(주문 중 경직시키면 끊긴다). "
        "금 가면 쓴 머리가 약점이다. 처음 쓰러뜨리면 「태양 사제의 빛」을 반드시 떨어뜨린다.",
        level=32, max_hp=520, defense=0.12, walk_speed=1.6, run_speed=3.0, turn_speed_deg=240, poise=80,
        stagger_duration=1.2, mass_kg=60, sight_range=30, sight_fov_deg=180, proximity_sense=4.0, hearing_mult=1.2,
        leash_radius=40, pack_alert_radius=20,
        attacks=[
            atk("curse_orb", "저주 구슬", PROJECTILE, parryable=False, min_range=3.0, max_range=24.0, windup=0.9,
                active_time=0.1, recovery=0.6, cooldown=2.6, damage=14, projectile_speed=15, projectile_gravity=2,
                projectile_blast_radius=1.8, poison_buildup=30, token_group=TOKEN_RANGED),
            atk("call_scarabs", "풍뎅이 부르기", SPECIAL, min_range=0.0, max_range=30.0, windup=1.4, active_time=0.6,
                recovery=0.6, cooldown=18.0, weight=0.8, token_group=TOKEN_NONE),
            atk("embalm", "방부의 기도", SPECIAL, min_range=0.0, max_range=30.0, windup=1.6, active_time=0.6, recovery=0.6,
                cooldown=14.0, weight=0.8, token_group=TOKEN_NONE),
            atk("staff_strike", "지팡이 치기", STRIKE, max_range=2.4, windup=0.6, active_time=0.15, recovery=0.7,
                cooldown=2.0, damage=14, reach=2.3, hit_angle_deg=90, knockback=6),
        ],
        burn_mult=1.8, bleed_mult=0.3, poison_mult=0.0, xp_reward=4160, resonance_on_kill=20, ammo_drop_chance=0.9,
        heal_drop_chance=0.4, model_id="mummy_priest", appears="night",
    ),
    # --- 2지역 세디아 새 종: 야외 ---
    dict(
        id="sand_lizard", display_name="모래 도마뱀", family="도마뱀", threat_tier=NORMAL, combat_role="돌격·견제",
        description="모래 언덕을 쏜살같이 달리는 납작한 도마뱀. 낮에만 나온다. 멀리서 달려와 물고 지나가며, "
        "목 둘레의 주름 목도리를 활짝 펼치면 모래를 뱉는다. 목도리를 펼친 동안은 목도리가 약점이다. "
        "뒤에 서면 꼬리로 후려친다.",
        level=22, max_hp=90, defense=0.05, walk_speed=2.4, run_speed=8.4, turn_speed_deg=520, poise=26,
        stagger_duration=0.8, mass_kg=18, sight_range=28, sight_fov_deg=200, proximity_sense=3.5, hearing_mult=1.2,
        leash_radius=40, pack_alert_radius=14,
        attacks=[
            atk("dash_bite", "질주 물기", CHARGE, parryable=False, min_range=4.0, max_range=10.0, windup=0.8,
                active_time=0.7, recovery=0.6, cooldown=3.2, damage=12, reach=1.2, hit_angle_deg=60, move_speed=13,
                knockback=4, wall_stun=1.2),
            atk("frill_spit", "목도리 펼쳐 모래 뱉기", PROJECTILE, parryable=False, min_range=4.0, max_range=16.0,
                windup=1.1, active_time=0.1, recovery=0.6, cooldown=5.0, damage=9, projectile_speed=17,
                projectile_gravity=7, projectile_blast_radius=1.8, token_group=TOKEN_RANGED),
            atk("tail_whip", "꼬리 후려치기", STRIKE, max_range=2.0, windup=0.5, active_time=0.2, recovery=0.6,
                cooldown=2.2, damage=10, reach=2.0, hit_angle_deg=360, knockback=5),
        ],
        chill_mult=1.6, burn_mult=0.8, xp_reward=735, resonance_on_kill=5, ammo_drop_chance=0.35, heal_drop_chance=0.06,
        model_id="sand_lizard", appears="day",
    ),
    dict(
        id="dune_fox", display_name="사막 여우", family="여우", threat_tier=NORMAL, combat_role="기습·치고 빠지기",
        description="머리만 한 큰 귀를 단 모래빛 여우. 밤에만 나온다. 귀가 아주 밝아 멀리서 나는 발소리도 듣는다. "
        "재빠르게 물고는 곧바로 뒤로 물러났다가 다시 파고드는 것을 되풀이한다(물러날 때가 틈이다). 머리가 약점이다.",
        level=21, max_hp=80, walk_speed=3.0, run_speed=8.8, turn_speed_deg=560, poise=20, stagger_duration=0.8,
        mass_kg=10, sight_range=26, sight_fov_deg=200, proximity_sense=4.0, hearing_mult=2.2, leash_radius=40,
        pack_alert_radius=16,
        attacks=[
            atk("nip", "재빠른 물기", STRIKE, max_range=1.7, windup=0.4, active_time=0.12, recovery=0.35, cooldown=1.2,
                damage=9, reach=1.5, hit_angle_deg=80, knockback=1, bleed_buildup=18),
            atk("leap_bite", "뛰어들어 물기", LUNGE, min_range=2.5, max_range=6.4, windup=0.5, active_time=0.4,
                recovery=0.5, cooldown=2.6, damage=11, reach=1.3, hit_angle_deg=70, move_speed=12, knockback=2),
        ],
        burn_mult=1.2, xp_reward=705, resonance_on_kill=5, ammo_drop_chance=0.35, heal_drop_chance=0.08,
        model_id="dune_fox", appears="night",
    ),
    # --- 1지역 퍼시 외곽권 새 종 ---
    dict(
        id="gloom_owl", display_name="그늘 올빼미", family="맹금류", threat_tier=NORMAL, combat_role="기습",
        description="밤의 그늘 숲을 소리 없이 나는 커다란 올빼미. 높은 가지 높이로 맴돌다가 등 뒤를 보이면 내리꽂혀 "
        "발톱으로 할퀸다(마주 보고 있으면 덮치지 않는다). 날카로운 울음은 잠깐 몸을 굳게 한다. 큰 눈이 박힌 머리가 약점이다.",
        level=9, max_hp=65, walk_speed=3.5, run_speed=7.5, turn_speed_deg=520, poise=16, stagger_duration=0.8,
        mass_kg=4, sight_range=34, sight_fov_deg=300, proximity_sense=5.0, hearing_mult=1.6, leash_radius=40,
        pack_alert_radius=18,
        attacks=[
            atk("silent_dive", "소리 없는 덮치기", LUNGE, min_range=1.8, max_range=7.0, windup=0.45, active_time=0.5,
                recovery=0.9, cooldown=3.0, damage=12, reach=1.4, hit_angle_deg=80, move_speed=13, knockback=3,
                bleed_buildup=22),
            atk("screech", "날카로운 울음", SPECIAL, parryable=False, min_range=0.0, max_range=12.0, windup=0.9,
                active_time=0.3, recovery=0.5, cooldown=10.0, weight=0.5, token_group=TOKEN_NONE),
        ],
        burn_mult=1.3, xp_reward=185, resonance_on_kill=5, ammo_drop_chance=0.35, heal_drop_chance=0.08,
        model_id="gloom_owl", appears="night",
    ),
    dict(
        id="river_crayfish", display_name="강 가재", family="갑각류", threat_tier=NORMAL, combat_role="방어·반격",
        description="경계 강과 늪가에 사는 커다란 가재. 정면에서 오는 공격은 붉은 큰 집게를 들어 막고, 막자마자 집게로 "
        "되받아친다. 집게로 꽉 조이는 공격은 막을 수 없다. 옆이나 뒤로 돌아가 꼬리 마디를 노려라(약점).",
        level=5, max_hp=110, defense=0.1, walk_speed=1.8, run_speed=4.4, turn_speed_deg=300, poise=40,
        stagger_duration=0.9, mass_kg=30, sight_range=18, sight_fov_deg=160, proximity_sense=3.0, hearing_mult=0.9,
        leash_radius=30, pack_alert_radius=10,
        attacks=[
            atk("pincer_snap", "집게 찝기", STRIKE, max_range=2.2, windup=0.5, active_time=0.15, recovery=0.6,
                cooldown=1.6, damage=10, reach=2.0, hit_angle_deg=80, knockback=3),
            atk("claw_crush", "집게 조이기", STRIKE, parryable=False, max_range=2.0, windup=0.9, active_time=0.25,
                recovery=0.9, cooldown=4.5, damage=15, reach=1.9, hit_angle_deg=60, knockback=4, weight=0.7),
        ],
        chill_mult=0.7, shock_mult=1.5, bleed_mult=0.5, xp_reward=140, resonance_on_kill=4, ammo_drop_chance=0.35,
        heal_drop_chance=0.06, model_id="river_crayfish",
    ),
    dict(
        id="snap_vine", display_name="덩굴 아귀꽃", family="포식 식물", threat_tier=NORMAL, combat_role="매복",
        description="그늘 숲 바닥에 핀 커다란 꽃처럼 보이는 육식 식물. 가까이 오면 고개를 들고 덩굴 줄기를 채찍처럼 뻗어 "
        "이빨 달린 꽃머리로 문다. 멀어지면 씨앗을 뱉는다. 움직이지 못하지만 꽃머리가 닿는 곳은 넓다. "
        "땅에 반쯤 묻힌 자줏빛 알뿌리가 약점이고, 불에 잘 탄다.",
        level=7, max_hp=120, defense=0.05, walk_speed=0.0, run_speed=0.0, turn_speed_deg=200, poise=45,
        stagger_duration=0.9, mass_kg=60, sight_range=18, sight_fov_deg=360, proximity_sense=5.0, hearing_mult=0.6,
        leash_radius=20,
        attacks=[
            atk("vine_bite", "꽃머리 물기", STRIKE, max_range=4.6, windup=0.7, active_time=0.2, recovery=0.8, cooldown=1.8,
                damage=12, reach=4.6, hit_angle_deg=50, knockback=3, poison_buildup=20),
            atk("seed_spit", "씨앗 뱉기", PROJECTILE, parryable=False, min_range=5.0, max_range=16.0, windup=0.8,
                active_time=0.1, recovery=0.6, cooldown=3.2, damage=8, projectile_speed=18, projectile_gravity=6,
                projectile_blast_radius=1.4, token_group=TOKEN_RANGED),
        ],
        burn_mult=1.8, chill_mult=1.2, bleed_mult=0.4, xp_reward=160, resonance_on_kill=4, ammo_drop_chance=0.3,
        heal_drop_chance=0.1, model_id="snap_vine",
    ),
]

# 3지역 써디 정글: 표는 tools/gen_enemy_data_jungle.py에 따로 둔다.
__import__("sys").dont_write_bytecode = True
SPECIES += __import__("gen_enemy_data_jungle").SPECIES
# 4지역 포르스 시티(로봇): 표는 tools/gen_enemy_data_city.py에 따로 둔다.
SPECIES += __import__("gen_enemy_data_city").SPECIES
# 5지역 파레고(블록 몬스터): 표는 tools/gen_enemy_data_parego.py에 따로 둔다.
SPECIES += __import__("gen_enemy_data_parego").SPECIES
# 6지역 식시티(옛날 세상): 표는 tools/gen_enemy_data_sik.py에 따로 둔다.
SPECIES += __import__("gen_enemy_data_sik").SPECIES
# 7지역 세비(감옥)(교도관): 표는 tools/gen_enemy_data_prison.py에 따로 둔다.
SPECIES += __import__("gen_enemy_data_prison").SPECIES
# 8지역 「에#$이21^티*&!야」: 표는 tools/gen_enemy_data_bug.py에 따로 둔다.
SPECIES += __import__("gen_enemy_data_bug").SPECIES

DATA_FIELDS = [
    "id", "display_name", "family", "threat_tier", "combat_role", "description", "in_catalog", "model_id", "appears",
    "max_hp", "defense", "walk_speed", "run_speed", "turn_speed_deg", "poise", "stagger_duration", "mass_kg",
    "sight_range", "sight_fov_deg", "proximity_sense", "hearing_mult", "leash_radius", "pack_alert_radius",
    "burn_mult", "chill_mult", "shock_mult", "bleed_mult", "poison_mult", "boss_status_rules",
    "level", "xp_reward", "resonance_on_kill", "ammo_drop_chance", "heal_drop_chance",
    "analysis_skill", "core_drop_chance",
]
ATTACK_FIELDS = [
    "id", "display_name", "kind", "parryable", "min_range", "max_range", "windup", "active_time", "recovery", "cooldown",
    "damage", "reach", "hit_angle_deg", "move_speed", "knockback", "weight", "token_group", "wall_stun",
    "projectile_speed", "projectile_gravity", "projectile_blast_radius",
    "burn_buildup", "chill_buildup", "shock_buildup", "bleed_buildup", "poison_buildup",
]
STRING_NAMES = {"id", "model_id", "analysis_skill"}


def fmt(key: str, value) -> str:
    if isinstance(value, bool):
        return "true" if value else "false"
    if key in STRING_NAMES:
        return '&"%s"' % value
    if isinstance(value, str):
        return '"%s"' % value.replace('"', '\\"')
    if isinstance(value, float):
        return repr(value)
    return str(value)


def write(sp: dict) -> str:
    attacks = sp.get("attacks", [])
    lines = [
        '[gd_resource type="Resource" script_class="EnemyData" load_steps=%d format=3]' % (len(attacks) + 3),
        "",
        '[ext_resource type="Script" path="res://src/core/data/enemy_attack_data.gd" id="1_atk"]',
        '[ext_resource type="Script" path="res://src/core/data/enemy_data.gd" id="2_data"]',
        "",
    ]
    for i, a in enumerate(attacks):
        lines.append('[sub_resource type="Resource" id="Atk_%d"]' % i)
        lines.append('script = ExtResource("1_atk")')
        for k in ATTACK_FIELDS:
            if k in a:
                lines.append("%s = %s" % (k, fmt(k, a[k])))
        lines.append("")
    lines.append("[resource]")
    lines.append('script = ExtResource("2_data")')
    for k in DATA_FIELDS:
        if k in sp:
            lines.append("%s = %s" % (k, fmt(k, sp[k])))
    if attacks:
        refs = ", ".join('SubResource("Atk_%d")' % i for i in range(len(attacks)))
        lines.append('attacks = Array[ExtResource("1_atk")]([%s])' % refs)
    lines.append("")
    return "\n".join(lines)


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    for sp in SPECIES:
        path = os.path.join(OUT, sp["id"] + ".tres")
        with open(path, "w", encoding="utf-8") as f:
            f.write(write(sp))
        print("생성:", os.path.relpath(path, ROOT))


if __name__ == "__main__":
    main()
