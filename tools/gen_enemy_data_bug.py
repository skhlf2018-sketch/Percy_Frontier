"""8지역 「에#$이21^티*&!야」의 몬스터 데이터 표. tools/gen_enemy_data.py가 불러 SPECIES에 더한다.

사장님 결정: 고장 난 게임처럼 생긴 세상. 몬스터는 그림이 안 입혀진 회색 몬스터와 이름이 깨진 몬스터.
보스 「오류」(이름 임시)는 체력바가 거짓말을 하고 플레이어의 버튼(총 쏘기·정조준·가방 열기만)을 훔쳐 간다.
레벨은 본부장 임시값(몬스터 Lv 185~215, 보스 Lv 230 — 사장님 확인 필요, 정하시면 여기 한 곳만 바꾸고 다시 만든다).
사장님 결정(이 지역만): 모든 몬스터 체력 2배(보스도), 몬스터 공격력 2배(보스는 아님), 보스 공격력 1.5배.
  아래 표의 숫자는 앞 챕터 곡선으로 잡은 값(보스는 본부장 임시값 체력 700,000 · 공격력 400~600)이고, 맨 끝에서
  HP_MULT·MONSTER_DMG_MULT·BOSS_DMG_MULT를 곱한다 → 보스 체력 1,400,000 · 공격력 600~900. 다른 지역 숫자는 그대로다.
보스 이름은 BOSS_NAME 한 곳에서 바꾼다(게임 안 글자는 모두 이 데이터의 이름을 읽는다).
경험치: 세비(×117)에서 지역 가운데 레벨이 오른 만큼(Lv 163 → 200, ×1.23) 올린 지역 배수 ×144(RegionDB.XP_SCALE)에 맞췄다.
체력: 세비 일반 평균 약 2,900의 1.2배쯤(약 3,300). 정예·희귀는 그 몇 배. 피해는 레벨 비율의 0.75제곱(×1.17)만큼.
종마다 실루엣(모델)·패턴(공격과 고장 장치)·약점이 서로 다르다(§14.1~14.2): 색만 회색으로 바꾼 것이 아니라
"그림이 안 입혀진" 모습이 이 세상의 모습이고, 저마다 고장(프레임 건너뛰기·T자 자세·텍스처 없음·복제·렉·저화질·와이어프레임)이 다르다.
"""
from __future__ import annotations

NORMAL, ENHANCED, RARE, ELITE, BOSS = range(5)
STRIKE, LUNGE, CHARGE, PROJECTILE, SHOT, SPECIAL = range(6)
TOKEN_NONE, TOKEN_MELEE, TOKEN_RANGED = range(3)

## 보스 이름(임시). 여기만 바꾸고 python3 tools/gen_enemy_data.py로 다시 만든다.
BOSS_NAME = "오류"


def atk(aid: str, name: str, kind: int, **kw) -> dict:
    d = {"id": aid, "display_name": name, "kind": kind}
    d.update(kw)
    return d


