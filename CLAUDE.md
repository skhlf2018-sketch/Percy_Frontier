# Percy Frontier — 작업 기억

PC 1인칭 오픈월드 액션 RPG. Godot 4.7.2 / GDScript(정적 타입) / Forward+ / Jolt.
기획서: `docs/design/Percy_Frontier_통합기획서.md` (절 번호로 인용한다).

## 사용자가 기억하라고 한 것

- **몬스터 목표 수: 일반 250종 · 희귀 50종 · 보스 12종.** 유니크 몬스터는 사장님 결정으로 없앴다(다시 넣지 않는다).
  - 보스 12종은 기본 12개 지역마다 1종(기획서 §16.1).
  - 한 번에 다 만들지 않고 지역별로 채운다(§25.3). 계획과 진행은 `docs/design/몬스터_카탈로그.md`.
  - 종 수는 색·능력치만 바꿔 채우지 않는다. 실루엣·패턴·약점·출현 조건·보상 가운데 두 가지 이상 달라야 한 종(§14.1~14.2).
- **인벤토리(가방)**: 주운 무기는 버릴 필요 없이 인벤토리에 들어가고, 거기서 골라 장착·교체·버리기를 한다(사장님 결정: 샹프론의 아이템 상자처럼). 예전의 "같은 칸 무기를 버려야 줍는다" 규칙은 없앴다. 퍼시 공방 창고는 넘치는 무기를 맡기는 곳.
- **무기는 드랍으로만 얻는다**(상점 구매·제작 없음, 드랍 표는 `src/core/data/weapon_drops.gd`). 살인토끼 5% 「피의 단검」, 두 자루면 「[양손] 많은 피의 단검」으로 합쳐진다.
- 시작 쌍검의 이름은 **반달 단검**(반달 모양, 오른손 노랑·왼손 검정).
- **홍보 영상은 만들지 않는다**(사장님 지시).
- **어그로**: 모든 몬스터는 한번 어그로가 끌리면 죽을 때까지 쫓아오고, 플레이어가 30걸음 넘게 떨어지면 풀린다.
- **지역 크기**: 1지역·2지역 모두 처음 크기의 8배(넓이 기준).
- **스핑크스는 피라미드 안**: 피라미드 안은 미로(몬스터, 보물상자 방의 미믹은 철창이 잠기고 잡아야 나감). 스핑크스 방은 미라 3·사막 고블린 5를 소환하고, 다 잡으면 잠깐 스핑크스를 공격할 수 있다. 퀴즈 보기는 "1. 2. 3."으로 표시.
- **보스 해골 표식**: 안 잡은 지역 보스가 있는 곳을 나침반에 해골과 거리로 표시. 피라미드 안에 들어가면 사라지고 나가면 다시 생긴다.
- **멀티플레이가 되면**: 다른 플레이어는 보이지만, 그 사람이 죽인 몬스터와 전리품은 내게 보이지 않고 먹을 수도 없다(처치·드랍·포탈은 플레이어별).
- **아이템은 한눈에 구분되게**: 희귀도별 색(이름·빛기둥·UI)과 종류별 모양.
- **그래픽은 고품질·현실감**: 기획서 §23.1 "사실적 재질과 조명의 스타일화된 리얼리즘".
- 방향: 『샹그릴라 프론티어』의 구조와 감각(이어진 세계, VRMMO식 성장·상태창, 경쾌한 전투, 유니크 사건)을 따른다. 단 이름·인물·몬스터·모델·에셋은 모두 오리지널(§1). 원작 고유명사를 쓰지 않는다.
- 문제가 생기거나 사용자가 정할 일이 있으면 멈추고 묻는다. 플레이할 수 있는 빌드 파일을 직접 전달한다.

## 팀 운영

- 일은 `GAME_DEV_TEAM.md`대로 팀을 꾸려서 한다(본부장 = 메인 세션, 수석 `suseok`·선임 `seonim`·주임 `junior` = `.claude/agents/`의 직원). 사장님께 드리는 보고도 그 파일의 규칙(쉬운 말, 세 가지만)을 따른다.

