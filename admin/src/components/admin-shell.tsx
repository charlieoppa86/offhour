"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import type { ReactNode } from "react";
import { useAuth } from "@/lib/auth";

/** ia.md 1-1 관리자 화면 */
const NAV = [
  { href: "/", label: "홈" },
  { href: "/events", label: "행사 관리" },
  { href: "/candidates", label: "팝업 후보" },
  { href: "/fair-candidates", label: "박람회 후보" },
  { href: "/reports", label: "신고 처리" },
  { href: "/submissions", label: "제보 처리" },
  { href: "/feedback", label: "피드백" },
  { href: "/featured", label: "주간 추천" },
  { href: "/push", label: "푸시 보내기" },
] as const;

function isActive(pathname: string, href: string) {
  return href === "/" ? pathname === "/" : pathname.startsWith(href);
}

function Centered({ children }: { children: ReactNode }) {
  return (
    <main className="flex min-h-screen flex-col items-center justify-center gap-4 px-5 text-center">
      <p className="text-sm font-semibold text-primary">오프아워 관리자</p>
      {children}
    </main>
  );
}

export function AdminShell({ children }: { children: ReactNode }) {
  const { state, signIn, signOut } = useAuth();
  const pathname = usePathname();

  if (state.status === "unconfigured") {
    return (
      <Centered>
        <h1 className="text-xl font-bold">Firebase 설정이 필요해요</h1>
        <p className="text-sm text-text2">
          admin/.env.example 을 복사해 .env.development 를 만들고 값을 채워 주세요.
        </p>
      </Centered>
    );
  }

  if (state.status === "loading") {
    return <Centered><p className="text-sm text-text3">확인 중…</p></Centered>;
  }

  if (state.status === "signedOut") {
    return (
      <Centered>
        <h1 className="text-xl font-bold">관리자 로그인</h1>
        <button
          onClick={() => signIn()}
          className="h-12 rounded-xl bg-primary px-6 text-sm font-semibold text-on-primary active:opacity-80"
        >
          Google로 로그인
        </button>
      </Centered>
    );
  }

  if (state.status === "forbidden") {
    return (
      <Centered>
        <h1 className="text-xl font-bold">권한이 없어요</h1>
        <p className="text-sm text-text2">
          {state.user.email} 계정에 관리자 권한이 없습니다. 개발자에게 이 UID를 전달해 주세요.
        </p>
        <code className="rounded-md bg-surface2 px-3 py-2 text-xs text-text2 select-all">{state.user.uid}</code>
        <button onClick={() => signOut()} className="text-sm text-text3 underline">
          다른 계정으로 로그인
        </button>
      </Centered>
    );
  }

  return (
    <div className="flex min-h-screen flex-col md:flex-row">
      {/* 넓은 화면: 왼쪽 메뉴 / 좁은 화면: 위쪽 가로 스크롤 메뉴 */}
      <nav className="sticky top-0 z-10 flex shrink-0 flex-col border-b border-line bg-bg md:h-screen md:w-56 md:border-r md:border-b-0">
        <div className="flex items-center justify-between px-5 py-4">
          <Link href="/" className="font-bold">
            오프아워 <span className="text-primary">관리자</span>
          </Link>
          <button onClick={() => signOut()} className="text-xs text-text3 md:hidden">
            로그아웃
          </button>
        </div>
        <ul className="flex gap-1 overflow-x-auto px-3 pb-3 md:flex-col md:overflow-visible">
          {NAV.map((item) => {
            const active = isActive(pathname, item.href);
            return (
              <li key={item.href} className="shrink-0">
                <Link
                  href={item.href}
                  className={`block rounded-full px-4 py-2 text-sm font-semibold md:rounded-xl ${
                    active ? "bg-primary text-on-primary" : "text-text2 hover:bg-surface1"
                  }`}
                >
                  {item.label}
                </Link>
              </li>
            );
          })}
        </ul>
        <div className="mt-auto hidden px-5 py-4 text-xs text-text3 md:block">
          <p className="truncate">{state.user.email}</p>
          <button onClick={() => signOut()} className="mt-1 underline">
            로그아웃
          </button>
        </div>
      </nav>
      <main className="flex-1 px-5 py-6 md:px-8">{children}</main>
    </div>
  );
}
