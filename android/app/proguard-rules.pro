# 출시 빌드 R8(코드 줄이기) 규칙. Flutter Gradle 플러그인이 기본 규칙(flutter_proguard_rules.pro)과 함께 이 파일을 읽습니다.

# Flutter 엔진·플러그인 (기본 keep 규칙)
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# Flutter 엔진이 참조하는 Play Core(지연 구성요소). 앱은 쓰지 않으므로 경고만 끔
-dontwarn com.google.android.play.core.**

# 사용 중인 라이브러리
# - Firebase(core·auth·firestore·analytics·crashlytics·messaging·remote_config): 라이브러리가 자체 규칙(consumer rules)을 포함
# - flutter_local_notifications 23: GSON 규칙을 GSON이 자동으로 제공 (v19부터). 알림 아이콘은 res/raw/keep.xml로 보존
# - google_mobile_ads(광고): 아직 쓰지 않음. 넣을 때 여기에 규칙 추가
