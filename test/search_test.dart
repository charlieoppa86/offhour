import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/app/router.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/data/event_summary.dart';
import 'package:offhour/features/event_detail/event_detail_screen.dart';
import 'package:offhour/features/search/search_providers.dart';
import 'package:offhour/features/search/search_screen.dart';
import 'package:offhour/shared/widgets/event_list_tile.dart';
import 'package:offhour/shared/widgets/save_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// 오늘(테스트) = 2026-12-16
SearchHit _hit(
  String id,
  String title,
  String start,
  String end, {
  String? brand,
}) => SearchHit(
  event: EventSummary(
    id: id,
    title: title,
    category: EventCategory.popup,
    region: 'seongsu',
    startDate: DateTime.parse('${start}T00:00:00Z'),
    endDate: DateTime.parse('${end}T00:00:00Z'),
  ),
  brand: brand,
);

void main() {
  group('검색어 처리', () {
    test('서버와 같은 규칙: 소문자·공백 제거, 첫 두 글자 조각', () {
      expect(normalizeSearch(' Gentle Monster '), 'gentlemonster');
      expect(firstToken('성수 팝업'), '성수');
      expect(firstToken('A b'), 'ab');
    });

    test('글자·숫자가 두 개 이상이어야 검색 (UC-06)', () {
      expect(isSearchable('성'), isFalse);
      expect(isSearchable('  '), isFalse);
      expect(isSearchable('!!'), isFalse);
      expect(isSearchable('성수'), isTrue);
      expect(isSearchable('a1'), isTrue);
    });

    test('검색어 전체가 행사명이나 브랜드에 들어간 것만 (API-003 앱 처리)', () {
      final h = _hit(
        'x',
        '성수 팝업스토어',
        '2026-12-01',
        '2026-12-31',
        brand: 'Gentle Monster',
      );
      expect(h.matches('성수팝업'), isTrue);
      expect(h.matches('gentle mon'), isTrue);
      expect(h.matches('성수 전시'), isFalse);
    });
  });

  group('검색 화면 (SCR-005)', () {
    late FakeSearch search;

    Future<void> open(
      WidgetTester tester,
      FakeSearch fake, {
      FakePopular? popular,
    }) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'onboarding_done': true,
        'notify_prompt_shown': true,
      });
      final prefs = await SharedPreferences.getInstance();
      search = fake;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            ...fakeBackend(search: search, popular: popular),
          ],
          child: const OffhourApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('검색'));
      await tester.pumpAndSettle();
      expect(find.byType(SearchScreen), findsOneWidget);
    }

    Future<void> type(WidgetTester tester, String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump(SearchScreen.debounce);
      await tester.pumpAndSettle();
    }

    List<String> titles(WidgetTester tester) => tester
        .widgetList<EventListTile>(find.byType(EventListTile))
        .map((t) => t.event.title)
        .toList();

    testWidgets('입력 전: 많이 찜한 곳 5개(끝난 행사 빼고) → 한 글자라도 치면 사라짐', (tester) async {
      final popular = FakePopular([
        ev('ended', '2026-12-01', '2026-12-15'), // 어제 끝남 (서버 갱신 전)
        for (var i = 1; i <= 6; i++) ev('p$i', '2026-12-01', '2026-12-31'),
      ]);
      await open(tester, FakeSearch(), popular: popular);
      expect(find.text('지금 많이 찜한 곳'), findsOneWidget);
      final rows = tester.widgetList<PopularRow>(find.byType(PopularRow));
      expect(rows.map((r) => (r.rank, r.event.id)), [
        (1, 'p1'),
        (2, 'p2'),
        (3, 'p3'),
        (4, 'p4'),
        (5, 'p5'),
      ]);
      expect(find.text('행사 이름이나 브랜드를 입력해 주세요'), findsNothing);

      // 치기 시작하면 (찾기 전 300ms 대기 중에도) 바로 사라짐
      await tester.enterText(find.byType(TextField), '성');
      await tester.pump();
      expect(find.byType(PopularRow), findsNothing);
      await tester.pump(SearchScreen.debounce);
      await tester.pumpAndSettle();

      // 지우면 다시 보임 (다시 받지 않음)
      await tester.tap(find.byTooltip('검색어 지우기'));
      await tester.pumpAndSettle();
      expect(find.byType(PopularRow), findsNWidgets(5));
      expect(popular.fetches, 1);

      // 누르면 행사 상세
      // (상세 데이터는 가짜가 없어 로딩이 계속되므로 화면 전환까지만 확인)
      await tester.tap(find.text('행사 p1'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(EventDetailScreen), findsOneWidget);
    });

    testWidgets('입력 전·한 글자·특수문자만: 안내만 하고 찾지 않음', (tester) async {
      await open(tester, FakeSearch());
      expect(find.text('행사 이름이나 브랜드를 입력해 주세요'), findsOneWidget);
      await type(tester, '성');
      expect(find.text('두 글자 이상 입력해 주세요'), findsOneWidget);
      await type(tester, '!!');
      expect(find.text('두 글자 이상 입력해 주세요'), findsOneWidget);
      expect(search.requests, isEmpty);
    });

    testWidgets('UC-01 진행 중·열릴 예정·끝났어요로 나눠 보여 주고, 끝난 행사는 하트 없음', (
      tester,
    ) async {
      await open(
        tester,
        FakeSearch([
          _hit('on', '젠틀 성수 팝업', '2026-12-01', '2026-12-20'),
          _hit('up', '젠틀 한남 팝업', '2026-12-24', '2027-01-10'),
          _hit('old', '젠틀 지난 팝업', '2026-11-01', '2026-11-30'),
          _hit('brand', '선글라스 팝업', '2026-12-10', '2026-12-28', brand: '젠틀몬스터'),
          _hit('other', '젠더 전시', '2026-12-01', '2026-12-31'),
        ]),
      );
      await type(tester, '젠틀');

      expect(find.text('진행 중'), findsOneWidget);
      expect(find.text('열릴 예정'), findsOneWidget);
      expect(find.text('끝났어요'), findsOneWidget);
      // 진행 중은 곧 끝나는 순, "젠더"는 조각만 같고 검색어와 달라 빠짐
      expect(titles(tester), ['젠틀 성수 팝업', '선글라스 팝업', '젠틀 한남 팝업', '젠틀 지난 팝업']);
      expect(
        find.descendant(
          of: find.widgetWithText(EventListTile, '젠틀 지난 팝업'),
          matching: find.byType(SaveButton),
        ),
        findsNothing,
      );
    });

    testWidgets('300ms 안에 계속 치면 마지막 검색어로 한 번만 찾음', (tester) async {
      await open(
        tester,
        FakeSearch([_hit('a', '성수동 전시', '2026-12-01', '2026-12-31')]),
      );
      await tester.enterText(find.byType(TextField), '성수');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(find.byType(TextField), '성수동');
      await tester.pump(const Duration(milliseconds: 100));
      expect(search.requests, isEmpty);
      await tester.pump(SearchScreen.debounce);
      await tester.pumpAndSettle();
      expect(search.requests.length, 1);
      expect(titles(tester), ['성수동 전시']);
    });

    testWidgets('UC-04 먼저 보낸 검색이 늦게 와도 마지막 결과를 덮지 않음', (tester) async {
      final fake = FakeSearch([
        _hit('a', '성수 팝업', '2026-12-01', '2026-12-31'),
        _hit('b', '한남 전시', '2026-12-01', '2026-12-31'),
      ])..delays['성수'] = const Duration(seconds: 1);
      await open(tester, fake);
      await tester.enterText(find.byType(TextField), '성수');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      await tester.enterText(find.byType(TextField), '한남');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(titles(tester), ['한남 전시']);
    });

    testWidgets('UC-03 결과 없음 → 알려주세요 → 제보 화면에 검색어 전달', (tester) async {
      await open(tester, FakeSearch());
      await type(tester, '블루보틀 팝업');
      expect(find.text("'블루보틀 팝업' 행사가 아직 없어요"), findsOneWidget);

      await tester.tap(find.text('알려주세요'));
      await tester.pumpAndSettle();
      final router = ProviderScope.containerOf(
        tester.element(find.byType(OffhourApp)),
      ).read(routerProvider);
      final uri = router.state.uri; // push한 화면까지 포함한 현재 주소
      expect(uri.path, '/submit');
      expect(uri.queryParameters['title'], '블루보틀 팝업');
    });

    testWidgets('UC-02 오류 → 다시 시도하면 같은 검색어로', (tester) async {
      final fake = FakeSearch([_hit('a', '성수 팝업', '2026-12-01', '2026-12-31')])
        ..fail = true;
      await open(tester, fake);
      await type(tester, '성수');
      expect(find.text('인터넷 연결을 확인해 주세요'), findsOneWidget);

      fake.fail = false;
      await tester.tap(find.text('다시 시도'));
      await tester.pumpAndSettle();
      expect(titles(tester), ['성수 팝업']);
      expect(fake.requests.map((r) => r.$1), ['성수', '성수']);
    });

    testWidgets('UC-05 끝까지 내리면 다음 쪽을 이어 붙임', (tester) async {
      final many = [
        for (var i = 0; i < 25; i++)
          _hit(
            'e$i',
            '팝업 $i',
            '2026-12-01',
            '2027-01-${(i + 1).toString().padLeft(2, '0')}',
          ),
      ];
      await open(tester, FakeSearch(many, 10));
      await type(tester, '팝업');
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(search.requests.map((r) => r.$2), [null, 10, 20]);
    });

    testWidgets('X 버튼: 검색어와 결과를 지우고 처음으로', (tester) async {
      await open(
        tester,
        FakeSearch([_hit('a', '성수 팝업', '2026-12-01', '2026-12-31')]),
      );
      await type(tester, '성수');
      expect(titles(tester), isNotEmpty);
      await tester.tap(find.byTooltip('검색어 지우기'));
      await tester.pumpAndSettle();
      expect(find.text('행사 이름이나 브랜드를 입력해 주세요'), findsOneWidget);
      expect(find.byType(EventListTile), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '',
      );
    });
  });

  test('구역은 결과가 바뀔 때만 알림 (진행 막대·더 불러오기 표시로는 다시 계산 안 함)', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final many = [
      for (var i = 0; i < 25; i++)
        _hit(
          'e$i',
          '팝업 $i',
          '2026-12-01',
          '2027-01-${(i + 1).toString().padLeft(2, '0')}',
        ),
    ];
    final fake = FakeSearch(many, 10)
      ..delays['팝업'] = const Duration(milliseconds: 300);
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...fakeBackend(search: fake),
      ],
    );
    addTearDown(c.dispose);
    var sections = 0;
    c.listen(searchSectionsProvider, (_, _) => sections++);

    await c.read(searchProvider.notifier).search('팝업');
    await pumpEventQueue();
    expect(sections, 1); // 결과 10개
    expect(c.read(searchSectionsProvider).ongoing, hasLength(10));

    final more = c.read(searchProvider.notifier).loadMore();
    await pumpEventQueue(); // loadingMore = true 상태
    expect(sections, 1);
    await more;
    await pumpEventQueue();
    expect(sections, 2); // 20개로 늘었을 때만
    expect(c.read(searchSectionsProvider).ongoing, hasLength(20));
  });

  test('구역 나누기: 오늘 시작은 진행 중, 오늘 끝은 진행 중', () {
    final today = DateTime.utc(2026, 12, 16);
    final s = splitSections([
      _hit('a', 'a', '2026-12-16', '2026-12-20'),
      _hit('b', 'b', '2026-12-01', '2026-12-16'),
      _hit('c', 'c', '2026-12-17', '2026-12-20'),
      _hit('d', 'd', '2026-12-01', '2026-12-15'),
    ], today);
    expect(s.ongoing.map((h) => h.event.id), ['b', 'a']);
    expect(s.upcoming.map((h) => h.event.id), ['c']);
    expect(s.ended.map((h) => h.event.id), ['d']);
  });
}
