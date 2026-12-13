"""7지역 「세비」(사장님이 지은 이름)의 교도관 데이터 표. tools/gen_enemy_data.py가 불러 SPECIES에 더한다.

사장님 말: "챕터 7은 감옥 안에서 시작하고 탈옥을 하는 건데 교도관들 레벨은 145~180이고 교도관 대표랑 싸워서 나가야 해."
교도관은 전부 Lv 145~180. 보스 「교도관 대표」(이름은 사장님 말 그대로 임시)는 체력 500,000(사장님 결정) · 공격력 약한 것 350 ~ 센 것 500(사장님 확인) ·
Lv 190(임시 — 사장님이 숫자를 정하시면 여기 한 곳만 바꾼다).

교도관은 손전등 불빛(원뿔)으로 본다(PrisonSight). 들키면 경보가 울리고 둘레 교도관이 몰려온다(PrisonAlarm).
교도관은 세다: 정면으로 다 잡기는 벅차게, 숨어서 지나갈 수도 있게.
경험치: 식시티(×85)에서 지역 레벨이 오른 만큼(가운데 Lv 118 → 163, ×1.38) 올린 지역 배수 ×117(RegionDB.XP_SCALE)에 맞췄다.
체력: 지역 사이 비율대로 일반 평균 약 2,900(식시티 약 1,900의 1.5배쯤). 정예 간수장은 그 몇 배.
"""
from __future__ import annotations

NORMAL, ENHANCED, RARE, ELITE, BOSS = range(5)
STRIKE, LUNGE, CHARGE, PROJECTILE, SHOT, SPECIAL = range(6)
TOKEN_NONE, TOKEN_MELEE, TOKEN_RANGED = range(3)


def atk(aid: str, name: str, kind: int, **kw) -> dict:
    d = {"id": aid, "display_name": name, "kind": kind}
    d.update(kw)
    return d