## 개발 규칙

- UI 문구·주석·문서·커밋 메시지는 한국어.
- 새 `class_name`을 추가하면 `godot --headless --import`를 먼저 실행한다.
- GDScript 4.7은 Variant로 추론되는 `:=`를 에러로 본다. 배열·사전에서 꺼낸 값은 타입을 적는다.
- `--script`로 실행한 스크립트는 자동 로드(GameState 등)를 못 쓴다. 도구·벤치는 `tools/out/`(git 제외)에 장면으로 만들어 실행한다.
- `pkill -f` 패턴이 자기 셸 명령과 겹치면 셸이 죽는다(`pgrep -fa "[f]ield_tour"`처럼 쓴다).
- 플레이어 몸체는 돌지 않는다. 바라보는 방향은 `player.yaw` / `player.look_basis()`로 구한다.
- 코드에 적는 색은 sRGB다. 정점 색(COLOR)을 읽는 직접 만든 셰이더는 `srgb_to_linear(COLOR.rgb)`로 바꿔 쓰고,
  StandardMaterial3D는 `vertex_color_is_srgb = true`를 켠다(그대로 쓰면 허옇게 바래 보인다).

## 구조 메모

- 지역은 `RegionWorld`(퍼시 외곽권 `FieldWorld`, 세디아 `DesertWorld`), 목록은 `RegionDB`. 지역 이동은 `Game.change_region`, 저장에 `region`이 남는다.
- 보스 포탈은 보이는지·탈 수 있는지를 `RegionPortal.is_open_for(플레이어)` 한 함수로만 묻는다(그 보스를 깬 캐릭터만).
- 수학 퀴즈는 `MathQuiz`/`QuizSession`(화면 없이 테스트), 화면은 `src/ui/hud/quiz_panel.gd`. 가방은 `GameState.bag`(무기 30칸).
- 스크린샷은 `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json`을 줘야 Forward+로 찍힌다(없으면 OpenGL로 떨어져 색이 틀린다). 사막 장면은 `--only=desert`.

## 명령

- 테스트: `tools/run_tests.sh [이름일부,이름일부]` (헤드리스, `--fixed-fps 60`)
- 빌드: `tools/export.sh` → 배포용 엔진 점검(훈련장 자동 교전 + 필드 진행) 뒤 `build/PercyFrontier-<버전>-windows-x64.zip`
- 전달: 파일 전송 한도가 30MB라 `7z a -t7z -m0=lzma2 -mx=9 -mfb=273 -md=64m -ms=on`으로 압축한다. 넘으면 나눠 보낸다.
- 스크린샷: `xvfb-run -a godot --path . --resolution 1600x900 res://tools/field_tour.tscn -- --out=<폴더> [--only=town|town:40_,41_|skills|boss|melee|menus|ui|01_,07_] [--quality=0~3]`
  (`--quality`를 주면 `user://field_tour_settings.cfg`에 남으니 비교할 때는 늘 적는다)
- 홍보 영상: `tools/promo_render.sh <출력.avi> 1280x720 30 2 [장면번호,...]`(실제 게임을 연출해 찍는다, 장면은 `tools/promo_video.gd` 머리말)
  → `FFMPEG=<ffmpeg> tools/promo_encode.sh <출력.avi> <로그> 30 <출력.mp4> [목표MB]`(배경 음악 `tools/promo_music.py`를 장면에 맞춰 섞는다).
  ffmpeg는 기본으로 없다: `pip3 install --target=<scratch>/pyff imageio-ffmpeg`의 정적 실행 파일을 쓴다. llvmpipe라 720p 한 장에 2~3초 걸린다.
- 네트워크: Poly Haven·ambientCG 같은 에셋 사이트는 이 환경의 네트워크 정책에서 막혀 있다(GitHub는 됨).
