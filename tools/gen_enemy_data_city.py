"""4지역 포르스 시티(미래도시)의 몬스터 데이터 표. tools/gen_enemy_data.py가 불러 SPECIES에 더한다.

적은 모두 로봇이다(사장님 결정): 「오)?,<류]난 로#@봇」(이름을 일부러 깨진 글자로 쓴다), 로봇 거미, 감시 드론, 파수 포탑,
경비 로봇(강화), 고철 거인(정예), 희귀 「황금 배달 로봇」, 보스 「파멸된 로봇」.
레벨대는 Lv 45~73(사장님 결정, 3지역 써디 정글 Lv 37~48과 조금 겹친다). 보스는 Lv 80이고, 보스가 부르는 로봇도 Lv 80에 맞춘다
(RuinedRobot이 EnemyLevel로 맞춘다). 경험치는 예전(Lv 21~26 때) 값의 44배(레벨 곡선에 맞춤, 몬스터_카탈로그.md 「레벨과 경험치」).
로봇이라 피가 없고 독이 듣지 않는다(출혈·독 0). 대신 감전에 약하다.
보스 「파멸된 로봇」은 공격 패턴이 하나도 없다(사장님 결정: 몬스터만 15마리 부른다). 그래서 공격 표가 비어 있다.

체력은 등급 피해 배수(일반 ×1 · 전설 ×3 · 유니크 ×6, ItemRarity)를 생각해 정했다: 여기 오는 플레이어는 앞 보스들의
유니크 무기(×6)를 들고 온다(「수수께끼의 눈」 볼트 소총 한 발 304(예리함 포함), 「짐승왕의 송곳니」 약공격 204 · 강공격 552,
「늪턱의 송곳」 권총 119, 「만물의 포효」 산탄 다 맞으면 486). 일반 몬스터는 그런 유니크 무기로 몸통 3~4방
(오류 로봇 850: 볼트 소총 3.1발 · 대도 약공격 4.6번), 떼로 오는 로봇 거미는 2~3방, 날아다니는 드론은 권총 4발쯤.
강화·정예·희귀·보스는 그 몇 배이고, 약점을 맞히면 훨씬 빨리 끝난다.
"""
from __future__ import annotations

# 위협 등급(EnemyData.ThreatTier)
NORMAL, ENHANCED, RARE, ELITE, BOSS = range(5)
# 공격 종류(EnemyAttackData.Kind)
STRIKE, LUNGE, CHARGE, PROJECTILE, SHOT, SPECIAL = range(6)
# 공격권 그룹(EnemyAttackData.TokenGroup)
TOKEN_NONE, TOKEN_MELEE, TOKEN_RANGED = range(3)
# 보스 체력 배수(gen_enemy_data.py의 BOSS_HP_MULT와 같다: 사장님 결정 2026-12, 보스 체력 3배. 부르는 로봇·정예는 그대로)
BOSS_HP_MULT = 3

# 로봇 공통 상태이상 저항: 피가 없고(출혈 0) 독이 듣지 않는다(독 0).
ROBOT = dict(bleed_mult=0.0, poison_mult=0.0)


def atk(aid: str, name: str, kind: int, **kw) -> dict:
    d = {"id": aid, "display_name": name, "kind": kind}
    d.update(kw)
    return d


