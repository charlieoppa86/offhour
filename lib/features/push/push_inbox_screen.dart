import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/offhour_theme.dart';
import 'push_message.dart';
import 'push_open.dart';
import 'push_providers.dart';
import '../../l10n/l10n.dart';

/// 받은 시각 글자: 방금 / n분 전 / n시간 전 / 어제 / 12.14
String pushTimeLabel(AppLocalizations l, DateTime at, DateTime now) {
  final diff = now.difference(at);
  if (diff.inMinutes < 1) return l.justNow;
  if (diff.inHours < 1) return l.minutesAgo(diff.inMinutes);
  if (diff.inDays < 1) return l.hoursAgo(diff.inHours);
  if (diff.inDays < 2) return l.yesterday;
  final local = at.toLocal();
  return '${local.month}.${local.day}';
}

/// 받은 알림 (설정 > 받은 알림). 화면은 배치만, 목록과 "모두 읽음"이 각자 구독합니다.
class PushInboxScreen extends StatelessWidget {
  const PushInboxScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.inbox),
        actions: const [_ReadAllButton()],
      ),
      body: const _InboxList(),
    );
  }
}

/// 안 읽은 게 있을 때만 "모두 읽음". 개수만 구독합니다.
class _ReadAllButton extends ConsumerWidget {
  const _ReadAllButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(pushUnreadCountProvider);
    if (unread == 0) return const SizedBox.shrink();
    return TextButton(
      onPressed: () => ref.read(pushInboxProvider.notifier).markAllRead(),
      child: Text(context.l10n.markAllRead),
    );
  }
}

class _InboxList extends ConsumerWidget {
  const _InboxList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inbox = ref.watch(pushInboxProvider);
    if (inbox.isEmpty) return const _Empty();
    final now = DateTime.now();
    return ListView.builder(
      itemCount: inbox.length,
      itemBuilder: (_, i) => PushInboxTile(
        key: ValueKey(inbox[i].id),
        message: inbox[i],
        now: now,
      ),
    );
  }
}

/// 한 건. 누르면 읽음으로 바꾸고, 열 화면이 있으면 엽니다.
class PushInboxTile extends ConsumerWidget {
  const PushInboxTile({super.key, required this.message, required this.now});

  final PushMessage message;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    return ListTile(
      leading: SizedBox(
        width: 8,
        child: message.read
            ? null
            : Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const SizedBox.square(dimension: 8),
                ),
              ),
      ),
      minLeadingWidth: 8,
      title: Text(
        message.title,
        style: message.read
            ? textTheme.bodyLarge?.copyWith(color: colors.text2)
            : null,
      ),
      subtitle: message.body.isEmpty
          ? null
          : Text(message.body, maxLines: 3, overflow: TextOverflow.ellipsis),
      trailing: Text(
        pushTimeLabel(context.l10n, message.receivedAt, now),
        style: textTheme.bodySmall?.copyWith(color: colors.text3),
      ),
      onTap: () {
        ref.read(pushInboxProvider.notifier).markRead(message.id);
        if (message.link case final link?) {
          openPushLink(GoRouter.of(context), link);
        }
      },
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Symbols.notifications, size: 48, color: colors.text3),
          const SizedBox(height: 12),
          Text(
            context.l10n.noInbox,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: colors.text2),
          ),
        ],
      ),
    );
  }
}
