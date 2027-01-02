# 오프아워(Offhour) 디자인 가이드

| 항목 | 내용 |
|---|---|
| 문서 버전 | v0.1 (초안) |
| 작성일 | 2026-12-12 |
| 근거 문서 | [blueprint.md](./blueprint.md), [ia.md](./ia.md), [prd.md](./prd.md) |
| 테마 | **다크 모드 전용 (MVP)**. 라이트 모드는 Should (12절 초안) |
| 키컬러 | **애시드 라임 `#D4FF3A`** / 긴급 강조 **코랄 `#FF6B4A`** |
| 구현 | Flutter Material 3 + `ThemeExtension` (13절), 웹은 CSS 변수 (14절) |

---

## 0. 디자인 원칙

1. **사진이 주인공, UI는 무대.** 화면의 대부분은 어두운 무채색으로 비워 두고, 색은 전시 포스터와 팝업 사진이 냅니다. 미술관의 어두운 벽처럼요.
2. **라임은 형광펜이다.** 오프아워는 "놓치면 안 될 곳에 형광펜을 긋는 플래너"입니다. 라임은 **사용자가 할 행동과 지금 중요한 것**(찜, 선택, 오늘)에만 칠하고, 화면 면적의 5~10%를 넘기지 않습니다.
3. **코랄은 시간이 없다는 신호에만.** 코랄은 "곧 종료", "오늘 종료"처럼 종료 임박만 뜻합니다. 다른 용도로 쓰지 않습니다.
4. **색만으로 말하지 않는다.** 모든 상태는 글자·아이콘·모양을 함께 씁니다 (적록 색약 사용자에게 라임과 코랄이 비슷해 보일 수 있음).
5. **1분 안에 훑을 수 있게.** 날짜, 남은 일수, 지역처럼 판단에 필요한 정보는 숫자 정렬(고정폭 숫자)과 일정한 위치로 빠르게 읽히게 합니다.

---

## 1. 색

### 1-1. 기본 팔레트

| 이름 | HEX | 설명 |
|---|---|---|
| Lime 500 | `#D4FF3A` | 키컬러 |
| Lime 600 | `#B8E02A` | 키컬러 눌림 상태 |
| Coral 500 | `#FF6B4A` | 긴급 강조 (종료 임박) |
| Rose 500 | `#FF4D6D` | 오류 (코랄과 구분되는 분홍빛 빨강) |
| Ink 950 | `#0F0F12` | 기본 배경, 라임·코랄 위 글자 |
| Ink 900 | `#1C1C22` | 서피스 1 (카드, 리스트 아이템, 바텀시트) |
| Ink 850 | `#24242B` | 서피스 2 (입력창, 칩 눌림, **광고 칸**) |
| Ink 800 | `#2C2C34` | 서피스 3 (다이얼로그, 토스트) |
| Ink 700 | `#2E2E36` | 구분선, 약한 테두리 |
| Ink 600 | `#44444F` | 강한 테두리 (외곽선 버튼·배지), 시트 손잡이 |
| Gray 500 | `#52525B` | 비활성 글자·아이콘 |
| Gray 400 | `#8B8B94` | 약한 글자 (3단계) |
| Gray 300 | `#A1A1AA` | 보조 글자 (2단계) |
| Gray 50 | `#F5F5F7` | 본문 글자 (1단계) |

### 1-2. 의미 토큰 (코드에서는 이 이름만 씀)

| 토큰 | 값 | 쓰는 곳 |
|---|---|---|
| `bg` | Ink 950 `#0F0F12` | 화면 배경, 하단 탭 바 배경 |
| `surface1` | Ink 900 `#1C1C22` | 리스트 아이템, 카드, 바텀시트, 스켈레톤 기본색 |
| `surface2` | Ink 850 `#24242B` | 칩(선택 안 됨) 눌림, 입력창, **광고 칸 배경**, 스켈레톤 반짝임 |
| `surface3` | Ink 800 `#2C2C34` | 다이얼로그, 토스트 |
| `border` | Ink 700 `#2E2E36` | 구분선, 칩 테두리 |
| `borderStrong` | Ink 600 `#44444F` | 외곽선 버튼, 기본 D-n 배지 테두리, 시트 손잡이 |
| `text1` | Gray 50 `#F5F5F7` | 제목, 본문, 행사명 |
| `text2` | Gray 300 `#A1A1AA` | 부제(종류·지역·기간), 설명 |
| `text3` | Gray 400 `#8B8B94` | 캘린더의 지난 날짜, 보조 안내, 선택 안 된 탭 |
| `textDisabled` | Gray 500 `#52525B` | 비활성 버튼 글자 |
| `primary` | Lime 500 `#D4FF3A` | 주요 버튼 배경, 선택된 칩·세그먼트, 오늘 표시, 채워진 찜 하트, 선택된 탭 아이콘, 텍스트 버튼(토스트 "되돌리기") |
| `primaryPressed` | Lime 600 `#B8E02A` | 주요 버튼 눌림 |
| `onPrimary` | Ink 950 `#0F0F12` | 라임 위 글자·아이콘 |
| `urgent` | Coral 500 `#FF6B4A` | "곧 종료"·"오늘 종료" 배지 배경, 상세 화면 종료 임박 글자 |
| `onUrgent` | Ink 950 `#0F0F12` | 코랄 위 글자 |
| `error` | Rose 500 `#FF4D6D` | 입력 오류 글자·테두리, 오류 아이콘 |
| `adSurface` | Ink 850 `#24242B` | 네이티브·배너 광고 칸 배경 |
| `scrim` | `#0F0F12` 60% | 시트·다이얼로그 뒤 어둡게 |