SPECIES: list[dict] = [
    dict(
        id="patrol_guard", display_name="순찰 교도관", family="교도관", threat_tier=NORMAL, combat_role="순찰·손전등",
        description="짙은 잿빛 제복에 챙 모자를 눌러쓴 교도관. 왼손의 손전등으로 앞을 비추며 정해진 길을 천천히 돈다. 손전등 불빛 "
        "안이나 밝은 곳에 서 있으면 들킨다 — 불빛이 닿지 않는 어둠이나 사물함·환기구에 숨어라. 들키면 호루라기를 불어 경보를 "
        "울린다. 곤봉으로 내려치고(막을 수 있다), 어깨로 밀쳐 들이받는다(막을 수 없다). 가슴의 무전기가 약점이다.",
        level=145, max_hp=2600, defense=0.12, walk_speed=1.5, run_speed=5.4, turn_speed_deg=320, poise=70,
        stagger_duration=0.9, mass_kg=90, sight_range=26, sight_fov_deg=120, proximity_sense=2.6, hearing_mult=1.3,
        leash_radius=60,
        attacks=[
            atk("baton_strike", "곤봉 내려치기", STRIKE, max_range=2.5, windup=0.55, active_time=0.15, recovery=0.6,
                cooldown=1.5, damage=48, reach=2.4, hit_angle_deg=70, knockback=3),
            atk("shoulder_rush", "어깨 밀치기", LUNGE, parryable=False, min_range=2.5, max_range=6.5, windup=0.8,
                active_time=0.4, recovery=0.8, cooldown=4.5, damage=54, reach=1.6, hit_angle_deg=50, move_speed=12,
                knockback=7),
        ],
        xp_reward=38000, resonance_on_kill=12, ammo_drop_chance=0.45, heal_drop_chance=0.15,
        model_id="patrol_guard",
    ),
    dict(
        id="guard_dog", display_name="감시견", family="교도관", threat_tier=NORMAL, combat_role="빠른 추적·냄새",
        description="가시 박힌 목줄을 찬 검은 큰 개. 손전등은 없지만 코가 좋아 숨은 사람도 가까우면(6m) 냄새로 찾아내고 크게 짖어 "
        "경보를 울린다 — 사물함에 숨어도 개가 다가오면 들킨다. 아주 빨라서 달려 도망치기 어렵다. 물고(막을 수 있다, 피를 흘린다), "
        "덮친다(막을 수 없다). 목줄 바로 아래 목이 약점이다.",
        level=152, max_hp=2200, defense=0.06, walk_speed=2.2, run_speed=8.6, turn_speed_deg=520, poise=40,
        stagger_duration=0.9, mass_kg=55, sight_range=22, sight_fov_deg=200, proximity_sense=3.5, hearing_mult=1.6,
        leash_radius=60,
        attacks=[
            atk("dog_bite", "물어뜯기", STRIKE, max_range=2.0, windup=0.4, active_time=0.15, recovery=0.5,
                cooldown=1.2, damage=44, reach=2.0, hit_angle_deg=70, knockback=2, bleed_buildup=25),
            atk("dog_pounce", "덮치기", LUNGE, parryable=False, min_range=3.0, max_range=8.5, windup=0.8, active_time=0.45,
                recovery=0.7, cooldown=3.8, damage=52, reach=1.5, hit_angle_deg=60, move_speed=15, knockback=6),
        ],
        xp_reward=42000, resonance_on_kill=12, ammo_drop_chance=0.35, heal_drop_chance=0.1,
        model_id="guard_dog",
    ),
    dict(
        id="shock_guard", display_name="전기봉 교도관", family="교도관", threat_tier=NORMAL, combat_role="감전·기절",
        description="끝이 푸르게 지지직거리는 전기봉을 든 교도관. 어깨의 작은 등으로 앞을 비춘다. 전기봉으로 찌르면 감전이 쌓이고"
        "(막을 수 있다), 멀리서는 전선 달린 침을 쏜다(막을 수 없다, 감전). 감전이 다 차면 잠깐 몸이 굳으니 맞지 마라. "
        "허리의 푸른 배터리 통이 약점이다.",
        level=158, max_hp=2900, defense=0.12, walk_speed=1.5, run_speed=5.2, turn_speed_deg=320, poise=70,
        stagger_duration=0.9, mass_kg=85, sight_range=26, sight_fov_deg=120, proximity_sense=2.6, hearing_mult=1.3,
        leash_radius=60,
        attacks=[
            atk("shock_jab", "전기봉 찌르기", STRIKE, max_range=2.6, windup=0.55, active_time=0.15, recovery=0.6,
                cooldown=1.6, damage=50, reach=2.5, hit_angle_deg=60, knockback=2, shock_buildup=55),
            atk("taser_dart", "전선 침 쏘기", PROJECTILE, parryable=False, min_range=4.0, max_range=18.0, windup=0.85,
                active_time=0.1, recovery=0.7, cooldown=4.0, damage=45, projectile_speed=32, projectile_gravity=2,
                projectile_blast_radius=0.6, knockback=1, shock_buildup=45, token_group=TOKEN_RANGED),
        ],
        xp_reward=46000, resonance_on_kill=13, ammo_drop_chance=0.45, heal_drop_chance=0.15,
        model_id="shock_guard",
    ),
    dict(
        id="shield_guard", display_name="방패 교도관", family="교도관", threat_tier=NORMAL, combat_role="정면 방패·돌진",
        description="안면 가리개 헬멧을 쓰고 몸을 다 가리는 진압 방패를 든 덩치 큰 교도관. 앞에서 쏘거나 베면 방패가 거의 다 막는다"
        "(방패는 깨지지 않는다) — 옆이나 뒤로 돌아가라. 방패로 후려치고(막을 수 있다), 방패를 앞세워 곧게 들이받는다(막을 수 없다, "
        "벽에 부딪히면 잠깐 휘청인다). 등의 무전기 배낭이 약점이다. 느리다.",
        level=165, max_hp=3600, defense=0.2, walk_speed=1.3, run_speed=4.6, turn_speed_deg=200, poise=220,
        stagger_duration=1.0, mass_kg=120, sight_range=26, sight_fov_deg=110, proximity_sense=2.6, hearing_mult=1.2,
        leash_radius=60,
        attacks=[
            atk("shield_bash", "방패 후려치기", STRIKE, max_range=2.6, windup=0.6, active_time=0.18, recovery=0.7,
                cooldown=1.8, damage=55, reach=2.5, hit_angle_deg=80, knockback=6),
            atk("shield_charge", "방패 돌진", CHARGE, parryable=False, min_range=4.0, max_range=14.0, windup=1.0,
                active_time=1.0, recovery=0.8, cooldown=5.5, damage=62, reach=1.8, hit_angle_deg=60, move_speed=12,
                knockback=9, wall_stun=2.2),
        ],
        xp_reward=52000, resonance_on_kill=14, ammo_drop_chance=0.5, heal_drop_chance=0.15,
        model_id="shield_guard",
    ),
    dict(
        id="tower_gunner", display_name="감시탑 사수", family="교도관", threat_tier=NORMAL, combat_role="탐조등·저격",
        description="마당 감시탑 위에서 탐조등을 돌리는 사수. 탐조등의 둥근 빛이 마당 바닥을 천천히 훑는다 — 빛에 걸리면 경보가 "
        "울리고 사수가 긴 소총으로 겨눈다(붉은 조준선이 보인 뒤 쏜다, 막을 수 없다 — 담이나 건물 뒤로 숨어라). 탑에서 내려오지 않는다. "
        "목에 건 쌍안경 둘레가 약점이다.",
        level=170, max_hp=3000, defense=0.1, walk_speed=0.0, run_speed=0.0, turn_speed_deg=160, poise=90,
        stagger_duration=0.8, mass_kg=85, sight_range=70, sight_fov_deg=140, proximity_sense=3.0, hearing_mult=0.6,
        leash_radius=80,
        attacks=[
            atk("tower_shot", "탑 위 저격", SHOT, parryable=False, min_range=0.0, max_range=70.0, windup=1.3, active_time=0.1,
                recovery=0.9, cooldown=2.6, damage=60, knockback=3, token_group=TOKEN_RANGED),
        ],
        xp_reward=56000, resonance_on_kill=14, ammo_drop_chance=0.8, heal_drop_chance=0.2,
        model_id="tower_gunner",
    ),
    dict(
        id="head_jailer", display_name="열쇠 든 간수장", family="교도관", threat_tier=ELITE, combat_role="정예·지름길 열쇠",
        description="긴 외투를 입은 커다란 간수장. 허리에 감옥 문 열쇠를 줄줄이 꿴 열쇠꾸러미를 찼다(약점 — 짤랑거리는 소리로 "
        "가까이 온 것을 안다). 쇠몽둥이로 크게 내려찍고(막을 수 없다, 둘레를 친다), 휘두르고(막을 수 있다), 곧게 들이받는다"
        "(막을 수 없다). 쓰러뜨리면 열쇠꾸러미가 떨어진다 — 죄수 은신처와 작업장 사이의 잠긴 철문(지름길)이 열린다.",
        level=180, max_hp=9800, defense=0.18, walk_speed=1.4, run_speed=4.8, turn_speed_deg=220, poise=300,
        stagger_duration=1.1, mass_kg=150, sight_range=28, sight_fov_deg=120, proximity_sense=2.8, hearing_mult=1.2,
        leash_radius=60,
        attacks=[
            atk("club_slam", "쇠몽둥이 내려찍기", STRIKE, parryable=False, max_range=3.4, windup=1.0, active_time=0.2,
                recovery=1.0, cooldown=4.0, damage=80, reach=3.4, hit_angle_deg=140, knockback=9),
            atk("keys_swing", "쇠몽둥이 휘두르기", STRIKE, max_range=3.0, windup=0.6, active_time=0.18, recovery=0.7,
                cooldown=1.8, damage=62, reach=3.0, hit_angle_deg=110, knockback=5),
            atk("jailer_rush", "간수장 돌진", CHARGE, parryable=False, min_range=4.0, max_range=14.0, windup=1.0,
                active_time=1.0, recovery=0.9, cooldown=6.0, damage=70, reach=2.0, hit_angle_deg=60, move_speed=12,
                knockback=10, wall_stun=2.4),
        ],
        xp_reward=110000, resonance_on_kill=30, ammo_drop_chance=1.0, heal_drop_chance=0.5,
        model_id="head_jailer",
    ),
    # --- 보스(정문 앞 광장 WardenArena) ---
    # 이름 「교도관 대표」는 사장님 말 그대로 임시. 레벨·체력·공격력은 본부장 기본값(사장님이 정하시면 여기만 바꾼다).
    dict(
        id="warden_chief", display_name="교도관 대표", family="교도관", threat_tier=BOSS, combat_role="보스·쫓는 사람",
        description="감옥의 모든 교도관을 거느리는 대표(키 2.6m). 금빛 띠를 두른 챙 모자와 긴 검은 외투, 오른손에 감은 쇠사슬과 수갑. "
        "정문 앞 광장에서 탈옥하려는 사람을 기다린다. 쇠사슬을 휘두르고, 수갑 달린 사슬을 던져 끌어당긴다(막을 수 없다 — 던지는 "
        "것이 보이면 옆으로 비켜라). 곧게 돌진하고(막을 수 없다), 호루라기를 불어 교도관을 부르고(남은 교도관이 있는 동안에도 때릴 수 "
        "있다), 어깨의 탐조등으로 광장을 비춘다 — 빛에 걸리면 수갑이 날아온다. 가슴의 금빛 호루라기가 약점이다. 광장에 들어서면 "
        "철문이 잠기고, 광장 밖에서 한 공격은 닿지 않는다.",
        level=190, max_hp=500000, defense=0.2, walk_speed=2.0, run_speed=5.2, turn_speed_deg=160, poise=900,
        stagger_duration=1.2, mass_kg=400, sight_range=70, sight_fov_deg=360, proximity_sense=12.0, hearing_mult=1.0,
        leash_radius=80, boss_status_rules=True,
        attacks=[
            atk("chain_lash", "쇠사슬 휘두르기", STRIKE, max_range=4.4, windup=0.75, active_time=0.2, recovery=0.8,
                cooldown=2.0, damage=350, reach=4.4, hit_angle_deg=120, knockback=6),
            atk("cuff_throw", "수갑 던져 끌어당기기", SPECIAL, parryable=False, min_range=5.0, max_range=24.0, windup=0.9,
                active_time=0.3, recovery=0.9, cooldown=6.0, damage=380, token_group=TOKEN_NONE),
            atk("warden_charge", "대표 돌진", CHARGE, parryable=False, min_range=4.0, max_range=16.0, windup=1.0,
                active_time=1.0, recovery=0.9, cooldown=5.0, damage=500, reach=2.2, hit_angle_deg=60, move_speed=14,
                knockback=11),
            atk("whistle_call", "호루라기", SPECIAL, parryable=False, min_range=0.0, max_range=70.0, windup=1.0,
                active_time=0.3, recovery=0.6, cooldown=22.0, damage=0, weight=0.8, token_group=TOKEN_NONE),
            # 전조 0.8 → 1.1초(수석, 2026-12): 광장 기둥(엄폐물)을 없앤 만큼 빛 자리를 미리 보고 달아날 틈을 조금 더 준다.
            atk("searchlight", "탐조등 비추기", SPECIAL, parryable=False, min_range=0.0, max_range=40.0, windup=1.1,
                active_time=2.6, recovery=0.6, cooldown=12.0, damage=420, weight=0.8, token_group=TOKEN_NONE),
        ],
        xp_reward=420000, resonance_on_kill=90, ammo_drop_chance=1.0, heal_drop_chance=1.0,
        model_id="warden_chief",
    ),
]
