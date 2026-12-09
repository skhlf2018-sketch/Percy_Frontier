"""5지역 파레고(블록 장난감 세상)의 몬스터 데이터 표. tools/gen_enemy_data.py가 불러 SPECIES에 더한다.

적은 모두 여러 블록을 조립해 만든 몬스터다(사장님 결정): 조립 병정, 꼬마 블록이, 합체 블록 거인(정예, 꼬마 블록이가 합체해야만
나온다), 블록 투척꾼, 블록 멍멍이, 태엽 블록새, 흔들 블록탑(강화), 희귀 「무지개 블록 용」, 보스 「거대 렉오」(사장님이 지은 이름).
레벨대는 챕터가 올라갈수록 높다(사장님 결정): Lv 75~98, 보스 「거대 렉오」는 Lv 109(4지역 보스 「파멸된 로봇」 Lv 80보다 높다).
경험치는 예전(Lv 27~33 때) 값의 62배(레벨 곡선에 맞춤, 몬스터_카탈로그.md 「레벨과 경험치」).

블록이라 피가 없고 독이 듣지 않는다(출혈·독 0). 플라스틱이라 불에 약하고(녹는다, 화상 ×1.4) 전기는 잘 통하지 않는다(감전 ×0.6).

체력은 등급 피해 배수(일반 ×1 · 전설 ×3 · 유니크 ×6 · 울트라 ×8.5, ItemRarity)를 생각해 정했다: 여기 오는 플레이어는 4지역 보스의
「파멸의 레일건」(유니크 저격총 한 발 510)과 「멈춘 심장의 칼날」(울트라 도검 약공격 204 · 강공격 510), 앞 보스들의 유니크 무기
(「수수께끼의 눈」 볼트 소총 276)를 들고 온다. 일반 몬스터는 레일건으로 몸통 2~4방(볼트 소총 4~7발), 떼로 오는 꼬마 블록이는
레일건 한두 방. 강화·정예·희귀는 그 몇 배이고, 약점을 맞히면 훨씬 빨리 끝난다.
"""
from __future__ import annotations

# 위협 등급(EnemyData.ThreatTier)
NORMAL, ENHANCED, RARE, ELITE, BOSS = range(5)
# 공격 종류(EnemyAttackData.Kind)
STRIKE, LUNGE, CHARGE, PROJECTILE, SHOT, SPECIAL = range(6)
# 공격권 그룹(EnemyAttackData.TokenGroup)
TOKEN_NONE, TOKEN_MELEE, TOKEN_RANGED = range(3)

# 블록 공통 상태이상 저항: 피가 없고(출혈 0) 독이 듣지 않는다(독 0). 플라스틱이라 불에 약하고 전기는 잘 통하지 않는다.
BRICK = dict(bleed_mult=0.0, poison_mult=0.0, burn_mult=1.4, shock_mult=0.6)


def atk(aid: str, name: str, kind: int, **kw) -> dict:
    d = {"id": aid, "display_name": name, "kind": kind}
    d.update(kw)
    return d


