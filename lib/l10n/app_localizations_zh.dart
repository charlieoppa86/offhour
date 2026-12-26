// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appName => 'OFFHOUR';

  @override
  String get tabHome => '首页';

  @override
  String get tabSaved => '收藏';

  @override
  String get tabSettings => '设置';

  @override
  String get languageTitle => '语言';

  @override
  String get languageSystem => '跟随系统';

  @override
  String get categoryPopup => '快闪店';

  @override
  String get categoryExhibition => '展览';

  @override
  String get categoryFair => '博览会';

  @override
  String get regionSeongsu => '圣水';

  @override
  String get regionYongsan => '龙山';

  @override
  String get regionHongdae => '弘大';

  @override
  String get regionHapjeong => '合井';

  @override
  String get regionYeouido => '汝矣岛';

  @override
  String get regionSongpa => '松坡';

  @override
  String get regionJongno => '钟路';

  @override
  String get regionEuljiro => '乙支路';

  @override
  String get regionApgujeong => '狎鸥亭';

  @override
  String get regionSinsa => '新沙';

  @override
  String get regionSamseong => '三成';

  @override
  String get regionGangnam => '江南';

  @override
  String get regionsAll => '全部地区';

  @override
  String regionsTwo(String first, String second) {
    return '$first、$second';
  }

  @override
  String regionsMore(String first, int others) {
    return '$first 等$others处';
  }

  @override
  String get sortEnding => '即将结束';

  @override
  String get sortNewest => '最新开幕';

  @override
  String get filterFree => '仅免费';

  @override
  String get filterWalkIn => '无需预约';

  @override
  String get entryWalkIn => '现场入场';

  @override
  String get entryReservation => '需预约';

  @override
  String get entryReservationPreferred => '预约优先';

  @override
  String get entryReservationPreferredDetail => '预约优先(也可现场入场)';

  @override
  String get admissionFree => '免费';

  @override
  String get admissionPaid => '收费';

  @override
  String countPlaces(int count) {
    return '$count处';
  }

  @override
  String get today => '今天';

  @override
  String get weekendTop => '周末';

  @override
  String get weekendMain => '六·日';

  @override
  String get thisWeekend => '本周末';

  @override
  String headingToday(String date) {
    return '今天($date)';
  }

  @override
  String headingWeekend(String range) {
    return '本周末($range)';
  }

  @override
  String headingDate(String date, String weekday) {
    return '$date($weekday)';
  }

  @override
  String listHeading(String when, String category, int count) {
    return '$when开放的$category $count处';
  }

  @override
  String listHeadingNoCount(String when, String category) {
    return '$when开放的$category';
  }

  @override
  String emptyOpenDay(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': '快闪店',
      'exhibition': '展览',
      'fair': '博览会',
      'other': '活动',
    });
    return '这一天没有开放的$_temp0';
  }

  @override
  String emptyOpenMonth(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': '快闪店',
      'exhibition': '展览',
      'fair': '博览会',
      'other': '活动',
    });
    return '本月没有开放的$_temp0';
  }

  @override
  String emptyFilteredDay(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': '快闪店',
      'exhibition': '展览',
      'fair': '博览会',
      'other': '活动',
    });
    return '这一天没有符合条件的$_temp0';
  }

  @override
  String emptyFilteredMonth(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': '快闪店',
      'exhibition': '展览',
      'fair': '博览会',
      'other': '活动',
    });
    return '本月没有符合条件的$_temp0';
  }

  @override
  String daySheetEmpty(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': '快闪店',
      'exhibition': '展览',
      'fair': '博览会',
      'other': '活动',
    });
    return '这一天没有开放的$_temp0';
  }

  @override
  String get clearFilters => '清除条件';

  @override
  String seeCategory(String category) {
    return '查看$category';
  }

  @override
  String get pastDate => '该日期已过，请选择今天或之后的日期';

  @override
  String get prevMonth => '上个月';

  @override
  String get nextMonth => '下个月';

  @override
  String calendarDaySemantics(String date, int count) {
    return '$date，$count个活动';
  }

  @override
  String get search => '搜索';

  @override
  String changeRegionSemantics(String current) {
    return '切换地区，当前$current';
  }

  @override
  String get viewAsList => '列表显示';

  @override
  String get viewAsCalendar => '日历显示';

  @override
  String get badgeEnded => '已结束';

  @override
  String badgeStartsIn(int days) {
    return '$days天后开始';
  }

  @override
  String get badgeEndsToday => '今天结束';

  @override
  String get offlineTitle => '请检查网络连接';

  @override
  String get offlineBody => '连接后请重试';

  @override
  String get retry => '重试';

  @override
  String get loading => '加载中';

  @override
  String get share => '分享';

  @override
  String get endedEvent => '该活动已结束';

  @override
  String get titleCopied => '已复制活动名称';

  @override
  String get endingSoon => '即将结束';

  @override
  String get address => '地址';

  @override
  String get addressCopied => '已复制地址';

  @override
  String get openingHours => '营业时间';

  @override
  String get openingHoursUnknown => '营业时间请查看官方页面';

  @override
  String get entry => '入场';

  @override
  String get admission => '门票';

  @override
  String get source => '信息来源';

  @override
  String get directions => '路线';

  @override
  String get officialPage => '官方页面';

  @override
  String get reportWrongInfo => '信息有误';

  @override
  String get whichMap => '用哪个地图打开?';

  @override
  String get cancel => '取消';

  @override
  String get unsave => '取消收藏';

  @override
  String get save => '收藏';

  @override
  String get eventNotFound => '找不到该活动';

  @override
  String get eventNotFoundBody => '活动可能已结束或信息已下架';

  @override
  String get removedFromSaved => '已从收藏中删除';

  @override
  String get removeFromSaved => '从收藏中删除';

  @override
  String get goHome => '返回首页';

  @override
  String get mapNaver => 'Naver地图';

  @override
  String get mapKakao => 'Kakao地图';

  @override
  String get mapApple => 'Apple地图';

  @override
  String get mapGoogle => 'Google地图';

  @override
  String shareHeader(String title) {
    return '[OFFHOUR] $title';
  }

  @override
  String shareMore(String url) {
    return '查看详情 👉 $url';
  }

  @override
  String get searchHint => '搜索快闪店、展览、博览会、品牌';

  @override
  String get clearSearch => '清除搜索词';

  @override
  String get searchTooShort => '请输入至少两个字';

  @override
  String get searchIdleHint => '请输入活动名称或品牌';

  @override
  String get popularNow => '当前收藏最多';

  @override
  String rankSemantics(int rank) {
    return '第$rank名';
  }

  @override
  String searchNoResult(String query) {
    return '还没有“$query”相关活动';
  }

  @override
  String get searchNoResultBody => '告诉我们，我们会确认后添加';

  @override
  String get tellUs => '告诉我们';

  @override
  String get sectionOngoing => '进行中';

  @override
  String get sectionUpcoming => '即将开始';

  @override
  String get sectionEnded => '已结束';

  @override
  String get notifications => '通知';

  @override
  String get on => '开';

  @override
  String get off => '关';

  @override
  String get inbox => '收到的通知';

  @override
  String newNotifications(int count) {
    return '$count条新通知';
  }

  @override
  String get interestRegions => '关注地区';

  @override
  String get submitEvent => '推荐活动';

  @override
  String get sendFeedback => '发送反馈';

  @override
  String get feedbackSent => '反馈已发送，谢谢！';

  @override
  String get aboutApp => '关于应用';

  @override
  String get chooseLanguage => '选择语言';

  @override
  String get skip => '跳过';

  @override
  String get onboardingRegionTitle => '你常去哪里玩?';

  @override
  String get onboardingRegionAllHint => '选得越多，看到的地方越多';

  @override
  String get onboardingRegionHint => '我们会优先显示所选地区的展览和快闪店，之后可以更改';

  @override
  String get startAllRegions => '从全部地区开始';

  @override
  String startNRegions(int count) {
    return '从$count个地区开始';
  }

  @override
  String get whichRegions => '想看哪些地区?';

  @override
  String get showAllRegions => '显示全部地区';

  @override
  String showNRegions(int count) {
    return '显示$count个地区';
  }

  @override
  String get tagline => '无聊的时候，就来OFFHOUR';

  @override
  String get notiChannelName => '收藏活动提醒';

  @override
  String get notiChannelDescription => '在收藏的活动开幕前一天和结束前3天提醒你';

  @override
  String get reminderEndingBody => '3天后结束，别错过了';

  @override
  String get reminderOpeningBody => '明天开幕，别错过第一天';

  @override
  String get phoneNotificationsOff => '手机设置中已关闭OFFHOUR通知';

  @override
  String get openPhoneSettings => '打开手机设置';

  @override
  String get endingReminderTitle => '结束前3天提醒';

  @override
  String get endingReminderSubtitle => '收藏的活动结束前3天上午10点提醒你';

  @override
  String get notificationsTurnedOff => '已关闭通知';

  @override
  String get notificationsTurnedOn => '已开启通知';

  @override
  String get openingReminderTitle => '开幕前一天提醒';

  @override
  String get openingReminderSubtitle => '收藏的活动若尚未开始，会在开幕前一天上午10点提醒你';

  @override
  String get openingReminderOn => '已开启开幕前一天提醒';

  @override
  String get openingReminderOff => '已关闭开幕前一天提醒';

  @override
  String get regionNewsTitle => '关注地区新活动提醒';

  @override
  String regionNewsSubtitle(String regions) {
    return '$regions有新活动时通知你，可能包含推广信息';
  }

  @override
  String get regionNewsOff => '已关闭地区提醒';

  @override
  String get regionNewsOn => '已开启地区提醒';

  @override
  String get canTurnOnLater => '可随时在设置中开启';

  @override
  String get turnOnInPhoneSettings => '请在手机设置中开启通知';

  @override
  String get openSettings => '打开设置';

  @override
  String get savedEndingSoon => '已收藏，即将结束，抓紧时间！';

  @override
  String get remindOpening => '开幕前一天会提醒你';

  @override
  String get remindEnding => '结束前3天会提醒你';

  @override
  String get savedRemindOpening => '已收藏，开幕前一天会提醒你';

  @override
  String get savedRemindEnding => '已收藏，结束前3天会提醒你';

  @override
  String get savedToast => '已收藏';

  @override
  String get unsavedToast => '已取消收藏';

  @override
  String get undo => '撤销';

  @override
  String get connectionUnstable => '连接不稳定，请重试';

  @override
  String get promptTitle => '要在结束前提醒你吗?';

  @override
  String get promptBody =>
      '在收藏的展览、快闪店结束前3天，或尚未开始时在开幕前一天的上午10点提醒你。除此之外，只发送推荐活动上线和公告等必要通知';

  @override
  String get later => '以后再说';

  @override
  String get getNotifications => '接收通知';

  @override
  String get onboardingNotiTitle => '要提醒你别错过吗?';

  @override
  String get onboardingNotiSub => '只在需要时发送';

  @override
  String get reasonEnding => '收藏的展览、快闪店结束前3天上午10点';

  @override
  String get reasonOpening => '收藏的快闪店开幕前一天上午10点';

  @override
  String get reasonNews => '你推荐的活动上线时，以及OFFHOUR公告';

  @override
  String get regionNewsOptIn => '(可选)关注地区有新活动时通知我';

  @override
  String get regionNewsOptInSub => '可能包含推广信息，可随时在设置 > 通知中关闭';

  @override
  String get linkInvalid => '请检查链接格式';

  @override
  String get submitThanks => '感谢推荐！我们确认后会添加';

  @override
  String get submitFailed => '发送失败，请检查网络连接';

  @override
  String get submitTitle => '推荐活动';

  @override
  String get close => '关闭';

  @override
  String get submitIntro => '告诉我们OFFHOUR上没有的快闪店、展览或博览会，我们确认添加后会通知你';

  @override
  String get eventName => '活动名称';

  @override
  String get eventNameHint => '例如：○○品牌圣水快闪店';

  @override
  String get link => '链接';

  @override
  String get linkHint => 'Instagram或官网链接';

  @override
  String get regionOptional => '地区(可选)';

  @override
  String get notSure => '不确定';

  @override
  String get submitButton => '提交';

  @override
  String get discardTitle => '正在填写的内容将会丢失';

  @override
  String get keepWriting => '继续填写';

  @override
  String get leave => '离开';

  @override
  String get docOpenFailed => '无法打开文档，请检查网络连接';

  @override
  String get version => '版本';

  @override
  String get terms => '服务条款';

  @override
  String get privacyPolicy => '隐私政策';

  @override
  String get dataSources => '数据来源';

  @override
  String get openSourceLicenses => '开源许可';

  @override
  String get contactUs => '联系我们';

  @override
  String get contactSubject => '[OFFHOUR 咨询]';

  @override
  String contactBodyVersion(String version) {
    return '应用版本：$version';
  }

  @override
  String get emailCopied => '已复制邮箱地址';

  @override
  String get savedTitle => '我的日历';

  @override
  String get toVisit => '想去的地方';

  @override
  String get periodChanged => '日期已变更';

  @override
  String get eventRemoved => '该活动信息已下架';

  @override
  String endedCount(int count) {
    return '已结束 $count';
  }

  @override
  String get noSavedYet => '还没有收藏';

  @override
  String get noSavedHint => '在日历中收藏想去的地方吧';

  @override
  String get goToCalendar => '去看日历';

  @override
  String get justNow => '刚刚';

  @override
  String minutesAgo(int minutes) {
    return '$minutes分钟前';
  }

  @override
  String hoursAgo(int hours) {
    return '$hours小时前';
  }

  @override
  String get yesterday => '昨天';

  @override
  String get markAllRead => '全部已读';

  @override
  String get noInbox => '暂无通知';

  @override
  String get reportThanks => '感谢告知，我们会在24小时内核实并修正';

  @override
  String get reportTitle => '哪里信息有误?';

  @override
  String get reportHint => '请告诉我们哪里不对';

  @override
  String get reportSend => '提交';

  @override
  String get reportDuplicate => '你今天已经反馈过了，我们正在核实';

  @override
  String get reasonPeriod => '日期不对';

  @override
  String get reasonPlace => '地点不对';

  @override
  String get reasonHours => '营业时间不对';

  @override
  String get reasonEnded => '已经结束了';

  @override
  String get reasonOther => '其他';

  @override
  String get feedbackIntro => '请随意写下不便之处或希望改进的地方，会直接发送给运营团队';

  @override
  String get feedbackHint => '例如：希望能直接在地图中打开路线';

  @override
  String get feedbackFailed => '发送失败，请检查网络后重试';

  @override
  String get send => '发送';

  @override
  String get pushChannelName => '消息·公告';

  @override
  String get pushChannelDescription => '关注地区的新活动消息和OFFHOUR公告';

  @override
  String get view => '查看';

  @override
  String get newBadgeSemantics => '新开幕';

  @override
  String get genreAll => '全部';

  @override
  String get genrePopupFashionBeauty => '时尚美妆';

  @override
  String get genrePopupFnb => '美食';

  @override
  String get genrePopupEntertainment => '娱乐';

  @override
  String get genrePopupLiving => '生活家居';

  @override
  String get genrePopupTech => '科技';

  @override
  String get genreExhibitionArt => '美术';

  @override
  String get genreExhibitionPhoto => '摄影';

  @override
  String get genreExhibitionCraft => '设计·工艺';

  @override
  String get genreExhibitionExperience => '媒体艺术·体验';

  @override
  String get genreExhibitionHistory => '历史·科学';

  @override
  String get genreFairArt => '艺术·插画';

  @override
  String get genreFairLiving => '家居·室内设计';

  @override
  String get genreFairFood => '美食·饮品';

  @override
  String get genreFairFamily => '宠物·育儿';

  @override
  String get genreFairBeauty => '美容·健康';

  @override
  String get genreFairHobby => '爱好·游戏';

  @override
  String get tabCategories => '分类';

  @override
  String categoriesScope(String regions) {
    return '$regions · 正在举办或即将开始';
  }

  @override
  String get categoriesEmpty => '暂无已分类的活动';

  @override
  String genreOpenNow(int count) {
    return '正在举办 ($count)';
  }

  @override
  String genreUpcoming(int count) {
    return '即将开始 ($count)';
  }

  @override
  String get genreEmpty => '暂无正在举办或即将开始的活动';
}

