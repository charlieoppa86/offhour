// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get appName => '오프아워';

  @override
  String get tabHome => '홈';

  @override
  String get tabSaved => '찜한 곳';

  @override
  String get tabSettings => '설정';

  @override
  String get languageTitle => '언어';

  @override
  String get languageSystem => '기기 설정 따르기';

  @override
  String get categoryPopup => '팝업';

  @override
  String get categoryExhibition => '전시';

  @override
  String get categoryFair => '박람회';

  @override
  String get regionSeongsu => '성수';

  @override
  String get regionYongsan => '용산';

  @override
  String get regionHongdae => '홍대';

  @override
  String get regionHapjeong => '합정';

  @override
  String get regionSongpa => '송파';

  @override
  String get regionJongno => '종로';

  @override
  String get regionEuljiro => '을지로';

  @override
  String get regionApgujeong => '압구정';

  @override
  String get regionSinsa => '신사';

  @override
  String get regionSamseong => '삼성';

  @override
  String get regionGangnam => '강남';

  @override
  String get regionsAll => '전체 지역';

  @override
  String regionsTwo(String first, String second) {
    return '$first, $second';
  }

  @override
  String regionsMore(String first, int others) {
    return '$first 외 $others곳';
  }

  @override
  String get sortEnding => '종료 임박순';

  @override
  String get sortNewest => '새로 열린 순';

  @override
  String get filterFree => '무료만';

  @override
  String get filterWalkIn => '예약 없이 가능';

  @override
  String get entryWalkIn => '현장 입장';

  @override
  String get entryReservation => '예약 필수';

  @override
  String get entryReservationPreferred => '예약 우선';

  @override
  String get entryReservationPreferredDetail => '예약 우선 (현장 입장 가능)';

  @override
  String get admissionFree => '무료';

  @override
  String get admissionPaid => '유료';

  @override
  String countPlaces(int count) {
    return '$count곳';
  }

  @override
  String get today => '오늘';

  @override
  String get weekendTop => '주말';

  @override
  String get weekendMain => '토·일';

  @override
  String get thisWeekend => '이번 주말';

  @override
  String headingToday(String date) {
    return '오늘($date)';
  }

  @override
  String headingWeekend(String range) {
    return '이번 주말($range)';
  }

  @override
  String headingDate(String date, String weekday) {
    return '$date($weekday)';
  }

  @override
  String listHeading(String when, String category, int count) {
    return '$when 열려 있는 $category $count곳';
  }

  @override
  String listHeadingNoCount(String when, String category) {
    return '$when 열려 있는 $category';
  }

  @override
  String emptyOpenDay(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': '팝업이',
      'exhibition': '전시가',
      'fair': '박람회가',
      'other': '행사가',
    });
    return '이 날 열린 $_temp0 없어요';
  }

  @override
  String emptyOpenMonth(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': '팝업이',
      'exhibition': '전시가',
      'fair': '박람회가',
      'other': '행사가',
    });
    return '이번 달 열린 $_temp0 없어요';
  }

  @override
  String emptyFilteredDay(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': '팝업이',
      'exhibition': '전시가',
      'fair': '박람회가',
      'other': '행사가',
    });
    return '이 날 조건에 맞는 $_temp0 없어요';
  }

  @override
  String emptyFilteredMonth(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': '팝업이',
      'exhibition': '전시가',
      'fair': '박람회가',
      'other': '행사가',
    });
    return '이번 달 조건에 맞는 $_temp0 없어요';
  }

  @override
  String daySheetEmpty(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': '팝업이',
      'exhibition': '전시가',
      'fair': '박람회가',
      'other': '행사가',
    });
    return '이 날은 열린 $_temp0 없어요';
  }

  @override
  String get clearFilters => '조건 끄기';

  @override
  String seeCategory(String category) {
    return '$category 보기';
  }

  @override
  String get pastDate => '지난 날짜예요. 오늘 이후 날짜를 골라 주세요';

  @override
  String get prevMonth => '이전 달';

  @override
  String get nextMonth => '다음 달';

  @override
  String calendarDaySemantics(String date, int count) {
    return '$date, 행사 $count곳';
  }

  @override
  String get search => '검색';

  @override
  String changeRegionSemantics(String current) {
    return '지역 바꾸기, 지금 $current';
  }

  @override
  String get viewAsList => '리스트로 보기';

  @override
  String get viewAsCalendar => '캘린더로 보기';

  @override
  String get badgeEnded => '끝남';

  @override
  String badgeStartsIn(int days) {
    return '$days일 뒤 시작';
  }

  @override
  String get badgeEndsToday => '오늘 종료';

  @override
  String get offlineTitle => '인터넷 연결을 확인해 주세요';

  @override
  String get offlineBody => '연결되면 다시 시도해 주세요';

  @override
  String get retry => '다시 시도';

  @override
  String get loading => '불러오는 중';

  @override
  String get share => '공유하기';

  @override
  String get endedEvent => '끝난 행사예요';

  @override
  String get titleCopied => '행사명을 복사했어요';

  @override
  String get endingSoon => '곧 종료';

  @override
  String get address => '주소';

  @override
  String get addressCopied => '주소를 복사했어요';

  @override
  String get openingHours => '운영 시간';

  @override
  String get openingHoursUnknown => '운영 시간은 공식 페이지에서 확인해 주세요';

  @override
  String get entry => '입장';

  @override
  String get admission => '입장료';

  @override
  String get source => '정보 출처';

  @override
  String get directions => '길찾기';

  @override
  String get officialPage => '공식 페이지';

  @override
  String get reportWrongInfo => '정보가 달라요';

  @override
  String get whichMap => '어떤 지도로 열까요?';

  @override
  String get cancel => '취소';

  @override
  String get unsave => '찜 취소';

  @override
  String get save => '찜하기';

  @override
  String get eventNotFound => '찾을 수 없는 행사예요';

  @override
  String get eventNotFoundBody => '운영이 끝났거나 정보가 내려갔어요';

  @override
  String get removedFromSaved => '찜 목록에서 지웠어요';

  @override
  String get removeFromSaved => '찜 목록에서 지우기';

  @override
  String get goHome => '홈으로';

  @override
  String get mapNaver => '네이버 지도';

  @override
  String get mapKakao => '카카오맵';

  @override
  String get mapApple => 'Apple 지도';

  @override
  String get mapGoogle => 'Google 지도';

  @override
  String shareHeader(String title) {
    return '[오프아워] $title';
  }

  @override
  String shareMore(String url) {
    return '자세히 보기 👉 $url';
  }

  @override
  String get searchHint => '팝업, 전시, 박람회, 브랜드 검색';

  @override
  String get clearSearch => '검색어 지우기';

  @override
  String get searchTooShort => '두 글자 이상 입력해 주세요';

  @override
  String get searchIdleHint => '행사 이름이나 브랜드를 입력해 주세요';

  @override
  String get popularNow => '지금 많이 찜한 곳';

  @override
  String rankSemantics(int rank) {
    return '$rank위';
  }

  @override
  String searchNoResult(String query) {
    return '\'$query\' 행사가 아직 없어요';
  }

  @override
  String get searchNoResultBody => '알려주시면 확인하고 등록할게요';

  @override
  String get tellUs => '알려주세요';

  @override
  String get sectionOngoing => '진행 중';

  @override
  String get sectionUpcoming => '열릴 예정';

  @override
  String get sectionEnded => '끝났어요';

  @override
  String get notifications => '알림';

  @override
  String get on => '켜짐';

  @override
  String get off => '꺼짐';

  @override
  String get inbox => '받은 알림';

  @override
  String newNotifications(int count) {
    return '새 알림 $count';
  }

  @override
  String get interestRegions => '관심 지역';

  @override
  String get submitEvent => '행사 제보하기';

  @override
  String get sendFeedback => '피드백 보내기';

  @override
  String get feedbackSent => '피드백을 보냈어요. 고마워요';

  @override
  String get aboutApp => '앱 정보';

  @override
  String get chooseLanguage => '언어 선택';

  @override
  String get skip => '건너뛰기';

  @override
  String get onboardingRegionTitle => '주로 어디에서 놀아요?';

  @override
  String get onboardingRegionAllHint => '많이 고를수록 볼 곳도 많아져요';

  @override
  String get onboardingRegionHint => '고른 지역의 전시와 팝업을 먼저 보여드릴게요. 나중에 바꿀 수 있어요';

  @override
  String get startAllRegions => '전체 지역으로 시작하기';

  @override
  String startNRegions(int count) {
    return '$count개 지역으로 시작하기';
  }

  @override
  String get whichRegions => '어느 지역을 볼까요?';

  @override
  String get showAllRegions => '전체 지역 보기';

  @override
  String showNRegions(int count) {
    return '$count개 지역 보기';
  }

  @override
  String get tagline => '심심할 땐 여기로, 오프아워';

  @override
  String get notiChannelName => '찜한 행사 알림';

  @override
  String get notiChannelDescription => '찜한 행사가 열리기 전날과 끝나기 3일 전에 알려드려요';

  @override
  String get reminderEndingBody => '3일 뒤 끝나요. 놓치기 전에 다녀오세요';

  @override
  String get reminderOpeningBody => '내일 열려요. 첫날 놓치지 마세요';

  @override
  String get phoneNotificationsOff => '휴대폰 설정에서 오프아워 알림이 꺼져 있어요';

  @override
  String get openPhoneSettings => '휴대폰 설정 열기';

  @override
  String get endingReminderTitle => '끝나기 3일 전 알림';

  @override
  String get endingReminderSubtitle => '찜한 행사가 끝나기 3일 전 오전 10시에 알려드려요';

  @override
  String get notificationsTurnedOff => '알림을 껐어요';

  @override
  String get notificationsTurnedOn => '알림을 켰어요';

  @override
  String get openingReminderTitle => '오픈 전날 알림';

  @override
  String get openingReminderSubtitle => '찜한 행사가 시작 전이면 열리기 전날 오전 10시에 알려드려요';

  @override
  String get openingReminderOn => '오픈 전날 알림을 켰어요';

  @override
  String get openingReminderOff => '오픈 전날 알림을 껐어요';

  @override
  String get regionNewsTitle => '관심 지역 새 행사 알림';

  @override
  String regionNewsSubtitle(String regions) {
    return '$regions에 새 행사가 열리면 알려드려요. 광고성 정보가 포함될 수 있어요';
  }

  @override
  String get regionNewsOff => '관심 지역 알림을 껐어요';

  @override
  String get regionNewsOn => '관심 지역 알림을 켰어요';

  @override
  String get canTurnOnLater => '설정에서 언제든 켤 수 있어요';

  @override
  String get turnOnInPhoneSettings => '휴대폰 설정에서 알림을 켜 주세요';

  @override
  String get openSettings => '설정 열기';

  @override
  String get savedEndingSoon => '찜했어요. 곧 끝나니 서둘러 주세요';

  @override
  String get remindOpening => '열리기 전날 알려드릴게요';

  @override
  String get remindEnding => '끝나기 3일 전에 알려드릴게요';

  @override
  String get savedRemindOpening => '찜했어요. 열리기 전날 알려드릴게요';

  @override
  String get savedRemindEnding => '찜했어요. 끝나기 3일 전에 알려드릴게요';

  @override
  String get savedToast => '찜했어요';

  @override
  String get unsavedToast => '찜을 취소했어요';

  @override
  String get undo => '되돌리기';

  @override
  String get connectionUnstable => '연결이 불안정해요. 다시 시도해 주세요';

  @override
  String get promptTitle => '끝나기 전에 알려드릴까요?';

  @override
  String get promptBody =>
      '찜한 전시·팝업이 끝나기 3일 전, 아직 시작 전이면 열리기 전날 오전 10시에 알려드려요. 그 밖에는 제보 등록과 공지처럼 꼭 필요한 알림만 보내요';

  @override
  String get later => '나중에';

  @override
  String get getNotifications => '알림 받기';

  @override
  String get onboardingNotiTitle => '놓치지 않게 알려드릴까요?';

  @override
  String get onboardingNotiSub => '꼭 필요한 때만 보내요';

  @override
  String get reasonEnding => '찜한 전시·팝업이 끝나기 3일 전 오전 10시';

  @override
  String get reasonOpening => '찜한 팝업이 열리기 전날 오전 10시';

  @override
  String get reasonNews => '제보한 행사가 등록됐을 때, 오프아워 공지';

  @override
  String get regionNewsOptIn => '(선택) 관심 지역에 새 행사가 열리면 알려 주세요';

  @override
  String get regionNewsOptInSub => '광고성 정보가 포함될 수 있어요. 설정 > 알림에서 언제든 끌 수 있어요';
}
