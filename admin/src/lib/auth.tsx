"use client";

import {
  GoogleAuthProvider,
  getAuth,
  onIdTokenChanged,
  signInWithPopup,
  signOut as fbSignOut,
  type User,
} from "firebase/auth";
import { createContext, useContext, useEffect, useState, type ReactNode } from "react";
import { getFirebaseApp } from "./firebase";

/**
 * 로그인은 Google 하나만 (docs/api.md 4-2절).
 * 화면의 권한 확인은 편의용이고, 실제 차단은 Cloud Functions·보안 규칙이 합니다.
 */
export type AuthState =
  | { status: "unconfigured" }
  | { status: "loading" }
  | { status: "signedOut" }
  | { status: "forbidden"; user: User }
  | { status: "admin"; user: User };

type AuthContextValue = {
  state: AuthState;
  signIn: () => Promise<void>;
  signOut: () => Promise<void>;
};

const AuthContext = createContext<AuthContextValue | null>(null);

export function AuthProvider({ children }: { children: ReactNode }) {
  const app = getFirebaseApp();
  const [state, setState] = useState<AuthState>(
    app ? { status: "loading" } : { status: "unconfigured" },
  );

  useEffect(() => {
    if (!app) return;
    return onIdTokenChanged(getAuth(app), async (user) => {
      if (!user) return setState({ status: "signedOut" });
      const token = await user.getIdTokenResult();
      setState(token.claims.admin === true ? { status: "admin", user } : { status: "forbidden", user });
    });
  }, [app]);

  const value: AuthContextValue = {
    state,
    signIn: async () => {
      if (!app) return;
      await signInWithPopup(getAuth(app), new GoogleAuthProvider());
    },
    signOut: async () => {
      if (!app) return;
      await fbSignOut(getAuth(app));
    },
  };

  return <AuthContext value={value}>{children}</AuthContext>;
}

export function useAuth(): AuthContextValue {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error("AuthProvider 안에서만 쓸 수 있습니다");
  return ctx;
}
