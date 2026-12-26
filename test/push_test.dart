import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/core/local_keys.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/data/regions.dart';
import 'package:offhour/features/event_detail/event_detail_screen.dart';
import 'package:offhour/features/home/home_providers.dart';
import 'package:offhour/features/notifications/notification_gateways.dart';
import 'package:offhour/features/notifications/notification_providers.dart';
import 'package:offhour/features/push/push_inbox_screen.dart';
import 'package:offhour/features/push/push_inbox_store.dart';
import 'package:offhour/features/push/push_message.dart';
import 'package:offhour/features/push/push_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  group('푸시 데이터', () {
    test('열 화면: link 우선, 없으면 eventId → 행사 상세, 허용 안 된 주소는 무시', () {
      expect(pushLinkFrom({'link': '/event/abc_1'}), '/event/abc_1');
      expect(pushLinkFrom({'link': '/my'}), '/my');
      expect(pushLinkFrom({'eventId': 'e9'}), '/event/e9');
      expect(pushLinkFrom({'link': 'https://evil.example'}), isNull);
      expect(pushLinkFrom({'link': '/event/../settings'}), isNull);
      expect(pushLinkFrom({'link': '/settings'}), isNull);
      expect(pushLinkFrom({'link': '/bad', 'eventId': 'e1'}), '/event/e1');
      expect(pushLinkFrom({}), isNull);
    });

    test('제목·내용이 모두 없으면(조용한 데이터 메시지) 알림함에 넣지 않음', () {
      PushMessage? from(String? t, String? b) => PushMessage.from(
        id: 'm',
        title: t,
        body: b,
        data: const {},
        receivedAt: DateTime.utc(2026),
      );
      expect(from(null, null), isNull);
      expect(from(' ', ''), isNull);
      expect(from(null, '내용만')?.title, '오프아워');
    });

    test('기기 저장 형식으로 오가도 같은 값', () {
      final m = push('a', link: '/event/x').copyWith(read: true);
      expect(PushMessage.fromJson(m.toJson()), m);
      expect(PushMessage.fromJson({'id': 1}), isNull);
    });

    test('같은 푸시는 한 건 (백그라운드에서 받고 다시 눌러도), 읽음은 유지, 최대 30건', () {
      IList<PushMessage> list = const IListConst([]);
      list = PushInboxStore.insert(list, push('a').copyWith(read: true));
      list = PushInboxStore.insert(list, push('b'));
      list = PushInboxStore.insert(list, push('a'));
      expect(list.map((m) => m.id), ['a', 'b']);
      expect(list.first.read, isTrue);
      for (var i = 0; i < 40; i++) {
        list = PushInboxStore.insert(list, push('n$i'));
      }
      expect(list, hasLength(PushInboxStore.limit));
      expect(list.first.id, 'n39');
    });
  });

  group('상태 (Notifier)', () {
    late SharedPreferences prefs;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    ProviderContainer container({
      NotiPermission permission = NotiPermission.granted,
      FakePush? fake,
    }) {
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...fakeBackend(permission: FakePermission(permission), push: fake),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('받으면 바로 목록·안 읽은 수에 반영되고 기기에 저장', () async {
      final c = container();
      var unreadNotified = 0;
      c.listen(pushUnreadCountProvider, (_, _) => unreadNotified++);

      c.read(pushInboxProvider.notifier).receive(push('a'));
      expect(c.read(pushUnreadCountProvider), 1);
      expect(PushInboxStore(prefs).load().map((m) => m.id), ['a']);

      c.read(pushInboxProvider.notifier).markRead('a');
      c.read(pushInboxProvider.notifier).markRead('a'); // 이미 읽음 → 알림 없음
      expect(c.read(pushUnreadCountProvider), 0);
      expect(unreadNotified, 2);
    });

    test('백그라운드에서 기록된 푸시를 앱으로 돌아오면 읽어 옴 (이 앱에서 읽은 건 그대로)', () async {
      final c = container();
      final inbox = c.read(pushInboxProvider.notifier)..receive(push('a'));
      inbox.markRead('a');
      // 다른 isolate(백그라운드 처리)가 쓴 것처럼: 'a'를 안 읽음으로 덮고 'b'를 추가
      final store = PushInboxStore(prefs);
      await store.save([push('b'), push('a')].lock);

      await inbox.reloadFromDevice();
      final list = c.read(pushInboxProvider);
      expect(list.map((m) => m.id), ['b', 'a']);
      expect(list.firstWhere((m) => m.id == 'a').read, isTrue);
      expect(c.read(pushUnreadCountProvider), 1);
    });

    test('토픽: 권한이 있으면 공지(all), 관심 지역 알림을 켜면 지역 토픽도', () async {
      final c = container();
      c.listen(pushTopicsProvider, (_, _) {});
      await c.read(notificationPermissionProvider.future);
      expect(c.read(pushTopicsProvider), {'all'}.lock);

      c.read(regionNewsEnabledProvider.notifier).set(true);
      // 관심 지역 없음 = 전체 지역
      expect(c.read(pushTopicsProvider), hasLength(Regions.names.length + 1));

      c.read(selectedRegionsProvider.notifier).set({'seongsu', 'jongno'}.lock);
      expect(
        c.read(pushTopicsProvider),
        {'all', 'region-seongsu', 'region-jongno'}.lock,
      );
      expect(prefs.getBool(LocalKeys.regionNewsEnabled), isTrue);
    });

    test('토픽: 권한이 없으면 전부 해지', () async {
      final c = container(permission: NotiPermission.blocked);
      c.listen(pushTopicsProvider, (_, _) {});
      await c.read(notificationPermissionProvider.future);
      c.read(regionNewsEnabledProvider.notifier).set(true);
      expect(c.read(pushTopicsProvider), isEmpty);
    });

    test('토픽 동기화: 바뀐 것만 구독·해지, 실패한 토픽은 다음에 다시', () async {
      await prefs.setStringList(LocalKeys.pushTopics, [
        'all',
        'region-seongsu',
      ]);
      final fake = FakePush()..failing.add('region-jongno');
      final c = container(fake: fake);
      final sync = c.read(pushTopicSyncProvider);

      await sync.apply({'all', 'region-gangnam', 'region-jongno'}.lock);
      expect(fake.calls, [
        '-region-seongsu',
        '+region-gangnam',
        '+region-jongno',
      ]);
      expect(prefs.getStringList(LocalKeys.pushTopics), [
        'all',
        'region-gangnam',
      ]);

      fake
        ..calls.clear()
        ..failing.clear();
      await sync.apply({'all', 'region-gangnam', 'region-jongno'}.lock);
      expect(fake.calls, ['+region-jongno']);
    });
  });

  group('앱 (받기·누르기)', () {
    Future<FakePush> open(WidgetTester tester, {FakePush? fake}) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'onboarding_done': true,
        'notify_prompt_shown': true,
      });
      final prefs = await SharedPreferences.getInstance();
      final push = fake ?? FakePush();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            // 행사 상세는 "찾을 수 없음"으로 (로딩 애니메이션 없이 화면 이동만 확인)
            ...fakeBackend(
              push: push,
              details: const {'e1': null, 'e2': null, 'e3': null},
            ),
          ],
          child: const OffhourApp(),
        ),
      );
      await tester.pumpAndSettle();
      return push;
    }

    testWidgets('앱을 켜면 공지 토픽 구독', (tester) async {
      final push = await open(tester);
      expect(push.topics, {'all'});
    });

    testWidgets('앱을 보고 있을 때 온 푸시 → 앱 안 배너, "보기"를 누르면 그 행사로', (tester) async {
      final fake = await open(tester);
      fake.foregroundIn.add(push('m1', title: '성수 새 팝업', link: '/event/e1'));
      await tester.pump(); // 스트림으로 받은 푸시 → 배너 표시
      await tester.pump(); // 배너 애니메이션 시작
      await tester.pump(const Duration(seconds: 1)); // 다 올라옴
      expect(find.text('성수 새 팝업'), findsOneWidget);

      await tester.tap(find.text('보기'));
      await tester.pumpAndSettle();
      expect(find.byType(EventDetailScreen), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(EventDetailScreen)),
      );
      expect(container.read(pushUnreadCountProvider), 0);
    });

    testWidgets('백그라운드에서 알림을 눌러 돌아오면 바로 그 행사로 (읽음)', (tester) async {
      final fake = await open(tester);
      fake.openedIn.add(push('m2', link: '/event/e2'));
      await tester.pumpAndSettle();
      final screen = tester.widget<EventDetailScreen>(
        find.byType(EventDetailScreen),
      );
      expect(screen.eventId, 'e2');
    });

    testWidgets('꺼진 앱을 알림으로 켜면 첫 화면 뒤 그 화면으로', (tester) async {
      await open(
        tester,
        fake: FakePush(initialMessage: push('m3', link: '/event/e3')),
      );
      final screen = tester.widget<EventDetailScreen>(
        find.byType(EventDetailScreen),
      );
      expect(screen.eventId, 'e3');
    });

    testWidgets('설정 > 받은 알림: 안 읽은 수, 누르면 읽음 + 화면 이동', (tester) async {
      final fake = await open(tester);
      fake.foregroundIn.add(push('m4', title: '공지', link: '/my'));
      await tester.pumpAndSettle(const Duration(seconds: 6)); // 배너가 사라질 때까지

      await tester.tap(find.widgetWithText(NavigationDestination, '설정'));
      await tester.pumpAndSettle();
      expect(find.text('새 알림 1'), findsOneWidget);

      await tester.tap(find.text('받은 알림'));
      await tester.pumpAndSettle();
      expect(find.byType(PushInboxTile), findsOneWidget);
      await tester.tap(find.byType(PushInboxTile));
      await tester.pumpAndSettle();
      expect(find.text('내 캘린더'), findsWidgets);
    });
  });
}
