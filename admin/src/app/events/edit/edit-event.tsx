"use client";

import { doc, getDoc, getFirestore } from "firebase/firestore";
import { useSearchParams } from "next/navigation";
import { useEffect, useState } from "react";
import { EventForm } from "@/components/event-form";
import { emptyEventForm, type EventFormValues } from "@shared/event-schema";
import { getFirebaseApp } from "@/lib/firebase";

type LoadState =
  | { kind: "loading" }
  | { kind: "error"; text: string }
  | { kind: "ready"; values: EventFormValues };

export function EditEvent() {
  const id = useSearchParams().get("id");
  const [load, setLoad] = useState<LoadState>({ kind: "loading" });

  useEffect(() => {
    const app = getFirebaseApp();
    if (!id || !app) return;
    getDoc(doc(getFirestore(app), "events", id))
      .then((snap) => {
        if (!snap.exists()) return setLoad({ kind: "error", text: "행사를 찾지 못했어요" });
        const d = snap.data();
        const values = Object.fromEntries(
          Object.keys(emptyEventForm).map((k) => [k, typeof d[k] === "string" ? d[k] : ""]),
        ) as EventFormValues;
        setLoad({ kind: "ready", values });
      })
      .catch((err: Error) => setLoad({ kind: "error", text: err.message }));
  }, [id]);

  if (!id) return <p className="text-sm text-error">주소에 행사 ID(?id=)가 없어요</p>;
  if (load.kind === "loading") return <p className="text-sm text-text3">불러오는 중…</p>;
  if (load.kind === "error") return <p className="text-sm text-error">{load.text}</p>;
  return <EventForm eventId={id} initial={load.values} />;
}
