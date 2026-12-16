"use client";

/** 후보 분류 고르기 (팝업·박람회 후보 목록). 바꾸면 바로 저장되고, 다음 수집에서도 그대로 둡니다 */
export function CategorySelect<T extends string>({
  value,
  options,
  labels,
  disabled,
  onChange,
}: {
  value: T;
  options: readonly T[];
  labels: Record<T, string>;
  disabled?: boolean;
  onChange: (value: T) => void;
}) {
  return (
    <select
      value={value}
      disabled={disabled}
      onChange={(e) => onChange(e.target.value as T)}
      aria-label="분류"
      className="h-7 shrink-0 rounded-md border border-line bg-surface2 px-1.5 text-[12px] font-semibold text-text2 disabled:opacity-50"
    >
      {options.map((o) => (
        <option key={o} value={o}>
          {labels[o]}
        </option>
      ))}
    </select>
  );
}
