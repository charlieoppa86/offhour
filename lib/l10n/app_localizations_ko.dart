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
  String get regionYeouido => '여의도';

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

  @override
  String get linkInvalid => '링크 형식을 확인해 주세요';

  @override
  String get submitThanks => '제보 고마워요. 확인 후 등록할게요';

  @override
  String get submitFailed => '제보를 보내지 못했어요. 인터넷 연결을 확인해 주세요';

  @override
  String get submitTitle => '행사 제보';

  @override
  String get close => '닫기';

  @override
  String get submitIntro => '오프아워에 없는 팝업·전시·박람회를 알려주세요. 확인 후 등록하고 알려드릴게요';

  @override
  String get eventName => '행사 이름';

  @override
  String get eventNameHint => '예: ○○ 브랜드 성수 팝업';

  @override
  String get link => '링크';

  @override
  String get linkHint => '인스타그램이나 홈페이지 주소';

  @override
  String get regionOptional => '지역 (선택)';

  @override
  String get notSure => '잘 모르겠어요';

  @override
  String get submitButton => '제보하기';

  @override
  String get discardTitle => '작성 중인 내용이 사라져요';

  @override
  String get keepWriting => '계속 쓰기';

  @override
  String get leave => '나가기';

  @override
  String get docOpenFailed => '문서를 열지 못했어요. 인터넷 연결을 확인해 주세요';

  @override
  String get version => '버전';

  @override
  String get terms => '이용약관';

  @override
  String get privacyPolicy => '개인정보 처리방침';

  @override
  String get dataSources => '데이터 출처';

  @override
  String get openSourceLicenses => '오픈소스 라이선스';

  @override
  String get contactUs => '문의하기';

  @override
  String get contactSubject => '[오프아워 문의]';

  @override
  String contactBodyVersion(String version) {
    return '앱 버전: $version';
  }

  @override
  String get emailCopied => '메일 주소를 복사했어요';

  @override
  String get savedTitle => '내 캘린더';

  @override
  String get toVisit => '가볼 곳';

  @override
  String get periodChanged => '기간이 바뀌었어요';

  @override
  String get eventRemoved => '정보가 내려간 행사예요';

  @override
  String endedCount(int count) {
    return '끝난 행사 $count';
  }

  @override
  String get noSavedYet => '아직 찜한 곳이 없어요';

  @override
  String get noSavedHint => '캘린더에서 가고 싶은 곳을 찜해 보세요';

  @override
  String get goToCalendar => '캘린더 보러 가기';

  @override
  String get justNow => '방금';

  @override
  String minutesAgo(int minutes) {
    return '$minutes분 전';
  }

  @override
  String hoursAgo(int hours) {
    return '$hours시간 전';
  }

  @override
  String get yesterday => '어제';

  @override
  String get markAllRead => '모두 읽음';

  @override
  String get noInbox => '받은 알림이 없어요';

  @override
  String get reportThanks => '알려주셔서 고마워요. 확인 후 24시간 안에 고칠게요';

  @override
  String get reportTitle => '어떤 정보가 다른가요?';

  @override
  String get reportHint => '어떤 점이 다른지 알려주세요';

  @override
  String get reportSend => '알려주기';

  @override
  String get reportDuplicate => '오늘 이미 알려주셨어요. 확인하고 있어요';

  @override
  String get reasonPeriod => '기간이 달라요';

  @override
  String get reasonPlace => '장소가 달라요';

  @override
  String get reasonHours => '운영 시간이 달라요';

  @override
  String get reasonEnded => '이미 끝났어요';

  @override
  String get reasonOther => '기타';

  @override
  String get feedbackIntro => '불편한 점이나 바라는 점을 자유롭게 적어 주세요. 운영자에게 바로 전달돼요';

  @override
  String get feedbackHint => '예: 지도에서 길찾기가 바로 열렸으면 좋겠어요';

  @override
  String get feedbackFailed => '보내지 못했어요. 인터넷 연결을 확인하고 다시 시도해 주세요';

  @override
  String get send => '보내기';

  @override
  String get pushChannelName => '소식·공지';

  @override
  String get pushChannelDescription => '관심 지역 새 행사 소식과 오프아워 공지';

  @override
  String get view => '보기';

  @override
  String get newBadgeSemantics => '새로 열림';

  @override
  String get genreAll => '전체';

  @override
  String get genrePopupFashionBeauty => '패션/뷰티';

  @override
  String get genrePopupFnb => 'F&B';

  @override
  String get genrePopupEntertainment => '엔터테인먼트';

  @override
  String get genrePopupLiving => '리빙';

  @override
  String get genrePopupTech => 'IT/테크';

  @override
  String get genreExhibitionArt => '미술';

  @override
  String get genreExhibitionPhoto => '사진';

  @override
  String get genreExhibitionCraft => '디자인·공예';

  @override
  String get genreExhibitionExperience => '미디어아트·체험';

  @override
  String get genreExhibitionHistory => '역사·과학';

  @override
  String get genreFairArt => '아트·일러스트';

  @override
  String get genreFairLiving => '리빙·인테리어';

  @override
  String get genreFairFood => '푸드·음료';

  @override
  String get genreFairFamily => '반려동물·육아';

  @override
  String get genreFairBeauty => '뷰티·건강';

  @override
  String get genreFairHobby => '취미·게임';

  @override
  String get tabCategories => '카테고리';

  @override
  String categoriesScope(String regions) {
    return '$regions 기준 · 지금 열렸거나 곧 열리는 곳';
  }

  @override
  String get categoriesEmpty => '아직 분류된 행사가 없어요';

  @override
  String genreOpenNow(int count) {
    return '지금 열려 있는 곳 ($count)';
  }

  @override
  String genreUpcoming(int count) {
    return '곧 열리는 곳 ($count)';
  }

  @override
  String get genreEmpty => '지금 열렸거나 곧 열리는 곳이 없어요';
}