### 1-3. 대비 확인 (WCAG 2.1, 직접 계산)

| 조합 | 대비 | 판정 |
|---|---|---|
| `text1` on `bg` / `surface1` / `surface2` | 17.58 / 15.57 / 14.16 | AA·AAA 통과 |
| `text2` on `bg` / `surface1` / `surface2` | 7.47 / 6.62 / 6.01 | AA 통과 |
| `text3` on `bg` / `surface1` / `surface2` | 5.67 / 5.02 / 4.56 | AA 통과 (작은 글자 가능) |
| `primary`(라임) on `bg` / `surface1` | 16.55 / 14.67 | 통과 (글자·아이콘으로 써도 됨) |
| `onPrimary` on `primary` / `primaryPressed` | 16.55 / 12.52 | 통과 |
| `urgent`(코랄) on `bg` / `surface1` | 6.79 / 6.02 | 통과 |
| `onUrgent` on `urgent` | 6.79 | 통과 |
| `error` on `bg` / `surface1` | 5.95 / 5.28 | 통과 |
| `textDisabled` on `bg` | 2.48 | 비활성 요소는 기준 예외. 비활성 외에는 쓰지 않음 |
| `border` on `bg` | 1.42 | 장식용. 이 선만으로 구분해야 하는 요소에는 `borderStrong` 사용 |

> **흰 글자를 라임·코랄 위에 쓰지 않습니다.** 대비가 1.16(라임), 2.82(코랄)로 읽기 어렵습니다. 라임·코랄 위 글자는 항상 `Ink 950`.

### 1-4. 라임·코랄 사용 규칙

| 해도 됨 | 하지 말 것 |
|---|---|
| 찜하기 버튼, 선택된 칩·세그먼트, 오늘 날짜 원, 채워진 찜 하트, 선택된 탭 아이콘, 토스트 액션 글자 | 화면 배경·큰 면적·카드 전체를 라임으로 칠하기 |
| 한 화면에 라임으로 칠한 **주요 버튼은 1개** | 라임 버튼 2개 이상을 나란히 두기 (주요 행동이 흐려짐) |
| 코랄은 종료 임박 배지·글자에만 | 코랄을 오류·삭제·경고에 쓰기 (오류는 `error`) |
| 광고 CTA 버튼은 무채색(`surface3` + `text1`) | 광고 안의 버튼·라벨에 라임·코랄 쓰기 (우리 버튼처럼 보이면 실수 클릭 유발) |
| 종류(전시·팝업)는 아이콘과 글자로 구분 | 종류마다 다른 색 주기 (색이 늘어나면 라임·코랄 신호가 약해짐) |
| 예외 (2026-12-26): 카테고리 탭 카드만 종류별 색 — 팝업 라임 `#D4FF3A` · 전시 시안 `#3ADBFF` · 박람회 핑크 `#FF4FC3`. 카드 전체를 그 색으로 꽉 채우고(검은 글자·아이콘), 디자인은 셋 모두 같음 | 이 세 색을 카테고리 카드 밖(버튼·칩·배지)에 쓰기 |

---

## 2. 글꼴

### 2-1. 서체

- **Pretendard** (오픈 폰트 라이선스, 상업적 사용 가능). 한글·영문·숫자가 고르게 어울리고 2030 앱에서 익숙합니다.
- 앱에 포함하는 굵기: 400(Regular), 500(Medium), 600(SemiBold), 700(Bold) — 4개만 넣어 앱 용량을 줄입니다.
- 글자도 줄여 넣습니다: 영문·숫자·기호, 한글 자모, KS X 1001 완성형 한글 2,350자, 화면 문구의 모든 글자만 남긴 서브셋(굵기당 약 0.42MB, 원본 1.57MB). 그 밖의 드문 한글은 시스템 글꼴로 보입니다. OFL 예약 이름 때문에 앱 안 글꼴 이름은 `OffhourSans`입니다. 다시 만들기: `python3 scripts/fonts/subset-fonts.py <Pretendard 원본 OTF 폴더>`
- 날짜·D-n·개수 같은 숫자는 **고정폭 숫자**(`FontFeature.tabularFigures()`)로 써서 목록에서 세로로 줄이 맞게 합니다.

### 2-2. 글자 크기 단계

