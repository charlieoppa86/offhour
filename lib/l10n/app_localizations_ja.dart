// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get appName => 'OFFHOUR';

  @override
  String get tabHome => 'ホーム';

  @override
  String get tabSaved => 'お気に入り';

  @override
  String get tabSettings => '設定';

  @override
  String get languageTitle => '言語';

  @override
  String get languageSystem => '端末の設定に合わせる';

  @override
  String get categoryPopup => 'ポップアップ';

  @override
  String get categoryExhibition => '展示';

  @override
  String get categoryFair => '見本市';

  @override
  String get regionSeongsu => 'ソンス';

  @override
  String get regionYongsan => 'ヨンサン';

  @override
  String get regionHongdae => 'ホンデ';

  @override
  String get regionHapjeong => 'ハプチョン';

  @override
  String get regionYeouido => 'ヨイド';

  @override
  String get regionSongpa => 'ソンパ';

  @override
  String get regionJongno => 'チョンノ';

  @override
  String get regionEuljiro => 'ウルチロ';

  @override
  String get regionApgujeong => 'アックジョン';

  @override
  String get regionSinsa => 'シンサ';

  @override
  String get regionSamseong => 'サムソン';

  @override
  String get regionGangnam => 'カンナム';

  @override
  String get regionsAll => 'すべてのエリア';

  @override
  String regionsTwo(String first, String second) {
    return '$first、$second';
  }

  @override
  String regionsMore(String first, int others) {
    return '$first ほか$others件';
  }

  @override
  String get sortEnding => '終了が近い順';

  @override
  String get sortNewest => '新着順';

  @override
  String get filterFree => '無料のみ';

  @override
  String get filterWalkIn => '予約なしでOK';

  @override
  String get entryWalkIn => '当日入場';

  @override
  String get entryReservation => '予約必須';

  @override
  String get entryReservationPreferred => '予約優先';

  @override
  String get entryReservationPreferredDetail => '予約優先(当日入場も可)';

  @override
  String get admissionFree => '無料';

  @override
  String get admissionPaid => '有料';

  @override
  String countPlaces(int count) {
    return '$count件';
  }

  @override
  String get today => '今日';

  @override
  String get weekendTop => '週末';

  @override
  String get weekendMain => '土・日';

  @override
  String get thisWeekend => '今週末';

  @override
  String headingToday(String date) {
    return '今日($date)';
  }

  @override
  String headingWeekend(String range) {
    return '今週末($range)';
  }

  @override
  String headingDate(String date, String weekday) {
    return '$date($weekday)';
  }

  @override
  String listHeading(String when, String category, int count) {
    return '$when開催中の$category $count件';
  }

  @override
  String listHeadingNoCount(String when, String category) {
    return '$when開催中の$category';
  }

  @override
  String emptyOpenDay(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': 'ポップアップ',
      'exhibition': '展示',
      'fair': '見本市',
      'other': 'イベント',
    });
    return 'この日に開催中の$_temp0はありません';
  }

  @override
  String emptyOpenMonth(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': 'ポップアップ',
      'exhibition': '展示',
      'fair': '見本市',
      'other': 'イベント',
    });
    return '今月開催中の$_temp0はありません';
  }

  @override
  String emptyFilteredDay(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': 'ポップアップ',
      'exhibition': '展示',
      'fair': '見本市',
      'other': 'イベント',
    });
    return 'この日に条件に合う$_temp0はありません';
  }

  @override
  String emptyFilteredMonth(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': 'ポップアップ',
      'exhibition': '展示',
      'fair': '見本市',
      'other': 'イベント',
    });
    return '今月条件に合う$_temp0はありません';
  }

  @override
  String daySheetEmpty(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': 'ポップアップ',
      'exhibition': '展示',
      'fair': '見本市',
      'other': 'イベント',
    });
    return 'この日は開催中の$_temp0がありません';
  }

  @override
  String get clearFilters => '条件を解除';

  @override
  String seeCategory(String category) {
    return '$categoryを見る';
  }

  @override
  String get pastDate => '過ぎた日付です。今日以降の日付を選んでください';

  @override
  String get prevMonth => '前の月';

  @override
  String get nextMonth => '次の月';

  @override
  String calendarDaySemantics(String date, int count) {
    return '$date、イベント$count件';
  }

  @override
  String get search => '検索';

  @override
  String changeRegionSemantics(String current) {
    return 'エリアを変更、現在$current';
  }

  @override
  String get viewAsList => 'リストで表示';

  @override
  String get viewAsCalendar => 'カレンダーで表示';

  @override
  String get badgeEnded => '終了';

  @override
  String badgeStartsIn(int days) {
    return '$days日後に開始';
  }

  @override
  String get badgeEndsToday => '本日終了';

  @override
  String get offlineTitle => 'インターネット接続を確認してください';

  @override
  String get offlineBody => '接続後にもう一度お試しください';

  @override
  String get retry => '再試行';

  @override
  String get loading => '読み込み中';

  @override
  String get share => '共有';

  @override
  String get endedEvent => 'このイベントは終了しました';

  @override
  String get titleCopied => 'イベント名をコピーしました';

  @override
  String get endingSoon => 'まもなく終了';

  @override
  String get address => '住所';

  @override
  String get addressCopied => '住所をコピーしました';

  @override
  String get openingHours => '営業時間';

  @override
  String get openingHoursUnknown => '営業時間は公式ページでご確認ください';

  @override
  String get entry => '入場';

  @override
  String get admission => '入場料';

  @override
  String get source => '情報元';

  @override
  String get directions => '経路';

  @override
  String get officialPage => '公式ページ';

  @override
  String get reportWrongInfo => '情報が違う';

  @override
  String get whichMap => 'どの地図で開きますか?';

  @override
  String get cancel => 'キャンセル';

  @override
  String get unsave => 'お気に入り解除';

  @override
  String get save => 'お気に入り';

  @override
  String get eventNotFound => 'イベントが見つかりません';

  @override
  String get eventNotFoundBody => '終了したか、情報が削除されました';

  @override
  String get removedFromSaved => 'お気に入りから削除しました';

  @override
  String get removeFromSaved => 'お気に入りから削除';

  @override
  String get goHome => 'ホームへ';

  @override
  String get mapNaver => 'NAVER地図';

  @override
  String get mapKakao => 'カカオマップ';

  @override
  String get mapApple => 'Appleマップ';

  @override
  String get mapGoogle => 'Googleマップ';

  @override
  String shareHeader(String title) {
    return '[OFFHOUR] $title';
  }

  @override
  String shareMore(String url) {
    return '詳しくはこちら 👉 $url';
  }

  @override
  String get searchHint => 'ポップアップ・展示・見本市・ブランドを検索';

  @override
  String get clearSearch => '検索語を消去';

  @override
  String get searchTooShort => '2文字以上入力してください';

  @override
  String get searchIdleHint => 'イベント名やブランド名を入力してください';

  @override
  String get popularNow => '今お気に入りが多い場所';

  @override
  String rankSemantics(int rank) {
    return '$rank位';
  }

  @override
  String searchNoResult(String query) {
    return '「$query」のイベントはまだありません';
  }

  @override
  String get searchNoResultBody => '教えていただければ確認して登録します';

  @override
  String get tellUs => '教える';

  @override
  String get sectionOngoing => '開催中';

  @override
  String get sectionUpcoming => '開催予定';

  @override
  String get sectionEnded => '終了';

  @override
  String get notifications => '通知';

  @override
  String get on => 'オン';

  @override
  String get off => 'オフ';

  @override
  String get inbox => '受信した通知';

  @override
  String newNotifications(int count) {
    return '新着$count件';
  }

  @override
  String get interestRegions => 'よく行くエリア';

  @override
  String get submitEvent => 'イベントを情報提供';

  @override
  String get sendFeedback => 'フィードバックを送る';

  @override
  String get feedbackSent => 'フィードバックを送信しました。ありがとうございます';

  @override
  String get aboutApp => 'アプリ情報';

  @override
  String get chooseLanguage => '言語を選択';

  @override
  String get skip => 'スキップ';

  @override
  String get onboardingRegionTitle => 'よく遊ぶエリアはどこですか?';

  @override
  String get onboardingRegionAllHint => '多く選ぶほど見られる場所が増えます';

  @override
  String get onboardingRegionHint => '選んだエリアの展示やポップアップを先に表示します。あとで変更できます';

  @override
  String get startAllRegions => 'すべてのエリアで始める';

  @override
  String startNRegions(int count) {
    return '$countエリアで始める';
  }

  @override
  String get whichRegions => 'どのエリアを見ますか?';

  @override
  String get showAllRegions => 'すべてのエリアを表示';

  @override
  String showNRegions(int count) {
    return '$countエリアを表示';
  }

  @override
  String get tagline => '退屈なときはOFFHOURへ';

  @override
  String get notiChannelName => 'お気に入りのリマインダー';

  @override
  String get notiChannelDescription => 'お気に入りのイベントのオープン前日と終了3日前にお知らせします';

  @override
  String get reminderEndingBody => '3日後に終了します。見逃す前に行きましょう';

  @override
  String get reminderOpeningBody => '明日オープン。初日をお見逃しなく';

  @override
  String get phoneNotificationsOff => '端末の設定でOFFHOURの通知がオフになっています';

  @override
  String get openPhoneSettings => '端末の設定を開く';

  @override
  String get endingReminderTitle => '終了3日前の通知';

  @override
  String get endingReminderSubtitle => 'お気に入りのイベント終了3日前の午前10時にお知らせします';

  @override
  String get notificationsTurnedOff => '通知をオフにしました';

  @override
  String get notificationsTurnedOn => '通知をオンにしました';

  @override
  String get openingReminderTitle => 'オープン前日の通知';

  @override
  String get openingReminderSubtitle => 'お気に入りのイベントが開始前なら、オープン前日の午前10時にお知らせします';

  @override
  String get openingReminderOn => 'オープン前日の通知をオンにしました';

  @override
  String get openingReminderOff => 'オープン前日の通知をオフにしました';

  @override
  String get regionNewsTitle => 'よく行くエリアの新着イベント';

  @override
  String regionNewsSubtitle(String regions) {
    return '$regionsで新しいイベントが始まったらお知らせします。広告を含む場合があります';
  }

  @override
  String get regionNewsOff => 'エリアの通知をオフにしました';

  @override
  String get regionNewsOn => 'エリアの通知をオンにしました';

  @override
  String get canTurnOnLater => '設定からいつでもオンにできます';

  @override
  String get turnOnInPhoneSettings => '端末の設定で通知をオンにしてください';

  @override
  String get openSettings => '設定を開く';

  @override
  String get savedEndingSoon => 'お気に入りに追加しました。まもなく終了なのでお早めに';

  @override
  String get remindOpening => 'オープン前日にお知らせします';

  @override
  String get remindEnding => '終了3日前にお知らせします';

  @override
  String get savedRemindOpening => 'お気に入りに追加しました。オープン前日にお知らせします';

  @override
  String get savedRemindEnding => 'お気に入りに追加しました。終了3日前にお知らせします';

  @override
  String get savedToast => 'お気に入りに追加しました';

  @override
  String get unsavedToast => 'お気に入りを解除しました';

  @override
  String get undo => '元に戻す';

  @override
  String get connectionUnstable => '接続が不安定です。もう一度お試しください';

  @override
  String get promptTitle => '終了前にお知らせしましょうか?';

  @override
  String get promptBody =>
      'お気に入りの展示・ポップアップの終了3日前、まだ始まっていなければオープン前日の午前10時にお知らせします。それ以外は情報提供の登録やお知らせなど、必要な通知だけを送ります';

  @override
  String get later => 'あとで';

  @override
  String get getNotifications => '通知を受け取る';

  @override
  String get onboardingNotiTitle => '見逃さないようにお知らせしましょうか?';

  @override
  String get onboardingNotiSub => '必要なときだけお送りします';

  @override
  String get reasonEnding => 'お気に入りの展示・ポップアップ終了3日前の午前10時';

  @override
  String get reasonOpening => 'お気に入りのポップアップのオープン前日の午前10時';

  @override
  String get reasonNews => '情報提供したイベントが登録されたとき、OFFHOURのお知らせ';

  @override
  String get regionNewsOptIn => '(任意)よく行くエリアで新しいイベントが始まったら知らせる';

  @override
  String get regionNewsOptInSub => '広告を含む場合があります。設定 > 通知からいつでもオフにできます';

  @override
  String get linkInvalid => 'リンクの形式を確認してください';

  @override
  String get submitThanks => '情報提供ありがとうございます。確認後に登録します';

  @override
  String get submitFailed => '送信できませんでした。インターネット接続を確認してください';

  @override
  String get submitTitle => 'イベントの情報提供';

  @override
  String get close => '閉じる';

  @override
  String get submitIntro => 'OFFHOURにないポップアップ・展示・見本市を教えてください。確認して登録したらお知らせします';

  @override
  String get eventName => 'イベント名';

  @override
  String get eventNameHint => '例:○○ブランド ソンス ポップアップ';

  @override
  String get link => 'リンク';

  @override
  String get linkHint => 'InstagramやWebサイトのURL';

  @override
  String get regionOptional => 'エリア(任意)';

  @override
  String get notSure => 'わからない';

  @override
  String get submitButton => '送信する';

  @override
  String get discardTitle => '入力中の内容は失われます';

  @override
  String get keepWriting => '続ける';

  @override
  String get leave => '終了する';

  @override
  String get docOpenFailed => 'ドキュメントを開けませんでした。インターネット接続を確認してください';

  @override
  String get version => 'バージョン';

  @override
  String get terms => '利用規約';

  @override
  String get privacyPolicy => 'プライバシーポリシー';

  @override
  String get dataSources => 'データ出典';

  @override
  String get openSourceLicenses => 'オープンソースライセンス';

  @override
  String get contactUs => 'お問い合わせ';

  @override
  String get contactSubject => '[OFFHOUR お問い合わせ]';

  @override
  String contactBodyVersion(String version) {
    return 'アプリのバージョン: $version';
  }

  @override
  String get emailCopied => 'メールアドレスをコピーしました';

  @override
  String get savedTitle => 'マイカレンダー';

  @override
  String get toVisit => '行く予定';

  @override
  String get periodChanged => '期間が変更されました';

  @override
  String get eventRemoved => '情報が削除されたイベントです';

  @override
  String endedCount(int count) {
    return '終了したイベント $count';
  }

  @override
  String get noSavedYet => 'まだお気に入りがありません';

  @override
  String get noSavedHint => 'カレンダーから行きたい場所をお気に入りに追加しましょう';

  @override
  String get goToCalendar => 'カレンダーを見る';

  @override
  String get justNow => 'たった今';

  @override
  String minutesAgo(int minutes) {
    return '$minutes分前';
  }

  @override
  String hoursAgo(int hours) {
    return '$hours時間前';
  }

  @override
  String get yesterday => '昨日';

  @override
  String get markAllRead => 'すべて既読';

  @override
  String get noInbox => '通知はありません';

  @override
  String get reportThanks => 'お知らせありがとうございます。確認して24時間以内に修正します';

  @override
  String get reportTitle => 'どの情報が違いますか?';

  @override
  String get reportHint => 'どこが違うか教えてください';

  @override
  String get reportSend => '送信';

  @override
  String get reportDuplicate => '本日すでにお知らせいただきました。確認中です';

  @override
  String get reasonPeriod => '期間が違う';

  @override
  String get reasonPlace => '場所が違う';

  @override
  String get reasonHours => '営業時間が違う';

  @override
  String get reasonEnded => 'すでに終了している';

  @override
  String get reasonOther => 'その他';

  @override
  String get feedbackIntro => '不便な点やご要望を自由に書いてください。運営者に直接届きます';

  @override
  String get feedbackHint => '例:地図ですぐに経路が開くといいです';

  @override
  String get feedbackFailed => '送信できませんでした。接続を確認してもう一度お試しください';

  @override
  String get send => '送信';

  @override
  String get pushChannelName => 'お知らせ';

  @override
  String get pushChannelDescription => 'よく行くエリアの新着イベントとOFFHOURのお知らせ';

  @override
  String get view => '見る';

  @override
  String get newBadgeSemantics => '新着オープン';

  @override
  String get genreAll => 'すべて';

  @override
  String get genrePopupFashionBeauty => 'ファッション・ビューティー';

  @override
  String get genrePopupFnb => 'グルメ';

  @override
  String get genrePopupEntertainment => 'エンタメ';

  @override
  String get genrePopupLiving => 'リビング';

  @override
  String get genrePopupTech => 'テック';

  @override
  String get genreExhibitionArt => '美術';

  @override
  String get genreExhibitionPhoto => '写真';

  @override
  String get genreExhibitionCraft => 'デザイン・工芸';

  @override
  String get genreExhibitionExperience => 'メディアアート・体験';

  @override
  String get genreExhibitionHistory => '歴史・科学';

  @override
  String get genreFairArt => 'アート・イラスト';

  @override
  String get genreFairLiving => 'リビング・インテリア';

  @override
  String get genreFairFood => 'フード・ドリンク';

  @override
  String get genreFairFamily => 'ペット・育児';

  @override
  String get genreFairBeauty => 'ビューティー・健康';

  @override
  String get genreFairHobby => '趣味・ゲーム';

  @override
  String get tabCategories => 'カテゴリー';

  @override
  String categoriesScope(String regions) {
    return '$regions・開催中・まもなく開催';
  }

  @override
  String get categoriesEmpty => 'まだ分類されたイベントがありません';

  @override
  String genreOpenNow(int count) {
    return '開催中 ($count)';
  }

  @override
  String genreUpcoming(int count) {
    return 'まもなく開催 ($count)';
  }

  @override
  String get genreEmpty => '開催中・まもなく開催のイベントはありません';
}
