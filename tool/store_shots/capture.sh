#!/usr/bin/env bash
# App Store 스크린샷 원본 캡처.
# 사용: tool/store_shots/capture.sh <시뮬레이터 UDID> <저장 폴더> [언어: ko en ja zh zh_Hant]
# 시뮬레이터를 켜고 상태 바를 9:41·배터리 가득으로 맞춘 뒤 시연 앱을 띄우고,
# 앱이 "SHOT:<이름>"을 출력할 때마다 화면을 <저장 폴더>/<이름>.png로 저장합니다.
set -euo pipefail
udid="$1"
out="$2"
lang="${3:-ko}"
mkdir -p "$out"
cd "$(dirname "$0")/../.."

xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" -b >/dev/null
xcrun simctl ui "$udid" appearance light
xcrun simctl status_bar "$udid" override --time "9:41" --dataNetwork wifi \
  --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 \
  --batteryState charged --batteryLevel 100

log="$out/run.log"
: >"$log"
flutter run -d "$udid" -t tool/store_shots/main.dart --dart-define=LANG="$lang" >"$log" 2>&1 &
pid=$!

seen=""
while kill -0 "$pid" 2>/dev/null; do
  for name in $(grep -o 'SHOT:[A-Za-z0-9_]*' "$log" | cut -d: -f2); do
    case " $seen " in *" $name "*) continue ;; esac
    seen="$seen $name"
    if [ "$name" = DONE ]; then
      kill "$pid" 2>/dev/null || true
      wait "$pid" 2>/dev/null || true
      xcrun simctl status_bar "$udid" clear
      echo "완료: $out"
      exit 0
    fi
    sleep 1
    xcrun simctl io "$udid" screenshot "$out/$name.png" >/dev/null 2>&1
    echo "저장: $name"
  done
  sleep 0.5
done
echo "앱이 끝나 버렸어요. $log 확인" >&2
exit 1
