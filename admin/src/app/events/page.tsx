import Link from "next/link";
import { Suspense } from "react";
import { EventList } from "./event-list";

/** 행사 목록 (docs/api.md 4-2절). 필터는 주소의 검색 매개변수에 담아 수정 후 뒤로 와도 유지합니다. */
export default function EventsPage() {
  return (
    <section>
      <div className="mb-6 flex items-center justify-between gap-4">
        <h1 className="text-2xl font-bold">행사 관리</h1>
        <Link
          href="/events/new"
          className="inline-flex h-11 shrink-0 items-center rounded-xl bg-primary px-5 text-sm font-semibold text-on-primary active:opacity-80"
        >
          새 행사 등록
        </Link>
      </div>
      <Suspense fallback={<p className="text-sm text-text3">불러오는 중…</p>}>
        <EventList />
      </Suspense>
    </section>
  );
}
