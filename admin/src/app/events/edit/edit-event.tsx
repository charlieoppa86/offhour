"use client";

import { doc, getDoc, getFirestore } from "firebase/firestore";
import { useSearchParams } from "next/navigation";
import { useEffect, useState } from "react";
import { EventForm } from "@/components/event-form";
import { emptyEventForm, type EventFormValues } from "@shared/event-schema";
import { getFirebaseApp } from "@/lib/firebase";
import type { StoredI18n } from "@/components/translation-fields";

type LoadState =
  | { kind: "loading" }
  | { kind: "error"; text: string }
  | { kind: "ready"; values: EventFormValues; i18n: StoredI18n };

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
        const values = {
          ...(Object.fromEntries(
            Object.keys(emptyEventForm).map((k) => [k, typeof d[k] === "string" ? d[k] : ""]),
          ) as unknown as EventFormValues),
          // 분류가 저장된 적 없으면 undefined → 폼이 제목으로 자동 선택
          genres: Array.isArray(d.genres) ? (d.genres as string[]) : undefined,
        };
        setLoad({ kind: "ready", values, i18n: { i18n: d.i18n, manual: d.i18nManual } });
      })
      .catch((err: Error) => setLoad({ kind: "error", text: err.message }));
  }, [id]);

  if (!id) return <p className="text-sm text-error">주소에 행사 ID(?id=)가 없어요</p>;
  if (load.kind === "loading") return <p className="text-sm text-text3">불러오는 중…</p>;
  if (load.kind === "error") return <p className="text-sm text-error">{load.text}</p>;
  return <EventForm eventId={id} initial={load.values} initialI18n={load.i18n} />;
}