| 토큰 | 크기 / 줄 높이 | 굵기 | 쓰는 곳 |
|---|---|---|---|
| `display` | 28 / 36 | 700 | 온보딩 질문("주로 어디에서 놀아요?") |
| `titleLg` | 22 / 30 | 700 | 행사 상세 행사명, 큰 화면 제목 |
| `titleMd` | 18 / 26 | 600 | 시트 헤더("12월 14일 (토) · 12곳"), 섹션 제목, 월 헤더 |
| `titleSm` | 16 / 24 | 600 | 리스트 아이템 행사명, 다이얼로그 제목 |
| `bodyMd` | 15 / 22 | 400 | 본문, 상세 정보(주소·운영 시간) |
| `bodySm` | 13 / 20 | 400 | 리스트 부제(종류 · 지역 · 기간), 보조 설명 |
| `labelMd` | 14 / 20 | 600 | 버튼, 칩, 세그먼트, 탭 라벨 |
| `labelSm` | 12 / 16 | 600 | D-n 배지, "광고" 라벨 |
| `caption` | 11 / 14 | 500 | 캘린더 날짜 아래 행사 수 (최소 크기, 이보다 작게 쓰지 않음) |

- 글자 간격: 제목(`display`~`titleMd`)은 -0.2px, 나머지는 0.
- **휴대폰 글자 크기 설정을 따릅니다** (최대 200%까지 화면이 깨지지 않게). 예외: 캘린더 날짜 칸과 행사 리스트 아이템(CMP-01)은 최대 1.3배로 제한합니다. 캘린더는 칸 크기가 고정이라 리스트 보기를 대안으로 제공하고, 리스트 아이템은 1.3배 안에서 글자가 커지면 높이가 함께 늘어납니다(기본 114). 좁은 화면에서 넘치는 제목 줄(달 제목 등)은 줄여서 맞춥니다. 확인: `test/overflow_test.dart`(320·360 폭 × 1.0·1.3·2.0배).

---

## 3. 간격·레이아웃

| 토큰 | 값 | 쓰는 곳 |
|---|---|---|
| `space1` | 4 | 아이콘과 글자 사이 |
| `space2` | 8 | 칩 사이, 배지 안쪽 |
| `space3` | 12 | 리스트 아이템 세로 여백, 썸네일과 글자 사이 |
| `space4` | 16 | 카드 안쪽 여백, 네이티브 광고 위아래 여백 |
| `space5` | 20 | **화면 좌우 여백** |
| `space6` | 24 | 섹션 사이, 배너 광고 위아래 여백 |
| `space8` | 32 | 큰 섹션 사이 |
| `space10` | 40 | 빈 상태 위아래 |

- 모든 간격은 4의 배수.
- 누를 수 있는 영역은 최소 **48×48** (아이콘이 24여도 터치 영역은 48).
- 하단 고정 버튼(행사 상세 찜 바, 시작하기 버튼)은 좌우 20, 아래 안전 영역 + 12.

---

## 4. 모양·깊이

| 토큰 | 값 | 쓰는 곳 |
|---|---|---|
| `radiusXs` | 4 | D-n 배지, "광고" 라벨 |
| `radiusSm` | 8 | 리스트 썸네일 |
| `radiusMd` | 12 | 버튼, 카드, 광고 칸, 토스트, 추천 카드 |
| `radiusLg` | 20 | 다이얼로그 |
| `radiusSheet` | 24 | 바텀시트 위쪽 모서리 |
| `radiusFull` | 999 | 칩, 세그먼트, 캘린더 오늘 원 |

- **그림자를 쓰지 않습니다.** 다크 모드에서는 그림자가 잘 안 보이므로, 높이는 배경 밝기 단계로 표현합니다: `bg` → `surface1` → `surface2` → `surface3` (위에 뜬 요소일수록 밝게).
- Material 3의 자동 색 덧칠(surface tint)은 끕니다 (`surfaceTintColor: Colors.transparent`).

---

## 5. 아이콘

- **Material Symbols Rounded** (`material_symbols_icons` 패키지), 기본 크기 24, 굵기 400. 둥근 형태가 Pretendard와 어울립니다.
- 색: 기본 `text2`, 활성·선택 `primary`, 비활성 `textDisabled`.

| 의미 | 아이콘 |
|---|---|
| 전시 | `palette` |
| 팝업 | `storefront` |
| 박람회 | `festival` |
| 찜 (빈/채움) | `favorite` (fill 0 / 1) |
| 캘린더 보기 / 리스트 보기 | `calendar_month` / `view_agenda` |
| 검색 | `search` |
| 지역 | `location_on` |
| 기간 | `event` |
| 운영 시간 | `schedule` |
| 정보 출처 | `verified` |
| 길찾기 | `directions` |
| 공식 페이지 | `open_in_new` |
| 공유 | `ios_share` (iOS) / `share` (Android) |
| 알림 | `notifications` |
| 하단 탭: 홈 / 카테고리 / 찜 / 설정 | `home` / `category` / `favorite` / `settings` (선택 전 빈 아이콘, 선택하면 채움) |