/// The translations for Chinese, using the Han script (`zh_Hant`).
class AppLocalizationsZhHant extends AppLocalizationsZh {
  AppLocalizationsZhHant() : super('zh_Hant');

  @override
  String get appName => 'OFFHOUR';

  @override
  String get tabHome => '首頁';

  @override
  String get tabSaved => '收藏';

  @override
  String get tabSettings => '設定';

  @override
  String get languageTitle => '語言';

  @override
  String get languageSystem => '跟隨系統';

  @override
  String get categoryPopup => '快閃店';

  @override
  String get categoryExhibition => '展覽';

  @override
  String get categoryFair => '博覽會';

  @override
  String get regionSeongsu => '聖水';

  @override
  String get regionYongsan => '龍山';

  @override
  String get regionHongdae => '弘大';

  @override
  String get regionHapjeong => '合井';

  @override
  String get regionYeouido => '汝矣島';

  @override
  String get regionSongpa => '松坡';

  @override
  String get regionJongno => '鍾路';

  @override
  String get regionEuljiro => '乙支路';

  @override
  String get regionApgujeong => '狎鷗亭';

  @override
  String get regionSinsa => '新沙';

  @override
  String get regionSamseong => '三成';

  @override
  String get regionGangnam => '江南';

  @override
  String get regionsAll => '全部地區';

