"use client";

import { useEffect, useRef, useState } from "react";
import {
  fileToBase64,
  MAX_UPLOAD_BYTES,
  prepareImage,
  UPLOAD_TYPES,
  VIA_LABELS,
  type PrepareImageRequest,
  type PrepareImageResult,
} from "@/lib/images";

type Status = { kind: "idle" | "busy" | "ok" | "error"; text: string };

/**
 * 대표 이미지 칸. 미리보기(4:5) + 주소 칸 + 파일 올리기 / 주소로 가져오기 / (묶음이면) 다시 찾기.
 * 가져온 이미지는 모두 우리 Storage에 복사돼, 원본 사이트가 바뀌어도 앱 이미지가 깨지지 않습니다.
 * autoGroupId가 있고 이미지가 비어 있으면 처음 열 때 자동으로 찾아 넣습니다.
 * autoUrl(박람회 후보의 전시장 포스터)이 있고 이미지가 비어 있으면 처음 열 때 그 이미지를 복사해 넣습니다.
 */
export function ImageField({ value, onChange, error, autoGroupId, autoUrl }: {
  value: string;
  onChange: (url: string) => void;
  error?: string;
  autoGroupId?: string;
  autoUrl?: string;
}) {
  const [status, setStatus] = useState<Status>({ kind: "idle", text: "" });
  const [draftUrl, setDraftUrl] = useState("");
  const [broken, setBroken] = useState(false);
  const fileRef = useRef<HTMLInputElement>(null);
  const autoTried = useRef(false);

  async function run(req: PrepareImageRequest, busyText: string): Promise<boolean> {
    setStatus({ kind: "busy", text: busyText });
    try {
      const res = await prepareImage(req);
      if (!res.imageUrl) {
        setStatus({ kind: "error", text: noImageText(res) });
        return false;
      }
      setBroken(false);
      onChange(res.imageUrl);
      setStatus({ kind: "ok", text: foundText(res) });
      return true;
    } catch (err) {
      setStatus({ kind: "error", text: `이미지를 가져오지 못했어요: ${(err as Error).message}` });
      return false;
    }
  }

  useEffect(() => {
    if (!autoGroupId || value || autoTried.current) return;
    autoTried.current = true;
    void run({ kind: "group", groupId: autoGroupId }, "대표 이미지를 찾는 중… (로고 검색 → 관련 기사 이미지)");
    // 처음 한 번만
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [autoGroupId]);

  useEffect(() => {
    if (!autoUrl || value || autoTried.current) return;
    autoTried.current = true;
    void run({ kind: "url", url: autoUrl }, "전시장 포스터를 가져오는 중…");
    // 처음 한 번만
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [autoUrl]);

  async function onFile(file: File | undefined) {
    if (!file) return;
    if (!UPLOAD_TYPES.includes(file.type)) return setStatus({ kind: "error", text: "JPG·PNG·WEBP·GIF만 올릴 수 있어요" });
    if (file.size > MAX_UPLOAD_BYTES) return setStatus({ kind: "error", text: "5MB 이하 이미지만 올릴 수 있어요" });
    const data = await fileToBase64(file);
    await run({ kind: "upload", type: file.type, data }, "올리는 중…");
    if (fileRef.current) fileRef.current.value = "";
  }

  const busy = status.kind === "busy";
  const button =
    "h-9 rounded-lg border border-line px-3 text-[13px] font-semibold text-text2 hover:border-primary disabled:opacity-50";

  return (
    <div className="block">
      <span className="mb-1.5 block text-sm font-semibold text-text2">대표 이미지 (4:5 권장)</span>
      <div className="flex gap-4">
        <div className="relative aspect-[4/5] w-32 shrink-0 overflow-hidden rounded-xl border border-line bg-surface2">
          {value && !broken ? (
            // 정적 내보내기라 next/image 최적화를 쓰지 않습니다
            // eslint-disable-next-line @next/next/no-img-element
            <img src={value} alt="대표 이미지 미리보기" className="h-full w-full object-cover" onError={() => setBroken(true)} />
          ) : (
            <span className="absolute inset-0 grid place-items-center px-2 text-center text-[12px] text-text3">
              {busy ? "찾는 중…" : value ? "미리보기를 열 수 없어요" : "이미지 없음"}
            </span>
          )}
        </div>
        <div className="min-w-0 flex-1 space-y-2">
          <div className="flex flex-wrap gap-2">
            <button type="button" className={button} disabled={busy} onClick={() => fileRef.current?.click()}>
              파일 올리기
            </button>
            {autoGroupId && (
              <button
                type="button"
                className={button}
                disabled={busy}
                onClick={() => run({ kind: "group", groupId: autoGroupId, again: true }, "다른 이미지를 찾는 중…")}
              >
                다시 찾기
              </button>
            )}
            {value && (
              <button type="button" className={button} disabled={busy} onClick={() => { onChange(""); setStatus({ kind: "idle", text: "" }); }}>
                지우기
              </button>
            )}
            <input
              ref={fileRef}
              type="file"
              accept={UPLOAD_TYPES.join(",")}
              className="hidden"
              onChange={(e) => onFile(e.target.files?.[0])}
            />
          </div>
          <div className="flex gap-2">
            <input
              type="url"
              value={draftUrl}
              onChange={(e) => setDraftUrl(e.target.value)}
              placeholder="이미지 주소 또는 공식 페이지 주소"
              className="h-9 min-w-0 flex-1 rounded-lg border border-line bg-surface2 px-3 text-[13px] text-text1 outline-none focus:border-primary"
            />
            <button
              type="button"
              className={button}
              disabled={busy || !/^https?:\/\//.test(draftUrl.trim())}
              onClick={() => run({ kind: "url", url: draftUrl.trim() }, "주소에서 가져오는 중…").then((ok) => ok && setDraftUrl(""))}
            >
              가져오기
            </button>
          </div>
          <p className="text-[12px] text-text3">
            페이지 주소를 넣으면 그 페이지의 대표 이미지를 가져와요. 모든 이미지는 우리 저장소에 복사돼요.
          </p>
          {value && (
            <p className="truncate text-[12px] text-text3" title={value}>
              저장될 주소: {value}
            </p>
          )}
          {status.text && (
            <p className={`text-[13px] ${status.kind === "error" ? "text-error" : status.kind === "ok" ? "text-primary" : "text-text2"}`}>
              {status.text}
            </p>
          )}
          {error && <p className="text-[13px] text-error">{error}</p>}
        </div>
      </div>
    </div>
  );
}

function foundText(res: PrepareImageResult): string {
  const via = res.via ? VIA_LABELS[res.via] : "";
  const note = res.searchError && res.via === "post" ? " (이미지 검색은 꺼져 있어 기사 이미지를 썼어요)" : "";
  return `${via}에서 가져왔어요${note}. 맞는지 확인해 주세요`;
}

function noImageText(res: PrepareImageResult): string {
  return res.searchError
    ? "이미지를 찾지 못했어요 (이미지 검색이 꺼져 있어요). 파일을 올리거나 주소를 넣어 주세요"
    : "이미지를 찾지 못했어요. 파일을 올리거나 주소를 넣어 주세요";
}
