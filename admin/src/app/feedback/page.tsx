import { FeedbackList } from "./feedback-list";

/** ADM-06 피드백 (앱 설정 > 피드백 보내기). 읽고 "읽음" 표시만 합니다. */
export default function FeedbackPage() {
  return (
    <section>
      <h1 className="mb-6 text-2xl font-bold">피드백</h1>
      <FeedbackList />
    </section>
  );
}
