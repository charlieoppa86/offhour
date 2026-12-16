#!/usr/bin/env bash
# 출시 빌드: Dart 코드를 난독화(--obfuscate)하고 디버그 정보를 앱 밖으로 빼서(--split-debug-info) 앱 용량을 줄입니다.
# 빼낸 기호는 Crashlytics에 올려야 오류 기록(스택 트레이스)을 읽을 수 있으므로 빌드 뒤 바로 올립니다.
#   - iOS: 아카이브의 dSYM(App.framework.dSYM에 Dart 기호 포함)을 upload-symbols로 올림.
#          Xcode 마지막 빌드 단계(flutterfire upload-crashlytics-symbols)도 올리지만 결과가 보이지 않아 한 번 더 확인
#   - Android: debug-info 폴더를 Firebase CLI로 올림 (Java 필요 — 없으면 Android Studio의 Java를 씀)
# 기호 파일은 debug-info/<플랫폼>/<버전>/에 남깁니다 (git에는 넣지 않음, 지우지 마세요).
#
# 사용: scripts/build-release.sh ios        → build/ios/ipa/*.ipa
#       scripts/build-release.sh android    → build/app/outputs/bundle/release/app-release.aab
#       scripts/build-release.sh all
# 기호 올리기를 건너뛰려면: SKIP_SYMBOLS_UPLOAD=1 scripts/build-release.sh ios
# 빌드 번호(pubspec.yaml version의 + 뒤)는 스토어에 올린 것보다 커야 합니다.
# 준비: firebase login (Firebase CLI)
set -euo pipefail

cd "$(dirname "$0")/.."

# lib/firebase_options.dart의 앱 ID
IOS_APP_ID="1:589911135102:ios:475a15bee51450ac1d192f"
ANDROID_APP_ID="1:589911135102:android:e9518f022c5b264f1d192f"

# Firebase CLI의 Android 기호 올리기는 Java로 돎 (rules-test/run.sh와 같은 방식)
JBR="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
if ! java -version >/dev/null 2>&1 && [ -d "$JBR" ]; then
  export JAVA_HOME="$JBR"
  export PATH="$JBR/bin:$PATH"
fi

VERSION="$(grep -E '^version:' pubspec.yaml | awk '{print $2}')"
target="${1:-}"

build() {
  local platform="$1" app_id="$2"
  shift 2
  local symbols="debug-info/${platform}/${VERSION}"
  mkdir -p "$symbols"
  echo "▶ ${platform} ${VERSION} 빌드 (기호: ${symbols})"
  flutter build "$@" --release --obfuscate --split-debug-info="$symbols"
  if [ "${SKIP_SYMBOLS_UPLOAD:-0}" = "1" ]; then
    echo "  기호 올리기 건너뜀"
    return
  fi
  echo "▶ Crashlytics에 ${platform} 기호 올리기"
  if [ "$platform" = "ios" ]; then
    # --skip-dsym-validation: 코드 없는 Firebase 연결용 모듈(…Interop)의 빈 dSYM 경고를 끔
    ios/Pods/FirebaseCrashlytics/upload-symbols --skip-dsym-validation -gsp ios/Runner/GoogleService-Info.plist -p ios \
      build/ios/archive/Runner.xcarchive/dSYMs
  else
    firebase crashlytics:symbols:upload --app="$app_id" "$symbols"
  fi
}

case "$target" in
  ios) build ios "$IOS_APP_ID" ipa ;;
  android) build android "$ANDROID_APP_ID" appbundle ;;
  all)
    build ios "$IOS_APP_ID" ipa
    build android "$ANDROID_APP_ID" appbundle
    ;;
  *)
    echo "사용법: scripts/build-release.sh ios|android|all" >&2
    exit 1
    ;;
esac
