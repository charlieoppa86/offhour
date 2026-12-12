/// 기기 저장소(shared_preferences) 키. prd.md 0-2절 LS 표와 번호를 맞춥니다.
/// LS-04(찜)·LS-09(기기 ID)는 Firestore SAVES·익명 로그인 UID로 옮겨 비워 둡니다.
abstract final class LocalKeys {
  static const onboardingDone = 'onboarding_done'; // LS-01
  static const selectedRegions = 'selected_regions'; // LS-02
  static const selectedCategory = 'selected_category'; // LS-03
  static const notifyEnabled = 'notify_enabled'; // LS-05
  static const notifyPromptShown = 'notify_prompt_shown'; // LS-06
  static const premiumApplied = 'premium_applied'; // LS-07
  static const reportLog = 'report_log'; // LS-08
  static const launchCount = 'launch_count'; // LS-10
  static const attPrompted = 'att_prompted'; // LS-11
  static const homeViewMode = 'home_view_mode'; // LS-12
  static const listPeriod = 'list_period'; // LS-13
  static const listSort = 'list_sort'; // LS-14
}
