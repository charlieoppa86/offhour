import 'dart:async';
import 'dart:ui' show Locale, Rect;

import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:offhour/core/analytics.dart';
import 'package:offhour/core/app_language.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/core/seoul_time.dart';
import 'package:offhour/data/calendar_repository.dart';
import 'package:offhour/data/event_detail.dart';
import 'package:offhour/data/event_summary.dart';
import 'package:offhour/features/event_detail/external_actions.dart';
import 'package:offhour/features/feedback/feedback_gateway.dart';
import 'package:offhour/features/notifications/ending_reminders.dart';
import 'package:offhour/features/report/report_gateway.dart';
import 'package:offhour/features/notifications/notification_gateways.dart';
import 'package:offhour/features/notifications/notification_providers.dart';
import 'package:offhour/features/push/push_gateway.dart';
import 'package:offhour/features/push/push_message.dart';
import 'package:offhour/features/push/push_providers.dart';
import 'package:offhour/features/saves/saves_providers.dart';
import 'package:offhour/features/saves/saves_sync.dart';
import 'package:offhour/features/search/popular_providers.dart';
import 'package:offhour/features/search/search_providers.dart';
import 'package:offhour/features/splash/startup_providers.dart';
import 'package:offhour/features/submit/submission_gateway.dart';

/// 테스트 기준일: 2026-12-16 (수)
final testToday = DateTime.utc(2026, 12, 16);

/// 테스트 기기 언어 (기본 한국어)
class FixedDevice extends DeviceLocalesNotifier {
  FixedDevice(this.locales);
  final List<Locale> locales;
  @override
  List<Locale> build() => locales;
}

class FixedToday extends TodayNotifier {
  @override
  DateTime build() => testToday;
}

EventSummary ev(
  String id,
  String start,
  String end, {
  EventCategory category = EventCategory.popup,
  String region = 'seongsu',
}) => EventSummary(
  id: id,
  title: '행사 $id',
  category: category,
  region: region,
  startDate: SeoulTime.parseYmd(start),
  endDate: SeoulTime.parseYmd(end),
);

/// Firebase 없이 앱을 돌리기 위한 기본 override.
List<Override> fakeBackend({
  Map<String, List<EventSummary>> months = const {},
  Stream<ISet<String>>? savedIds,
  FakeSaves? saves,
  List<SavedEnding> savedEndings = const [],
  FakePermission? permission,
  FakeScheduler? scheduler,
  Map<String, Object?> details = const {},
  FakeExternalActions? external,
  FakeSync? sync,
  FakeReports? reports,
  FakeSearch? search,
  FakePopular? popular,
  FakeSubmissions? submissions,
  FakeFeedback? feedback,
  FakePush? push,
  Stream<IList<EventSummary>> Function(String month)? monthStream,
  FakeAnalytics? analytics,
  List<Locale> deviceLocales = const [Locale('ko', 'KR')],
}) => [
  analyticsProvider.overrideWithValue(analytics ?? FakeAnalytics()),
  pushGatewayProvider.overrideWithValue(push ?? FakePush()),
  // 개별 발송 주소: 테스트에서는 FCM을 부르지 않음 (주소 없음 → 저장 안 함)
  pushTokenSourceProvider.overrideWithValue(const FakePushToken()),
  feedbackGatewayProvider.overrideWithValue(feedback ?? FakeFeedback()),
  submissionGatewayProvider.overrideWithValue(submissions ?? FakeSubmissions()),
  searchRepositoryProvider.overrideWithValue(search ?? FakeSearch()),
  popularRepositoryProvider.overrideWithValue(popular ?? FakePopular()),
  reportGatewayProvider.overrideWithValue(reports ?? FakeReports()),
  savesSyncProvider.overrideWithValue(sync ?? FakeSync()),
  // 행사 상세: EventDetail = 성공, null = 찾을 수 없음, Exception = 네트워크 오류, 없으면 계속 로딩
  eventDetailProvider.overrideWith(
    (ref, id) => switch (details) {
      _ when !details.containsKey(id) => const Stream<EventDetail?>.empty(),
      _ => switch (details[id]) {
        final Exception e => Stream<EventDetail?>.error(e),
        final EventDetail? d => Stream.value(d),
        _ => throw ArgumentError(id),
      },
    },
  ),
  externalActionsProvider.overrideWithValue(external ?? FakeExternalActions()),
  permissionGatewayProvider.overrideWithValue(
    permission ?? FakePermission(NotiPermission.granted),
  ),
  reminderSchedulerProvider.overrideWithValue(scheduler ?? FakeScheduler()),
  savedEndingsProvider.overrideWith((ref) => Stream.value(savedEndings.lock)),
  todayProvider.overrideWith(FixedToday.new),
  // 테스트는 한국어 기기로 (기존 테스트가 한국어 문구로 화면을 찾음)
  deviceLocalesProvider.overrideWith(() => FixedDevice(deviceLocales)),
  uidProvider.overrideWith((ref) => Stream.value('test-uid')),
  // 스플래시의 서버 새로 받기: 테스트에서는 Firestore 없이 바로 끝냄
  calendarServerRefreshProvider.overrideWithValue((_) async {}),
  calendarMonthProvider.overrideWith(
    (ref, month) =>
        monthStream?.call(month) ??
        Stream.value((months[month] ?? const []).lock),
  ),
  if (saves != null)
    ...saves.overrides
  else
    savedIdsProvider.overrideWith(
      (ref) => savedIds ?? Stream.value(const ISetConst({})),
    ),
  if (saves == null)
    savedEventsProvider.overrideWith(
      (ref) => Stream.value(const IListConst([])),
    ),
];