---

## 6. 이미지

| 항목 | 규칙 |
|---|---|
| 비율 | **4:5** (인스타 피드 비율). 리스트 썸네일 72×90, 날짜별 목록 썸네일 56×70 |
| 모서리 | 썸네일 `radiusSm`(8), 추천 카드 `radiusMd`(12), 상세 대표 이미지는 모서리 없음(화면 너비 꽉 채움) |
| 자르기 | `BoxFit.cover`, 가운데 기준 |
| 이미지 없음·실패 | `surface2` 배경 + 가운데 종류 아이콘(`palette`/`storefront`/`festival`) `text3` 32 |
| 상세 대표 이미지 | 위쪽 80px에 `bg` 60% → 0% 그라데이션(상태 바·뒤로 가기 버튼 가독성), 아래쪽 64px에 0% → `bg` 100% 그라데이션(본문과 자연스럽게 이어지게) |
| 로딩 | 스켈레톤(9절) → 받으면 150ms 페이드 인 |
| 지난 행사 | 이미지에 `bg` 40% 덮개 + 흐리게 (검색 "끝났어요", 내 캘린더 "끝난 행사") |

---

## 7. 움직임·진동

| 토큰 | 시간 | 곡선 | 쓰는 곳 |
|---|---|---|---|
| `motionFast` | 150ms | `Curves.easeOut` | 버튼 눌림, 이미지 페이드 인, 칩 선택 |
| `motionBase` | 200ms | `Curves.easeOutCubic` | 보기 전환(캘린더↔리스트 교차 페이드), 광고 칸 나타남(`AnimatedSize`), 하트 채움 |
| `motionSlow` | 300ms | `Curves.easeOutCubic` | 바텀시트 올라옴, 화면 이동 |

- 찜 하트: 채워질 때 크기 1.0 → 1.2 → 1.0 (200ms) + `HapticFeedback.lightImpact()`.
- 칩·세그먼트 선택: `HapticFeedback.selectionClick()`.
- 휴대폰의 "동작 줄이기"가 켜져 있으면(`MediaQuery.disableAnimationsOf`) 크기 변화·이동 없이 페이드만 씁니다.

---

## 8. 컴포넌트 규칙

### 8-1. 버튼

| 종류 | Flutter 위젯 | 모양 | 쓰는 곳 |
|---|---|---|---|
| 주요 | `FilledButton` | 높이 52, `primary` 배경 + `onPrimary` 글자(`labelMd`), `radiusMd`. 눌림 `primaryPressed`. 비활성 `surface2` + `textDisabled` | 찜하기, 시작하기, 적용, 제보하기, 출시되면 알려주세요 |
| 보조 | `FilledButton.tonal` | 높이 52, `surface2` 배경 + `text1` 글자 | 찜 취소(상세), 캘린더 보러 가기 |
| 외곽선 | `OutlinedButton` | 높이 44, `borderStrong` 1px + `text1` 글자 + 아이콘 | 길찾기, 공식 페이지, 다시 시도 |
| 텍스트 | `TextButton` | `text2` 글자 (중요하면 `primary`) | 건너뛰기, 오늘, 정보가 달라요, 필터 바꾸기 |

### 8-2. 칩·세그먼트 (필터, 기간, 보기 전환)

| 상태 | 모양 |
|---|---|
| 선택 안 됨 | `surface1` 배경, `border` 1px, `text2` 글자(`labelMd`), 높이 36, `radiusFull` |
| 선택됨 | `primary` 배경, 테두리 없음, `onPrimary` 글자, 선택 체크 아이콘은 쓰지 않음 (색과 굵기로 구분 + 접근성 "선택됨") |
| 눌림 | 선택 안 됨 → `surface2` |

- 보기 전환은 아이콘 버튼, 지역 선택(온보딩·시트)은 `FilterChip` — 위 모양으로 통일합니다.
- 홈 종류 탭(팝업 | 전시): 글자 `titleMd`, 선택은 text1 + 아래 라임 밑줄 2, 선택 안 됨은 text3, 줄 아래 `border` 1. 높이 48 이상.
- 홈 AppBar 지역 선택: 위치 아이콘 20 + 지역 이름 `titleLg` + 아래 화살표, 길면 줄임표.
- 홈 날짜 띠 칸: 너비 56, 높이 64×글자 배율+8, 모서리 14. 위 `labelSm`(오늘·요일·주말) / 가운데 `titleMd` 고정폭 숫자 / 아래 `labelSm` "{n}곳". 선택 안 됨: surface1 + `border` 테두리, 선택: 라임 배경 + onPrimary 글자. 칸 사이 8. 선택 시 `selectionClick` 진동.
- 보기 전환(캘린더/리스트)은 아이콘만 있는 작은 세그먼트(높이 32)로, 접근성 라벨 "캘린더로 보기 / 리스트로 보기".

