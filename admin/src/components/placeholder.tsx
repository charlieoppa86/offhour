import type { ReactNode } from "react";

/** 화면 구현 전 자리 표시. 실제 화면을 만들면 지웁니다. */
export function Placeholder({ id, title, items, children }: {
  id: string;
  title: string;
  items: string[];
  children?: ReactNode;
}) {
  return (
    <section className="max-w-3xl">
      <p className="text-xs font-semibold text-primary">{id}</p>
      <h1 className="mt-1 text-2xl font-bold">{title}</h1>
      <ul className="mt-6 space-y-2 rounded-xl bg-surface1 p-5 text-sm text-text2">
        {items.map((it) => (
          <li key={it}>• {it}</li>
        ))}
      </ul>
      {children}
    </section>
  );
}
