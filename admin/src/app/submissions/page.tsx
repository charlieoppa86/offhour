import { SubmissionList } from "./submission-list";

/** ADM-05 제보 처리 (앱 SCR-016에서 들어온 행사 제보). 등록하면 제보자에게 알림이 갑니다. */
export default function SubmissionsPage() {
  return (
    <section>
      <h1 className="mb-6 text-2xl font-bold">제보 처리</h1>
      <SubmissionList />
    </section>
  );
}