### 8-3. 캘린더 (직접 만든 `PageView` 달력)

> `table_calendar` 대신 직접 만듭니다. 날짜 칸마다 자기 날의 행사 수만 구독하게 해서, 필터를 바꿔도 행사 수가 바뀐 칸만 다시 그리기 위해서입니다 (architecture.md 3절). 주는 **일요일 시작**입니다.

| 요소 | 모양 |
|---|---|
| 요일 머리 | `caption`, `text3`. 토·일도 같은 색 (빨강을 쓰면 코랄 신호와 헷갈림) |
| 날짜 숫자 | `bodyMd` 고정폭 숫자, `text1`. 지난 날은 `text3` |
| 오늘 | 지름 32 `primary` 원 + `onPrimary` 숫자(600) |
| 시트로 연 날짜 | 지름 32 `primary` 1.5px 테두리 원 (오늘이 아닐 때) |
| 행사 수 | 숫자 아래 4 띄우고 그날 볼 수 있는 행사(전시+팝업, 필터 반영) 개수를 `labelSmall` 고정폭 숫자로, `text2` (지난 날은 `text3`). 100곳 이상은 "99+". 행사가 없으면 표시 없음. 줄 높이 16에 맞춰 줄임(`FittedBox`)이라 글자가 커져도 칸을 넘지 않음. 스크린 리더 안내는 "12월 16일, 행사 3곳". 라임을 쓰지 않음 (날마다 라임이 칠해지면 형광펜 의미가 사라짐) — 2026-12-14 점 표시에서 개수 표시로 되돌림 |
| 칸 크기 | 가로 = (화면 너비 - 40) / 7, 세로 72 (6주 고정 → 달력 높이 20 + 432) |
| 다른 달 날짜 | 표시하지 않음 (빈 칸) |

### 8-4. 행사 리스트 아이템 (CMP-01)

```
┌─────────────────────────────────────────────┐
│ ┌──────┐  ○○ 브랜드 성수 팝업스토어           ♡ │  행사명 titleSm text1, 최대 2줄
│ │ 4:5  │  팝업 · 성수 · 12.1~12.20             │  부제 bodySm text2
│ │72×90 │  [D-3]                                │  D-n 배지
│ └──────┘                                       │
└─────────────────────────────────────────────┘
```

- 배경 `bg`(리스트 보기) 또는 `surface1`(바텀시트 안), 좌우 20, 위아래 12, 썸네일과 글자 사이 12.
- 아이템 사이 구분선 없음 (여백으로 구분). 눌림 상태 `surface2`.
- 찜 하트: 48×48 터치 영역, 빈 하트 `text2` / 채운 하트 `primary`.

### 8-5. D-n 배지 (CMP-03)

| 상태 | 모양 | 글자 |
|---|---|---|
| 기본 (D-8 이상) | `borderStrong` 1px 테두리, 배경 없음, `text2` | `D-12` |
| 곧 종료 (D-1 ~ D-7) | `urgent` 배경, `onUrgent` 글자 | `D-3` (상세 화면은 옆에 "곧 종료" `urgent` 글자 함께) |
| 오늘 종료 (D-0) | `urgent` 배경, `onUrgent` 글자 | `오늘 종료` |
| 시작 전 | `borderStrong` 테두리, `text2` | `3일 뒤 시작` |
| 끝남 | `surface2` 배경, `text3` | `끝남` |

- 크기: 높이 22, 좌우 안쪽 8, `radiusXs`, `labelSm` 고정폭 숫자.
- 색만으로 구분하지 않도록 **곧 종료 이하는 배경이 채워진 모양**, 그 외는 테두리만.

### 8-6. 하단 탭 바 (CMP-06)

- `NavigationBar`, 높이 64, 배경 `bg`, 위쪽 `border` 1px.
- 선택: 아이콘 `primary`(fill 1) + 라벨 `text1`. 선택 안 됨: 아이콘·라벨 `text3`. 인디케이터(알약 배경)는 쓰지 않음.

### 8-7. 바텀시트·다이얼로그·토스트

| 요소 | 규칙 |
|---|---|
| 바텀시트 | `surface1`, 위 모서리 `radiusSheet`(24), 손잡이 36×4 `borderStrong`, 뒤 `scrim` |
| 다이얼로그 | `surface3`, `radiusLg`(20), 제목 `titleSm`, 본문 `bodyMd` `text2`, 주 버튼 `primary` 글자의 `TextButton`, 보조 버튼 `text2` |
| 토스트 (CMP-07) | `surface3`, `radiusMd`, 글자 `bodyMd` `text1`, 액션("되돌리기") `primary` `labelMd`, 하단 탭 바 위 12에 뜸, 2초 |

### 8-8. 빈 상태·에러 (CMP-04, CMP-05)

- 가운데 정렬, 위아래 40. 아이콘 48 `text3` → 제목 `titleSm` `text1` → 설명 `bodyMd` `text2` → 버튼(주요 또는 외곽선).
- 일러스트를 쓴다면 무채색 선 그림 + 라임 포인트 한 군데만.

