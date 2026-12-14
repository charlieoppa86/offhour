import 'package:cloud_firestore/cloud_firestore.dart' show FieldValue;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/core/seoul_time.dart';
import 'package:offhour/data/event_summary.dart';
import 'package:offhour/features/saves/my_calendar_screen.dart';
import 'package:offhour/features/saves/saves_sync.dart';
import 'package:offhour/shared/widgets/event_list_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// 오늘(테스트) = 2026-12-16
SavedEvent _s(String id, String end, {SaveChange? change, DateTime? synced}) =>
    SavedEvent(
      summary: ev(id, '2026-12-01', end),
      change: change,
      syncedAt: synced,
    );

void main() {
  group('찜 최신 정보 비교 (API-010)', () {
    final saved = [
      _s('same', '2026-12-20'),
      _s('moved', '2026-12-20'),
      _s('gone', '2026-12-25'),
      _s('back', '2026-12-28', change: SaveChange.removed),
      _s('renamed', '2026-12-30'),
    ];
    final latest = {
      'same': ev('same', '2026-12-01', '2026-12-20'),
      'moved': ev('moved', '2026-12-01', '2026-12-15'),
      'back': ev('back', '2026-12-01', '2026-12-28'),
      'renamed': EventSummary(
        id: 'renamed',
        title: '새 이름',
        category: EventCategory.popup,
        region: 'seongsu',
        startDate: SeoulTime.parseYmd('2026-12-01'),
        endDate: SeoulTime.parseYmd('2026-12-30'),
      ),
    };

    test('기간 변경·내려감·다시 공개·이름 변경을 구분', () {
      final u = syncUpdates(saved, latest);
      expect(u['same'], isEmpty); // syncedAt만 갱신
      expect(u['moved'], {
        'startDate': '2026-12-01',
        'endDate': '2026-12-15',
        'changed': 'period',
      });
      expect(u['gone'], {'changed': 'removed'});
      expect(u['back'], {'changed': FieldValue.delete()});
      expect(u['renamed'], {'title': '새 이름'});
    });

    test('이미 내려감으로 표시된 행사는 다시 쓰지 않음', () {
      final u = syncUpdates([
        _s('x', '2026-12-20', change: SaveChange.removed),
      ], {});
      expect(u['x'], isEmpty);
    });

    test('마지막 비교 후 1시간이 지난 찜이 있을 때만 비교', () {
      final now = DateTime.utc(2026, 12, 16, 6);
      final fresh = _s(
        'a',
        '2026-12-20',
        synced: now.subtract(const Duration(minutes: 30)),
      );
      final stale = _s(
        'b',
        '2026-12-20',
        synced: now.subtract(const Duration(hours: 1)),
      );
      final never = _s('c', '2026-12-20');
      expect(needsSync([fresh], now: now), isFalse);
      expect(needsSync([fresh, stale], now: now), isTrue);
      expect(needsSync([never], now: now), isTrue);
    });
  });

  group('내 캘린더 화면 (SCR-006)', () {
    late FakeSaves saves;
    late FakeSync sync;

    Future<void> open(WidgetTester tester, List<SavedEvent> initial) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'onboarding_done': true,
        'notify_prompt_shown': true,
      });
      final prefs = await SharedPreferences.getInstance();
      saves = FakeSaves(initial);
      sync = FakeSync();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            ...fakeBackend(saves: saves, sync: sync),
          ],
          child: const OffhourApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(NavigationDestination, '내 캘린더'));
      await tester.pumpAndSettle();
      expect(find.byType(MyCalendarScreen), findsOneWidget);
    }

    List<String> visibleTitles(WidgetTester tester) => tester
        .widgetList<EventListTile>(find.byType(EventListTile))
        .map((t) => t.event.title)
        .toList();

    testWidgets('UC-01 종료일 가까운 순, 곧 종료 강조, 끝난 행사는 접힘', (tester) async {
      await open(tester, [
        _s('d20', '2027-01-05'),
        _s('d5', '2026-12-21'),
        _s('ended', '2026-12-10'),
        _s('d12', '2026-12-28'),
        _s('d2', '2026-12-18'),
      ]);

      // 앱바는 다른 탭과 같은 기본 앱바, 찜 개수는 보여 주지 않음
      expect(find.widgetWithText(AppBar, '내 캘린더'), findsOneWidget);
      expect(find.textContaining('찜 5'), findsNothing);
      expect(find.text('가볼 곳'), findsOneWidget);
      expect(visibleTitles(tester), ['행사 d2', '행사 d5', '행사 d12', '행사 d20']);
      expect(find.text('D-2'), findsOneWidget);
      expect(find.text('끝난 행사 1'), findsOneWidget);
      expect(find.text('행사 ended'), findsNothing);

      await tester.tap(find.text('끝난 행사 1'));
      await tester.pumpAndSettle();
      expect(find.text('행사 ended'), findsOneWidget);
    });

    testWidgets('탭을 열면 비교, 당겨서 새로고침은 1시간 조건 무시', (tester) async {
      await open(tester, [_s('a', '2026-12-20')]);
      expect(sync.runs, isNotEmpty);
      expect(sync.runs, everyElement(isFalse));

      await tester.fling(find.text('가볼 곳'), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(sync.runs.last, isTrue);
    });

    testWidgets('변경 라벨: 기간이 바뀜 / 정보가 내려감', (tester) async {
      await open(tester, [
        _s('moved', '2026-12-20', change: SaveChange.period),
        _s('gone', '2026-12-25', change: SaveChange.removed),
      ]);
      expect(find.text('기간이 바뀌었어요'), findsOneWidget);
      expect(find.text('정보가 내려간 행사예요'), findsOneWidget);
    });

    testWidgets('하트로 찜 취소 → 목록에서 빠짐 → 되돌리기로 복구', (tester) async {
      await open(tester, [_s('a', '2026-12-20'), _s('b', '2026-12-25')]);
      await tester.tap(find.byTooltip('찜 취소').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(visibleTitles(tester), ['행사 b']);

      await tester.tap(find.text('되돌리기'));
      await tester.pumpAndSettle();
      expect(visibleTitles(tester), ['행사 a', '행사 b']);
    });

    testWidgets('UC-03 찜 0건 → 빈 상태, 캘린더 보러 가기 → 홈', (tester) async {
      await open(tester, []);
      expect(find.text('아직 찜한 곳이 없어요'), findsOneWidget);
      expect(find.text('찜 0'), findsNothing);

      await tester.tap(find.text('캘린더 보러 가기'));
      await tester.pumpAndSettle();
      expect(find.byType(MyCalendarScreen), findsNothing);
    });
  });
}
