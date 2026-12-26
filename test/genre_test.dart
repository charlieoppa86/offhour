import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/core/seoul_time.dart';
import 'package:offhour/data/calendar_repository.dart';
import 'package:offhour/data/event_summary.dart';
import 'package:offhour/features/home/home_providers.dart';
import 'package:offhour/shared/widgets/event_list_tile.dart';
import 'package:offhour/theme/offhour_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// 2026-12-26 추가: 관심 분류 칩 (종류마다 다른 칩, 한 행사가 여러 칩에, 적은 분류는 숨김)
EventSummary g(
  String id,
  Set<String> genres, {
  EventCategory category = EventCategory.popup,
  String end = '2026-12-31',
}) => EventSummary(
  id: id,
  title: '행사 $id',
  category: category,
  region: 'seongsu',
  startDate: SeoulTime.parseYmd('2026-12-01'),
  endDate: SeoulTime.parseYmd(end),
  genres: genres.lock,
);

final months = {
  '2026-12': [
    g('a', {'fnb'}),
    g('b', {'fnb', 'entertainment'}),
    g('c', {'fnb'}),
    g('d', {'entertainment'}),
    g('e', {'entertainment'}),
    g('f', {'tech'}), // 1개뿐 → 칩 숨김
    g('g', {}), // 분류 없음 → 전체에서만
    g('old', {'tech'}, end: '2026-12-10'), // 끝난 행사는 세지 않음
    g('x1', {'art'}, category: EventCategory.exhibition),
    g('x2', {'art'}, category: EventCategory.exhibition),
    g('x3', {'art', 'experience'}, category: EventCategory.exhibition),
    EventSummary(
      id: 'soon',
      title: '행사 soon',
      category: EventCategory.popup,
      region: 'seongsu',
      startDate: SeoulTime.parseYmd('2026-12-20'),
      endDate: SeoulTime.parseYmd('2027-01-10'),
      genres: {'fnb'}.lock,
    ),
  ],
};

void main() {
  test('월 묶음 요약: genres 읽기, 없거나 모양이 다르면 빈 값', () {
    EventSummary parse(Object? genres) => EventSummary.fromMap({
      'id': 'x',
      'startDate': '2026-12-01',
      'endDate': '2026-12-31',
      'genres': genres,
    });
    expect(parse(['fnb', 'tech', 3]).genres, {'fnb', 'tech'}.lock);
    expect(parse(null).genres, isEmpty);
    expect(parse('fnb').genres, isEmpty);
  });

  test('칩: 행사 3개 이상인 분류만, 고르면 그 분류 행사만 (여러 칩 행사는 양쪽에), 탭을 바꾸면 전체로', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...fakeBackend(months: months),
      ],
    );
    addTearDown(c.dispose);
    c.listen(listViewEventsProvider, (_, _) {});
    c.listen(visibleGenresProvider, (_, _) {});
    await c.read(calendarMonthProvider('2026-12').future);
    await pumpEventQueue();
    List<String> ids() =>
        c.read(listViewEventsProvider).requireValue.map((e) => e.id).toList();

    // 순서는 분류 정의 순서 (F&B → 엔터), tech는 1개라 숨김
    expect(c.read(visibleGenresProvider), ['fnb', 'entertainment']);
    expect(ids(), ['a', 'b', 'c', 'd', 'e', 'f', 'g']);

    c.read(genreFilterProvider.notifier).set('fnb');
    expect(ids(), ['a', 'b', 'c']);
    c.read(genreFilterProvider.notifier).set('entertainment');
    expect(ids(), ['b', 'd', 'e']);

    // 고른 칩은 행사가 적어도 남겨 둠
    c.read(genreFilterProvider.notifier).set('tech');
    expect(c.read(visibleGenresProvider), ['fnb', 'entertainment', 'tech']);

    c.read(categoryFilterProvider.notifier).set(CategoryFilter.exhibition);
    expect(c.read(genreFilterProvider), isNull);
    expect(c.read(visibleGenresProvider), ['art']); // 체험은 1개라 숨김
  });

  testWidgets('홈: 칩을 누르면 목록이 바뀌고, 보일 칩이 없는 탭에서는 칩 줄이 없음', (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarding_done': true,
      'home_view_mode': 'list',
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...fakeBackend(months: months),
        ],
        child: const OffhourApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ChoiceChip, '전체'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'F&B'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, '엔터테인먼트'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'IT/테크'), findsNothing);
    expect(find.text('행사 a'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, '엔터테인먼트'));
    await tester.pumpAndSettle();
    expect(find.byType(EventListTile), findsNWidgets(3));
    expect(find.text('행사 a'), findsNothing);
    expect(find.text('행사 b'), findsOneWidget); // F&B + 엔터 행사는 양쪽에

    // 박람회 탭: 분류된 박람회가 없어 칩 줄이 없음
    await tester.tap(find.text('박람회').first);
    await tester.pumpAndSettle();
    expect(find.byType(ChoiceChip), findsNothing);
  });

  testWidgets('카테고리 탭: 분류 카드(행사 수) → 누르면 지금 열린 곳·곧 열리는 곳 목록', (tester) async {
    SharedPreferences.setMockInitialValues({'onboarding_done': true});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...fakeBackend(months: months),
        ],
        child: const OffhourApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, '카테고리'));
    await tester.pumpAndSettle();

    // 팝업 F&B: a·b·c 열림 + soon 곧 열림 = 4곳, 테크 1곳(칸은 1개 이상이면 보임), 박람회는 칸이 없어 숨김
    expect(find.text('F&B'), findsOneWidget);
    expect(find.text('4곳'), findsOneWidget);
    expect(find.text('IT/테크'), findsOneWidget);
    expect(find.text('박람회'), findsNothing);

    await tester.tap(find.text('F&B'));
    await tester.pumpAndSettle();
    expect(find.text('팝업 · F&B'), findsOneWidget);
    expect(find.text('지금 열려 있는 곳 (3)'), findsOneWidget);
    expect(find.text('곧 열리는 곳 (1)'), findsOneWidget);
    expect(find.byType(EventListTile), findsNWidgets(4));

    // 뒤로 가면 카테고리 칸
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('4곳'), findsOneWidget);
    // 아래로 내리면 전시 카드
    await tester.scrollUntilVisible(find.text('미술'), 200);
    expect(find.text('미술'), findsOneWidget);
  });

  testWidgets('선택된 칩 글자는 검은색, 안 고른 칩은 회색', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildOffhourDarkTheme(),
        home: const Scaffold(
          body: Row(
            children: [
              FilterChip(label: Text('켬'), selected: true, onSelected: _noop),
              FilterChip(label: Text('끔'), onSelected: _noop),
            ],
          ),
        ),
      ),
    );
    // 그려진 글자의 색 (칩이 상태별 색을 풀어 Text에 넘김)
    Color? color(String t) => tester
        .widget<DefaultTextStyle>(
          find
              .ancestor(
                of: find.text(t),
                matching: find.byType(DefaultTextStyle),
              )
              .first,
        )
        .style
        .color;
    expect(color('켬'), OffhourPalette.ink950);
    expect(color('끔'), OffhourPalette.gray300);
  });
}

void _noop(bool _) {}
