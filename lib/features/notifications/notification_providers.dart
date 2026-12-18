import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/local_keys.dart';
import '../../core/providers.dart';
import '../../core/seoul_time.dart';
import '../saves/saves_providers.dart';
import 'ending_reminders.dart';
import 'notification_gateways.dart';
import '../../core/app_language.dart';

/// 구독 단위 (docs/architecture.md 3절)
///   설정 "알림" 줄 ........ notificationsActiveProvider
///   알림 설정 화면 ........ notifyEnabledProvider · notificationPermissionProvider
///   OffhourApp ............ reminderPlanProvider (바뀔 때만 예약을 통째로 교체)

final permissionGatewayProvider = Provider<PermissionGateway>(
  (ref) => const PermissionHandlerGateway(),
);

final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => LocalReminderScheduler(),
);

/// LS-05 앱 안의 종료 알림 켜기 (기본 true).
final notifyEnabledProvider = NotifierProvider<NotifyEnabledNotifier, bool>(
  NotifyEnabledNotifier.new,
);

class NotifyEnabledNotifier extends Notifier<bool> {
  @override
  bool build() =>
      ref.read(sharedPreferencesProvider).getBool(LocalKeys.notifyEnabled) ??
      true;

  void set(bool value) {
    state = value;
    ref.read(sharedPreferencesProvider).setBool(LocalKeys.notifyEnabled, value);
  }
}

/// LS-19 찜한 행사의 오픈 전날 알림 켜기 (기본 true, NOTI-02). 종료 알림(LS-05)이 꺼져 있으면 함께 꺼진 것으로 봅니다.
final openingNotifyEnabledProvider =
    NotifierProvider<OpeningNotifyEnabledNotifier, bool>(
      OpeningNotifyEnabledNotifier.new,
    );

class OpeningNotifyEnabledNotifier extends Notifier<bool> {
  @override
  bool build() =>
      ref
          .read(sharedPreferencesProvider)
          .getBool(LocalKeys.openingNotifyEnabled) ??
      true;

  void set(bool value) {
    state = value;
    ref
        .read(sharedPreferencesProvider)
        .setBool(LocalKeys.openingNotifyEnabled, value);
  }
}

/// 휴대폰 알림 권한. 앱이 다른 앱(휴대폰 설정 등)에서 돌아올 때마다 다시 확인합니다
/// (SCR-007 UC-03, SCR-008 UC-03). 확인에 실패하면 에러 → 화면은 상태를 비워 둠.
final notificationPermissionProvider =
    AsyncNotifierProvider<NotificationPermissionNotifier, NotiPermission>(
      NotificationPermissionNotifier.new,
    );

class NotificationPermissionNotifier extends AsyncNotifier<NotiPermission> {
  @override
  Future<NotiPermission> build() {
    final listener = AppLifecycleListener(onResume: refresh);
    ref.onDispose(listener.dispose);
    return ref.read(permissionGatewayProvider).status();
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(
      () => ref.read(permissionGatewayProvider).status(),
    );
  }

  /// 시스템 권한 창을 띄웁니다 (요청할 수 있을 때만). 결과를 돌려줍니다.
  Future<NotiPermission> request() async {
    final gateway = ref.read(permissionGatewayProvider);
    final now = state.value ?? await gateway.status();
    final next = now == NotiPermission.requestable
        ? await gateway.request()
        : now;
    state = AsyncData(next);
    return next;
  }
}

/// 실제로 알림을 받는지: LS-05가 켜져 있고 기기 권한도 허용 (권한 확인 전이면 null).
/// 설정 "알림" 줄의 켜짐/꺼짐, 찜 토스트 문구, 예약 여부가 이 값을 씁니다.
final notificationsActiveProvider = Provider<bool?>((ref) {
  final enabled = ref.watch(notifyEnabledProvider);
  final permission = ref.watch(notificationPermissionProvider);
  if (!enabled) return false;
  return switch (permission) {
    AsyncData(:final value) => value == NotiPermission.granted,
    AsyncError() => false,
    _ => null,
  };
});

/// 지금 예약돼 있어야 할 종료 알림 (NOTI-01). null이면 아직 모름(바꾸지 않음).
/// 꺼져 있으면 빈 목록 → 전부 취소. 찜·켜기·권한이 바뀌면 다시 계산되고,
/// 결과가 같으면(IList 값 비교) 알리지 않아 예약을 다시 하지 않습니다.
final reminderPlanProvider = Provider<IList<EndingReminder>?>((ref) {
  final active = ref.watch(notificationsActiveProvider);
  if (active == null) return null;
  if (!active) return const IListConst([]);
  final saved = ref.watch(savedEndingsProvider).value;
  if (saved == null) return null;
  ref.watch(todayProvider); // 하루가 지나면 지난 알림을 빼고 다시 계산
  return endingReminders(
    saved,
    now: SeoulTime.clock().toUtc(),
    l10n: ref.watch(l10nProvider),
    opening: ref.watch(openingNotifyEnabledProvider),
  );
});
