import Link from "next/link";
import { Placeholder } from "@/components/placeholder";

export default function EventsPage() {
  return (
    <Placeholder
      id="행사 관리"
      title="행사 목록"
      items={[
        "행사 목록·검색 (종류·지역·상태 필터)",
        "행 선택 → /events/edit?id={eventId}",
        "숨김·삭제·복구: ADM-02 adminSetEventStatus",
      ]}
    >
      <Link
        href="/events/new"
        className="mt-6 inline-flex h-11 items-center rounded-xl bg-primary px-5 text-sm font-semibold text-on-primary"
      >
        새 행사 등록
      </Link>
    </Placeholder>
  );
}
