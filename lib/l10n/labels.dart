import '../data/event_summary.dart';
import '../data/regions.dart';
import '../features/home/home_providers.dart';
import '../features/report/report_gateway.dart';
import 'app_localizations.dart';

/// 데이터 값(enum·지역 코드) → 화면 이름 (다국어, 2026-12-18).
/// 데이터 쪽 enum에는 한국어를 두지 않고, 화면에서 언어에 맞는 이름으로 바꿉니다.

extension EventCategoryLabel on EventCategory {
  String label(AppLocalizations l) => switch (this) {
    EventCategory.popup => l.categoryPopup,
    EventCategory.exhibition => l.categoryExhibition,
    EventCategory.fair => l.categoryFair,
  };
}

extension CategoryFilterLabel on CategoryFilter {
  String label(AppLocalizations l) => category.label(l);
}

extension ListSortLabel on ListSort {
  String label(AppLocalizations l) => switch (this) {
    ListSort.ending => l.sortEnding,
    ListSort.newest => l.sortNewest,
  };
}

extension ListFilterLabel on ListFilter {
  String label(AppLocalizations l) => switch (this) {
    ListFilter.free => l.filterFree,
    ListFilter.walkIn => l.filterWalkIn,
  };
}

extension EntryTypeLabel on EntryType {
  /// 목록 카드의 짧은 표시
  String label(AppLocalizations l) => switch (this) {
    EntryType.walkIn => l.entryWalkIn,
    EntryType.reservation => l.entryReservation,
    EntryType.reservationPreferred => l.entryReservationPreferred,
  };

  /// 상세 화면 문장
  String detail(AppLocalizations l) => switch (this) {
    EntryType.reservationPreferred => l.entryReservationPreferredDetail,
    _ => label(l),
  };
}

extension AdmissionLabel on Admission {
  String label(AppLocalizations l) => switch (this) {
    Admission.free => l.admissionFree,
    Admission.paid => l.admissionPaid,
  };
}

/// 관심 분류 이름 (종류마다 코드가 다름, data/event_genres.dart). 모르는 코드는 코드 그대로
String genreName(AppLocalizations l, EventCategory category, String code) =>
    switch ((category, code)) {
      (EventCategory.popup, 'fashion_beauty') => l.genrePopupFashionBeauty,
      (EventCategory.popup, 'fnb') => l.genrePopupFnb,
      (EventCategory.popup, 'entertainment') => l.genrePopupEntertainment,
      (EventCategory.popup, 'living') => l.genrePopupLiving,
      (EventCategory.popup, 'tech') => l.genrePopupTech,
      (EventCategory.exhibition, 'art') => l.genreExhibitionArt,
      (EventCategory.exhibition, 'photo') => l.genreExhibitionPhoto,
      (EventCategory.exhibition, 'craft') => l.genreExhibitionCraft,
      (EventCategory.exhibition, 'experience') => l.genreExhibitionExperience,
      (EventCategory.exhibition, 'history') => l.genreExhibitionHistory,
      (EventCategory.fair, 'art') => l.genreFairArt,
      (EventCategory.fair, 'living') => l.genreFairLiving,
      (EventCategory.fair, 'food') => l.genreFairFood,
      (EventCategory.fair, 'family') => l.genreFairFamily,
      (EventCategory.fair, 'beauty') => l.genreFairBeauty,
      (EventCategory.fair, 'hobby') => l.genreFairHobby,
      _ => code,
    };

/// 지역 이름 (코드를 모르면 코드 그대로)
String regionName(AppLocalizations l, String code) => switch (code) {
  'seongsu' => l.regionSeongsu,
  'yongsan' => l.regionYongsan,
  'hongdae' => l.regionHongdae,
  'hapjeong' => l.regionHapjeong,
  'yeouido' => l.regionYeouido,
  'songpa' => l.regionSongpa,
  'jongno' => l.regionJongno,
  'euljiro' => l.regionEuljiro,
  'apgujeong' => l.regionApgujeong,
  'sinsa' => l.regionSinsa,
  'samseong' => l.regionSamseong,
  'gangnam' => l.regionGangnam,
  _ => code,
};

/// 고른 지역 요약 (SCR-003 C-04): 없음 → "전체 지역", 1곳 → "성수", 2곳 → "성수, 용산", 3곳 이상 → "성수 외 2곳".
/// 순서는 [Regions.names] 순서로 고정.
String regionsSummary(AppLocalizations l, Iterable<String> codes) {
  final sorted = Regions.names.keys.where(codes.contains).toList();
  return switch (sorted.length) {
    0 => l.regionsAll,
    1 => regionName(l, sorted[0]),
    2 => l.regionsTwo(regionName(l, sorted[0]), regionName(l, sorted[1])),
    _ => l.regionsMore(regionName(l, sorted[0]), sorted.length - 1),
  };
}

extension ReportReasonLabel on ReportReason {
  String label(AppLocalizations l) => switch (this) {
    ReportReason.period => l.reasonPeriod,
    ReportReason.place => l.reasonPlace,
    ReportReason.hours => l.reasonHours,
    ReportReason.ended => l.reasonEnded,
    ReportReason.other => l.reasonOther,
  };
}
