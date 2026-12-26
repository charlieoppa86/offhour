import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ja'),
    Locale('ko'),
    Locale('zh'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  ];

  /// 앱 이름 (한국어만 한글)
  ///
  /// In ko, this message translates to:
  /// **'오프아워'**
  String get appName;

  /// No description provided for @tabHome.
  ///
  /// In ko, this message translates to:
  /// **'홈'**
  String get tabHome;

  /// No description provided for @tabSaved.
  ///
  /// In ko, this message translates to:
  /// **'찜한 곳'**
  String get tabSaved;

  /// No description provided for @tabSettings.
  ///
  /// In ko, this message translates to:
  /// **'설정'**
  String get tabSettings;

  /// 설정의 언어 항목. 영어가 아니면 뒤에 · Language를 붙여 보여 줌
  ///
  /// In ko, this message translates to:
  /// **'언어'**
  String get languageTitle;

  /// No description provided for @languageSystem.
  ///
  /// In ko, this message translates to:
  /// **'기기 설정 따르기'**
  String get languageSystem;

  /// No description provided for @categoryPopup.
  ///
  /// In ko, this message translates to:
  /// **'팝업'**
  String get categoryPopup;

  /// No description provided for @categoryExhibition.
  ///
  /// In ko, this message translates to:
  /// **'전시'**
  String get categoryExhibition;

  /// No description provided for @categoryFair.
  ///
  /// In ko, this message translates to:
  /// **'박람회'**
  String get categoryFair;

  /// No description provided for @regionSeongsu.
  ///
  /// In ko, this message translates to:
  /// **'성수'**
  String get regionSeongsu;

  /// No description provided for @regionYongsan.
  ///
  /// In ko, this message translates to:
  /// **'용산'**
  String get regionYongsan;

  /// No description provided for @regionHongdae.
  ///
  /// In ko, this message translates to:
  /// **'홍대'**
  String get regionHongdae;

  /// No description provided for @regionHapjeong.
  ///
  /// In ko, this message translates to:
  /// **'합정'**
  String get regionHapjeong;

  /// No description provided for @regionYeouido.
  ///
  /// In ko, this message translates to:
  /// **'여의도'**
  String get regionYeouido;

  /// No description provided for @regionSongpa.
  ///
  /// In ko, this message translates to:
  /// **'송파'**
  String get regionSongpa;

  /// No description provided for @regionJongno.
  ///
  /// In ko, this message translates to:
  /// **'종로'**
  String get regionJongno;

  /// No description provided for @regionEuljiro.
  ///
  /// In ko, this message translates to:
  /// **'을지로'**
  String get regionEuljiro;

  /// No description provided for @regionApgujeong.
  ///
  /// In ko, this message translates to:
  /// **'압구정'**
  String get regionApgujeong;

  /// No description provided for @regionSinsa.
  ///
  /// In ko, this message translates to:
  /// **'신사'**
  String get regionSinsa;

  /// No description provided for @regionSamseong.
  ///
  /// In ko, this message translates to:
  /// **'삼성'**
  String get regionSamseong;

  /// No description provided for @regionGangnam.
  ///
  /// In ko, this message translates to:
  /// **'강남'**
  String get regionGangnam;

  /// No description provided for @regionsAll.
  ///
  /// In ko, this message translates to:
  /// **'전체 지역'**
  String get regionsAll;

  /// No description provided for @regionsTwo.
  ///
  /// In ko, this message translates to:
  /// **'{first}, {second}'**
  String regionsTwo(String first, String second);

  /// No description provided for @regionsMore.
  ///
  /// In ko, this message translates to:
  /// **'{first} 외 {others}곳'**
  String regionsMore(String first, int others);

  /// No description provided for @sortEnding.
  ///
  /// In ko, this message translates to:
  /// **'종료 임박순'**
  String get sortEnding;

  /// No description provided for @sortNewest.
  ///
  /// In ko, this message translates to:
  /// **'새로 열린 순'**
  String get sortNewest;

  /// No description provided for @filterFree.
  ///
  /// In ko, this message translates to:
  /// **'무료만'**
  String get filterFree;

  /// No description provided for @filterWalkIn.
  ///
  /// In ko, this message translates to:
  /// **'예약 없이 가능'**
  String get filterWalkIn;

  /// No description provided for @entryWalkIn.
  ///
  /// In ko, this message translates to:
  /// **'현장 입장'**
  String get entryWalkIn;

  /// No description provided for @entryReservation.
  ///
  /// In ko, this message translates to:
  /// **'예약 필수'**
  String get entryReservation;

  /// No description provided for @entryReservationPreferred.
  ///
  /// In ko, this message translates to:
  /// **'예약 우선'**
  String get entryReservationPreferred;

  /// No description provided for @entryReservationPreferredDetail.
  ///
  /// In ko, this message translates to:
  /// **'예약 우선 (현장 입장 가능)'**
  String get entryReservationPreferredDetail;

  /// No description provided for @admissionFree.
  ///
  /// In ko, this message translates to:
  /// **'무료'**
  String get admissionFree;

  /// No description provided for @admissionPaid.
  ///
  /// In ko, this message translates to:
  /// **'유료'**
  String get admissionPaid;

  /// No description provided for @countPlaces.
  ///
  /// In ko, this message translates to:
  /// **'{count}곳'**
  String countPlaces(int count);

  /// No description provided for @today.
  ///
  /// In ko, this message translates to:
  /// **'오늘'**
  String get today;

  /// No description provided for @weekendTop.
  ///
  /// In ko, this message translates to:
  /// **'주말'**
  String get weekendTop;

  /// No description provided for @weekendMain.
  ///
  /// In ko, this message translates to:
  /// **'토·일'**
  String get weekendMain;

  /// No description provided for @thisWeekend.
  ///
  /// In ko, this message translates to:
  /// **'이번 주말'**
  String get thisWeekend;

  /// No description provided for @headingToday.
  ///
  /// In ko, this message translates to:
  /// **'오늘({date})'**
  String headingToday(String date);

  /// No description provided for @headingWeekend.
  ///
  /// In ko, this message translates to:
  /// **'이번 주말({range})'**
  String headingWeekend(String range);

  /// No description provided for @headingDate.
  ///
  /// In ko, this message translates to:
  /// **'{date}({weekday})'**
  String headingDate(String date, String weekday);

  /// No description provided for @listHeading.
  ///
  /// In ko, this message translates to:
  /// **'{when} 열려 있는 {category} {count}곳'**
  String listHeading(String when, String category, int count);

  /// No description provided for @listHeadingNoCount.
  ///
  /// In ko, this message translates to:
  /// **'{when} 열려 있는 {category}'**
  String listHeadingNoCount(String when, String category);

  /// No description provided for @emptyOpenDay.
  ///
  /// In ko, this message translates to:
  /// **'이 날 열린 {category, select, popup{팝업이} exhibition{전시가} fair{박람회가} other{행사가}} 없어요'**
  String emptyOpenDay(String category);

  /// No description provided for @emptyOpenMonth.
  ///
  /// In ko, this message translates to:
  /// **'이번 달 열린 {category, select, popup{팝업이} exhibition{전시가} fair{박람회가} other{행사가}} 없어요'**
  String emptyOpenMonth(String category);

  /// No description provided for @emptyFilteredDay.
  ///
  /// In ko, this message translates to:
  /// **'이 날 조건에 맞는 {category, select, popup{팝업이} exhibition{전시가} fair{박람회가} other{행사가}} 없어요'**
  String emptyFilteredDay(String category);

  /// No description provided for @emptyFilteredMonth.
  ///
  /// In ko, this message translates to:
  /// **'이번 달 조건에 맞는 {category, select, popup{팝업이} exhibition{전시가} fair{박람회가} other{행사가}} 없어요'**
  String emptyFilteredMonth(String category);

  /// No description provided for @daySheetEmpty.
  ///
  /// In ko, this message translates to:
  /// **'이 날은 열린 {category, select, popup{팝업이} exhibition{전시가} fair{박람회가} other{행사가}} 없어요'**
  String daySheetEmpty(String category);

  /// No description provided for @clearFilters.
  ///
  /// In ko, this message translates to:
  /// **'조건 끄기'**
  String get clearFilters;

  /// No description provided for @seeCategory.
  ///
  /// In ko, this message translates to:
  /// **'{category} 보기'**
  String seeCategory(String category);

  /// No description provided for @pastDate.
  ///
  /// In ko, this message translates to:
  /// **'지난 날짜예요. 오늘 이후 날짜를 골라 주세요'**
  String get pastDate;

  /// No description provided for @prevMonth.
  ///
  /// In ko, this message translates to:
  /// **'이전 달'**
  String get prevMonth;

  /// No description provided for @nextMonth.
  ///
  /// In ko, this message translates to:
  /// **'다음 달'**
  String get nextMonth;

  /// No description provided for @calendarDaySemantics.
  ///
  /// In ko, this message translates to:
  /// **'{date}, 행사 {count}곳'**
  String calendarDaySemantics(String date, int count);

  /// No description provided for @search.
  ///
  /// In ko, this message translates to:
  /// **'검색'**
  String get search;

  /// No description provided for @changeRegionSemantics.
  ///
  /// In ko, this message translates to:
  /// **'지역 바꾸기, 지금 {current}'**
  String changeRegionSemantics(String current);

  /// No description provided for @viewAsList.
  ///
  /// In ko, this message translates to:
  /// **'리스트로 보기'**
  String get viewAsList;

  /// No description provided for @viewAsCalendar.
  ///
  /// In ko, this message translates to:
  /// **'캘린더로 보기'**
  String get viewAsCalendar;

  /// No description provided for @badgeEnded.
  ///
  /// In ko, this message translates to:
  /// **'끝남'**
  String get badgeEnded;

  /// No description provided for @badgeStartsIn.
  ///
  /// In ko, this message translates to:
  /// **'{days}일 뒤 시작'**
  String badgeStartsIn(int days);

  /// No description provided for @badgeEndsToday.
  ///
  /// In ko, this message translates to:
  /// **'오늘 종료'**
  String get badgeEndsToday;

  /// No description provided for @offlineTitle.
  ///
  /// In ko, this message translates to:
  /// **'인터넷 연결을 확인해 주세요'**
  String get offlineTitle;

  /// No description provided for @offlineBody.
  ///
  /// In ko, this message translates to:
  /// **'연결되면 다시 시도해 주세요'**
  String get offlineBody;

  /// No description provided for @retry.
  ///
  /// In ko, this message translates to:
  /// **'다시 시도'**
  String get retry;

  /// No description provided for @loading.
  ///
  /// In ko, this message translates to:
  /// **'불러오는 중'**
  String get loading;

  /// No description provided for @share.
  ///
  /// In ko, this message translates to:
  /// **'공유하기'**
  String get share;

  /// No description provided for @endedEvent.
  ///
  /// In ko, this message translates to:
  /// **'끝난 행사예요'**
  String get endedEvent;

  /// No description provided for @titleCopied.
  ///
  /// In ko, this message translates to:
  /// **'행사명을 복사했어요'**
  String get titleCopied;

  /// No description provided for @endingSoon.
  ///
  /// In ko, this message translates to:
  /// **'곧 종료'**
  String get endingSoon;

  /// No description provided for @address.
  ///
  /// In ko, this message translates to:
  /// **'주소'**
  String get address;

  /// No description provided for @addressCopied.
  ///
  /// In ko, this message translates to:
  /// **'주소를 복사했어요'**
  String get addressCopied;

  /// No description provided for @openingHours.
  ///
  /// In ko, this message translates to:
  /// **'운영 시간'**
  String get openingHours;

  /// No description provided for @openingHoursUnknown.
  ///
  /// In ko, this message translates to:
  /// **'운영 시간은 공식 페이지에서 확인해 주세요'**
  String get openingHoursUnknown;

  /// No description provided for @entry.
  ///
  /// In ko, this message translates to:
  /// **'입장'**
  String get entry;

  /// No description provided for @admission.
  ///
  /// In ko, this message translates to:
  /// **'입장료'**
  String get admission;

  /// No description provided for @source.
  ///
  /// In ko, this message translates to:
  /// **'정보 출처'**
  String get source;

  /// No description provided for @directions.
  ///
  /// In ko, this message translates to:
  /// **'길찾기'**
  String get directions;

  /// No description provided for @officialPage.
  ///
  /// In ko, this message translates to:
  /// **'공식 페이지'**
  String get officialPage;

  /// No description provided for @reportWrongInfo.
  ///
  /// In ko, this message translates to:
  /// **'정보가 달라요'**
  String get reportWrongInfo;

  /// No description provided for @whichMap.
  ///
  /// In ko, this message translates to:
  /// **'어떤 지도로 열까요?'**
  String get whichMap;

  /// No description provided for @cancel.
  ///
  /// In ko, this message translates to:
  /// **'취소'**
  String get cancel;

  /// No description provided for @unsave.
  ///
  /// In ko, this message translates to:
  /// **'찜 취소'**
  String get unsave;

  /// No description provided for @save.
  ///
  /// In ko, this message translates to:
  /// **'찜하기'**
  String get save;

  /// No description provided for @eventNotFound.
  ///
  /// In ko, this message translates to:
  /// **'찾을 수 없는 행사예요'**
  String get eventNotFound;

  /// No description provided for @eventNotFoundBody.
  ///
  /// In ko, this message translates to:
  /// **'운영이 끝났거나 정보가 내려갔어요'**
  String get eventNotFoundBody;

  /// No description provided for @removedFromSaved.
  ///
  /// In ko, this message translates to:
  /// **'찜 목록에서 지웠어요'**
  String get removedFromSaved;

  /// No description provided for @removeFromSaved.
  ///
  /// In ko, this message translates to:
  /// **'찜 목록에서 지우기'**
  String get removeFromSaved;

  /// No description provided for @goHome.
  ///
  /// In ko, this message translates to:
  /// **'홈으로'**
  String get goHome;

  /// No description provided for @mapNaver.
  ///
  /// In ko, this message translates to:
  /// **'네이버 지도'**
  String get mapNaver;

  /// No description provided for @mapKakao.
  ///
  /// In ko, this message translates to:
  /// **'카카오맵'**
  String get mapKakao;

  /// No description provided for @mapApple.
  ///
  /// In ko, this message translates to:
  /// **'Apple 지도'**
  String get mapApple;

  /// No description provided for @mapGoogle.
  ///
  /// In ko, this message translates to:
  /// **'Google 지도'**
  String get mapGoogle;

  /// No description provided for @shareHeader.
  ///
  /// In ko, this message translates to:
  /// **'[오프아워] {title}'**
  String shareHeader(String title);

  /// No description provided for @shareMore.
  ///
  /// In ko, this message translates to:
  /// **'자세히 보기 👉 {url}'**
  String shareMore(String url);

  /// No description provided for @searchHint.
  ///
  /// In ko, this message translates to:
  /// **'팝업, 전시, 박람회, 브랜드 검색'**
  String get searchHint;

  /// No description provided for @clearSearch.
  ///
  /// In ko, this message translates to:
  /// **'검색어 지우기'**
  String get clearSearch;

  /// No description provided for @searchTooShort.
  ///
  /// In ko, this message translates to:
  /// **'두 글자 이상 입력해 주세요'**
  String get searchTooShort;

  /// No description provided for @searchIdleHint.
  ///
  /// In ko, this message translates to:
  /// **'행사 이름이나 브랜드를 입력해 주세요'**
  String get searchIdleHint;

  /// No description provided for @popularNow.
  ///
  /// In ko, this message translates to:
  /// **'지금 많이 찜한 곳'**
  String get popularNow;

  /// No description provided for @rankSemantics.
  ///
  /// In ko, this message translates to:
  /// **'{rank}위'**
  String rankSemantics(int rank);

  /// No description provided for @searchNoResult.
  ///
  /// In ko, this message translates to:
  /// **'\'{query}\' 행사가 아직 없어요'**
  String searchNoResult(String query);

  /// No description provided for @searchNoResultBody.
  ///
  /// In ko, this message translates to:
  /// **'알려주시면 확인하고 등록할게요'**
  String get searchNoResultBody;

  /// No description provided for @tellUs.
  ///
  /// In ko, this message translates to:
  /// **'알려주세요'**
  String get tellUs;

  /// No description provided for @sectionOngoing.
  ///
  /// In ko, this message translates to:
  /// **'진행 중'**
  String get sectionOngoing;

  /// No description provided for @sectionUpcoming.
  ///
  /// In ko, this message translates to:
  /// **'열릴 예정'**
  String get sectionUpcoming;

  /// No description provided for @sectionEnded.
  ///
  /// In ko, this message translates to:
  /// **'끝났어요'**
  String get sectionEnded;

  /// No description provided for @notifications.
  ///
  /// In ko, this message translates to:
  /// **'알림'**
  String get notifications;

  /// No description provided for @on.
  ///
  /// In ko, this message translates to:
  /// **'켜짐'**
  String get on;

  /// No description provided for @off.
  ///
  /// In ko, this message translates to:
  /// **'꺼짐'**
  String get off;

  /// No description provided for @inbox.
  ///
  /// In ko, this message translates to:
  /// **'받은 알림'**
  String get inbox;

  /// No description provided for @newNotifications.
  ///
  /// In ko, this message translates to:
  /// **'새 알림 {count}'**
  String newNotifications(int count);

  /// No description provided for @interestRegions.
  ///
  /// In ko, this message translates to:
  /// **'관심 지역'**
  String get interestRegions;

  /// No description provided for @submitEvent.
  ///
  /// In ko, this message translates to:
  /// **'행사 제보하기'**
  String get submitEvent;

  /// No description provided for @sendFeedback.
  ///
  /// In ko, this message translates to:
  /// **'피드백 보내기'**
  String get sendFeedback;

  /// No description provided for @feedbackSent.
  ///
  /// In ko, this message translates to:
  /// **'피드백을 보냈어요. 고마워요'**
  String get feedbackSent;

  /// No description provided for @aboutApp.
  ///
  /// In ko, this message translates to:
  /// **'앱 정보'**
  String get aboutApp;

  /// No description provided for @chooseLanguage.
  ///
  /// In ko, this message translates to:
  /// **'언어 선택'**
  String get chooseLanguage;

  /// No description provided for @skip.
  ///
  /// In ko, this message translates to:
  /// **'건너뛰기'**
  String get skip;

  /// No description provided for @onboardingRegionTitle.
  ///
  /// In ko, this message translates to:
  /// **'주로 어디에서 놀아요?'**
  String get onboardingRegionTitle;

  /// No description provided for @onboardingRegionAllHint.
  ///
  /// In ko, this message translates to:
  /// **'많이 고를수록 볼 곳도 많아져요'**
  String get onboardingRegionAllHint;

  /// No description provided for @onboardingRegionHint.
  ///
  /// In ko, this message translates to:
  /// **'고른 지역의 전시와 팝업을 먼저 보여드릴게요. 나중에 바꿀 수 있어요'**
  String get onboardingRegionHint;

  /// No description provided for @startAllRegions.
  ///
  /// In ko, this message translates to:
  /// **'전체 지역으로 시작하기'**
  String get startAllRegions;

  /// No description provided for @startNRegions.
  ///
  /// In ko, this message translates to:
  /// **'{count}개 지역으로 시작하기'**
  String startNRegions(int count);

  /// No description provided for @whichRegions.
  ///
  /// In ko, this message translates to:
  /// **'어느 지역을 볼까요?'**
  String get whichRegions;

  /// No description provided for @showAllRegions.
  ///
  /// In ko, this message translates to:
  /// **'전체 지역 보기'**
  String get showAllRegions;

  /// No description provided for @showNRegions.
  ///
  /// In ko, this message translates to:
  /// **'{count}개 지역 보기'**
  String showNRegions(int count);

  /// No description provided for @tagline.
  ///
  /// In ko, this message translates to:
  /// **'심심할 땐 여기로, 오프아워'**
  String get tagline;

  /// No description provided for @notiChannelName.
  ///
  /// In ko, this message translates to:
  /// **'찜한 행사 알림'**
  String get notiChannelName;

  /// No description provided for @notiChannelDescription.
  ///
  /// In ko, this message translates to:
  /// **'찜한 행사가 열리기 전날과 끝나기 3일 전에 알려드려요'**
  String get notiChannelDescription;

  /// No description provided for @reminderEndingBody.
  ///
  /// In ko, this message translates to:
  /// **'3일 뒤 끝나요. 놓치기 전에 다녀오세요'**
  String get reminderEndingBody;

  /// No description provided for @reminderOpeningBody.
  ///
  /// In ko, this message translates to:
  /// **'내일 열려요. 첫날 놓치지 마세요'**
  String get reminderOpeningBody;

  /// No description provided for @phoneNotificationsOff.
  ///
  /// In ko, this message translates to:
  /// **'휴대폰 설정에서 오프아워 알림이 꺼져 있어요'**
  String get phoneNotificationsOff;

  /// No description provided for @openPhoneSettings.
  ///
  /// In ko, this message translates to:
  /// **'휴대폰 설정 열기'**
  String get openPhoneSettings;

  /// No description provided for @endingReminderTitle.
  ///
  /// In ko, this message translates to:
  /// **'끝나기 3일 전 알림'**
  String get endingReminderTitle;

  /// No description provided for @endingReminderSubtitle.
  ///
  /// In ko, this message translates to:
  /// **'찜한 행사가 끝나기 3일 전 오전 10시에 알려드려요'**
  String get endingReminderSubtitle;

  /// No description provided for @notificationsTurnedOff.
  ///
  /// In ko, this message translates to:
  /// **'알림을 껐어요'**
  String get notificationsTurnedOff;

  /// No description provided for @notificationsTurnedOn.
  ///
  /// In ko, this message translates to:
  /// **'알림을 켰어요'**
  String get notificationsTurnedOn;

  /// No description provided for @openingReminderTitle.
  ///
  /// In ko, this message translates to:
  /// **'오픈 전날 알림'**
  String get openingReminderTitle;

  /// No description provided for @openingReminderSubtitle.
  ///
  /// In ko, this message translates to:
  /// **'찜한 행사가 시작 전이면 열리기 전날 오전 10시에 알려드려요'**
  String get openingReminderSubtitle;

  /// No description provided for @openingReminderOn.
  ///
  /// In ko, this message translates to:
  /// **'오픈 전날 알림을 켰어요'**
  String get openingReminderOn;

  /// No description provided for @openingReminderOff.
  ///
  /// In ko, this message translates to:
  /// **'오픈 전날 알림을 껐어요'**
  String get openingReminderOff;

  /// No description provided for @regionNewsTitle.
  ///
  /// In ko, this message translates to:
  /// **'관심 지역 새 행사 알림'**
  String get regionNewsTitle;

  /// No description provided for @regionNewsSubtitle.
  ///
  /// In ko, this message translates to:
  /// **'{regions}에 새 행사가 열리면 알려드려요. 광고성 정보가 포함될 수 있어요'**
  String regionNewsSubtitle(String regions);

  /// No description provided for @regionNewsOff.
  ///
  /// In ko, this message translates to:
  /// **'관심 지역 알림을 껐어요'**
  String get regionNewsOff;

  /// No description provided for @regionNewsOn.
  ///
  /// In ko, this message translates to:
  /// **'관심 지역 알림을 켰어요'**
  String get regionNewsOn;

  /// No description provided for @canTurnOnLater.
  ///
  /// In ko, this message translates to:
  /// **'설정에서 언제든 켤 수 있어요'**
  String get canTurnOnLater;

  /// No description provided for @turnOnInPhoneSettings.
  ///
  /// In ko, this message translates to:
  /// **'휴대폰 설정에서 알림을 켜 주세요'**
  String get turnOnInPhoneSettings;

  /// No description provided for @openSettings.
  ///
  /// In ko, this message translates to:
  /// **'설정 열기'**
  String get openSettings;

  /// No description provided for @savedEndingSoon.
  ///
  /// In ko, this message translates to:
  /// **'찜했어요. 곧 끝나니 서둘러 주세요'**
  String get savedEndingSoon;

  /// No description provided for @remindOpening.
  ///
  /// In ko, this message translates to:
  /// **'열리기 전날 알려드릴게요'**
  String get remindOpening;

  /// No description provided for @remindEnding.
  ///
  /// In ko, this message translates to:
  /// **'끝나기 3일 전에 알려드릴게요'**
  String get remindEnding;

  /// No description provided for @savedRemindOpening.
  ///
  /// In ko, this message translates to:
  /// **'찜했어요. 열리기 전날 알려드릴게요'**
  String get savedRemindOpening;

  /// No description provided for @savedRemindEnding.
  ///
  /// In ko, this message translates to:
  /// **'찜했어요. 끝나기 3일 전에 알려드릴게요'**
  String get savedRemindEnding;

  /// No description provided for @savedToast.
  ///
  /// In ko, this message translates to:
  /// **'찜했어요'**
  String get savedToast;

  /// No description provided for @unsavedToast.
  ///
  /// In ko, this message translates to:
  /// **'찜을 취소했어요'**
  String get unsavedToast;

  /// No description provided for @undo.
  ///
  /// In ko, this message translates to:
  /// **'되돌리기'**
  String get undo;

  /// No description provided for @connectionUnstable.
  ///
  /// In ko, this message translates to:
  /// **'연결이 불안정해요. 다시 시도해 주세요'**
  String get connectionUnstable;

  /// No description provided for @promptTitle.
  ///
  /// In ko, this message translates to:
  /// **'끝나기 전에 알려드릴까요?'**
  String get promptTitle;

  /// No description provided for @promptBody.
  ///
  /// In ko, this message translates to:
  /// **'찜한 전시·팝업이 끝나기 3일 전, 아직 시작 전이면 열리기 전날 오전 10시에 알려드려요. 그 밖에는 제보 등록과 공지처럼 꼭 필요한 알림만 보내요'**
  String get promptBody;

  /// No description provided for @later.
  ///
  /// In ko, this message translates to:
  /// **'나중에'**
  String get later;

  /// No description provided for @getNotifications.
  ///
  /// In ko, this message translates to:
  /// **'알림 받기'**
  String get getNotifications;

  /// No description provided for @onboardingNotiTitle.
  ///
  /// In ko, this message translates to:
  /// **'놓치지 않게 알려드릴까요?'**
  String get onboardingNotiTitle;

  /// No description provided for @onboardingNotiSub.
  ///
  /// In ko, this message translates to:
  /// **'꼭 필요한 때만 보내요'**
  String get onboardingNotiSub;

  /// No description provided for @reasonEnding.
  ///
  /// In ko, this message translates to:
  /// **'찜한 전시·팝업이 끝나기 3일 전 오전 10시'**
  String get reasonEnding;

  /// No description provided for @reasonOpening.
  ///
  /// In ko, this message translates to:
  /// **'찜한 팝업이 열리기 전날 오전 10시'**
  String get reasonOpening;

  /// No description provided for @reasonNews.
  ///
  /// In ko, this message translates to:
  /// **'제보한 행사가 등록됐을 때, 오프아워 공지'**
  String get reasonNews;

  /// No description provided for @regionNewsOptIn.
  ///
  /// In ko, this message translates to:
  /// **'(선택) 관심 지역에 새 행사가 열리면 알려 주세요'**
  String get regionNewsOptIn;

  /// No description provided for @regionNewsOptInSub.
  ///
  /// In ko, this message translates to:
  /// **'광고성 정보가 포함될 수 있어요. 설정 > 알림에서 언제든 끌 수 있어요'**
  String get regionNewsOptInSub;

  /// No description provided for @linkInvalid.
  ///
  /// In ko, this message translates to:
  /// **'링크 형식을 확인해 주세요'**
  String get linkInvalid;

  /// No description provided for @submitThanks.
  ///
  /// In ko, this message translates to:
  /// **'제보 고마워요. 확인 후 등록할게요'**
  String get submitThanks;

  /// No description provided for @submitFailed.
  ///
  /// In ko, this message translates to:
  /// **'제보를 보내지 못했어요. 인터넷 연결을 확인해 주세요'**
  String get submitFailed;

  /// No description provided for @submitTitle.
  ///
  /// In ko, this message translates to:
  /// **'행사 제보'**
  String get submitTitle;

  /// No description provided for @close.
  ///
  /// In ko, this message translates to:
  /// **'닫기'**
  String get close;

  /// No description provided for @submitIntro.
  ///
  /// In ko, this message translates to:
  /// **'오프아워에 없는 팝업·전시·박람회를 알려주세요. 확인 후 등록하고 알려드릴게요'**
  String get submitIntro;

  /// No description provided for @eventName.
  ///
  /// In ko, this message translates to:
  /// **'행사 이름'**
  String get eventName;

  /// No description provided for @eventNameHint.
  ///
  /// In ko, this message translates to:
  /// **'예: ○○ 브랜드 성수 팝업'**
  String get eventNameHint;

  /// No description provided for @link.
  ///
  /// In ko, this message translates to:
  /// **'링크'**
  String get link;

  /// No description provided for @linkHint.
  ///
  /// In ko, this message translates to:
  /// **'인스타그램이나 홈페이지 주소'**
  String get linkHint;

  /// No description provided for @regionOptional.
  ///
  /// In ko, this message translates to:
  /// **'지역 (선택)'**
  String get regionOptional;

  /// No description provided for @notSure.
  ///
  /// In ko, this message translates to:
  /// **'잘 모르겠어요'**
  String get notSure;

  /// No description provided for @submitButton.
  ///
  /// In ko, this message translates to:
  /// **'제보하기'**
  String get submitButton;

  /// No description provided for @discardTitle.
  ///
  /// In ko, this message translates to:
  /// **'작성 중인 내용이 사라져요'**
  String get discardTitle;

  /// No description provided for @keepWriting.
  ///
  /// In ko, this message translates to:
  /// **'계속 쓰기'**
  String get keepWriting;

  /// No description provided for @leave.
  ///
  /// In ko, this message translates to:
  /// **'나가기'**
  String get leave;

  /// No description provided for @docOpenFailed.
  ///
  /// In ko, this message translates to:
  /// **'문서를 열지 못했어요. 인터넷 연결을 확인해 주세요'**
  String get docOpenFailed;

  /// No description provided for @version.
  ///
  /// In ko, this message translates to:
  /// **'버전'**
  String get version;

  /// No description provided for @terms.
  ///
  /// In ko, this message translates to:
  /// **'이용약관'**
  String get terms;

  /// No description provided for @privacyPolicy.
  ///
  /// In ko, this message translates to:
  /// **'개인정보 처리방침'**
  String get privacyPolicy;

  /// No description provided for @dataSources.
  ///
  /// In ko, this message translates to:
  /// **'데이터 출처'**
  String get dataSources;

  /// No description provided for @openSourceLicenses.
  ///
  /// In ko, this message translates to:
  /// **'오픈소스 라이선스'**
  String get openSourceLicenses;

  /// No description provided for @contactUs.
  ///
  /// In ko, this message translates to:
  /// **'문의하기'**
  String get contactUs;

  /// No description provided for @contactSubject.
  ///
  /// In ko, this message translates to:
  /// **'[오프아워 문의]'**
  String get contactSubject;

  /// No description provided for @contactBodyVersion.
  ///
  /// In ko, this message translates to:
  /// **'앱 버전: {version}'**
  String contactBodyVersion(String version);

  /// No description provided for @emailCopied.
  ///
  /// In ko, this message translates to:
  /// **'메일 주소를 복사했어요'**
  String get emailCopied;

  /// No description provided for @savedTitle.
  ///
  /// In ko, this message translates to:
  /// **'내 캘린더'**
  String get savedTitle;

  /// No description provided for @toVisit.
  ///
  /// In ko, this message translates to:
  /// **'가볼 곳'**
  String get toVisit;

  /// No description provided for @periodChanged.
  ///
  /// In ko, this message translates to:
  /// **'기간이 바뀌었어요'**
  String get periodChanged;

  /// No description provided for @eventRemoved.
  ///
  /// In ko, this message translates to:
  /// **'정보가 내려간 행사예요'**
  String get eventRemoved;

  /// No description provided for @endedCount.
  ///
  /// In ko, this message translates to:
  /// **'끝난 행사 {count}'**
  String endedCount(int count);

  /// No description provided for @noSavedYet.
  ///
  /// In ko, this message translates to:
  /// **'아직 찜한 곳이 없어요'**
  String get noSavedYet;

  /// No description provided for @noSavedHint.
  ///
  /// In ko, this message translates to:
  /// **'캘린더에서 가고 싶은 곳을 찜해 보세요'**
  String get noSavedHint;

  /// No description provided for @goToCalendar.
  ///
  /// In ko, this message translates to:
  /// **'캘린더 보러 가기'**
  String get goToCalendar;

  /// No description provided for @justNow.
  ///
  /// In ko, this message translates to:
  /// **'방금'**
  String get justNow;

  /// No description provided for @minutesAgo.
  ///
  /// In ko, this message translates to:
  /// **'{minutes}분 전'**
  String minutesAgo(int minutes);

  /// No description provided for @hoursAgo.
  ///
  /// In ko, this message translates to:
  /// **'{hours}시간 전'**
  String hoursAgo(int hours);

  /// No description provided for @yesterday.
  ///
  /// In ko, this message translates to:
  /// **'어제'**
  String get yesterday;

  /// No description provided for @markAllRead.
  ///
  /// In ko, this message translates to:
  /// **'모두 읽음'**
  String get markAllRead;

  /// No description provided for @noInbox.
  ///
  /// In ko, this message translates to:
  /// **'받은 알림이 없어요'**
  String get noInbox;

  /// No description provided for @reportThanks.
  ///
  /// In ko, this message translates to:
  /// **'알려주셔서 고마워요. 확인 후 24시간 안에 고칠게요'**
  String get reportThanks;

  /// No description provided for @reportTitle.
  ///
  /// In ko, this message translates to:
  /// **'어떤 정보가 다른가요?'**
  String get reportTitle;

  /// No description provided for @reportHint.
  ///
  /// In ko, this message translates to:
  /// **'어떤 점이 다른지 알려주세요'**
  String get reportHint;

  /// No description provided for @reportSend.
  ///
  /// In ko, this message translates to:
  /// **'알려주기'**
  String get reportSend;

  /// No description provided for @reportDuplicate.
  ///
  /// In ko, this message translates to:
  /// **'오늘 이미 알려주셨어요. 확인하고 있어요'**
  String get reportDuplicate;

  /// No description provided for @reasonPeriod.
  ///
  /// In ko, this message translates to:
  /// **'기간이 달라요'**
  String get reasonPeriod;

  /// No description provided for @reasonPlace.
  ///
  /// In ko, this message translates to:
  /// **'장소가 달라요'**
  String get reasonPlace;

  /// No description provided for @reasonHours.
  ///
  /// In ko, this message translates to:
  /// **'운영 시간이 달라요'**
  String get reasonHours;

  /// No description provided for @reasonEnded.
  ///
  /// In ko, this message translates to:
  /// **'이미 끝났어요'**
  String get reasonEnded;

  /// No description provided for @reasonOther.
  ///
  /// In ko, this message translates to:
  /// **'기타'**
  String get reasonOther;

  /// No description provided for @feedbackIntro.
  ///
  /// In ko, this message translates to:
  /// **'불편한 점이나 바라는 점을 자유롭게 적어 주세요. 운영자에게 바로 전달돼요'**
  String get feedbackIntro;

  /// No description provided for @feedbackHint.
  ///
  /// In ko, this message translates to:
  /// **'예: 지도에서 길찾기가 바로 열렸으면 좋겠어요'**
  String get feedbackHint;

  /// No description provided for @feedbackFailed.
  ///
  /// In ko, this message translates to:
  /// **'보내지 못했어요. 인터넷 연결을 확인하고 다시 시도해 주세요'**
  String get feedbackFailed;

  /// No description provided for @send.
  ///
  /// In ko, this message translates to:
  /// **'보내기'**
  String get send;

  /// No description provided for @pushChannelName.
  ///
  /// In ko, this message translates to:
  /// **'소식·공지'**
  String get pushChannelName;

  /// No description provided for @pushChannelDescription.
  ///
  /// In ko, this message translates to:
  /// **'관심 지역 새 행사 소식과 오프아워 공지'**
  String get pushChannelDescription;

  /// No description provided for @view.
  ///
  /// In ko, this message translates to:
  /// **'보기'**
  String get view;

  /// No description provided for @newBadgeSemantics.
  ///
  /// In ko, this message translates to:
  /// **'새로 열림'**
  String get newBadgeSemantics;

  /// 홈 관심 분류 칩 줄의 첫 칩 (분류 거르지 않음)
  ///
  /// In ko, this message translates to:
  /// **'전체'**
  String get genreAll;

  /// No description provided for @genrePopupFashionBeauty.
  ///
  /// In ko, this message translates to:
  /// **'패션/뷰티'**
  String get genrePopupFashionBeauty;

  /// No description provided for @genrePopupFnb.
  ///
  /// In ko, this message translates to:
  /// **'F&B'**
  String get genrePopupFnb;

  /// No description provided for @genrePopupEntertainment.
  ///
  /// In ko, this message translates to:
  /// **'엔터테인먼트'**
  String get genrePopupEntertainment;

  /// No description provided for @genrePopupLiving.
  ///
  /// In ko, this message translates to:
  /// **'리빙'**
  String get genrePopupLiving;

  /// No description provided for @genrePopupTech.
  ///
  /// In ko, this message translates to:
  /// **'IT/테크'**
  String get genrePopupTech;

  /// No description provided for @genreExhibitionArt.
  ///
  /// In ko, this message translates to:
  /// **'미술'**
  String get genreExhibitionArt;

  /// No description provided for @genreExhibitionPhoto.
  ///
  /// In ko, this message translates to:
  /// **'사진'**
  String get genreExhibitionPhoto;

  /// No description provided for @genreExhibitionCraft.
  ///
  /// In ko, this message translates to:
  /// **'디자인·공예'**
  String get genreExhibitionCraft;

  /// No description provided for @genreExhibitionExperience.
  ///
  /// In ko, this message translates to:
  /// **'미디어아트·체험'**
  String get genreExhibitionExperience;

  /// No description provided for @genreExhibitionHistory.
  ///
  /// In ko, this message translates to:
  /// **'역사·과학'**
  String get genreExhibitionHistory;

  /// No description provided for @genreFairArt.
  ///
  /// In ko, this message translates to:
  /// **'아트·일러스트'**
  String get genreFairArt;

  /// No description provided for @genreFairLiving.
  ///
  /// In ko, this message translates to:
  /// **'리빙·인테리어'**
  String get genreFairLiving;

  /// No description provided for @genreFairFood.
  ///
  /// In ko, this message translates to:
  /// **'푸드·음료'**
  String get genreFairFood;

  /// No description provided for @genreFairFamily.
  ///
  /// In ko, this message translates to:
  /// **'반려동물·육아'**
  String get genreFairFamily;

  /// No description provided for @genreFairBeauty.
  ///
  /// In ko, this message translates to:
  /// **'뷰티·건강'**
  String get genreFairBeauty;

  /// No description provided for @genreFairHobby.
  ///
  /// In ko, this message translates to:
  /// **'취미·게임'**
  String get genreFairHobby;

  /// No description provided for @tabCategories.
  ///
  /// In ko, this message translates to:
  /// **'카테고리'**
  String get tabCategories;

  /// No description provided for @categoriesScope.
  ///
  /// In ko, this message translates to:
  /// **'{regions} 기준 · 지금 열렸거나 곧 열리는 곳'**
  String categoriesScope(String regions);

  /// No description provided for @categoriesEmpty.
  ///
  /// In ko, this message translates to:
  /// **'아직 분류된 행사가 없어요'**
  String get categoriesEmpty;

  /// No description provided for @genreOpenNow.
  ///
  /// In ko, this message translates to:
  /// **'지금 열려 있는 곳 ({count})'**
  String genreOpenNow(int count);

  /// No description provided for @genreUpcoming.
  ///
  /// In ko, this message translates to:
  /// **'곧 열리는 곳 ({count})'**
  String genreUpcoming(int count);

  /// No description provided for @genreEmpty.
  ///
  /// In ko, this message translates to:
  /// **'지금 열렸거나 곧 열리는 곳이 없어요'**
  String get genreEmpty;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ja', 'ko', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+script codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.scriptCode) {
          case 'Hant':
            return AppLocalizationsZhHant();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ja':
      return AppLocalizationsJa();
    case 'ko':
      return AppLocalizationsKo();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
