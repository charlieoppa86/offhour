import { Suspense } from "react";
import { NewEvent } from "./new-event";

/** 새 행사 등록. 제보 처리(ADM-05)에서 오면 ?submission= 으로 제보 내용을 미리 채웁니다. */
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
