import { Suspense } from "react";
import { CandidateList } from "./candidate-list";

/** ADM-03 팝업 후보 (FN-02가 매주 월·목요일 네이버 블로그·뉴스에서 모음) */
export default function CandidatesPage() {
  return (
    <section>
      <h1 className="mb-6 text-2xl font-bold">팝업 후보</h1>
      {/* 등록을 마치고 돌아오면 ?registered= 안내 (useSearchParams는 정적 내보내기에서 Suspense 필요) */}
      <Suspense fallback={<p className="py-10 text-center text-sm text-text3">불러오는 중…</p>}>
        <CandidateList />
      </Suspense>
    </section>
  );
}
