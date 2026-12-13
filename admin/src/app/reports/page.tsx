import { ReportList } from "./report-list";

/** ADM-04 신고 처리 (앱 SCR-015에서 들어온 정보 오류 신고). 앱은 "24시간 안에 고칠게요"라고 약속합니다. */
export default function ReportsPage() {
  return (
    <section>
      <h1 className="mb-6 text-2xl font-bold">신고 처리</h1>
      <ReportList />
    </section>
  );
}