SPECIES: list[dict] = [
    dict(
        id="glitch_robot", display_name="오)?,<류]난 로#@봇", family="고장 로봇", threat_tier=NORMAL, combat_role="교란·근접",
        description="머리 회로가 깨져 고장 난 사람 모양 로봇. 이름표마저 글자가 깨져 있다. 몸을 움찔움찔 떨다가 갑자기 멈추고, "
        "화면이 끊기듯 몇 걸음씩 순간이동하며 다가온다. 오류 주먹(막을 수 있다), 지직 순간 베기(번쩍 사라졌다 바로 앞에 나타나 벤다 — "
        "막을 수 없다, 지지직 소리가 단서), 잡음 폭발(둘레에 전기가 튄다 — 멀리 피하라). 깨진 머리 회로가 약점이다. "
        "로봇이라 피를 흘리지 않고 독이 듣지 않지만, 감전에 약하다.",
        level=49, max_hp=850, defense=0.1, walk_speed=2.2, run_speed=5.6, turn_speed_deg=400, poise=40,
        stagger_duration=0.9, mass_kg=140, sight_range=28, sight_fov_deg=160, proximity_sense=4.0, hearing_mult=1.0,
        leash_radius=40, pack_alert_radius=16,
        attacks=[
            atk("error_punch", "오류 주먹", STRIKE, max_range=2.0, windup=0.55, active_time=0.15, recovery=0.6, cooldown=1.6,
                damage=18, reach=1.9, hit_angle_deg=90, knockback=3),
            # 순간이동 베기: 움직이는 공격이 아니라 몸짓(SPECIAL)이다. GlitchRobot이 상대 바로 앞으로 순간이동해 벤다.
            atk("glitch_slash", "지지직 순간 베기", SPECIAL, parryable=False, min_range=3.0, max_range=9.0, windup=0.9,
                active_time=0.3, recovery=0.7, cooldown=4.0, damage=22, reach=2.0, hit_angle_deg=100, knockback=4,
                shock_buildup=20),
            atk("noise_burst", "잡음 폭발", SPECIAL, parryable=False, min_range=0.0, max_range=3.2, windup=1.0,
                active_time=0.3, recovery=0.8, cooldown=6.0, damage=12, knockback=6, shock_buildup=35,
                token_group=TOKEN_NONE),
        ],
        burn_mult=0.8, shock_mult=1.5, **ROBOT, xp_reward=6600, resonance_on_kill=7, ammo_drop_chance=0.4,
        heal_drop_chance=0.1, model_id="glitch_robot",
    ),
    dict(
        id="robot_spider", display_name="로봇 거미", family="거미 로봇", threat_tier=NORMAL, combat_role="떼·견제",
        description="여덟 개의 가는 금속 다리와 붉은 눈 여섯 개를 단 개만 한 거미 로봇. 셋씩 떼로 다닌다. 멀리서 전기 거미줄을 쏘아 "
        "발을 묶고(굼뜸·감전), 거미줄에 걸린 상대에게 뛰어들어 문다(막을 수 있다). 등에 매단 파란 전지가 큰 약점이다 — "
        "옆이나 위에서 노려라. 동굴 거미와 달리 줄에 전기가 흐른다.",
        level=45, max_hp=600, defense=0.12, walk_speed=2.6, run_speed=7.4, turn_speed_deg=520, poise=28,
        stagger_duration=0.8, mass_kg=40, sight_range=24, sight_fov_deg=220, proximity_sense=4.5, hearing_mult=1.2,
        leash_radius=40, pack_alert_radius=14,
        attacks=[
            atk("web_shot", "전기 거미줄", PROJECTILE, parryable=False, min_range=4.0, max_range=14.0, windup=0.8,
                active_time=0.1, recovery=0.5, cooldown=4.0, damage=6, projectile_speed=18, projectile_gravity=4,
                projectile_blast_radius=1.6, chill_buildup=40, shock_buildup=15, token_group=TOKEN_RANGED),
            atk("leap_bite", "뛰어 물기", LUNGE, min_range=2.0, max_range=6.5, windup=0.6, active_time=0.4, recovery=0.6,
                cooldown=2.4, damage=14, reach=1.3, hit_angle_deg=70, move_speed=13, knockback=3, shock_buildup=10),
        ],
        burn_mult=0.9, shock_mult=1.5, **ROBOT, xp_reward=5280, resonance_on_kill=6, ammo_drop_chance=0.35,
        heal_drop_chance=0.08, model_id="robot_spider",
    ),
    dict(
        id="patrol_drone", display_name="감시 드론", family="드론", threat_tier=NORMAL, combat_role="사격·경보",
        description="네 개의 날개로 공중에 떠 거리를 순찰하는 원반 모양 드론. 커다란 카메라 눈으로 넓게 살핀다. 붉은 조준선을 "
        "겨눈 뒤 레이저를 쏘고(조준선이 멈춘 순간 옆으로 비켜라), 사람을 보면 사이렌을 울려 둘레의 로봇을 모두 불러 모은다. "
        "카메라 렌즈가 약점이다. 감전에 아주 약하다.",
        level=52, max_hp=460, defense=0.05, walk_speed=3.0, run_speed=7.5, turn_speed_deg=400, poise=18,
        stagger_duration=0.8, mass_kg=12, sight_range=36, sight_fov_deg=300, proximity_sense=5.0, hearing_mult=1.3,
        leash_radius=45, pack_alert_radius=30,
        attacks=[
            atk("laser_shot", "레이저 사격", SHOT, parryable=False, min_range=4.0, max_range=28.0, windup=1.0,
                active_time=0.1, recovery=0.6, cooldown=2.8, damage=13, token_group=TOKEN_RANGED),
            atk("alarm", "경보 사이렌", SPECIAL, parryable=False, min_range=0.0, max_range=40.0, windup=0.8,
                active_time=0.6, recovery=0.3, cooldown=20.0, weight=0.5, token_group=TOKEN_NONE),
        ],
        burn_mult=1.0, shock_mult=1.6, **ROBOT, xp_reward=4840, resonance_on_kill=6, ammo_drop_chance=0.4,
        heal_drop_chance=0.08, model_id="patrol_drone",
    ),
    dict(
        id="sentry_turret", display_name="파수 포탑", family="포탑", threat_tier=NORMAL, combat_role="고정 사격",
        description="길바닥의 둥근 덮개 속에 숨어 있다가 가까이 오면 솟아오르는 기관포 포탑. 움직이지 못하고 천천히 돈다. "
        "붉은 조준선을 겨눈 뒤 세 발씩 끊어 쏘고(조준선이 멈춘 순간 비켜라), 멀리 있으면 소형 미사일을 쏜다(화상). "
        "앞쪽 포신 덮개는 장갑이라 총알이 튕긴다 — 옆으로 돌아 등의 냉각 핀(약점)을 노려라.",
        level=59, max_hp=950, defense=0.15, walk_speed=0.0, run_speed=0.0, turn_speed_deg=70, poise=120,
        stagger_duration=0.8, mass_kg=600, sight_range=32, sight_fov_deg=220, proximity_sense=3.0, hearing_mult=0.8,
        leash_radius=20,
        attacks=[
            atk("burst_fire", "세 발 끊어 쏘기", SHOT, parryable=False, min_range=3.0, max_range=30.0, windup=1.1,
                active_time=0.1, recovery=0.6, cooldown=2.4, damage=9, token_group=TOKEN_RANGED),
            atk("mini_missile", "소형 미사일", PROJECTILE, parryable=False, min_range=8.0, max_range=34.0, windup=1.2,
                active_time=0.1, recovery=0.8, cooldown=6.0, damage=16, projectile_speed=16, projectile_gravity=7,
                projectile_blast_radius=2.6, knockback=4, burn_buildup=15, token_group=TOKEN_RANGED),
        ],
        burn_mult=0.7, chill_mult=1.2, shock_mult=1.6, **ROBOT, xp_reward=6160, resonance_on_kill=7,
        ammo_drop_chance=0.5, heal_drop_chance=0.1, model_id="sentry_turret",
    ),
    dict(
        id="guard_robot", display_name="경비 로봇", family="경비 로봇", threat_tier=ENHANCED, combat_role="방어·근접",
        description="머리에 빨강·파랑 경광등을 단 키 큰 경비 로봇. 왼팔의 방패로 앞에서 오는 총알을 막는다(장갑). "
        "전기봉 내려치기(막을 수 있다, 감전), 방패 돌진(막을 수 없다 — 벽·차에 부딪히면 한참 멈춰 등을 보인다), "
        "「정지!」 경고로 둘레의 로봇을 부른다. 등의 배터리 통이 약점이다.",
        level=66, max_hp=1700, defense=0.18, walk_speed=2.4, run_speed=6.0, turn_speed_deg=260, poise=90,
        stagger_duration=1.0, mass_kg=260, sight_range=30, sight_fov_deg=150, proximity_sense=4.0, hearing_mult=1.0,
        leash_radius=40, pack_alert_radius=24,
        attacks=[
            atk("baton_strike", "전기봉 내려치기", STRIKE, max_range=2.4, windup=0.6, active_time=0.18, recovery=0.7,
                cooldown=1.8, damage=22, reach=2.3, hit_angle_deg=90, knockback=4, shock_buildup=30),
            atk("shield_charge", "방패 돌진", CHARGE, parryable=False, min_range=4.0, max_range=13.0, windup=1.0,
                active_time=0.9, recovery=0.9, cooldown=5.0, damage=26, reach=1.6, hit_angle_deg=60, move_speed=13,
                knockback=10, wall_stun=2.6),
            atk("halt_warning", "정지 경고", SPECIAL, parryable=False, min_range=0.0, max_range=30.0, windup=0.8,
                active_time=0.6, recovery=0.3, cooldown=18.0, weight=0.5, token_group=TOKEN_NONE),
        ],
        burn_mult=0.8, shock_mult=1.3, **ROBOT, xp_reward=11400, resonance_on_kill=11, ammo_drop_chance=0.6,
        heal_drop_chance=0.15, model_id="guard_robot",
    ),
    dict(
        id="scrap_golem", display_name="고철 거인", family="고철 로봇", threat_tier=ELITE, combat_role="근접·끌어당김",
        description="고철 야적장의 쇠붙이가 가슴의 자석 코어에 달라붙어 생긴 거인(키 3.4m). 낡은 차 문, 파이프, 타이어가 몸이다. "
        "고철 주먹(막을 수 있다), 고철 내려찍기(둘레를 친다 — 막을 수 없다), 고철 던지기, 그리고 자석으로 상대를 끌어당긴다. "
        "끌어당기거나 내려찍은 뒤에는 가슴의 자석 코어가 파랗게 드러난다(약점). 야적장에서만 산다.",
        level=73, max_hp=4200, defense=0.2, walk_speed=1.8, run_speed=4.4, turn_speed_deg=160, poise=220,
        stagger_duration=1.2, mass_kg=1800, sight_range=30, sight_fov_deg=160, proximity_sense=5.0, hearing_mult=0.8,
        leash_radius=45,
        attacks=[
            atk("fist_swipe", "고철 주먹", STRIKE, max_range=3.4, windup=0.7, active_time=0.2, recovery=0.8, cooldown=2.0,
                damage=24, reach=3.2, hit_angle_deg=100, knockback=6),
            atk("scrap_slam", "고철 내려찍기", STRIKE, parryable=False, max_range=4.5, windup=1.2, active_time=0.25,
                recovery=1.2, cooldown=4.5, damage=34, reach=4.5, hit_angle_deg=360, knockback=10),
            atk("magnet_pull", "자석 끌어당기기", SPECIAL, parryable=False, min_range=5.0, max_range=16.0, windup=1.0,
                active_time=0.8, recovery=0.8, cooldown=9.0, damage=6, knockback=-14, token_group=TOKEN_NONE),
            atk("scrap_throw", "고철 던지기", PROJECTILE, parryable=False, min_range=6.0, max_range=26.0, windup=1.1,
                active_time=0.1, recovery=0.8, cooldown=4.5, damage=20, projectile_speed=15, projectile_gravity=9,
                projectile_blast_radius=2.6, knockback=6, token_group=TOKEN_RANGED),
        ],
        burn_mult=0.6, shock_mult=1.2, **ROBOT, xp_reward=22900, resonance_on_kill=18, ammo_drop_chance=0.9,
        heal_drop_chance=0.35, model_id="scrap_golem",
    ),
    dict(
        id="gold_courier", display_name="황금 배달 로봇", family="배달 로봇", threat_tier=RARE, combat_role="도주·보물",
        description="밤에만 네온 거리를 달리는 금빛 바퀴 상자 로봇. 금빛 택배 상자를 싣고 있다. 사람을 보면 도망치며 뒤로 택배 폭탄을 "
        "던지고, 너무 가까이 오면 급발진해 박는다(막을 수 없다). 한참 달리면 엔진이 뜨거워져 멈춰 서고, 그때 열린 짐칸(약점)이 "
        "드러난다. 처음 쓰러뜨리면 「번개 배송」을 반드시 떨어뜨린다.",
        level=69, max_hp=2400, defense=0.15, walk_speed=3.5, run_speed=7.2, turn_speed_deg=360, poise=80,
        stagger_duration=1.0, mass_kg=200, sight_range=34, sight_fov_deg=240, proximity_sense=6.0, hearing_mult=1.4,
        leash_radius=60,
        attacks=[
            atk("parcel_bomb", "택배 폭탄", PROJECTILE, parryable=False, min_range=2.0, max_range=18.0, windup=0.8,
                active_time=0.1, recovery=0.4, cooldown=3.0, damage=16, projectile_speed=11, projectile_gravity=12,
                projectile_blast_radius=2.6, knockback=6, token_group=TOKEN_RANGED),
            atk("speed_ram", "급발진 박치기", CHARGE, parryable=False, min_range=3.0, max_range=10.0, windup=0.9,
                active_time=0.8, recovery=0.9, cooldown=6.0, damage=18, reach=1.4, hit_angle_deg=60, move_speed=12,
                knockback=8, wall_stun=2.0),
        ],
        burn_mult=0.8, chill_mult=1.2, shock_mult=1.4, **ROBOT, xp_reward=26400, resonance_on_kill=22,
        ammo_drop_chance=1.0, heal_drop_chance=0.5, model_id="gold_courier", appears="night",
    ),
    # --- 4지역 보스 ---
    dict(
        id="ruined_robot", display_name="파멸된 로봇", family="거대 로봇", threat_tier=BOSS, combat_role="보스·소환",
        description="기계성 깊은 곳 왕좌의 방에 무너져 앉아 있는 거대한 로봇. 한쪽 팔이 떨어져 나갔고 몸 곳곳이 부서져 불꽃이 튄다. "
        "스스로는 한 번도 공격하지 않는다. 대신 「오)?,<류]난 로#@봇」과 로봇 거미를 모두 15마리 불러낸다(다섯 마리씩 세 번). "
        "부른 로봇이 하나라도 남아 있으면 붉은 방벽이 모든 공격을 막는다. 15마리를 다 쓰러뜨리면 방벽이 꺼지고 가슴의 "
        "「멈춘 심장」(약점)이 드러난다. 왕좌의 방에 들어가면 문이 잠겨 밖의 몬스터가 들어오지 못하고, 방 안에 있던 몬스터는 "
        "싸움이 시작되자마자 꺼져 사라진다. 방 밖에서 쏜 공격은 닿지 않는다.",
        # 체력 9,000 × 3(보스 체력 3배, 사장님 결정 2026-12). 부르는 로봇 15마리·정예의 체력은 그대로다.
        level=80, max_hp=9000 * BOSS_HP_MULT, defense=0.15, walk_speed=0.0, run_speed=0.0, turn_speed_deg=30, poise=9999,
        stagger_duration=0.5, mass_kg=9000, sight_range=60, sight_fov_deg=360, proximity_sense=10.0, hearing_mult=1.0,
        leash_radius=60, boss_status_rules=True,
        attacks=[],
        burn_mult=0.5, chill_mult=0.5, shock_mult=1.0, **ROBOT, xp_reward=114400, resonance_on_kill=60,
        ammo_drop_chance=1.0, heal_drop_chance=1.0, model_id="ruined_robot",
    ),
]
