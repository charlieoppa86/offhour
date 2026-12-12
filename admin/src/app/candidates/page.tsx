import { Placeholder } from "@/components/placeholder";

export default function CandidatesPage() {
  return (
    <Placeholder
      id="ADM-03"
      title="팝업 후보"
      items={[
        "키워드별 후보 리스트 (popupCandidates, status=new 최신순)",
        "등록 → 행사 등록 폼에 제목·링크 채워 열기",
        "팝업 아님 / 중복 처리 (Firestore 직접 쓰기)",
      ]}
    />
  );
}
