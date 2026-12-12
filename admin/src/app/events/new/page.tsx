import { EventForm } from "@/components/event-form";

export default function NewEventPage() {
  return (
    <section>
      <h1 className="mb-6 text-2xl font-bold">새 행사 등록</h1>
      <EventForm />
    </section>
  );
}
