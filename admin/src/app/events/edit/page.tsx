import { Suspense } from "react";
import { EditEvent } from "./edit-event";

/** 정적 내보내기라 /events/[id] 대신 /events/edit?id= 를 씁니다 (docs/api.md 4-2절). */
export default function EditEventPage() {
  return (
    <section>
      <h1 className="mb-6 text-2xl font-bold">행사 수정</h1>
      <Suspense fallback={<p className="text-sm text-text3">불러오는 중…</p>}>
        <EditEvent />
      </Suspense>
    </section>
  );
}
