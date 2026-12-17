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
  fonts/                 OffhourSans 400·500·600·700 (Pretendard 서브셋, OFL)
```

지금은 온보딩 → 홈(캘린더 보기·날짜별 목록 시트·리스트 보기 + 찜 하트)이 동작하고, 나머지는 화면 ID만 보이는 자리 표시(`PlaceholderScreen`)입니다. 구조·성능 규칙은 [docs/architecture.md](docs/architecture.md).

## 출시 빌드

```bash
scripts/build-release.sh ios       # build/ios/ipa/*.ipa
scripts/build-release.sh android   # build/app/outputs/bundle/release/app-release.aab
scripts/build-release.sh all
```

- `--obfuscate --split-debug-info`로 빌드해 Dart 코드를 난독화하고 디버그 정보를 앱 밖으로 뺍니다 (앱 코드 9.0MB → 7.2MB).
- 빼낸 기호 파일은 `debug-info/<플랫폼>/<버전>/`에 남고(git 제외), 빌드 뒤 Crashlytics에 올려 오류 기록을 읽을 수 있게 합니다 (iOS는 아카이브의 dSYM을 `upload-symbols`로, Android는 `firebase crashlytics:symbols:upload`로. Android 쪽은 Java가 필요해 없으면 Android Studio의 Java를 씀). 올리기를 건너뛰려면 `SKIP_SYMBOLS_UPLOAD=1`.
- Android 출시 빌드는 Play Store 업로드 키로 서명합니다: `android/key.properties`(형식은 `android/key.properties.example`, git 제외)가 가리키는 `~/keys/offhour-upload-keystore.jks`. 파일이 없으면 디버그 키로 서명되어 Play Console에 올릴 수 없습니다. 키스토어와 비밀번호는 따로 백업합니다.
- 난독화하면 클래스 이름(`runtimeType.toString()`)이 바뀌므로 화면 문구·분석 이벤트 이름에 쓰지 않습니다.

## 법적 고지 (GitHub Pages)

- 원본: `legal/` (이용약관·개인정보 처리방침·데이터 출처). `main`에 올리면 `.github/workflows/legal-pages.yml`이 배포합니다.
- 주소: https://charlieoppa86.github.io/offhour/privacy/ (스토어 심사에 이 주소를 씁니다). 앱도 같은 주소를 앱 안 브라우저로 엽니다.
- 공개 전에 `[운영자 이름]`, `[문의 이메일]`, `[시행일]`, 데이터 출처의 이용 조건을 채웁니다. 문의 메일은 `lib/core/app_links.dart`의 `supportEmail`에도 넣습니다.

## Firebase

- 프로젝트: `offhour-2026` (Firestore 서울 `asia-northeast3`)
- 앱 설정: `lib/firebase_options.dart`, `android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist` (`flutterfire configure`로 생성, 공개돼도 되는 값)
- 보안 규칙·색인: `firestore.rules`, `firestore.indexes.json` → `firebase deploy --only firestore`
  - 규칙 테스트: `cd rules-test && npm install && npm test` (Firestore 에뮬레이터. Java 필요 — 없으면 Android Studio의 Java를 자동으로 씀)
- Cloud Functions: `functions/` (TypeScript, 서울 리전). `cd functions && npm test` → `firebase deploy --only functions`
  - 호출 함수(onCall)는 Cloud Run에 `allUsers` 호출 권한이 필요합니다. 새 함수를 배포했는데 403이 나면 확인하세요. 권한 확인은 함수 안의 `requireAdmin`이 합니다.
- 관리자 권한 주기: `cd scripts && npm install && npm run set-admin -- <이메일>` (처음 한 번 `gcloud auth application-default login` 필요)

## 남은 설정

1. **Firebase 콘솔에서 직접**: Authentication "시작하기" → 로그인 방법에서 **익명**, **Google** 사용 설정
2. **광고 (1차 업데이트)**: `google_mobile_ads`는 AdMob 앱 ID가 없으면 시작할 때 앱이 멈추므로, AdMob 앱을 만든 뒤 추가합니다 (api.md 3-5절).
3. **Cloud Functions 나머지**: 데이터 수집(FN-01~03, 외부 API 키 필요), ADM-03~07, 주소→좌표(카카오 로컬, `KAKAO_REST_KEY`)
4. **Should 패키지**: `firebase_messaging`, `add_2_calendar`는 해당 기능을 만들 때 추가합니다.
5. 앱 아이콘, 스플래시 로고 (`dart run flutter_native_splash:create`)
6. 출시 전 개발용 Firebase 프로젝트 분리 (dev/prod flavor)
