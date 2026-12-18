import { initializeApp } from "firebase-admin/app";
import { setGlobalOptions } from "firebase-functions";

// 모든 함수: 서울 리전, 과다 실행 방지 (api.md 5절)
setGlobalOptions({ region: "asia-northeast3", maxInstances: 10 });
initializeApp();

export { adminSaveEvent, adminSetEventStatus } from "./admin/events";
export { adminPrepareImage } from "./admin/images";
export { adminSendPush } from "./admin/push";
export { adminResolveSubmission } from "./admin/submissions";
export { collectExhibitions } from "./jobs/collect-exhibitions";
export { collectPopupCandidates } from "./jobs/collect-popup-candidates";
export { ssrEvent } from "./web/share-page";
export { ssrList } from "./web/list-page";
export { rankPopular } from "./jobs/rank-popular";
export { collectFairCandidates } from "./jobs/collect-fair-candidates";
export { translateEvents } from "./jobs/translate-events";
