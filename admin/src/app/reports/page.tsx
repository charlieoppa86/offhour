import { Placeholder } from "@/components/placeholder";

export default function ReportsPage() {
  return (
    <Placeholder
      id="ADM-04"
      title="신고 처리"
      items={[
        "미처리 신고 리스트 (reports, status=open)",
        "행사 수정으로 이동",
        "처리 완료 / 문제없음 표시",
      ]}
    />
  );
}
