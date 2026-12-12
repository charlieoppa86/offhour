import path from "node:path";
import type { NextConfig } from "next";

// 정적 내보내기 → admin/out 을 Firebase Hosting(admin 사이트)에 올립니다 (docs/api.md 4-2절).
// cacheComponents·partialPrefetching은 정적 내보내기에서 지원되지 않아 켜지 않습니다.
const nextConfig: NextConfig = {
  output: "export",
  turbopack: {
    // 저장소 루트의 shared/regions.json 을 가져오기 위해 루트를 한 단계 위로 둡니다.
    root: path.join(__dirname, ".."),
    rules: {
      "*.css": {
        loaders: ["@tailwindcss/turbopack"],
        as: "*.css",
      },
    },
  },
};

export default nextConfig;