### 8-9. 스켈레톤 (CMP-08)

- 기본 `surface1`, 반짝임 `surface2`, 왼쪽→오른쪽 1.2초 반복. 실제 레이아웃과 같은 크기·모서리.

### 8-10. 광고 칸 (CMP-09, CMP-10) — 1차 업데이트

| 항목 | 규칙 |
|---|---|
| 배경 | `adSurface`(`#24242B`) — 행사 아이템(`bg`/`surface1`)과 한 단계 다르게 |
| 모서리 | `radiusMd` |
| "광고" 라벨 | `labelSm`, `text2` 글자 + `border` 배경, `radiusXs`, 왼쪽 위 |
| 여백 | 네이티브 위아래 16, 배너 위아래 24 |
| 네이티브 템플릿 | `NativeTemplateStyle(templateType: TemplateType.small, mainBackgroundColor: #24242B, cornerRadius: 12)`, 제목 `text1`, 본문 `text2`, CTA 버튼 `surface3` 배경 + `text1` 글자 |
| 금지 | 광고 안에 라임·코랄 사용, 광고를 행사 아이템과 같은 배경색으로 두기 |

### 8-11. 추천 카드 (이번 주 추천, Should)

- 높이 120, `radiusMd`, 이미지 위에 아래쪽 `bg` 0% → 80% 그라데이션 + 행사명 `titleSm` `text1`. 주최측 유료 추천은 오른쪽 위 "광고" 라벨(8-10과 같은 모양).

---

## 9. 화면별 적용 메모

| 화면 | 라임이 쓰이는 곳 (그 외에는 무채색) |
|---|---|
| 홈 (캘린더 보기) | 오늘 원, 선택된 종류 세그먼트, 선택된 보기 아이콘, 선택된 탭 |
| 홈 (리스트 보기) | 선택된 날짜 띠 칸, 종류 탭 밑줄, 채운 하트 |
| 날짜별 행사 목록 | 채운 하트 |
| 내 캘린더 | 채운 하트, 빈 상태 버튼 |
| 행사 상세 | 하단 찜하기 버튼(화면의 유일한 라임 면적) |
| 온보딩 지역 선택 | 선택된 지역 칩, 시작하기 버튼 |
| 알림 허용 안내 | "알림 받기" 글자 |

---

## 10. 접근성

| 항목 | 기준 |
|---|---|
| 글자 대비 | 본문 4.5:1 이상 (1-3 표). 비활성 외에는 `textDisabled` 금지 |
| 터치 영역 | 48×48 이상 |
| 글자 크기 | 휴대폰 설정 따름, 200%까지 확인 (`test/overflow_test.dart`). 캘린더 칸·리스트 아이템만 1.3배 제한 |
| 색 의존 금지 | 종료 임박 = 채운 배지 + 글자, 선택 = 색 + 굵기 + 접근성 "선택됨", 오류 = 색 + 아이콘 + 문구 |
| 스크린 리더 | 아이콘만 있는 버튼은 모두 라벨 (prd.md 카피 덱의 "접근성 라벨" 행) |
| 동작 줄이기 | 7절 규칙 |

---

## 11. 앱 아이콘·스플래시·스토어

- **앱 아이콘**: `bg`(`#0F0F12`) 배경 + 라임 심볼. 방향: 캘린더 칸 하나에 형광펜으로 그은 사선, 또는 "P" 글자의 세로획을 형광펜 획으로. 안드로이드 적응형 아이콘은 안전 영역(가운데 66%) 안에 심볼.
- **스플래시**: 네이티브 스플래시(`flutter_native_splash`)는 `bg` 단색, 이어지는 Flutter 스플래시는 키컬러 스트리트 그래픽 배경(`assets/brand/splash-bg.jpg`, 가운데는 비워 둠, 0.3초 페이드 인) + 가운데 앱 아이콘 로고(144, 둥근 모서리, 라임 빛 번짐) + 로고 아래 한 줄 소개 "심심할 땐 여기로, 오프아워"(`titleMedium` 600, `text1`) + 작은 로딩 표시. 최소 2.5초.
- **스토어 스크린샷**: 다크 화면 그대로 + 위쪽 카피는 `text1`, 강조 단어 하나만 라임.

---

## 12. 라이트 모드 (Should, 초안)

MVP는 다크 전용이며 휴대폰이 라이트 모드여도 다크로 보입니다 (`themeMode: ThemeMode.dark`). 라이트 모드를 추가할 때는 아래 값으로 시작합니다.

