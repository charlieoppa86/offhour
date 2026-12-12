# 오프아워 (Offhour)

서울 팝업·전시, 놓치기 전에 캘린더로. 기획 문서는 [`docs/`](./docs)에 있습니다.

## 실행

```bash
flutter pub get
flutter run
```

- Flutter 3.50 (stable). Material 위젯은 `package:material_ui/material_ui.dart`로 가져옵니다.
- 번들 ID / 패키지명: `app.offhour`
- iOS 15.0 이상, Android minSdk 24 / compileSdk 37

## 폴더 구조

```
lib/
  main.dart              시작: 서울 시간대, 날짜 형식, 기기 저장소
  app/                   앱 루트, 라우터(ia.md 2절), 하단 탭 셸
  theme/                 offhour_theme.dart (DESIGN.md 13-2절)
  core/                  서울 시간 계산, 기기 저장소 키(LS-xx), 공용 provider
  shared/widgets/        공통 위젯 (CMP-xx)
  features/              화면별 코드 (splash, onboarding, ...)
assets/
  fonts/                 Pretendard 400·500·600·700 (OFL)
  legal/                 이용약관·개인정보 처리방침·데이터 출처 (본문 작성 필요)
```

지금 화면은 스플래시 → 온보딩 → 홈 흐름만 동작하고, 나머지는 화면 ID만 보이는 자리 표시(`PlaceholderScreen`)입니다.

## 남은 설정

1. **Firebase 연결** (api.md 0절)
   - 콘솔에서 `offhour-dev`, `offhour-prod` 프로젝트 생성 (Blaze 요금제, 예산 알림)
   - `flutterfire configure --project=offhour-dev`
   - `lib/main.dart`의 `Firebase.initializeApp` 주석 해제
   - dev/prod 빌드 종류(flavor) 나누기
2. **광고 (1차 업데이트)**: `google_mobile_ads`는 AdMob 앱 ID가 없으면 시작할 때 앱이 멈추므로, AdMob 앱을 만든 뒤 추가합니다 (api.md 3-5절).
3. **관리자 웹**: `admin/`에 Next.js(정적 내보내기)로 만듭니다. Google 로그인 + `admin` 권한 (api.md 4-2절).
4. **Should 패키지**: `firebase_messaging`, `add_2_calendar`는 해당 기능을 만들 때 추가합니다.
5. 앱 아이콘, 스플래시 로고 (`dart run flutter_native_splash:create`)
