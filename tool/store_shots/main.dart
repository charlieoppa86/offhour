// App Store 스크린샷용 시연 앱.
//
// 실제 앱 화면을 그대로 쓰되, 데이터만 가상의 행사(실제 브랜드 없음)로 바꿉니다.
// 행사 사진은 Higgsfield로 만든 이미지입니다. 서버·Firebase에는 연결하지 않습니다.
//
// 실행: tool/store_shots/capture.sh <시뮬레이터 UDID> <저장 폴더> [언어: ko en ja zh zh_Hant]
// 언어를 주면 --dart-define=LANG=… 으로 그 언어 기기처럼 띄우고, 가상 행사 이름·운영 시간도 그 언어 번역을 씁니다.
// 이 앱은 화면을 하나씩 열 때마다 "SHOT:<이름>"을 출력하고 잠시 멈춥니다.
// capture.sh가 그 표시를 보고 시뮬레이터 화면을 저장합니다.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:async';

import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/app/router.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/core/seoul_time.dart';
import 'package:offhour/data/event_detail.dart';
import 'package:offhour/data/event_summary.dart';
import 'package:offhour/features/home/home_providers.dart';
import 'package:offhour/features/saves/saves_sync.dart';
import 'package:offhour/features/search/search_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../test/helpers.dart';

const _cdn =
    'https://d8j0ntlcm91z4.cloudfront.net/user_3JfCU3PoAu8dkxELzlCyAgmdXLO/';
const _photos = [
  'hf_20261214_153001_581aa0cf-f51e-4a71-bb8a-0605feea02b6.png', // 0 핑크 창고
  'hf_20261214_153005_abacb682-4d89-4070-80ca-b4777652c44e.png', // 1 토끼 카페
  'hf_20261214_153002_2271c09e-3a05-4018-93bc-5d199d8a2aef.png', // 2 향수
  'hf_20261214_153004_2a74359c-4499-4232-95f0-550500fd79e8.png', // 3 파란 매장
  'hf_20261214_153003_0dbd8763-e784-4722-9383-ca59a7438b28.png', // 4 인형
  'hf_20261214_153005_4e6d6aac-f508-49b5-a885-9a8f7ab79fc9.png', // 5 문구
  'hf_20261214_153001_b82b83c0-b400-417f-bd26-0fec1c350ab6.png', // 6 미디어아트
  'hf_20261214_153003_8348682a-a53b-421f-81d4-0129be2cb826.png', // 7 회화
  'hf_20261214_153001_598ca009-de3e-457f-b835-1ccaab887baf.png', // 8 사진
  'hf_20261214_153004_77973650-4379-4a13-9f7d-2a7bb6ebbb34.png', // 9 조각
];

/// 찍을 언어 (--dart-define=LANG=en 등). 기본 한국어
const _lang = String.fromEnvironment('LANG', defaultValue: 'ko');

const _locales = {
  'ko': Locale('ko', 'KR'),
  'en': Locale('en', 'US'),
  'ja': Locale('ja', 'JP'),
  'zh': Locale.fromSubtags(
    languageCode: 'zh',
    scriptCode: 'Hans',
    countryCode: 'CN',
  ),
  'zh_Hant': Locale.fromSubtags(
    languageCode: 'zh',
    scriptCode: 'Hant',
    countryCode: 'TW',
  ),
};

