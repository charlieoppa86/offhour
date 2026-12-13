# 오프아워 관리자 웹

Next.js 정적 내보내기(`output: 'export'`) → Firebase Hosting `https://offhour-admin.web.app` (도메인 구입 후 `admin.offhour.app`). 배포: `npm run build` → 저장소 루트에서 `firebase deploy --only hosting:admin`. 설계는 [docs/api.md 4-2절](../docs/api.md).

```bash
cp .env.example .env.local         # Firebase 웹 앱(offhour-admin) 설정 값 채우기
npm install
npm run dev                         # http://localhost:3000
npm run build                       # → out/
```

- 로그인: Google 하나. `admin: true` 사용자 지정 클레임이 있어야 들어갈 수 있습니다.
- 행사 저장은 `adminSaveEvent`, 숨김·삭제는 `adminSetEventStatus` 함수로만 합니다 (Firestore 직접 수정 금지).
- 동적 경로 대신 검색 매개변수: `/events/edit?id={eventId}`
- 지역 코드는 저장소 루트 `shared/regions.json`을 읽습니다.
- 이 Next.js 버전은 학습 데이터와 다를 수 있으니 `node_modules/next/dist/docs/`를 먼저 확인하세요 (AGENTS.md).
