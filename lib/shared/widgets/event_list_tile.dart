import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/event_summary.dart';
import 'dn_badge.dart';
import 'event_tags.dart';
import 'event_thumbnail.dart';
import 'save_button.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels.dart';

/// CMP-01 행사 리스트 아이템 (DESIGN.md 8-4).
///
/// 상태를 구독하지 않는 StatelessWidget입니다. 바뀔 수 있는 부분(하트, D-n)은
/// 각자 필요한 값만 구독하는 작은 위젯(SaveButton, DnBadge)으로 떼어 냈습니다.
/// 높이가 고정([extentOf])이라 리스트가 아이템마다 크기를 재지 않습니다.
/// 글자 크기는 최대 1.3배로 제한하고(DESIGN 2-2), 그 안에서 글자가 커지면 높이도 함께 늘립니다.
class EventListTile extends StatelessWidget {
  const EventListTile({
    super.key,
    required this.event,
    this.note,
    this.showSave = true,
  });

  final EventSummary event;

  /// D-n 배지 옆 작은 강조 문구 (내 캘린더 C-06 "기간이 바뀌었어요" 등). 높이는 그대로.
  final String? note;

  /// 하트 표시 (검색의 끝난 행사는 숨김)
  final bool showSave;

  /// 기본 글자 크기에서의 높이: 썸네일 90 + 위아래 여백 12×2
  static const double extent = 114;

  /// 아이템 안 글자 크기 상한 (DESIGN 2-2)
  static const double maxTextScale = 1.3;

  static const double _thumb = 90;
  static const double _vPadding = 12;

  /// 글자 영역 높이: 제목 2줄 + 부제 1줄 + D-n 배지.
  /// 줄 높이는 테마(DESIGN 13절): titleMedium 16/24, bodyMedium 13/20, 배지 labelMedium 12/16 + 위아래 3.
  static double _textBlock(TextScaler s) =>
      s.scale(16) * 24 / 16 * 2 + s.scale(13) * 20 / 13 + DnBadge.heightFor(s);

  /// 리스트의 itemExtent. 화면의 글자 크기 설정에 맞춰 늘어나고, 기본 크기에서는 [extent].
  static double extentOf(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: maxTextScale);
    final content = _textBlock(scaler);
    return (content > _thumb ? content : _thumb).ceilToDouble() + _vPadding * 2;
  }

  static String _md(DateTime d) => '${d.month}.${d.day}';

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final tags = entryTags(l10n, event);
    final subtitle =
        '${event.category.label(l10n)} · ${regionName(l10n, event.region)} · '
        '${_md(event.startDate)}~${_md(event.endDate)}';

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: maxTextScale,
      child: InkWell(
        onTap: () => context.push('/event/${event.id}', extra: event),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, _vPadding, 8, _vPadding),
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
                      event.titleFor(l10n.localeName),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium,
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        NewBadge(event: event),
                        // 긴 언어("Starts in 10d")·큰 글자에서는 배지 글자를 줄여 한 줄에 맞춤
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: DnBadge(
                              startDate: event.startDate,
                              endDate: event.endDate,
                            ),
                          ),
                        ),
                        if (tags != null && note == null) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              tags,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelMedium?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                        if (note != null) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              note!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelMedium?.copyWith(
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (showSave)
                SaveButton(event: event)
              else
                const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }
}
