import 'event_summary.dart';

/// 행사 관심 분류 코드 (앱 홈 칩, 2026-12-26, db.md 2-1 `genres`).
/// 원본은 저장소 루트 shared/event-genres.ts (서버가 제목·장소 단어로 매기고 운영자가 고침) — 바꿀 때 함께 고칩니다.
/// 화면 이름은 l10n/labels.dart의 genreName.
abstract final class EventGenres {
  static const popup = [
    'fashion_beauty',
    'fnb',
    'entertainment',
    'living',
    'tech',
  ];
  static const exhibition = ['art', 'photo', 'craft', 'experience', 'history'];
  static const fair = ['art', 'living', 'food', 'family', 'beauty', 'hobby'];

  static List<String> of(EventCategory category) => switch (category) {
    EventCategory.popup => popup,
    EventCategory.exhibition => exhibition,
    EventCategory.fair => fair,
  };
}
