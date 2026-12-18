import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/core/seoul_time.dart';
import 'package:offhour/data/event_detail.dart';
import 'package:offhour/data/event_summary.dart';
import 'package:offhour/app/router.dart';
import 'package:offhour/features/saves/saves_sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// 화면 넘침(RenderFlex overflowed) 회귀 테스트.
/// 작은 휴대폰 크기 × 큰 글자에서 주요 화면을 띄우고, 넘침 오류가 하나도 없어야 합니다.
/// 행사명·주소·운영 시간은 FN-01이 실제로 저장한 서울시 데이터처럼 깁니다.

EventSummary _long(
  String id,
  String title,
  String start,
  String end, {
  EventCategory category = EventCategory.exhibition,
  String region = 'euljiro',
}) => EventSummary(
  id: id,
  title: title,
  category: category,
  region: region,
  startDate: SeoulTime.parseYmd(start),
  endDate: SeoulTime.parseYmd(end),
);

final _events = [
  _long(
    'seoul_api_160192',
    '[서울시립미술관 서소문본관] 송수련컬렉션 기증기획전 《관조―추상》',
    '2026-12-17',
    '2027-03-21',
  ),
  _long(
    'seoul_api_160298',
    '서은혜 작가를 포함한 14인의 발달장애 작가들과 함께하는 [아프리카 미술여행]',
    '2026-12-01',
    '2026-12-31',
    region: 'sinsa',
  ),
  _long(
    'seoul_api_159460',
    '[소마미술관] 국립현대미술관미술은행 소장품기획전 《군락: 여섯 개의 뜰》',
    '2026-10-09',
    '2027-05-30',
    region: 'songpa',
  ),
  _long(
    'p1',
    'Supercalifragilisticexpialidocious_Brand_Popup_Store_Seongsu_Edition_2026',
    '2026-12-10',
    '2026-12-18',
    category: EventCategory.popup,
    region: 'seongsu',
  ),
  for (var i = 0; i < 12; i++)
    _long('x$i', '행사 $i', '2026-12-01', '2026-12-31', region: 'jongno'),
];

final _detail = EventDetail(
  summary: _events[0],
  address: '서울 중구 덕수궁길 61 (서울시립미술관 서소문본관 2층 가나아트컬렉션 전시실/상설 전시실)',
  sourceName: '서울문화포털',
  brand: '서울시립미술관 서소문본관 학예연구과 교육프로그램 운영팀',
  openingHours: '화~금 10:00~20:00, 토·일·공휴일 10:00~19:00 (매주 월요일, 1월 1일 휴관) *마지막 입장은 종료 1시간 전',
  officialUrl: 'https://sema.seoul.go.kr/kr/whatson/exhibition/detail?exNo=1234567&glolangType=KOR&searchDateType=CURR',
);

const _sizes = {'SE 320×568': Size(320, 568), '360×640': Size(360, 640)};
const _scales = [1.0, 1.3, 2.0];

/// 다국어 (2026-12-18): 한국어 + 글자가 길어지는 영어 + 일본어로도 넘침 확인
const _languages = [Locale('ko', 'KR'), Locale('en', 'US'), Locale('ja', 'JP')];

void main() {
  for (final language in _languages) {
    for (final MapEntry(key: sizeName, value: size) in _sizes.entries) {
      for (final scale in _scales) {
        group('${language.languageCode} · $sizeName · 글자 $scale배', () {
          late List<String> overflows;
          late void Function() restore;

          /// 넘침 수집을 끝내고 검사. 각 테스트 본문 마지막에 부릅니다.
          void check() {
            restore();
            expect(overflows.toSet().toList(), isEmpty);
          }

          Future<ProviderContainer> pump(
            WidgetTester tester, {
            String view = 'calendar',
          }) async {
            tester.view.physicalSize = size * 3;
            tester.view.devicePixelRatio = 3;
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            addTearDown(tester.view.reset);
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );

            overflows = [];
            final original = FlutterError.onError;
            FlutterError.onError = (details) {
              final text = details.exceptionAsString();
              if (text.contains('overflowed')) {
                // 실패 메시지에 넘친 위젯 위치를 남깁니다 (예: Row:lib/.../calendar_view.dart:45:14)
                final where = RegExp(r'widget was:\s+(\S+)')
                    .firstMatch(details.toString())
                    ?.group(1)
                    ?.replaceFirst(RegExp(r'file:///.*?/lib/'), 'lib/');
                overflows.add('${text.split('\n').first} @ $where');
              } else {
                original?.call(details);
              }
            };
            // 테스트 본문이 끝나기 전에 되돌려야 함 (check()에서)
            restore = () => FlutterError.onError = original;

            SharedPreferences.setMockInitialValues({
              'onboarding_done': true,
              'notify_prompt_shown': true,
              'home_view_mode': view,
              'list_period': 'month',
            });
            final prefs = await SharedPreferences.getInstance();
            final saves = FakeSaves([
              for (final e in _events.take(4)) SavedEvent(summary: e),
            ]);
            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  sharedPreferencesProvider.overrideWithValue(prefs),
                  ...fakeBackend(
                    months: {'2026-12': _events},
                    saves: saves,
                    details: {_events[0].id: _detail},
                    deviceLocales: [language],
                  ),
                ],
                child: const OffhourApp(),
              ),
            );
            await tester.pumpAndSettle();
            return ProviderScope.containerOf(
              tester.element(find.byType(OffhourApp)),
            );
          }

          Future<void> go(
            WidgetTester tester,
            ProviderContainer c,
            String path, {
            Object? extra,
          }) async {
            c.read(routerProvider).push(path, extra: extra);
            await tester.pumpAndSettle();
          }

          testWidgets('홈 캘린더 + 날짜 시트', (tester) async {
            final c = await pump(tester);
            await go(tester, c, '/home/day/2026-12-16');
            check();
          });

          testWidgets('홈 리스트', (tester) async {
            await pump(tester, view: 'list');
            check();
          });

          testWidgets('행사 상세', (tester) async {
            final c = await pump(tester);
            await go(tester, c, '/event/${_events[0].id}', extra: _events[0]);
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, -2000),
            );
            await tester.pumpAndSettle();
            check();
          });

          testWidgets('내 캘린더', (tester) async {
            final c = await pump(tester);
            c.read(routerProvider).go('/my');
            await tester.pumpAndSettle();
            check();
          });

          testWidgets('설정 · 알림 설정 · 앱 정보', (tester) async {
            final c = await pump(tester);
            for (final p in [
              '/settings',
              '/settings/notifications',
              '/settings/about',
            ]) {
              c.read(routerProvider).go(p);
              await tester.pumpAndSettle();
            }
            check();
          });

          testWidgets('검색 · 제보 · 지역 선택', (tester) async {
            final c = await pump(tester);
            for (final p in ['/home/search', '/submit', '/region-select']) {
              await go(tester, c, p);
              c.read(routerProvider).pop();
              await tester.pumpAndSettle();
            }
            check();
          });
        });
      }
    }
  }
}
