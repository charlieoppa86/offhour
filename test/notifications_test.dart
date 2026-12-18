import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/core/seoul_time.dart';
import 'package:offhour/features/notifications/ending_reminders.dart';
import 'package:offhour/features/notifications/notification_gateways.dart';
import 'package:offhour/features/notifications/notification_providers.dart';
import 'package:offhour/features/notifications/notification_settings_screen.dart';
import 'package:offhour/features/saves/saves_providers.dart';
import 'package:offhour/l10n/app_localizations.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// 알림 문구는 한국어로 확인
final _ko = lookupAppLocalizations(const Locale('ko'));

/// 2026-12-16 (수) 서울 오후 3시
final _now = DateTime.utc(2026, 12, 16, 6);

SavedEnding _saved(String id, String end) =>
    SavedEnding(eventId: id, title: '행사 $id', endDate: SeoulTime.parseYmd(end));

final _saves = [
  _saved('soon', '2026-12-18'), // 알림 시각(12-15 10시)이 이미 지남 → 빠짐
  _saved('later', '2026-12-31'), // 12-28 10시
  _saved('next', '2026-12-25'), // 12-22 10시
];

/// 알림 설정의 "끝나기 3일 전 알림" 토글 (관심 지역 알림 토글과 구분)
final _endingSwitch = find.widgetWithText(SwitchListTile, '끝나기 3일 전 알림');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SeoulTime.clock = () => _now);
  tearDown(() => SeoulTime.clock = DateTime.now);

  test('찜 알림 제목은 앱 언어 번역 제목, 없으면 원문 (다국어 3단계)', () {
    final saved = [
      SavedEnding(
        eventId: 'a',
        title: '치이카와 팝업',
        endDate: SeoulTime.parseYmd('2026-12-31'),
        titles: const IMapConst({'en': 'Chiikawa Pop-up'}),
      ),
    ];
    final en = lookupAppLocalizations(const Locale('en'));
    final ja = lookupAppLocalizations(const Locale('ja'));
    expect(
      endingReminders(saved, now: _now, l10n: en).single.title,
      'Chiikawa Pop-up',
    );
    expect(
      endingReminders(saved, now: _now, l10n: en).single.body,
      'Ends in 3 days. Go before you miss it',
    );
    expect(endingReminders(saved, now: _now, l10n: ja).single.title, '치이카와 팝업');
  });

  group('오픈 전날 알림 계산 (NOTI-02)', () {
    SavedEnding withStart(String id, String start, String end) => SavedEnding(
      eventId: id,
      title: '행사 $id',
      startDate: SeoulTime.parseYmd(start),
      endDate: SeoulTime.parseYmd(end),
    );

    test('시작 전날 서울 오전 10시, 종료 알림과 다른 ID, 이미 지난 오픈 알림은 빠짐', () {
      final plan = endingReminders(
        [
          withStart(
            'open',
            '2026-12-20',
            '2027-01-10',
          ), // 오픈 12-19 10시, 종료 01-07 10시
          withStart('today', '2026-12-16', '2026-12-31'), // 오픈 알림 12-15 → 지남
        ],
        now: _now,
        l10n: _ko,
      );
      final open = plan.where((r) => r.eventId == 'open').toList();
      expect(open.map((r) => r.at), [
        DateTime.utc(2026, 12, 19, 1),
        DateTime.utc(2027, 1, 7, 1),
      ]);
      expect(open.first.body, '내일 열려요. 첫날 놓치지 마세요');
      expect(open.first.id, openingReminderIdFor('open'));
      expect(open.first.id, isNot(reminderIdFor('open')));
      expect(plan.where((r) => r.eventId == 'today').length, 1); // 종료 알림만
    });

    test('오픈 전날 알림을 끄면 종료 알림만, 시작일을 모르면 종료 알림만', () {
      final saved = [withStart('open', '2026-12-20', '2027-01-10')];
      expect(
        endingReminders(saved, now: _now, l10n: _ko, opening: false).length,
        1,
      );
      expect(
        endingReminders(
          [_saved('x', '2027-01-10')],
          now: _now,
          l10n: _ko,
        ).length,
        1,
      );
    });
  });

  group('종료 알림 계산 (NOTI-01)', () {
    test('종료 3일 전 서울 오전 10시(UTC 01시), 지난 시각은 빼고 가까운 순', () {
      final plan = endingReminders(_saves, now: _now, l10n: _ko);
      expect(plan.map((r) => r.eventId), ['next', 'later']);
      expect(plan.first.at, DateTime.utc(2026, 12, 22, 1));
      expect(plan.first.title, '행사 next');
      expect(plan.first.id, reminderIdFor('next'));
    });

    test('알림 ID는 행사 ID마다 고정된 양의 정수', () {
      expect(reminderIdFor('abc'), reminderIdFor('abc'));
      expect(reminderIdFor('abc'), isNot(reminderIdFor('abd')));
      for (final id in ['a', 'seoul_api_12345', '아주긴한글행사아이디']) {
        expect(reminderIdFor(id), inInclusiveRange(0, 0x7fffffff));
      }
    });

    test('iOS 한도 때문에 가까운 순 60개까지만', () {
      final many = [
        for (var i = 0; i < 80; i++)
          SavedEnding(
            eventId: 'e$i',
            title: 't',
            endDate: DateTime.utc(2027).add(Duration(days: i)),
          ),
      ];
      final plan = endingReminders(many, now: _now, l10n: _ko);
      expect(plan.length, maxScheduledReminders);
      expect(plan.last.eventId, 'e59');
    });
  });

  group('예약 계획 (reminderPlanProvider)', () {
    late SharedPreferences prefs;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    Future<ProviderContainer> container(NotiPermission permission) async {
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...fakeBackend(
            savedEndings: _saves,
            permission: FakePermission(permission),
          ),
        ],
      );
      addTearDown(c.dispose);
      c.listen(reminderPlanProvider, (_, _) {});
      c.listen(savedEndingsProvider, (_, _) {}); // 권한이 없으면 계획이 구독하지 않음
      await c.read(notificationPermissionProvider.future);
      await c.read(savedEndingsProvider.future);
      return c;
    }

    test('켜짐 + 권한 허용 → 찜 기준 예약, 끄면 전부 취소(빈 목록)', () async {
      final c = await container(NotiPermission.granted);
      expect(c.read(notificationsActiveProvider), isTrue);
      expect(c.read(reminderPlanProvider)?.map((r) => r.eventId), [
        'next',
        'later',
      ]);

      c.read(notifyEnabledProvider.notifier).set(false);
      expect(c.read(reminderPlanProvider), isEmpty);
      expect(prefs.getBool('notify_enabled'), isFalse);
    });

    test('기기 권한이 없으면 예약 없음', () async {
      final c = await container(NotiPermission.blocked);
      expect(c.read(notificationsActiveProvider), isFalse);
      expect(c.read(reminderPlanProvider), isEmpty);
    });
  });

  group('알림 설정 화면 (SCR-008)', () {
    late FakePermission permission;
    late FakeScheduler scheduler;

    Future<void> open(WidgetTester tester, NotiPermission initial) async {
      SharedPreferences.setMockInitialValues({'onboarding_done': true});
      PackageInfo.setMockInitialValues(
        appName: '오프아워',
        packageName: 'app.offhour',
        version: '1.0.0',
        buildNumber: '1',
        buildSignature: '',
      );
      final prefs = await SharedPreferences.getInstance();
      permission = FakePermission(initial);
      scheduler = FakeScheduler();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            ...fakeBackend(
              savedEndings: _saves,
              permission: permission,
              scheduler: scheduler,
            ),
          ],
          child: const OffhourApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(NavigationDestination, '설정'));
      await tester.pumpAndSettle();
    }

    Future<void> openNotificationScreen(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(ListTile, '알림'));
      await tester.pumpAndSettle();
      expect(find.byType(NotificationSettingsScreen), findsOneWidget);
    }

    bool switchValue(WidgetTester tester) =>
        tester.widget<SwitchListTile>(_endingSwitch).value;

    testWidgets('앱이 켜지면 찜 기준으로 알림을 예약하고, 끄면 전부 취소', (tester) async {
      await open(tester, NotiPermission.granted);
      expect(scheduler.onOpen, isNotNull);
      expect(scheduler.last?.map((r) => r.eventId), ['next', 'later']);
      expect(find.text('켜짐'), findsOneWidget);

      await openNotificationScreen(tester);
      expect(switchValue(tester), isTrue);
      expect(find.text('휴대폰 설정 열기'), findsNothing);

      await tester.tap(_endingSwitch);
      await tester.pumpAndSettle();
      expect(find.text('알림을 껐어요'), findsOneWidget);
      expect(switchValue(tester), isFalse);
      expect(scheduler.last, isEmpty);
    });

    testWidgets('아직 안 물어봤으면 켤 때 권한 요청 → 허용 시 예약', (tester) async {
      await open(tester, NotiPermission.requestable);
      expect(find.text('꺼짐'), findsOneWidget);
      expect(scheduler.last, isEmpty);

      await openNotificationScreen(tester);
      expect(switchValue(tester), isFalse);
      await tester.tap(_endingSwitch);
      await tester.pumpAndSettle();

      expect(permission.requests, 1);
      expect(find.text('알림을 켰어요'), findsOneWidget);
      expect(switchValue(tester), isTrue);
      expect(scheduler.last?.length, 2);
    });

    testWidgets('기기 권한 거부: 배너 + 회색 토글, 설정에서 허용하고 돌아오면 켜짐', (tester) async {
      await open(tester, NotiPermission.blocked);
      await openNotificationScreen(tester);

      expect(find.text('휴대폰 설정에서 오프아워 알림이 꺼져 있어요'), findsOneWidget);
      expect(tester.widget<SwitchListTile>(_endingSwitch).onChanged, isNull);

      await tester.tap(find.text('휴대폰 설정 열기'));
      expect(permission.settingsOpened, 1);

      // 휴대폰 설정에서 허용 → 앱으로 돌아옴
      permission.current = NotiPermission.granted;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.text('휴대폰 설정에서 오프아워 알림이 꺼져 있어요'), findsNothing);
      expect(switchValue(tester), isTrue);
      expect(scheduler.last?.length, 2);
    });
  });
}
