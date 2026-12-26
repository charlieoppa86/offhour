// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'OFFHOUR';

  @override
  String get tabHome => 'Home';

  @override
  String get tabSaved => 'Saved';

  @override
  String get tabSettings => 'Settings';

  @override
  String get languageTitle => 'Language';

  @override
  String get languageSystem => 'Use device language';

  @override
  String get categoryPopup => 'Pop-up';

  @override
  String get categoryExhibition => 'Exhibition';

  @override
  String get categoryFair => 'Fair';

  @override
  String get regionSeongsu => 'Seongsu';

  @override
  String get regionYongsan => 'Yongsan';

  @override
  String get regionHongdae => 'Hongdae';

  @override
  String get regionHapjeong => 'Hapjeong';

  @override
  String get regionYeouido => 'Yeouido';

  @override
  String get regionSongpa => 'Songpa';

  @override
  String get regionJongno => 'Jongno';

  @override
  String get regionEuljiro => 'Euljiro';

  @override
  String get regionApgujeong => 'Apgujeong';

  @override
  String get regionSinsa => 'Sinsa';

  @override
  String get regionSamseong => 'Samseong';

  @override
  String get regionGangnam => 'Gangnam';

  @override
  String get regionsAll => 'All areas';

  @override
  String regionsTwo(String first, String second) {
    return '$first, $second';
  }

  @override
  String regionsMore(String first, int others) {
    return '$first +$others';
  }

  @override
  String get sortEnding => 'Ending soon';

  @override
  String get sortNewest => 'Newly opened';

  @override
  String get filterFree => 'Free only';

  @override
  String get filterWalkIn => 'No reservation needed';

  @override
  String get entryWalkIn => 'Walk-in';

  @override
  String get entryReservation => 'Reservation required';

  @override
  String get entryReservationPreferred => 'Reservation preferred';

  @override
  String get entryReservationPreferredDetail =>
      'Reservation preferred (walk-ins welcome)';

  @override
  String get admissionFree => 'Free';

  @override
  String get admissionPaid => 'Paid';

  @override
  String countPlaces(int count) {
    return '$count';
  }

  @override
  String get today => 'Today';

  @override
  String get weekendTop => 'Weekend';

  @override
  String get weekendMain => 'Sat–Sun';

  @override
  String get thisWeekend => 'This weekend';

  @override
  String headingToday(String date) {
    return 'Today ($date)';
  }

  @override
  String headingWeekend(String range) {
    return 'This weekend ($range)';
  }

  @override
  String headingDate(String date, String weekday) {
    return '$weekday, $date';
  }

  @override
  String listHeading(String when, String category, int count) {
    return '$category open $when · $count';
  }

  @override
  String listHeadingNoCount(String when, String category) {
    return '$category open $when';
  }

  @override
  String emptyOpenDay(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': 'pop-ups',
      'exhibition': 'exhibitions',
      'fair': 'fairs',
      'other': 'events',
    });
    return 'No $_temp0 open on this day';
  }

  @override
  String emptyOpenMonth(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': 'pop-ups',
      'exhibition': 'exhibitions',
      'fair': 'fairs',
      'other': 'events',
    });
    return 'No $_temp0 open this month';
  }

  @override
  String emptyFilteredDay(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': 'pop-ups',
      'exhibition': 'exhibitions',
      'fair': 'fairs',
      'other': 'events',
    });
    return 'No $_temp0 match your filters on this day';
  }

  @override
  String emptyFilteredMonth(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': 'pop-ups',
      'exhibition': 'exhibitions',
      'fair': 'fairs',
      'other': 'events',
    });
    return 'No $_temp0 match your filters this month';
  }

  @override
  String daySheetEmpty(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': 'pop-ups',
      'exhibition': 'exhibitions',
      'fair': 'fairs',
      'other': 'events',
    });
    return 'No $_temp0 open on this day';
  }

  @override
  String get clearFilters => 'Clear filters';

  @override
  String seeCategory(String category) {
    return 'See $category';
  }

  @override
  String get pastDate => 'This date has passed. Pick today or a later date';

  @override
  String get prevMonth => 'Previous month';

  @override
  String get nextMonth => 'Next month';

  @override
  String calendarDaySemantics(String date, int count) {
    return '$date, $count events';
  }

  @override
  String get search => 'Search';

  @override
  String changeRegionSemantics(String current) {
    return 'Change area, now $current';
  }

  @override
  String get viewAsList => 'Show as list';

  @override
  String get viewAsCalendar => 'Show as calendar';

  @override
  String get badgeEnded => 'Ended';

  @override
  String badgeStartsIn(int days) {
    return 'Starts in ${days}d';
  }

  @override
  String get badgeEndsToday => 'Ends today';

  @override
  String get offlineTitle => 'Check your internet connection';

  @override
  String get offlineBody => 'Try again once you\'re connected';

  @override
  String get retry => 'Retry';

  @override
  String get loading => 'Loading';

  @override
  String get share => 'Share';

  @override
  String get endedEvent => 'This event has ended';

  @override
  String get titleCopied => 'Event name copied';

  @override
  String get endingSoon => 'Ending soon';

  @override
  String get address => 'Address';

  @override
  String get addressCopied => 'Address copied';

  @override
  String get openingHours => 'Hours';

  @override
  String get openingHoursUnknown => 'Check the official page for hours';

  @override
  String get entry => 'Entry';

  @override
  String get admission => 'Admission';

  @override
  String get source => 'Source';

  @override
  String get directions => 'Directions';

  @override
  String get officialPage => 'Official page';

  @override
  String get reportWrongInfo => 'Report wrong info';

  @override
  String get whichMap => 'Open in which map?';

  @override
  String get cancel => 'Cancel';

  @override
  String get unsave => 'Unsave';

  @override
  String get save => 'Save';

  @override
  String get eventNotFound => 'Event not found';

  @override
  String get eventNotFoundBody => 'It may have ended or been removed';

  @override
  String get removedFromSaved => 'Removed from Saved';

  @override
  String get removeFromSaved => 'Remove from Saved';

  @override
  String get goHome => 'Go to Home';

  @override
  String get mapNaver => 'Naver Map';

  @override
  String get mapKakao => 'KakaoMap';

  @override
  String get mapApple => 'Apple Maps';

  @override
  String get mapGoogle => 'Google Maps';

  @override
  String shareHeader(String title) {
    return '[OFFHOUR] $title';
  }

  @override
  String shareMore(String url) {
    return 'Details 👉 $url';
  }

  @override
  String get searchHint => 'Search pop-ups, exhibitions, fairs, brands';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get searchTooShort => 'Enter at least 2 characters';

  @override
  String get searchIdleHint => 'Enter an event or brand name';

  @override
  String get popularNow => 'Most saved right now';

  @override
  String rankSemantics(int rank) {
    return 'No. $rank';
  }

  @override
  String searchNoResult(String query) {
    return 'No events for \'$query\' yet';
  }

  @override
  String get searchNoResultBody => 'Tell us and we\'ll check and add it';

  @override
  String get tellUs => 'Tell us';

  @override
  String get sectionOngoing => 'Ongoing';

  @override
  String get sectionUpcoming => 'Upcoming';

  @override
  String get sectionEnded => 'Ended';

  @override
  String get notifications => 'Notifications';

  @override
  String get on => 'On';

  @override
  String get off => 'Off';

  @override
  String get inbox => 'Inbox';

  @override
  String newNotifications(int count) {
    return '$count new';
  }

  @override
  String get interestRegions => 'My areas';

  @override
  String get submitEvent => 'Suggest an event';

  @override
  String get sendFeedback => 'Send feedback';

  @override
  String get feedbackSent => 'Feedback sent. Thank you!';

  @override
  String get aboutApp => 'About';

  @override
  String get chooseLanguage => 'Choose language';

  @override
  String get skip => 'Skip';

  @override
  String get onboardingRegionTitle => 'Where do you usually hang out?';

  @override
  String get onboardingRegionAllHint =>
      'The more you pick, the more you\'ll see';

  @override
  String get onboardingRegionHint =>
      'We\'ll show exhibitions and pop-ups in these areas first. You can change this later';

  @override
  String get startAllRegions => 'Start with all areas';

  @override
  String startNRegions(int count) {
    return 'Start with $count areas';
  }

  @override
  String get whichRegions => 'Which areas?';

  @override
  String get showAllRegions => 'Show all areas';

  @override
  String showNRegions(int count) {
    return 'Show $count areas';
  }

  @override
  String get tagline => 'Bored? Head to OFFHOUR';

  @override
  String get notiChannelName => 'Saved event reminders';

  @override
  String get notiChannelDescription =>
      'Reminders the day before a saved event opens and 3 days before it ends';

  @override
  String get reminderEndingBody => 'Ends in 3 days. Go before you miss it';

  @override
  String get reminderOpeningBody => 'Opens tomorrow. Don\'t miss day one';

  @override
  String get phoneNotificationsOff =>
      'OFFHOUR notifications are off in your phone settings';

  @override
  String get openPhoneSettings => 'Open phone settings';

  @override
  String get endingReminderTitle => 'Reminder 3 days before it ends';

  @override
  String get endingReminderSubtitle =>
      'At 10 AM, 3 days before a saved event ends';

  @override
  String get notificationsTurnedOff => 'Notifications turned off';

  @override
  String get notificationsTurnedOn => 'Notifications turned on';

  @override
  String get openingReminderTitle => 'Reminder the day before it opens';

  @override
  String get openingReminderSubtitle =>
      'If a saved event hasn\'t started yet, at 10 AM the day before it opens';

  @override
  String get openingReminderOn => 'Opening-day reminder on';

  @override
  String get openingReminderOff => 'Opening-day reminder off';

  @override
  String get regionNewsTitle => 'New events in my areas';

  @override
  String regionNewsSubtitle(String regions) {
    return 'We\'ll tell you when new events open in $regions. May include promotional content';
  }

  @override
  String get regionNewsOff => 'Area alerts turned off';

  @override
  String get regionNewsOn => 'Area alerts turned on';

  @override
  String get canTurnOnLater => 'You can turn this on anytime in Settings';

  @override
  String get turnOnInPhoneSettings =>
      'Turn on notifications in your phone settings';

  @override
  String get openSettings => 'Open settings';

  @override
  String get savedEndingSoon => 'Saved. It ends soon, so hurry!';

  @override
  String get remindOpening => 'We\'ll remind you the day before it opens';

  @override
  String get remindEnding => 'We\'ll remind you 3 days before it ends';

  @override
  String get savedRemindOpening =>
      'Saved. We\'ll remind you the day before it opens';

  @override
  String get savedRemindEnding =>
      'Saved. We\'ll remind you 3 days before it ends';

  @override
  String get savedToast => 'Saved';

  @override
  String get unsavedToast => 'Removed from Saved';

  @override
  String get undo => 'Undo';

  @override
  String get connectionUnstable => 'Connection is unstable. Please try again';

  @override
  String get promptTitle => 'Want a reminder before it ends?';

  @override
  String get promptBody =>
      'We\'ll remind you at 10 AM, 3 days before a saved exhibition or pop-up ends, or the day before it opens if it hasn\'t started. Otherwise we only send essentials, like updates on events you suggested and announcements';

  @override
  String get later => 'Later';

  @override
  String get getNotifications => 'Get notifications';

  @override
  String get onboardingNotiTitle => 'Want reminders so you don\'t miss out?';

  @override
  String get onboardingNotiSub => 'Only when it really matters';

  @override
  String get reasonEnding =>
      '10 AM, 3 days before a saved exhibition or pop-up ends';

  @override
  String get reasonOpening => '10 AM the day before a saved pop-up opens';

  @override
  String get reasonNews =>
      'When an event you suggested is added, and OFFHOUR news';

  @override
  String get regionNewsOptIn =>
      '(Optional) Tell me when new events open in my areas';

  @override
  String get regionNewsOptInSub =>
      'May include promotional content. Turn off anytime in Settings > Notifications';

  @override
  String get linkInvalid => 'Please check the link format';

  @override
  String get submitThanks => 'Thanks for the tip! We\'ll check and add it';

  @override
  String get submitFailed =>
      'Couldn\'t send. Please check your internet connection';

  @override
  String get submitTitle => 'Suggest an event';

  @override
  String get close => 'Close';

  @override
  String get submitIntro =>
      'Tell us about pop-ups, exhibitions or fairs missing from OFFHOUR. We\'ll check, add them and let you know';

  @override
  String get eventName => 'Event name';

  @override
  String get eventNameHint => 'e.g. ○○ brand pop-up in Seongsu';

  @override
  String get link => 'Link';

  @override
  String get linkHint => 'Instagram or website URL';

  @override
  String get regionOptional => 'Area (optional)';

  @override
  String get notSure => 'Not sure';

  @override
  String get submitButton => 'Send';

  @override
  String get discardTitle => 'Your draft will be lost';

  @override
  String get keepWriting => 'Keep writing';

  @override
  String get leave => 'Leave';

  @override
  String get docOpenFailed =>
      'Couldn\'t open the document. Please check your internet connection';

  @override
  String get version => 'Version';

  @override
  String get terms => 'Terms of service';

  @override
  String get privacyPolicy => 'Privacy policy';

  @override
  String get dataSources => 'Data sources';

  @override
  String get openSourceLicenses => 'Open source licenses';

  @override
  String get contactUs => 'Contact us';

  @override
  String get contactSubject => '[OFFHOUR inquiry]';

  @override
  String contactBodyVersion(String version) {
    return 'App version: $version';
  }

  @override
  String get emailCopied => 'Email address copied';

  @override
  String get savedTitle => 'My calendar';

  @override
  String get toVisit => 'To visit';

  @override
  String get periodChanged => 'Dates changed';

  @override
  String get eventRemoved => 'This event was removed';

  @override
  String endedCount(int count) {
    return 'Ended ($count)';
  }

  @override
  String get noSavedYet => 'Nothing saved yet';

  @override
  String get noSavedHint => 'Save places you want to visit from the calendar';

  @override
  String get goToCalendar => 'Go to calendar';

  @override
  String get justNow => 'Just now';

  @override
  String minutesAgo(int minutes) {
    return '${minutes}m ago';
  }

  @override
  String hoursAgo(int hours) {
    return '${hours}h ago';
  }

  @override
  String get yesterday => 'Yesterday';

  @override
  String get markAllRead => 'Mark all as read';

  @override
  String get noInbox => 'No notifications yet';

  @override
  String get reportThanks =>
      'Thanks for letting us know. We\'ll fix it within 24 hours';

  @override
  String get reportTitle => 'What\'s wrong?';

  @override
  String get reportHint => 'Tell us what\'s different';

  @override
  String get reportSend => 'Send';

  @override
  String get reportDuplicate =>
      'You already reported this today. We\'re checking it';

  @override
  String get reasonPeriod => 'Wrong dates';

  @override
  String get reasonPlace => 'Wrong location';

  @override
  String get reasonHours => 'Wrong hours';

  @override
  String get reasonEnded => 'Already ended';

  @override
  String get reasonOther => 'Other';

  @override
  String get feedbackIntro =>
      'Tell us anything that bugs you or you\'d like to see. It goes straight to our team';

  @override
  String get feedbackHint =>
      'e.g. I\'d like directions to open right away in the map';

  @override
  String get feedbackFailed =>
      'Couldn\'t send. Check your connection and try again';

  @override
  String get send => 'Send';

  @override
  String get pushChannelName => 'News & announcements';

  @override
  String get pushChannelDescription =>
      'New events in your areas and OFFHOUR announcements';

  @override
  String get view => 'View';

  @override
  String get newBadgeSemantics => 'Newly opened';

  @override
  String get genreAll => 'All';

  @override
  String get genrePopupFashionBeauty => 'Fashion & Beauty';

  @override
  String get genrePopupFnb => 'Food & Drink';

  @override
  String get genrePopupEntertainment => 'Entertainment';

  @override
  String get genrePopupLiving => 'Living';

  @override
  String get genrePopupTech => 'Tech';

  @override
  String get genreExhibitionArt => 'Art';

  @override
  String get genreExhibitionPhoto => 'Photography';

  @override
  String get genreExhibitionCraft => 'Design & Craft';

  @override
  String get genreExhibitionExperience => 'Media Art & Hands-on';

  @override
  String get genreExhibitionHistory => 'History & Science';

  @override
  String get genreFairArt => 'Art & Illustration';

  @override
  String get genreFairLiving => 'Living & Interior';

  @override
  String get genreFairFood => 'Food & Drink';

  @override
  String get genreFairFamily => 'Pets & Parenting';

  @override
  String get genreFairBeauty => 'Beauty & Health';

  @override
  String get genreFairHobby => 'Hobbies & Games';

  @override
  String get tabCategories => 'Categories';

  @override
  String categoriesScope(String regions) {
    return '$regions · open now or opening soon';
  }

  @override
  String get categoriesEmpty => 'No categorized events yet';

  @override
  String genreOpenNow(int count) {
    return 'Open now ($count)';
  }

  @override
  String genreUpcoming(int count) {
    return 'Opening soon ($count)';
  }

  @override
  String get genreEmpty => 'Nothing open now or opening soon';
}
