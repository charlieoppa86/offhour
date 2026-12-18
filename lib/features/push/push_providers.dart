import 'dart:async';

import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/local_keys.dart';
import '../../core/providers.dart';
import '../../data/regions.dart';
import '../home/home_providers.dart';
import '../notifications/notification_gateways.dart';
import '../notifications/notification_providers.dart';
import '../submit/submission_gateway.dart';
import 'push_gateway.dart';
import 'push_inbox_store.dart';
import 'push_message.dart';
import '../../core/app_language.dart';

/// 구독 단위 (docs/architecture.md 3절 "푸시 구독 지도")
///   설정 "받은 알림" 줄 ....... pushUnreadCountProvider
///   받은 알림 화면 ............ pushInboxProvider
///   알림 설정 "관심 지역" 토글 . regionNewsEnabledProvider · 권한
///   OffhourApp ................ pushTopicsProvider (바뀔 때만 구독·해지)

final pushGatewayProvider = Provider<PushGateway>((ref) => FcmPushGateway());

/// 모든 사용자 공지 토픽 (광고 없음). 알림 권한이 있으면 구독합니다.
const pushTopicAll = 'all';

/// 관심 지역 새 행사 토픽 (광고성 정보 포함 가능 → LS-16을 켠 사람만)
String regionTopic(String code) => 'region-$code';

/// 언어별 토픽 (다국어 3단계, 2026-12-18): 한국어는 예전 이름 그대로, 그 밖은 "-en"·"-ja"·"-zh"·"-zh_Hant"를 붙임.
/// 관리자가 한국어로 보내면 서버가 번역해 언어별 토픽에도 보냅니다 (shared/push-schema.ts `langTopic`).
String langTopic(String base, String lang) =>
    lang == 'ko' ? base : '$base-$lang';

// ---------------------------------------------------------------------------
// 받은 알림함 (PUSH-02)

/// 받은 푸시 목록 (최근 것부터). 앱을 보고 있을 때 온 것·누른 것은 바로 들어오고,
/// 백그라운드에서 온 것은 백그라운드 처리가 저장소(LS-15)에 적어 두면 앱으로 돌아올 때 읽어 옵니다.
final pushInboxProvider =
    NotifierProvider<PushInboxNotifier, IList<PushMessage>>(
      PushInboxNotifier.new,
    );

class PushInboxNotifier extends Notifier<IList<PushMessage>> {
  PushInboxStore get _store =>
      PushInboxStore(ref.read(sharedPreferencesProvider));

  @override
  IList<PushMessage> build() {
    final listener = AppLifecycleListener(onResume: reloadFromDevice);
    ref.onDispose(listener.dispose);
    return _store.load();
  }

  /// 백그라운드 처리가 다른 isolate에서 쓴 내용을 다시 읽습니다 (같으면 알림 없음: IList 값 비교).
  Future<void> reloadFromDevice() async {
    await ref.read(sharedPreferencesProvider).reload();
    var next = _store.load();
    // 이 isolate에서만 읽음 처리한 것이 덮이지 않게
    for (final m in state.where((m) => m.read)) {
      next = next
          .map((e) => e.id == m.id ? e.copyWith(read: true) : e)
          .toIList();
    }
    _set(next);
  }

  void receive(PushMessage m) => _set(PushInboxStore.insert(state, m));

  void markRead(String id) =>
      _set(state.map((m) => m.id == id ? m.copyWith(read: true) : m).toIList());

  void markAllRead() =>
      _set(state.map((m) => m.read ? m : m.copyWith(read: true)).toIList());

  void _set(IList<PushMessage> next) {
    if (next == state) return;
    state = next;
    unawaited(_store.save(next));
  }
}

/// 안 읽은 푸시 수. 설정 "받은 알림" 줄은 이것만 구독합니다.
final pushUnreadCountProvider = Provider<int>(
  (ref) => ref.watch(
    pushInboxProvider.select((l) => l.where((m) => !m.read).length),
  ),
);

// ---------------------------------------------------------------------------
// 토픽 구독 (PUSH-03)

/// LS-16 관심 지역 새 행사 알림. 광고성 정보가 될 수 있어 기본은 꺼짐 (사전 동의).
final regionNewsEnabledProvider =
    NotifierProvider<RegionNewsEnabledNotifier, bool>(
      RegionNewsEnabledNotifier.new,
    );

class RegionNewsEnabledNotifier extends Notifier<bool> {
  @override
  bool build() =>
      ref
          .read(sharedPreferencesProvider)
          .getBool(LocalKeys.regionNewsEnabled) ??
      false;

  void set(bool value) {
    state = value;
    ref
        .read(sharedPreferencesProvider)
        .setBool(LocalKeys.regionNewsEnabled, value);
  }
}

