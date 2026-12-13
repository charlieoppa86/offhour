import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/features/notifications/notification_gateways.dart';
import 'package:offhour/features/notifications/notification_providers.dart';
import 'package:offhour/features/submit/submission_gateway.dart';
import 'package:offhour/features/submit/submit_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  group('링크 정리 (UC-02·05)', () {
    test('http(s)가 없으면 https://를 붙임', () {
      expect(
        normalizeLink(' instagram.com/brand_popup '),
        'https://instagram.com/brand_popup',
      );
      expect(normalizeLink('http://a.kr'), 'http://a.kr');
      expect(normalizeLink('HTTPS://A.kr/x'), 'https://A.kr/x');
    });

    test('주소가 아니면 null', () {
      expect(normalizeLink('인스타에서 봤어요'), isNull);
      expect(normalizeLink('popup'), isNull);
      expect(normalizeLink('ftp://a.kr'), isNull);
      expect(normalizeLink(''), isNull);
    });
  });

  group('행사 제보 화면 (SCR-016)', () {
    late FakeSubmissions submissions;

    /// 설정 → 행사 제보하기, 또는 [path]로 바로 엽니다.
    Future<void> open(WidgetTester tester, {String? title}) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'onboarding_done': true,
        'notify_prompt_shown': true,
      });
      final prefs = await SharedPreferences.getInstance();
      submissions = FakeSubmissions();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            ...fakeBackend(submissions: submissions),
          ],
          child: const OffhourApp(),
        ),
      );
      await tester.pumpAndSettle();
      if (title == null) {
        await tester.tap(find.widgetWithText(NavigationDestination, '설정'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('행사 제보하기'));
      } else {
        // 검색 "알려주세요"와 같은 주소
        await tester.tap(find.byTooltip('검색'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), title);
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
        await tester.tap(find.text('알려주세요'));
      }
      await tester.pumpAndSettle();
      expect(find.byType(SubmitScreen), findsOneWidget);
    }

    Finder field(String label) => find.widgetWithText(TextField, label);

    FilledButton button(WidgetTester tester) =>
        tester.widget<FilledButton>(find.widgetWithText(FilledButton, '제보하기'));

    testWidgets('UC-01 검색에서 이어서: 행사명 채워짐 → 링크 → 제출 → 돌아가며 감사 토스트', (
      tester,
    ) async {
      await open(tester, title: '블루보틀 팝업');
      expect(
        tester.widget<TextField>(field('행사 이름')).controller!.text,
        '블루보틀 팝업',
      );
      expect(button(tester).onPressed, isNull);

      await tester.enterText(field('링크'), 'instagram.com/bluebottle');
      await tester.pump();
      expect(button(tester).onPressed, isNotNull);

      await tester.tap(find.text('제보하기'));
      await tester.pumpAndSettle();
      expect(submissions.sent.single, (
        title: '블루보틀 팝업',
        url: 'https://instagram.com/bluebottle',
        region: null,
      ));
      expect(find.byType(SubmitScreen), findsNothing);
      expect(find.text('제보 고마워요. 확인 후 등록할게요'), findsOneWidget);
    });

    testWidgets('UC-05 링크 칸을 벗어나면 https://가 붙고, 지역도 함께 보냄', (tester) async {
      await open(tester);
      await tester.enterText(field('행사 이름'), '성수 팝업');
      await tester.enterText(field('링크'), 'brand.kr/popup');
      // 다른 칸으로 이동 → 검사
      await tester.tap(field('행사 이름'));
      await tester.pump();
      expect(
        tester.widget<TextField>(field('링크')).controller!.text,
        'https://brand.kr/popup',
      );

      await tester.tap(find.text('잘 모르겠어요'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('성수').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('제보하기'));
      await tester.pumpAndSettle();
      expect(submissions.sent.single.region, 'seongsu');
    });

    testWidgets('UC-02 잘못된 링크: 칸을 벗어나면 안내, 버튼 비활성', (tester) async {
      await open(tester);
      await tester.enterText(field('행사 이름'), '성수 팝업');
      await tester.enterText(field('링크'), '인스타에서 봤어요');
      await tester.tap(field('행사 이름'));
      await tester.pump();
      expect(find.text('링크 형식을 확인해 주세요'), findsOneWidget);
      expect(button(tester).onPressed, isNull);
    });

    testWidgets('보내는 중엔 입력 잠금, 실패하면 입력을 남기고 오류 토스트', (tester) async {
      await open(tester);
      submissions
        ..result = false
        ..hold = Completer();
      await tester.enterText(field('행사 이름'), '성수 팝업');
      await tester.enterText(field('링크'), 'https://a.kr');
      await tester.pump();
      await tester.tap(find.text('제보하기'));
      await tester.pump();
      expect(tester.widget<TextField>(field('행사 이름')).enabled, isFalse);
      // 보내는 중엔 글자 대신 진행 표시
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );

      submissions.hold!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(SubmitScreen), findsOneWidget);
      expect(find.text('제보를 보내지 못했어요. 인터넷 연결을 확인해 주세요'), findsOneWidget);
      expect(
        tester.widget<TextField>(field('행사 이름')).controller!.text,
        '성수 팝업',
      );
      expect(tester.widget<TextField>(field('행사 이름')).enabled, isTrue);
    });

    testWidgets('UC-03 작성 중 닫기: 확인 → 계속 쓰기는 유지, 나가기는 닫힘', (tester) async {
      await open(tester);
      await tester.enterText(field('행사 이름'), '성수 팝업');
      await tester.pump();

      await tester.tap(find.byTooltip('닫기'));
      await tester.pumpAndSettle();
      expect(find.text('작성 중인 내용이 사라져요'), findsOneWidget);
      await tester.tap(find.text('계속 쓰기'));
      await tester.pumpAndSettle();
      expect(find.byType(SubmitScreen), findsOneWidget);

      await tester.tap(find.byTooltip('닫기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('나가기'));
      await tester.pumpAndSettle();
      expect(find.byType(SubmitScreen), findsNothing);
    });

    testWidgets('입력이 없으면 확인 없이 바로 닫힘', (tester) async {
      await open(tester);
      await tester.tap(find.byTooltip('닫기'));
      await tester.pumpAndSettle();
      expect(find.text('작성 중인 내용이 사라져요'), findsNothing);
      expect(find.byType(SubmitScreen), findsNothing);
    });
  });

  group('제보 저장 (API-007) + 푸시 주소 (PUSH-01)', () {
    late FakeFirebaseFirestore db;

    ProviderContainer container(NotiPermission permission, {String? fid}) {
      db = FakeFirebaseFirestore();
      final c = ProviderContainer(
        overrides: [
          firestoreProvider.overrideWithValue(db),
          uidProvider.overrideWith((_) => Stream.value('u1')),
          permissionGatewayProvider.overrideWithValue(
            FakePermission(permission),
          ),
          pushTokenSourceProvider.overrideWithValue(_FakeFid(fid)),
        ],
      );
      addTearDown(c.dispose);
      c.listen(uidProvider, (_, _) {});
      return c;
    }

    Future<Map<String, dynamic>?> user() async =>
        (await db.doc('users/u1').get()).data();

    test('문서 모양: uid·행사명·링크·지역(모르면 unknown)·pending', () async {
      final c = container(NotiPermission.blocked);
      await c.read(uidProvider.future);
      final ok = await c
          .read(submissionGatewayProvider)
          .submit(title: '성수 팝업', url: 'https://a.kr');
      expect(ok, isTrue);
      final docs = (await db.collection('submissions').get()).docs;
      final d = docs.single.data();
      expect(d['uid'], 'u1');
      expect(d['title'], '성수 팝업');
      expect(d['url'], 'https://a.kr');
      expect(d['region'], 'unknown');
      expect(d['status'], 'pending');
      expect(d['createdAt'], isA<Timestamp>());
    });

    test('알림 허용이면 FID 저장, 거부면 저장 안 함 (UC-04)', () async {
      var c = container(NotiPermission.granted, fid: 'fid-1');
      await c.read(uidProvider.future);
      await c.read(pushTokenRegistrarProvider).register();
      expect((await user())?['fcmFid'], 'fid-1');

      c = container(NotiPermission.blocked, fid: 'fid-2');
      await c.read(uidProvider.future);
      await c.read(pushTokenRegistrarProvider).register();
      expect(await user(), isNull);
    });
  });
}

class _FakeFid implements PushTokenSource {
  _FakeFid(this.fid);
  final String? fid;

  @override
  Future<String?> token() async => fid;
}
