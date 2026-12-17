import { Suspense } from "react";
import { FairCandidateList } from "./fair-candidate-list";

/** ADM-11 박람회 후보 (FN-05가 매주 월·목요일 코엑스·세텍·킨텍스 공식 일정에서 모음) */
export default function FairCandidatesPage() {
  return (
    <section>
      <h1 className="mb-2 text-2xl font-bold">박람회 후보</h1>
      <p className="mb-6 text-sm text-text2">
        코엑스·세텍·킨텍스 공식 일정에서 앞으로 6개월 행사를 매주 월·목요일 아침에 모아요. 누구나 표를 사서 들어가는
        <b className="text-text1"> 소비자용 박람회</b>만 등록하고, 기업용 산업 전시·설명회는 &quot;박람회 아님&quot;으로 넘겨 주세요.
      </p>
      {/* 등록을 마치고 돌아오면 ?registered= 안내 (useSearchParams는 정적 내보내기에서 Suspense 필요) */}
      <Suspense fallback={<p className="py-10 text-center text-sm text-text3">불러오는 중…</p>}>
        <FairCandidateList />
      </Suspense>
    </section>
  );
}
