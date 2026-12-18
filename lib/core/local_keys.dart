/// 기기 저장소(shared_preferences) 키. prd.md 0-2절 LS 표와 번호를 맞춥니다.
/// LS-04(찜)·LS-09(기기 ID)는 Firestore SAVES·익명 로그인 UID로 옮겨 비워 둡니다.
/// LS-03(종류)·LS-13(기간)은 2026-12-14에 없앴습니다: 홈은 늘 팝업 탭·오늘로 열림.
abstract final class LocalKeys {
  static const onboardingDone = 'onboarding_done'; // LS-01
  static const selectedRegions = 'selected_regions'; // LS-02
  static const notifyEnabled = 'notify_enabled'; // LS-05
  static const notifyPromptShown = 'notify_prompt_shown'; // LS-06
  static const premiumApplied = 'premium_applied'; // LS-07
  static const reportLog = 'report_log'; // LS-08
  static const launchCount = 'launch_count'; // LS-10
  static const attPrompted = 'att_prompted'; // LS-11
  static const homeViewMode = 'home_view_mode'; // LS-12
  static const listSort = 'list_sort'; // LS-14
  static const pushInbox = 'push_inbox'; // LS-15 받은 알림함 (최근 30건)
  static const regionNewsEnabled =
      'region_news_enabled'; // LS-16 관심 지역 새 행사 알림 (기본 꺼짐)
  static const pushTopics = 'push_topics'; // LS-17 지금 구독 중인 토픽 (바뀐 것만 구독·해지)
  static const pushFidDay = 'push_fid_day'; // LS-18 푸시 주소를 마지막으로 저장한 날 (하루 1번)
  static const openingNotifyEnabled =
      'opening_notify_enabled'; // LS-19 오픈 전날 알림 (기본 켬, 2026-12-18)
  static const appLanguage =
      'app_language'; // LS-20 앱 언어 (없으면 기기 설정 따르기, 2026-12-18)
}
