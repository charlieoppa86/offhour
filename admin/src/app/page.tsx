import { Placeholder } from "@/components/placeholder";

export default function HomePage() {
  return (
    <Placeholder
      id="관리자 홈"
      title="이번 주 요약"
      items={[
        "ADM-07 adminWeeklyStats: 주간 찜 수(NSM), 출처별 행사 수, 후보→등록 비율",
        "미처리 신고·제보 수 → 각 화면 바로가기",
      ]}
    />
  );
}