SPECIES: list[dict] = [
    dict(
        id="grey_wolf", display_name="회색 늑#대", family="버그", threat_tier=NORMAL, combat_role="프레임 건너뛰기·무리",
        description="그림이 안 입혀진 회색 늑대. 셋이 무리 지어 다닌다. 쫓아오다가 가끔 프레임을 건너뛰듯 몇 걸음을 한 번에 "
        "건너뛴다 — 건너뛰기 전에 몸이 멈칫하고, 건너뛴 자리에는 회색 잔상이 잠깐 남는다. 물고(막을 수 있다), 곧게 뛰어든다"
        "(막을 수 없다). 머리와 몸이 붙은 목의 이음매가 약점이다.",
        level=185, max_hp=3000, defense=0.08, walk_speed=2.2, run_speed=8.2, turn_speed_deg=480, poise=50,
        stagger_duration=0.9, mass_kg=60, sight_range=24, sight_fov_deg=200, proximity_sense=3.5, hearing_mult=1.4,
        leash_radius=60, pack_alert_radius=20,
        attacks=[
            atk("grey_bite", "회색 물기", STRIKE, max_range=2.0, windup=0.45, active_time=0.15, recovery=0.5,
                cooldown=1.3, damage=54, reach=2.0, hit_angle_deg=70, knockback=2),
            atk("skip_lunge", "건너뛰어 덮치기", LUNGE, parryable=False, min_range=3.0, max_range=8.0, windup=0.85,
                active_time=0.45, recovery=0.7, cooldown=4.0, damage=66, reach=1.5, hit_angle_deg=60, move_speed=15,
                knockback=6),
        ],
        xp_reward=48000, resonance_on_kill=13, ammo_drop_chance=0.4, heal_drop_chance=0.12,
        model_id="grey_wolf",
    ),
    dict(
        id="tpose_dummy", display_name="T자 사람_기본자세", family="버그", threat_tier=NORMAL, combat_role="T자 회전·미끄러지기",
        description="두 팔을 쫙 편 T자 자세로 굳은 회색 사람. 걷지 않고 발을 붙인 채 미끄러져 다닌다. 편 팔 그대로 빙글 돌며 "
        "둘레를 다 친다(막을 수 없다 — 돌기 전에 몸을 낮춘다, 뒤에 있어도 맞는다), 팔로 후려치고(막을 수 있다), 그대로 곧게 "
        "미끄러져 들이받는다(막을 수 없다, 벽에 부딪히면 잠깐 휘청인다). 머리와 몸 사이 회색 틈(목 이음매)이 약점이다.",
        level=190, max_hp=3500, defense=0.12, walk_speed=1.4, run_speed=5.0, turn_speed_deg=260, poise=90,
        stagger_duration=0.9, mass_kg=90, sight_range=26, sight_fov_deg=140, proximity_sense=2.6, hearing_mult=1.2,
        leash_radius=60,
        attacks=[
            atk("arm_slap", "편 팔 후려치기", STRIKE, max_range=2.4, windup=0.55, active_time=0.15, recovery=0.6,
                cooldown=1.6, damage=58, reach=2.4, hit_angle_deg=80, knockback=3),
            atk("tpose_spin", "T자 회전", STRIKE, parryable=False, max_range=2.6, windup=0.9, active_time=0.6,
                recovery=0.8, cooldown=3.5, damage=70, reach=2.6, hit_angle_deg=360, knockback=6),
            atk("slide_ram", "미끄러져 들이받기", CHARGE, parryable=False, min_range=4.0, max_range=12.0, windup=1.0,
                active_time=0.9, recovery=0.8, cooldown=5.0, damage=76, reach=1.6, hit_angle_deg=60, move_speed=12,
                knockback=8, wall_stun=1.5),
        ],
        xp_reward=52000, resonance_on_kill=13, ammo_drop_chance=0.45, heal_drop_chance=0.15,
        model_id="tpose_dummy",
    ),
    dict(
        id="missing_cube", display_name="텍스처 없음", family="버그", threat_tier=NORMAL, combat_role="떠 있는 상자·원거리",
        description="그림이 빠져 분홍·검정 체크무늬만 칠해진 커다란 상자. 땅 위에 둥둥 떠서 거리를 두고, 작은 체크무늬 상자를 "
        "던진다(막을 수 없다). 가까이 붙으면 그대로 내려앉아 짓누른다(막을 수 없다 — 내려앉기 전에 위로 조금 떠오른다). "
        "가운데에서 빛나는 점이 약점이다. 모서리는 단단하다.",
        level=195, max_hp=3400, defense=0.15, walk_speed=1.6, run_speed=4.6, turn_speed_deg=200, poise=120,
        stagger_duration=0.8, mass_kg=200, sight_range=30, sight_fov_deg=360, proximity_sense=3.0, hearing_mult=0.8,
        leash_radius=60,
        attacks=[
            atk("cube_bolt", "체크무늬 상자 던지기", PROJECTILE, parryable=False, min_range=3.0, max_range=22.0, windup=0.9,
                active_time=0.1, recovery=0.7, cooldown=2.6, damage=62, projectile_speed=26, projectile_gravity=1,
                projectile_blast_radius=0.8, knockback=2, token_group=TOKEN_RANGED),
            atk("cube_drop", "내려앉아 짓누르기", STRIKE, parryable=False, max_range=2.6, windup=0.9, active_time=0.2,
                recovery=0.9, cooldown=3.0, damage=72, reach=2.6, hit_angle_deg=360, knockback=5),
        ],
        xp_reward=55000, resonance_on_kill=14, ammo_drop_chance=0.5, heal_drop_chance=0.15,
        model_id="missing_cube",
    ),
    dict(
        id="clone_goblin", display_name="복제된 고블린 (2)", family="버그", threat_tier=NORMAL, combat_role="복제·뛰어들기",
        description="잘못 복사된 회색 고블린. 체력이 절반 아래로 떨어지면 한 번 「복제된 고블린 (3)」으로 갈라진다 — 갈라질 때 "
        "몸이 둘로 겹쳐 보이다 떨어진다. 복제본은 남은 체력이 같지만 전리품을 떨어뜨리지 않는다. 베고(막을 수 있다), "
        "뛰어든다(막을 수 없다). 머리가 약점이다.",
        level=199, max_hp=3200, defense=0.1, walk_speed=1.8, run_speed=5.6, turn_speed_deg=360, poise=70,
        stagger_duration=0.9, mass_kg=60, sight_range=24, sight_fov_deg=140, proximity_sense=2.6, hearing_mult=1.3,
        leash_radius=60, pack_alert_radius=18,
        attacks=[
            atk("copy_slash", "복사된 베기", STRIKE, max_range=2.2, windup=0.5, active_time=0.15, recovery=0.55,
                cooldown=1.4, damage=60, reach=2.2, hit_angle_deg=80, knockback=3),
            atk("copy_pounce", "복사된 뛰어들기", LUNGE, parryable=False, min_range=3.0, max_range=7.0, windup=0.85,
                active_time=0.4, recovery=0.7, cooldown=4.0, damage=68, reach=1.4, hit_angle_deg=60, move_speed=14,
                knockback=6),
        ],
        xp_reward=56000, resonance_on_kill=14, ammo_drop_chance=0.45, heal_drop_chance=0.15,
        model_id="clone_goblin",
    ),
    dict(
        id="lag_spider", display_name="렉 걸린 거ㅁ1", family="버그", threat_tier=NORMAL, combat_role="멈칫 걸음·독 패킷",
        description="렉이 걸린 회색 쇠거미. 걸음이 뚝뚝 끊긴다 — 잠깐 멈췄다가 몇 걸음을 한 번에 건너온다(멈춘 동안이 때릴 틈이다). "
        "물고(막을 수 있다, 피를 흘린다), 독이 든 데이터 덩어리를 뱉는다(막을 수 없다, 독). 등에 붙은 멈춘 화면 조각이 약점이다.",
        level=204, max_hp=3300, defense=0.14, walk_speed=2.0, run_speed=7.5, turn_speed_deg=420, poise=60,
        stagger_duration=0.8, mass_kg=70, sight_range=26, sight_fov_deg=220, proximity_sense=3.0, hearing_mult=1.3,
        leash_radius=60,
        attacks=[
            atk("lag_bite", "렉 물기", STRIKE, max_range=2.0, windup=0.5, active_time=0.15, recovery=0.5,
                cooldown=1.3, damage=62, reach=2.0, hit_angle_deg=70, knockback=2, bleed_buildup=20),
            atk("packet_spit", "독 패킷 뱉기", PROJECTILE, parryable=False, min_range=3.0, max_range=16.0, windup=0.9,
                active_time=0.1, recovery=0.7, cooldown=3.4, damage=60, projectile_speed=24, projectile_gravity=4,
                projectile_blast_radius=1.0, knockback=1, poison_buildup=30, token_group=TOKEN_RANGED),
        ],
        xp_reward=60000, resonance_on_kill=14, ammo_drop_chance=0.45, heal_drop_chance=0.15,
        model_id="lag_spider",
    ),
    dict(
        id="lod_mammoth", display_name="매머드_저화질", family="버그", threat_tier=ELITE, combat_role="정예·각진 돌진",
        description="면이 몇 개 없어 온몸이 각진 회색 매머드(저화질). 크고 무겁다. 곧게 돌진하고(막을 수 없다, 벽에 부딪히면 "
        "어지러워한다), 앞발로 땅을 쿵 찍어 둘레를 다 친다(막을 수 없다 — 전조 동안 앞발을 든다), 각진 상아를 휘두른다"
        "(막을 수 있다). 짧은 꼬리 밑이 약점이다.",
        level=212, max_hp=12500, defense=0.2, walk_speed=1.4, run_speed=5.0, turn_speed_deg=160, poise=420,
        stagger_duration=1.1, mass_kg=900, sight_range=28, sight_fov_deg=160, proximity_sense=3.5, hearing_mult=1.0,
        leash_radius=60,
        attacks=[
            atk("tusk_swipe", "각진 상아 휘두르기", STRIKE, max_range=3.6, windup=0.65, active_time=0.2, recovery=0.8,
                cooldown=2.0, damage=70, reach=3.6, hit_angle_deg=110, knockback=6),
            atk("polygon_stomp", "다각형 쿵", STRIKE, parryable=False, max_range=4.0, windup=1.0, active_time=0.2,
                recovery=1.0, cooldown=4.5, damage=88, reach=4.0, hit_angle_deg=360, knockback=9),
            atk("lowpoly_charge", "저화질 돌진", CHARGE, parryable=False, min_range=5.0, max_range=16.0, windup=1.1,
                active_time=1.1, recovery=1.0, cooldown=6.0, damage=82, reach=2.4, hit_angle_deg=60, move_speed=13,
                knockback=11, wall_stun=2.5),
        ],
        xp_reward=135000, resonance_on_kill=32, ammo_drop_chance=1.0, heal_drop_chance=0.5,
        model_id="lod_mammoth",
    ),
    dict(
        id="wire_ghost", display_name="와이어프레임", family="버그", threat_tier=RARE, combat_role="희귀·밤에만·늦게 그려짐",
        description="모서리 선만 남은 사람 모양. 밤에만 나타난다. 멀리서는 거의 보이지 않고 가까이(14m) 와야 제대로 그려진다 — "
        "희미한 초록 선이 보이면 가까이 있다는 뜻이다. 선으로 후려치고(막을 수 있다, 피를 흘린다), 모서리를 따라 순식간에 "
        "뛰어든다(막을 수 없다). 가슴의 빛나는 꼭짓점이 약점이다.",
        level=215, max_hp=9000, defense=0.1, walk_speed=2.0, run_speed=6.4, turn_speed_deg=420, poise=160,
        stagger_duration=1.0, mass_kg=50, sight_range=30, sight_fov_deg=220, proximity_sense=3.0, hearing_mult=1.4,
        leash_radius=60,
        attacks=[
            atk("wire_lash", "와이어 후려치기", STRIKE, max_range=3.2, windup=0.55, active_time=0.18, recovery=0.6,
                cooldown=1.6, damage=70, reach=3.2, hit_angle_deg=100, knockback=3, bleed_buildup=30),
            atk("edge_dash", "모서리 뛰어들기", LUNGE, parryable=False, min_range=3.0, max_range=10.0, windup=0.9,
                active_time=0.5, recovery=0.7, cooldown=4.0, damage=80, reach=1.6, hit_angle_deg=60, move_speed=17,
                knockback=7),
        ],
        xp_reward=160000, resonance_on_kill=36, ammo_drop_chance=1.0, heal_drop_chance=0.6,
        model_id="wire_ghost",
    ),
    # --- 보스(북쪽 「오류의 방」 ErrorArena) ---
    # 이름 「오류」는 임시(BOSS_NAME). 레벨 230·체력 700,000·공격력 400~600은 본부장 임시값(사장님이 정하시면 여기만 바꾼다).
    dict(
        id="glitch_error", display_name=BOSS_NAME, family="버그", threat_tier=BOSS, combat_role="보스·버튼 도둑",
        description="이 세상을 고장 낸 장본인(키 3m). 몸 여기저기가 분홍·검정 체크무늬로 깨져 있고, 둘레에 깨진 조각 열둘이 떠 돈다. "
        "체력바가 거짓말을 한다 — 부풀리고, 거꾸로 차오르고, 99%에서 멈추고, 출렁인다. 진짜는 몸 둘레의 조각 수(조각 하나가 "
        "체력 1/12)와, 거짓말이 바뀔 때마다 2초 동안 이름이 깨지지 않는 정직한 순간에 보인다. 플레이어의 버튼을 훔쳐 간다 — "
        "총 쏘기·정조준·가방 열기만(움직이기·구르기·점프·ESC·근접 공격은 절대 못 훔친다). 손을 뻗는 전조 동안 구르면 피한다. "
        "깨진 손톱으로 할퀴고, 곧게 돌진하고(막을 수 없다), 오류 상자를 던지고(막을 수 없다), 좌표를 틀어 표시한 자리로 순간이동해 "
        "내려찍는다(막을 수 없다 — 바닥의 회색 네모 밖으로 나가라). 방 밖에서 한 공격은 닿지 않는다.",
        level=230, max_hp=700000, defense=0.2, walk_speed=2.0, run_speed=5.4, turn_speed_deg=170, poise=1000,
        stagger_duration=1.2, mass_kg=500, sight_range=80, sight_fov_deg=360, proximity_sense=12.0, hearing_mult=1.0,
        leash_radius=90, boss_status_rules=True,
        attacks=[
            atk("error_claw", "깨진 손톱", STRIKE, max_range=4.4, windup=0.75, active_time=0.2, recovery=0.8,
                cooldown=2.0, damage=400, reach=4.4, hit_angle_deg=120, knockback=6),
            atk("null_charge", "널 돌진", CHARGE, parryable=False, min_range=4.0, max_range=16.0, windup=1.0,
                active_time=1.0, recovery=0.9, cooldown=5.0, damage=600, reach=2.4, hit_angle_deg=60, move_speed=14,
                knockback=11),
            atk("error_cubes", "오류 상자 던지기", PROJECTILE, parryable=False, min_range=5.0, max_range=30.0, windup=0.9,
                active_time=0.1, recovery=0.8, cooldown=4.0, damage=450, projectile_speed=24, projectile_gravity=3,
                projectile_blast_radius=1.6, knockback=4, token_group=TOKEN_NONE),
            atk("coord_warp", "좌표 오류", SPECIAL, parryable=False, min_range=6.0, max_range=40.0, windup=1.3,
                active_time=0.3, recovery=0.9, cooldown=9.0, damage=500, weight=0.8, token_group=TOKEN_NONE),
            atk("button_steal", "버튼 훔치기", SPECIAL, parryable=False, min_range=0.0, max_range=40.0, windup=1.1,
                active_time=0.3, recovery=0.6, cooldown=14.0, damage=0, weight=1.0, token_group=TOKEN_NONE),
        ],
        xp_reward=520000, resonance_on_kill=100, ammo_drop_chance=1.0, heal_drop_chance=1.0,
        model_id="glitch_error",
    ),
]


# --- 이 지역만의 배율(사장님 결정) ---
## 모든 몬스터 체력 2배(보스도), 몬스터 공격력 2배(보스 빼고), 보스 공격력 1.5배. 피해 없는 공격(버튼 훔치기)은 0 그대로.
HP_MULT = 2.0
MONSTER_DMG_MULT = 2.0
BOSS_DMG_MULT = 1.5

for _sp in SPECIES:
    _sp["max_hp"] = int(round(_sp["max_hp"] * HP_MULT))
    _mult = BOSS_DMG_MULT if _sp["threat_tier"] == BOSS else MONSTER_DMG_MULT
    for _a in _sp["attacks"]:
        if _a.get("damage", 0) > 0:
            _a["damage"] = int(round(_a["damage"] * _mult))
