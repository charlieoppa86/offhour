import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/calendar_repository.dart';
import '../../data/event_summary.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels.dart';
import '../../shared/widgets/event_list_tile.dart';
import '../../shared/widgets/status_view.dart';
import 'categories_providers.dart';

/// 카테고리 탭 → 분류 목록 (2026-12-26, /categories/:category/:genre).
/// 지금 열려 있는 곳(끝나는 날 가까운 순) → 곧 열리는 곳(시작일 순). 카드는 홈 목록과 같은 [EventListTile].
class GenreEventsScreen extends ConsumerWidget {
  const GenreEventsScreen({
    super.key,
    required this.category,
    required this.genre,
  });

  final EventCategory category;
  final String genre;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final key = (category: category, genre: genre);
    final events = ref.watch(genreEventsProvider(key));
    final title =
        '${category.label(l10n)} · ${genreName(l10n, category, genre)}';
    final textTheme = Theme.of(context).textTheme;

    Widget header(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
      child: Semantics(
        header: true,
        child: Text(text, style: textTheme.titleMedium),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (events.value case final e?)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(child: Text(l10n.countPlaces(e.count))),
            ),
        ],
      ),
      body: switch (events) {
        AsyncData(:final value) when value.count == 0 => StatusView(
          title: l10n.genreEmpty,
        ),
        AsyncData(:final value) => CustomScrollView(
          slivers: [
            for (final (title, list) in [
              (l10n.genreOpenNow(value.open.length), value.open),
              (l10n.genreUpcoming(value.upcoming.length), value.upcoming),
            ])
              if (list.isNotEmpty) ...[
                SliverToBoxAdapter(child: header(title)),
                // 카드 높이가 정해져 있어 itemExtent로 (홈 목록과 같은 방식)
                SliverFixedExtentList(
                  itemExtent: EventListTile.extentOf(context),
                  delegate: SliverChildBuilderDelegate(
                    (_, i) => EventListTile(
                      key: ValueKey(list[i].id),
                      event: list[i],
                    ),
                    childCount: list.length,
                  ),
                ),
              ],
            const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
          ],
        ),
        AsyncError() => StatusView.error(
          onRetry: () => ref.invalidate(calendarMonthProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}