/// 가상 행사 이름 번역 [en, ja, zh, zh_Hant] (실제 앱은 서버 기계 번역, 여기는 시연용 고정값)
const _titles = {
  'p1': ['Mallang Bunny Café', 'マルラン うさぎカフェ', '软萌兔兔咖啡馆', '軟萌兔兔咖啡館'],
  'p0': ['Pink House Seongsu', 'ピンクハウス ソンス', '粉红小屋 圣水', '粉紅小屋 聖水'],
  'p2': ['Objet Perfume Lounge', 'オブジェ パフューム ラウンジ', 'Objet香氛休息室', 'Objet香氛休息室'],
  'p3': ['Blue Street Week', 'ブルー ストリート ウィーク', '蓝色街头周', '藍色街頭週'],
  'p4': ['Cozy Friends Market', 'ぽかぽかフレンズ マーケット', '暖暖伙伴市集', '暖暖夥伴市集'],
  'p5': ['Terracotta Stationery', 'テラコッタ文具店', '陶土文具店', '陶土文具店'],
  'p6': ['Holiday Cookie Factory', 'ホリデー クッキー ファクトリー', '节日饼干工厂', '節日餅乾工廠'],
  'p7': ['Retro Game Lounge', 'レトロ ゲーム ラウンジ', '复古游戏厅', '復古遊戲廳'],
  'p8': ['First Snow Photo Studio', '初雪写真館', '初雪照相馆', '初雪照相館'],
  'p9': ['Ribbon Market', 'リボン マーケット', '缎带市集', '緞帶市集'],
  'pa': ['Knit Workshop Pop-up', 'ニット工房 ポップアップ', '针织工坊快闪店', '針織工坊快閃店'],
  'pb': ['Winter Flower Bar', 'ウィンター フラワーバー', '冬日花艺吧', '冬日花藝吧'],
  'x0': [
    'Waves of Light: Immersive Media Art',
    '光の波:没入型メディアアート',
    '光之波：沉浸式媒体艺术',
    '光之波：沉浸式媒體藝術',
  ],
  'x1': [
    'Blue Afternoon: Color Field Paintings',
    '青い午後、色面絵画展',
    '蓝色午后：色域绘画展',
    '藍色午後：色域繪畫展',
  ],
  'x2': [
    'Textures of the City: B&W Photography',
    '都市の肌理:モノクロ写真展',
    '城市纹理：黑白摄影展',
    '城市紋理：黑白攝影展',
  ],
  'x3': [
    'Soft Forms: Sculpture Exhibition',
    'やわらかな形たち:彫刻展',
    '柔软的形态：雕塑展',
    '柔軟的形態：雕塑展',
  ],
};
const _langs = ['en', 'ja', 'zh', 'zh_Hant'];

const _hours = {
  'en': 'Daily 11:00–20:00 (last entry 19:30)',
  'ja': '毎日 11:00–20:00(最終入場 19:30)',
  'zh': '每天 11:00–20:00（19:30 停止入场）',
  'zh_Hant': '每天 11:00–20:00（19:30 停止入場）',
};

EventSummary _e(
  String id,
  String title,
  EventCategory category,
  String region,
  String start,
  String end,
  int photo,
) => EventSummary(
  id: id,
  title: title,
  category: category,
  region: region,
  startDate: SeoulTime.parseYmd(start),
  endDate: SeoulTime.parseYmd(end),
  imageUrl: '$_cdn${_photos[photo]}',
  titles: {
    for (var i = 0; i < _langs.length; i++)
      if (_titles[id] case final t?) _langs[i]: t[i],
  }.lock,
);

const _p = EventCategory.popup;
const _x = EventCategory.exhibition;