  @override
  String regionsTwo(String first, String second) {
    return '$first、$second';
  }

  @override
  String regionsMore(String first, int others) {
    return '$first 等$others處';
  }

  @override
  String get sortEnding => '即將結束';

  @override
  String get sortNewest => '最新開幕';

  @override
  String get filterFree => '僅免費';

  @override
  String get filterWalkIn => '無需預約';

  @override
  String get entryWalkIn => '現場入場';

  @override
  String get entryReservation => '需預約';

  @override
  String get entryReservationPreferred => '預約優先';

  @override
  String get entryReservationPreferredDetail => '預約優先(也可現場入場)';

  @override
  String get admissionFree => '免費';

  @override
  String get admissionPaid => '收費';

  @override
  String countPlaces(int count) {
    return '$count處';
  }

  @override
  String get today => '今天';

  @override
  String get weekendTop => '週末';

  @override
  String get weekendMain => '六·日';

  @override
  String get thisWeekend => '本週末';

  @override
  String headingToday(String date) {
    return '今天($date)';
  }

  @override
  String headingWeekend(String range) {
    return '本週末($range)';
  }

  @override
  String headingDate(String date, String weekday) {
    return '$date($weekday)';
  }

  @override
  String listHeading(String when, String category, int count) {
    return '$when開放的$category $count處';
  }

