import { getApps, initializeApp, type FirebaseApp } from "firebase/app";

// .env.development / .env.production 에 넣습니다 (.env.example 참고). 공개돼도 되는 값입니다.
const config = {
  apiKey: process.env.NEXT_PUBLIC_FIREBASE_API_KEY,
  authDomain: process.env.NEXT_PUBLIC_FIREBASE_AUTH_DOMAIN,
  projectId: process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID,
  appId: process.env.NEXT_PUBLIC_FIREBASE_APP_ID,
};

/** Cloud Functions 리전 (docs/api.md 5절) */
export const FUNCTIONS_REGION = "asia-northeast3";

export const isFirebaseConfigured = Boolean(config.apiKey && config.projectId && config.appId);

/** 설정이 없으면 null. 화면은 "Firebase 설정 필요" 안내를 보여줍니다. */
export function getFirebaseApp(): FirebaseApp | null {
  if (!isFirebaseConfigured) return null;
  return getApps()[0] ?? initializeApp(config);
}
