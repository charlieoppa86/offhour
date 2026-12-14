import 'dart:convert';

import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/local_keys.dart';
import 'push_message.dart';

/// LS-15 받은 알림함. 앱(Notifier)과 백그라운드 처리(별도 isolate)가 함께 씁니다.
/// 최근 것부터 [limit]건만 둡니다.
class PushInboxStore {
  const PushInboxStore(this._prefs);
  final SharedPreferences _prefs;

  static const limit = 30;

  IList<PushMessage> load() {
    final raw = _prefs.getStringList(LocalKeys.pushInbox) ?? const [];
    return [for (final s in raw) ?_decode(s)].lock;
  }

  Future<void> save(IList<PushMessage> list) => _prefs.setStringList(
    LocalKeys.pushInbox,
    [for (final m in list.take(limit)) jsonEncode(m.toJson())],
  );

  /// 새 푸시를 맨 앞에. 같은 ID가 있으면 내용은 새것으로, 읽음은 어느 한쪽이라도 읽었으면 읽음.
  static IList<PushMessage> insert(IList<PushMessage> list, PushMessage m) {
    final old = list.where((e) => e.id == m.id).firstOrNull;
    final merged = old == null ? m : m.copyWith(read: m.read || old.read);
    return [merged, ...list.where((e) => e.id != m.id)].take(limit).toIList();
  }

  static PushMessage? _decode(String s) {
    try {
      return PushMessage.fromJson(jsonDecode(s));
    } on FormatException {
      return null;
    }
  }
}
