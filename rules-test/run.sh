#!/bin/sh
# Firestore 에뮬레이터를 띄워 firestore.rules를 검사합니다 (실제 프로젝트에는 접속하지 않음).
# 에뮬레이터는 Java가 필요합니다. 없으면 Android Studio에 들어 있는 Java를 씁니다.
set -e
cd "$(dirname "$0")"
if ! java -version >/dev/null 2>&1; then
  JBR="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
  if [ -x "$JBR/bin/java" ]; then
    export JAVA_HOME="$JBR"
    export PATH="$JBR/bin:$PATH"
  else
    echo "Java가 필요합니다: brew install openjdk@21 (또는 Android Studio 설치)" >&2
    exit 1
  fi
fi
# demo- 프로젝트 ID는 에뮬레이터 전용이라 실제 Firebase에 연결하지 않습니다.
exec firebase emulators:exec --only firestore --project demo-offhour "node --test"
