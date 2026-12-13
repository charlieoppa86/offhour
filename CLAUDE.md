# 오프아워 (Offhour)

기획 문서는 `docs/`에 있습니다. 앱 코드를 쓰기 전에 **`docs/architecture.md`**(Riverpod 구조·리빌드 최소화·시작 속도 규칙)를 따릅니다.

- Flutter 3.50: Material은 `package:material_ui/material_ui.dart`로 가져옵니다.
- 정적 위젯은 모두 `const`. `flutter analyze` 경고 0, `flutter test` 통과가 기준입니다.
- 관리자 웹(`admin/`)은 Next.js 16 정적 내보내기입니다. 코드를 쓰기 전에 `admin/node_modules/next/dist/docs/`를 확인합니다.
- Cloud Functions(`functions/`)와 관리자 웹은 입력 검증을 `shared/event-schema.ts`로 함께 씁니다.
- `firestore.rules`나 앱·관리자 웹의 Firestore 읽기·쓰기 모양을 바꾸면 `rules-test`에서 `npm test`(에뮬레이터)를 돌립니다.
