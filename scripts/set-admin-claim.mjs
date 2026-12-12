// 관리자 권한 주기/빼기 (docs/api.md 5-2 "관리자 계정 만들기").
// 준비: gcloud auth application-default login  (서비스 계정 키 파일은 만들지 않음)
// 사용: npm run set-admin -- someone@gmail.com
//       npm run set-admin -- someone@gmail.com --remove
import { initializeApp, applicationDefault } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";

const PROJECT_ID = "offhour-2026";
const [target, flag] = process.argv.slice(2);
if (!target) {
  console.error("사용법: npm run set-admin -- <이메일 또는 UID> [--remove]");
  process.exit(1);
}

initializeApp({ credential: applicationDefault(), projectId: PROJECT_ID });
const auth = getAuth();

const user = target.includes("@") ? await auth.getUserByEmail(target) : await auth.getUser(target);
const remove = flag === "--remove";
const claims = { ...(user.customClaims ?? {}) };
if (remove) delete claims.admin;
else claims.admin = true;

await auth.setCustomUserClaims(user.uid, claims);
console.log(`${user.email ?? user.uid}: admin ${remove ? "권한 해제" : "권한 부여"} 완료. 관리자 웹에서 다시 로그인하면 적용됩니다.`);