| 토큰 | 라이트 값 | 비고 |
|---|---|---|
| `bg` / `surface1` / `surface2` | `#FFFFFF` / `#F5F5F7` / `#EDEDF0` | |
| `text1` / `text2` / `text3` | `#16151A` / `#52525B` / `#71717A` | |
| `primary` (면적) | `#D4FF3A` 그대로 + 글자 `#0F0F12` | 라임 버튼은 라이트에서도 사용 가능 |
| `primary` (글자·아이콘) | **`#5A7300`** (딥 올리브, 흰 배경 대비 5.40) | 라임 글자는 흰 배경에서 대비 1.16이라 사용 금지 |
| `urgent` | 배경 `#FF6B4A` + 글자 `#0F0F12`, 글자용 `#C7381A`(대비 5.24) | |

---

## 13. Flutter 구현

### 13-1. 폰트 등록 (`pubspec.yaml`)

```yaml
flutter:
  fonts:
    - family: OffhourSans   # Pretendard 서브셋 (2-1)
      fonts:
        - asset: assets/fonts/OffhourSans-Regular.otf
          weight: 400
        - asset: assets/fonts/OffhourSans-Medium.otf
          weight: 500
        - asset: assets/fonts/OffhourSans-SemiBold.otf
          weight: 600
        - asset: assets/fonts/OffhourSans-Bold.otf
          weight: 700
```

### 13-2. 토큰과 테마 (`lib/theme/offhour_theme.dart`)

```dart
import 'package:flutter/material.dart';

/// 1-1 기본 팔레트
abstract final class OffhourPalette {
  static const lime500 = Color(0xFFD4FF3A);
  static const lime600 = Color(0xFFB8E02A);
  static const coral500 = Color(0xFFFF6B4A);
  static const rose500 = Color(0xFFFF4D6D);
  static const ink950 = Color(0xFF0F0F12);
  static const ink900 = Color(0xFF1C1C22);
  static const ink850 = Color(0xFF24242B);
  static const ink800 = Color(0xFF2C2C34);
  static const ink700 = Color(0xFF2E2E36);
  static const ink600 = Color(0xFF44444F);
  static const gray500 = Color(0xFF52525B);
  static const gray400 = Color(0xFF8B8B94);
  static const gray300 = Color(0xFFA1A1AA);
  static const gray50 = Color(0xFFF5F5F7);
}

/// Material ColorScheme에 없는 오프아워 전용 토큰 (1-2)
@immutable
class OffhourColors extends ThemeExtension<OffhourColors> {
  const OffhourColors({
    required this.surface2,
    required this.surface3,
    required this.borderStrong,
    required this.text2,
    required this.text3,
    required this.textDisabled,
    required this.primaryPressed,
    required this.urgent,
    required this.onUrgent,
    required this.adSurface,
  });

  final Color surface2, surface3, borderStrong, text2, text3, textDisabled,
      primaryPressed, urgent, onUrgent, adSurface;

  static const dark = OffhourColors(
    surface2: OffhourPalette.ink850,
    surface3: OffhourPalette.ink800,
    borderStrong: OffhourPalette.ink600,
    text2: OffhourPalette.gray300,
    text3: OffhourPalette.gray400,
    textDisabled: OffhourPalette.gray500,
    primaryPressed: OffhourPalette.lime600,
    urgent: OffhourPalette.coral500,
    onUrgent: OffhourPalette.ink950,
    adSurface: OffhourPalette.ink850,
  );

  @override
  OffhourColors copyWith() => this;

  @override
  OffhourColors lerp(ThemeExtension<OffhourColors>? other, double t) => this;
}

/// 사용 예: context.colors.urgent
extension OffhourThemeX on BuildContext {
  OffhourColors get colors => Theme.of(this).extension<OffhourColors>()!;
}

ThemeData buildOffhourDarkTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: OffhourPalette.lime500,
    onPrimary: OffhourPalette.ink950,
    secondary: OffhourPalette.coral500,
    onSecondary: OffhourPalette.ink950,
    error: OffhourPalette.rose500,
    onError: OffhourPalette.ink950,
    surface: OffhourPalette.ink950,          // bg
    onSurface: OffhourPalette.gray50,        // text1
    onSurfaceVariant: OffhourPalette.gray300, // text2
    surfaceContainerLow: OffhourPalette.ink900,   // surface1
    surfaceContainer: OffhourPalette.ink900,
    surfaceContainerHigh: OffhourPalette.ink850,  // surface2
    surfaceContainerHighest: OffhourPalette.ink800, // surface3
    outline: OffhourPalette.ink600,          // borderStrong
    outlineVariant: OffhourPalette.ink700,   // border
    surfaceTint: Colors.transparent,
  );

  const tabular = [FontFeature.tabularFigures()];

  final textTheme = const TextTheme(
    headlineMedium: TextStyle(fontSize: 28, height: 36 / 28, fontWeight: FontWeight.w700, letterSpacing: -0.2), // display
    headlineSmall: TextStyle(fontSize: 22, height: 30 / 22, fontWeight: FontWeight.w700, letterSpacing: -0.2),  // titleLg
    titleLarge: TextStyle(fontSize: 18, height: 26 / 18, fontWeight: FontWeight.w600, letterSpacing: -0.2),     // titleMd
    titleMedium: TextStyle(fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w600),  // titleSm
    bodyLarge: TextStyle(fontSize: 15, height: 22 / 15, fontWeight: FontWeight.w400),    // bodyMd
    bodyMedium: TextStyle(fontSize: 13, height: 20 / 13, fontWeight: FontWeight.w400),   // bodySm
    labelLarge: TextStyle(fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w600),   // labelMd
    labelMedium: TextStyle(fontSize: 12, height: 16 / 12, fontWeight: FontWeight.w600, fontFeatures: tabular), // labelSm
    labelSmall: TextStyle(fontSize: 11, height: 14 / 11, fontWeight: FontWeight.w500, fontFeatures: tabular),  // caption
  ).apply(
    fontFamily: 'OffhourSans',
    bodyColor: OffhourPalette.gray50,
    displayColor: OffhourPalette.gray50,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: OffhourPalette.ink950,
    fontFamily: 'OffhourSans',
    textTheme: textTheme,
    extensions: const [OffhourColors.dark],
    appBarTheme: const AppBarTheme(
      backgroundColor: OffhourPalette.ink950,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: textTheme.labelLarge,
        disabledBackgroundColor: OffhourPalette.ink850,
        disabledForegroundColor: OffhourPalette.gray500,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 44),
        foregroundColor: OffhourPalette.gray50,
        side: const BorderSide(color: OffhourPalette.ink600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: OffhourPalette.ink900,
      selectedColor: OffhourPalette.lime500,
      labelStyle: textTheme.labelLarge?.copyWith(color: OffhourPalette.gray300),
      secondaryLabelStyle: textTheme.labelLarge?.copyWith(color: OffhourPalette.ink950),
      side: const BorderSide(color: OffhourPalette.ink700),
      shape: const StadiumBorder(),
      showCheckmark: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 64,
      backgroundColor: OffhourPalette.ink950,
      indicatorColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? OffhourPalette.lime500 : OffhourPalette.gray400,
          )),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => textTheme.labelMedium?.copyWith(
            color: s.contains(WidgetState.selected) ? OffhourPalette.gray50 : OffhourPalette.gray400,
          )),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: OffhourPalette.ink900,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: OffhourPalette.ink600,
      dragHandleSize: Size(36, 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: OffhourPalette.ink800,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: OffhourPalette.ink800,
      actionTextColor: OffhourPalette.lime500,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
    ),
    dividerTheme: const DividerThemeData(color: OffhourPalette.ink700, thickness: 1, space: 1),
  );
}
```