/// 메모리에서 동작하는 찜 (Firestore 없이 토글·되돌리기 확인용).
/// `fakeBackend(saves: FakeSaves())`로 넘기면 savedIdsProvider·savedEventsProvider도 이 값으로 바뀝니다.
class FakeSaves implements SavesController {
  FakeSaves([Iterable<SavedEvent> initial = const []])
    : _events = {for (final e in initial) e.summary.id: e};

  final Map<String, SavedEvent> _events;
  final _changes = StreamController<void>.broadcast();

  ISet<String> get ids => _events.keys.toISet();
  IList<SavedEvent> get events => _events.values.toIList();

  @override
  SaveToggle? toggle(EventSummary e) {
    final removed = _events.remove(e.id) != null;
    if (!removed) _events[e.id] = SavedEvent(summary: e);
    _changes.add(null);
    return removed ? SaveToggle.removed : SaveToggle.saved;
  }

  @override
  void remove(String eventId) {
    _events.remove(eventId);
    _changes.add(null);
  }

  List<Override> get overrides => [
    savesControllerProvider.overrideWithValue(this),
    savedIdsProvider.overrideWith((ref) async* {
      yield ids;
      yield* _changes.stream.map((_) => ids);
    }),
    savedEventsProvider.overrideWith((ref) async* {
      yield events;
      yield* _changes.stream.map((_) => events);
    }),
  ];
}

/// API-010 비교 흉내: 몇 번, 어떤 조건으로 불렸는지만 기록합니다.
class FakeSync implements SavesSync {
  final runs = <bool>[];

  @override
  Future<void> run({bool force = false}) async => runs.add(force);
}

/// 기기 알림 권한 흉내. [afterRequest]: 시스템 창에서 사용자가 고른 결과.
class FakePermission implements PermissionGateway {
  FakePermission(this.current, {this.afterRequest = NotiPermission.granted});

  NotiPermission current;
  final NotiPermission afterRequest;
  int requests = 0;
  int settingsOpened = 0;

  @override
  Future<NotiPermission> status() async => current;

  @override
  Future<NotiPermission> request() async {
    requests++;
    if (current == NotiPermission.requestable) current = afterRequest;
    return current;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;
}

/// 알림 예약 기록만 남깁니다.
class FakeScheduler implements ReminderScheduler {
  final plans = <IList<EndingReminder>>[];
  void Function(String eventId)? onOpen;

  IList<EndingReminder>? get last => plans.isEmpty ? null : plans.last;

  @override
  Future<void> init({required void Function(String eventId) onOpen}) async =>
      this.onOpen = onOpen;

  @override
  Future<void> apply(IList<EndingReminder> plan) async => plans.add(plan);
}

/// 지도·링크·공유 흉내. [installed]: 앱 주소(nmap:// 등)를 열 수 있는 스킴. 웹 주소는 늘 열림.
class FakeExternalActions implements ExternalActions {
  FakeExternalActions({this.installed = const {}});

  final Set<String> installed;
  final opened = <Uri>[];
  final shared = <String>[];

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return uri.scheme == 'https' || installed.contains(uri.scheme);
  }

  final openedInApp = <Uri>[];

  @override
  Future<bool> openInApp(Uri uri) async {
    openedInApp.add(uri);
    return true;
  }

  @override
  Future<void> share(String text, {Rect? origin}) async => shared.add(text);
}

/// 신고 전송 흉내. [result]: 서버 응답. [hold]가 있으면 그 Future가 끝날 때까지 전송 중.
class FakeReports implements ReportGateway {
  FakeReports({this.result = ReportResult.created});

  ReportResult result;
  Completer<void>? hold;
  final sent = <(String, ReportReason, String?)>[];

  @override
  Future<ReportResult> submit({
    required String eventId,
    required ReportReason reason,
    String? memo,
  }) async {
    sent.add((eventId, reason, memo));
    await hold?.future;
    return result;
  }
}

