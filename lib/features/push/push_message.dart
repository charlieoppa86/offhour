import 'package:flutter/foundation.dart';

/// 푸시를 누르면 열 수 있는 앱 안 화면 (shared/push-schema.ts `PUSH_LINK_PATTERN`과 같음).
/// 서버가 보낸 값이라도 이 모양이 아니면 열지 않습니다.
final _linkPattern = RegExp(
  r'^/(home|my|settings/notifications|settings/inbox|event/[A-Za-z0-9_-]{1,128})$',
);

/// 푸시 데이터에서 열 화면을 꺼냅니다.
/// `link`가 우선이고, 없으면 `eventId`(제보 등록 알림, ADM-05)로 행사 상세를 엽니다.
String? pushLinkFrom(Map<String, Object?> data) {
  if (data['link'] case final String link when _linkPattern.hasMatch(link)) {
    return link;
  }
  if (data['eventId'] case final String id) {
    final link = '/event/$id';
    if (_linkPattern.hasMatch(link)) return link;
  }
  return null;
}

/// 받은 푸시 한 건 (PUSH-02). 받은 알림함에 남고, 값 비교라 같은 내용이면 다시 그리지 않습니다.
@immutable
class PushMessage {
  const PushMessage({
    required this.id,
    required this.title,
    required this.body,
    required this.receivedAt,
    this.link,
    this.read = false,
  });

  /// FCM 메시지 ID. 같은 푸시를 백그라운드에서 받고 다시 눌러도 한 건으로 셉니다.
  final String id;
  final String title;
  final String body;
  final DateTime receivedAt;
  final String? link;
  final bool read;

  /// 제목도 내용도 없는 푸시(조용한 데이터 메시지)는 알림함에 넣지 않습니다.
  static PushMessage? from({
    required String? id,
    required String? title,
    required String? body,
    required Map<String, Object?> data,
    required DateTime receivedAt,
  }) {
    final t = title?.trim() ?? '', b = body?.trim() ?? '';
    if (t.isEmpty && b.isEmpty) return null;
    return PushMessage(
      id: (id == null || id.isEmpty)
          ? 'local-${receivedAt.microsecondsSinceEpoch}'
          : id,
      title: t.isEmpty ? '오프아워' : t,
      body: b,
      receivedAt: receivedAt.toUtc(),
      link: pushLinkFrom(data),
    );
  }

  PushMessage copyWith({bool? read}) => PushMessage(
    id: id,
    title: title,
    body: body,
    receivedAt: receivedAt,
    link: link,
    read: read ?? this.read,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'at': receivedAt.millisecondsSinceEpoch,
    if (link != null) 'link': link,
    if (read) 'read': true,
  };

  static PushMessage? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], title = json['title'], at = json['at'];
    if (id is! String || title is! String || at is! int) return null;
    final link = json['link'];
    return PushMessage(
      id: id,
      title: title,
      body: json['body'] is String ? json['body'] as String : '',
      receivedAt: DateTime.fromMillisecondsSinceEpoch(at, isUtc: true),
      link: link is String && _linkPattern.hasMatch(link) ? link : null,
      read: json['read'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PushMessage &&
      other.id == id &&
      other.title == title &&
      other.body == body &&
      other.receivedAt == receivedAt &&
      other.link == link &&
      other.read == read;

  @override
  int get hashCode => Object.hash(id, title, body, receivedAt, link, read);
}