/// 지금 구독해야 할 토픽. 권한 확인 전이면 null (바꾸지 않음).
/// 권한이 없으면 빈 집합 → 전부 해지. 관심 지역이 없으면(전체 지역) 모든 지역 토픽.
final pushTopicsProvider = Provider<ISet<String>?>((ref) {
  final permission = ref.watch(notificationPermissionProvider);
  final granted = switch (permission) {
    AsyncData(:final value) => value == NotiPermission.granted,
    AsyncError() => false,
    _ => null,
  };
  if (granted == null) return null;
  if (!granted) return const ISetConst({});
  final lang = ref.watch(l10nProvider).localeName;
  if (!ref.watch(regionNewsEnabledProvider)) {
    return {langTopic(pushTopicAll, lang)}.lock;
  }
  final regions = ref.watch(selectedRegionsProvider);
  final codes = regions.isEmpty ? Regions.names.keys : regions;
  return {
    langTopic(pushTopicAll, lang),
    for (final c in codes) langTopic(regionTopic(c), lang),
  }.lock;
});

/// 구독 중인 토픽(LS-17)과 비교해 바뀐 것만 구독·해지합니다.
/// 실패한 토픽은 저장하지 않아 다음 실행 때 다시 시도합니다. 호출은 순서대로 처리합니다.
class PushTopicSync {
  PushTopicSync(this._ref);
  final Ref _ref;
  Future<void> _queue = Future.value();

  Future<void> apply(ISet<String> want) =>
      _queue = _queue.then((_) => _apply(want));

  Future<void> _apply(ISet<String> want) async {
    final prefs = _ref.read(sharedPreferencesProvider);
    final gateway = _ref.read(pushGatewayProvider);
    var have = (prefs.getStringList(LocalKeys.pushTopics) ?? const []).toISet();
    for (final t in have.difference(want)) {
      try {
        await gateway.unsubscribe(t);
        have = have.remove(t);
      } catch (e) {
        debugPrint('토픽 해지 실패 $t: $e');
      }
    }
    for (final t in want.difference(have)) {
      try {
        await gateway.subscribe(t);
        have = have.add(t);
      } catch (e) {
        debugPrint('토픽 구독 실패 $t: $e');
      }
    }
    await prefs.setStringList(LocalKeys.pushTopics, have.toList()..sort());
  }
}

final pushTopicSyncProvider = Provider<PushTopicSync>(PushTopicSync.new);

// ---------------------------------------------------------------------------
// 받기·누르기 (PUSH-02)

/// 푸시 받기를 시작합니다. 첫 화면을 그린 뒤 OffhourApp이 한 번 부릅니다 (architecture.md 4-2).
///
/// - 앱을 보고 있을 때: 알림함에 넣고 [banner]로 앱 안 배너
/// - 백그라운드에서 누름: 읽음으로 넣고 [open]으로 화면 이동
/// - 꺼진 앱을 누름: 같은 처리 (getInitialMessage)
class PushCenter {
  PushCenter(this._ref);
  final Ref _ref;
  final _subs = <StreamSubscription<PushMessage>>[];
  bool _started = false;

  Future<void> start({
    required void Function(String link) open,
    required void Function(PushMessage message) banner,
  }) async {
    if (_started) return;
    _started = true;
    final gateway = _ref.read(pushGatewayProvider);
    final inbox = _ref.read(pushInboxProvider.notifier);

    void opened(PushMessage m) {
      inbox.receive(m.copyWith(read: true));
      if (m.link case final link?) open(link);
    }

    _subs
      ..add(
        gateway.foreground.listen((m) {
          inbox.receive(m);
          banner(m);
        }),
      )
      ..add(gateway.opened.listen(opened));

    try {
      await gateway.prepare();
      if (await gateway.initial() case final m?) opened(m);
    } catch (e) {
      debugPrint('푸시 준비 실패: $e');
    }
  }

  /// PUSH-01: 개별 발송용 주소(FID)를 하루 한 번 `users/{uid}.fcmFid`에 저장합니다.
  /// 권한이 없으면 저장하지 않습니다 (PushTokenRegistrar가 확인).
  Future<void> registerDevice() async {
    final prefs = _ref.read(sharedPreferencesProvider);
    final today = _ref.read(todayProvider).toIso8601String().substring(0, 10);
    if (prefs.getString(LocalKeys.pushFidDay) == today) return;
    if (await _ref.read(pushTokenRegistrarProvider).register()) {
      await prefs.setString(LocalKeys.pushFidDay, today);
    }
  }

  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
  }
}

/// 개별 발송 주소를 저장할 수 있는지: 로그인(uid)과 알림 권한이 모두 준비됨.
/// OffhourApp이 true가 될 때 registerDevice를 부릅니다.
final pushDeviceReadyProvider = Provider<bool>((ref) {
  final uid = ref.watch(uidProvider).value;
  final granted = ref.watch(
    notificationPermissionProvider.select(
      (p) => p.value == NotiPermission.granted,
    ),
  );
  return uid != null && granted;
});

final pushCenterProvider = Provider<PushCenter>((ref) {
  final center = PushCenter(ref);
  ref.onDispose(center.dispose);
  return center;
});
