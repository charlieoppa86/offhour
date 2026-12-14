import { PushForm } from "./push-form";

/** ADM-10 푸시 보내기. 공지(전체)·관심 지역 토픽 또는 한 사용자에게 보냅니다. */
export default function PushPage() {
  return (
    <section>
      <h1 className="mb-6 text-2xl font-bold">푸시 보내기</h1>
      <PushForm />
    </section>
  );
}