/// 검색 흉내: 서버처럼 searchTokens 조각으로 찾고 종료일 늦은 순으로 [pageSize]개씩 돌려줍니다.
/// [delays]: 조각별 응답 지연 (늦게 오는 이전 요청 흉내). [fail]: true면 오류.
/// 인기 순위 (rankings/popular). 기본은 비어 있음 = 찜이 아직 없을 때
class FakePopular implements PopularRepository {
  FakePopular([this.events = const []]);

  final List<EventSummary> events;
  int fetches = 0;

  @override
  Future<List<EventSummary>> fetch() async {
    fetches++;
    return events;
  }
}

class FakeSearch implements SearchRepository {
  FakeSearch([this.events = const [], this.pageSize = 20]);

  final List<SearchHit> events;
  final int pageSize;
  final delays = <String, Duration>{};
  bool fail = false;
  final requests = <(String, Object?)>[];

  static Set<String> _tokens(String text) {
    final chars = normalizeSearch(text).runes.toList();
    return {
      for (var i = 0; i + 1 < chars.length; i++)
        String.fromCharCodes([chars[i], chars[i + 1]]),
    };
  }

  @override
  Future<SearchPage> page(String token, {Object? after}) async {
    requests.add((token, after));
    final delay = delays[token];
    if (delay != null) await Future<void>.delayed(delay);
    if (fail) throw Exception('offline');
    final all =
        events
            .where(
              (h) => {
                ..._tokens(h.event.title),
                ..._tokens(h.brand ?? ''),
              }.contains(token),
            )
            .toList()
          ..sort((a, b) => b.event.endDate.compareTo(a.event.endDate));
    final start = (after as int?) ?? 0;
    final slice = all.skip(start).take(pageSize).toList();
    final next = start + slice.length;
    return (hits: slice, cursor: slice.length == pageSize ? next : null);
  }
}

/// 제보 흉내: 받은 제보를 기록하고 [result]를 돌려줍니다. [hold]를 주면 그 Future가 끝날 때까지 기다립니다.
class FakeFeedback implements FeedbackGateway {
  bool result = true;
  final sent = <String>[];

  @override
  Future<bool> send(String text) async {
    sent.add(text);
    return result;
  }
}

class FakeSubmissions implements SubmissionGateway {
  bool result = true;
  Completer<void>? hold;
  final sent = <({String title, String url, String? region})>[];

  @override
  Future<bool> submit({
    required String title,
    required String url,
    String? region,
  }) async {
    sent.add((title: title, url: url, region: region));
    await hold?.future;
    return result;
  }
}

/// 메모리 FCM. 테스트가 [foregroundIn]·[openedIn]으로 푸시를 넣고, 구독 기록을 확인합니다.
class FakePush implements PushGateway {
  FakePush({this.initialMessage});

  final PushMessage? initialMessage;
  final foregroundIn = StreamController<PushMessage>.broadcast();
  final openedIn = StreamController<PushMessage>.broadcast();
  final topics = <String>{};
  final calls = <String>[];
  final failing = <String>{};

  @override
  Stream<PushMessage> get foreground => foregroundIn.stream;

  @override
  Stream<PushMessage> get opened => openedIn.stream;

  @override
  Future<PushMessage?> initial() async => initialMessage;

  @override
  Future<void> prepare() async {}

  @override
  Future<void> subscribe(String topic) async {
    calls.add('+$topic');
    if (failing.contains(topic)) throw Exception('offline');
    topics.add(topic);
  }

  @override
  Future<void> unsubscribe(String topic) async {
    calls.add('-$topic');
    topics.remove(topic);
  }
}

class FakePushToken implements PushTokenSource {
  const FakePushToken([this.fid]);
  final String? fid;

  @override
  Future<String?> token() async => fid;
}

PushMessage push(
  String id, {
  String? link,
  String title = '알림',
  DateTime? at,
}) => PushMessage(
  id: id,
  title: title,
  body: '$title 내용',
  receivedAt: at ?? DateTime.utc(2026, 12, 16, 1),
  link: link,
);

/// 기록한 분석 이벤트를 "이름 값" 문자열로 모읍니다.
class FakeAnalytics implements Analytics {
  final List<String> logged = [];

  @override
  void appOpen() => logged.add('app_open');

  @override
  void screenView(String screen) => logged.add('screen_view $screen');

  @override
  void eventView(String eventId) => logged.add('event_view $eventId');

  @override
  void eventSave(String eventId, String category) =>
      logged.add('event_save $eventId $category');

  @override
  void shareClick(String eventId) => logged.add('share_click $eventId');

  @override
  void notificationOpen(NotiOpenType type) =>
      logged.add('noti_open ${type.name}');

  /// 사용자 속성 app_language (이벤트 목록과 따로)
  String? language;

  @override
  void setLanguage(String lang) => language = lang;
}
