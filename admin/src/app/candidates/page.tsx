import { CandidateList } from "./candidate-list";

/** ADM-03 팝업 후보 (FN-02가 매주 월요일 네이버 블로그·뉴스에서 모음) */
export default function CandidatesPage() {
  return (
    <section>
      <h1 className="mb-6 text-2xl font-bold">팝업 후보</h1>
      <CandidateList />
    </section>
  );
}
