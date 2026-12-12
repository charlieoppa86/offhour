import { Placeholder } from "@/components/placeholder";

export default function SubmissionsPage() {
  return (
    <Placeholder
      id="ADM-05"
      title="제보 처리"
      items={[
        "대기 제보 리스트 (submissions, status=pending)",
        "등록 시 adminResolveSubmission → 제보자 푸시",
      ]}
    />
  );
}