final _events = [
  _e('p1', '말랑 토끼 카페', _p, 'hongdae', '2026-12-10', '2026-12-28', 1),
  _e('p0', '핑크 하우스 성수', _p, 'seongsu', '2026-12-05', '2026-12-21', 0),
  _e('p2', '오브제 퍼퓸 라운지', _p, 'sinsa', '2026-12-12', '2026-12-31', 2),
  _e('p3', '블루 스트리트 위크', _p, 'yongsan', '2026-12-13', '2026-12-19', 3),
  _e('p4', '포근 친구들 마켓', _p, 'songpa', '2026-12-01', '2027-01-04', 4),
  _e('p5', '테라코타 문구점', _p, 'euljiro', '2026-12-16', '2027-01-10', 5),
  _e('p6', '홀리데이 쿠키 팩토리', _p, 'gangnam', '2026-12-02', '2026-12-12', 4),
  _e('p7', '레트로 게임 라운지', _p, 'jongno', '2026-12-01', '2026-12-09', 3),
  _e('p8', '첫눈 사진관', _p, 'apgujeong', '2026-12-20', '2027-01-04', 1),
  _e('p9', '리본 마켓', _p, 'samseong', '2026-12-22', '2026-12-26', 2),
  _e('pa', '니트 공방 팝업', _p, 'hapjeong', '2026-12-18', '2026-12-27', 5),
  _e('pb', '윈터 플라워 바', _p, 'seongsu', '2026-12-04', '2026-12-14', 0),
  _e('x0', '빛의 파도: 몰입형 미디어아트', _x, 'jongno', '2026-11-20', '2027-02-28', 6),
  _e('x1', '푸른 오후, 색면 회화전', _x, 'yongsan', '2026-12-03', '2027-01-31', 7),
  _e('x2', '도시의 결: 흑백 사진전', _x, 'euljiro', '2026-12-08', '2027-01-18', 8),
  _e('x3', '부드러운 형태들: 조각전', _x, 'samseong', '2026-11-28', '2026-12-27', 9),
];

final _byId = {for (final e in _events) e.id: e};

List<EventSummary> _inMonth(int year, int month) {
  final first = DateTime.utc(year, month);
  final next = DateTime.utc(year, month + 1);
  return [
    for (final e in _events)
      if (!e.endDate.isBefore(first) && e.startDate.isBefore(next)) e,
  ];
}

EventDetail _detail(EventSummary e) => EventDetail(
  summary: e,
  address: switch (e.id) {
    'p1' => '서울 마포구 와우산로 일대',
    _ => '서울',
  },
  sourceName: '브랜드 공식 인스타그램',
  brand: '말랑',
  openingHours: '매일 11:00 – 20:00 (입장 마감 19:30)',
  openingHoursI18n: _hours,
  officialUrl: 'https://example.com',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  SharedPreferences.setMockInitialValues({'onboarding_done': true});
  final prefs = await SharedPreferences.getInstance();

  final saves = FakeSaves([
    for (final id in ['p3', 'p1', 'x3', 'p2', 'x0'])
      SavedEvent(summary: _byId[id]!),
  ]);
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      ...fakeBackend(
        months: {
          '2026-11': _inMonth(2026, 11),
          '2026-12': _inMonth(2026, 12),
          '2027-01': _inMonth(2027, 1),
        },
        saves: saves,
        details: {for (final e in _events) e.id: _detail(e)},
        search: FakeSearch([for (final e in _events) SearchHit(event: e)]),
        deviceLocales: [_locales[_lang] ?? _locales['ko']!],
      ),
    ],
  );

  runApp(
    UncontrolledProviderScope(container: container, child: const OffhourApp()),
  );

  final router = container.read(routerProvider);
  final view = container.read(homeViewProvider.notifier);
  final category = container.read(categoryFilterProvider.notifier);

  Future<void> shot(String name, [int settle = 4]) async {
    await Future<void>.delayed(Duration(seconds: settle));
    // ignore: avoid_print
    print('SHOT:$name');
    // 로그가 늦게 전달돼도 같은 화면을 찍도록 넉넉히 멈춤
    await Future<void>.delayed(const Duration(seconds: 12));
  }

  // 사진이 처음 내려받히는 시간을 넉넉히
  await shot('01_home_calendar', 10);

  view.set(HomeView.list);
  await shot('02_home_list', 5);

  router.push('/event/p1');
  await shot('03_event_detail', 5);
  router.pop();

  router.go('/my');
  await shot('04_my_calendar', 5);

  router.go('/home');
  view.set(HomeView.calendar);
  await Future<void>.delayed(const Duration(seconds: 1));
  router.go('/home/day/2026-12-20');
  await shot('05_day_sheet');
  router.pop();

  view.set(HomeView.list);
  category.set(CategoryFilter.exhibition);
  await shot('06_exhibition_list', 5);

  router.go('/onboarding/region');
  await shot('07_onboarding_region', 3);

  // ignore: avoid_print
  print('SHOT:DONE');
}