```dart
// main.dart
MaterialApp.router(
  theme: buildOffhourDarkTheme(),
  darkTheme: buildOffhourDarkTheme(),
  themeMode: ThemeMode.dark, // MVP는 다크 전용
  routerConfig: router,
);
```

> - `TextTheme`의 Material 이름(`headlineMedium` 등)과 이 문서의 토큰 이름(`display` 등)은 주석으로 짝지었습니다. 화면 코드에서는 `Theme.of(context).textTheme.titleMedium`처럼 Material 이름을 씁니다.
> - 위 코드는 Flutter 3.27 이상 기준입니다(`WidgetStateProperty`, `DialogThemeData`). 프로젝트 생성 후 `flutter analyze`로 버전에 맞는지 확인합니다.

---

## 14. 웹 (공유 페이지·랜딩)

공유 페이지(`/e/{id}`)와 랜딩도 같은 다크 톤을 씁니다. 앱과 웹이 같은 브랜드로 보이게 하기 위해서입니다.

```css
:root {
  color-scheme: dark;
  --bg: #0F0F12;
  --surface1: #1C1C22;
  --surface2: #24242B;
  --border: #2E2E36;
  --border-strong: #44444F;
  --text1: #F5F5F7;
  --text2: #A1A1AA;
  --text3: #8B8B94;
  --primary: #D4FF3A;
  --on-primary: #0F0F12;
  --urgent: #FF6B4A;
  --on-urgent: #0F0F12;
  --radius-md: 12px;
  --font: "Pretendard Variable", Pretendard, -apple-system, system-ui, sans-serif;
}
```

- `<meta name="theme-color" content="#0F0F12">` (모바일 브라우저 주소창 색).
- **미리보기 이미지(og:image, 1200×630)**: 왼쪽에 행사 대표 이미지(4:5), 오른쪽 `bg` 배경에 행사명(`text1`)·기간·지역(`text2`), 종료 임박이면 코랄 배지, 오른쪽 아래 라임 워드마크. 카카오톡 미리보기에서 오프아워 공유임을 알아보게 합니다.
- 웹 글꼴은 Pretendard 가변 글꼴 웹폰트를 쓰고 `font-display: swap`.

---

## 15. 변경 기록

- **v0.1 (2026-12-12)**: 다크 전용, 애시드 라임 `#D4FF3A` + 코랄 `#FF6B4A` 팔레트, Pretendard, 컴포넌트 규칙, Flutter 테마 코드, 웹 CSS 변수
