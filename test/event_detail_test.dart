import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoActionSheet;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/app/router.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/data/event_detail.dart';
import 'package:offhour/data/event_summary.dart';
import 'package:offhour/features/event_detail/event_detail_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// 오늘(테스트) = 2026-12-16 (수)
final _running = ev('run', '2026-12-01', '2026-12-20');
final _ended = ev('old', '2026-11-01', '2026-12-10');

EventDetail _detail(
  EventSummary s, {
  String? openingHours = '11:00~20:00 (월 휴무)',
  String? officialUrl = 'https://instagram.com/offhour',
  String? brand = '오프아워 브랜드',
}) => EventDetail(
  summary: s,
  address: '서울 성동구 연무장길 1',
  sourceName: '브랜드 공식 인스타그램',
  brand: brand,
  openingHours: openingHours,
  officialUrl: officialUrl,
);

void main() {
  late FakeSaves saves;
  late FakeExternalActions external;

  /// 앱을 띄우고 상세로 이동. [extra]가 있으면 목록에서 온 것처럼 요약을 넘깁니다.
  Future<void> open(
    WidgetTester tester,
    String id, {
    Map<String, Object?> details = const {},
    EventSummary? extra,
    Set<String> savedIds = const {},
    Set<String> installed = const {},
  }) async {
    // 휴대폰 크기 (390×844). 기본 800×600이면 4:5 이미지가 본문을 화면 밖으로 밀어냄
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'onboarding_done': true,
      'notify_prompt_shown': true,
    });
    final prefs = await SharedPreferences.getInstance();
    saves = FakeSaves();
    external = FakeExternalActions(installed: installed);
    for (final s in savedIds) {
      saves.toggle(ev(s, '2026-12-01', '2026-12-31'));
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...fakeBackend(saves: saves, details: details, external: external),
        ],
        child: const OffhourApp(),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(OffhourApp)),
    );
    container.read(routerProvider).push('/event/$id', extra: extra);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(); // 찜·상세 스트림이 값을 낸 뒤 한 번 더 그림
  }

  Finder saveBar(String label) => find.widgetWithText(FilledButton, label);

  /// 본문 버튼은 이미지 아래라 스크롤해서 보이게 한 뒤 누름
  Future<void> tapInBody(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
  }

  testWidgets('목록에서 진입: 요약으로 바로 그리고, 로딩 중에도 찜 가능', (tester) async {
    await open(tester, 'run', extra: _running); // 상세가 오지 않음 (로딩 유지)

    expect(find.text('행사 run'), findsOneWidget);
    expect(find.text('12.1 (화) ~ 12.20 (일)'), findsOneWidget);
    expect(find.text('D-4'), findsOneWidget);
    expect(find.text('곧 종료'), findsOneWidget);
    expect(find.text('운영 시간'), findsNothing); // 스켈레톤

    await tester.tap(saveBar('찜하기'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(saves.ids, {'run'});
    expect(saveBar('찜 취소'), findsOneWidget);
  });

  testWidgets('정보 표시 · 주소 복사 · 공식 페이지 · 공유', (tester) async {
    await open(
      tester,
      'run',
      extra: _running,
      details: {'run': _detail(_running)},
    );
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );

    expect(find.text('오프아워 브랜드'), findsOneWidget);
    expect(find.text('서울 성동구 연무장길 1'), findsOneWidget);
    expect(find.text('11:00~20:00 (월 휴무)'), findsOneWidget);
    expect(find.text('브랜드 공식 인스타그램'), findsOneWidget);

    await tester.ensureVisible(find.text('서울 성동구 연무장길 1'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('서울 성동구 연무장길 1'));
    await tester.pump();
    expect(copied, '서울 성동구 연무장길 1');
    expect(find.text('주소를 복사했어요'), findsOneWidget);

    await tapInBody(tester, find.text('공식 페이지'));
    expect(external.opened, [Uri.parse('https://instagram.com/offhour')]);

    await tester.tap(find.byTooltip('공유하기'));
    expect(
      external.shared.single,
      '[오프아워] 행사 run\n📅 12.1 ~ 12.20\n📍 서울 성동구 연무장길 1\n\n'
      '자세히 보기 👉 https://offhour-2026.web.app/e/run',
    );
  });

  testWidgets('길찾기: 네이버 지도 앱이 없으면 웹으로 (안드로이드 시트)', (tester) async {
    await open(tester, 'run', details: {'run': _detail(_running)});
    await tapInBody(tester, find.text('길찾기'));
    await tester.pumpAndSettle();

    expect(find.text('어떤 지도로 열까요?'), findsOneWidget);
    expect(find.text('Google 지도'), findsOneWidget);
    expect(find.text('Apple 지도'), findsNothing);

    await tester.tap(find.text('네이버 지도'));
    await tester.pumpAndSettle();
    expect(external.opened.map((u) => u.scheme), ['nmap', 'https']);
    expect(external.opened.last.host, 'map.naver.com');
  });

  testWidgets('길찾기: 카카오맵 앱이 있으면 앱으로 (iOS 액션 시트)', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await open(
      tester,
      'run',
      details: {'run': _detail(_running)},
      installed: {'kakaomap'},
    );
    await tapInBody(tester, find.text('길찾기'));
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoActionSheet), findsOneWidget);
    expect(find.text('Apple 지도'), findsOneWidget);

    await tester.tap(find.text('카카오맵'));
    await tester.pumpAndSettle();
    expect(external.opened.single.scheme, 'kakaomap');
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('운영 시간·공식 링크 없음: 안내 문구, 길찾기만 전체 너비', (tester) async {
    await open(
      tester,
      'run',
      details: {
        'run': _detail(_running, openingHours: null, officialUrl: null),
      },
    );
    expect(find.text('운영 시간은 공식 페이지에서 확인해 주세요'), findsOneWidget);
    expect(find.text('공식 페이지'), findsNothing);
    expect(find.text('길찾기'), findsOneWidget);
  });

  testWidgets('끝난 행사: 배너, 찜하기 비활성, 길찾기 숨김, 공식 페이지는 가능', (tester) async {
    await open(tester, 'old', details: {'old': _detail(_ended)});
    expect(find.text('끝난 행사예요'), findsOneWidget);
    expect(tester.widget<FilledButton>(saveBar('찜하기')).onPressed, isNull);
    expect(find.text('길찾기'), findsNothing);
    expect(find.text('공식 페이지'), findsOneWidget);
  });

  testWidgets('끝난 행사를 이미 찜했다면 취소만 가능', (tester) async {
    await open(
      tester,
      'old',
      details: {'old': _detail(_ended)},
      savedIds: {'old'},
    );
    await tester.tap(saveBar('찜 취소'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(saves.ids, isEmpty);
  });

  testWidgets('찾을 수 없는 행사: 찜 목록에서 지우기 → 홈으로', (tester) async {
    await open(tester, 'gone', details: {'gone': null}, savedIds: {'gone'});
    expect(find.text('찾을 수 없는 행사예요'), findsOneWidget);

    await tester.tap(find.text('찜 목록에서 지우기'));
    await tester.pump();
    expect(saves.ids, isEmpty);
    expect(find.text('찜 목록에서 지우기'), findsNothing);

    await tester.tap(find.text('홈으로'));
    await tester.pumpAndSettle();
    expect(find.byType(EventNotFound), findsNothing);
  });

  testWidgets('네트워크 오류: 요약은 그대로, 본문에 다시 시도', (tester) async {
    await open(
      tester,
      'run',
      extra: _running,
      details: {'run': Exception('offline')},
    );
    expect(find.text('행사 run'), findsOneWidget);
    expect(find.text('인터넷 연결을 확인해 주세요'), findsOneWidget);
    expect(find.text('다시 시도'), findsOneWidget);
    expect(saveBar('찜하기'), findsOneWidget);
  });

  testWidgets('알림으로 진입(요약 없음): 스켈레톤 → 상세가 오면 전체 표시', (tester) async {
    await open(tester, 'run', details: {'run': _detail(_running)});
    expect(find.text('행사 run'), findsOneWidget);
    expect(find.text('11:00~20:00 (월 휴무)'), findsOneWidget);
  });
}