SPECIES: list[dict] = [
    dict(
        id="brick_soldier", display_name="조립 병정", family="블록 병정", threat_tier=NORMAL, combat_role="근접·되살아남",
        description="빨간 블록 몸통에 노란 블록 머리, 뾰족 투구를 쓴 블록 병정. 긴 블록 창으로 찌르고(막을 수 있다), 창을 크게 "
        "휘두른다(막을 수 없다). 크게 다치면 와르르 블록이 흩어져 바닥에 쌓이는데, 3초 뒤 다시 조립해 일어난다(체력이 조금 찬다). "
        "흩어진 동안에는 블록 더미 가운데 노랗게 빛나는 「조립 핵」만 맞는다 — 그때 핵을 부수면 다시는 일어나지 못한다. "
        "투구 꼭대기의 돌기가 약점이다. 블록이라 피를 흘리지 않고 독이 듣지 않으며, 플라스틱이라 불에 약하다.",
        level=82, max_hp=1500, defense=0.12, walk_speed=2.2, run_speed=5.2, turn_speed_deg=380, poise=45,
        stagger_duration=0.9, mass_kg=120, sight_range=28, sight_fov_deg=150, proximity_sense=4.0, hearing_mult=1.0,
        leash_radius=40, pack_alert_radius=16,
        attacks=[
            atk("spear_thrust", "블록 창 찌르기", STRIKE, max_range=2.7, windup=0.55, active_time=0.15, recovery=0.6,
                cooldown=1.6, damage=24, reach=2.6, hit_angle_deg=60, knockback=3),
            atk("spear_sweep", "창 크게 휘두르기", STRIKE, parryable=False, max_range=2.9, windup=0.85, active_time=0.2,
                recovery=0.8, cooldown=4.0, damage=28, reach=2.9, hit_angle_deg=170, knockback=6),
        ],
        **BRICK, xp_reward=11800, resonance_on_kill=8, ammo_drop_chance=0.4, heal_drop_chance=0.1,
        model_id="brick_soldier",
    ),
    dict(
        id="brick_bit", display_name="꼬마 블록이", family="꼬마 블록", threat_tier=NORMAL, combat_role="떼·합체",
        description="2×2 블록에 동그란 눈 두 개가 달린 꼬마. 넷다섯이 떼로 깡충깡충 뛰어다니며 몸통 박치기를 한다(막을 수 있다). "
        "싸움이 길어지면 셋 넘게 모인 꼬마 블록이들이 한데 뛰어올라 「합체!」 — 커다란 「합체 블록 거인」이 된다. "
        "합체하기 전에 하나라도 더 쓰러뜨려라. 머리 위의 반짝이는 돌기가 약점이다.",
        level=75, max_hp=650, defense=0.08, walk_speed=2.6, run_speed=6.6, turn_speed_deg=520, poise=22,
        stagger_duration=0.8, mass_kg=30, sight_range=24, sight_fov_deg=200, proximity_sense=4.5, hearing_mult=1.2,
        leash_radius=40, pack_alert_radius=14,
        attacks=[
            atk("hop_bump", "깡충 박치기", LUNGE, min_range=1.5, max_range=5.5, windup=0.5, active_time=0.4, recovery=0.6,
                cooldown=2.0, damage=16, reach=1.2, hit_angle_deg=70, move_speed=11, knockback=3),
            # 합체: 무리가 스스로 고른다(무작위로 고르지 않는다, BrickBit.try_merge).
            atk("merge", "합체!", SPECIAL, parryable=False, min_range=0.0, max_range=40.0, windup=1.0, active_time=0.5,
                recovery=0.2, cooldown=99.0, weight=0.0, token_group=TOKEN_NONE),
        ],
        **BRICK, xp_reward=6820, resonance_on_kill=5, ammo_drop_chance=0.3, heal_drop_chance=0.06,
        model_id="brick_bit",
    ),
    dict(
        id="brick_titan", display_name="합체 블록 거인", family="꼬마 블록", threat_tier=ELITE, combat_role="근접·소환",
        description="꼬마 블록이들이 합체해 생긴 거인(키 3.2m). 들판에 혼자 서 있는 일은 없고, 꼬마 블록이가 합체해야만 나타난다. "
        "블록 주먹(막을 수 있다), 쿵 내려찍기(둘레를 친다 — 막을 수 없다), 그리고 제 몸의 꼬마 블록이를 떼어 던진다(떨어진 자리에서 "
        "꼬마 블록이가 깨어난다). 등에 무지개빛 「합체 이음새」가 약점이다 — 옆이나 뒤로 돌아가라.",
        level=93, max_hp=6000, defense=0.2, walk_speed=1.8, run_speed=4.2, turn_speed_deg=150, poise=230,
        stagger_duration=1.2, mass_kg=1600, sight_range=30, sight_fov_deg=160, proximity_sense=5.0, hearing_mult=0.8,
        leash_radius=45,
        attacks=[
            atk("titan_punch", "블록 주먹", STRIKE, max_range=3.4, windup=0.7, active_time=0.2, recovery=0.8, cooldown=2.0,
                damage=30, reach=3.2, hit_angle_deg=100, knockback=6),
            atk("titan_slam", "쿵 내려찍기", STRIKE, parryable=False, max_range=4.6, windup=1.2, active_time=0.25,
                recovery=1.2, cooldown=4.5, damage=40, reach=4.6, hit_angle_deg=360, knockback=10),
            atk("bit_toss", "꼬마 블록 던지기", PROJECTILE, parryable=False, min_range=6.0, max_range=24.0, windup=1.0,
                active_time=0.1, recovery=0.8, cooldown=7.0, damage=18, projectile_speed=14, projectile_gravity=10,
                projectile_blast_radius=2.2, knockback=5, token_group=TOKEN_RANGED),
        ],
        **BRICK, xp_reward=39700, resonance_on_kill=20, ammo_drop_chance=0.9, heal_drop_chance=0.35,
        model_id="brick_titan",
    ),
    dict(
        id="brick_thrower", display_name="블록 투척꾼", family="블록 병정", threat_tier=NORMAL, combat_role="사격·덫",
        description="등에 블록이 가득 든 가방을 멘 땅딸막한 블록 인형. 가까이 오면 뒤로 물러나며 작은 블록 세 개를 부채꼴로 던진다. "
        "던진 블록은 땅에 떨어진 채 한동안 남는데, 밟으면 「아야!」 — 아프고 잠깐 발이 굼떠진다(밟으면 블록이 부서진다). "
        "곁에 붙으면 블록 가방을 휘두른다(막을 수 있다). 등의 블록 가방이 약점이다.",
        level=80, max_hp=1200, defense=0.08, walk_speed=2.2, run_speed=5.0, turn_speed_deg=360, poise=30,
        stagger_duration=1.0, mass_kg=70, sight_range=32, sight_fov_deg=150, proximity_sense=4.0, hearing_mult=1.1,
        leash_radius=45, pack_alert_radius=18,
        attacks=[
            atk("brick_volley", "블록 세 개 던지기", PROJECTILE, parryable=False, min_range=4.0, max_range=20.0, windup=0.8,
                active_time=0.1, recovery=0.7, cooldown=3.2, damage=14, projectile_speed=15, projectile_gravity=12,
                projectile_blast_radius=1.4, knockback=2, token_group=TOKEN_RANGED),
            atk("bag_swing", "블록 가방 휘두르기", STRIKE, max_range=2.2, windup=0.6, active_time=0.18, recovery=0.7,
                cooldown=2.0, damage=20, reach=2.1, hit_angle_deg=100, knockback=5),
        ],
        **BRICK, xp_reward=10500, resonance_on_kill=7, ammo_drop_chance=0.5, heal_drop_chance=0.1,
        model_id="brick_thrower",
    ),
    dict(
        id="brick_hound", display_name="블록 멍멍이", family="블록 짐승", threat_tier=NORMAL, combat_role="떼·돌진",
        description="네 다리와 네모난 주둥이, 꼬리 끝에 하얀 돌기를 단 블록 강아지. 셋이 떼로 다니며 블록 물기(막을 수 있다)를 하고, "
        "몸을 동그랗게 말아 데굴데굴 굴러 돌진한다(막을 수 없다 — 나무·바위에 부딪히면 블록이 흐트러져 한참 어지러워한다). "
        "꼬리 끝 돌기가 약점이다.",
        level=77, max_hp=1050, defense=0.1, walk_speed=2.6, run_speed=7.6, turn_speed_deg=460, poise=32,
        stagger_duration=0.9, mass_kg=60, sight_range=30, sight_fov_deg=160, proximity_sense=4.0, hearing_mult=1.2,
        leash_radius=45, pack_alert_radius=20,
        attacks=[
            atk("brick_bite", "블록 물기", STRIKE, max_range=2.0, windup=0.45, active_time=0.15, recovery=0.55, cooldown=1.4,
                damage=18, reach=1.8, hit_angle_deg=80, knockback=2),
            atk("roll_charge", "데굴데굴 돌진", CHARGE, parryable=False, min_range=4.0, max_range=14.0, windup=0.9,
                active_time=1.0, recovery=0.8, cooldown=4.5, damage=24, reach=1.3, hit_angle_deg=60, move_speed=13,
                knockback=7, wall_stun=2.2),
        ],
        **BRICK, xp_reward=9300, resonance_on_kill=6, ammo_drop_chance=0.35, heal_drop_chance=0.08,
        model_id="brick_hound",
    ),
    dict(
        id="brick_bird", display_name="태엽 블록새", family="블록 새", threat_tier=NORMAL, combat_role="공중·폭격",
        description="노란 판 날개와 주황 부리의 블록 새. 등에 꽂힌 태엽 열쇠가 끼리릭 돌아가는 동안 하늘을 맴돌며 머리 위에서 "
        "블록을 떨어뜨리고, 틈이 보이면 내리꽂혀 쫀다(막을 수 있다). 태엽이 다 풀리면(한참 날면) 땅에 내려앉아 열쇠를 다시 감는다 "
        "— 그동안은 날지도 공격하지도 못한다. 등의 태엽 열쇠가 약점이다.",
        level=84, max_hp=850, defense=0.05, walk_speed=3.0, run_speed=7.6, turn_speed_deg=480, poise=20,
        stagger_duration=0.8, mass_kg=10, sight_range=40, sight_fov_deg=360, proximity_sense=6.0, hearing_mult=1.2,
        leash_radius=45, pack_alert_radius=20,
        attacks=[
            atk("peck_dive", "내리꽂혀 쪼기", LUNGE, min_range=2.0, max_range=7.0, windup=0.6, active_time=0.5,
                recovery=0.8, cooldown=2.6, damage=20, reach=1.4, hit_angle_deg=80, move_speed=13, knockback=3),
            atk("brick_drop", "블록 떨어뜨리기", PROJECTILE, parryable=False, min_range=2.0, max_range=18.0, windup=0.8,
                active_time=0.1, recovery=0.6, cooldown=4.0, damage=22, projectile_speed=8, projectile_gravity=16,
                projectile_blast_radius=2.0, token_group=TOKEN_RANGED),
        ],
        **BRICK, xp_reward=9920, resonance_on_kill=6, ammo_drop_chance=0.35, heal_drop_chance=0.06,
        model_id="brick_bird",
    ),
    dict(
        id="brick_tower", display_name="흔들 블록탑", family="블록 탑", threat_tier=ENHANCED, combat_role="매복·덫",
        description="무지개 탑 언덕의 알록달록한 블록 탑과 똑같이 생겼다(이름표도 없다). 가까이 오면 흔들흔들하다가 앞으로 와르르 "
        "넘어진다(앞으로 길게 — 막을 수 없다, 옆으로 비켜라). 넘어진 뒤에는 블록이 굴러와 4초 동안 다시 쌓이는데, 그동안 하얀 "
        "「주춧돌 블록」(약점)이 드러난다. 멀리 있으면 꼭대기 블록을 던진다. 움직이지 못한다.",
        level=89, max_hp=2600, defense=0.15, walk_speed=0.0, run_speed=0.0, turn_speed_deg=90, poise=140,
        stagger_duration=0.8, mass_kg=500, sight_range=30, sight_fov_deg=360, proximity_sense=3.0, hearing_mult=0.8,
        leash_radius=20,
        attacks=[
            atk("topple", "와르르 넘어지기", SPECIAL, parryable=False, min_range=0.0, max_range=8.5, windup=1.3,
                active_time=0.4, recovery=0.2, cooldown=6.0, damage=38, knockback=9, token_group=TOKEN_NONE),
            atk("top_toss", "꼭대기 블록 던지기", PROJECTILE, parryable=False, min_range=7.0, max_range=24.0, windup=0.9,
                active_time=0.1, recovery=0.6, cooldown=3.0, damage=16, projectile_speed=16, projectile_gravity=9,
                projectile_blast_radius=1.6, token_group=TOKEN_RANGED),
        ],
        **BRICK, xp_reward=19800, resonance_on_kill=12, ammo_drop_chance=0.6, heal_drop_chance=0.15,
        model_id="brick_tower",
    ),
    dict(
        id="rainbow_dragon", display_name="무지개 블록 용", family="블록 용", threat_tier=RARE, combat_role="사격·근접",
        description="일곱 빛깔 블록으로 쌓은 네 발 용(몸길이 6m). 낮에만 파란 판 호수 둘레에 나타난다. 숨을 들이쉬어 가슴을 부풀린 뒤 "
        "무지개 블록 다섯 개를 부채꼴로 뿜고(막을 수 없다), 덥석 물기(막을 수 있다), 꼬리를 한 바퀴 휘둘러 둘레를 친다(막을 수 없다). "
        "숨을 들이쉬는 동안과 뿜은 직후에만 가슴의 「무지개 블록」(약점)이 반짝이며 드러난다. 처음 쓰러뜨리면 「무지개 블록 도끼」를 "
        "반드시 떨어뜨린다.",
        level=98, max_hp=5600, defense=0.15, walk_speed=2.4, run_speed=6.0, turn_speed_deg=150, poise=200,
        stagger_duration=1.1, mass_kg=1400, sight_range=36, sight_fov_deg=220, proximity_sense=6.0, hearing_mult=1.1,
        leash_radius=60,
        attacks=[
            atk("rainbow_breath", "무지개 블록 숨결", PROJECTILE, parryable=False, min_range=4.0, max_range=22.0, windup=1.2,
                active_time=0.1, recovery=0.9, cooldown=5.0, damage=18, projectile_speed=18, projectile_gravity=4,
                projectile_blast_radius=1.6, knockback=3, token_group=TOKEN_RANGED),
            atk("dragon_bite", "덥석 물기", STRIKE, max_range=3.4, windup=0.7, active_time=0.2, recovery=0.8, cooldown=2.0,
                damage=30, reach=3.2, hit_angle_deg=80, knockback=5),
            atk("tail_spin", "꼬리 한 바퀴", STRIKE, parryable=False, max_range=5.4, windup=0.9, active_time=0.3,
                recovery=1.0, cooldown=5.0, damage=26, reach=5.6, hit_angle_deg=360, knockback=8),
        ],
        **BRICK, xp_reward=47100, resonance_on_kill=26, ammo_drop_chance=1.0, heal_drop_chance=0.5,
        model_id="rainbow_dragon", appears="day",
    ),
    # --- 보스(사장님이 지은 이름 「거대 렉오」) ---
    # 레벨은 4지역 보스 「파멸된 로봇」(Lv 80)보다 높게, 이 지역 몬스터(Lv 75~98)보다도 높게 Lv 109.
    # 체력은 파멸된 로봇(9000)을 예전 레벨 차이(Lv 26 → 33, ×1.08^7 ≈ 1.71)만큼 올린 정도(16000). 사장님 결정(2026-12)으로 38000. 여기 오는 플레이어의 유니크 레일건
    # (510)으로 몸통 30발 남짓, 약점(×2.2~2.8)을 노리면 그 절반쯤. 맞을 때마다 블록이 떨어져 꼬마 블록이가 깨어난다(GiantReko).
    dict(
        id="giant_reko", display_name="거대 렉오", family="블록 거인", threat_tier=BOSS, combat_role="보스·블록 조각",
        description="블록성 안뜰 왕좌에 무너진 블록 더미처럼 앉아 있는 거인(키 8.5m). 셀 수 없이 많은 블록이 맞물려 몸을 이룬다. "
        "맞을 때마다 몸을 덮은 알록달록한 블록이 떨어져 나가고(체력이 깎일수록 몸의 블록이 눈에 띄게 줄어든다), 떨어진 블록은 "
        "땅에서 「꼬마 블록이」로 깨어난다 — 한꺼번에 여섯까지이고, 그보다 많으면 떨어진 블록은 부서진다. "
        "블록 주먹(막을 수 있다), 쿵쿵 발 구르기(둘레의 땅을 친다 — 뛰어오르면 피한다), 팔 휩쓸기(막을 수 없다), 블록 대포(세 발). "
        "2단계(체력 65% 미만)에는 가슴 블록이 와르르 떨어져 무지개빛 「핵 블록」(큰 약점)이 드러나고, 하늘에서 블록 비가 내린다. "
        "3단계(30% 미만)에는 모든 전조가 짧아진다. 머리 꼭대기의 큰 돌기도 약점이다. 한 방에 다음 단계를 건너뛰지 못한다. "
        "성 안뜰에 들어서면 성문이 블록 창살로 잠겨 밖의 몬스터가 들어오지 못하고, 안뜰에 있던 몬스터는 싸움이 시작되자마자 사라진다. "
        "성 밖에서 쏜 공격은 닿지 않는다.",
        level=109, max_hp=100500, defense=0.18, walk_speed=1.8, run_speed=3.6, turn_speed_deg=80, poise=900,
        stagger_duration=1.4, mass_kg=12000, sight_range=70, sight_fov_deg=360, proximity_sense=12.0, hearing_mult=1.0,
        leash_radius=80, boss_status_rules=True,
        attacks=[
            atk("giant_punch", "블록 주먹", STRIKE, max_range=6.2, windup=0.95, active_time=0.2, recovery=1.0, cooldown=2.2,
                damage=300, reach=6.2, hit_angle_deg=70, knockback=8),
            atk("giant_stomp", "쿵쿵 발 구르기", SPECIAL, parryable=False, min_range=0.0, max_range=9.0, windup=1.3,
                active_time=0.3, recovery=1.2, cooldown=6.5, damage=280, knockback=10, token_group=TOKEN_NONE),
            atk("arm_sweep", "팔 휩쓸기", STRIKE, parryable=False, max_range=7.6, windup=1.15, active_time=0.3, recovery=1.1,
                cooldown=5.0, damage=350, reach=7.6, hit_angle_deg=160, knockback=12),
            atk("brick_cannon", "블록 대포", PROJECTILE, parryable=False, min_range=8.0, max_range=44.0, windup=1.1,
                active_time=0.1, recovery=0.9, cooldown=4.5, damage=200, projectile_speed=24, projectile_gravity=9,
                projectile_blast_radius=2.6, knockback=6, token_group=TOKEN_RANGED),
            atk("brick_rain", "블록 비", SPECIAL, parryable=False, min_range=0.0, max_range=44.0, windup=1.2,
                active_time=0.2, recovery=1.0, cooldown=11.0, damage=230, knockback=6, token_group=TOKEN_NONE),
            atk("roar", "포효", SPECIAL, parryable=False, min_range=0.0, max_range=80.0, windup=1.2, active_time=0.8,
                recovery=0.5, cooldown=99.0, weight=0.0, token_group=TOKEN_NONE),
        ],
        bleed_mult=0.0, poison_mult=0.0, burn_mult=1.0, chill_mult=0.6, shock_mult=0.6, xp_reward=198400,
        resonance_on_kill=70, ammo_drop_chance=1.0, heal_drop_chance=1.0, model_id="giant_reko",
    ),
]
