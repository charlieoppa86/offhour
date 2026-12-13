import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/event_summary.dart';
import '../../data/regions.dart';
import 'dn_badge.dart';
import 'event_thumbnail.dart';
import 'save_button.dart';

/// CMP-01 행사 리스트 아이템 (DESIGN.md 8-4).
///
/// 상태를 구독하지 않는 StatelessWidget입니다. 바뀔 수 있는 부분(하트, D-n)은
/// 각자 필요한 값만 구독하는 작은 위젯(SaveButton, DnBadge)으로 떼어 냈습니다.
/// 높이가 고정([extent])이라 리스트가 아이템마다 크기를 재지 않습니다.
class EventListTile extends StatelessWidget {
  const EventListTile({super.key, required this.event});

  final EventSummary event;

  /// 썸네일 90 + 위아래 여백 12×2
  static const double extent = 114;

  static String _md(DateTime d) => '${d.month}.${d.day}';

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final subtitle =
        '${event.category.label} · ${Regions.name(event.region)} · '
        '${_md(event.startDate)}~${_md(event.endDate)}';

    return InkWell(
      onTap: () => context.push('/event/${event.id}', extra: event),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            EventThumbnail(url: event.imageUrl, category: event.category),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  DnBadge(startDate: event.startDate, endDate: event.endDate),
                ],
              ),
            ),
            SaveButton(event: event),
          ],
        ),
      ),
    );
  }
}
