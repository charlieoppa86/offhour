import { Suspense } from "react";
import { NewEvent } from "./new-event";

/**
 * 새 행사 등록. 제보 처리(ADM-05)에서 오면 ?submission=, 팝업 후보(ADM-03)에서 오면 ?group=,
 * 박람회 후보(ADM-11)에서 오면 ?fair= 로 내용을 미리 채웁니다.
 */
export default function NewEventPage() {
  return (
    <section>
      <h1 className="mb-6 text-2xl font-bold">새 행사 등록</h1>
      <Suspense fallback={<p className="text-sm text-text3">불러오는 중…</p>}>
        <NewEvent />
      </Suspense>
    </section>
  );
}