  @override
  String listHeadingNoCount(String when, String category) {
    return '$when開放的$category';
  }

  @override
  String emptyOpenDay(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': '快閃店',
      'exhibition': '展覽',
      'fair': '博覽會',
      'other': '活動',
    });
    return '這一天沒有開放的$_temp0';
  }

  @override
  String emptyOpenMonth(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': '快閃店',
      'exhibition': '展覽',
      'fair': '博覽會',
      'other': '活動',
    });
    return '本月沒有開放的$_temp0';
  }

  @override
  String emptyFilteredDay(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': '快閃店',
      'exhibition': '展覽',
      'fair': '博覽會',
      'other': '活動',
    });
    return '這一天沒有符合條件的$_temp0';
  }

  @override
  String emptyFilteredMonth(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': '快閃店',
      'exhibition': '展覽',
      'fair': '博覽會',
      'other': '活動',
    });
    return '本月沒有符合條件的$_temp0';
  }

  @override
  String daySheetEmpty(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'popup': '快閃店',
      'exhibition': '展覽',
      'fair': '博覽會',
      'other': '活動',
    });
    return '這一天沒有開放的$_temp0';
  }

  @override
  String get clearFilters => '清除條件';

  @override
  String seeCategory(String category) {
    return '查看$category';
  }

  @override
  String get pastDate => '該日期已過，請選擇今天或之後的日期';

  @override
  String get prevMonth => '上個月';

  @override
  String get nextMonth => '下個月';

  @override
  String calendarDaySemantics(String date, int count) {
    return '$date，$count個活動';
  }

  @override
  String get search => '搜尋';

  @override
  String changeRegionSemantics(String current) {
    return '切換地區，目前$current';
  }

  @override
  String get viewAsList => '列表顯示';

  @override
  String get viewAsCalendar => '日曆顯示';

  @override
  String get badgeEnded => '已結束';

  @override
  String badgeStartsIn(int days) {
    return '$days天後開始';
  }

  @override
  String get badgeEndsToday => '今天結束';

  @override
  String get offlineTitle => '請檢查網路連線';

  @override
  String get offlineBody => '連線後請再試一次';

  @override
  String get retry => '重試';

  @override
  String get loading => '載入中';

  @override
  String get share => '分享';

  @override
  String get endedEvent => '該活動已結束';

  @override
  String get titleCopied => '已複製活動名稱';

  @override
  String get endingSoon => '即將結束';

  @override
  String get address => '地址';

  @override
  String get addressCopied => '已複製地址';

  @override
  String get openingHours => '營業時間';

  @override
  String get openingHoursUnknown => '營業時間請查看官方頁面';

  @override
  String get entry => '入場';

  @override
  String get admission => '門票';

  @override
  String get source => '資訊來源';

  @override
  String get directions => '路線';

  @override
  String get officialPage => '官方頁面';

  @override
  String get reportWrongInfo => '資訊有誤';

  @override
  String get whichMap => '用哪個地圖打開?';

  @override
  String get cancel => '取消';

  @override
  String get unsave => '取消收藏';

  @override
  String get save => '收藏';

  @override
  String get eventNotFound => '找不到該活動';

  @override
  String get eventNotFoundBody => '活動可能已結束或資訊已下架';

  @override
  String get removedFromSaved => '已從收藏中刪除';

  @override
  String get removeFromSaved => '從收藏中刪除';

  @override
  String get goHome => '返回首頁';

  @override
  String get mapNaver => 'Naver地圖';

  @override
  String get mapKakao => 'Kakao地圖';

  @override
  String get mapApple => 'Apple地圖';

  @override
  String get mapGoogle => 'Google地圖';

  @override
  String shareHeader(String title) {
    return '[OFFHOUR] $title';
  }

  @override
  String shareMore(String url) {
    return '查看詳情 👉 $url';
  }

  @override
  String get searchHint => '搜尋快閃店、展覽、博覽會、品牌';

  @override
  String get clearSearch => '清除搜尋詞';

  @override
  String get searchTooShort => '請輸入至少兩個字';

  @override
  String get searchIdleHint => '請輸入活動名稱或品牌';

  @override
  String get popularNow => '目前收藏最多';

  @override
  String rankSemantics(int rank) {
    return '第$rank名';
  }

  @override
  String searchNoResult(String query) {
    return '還沒有「$query」相關活動';
  }

  @override
  String get searchNoResultBody => '告訴我們，我們會確認後新增';

  @override
  String get tellUs => '告訴我們';

  @override
  String get sectionOngoing => '進行中';

  @override
  String get sectionUpcoming => '即將開始';

  @override
  String get sectionEnded => '已結束';

  @override
  String get notifications => '通知';

  @override
  String get on => '開';

  @override
  String get off => '關';

  @override
  String get inbox => '收到的通知';

  @override
  String newNotifications(int count) {
    return '$count則新通知';
  }

  @override
  String get interestRegions => '關注地區';

  @override
  String get submitEvent => '推薦活動';

  @override
  String get sendFeedback => '傳送意見回饋';

  @override
  String get feedbackSent => '意見已送出，謝謝！';

  @override
  String get aboutApp => '關於應用程式';

  @override
  String get chooseLanguage => '選擇語言';

  @override
  String get skip => '略過';

  @override
  String get onboardingRegionTitle => '你常去哪裡玩?';

  @override
  String get onboardingRegionAllHint => '選得越多，看到的地方越多';

  @override
  String get onboardingRegionHint => '我們會優先顯示所選地區的展覽和快閃店，之後可以更改';

  @override
  String get startAllRegions => '從全部地區開始';

  @override
  String startNRegions(int count) {
    return '從$count個地區開始';
  }

  @override
  String get whichRegions => '想看哪些地區?';

  @override
  String get showAllRegions => '顯示全部地區';

  @override
  String showNRegions(int count) {
    return '顯示$count個地區';
  }

  @override
  String get tagline => '無聊的時候，就來OFFHOUR';

  @override
  String get notiChannelName => '收藏活動提醒';

  @override
  String get notiChannelDescription => '在收藏的活動開幕前一天和結束前3天提醒你';

  @override
  String get reminderEndingBody => '3天後結束，別錯過了';

  @override
  String get reminderOpeningBody => '明天開幕，別錯過第一天';

  @override
  String get phoneNotificationsOff => '手機設定中已關閉OFFHOUR通知';

  @override
  String get openPhoneSettings => '開啟手機設定';

  @override
  String get endingReminderTitle => '結束前3天提醒';

  @override
  String get endingReminderSubtitle => '收藏的活動結束前3天上午10點提醒你';

  @override
  String get notificationsTurnedOff => '已關閉通知';

  @override
  String get notificationsTurnedOn => '已開啟通知';

  @override
  String get openingReminderTitle => '開幕前一天提醒';

  @override
  String get openingReminderSubtitle => '收藏的活動若尚未開始，會在開幕前一天上午10點提醒你';

  @override
  String get openingReminderOn => '已開啟開幕前一天提醒';

  @override
  String get openingReminderOff => '已關閉開幕前一天提醒';

  @override
  String get regionNewsTitle => '關注地區新活動提醒';

  @override
  String regionNewsSubtitle(String regions) {
    return '$regions有新活動時通知你，可能包含推廣資訊';
  }

  @override
  String get regionNewsOff => '已關閉地區提醒';

  @override
  String get regionNewsOn => '已開啟地區提醒';

  @override
  String get canTurnOnLater => '可隨時在設定中開啟';

  @override
  String get turnOnInPhoneSettings => '請在手機設定中開啟通知';

  @override
  String get openSettings => '開啟設定';

  @override
  String get savedEndingSoon => '已收藏，即將結束，把握時間！';

  @override
  String get remindOpening => '開幕前一天會提醒你';

  @override
  String get remindEnding => '結束前3天會提醒你';

  @override
  String get savedRemindOpening => '已收藏，開幕前一天會提醒你';

  @override
  String get savedRemindEnding => '已收藏，結束前3天會提醒你';

  @override
  String get savedToast => '已收藏';

  @override
  String get unsavedToast => '已取消收藏';

  @override
  String get undo => '復原';

  @override
  String get connectionUnstable => '連線不穩定，請重試';

  @override
  String get promptTitle => '要在結束前提醒你嗎?';

  @override
  String get promptBody =>
      '在收藏的展覽、快閃店結束前3天，或尚未開始時在開幕前一天的上午10點提醒你。除此之外，只傳送推薦活動上線和公告等必要通知';

  @override
  String get later => '以後再說';

  @override
  String get getNotifications => '接收通知';

  @override
  String get onboardingNotiTitle => '要提醒你別錯過嗎?';

  @override
  String get onboardingNotiSub => '只在需要時傳送';

  @override
  String get reasonEnding => '收藏的展覽、快閃店結束前3天上午10點';

  @override
  String get reasonOpening => '收藏的快閃店開幕前一天上午10點';

  @override
  String get reasonNews => '你推薦的活動上線時，以及OFFHOUR公告';

  @override
  String get regionNewsOptIn => '(選填)關注地區有新活動時通知我';

  @override
  String get regionNewsOptInSub => '可能包含推廣資訊，可隨時在設定 > 通知中關閉';

  @override
  String get linkInvalid => '請檢查連結格式';

  @override
  String get submitThanks => '感謝推薦！我們確認後會新增';

  @override
  String get submitFailed => '傳送失敗，請檢查網路連線';

  @override
  String get submitTitle => '推薦活動';

  @override
  String get close => '關閉';

  @override
  String get submitIntro => '告訴我們OFFHOUR上沒有的快閃店、展覽或博覽會，我們確認新增後會通知你';

  @override
  String get eventName => '活動名稱';

  @override
  String get eventNameHint => '例如：○○品牌聖水快閃店';

  @override
  String get link => '連結';

  @override
  String get linkHint => 'Instagram或官網連結';

  @override
  String get regionOptional => '地區(選填)';

  @override
  String get notSure => '不確定';

  @override
  String get submitButton => '提交';

  @override
  String get discardTitle => '正在填寫的內容將會遺失';

  @override
  String get keepWriting => '繼續填寫';

  @override
  String get leave => '離開';

  @override
  String get docOpenFailed => '無法開啟文件，請檢查網路連線';

  @override
  String get version => '版本';

  @override
  String get terms => '服務條款';

  @override
  String get privacyPolicy => '隱私權政策';

  @override
  String get dataSources => '資料來源';

  @override
  String get openSourceLicenses => '開源授權';

  @override
  String get contactUs => '聯絡我們';

  @override
  String get contactSubject => '[OFFHOUR 諮詢]';

  @override
  String contactBodyVersion(String version) {
    return '應用程式版本：$version';
  }

  @override
  String get emailCopied => '已複製電子郵件地址';

  @override
  String get savedTitle => '我的日曆';

  @override
  String get toVisit => '想去的地方';

  @override
  String get periodChanged => '日期已變更';

  @override
  String get eventRemoved => '該活動資訊已下架';

  @override
  String endedCount(int count) {
    return '已結束 $count';
  }

  @override
  String get noSavedYet => '還沒有收藏';

  @override
  String get noSavedHint => '在日曆中收藏想去的地方吧';

  @override
  String get goToCalendar => '去看日曆';

  @override
  String get justNow => '剛剛';

  @override
  String minutesAgo(int minutes) {
    return '$minutes分鐘前';
  }

  @override
  String hoursAgo(int hours) {
    return '$hours小時前';
  }

  @override
  String get yesterday => '昨天';

  @override
  String get markAllRead => '全部已讀';

  @override
  String get noInbox => '暫無通知';

  @override
  String get reportThanks => '感謝告知，我們會在24小時內核實並修正';

  @override
  String get reportTitle => '哪裡資訊有誤?';

  @override
  String get reportHint => '請告訴我們哪裡不對';

  @override
  String get reportSend => '提交';

  @override
  String get reportDuplicate => '你今天已經回報過了，我們正在核實';

  @override
  String get reasonPeriod => '日期不對';

  @override
  String get reasonPlace => '地點不對';

  @override
  String get reasonHours => '營業時間不對';

  @override
  String get reasonEnded => '已經結束了';

  @override
  String get reasonOther => '其他';

  @override
  String get feedbackIntro => '請隨意寫下不便之處或希望改進的地方，會直接傳送給營運團隊';

  @override
  String get feedbackHint => '例如：希望能直接在地圖中開啟路線';

  @override
  String get feedbackFailed => '傳送失敗，請檢查網路後重試';

  @override
  String get send => '傳送';

  @override
  String get pushChannelName => '消息·公告';

  @override
  String get pushChannelDescription => '關注地區的新活動消息和OFFHOUR公告';

  @override
  String get view => '查看';

  @override
  String get newBadgeSemantics => '新開幕';

  @override
  String get genreAll => '全部';

  @override
  String get genrePopupFashionBeauty => '時尚美妝';

  @override
  String get genrePopupFnb => '美食';

  @override
  String get genrePopupEntertainment => '娛樂';

  @override
  String get genrePopupLiving => '生活家居';

  @override
  String get genrePopupTech => '科技';

  @override
  String get genreExhibitionArt => '美術';

  @override
  String get genreExhibitionPhoto => '攝影';

  @override
  String get genreExhibitionCraft => '設計·工藝';

  @override
  String get genreExhibitionExperience => '媒體藝術·體驗';

  @override
  String get genreExhibitionHistory => '歷史·科學';

  @override
  String get genreFairArt => '藝術·插畫';

  @override
  String get genreFairLiving => '家居·室內設計';

  @override
  String get genreFairFood => '美食·飲品';

  @override
  String get genreFairFamily => '寵物·育兒';

  @override
  String get genreFairBeauty => '美容·健康';

  @override
  String get genreFairHobby => '愛好·遊戲';

  @override
  String get tabCategories => '分類';

  @override
  String categoriesScope(String regions) {
    return '$regions · 正在舉辦或即將開始';
  }

  @override
  String get categoriesEmpty => '暫無已分類的活動';

  @override
  String genreOpenNow(int count) {
    return '正在舉辦 ($count)';
  }

  @override
  String genreUpcoming(int count) {
    return '即將開始 ($count)';
  }

  @override
  String get genreEmpty => '暫無正在舉辦或即將開始的活動';
}
