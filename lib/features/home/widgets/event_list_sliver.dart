import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/event_list_tile.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../../shared/widgets/status_view.dart';
import '../home_providers.dart';
import '../../../l10n/l10n.dart';
import '../../../l10n/labels.dart';

/// C-13 행사 리스트. 결과(IList)만 구독합니다.
///
/// - 높이 고정 리스트(SliverFixedExtentList): 아이템마다 크기를 재지 않아 스크롤이 가볍습니다.
/// - 화면에 보이는 아이템만 만듭니다(builder).
/// - ValueKey(id): 순서가 바뀌어도 아이템 상태(하트 등)를 다시 만들지 않고 옮깁니다.
class EventListSliver extends ConsumerWidget {
  const EventListSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(listViewEventsProvider);
    return switch (events) {
      AsyncData(:final value) when value.isEmpty => const SliverToBoxAdapter(
        child: EmptyCategoryView(span: EmptySpan.day),
      ),
      AsyncData(:final value) => SliverFixedExtentList(
        itemExtent: EventListTile.extentOf(context),
        delegate: SliverChildBuilderDelegate(
          (context, i) {
            final e = value[i];
            return EventListTile(key: ValueKey(e.id), event: e);
          },
          childCount: value.length,
          findChildIndexCallback: (key) {
            final id = (key as ValueKey<String>).value;
            final i = value.indexWhere((e) => e.id == id);
            return i < 0 ? null : i;
          },
        ),
      ),
      AsyncError() => _Message(context.l10n.offlineTitle),
      // CMP-08: 실제 아이템과 같은 크기의 스켈레톤 5개 (SCR-003 3절)
      _ => const EventListSkeletonSliver(),
    };
  }
}

/// 빈 목록이 가리키는 기간: 고른 날(리스트) / 이번 달(캘린더)
enum EmptySpan { day, month }

/// 빈 상태: "이 날 열린 팝업이 없어요" + 팝업이면 "전시 보기", 박람회면 "팝업 보기".
/// 등록 초기에 팝업·박람회가 비어 있어도 다른 탭으로 바로 넘어갈 수 있게 합니다.
class EmptyCategoryView extends ConsumerWidget {
  const EmptyCategoryView({super.key, required this.span});

  final EmptySpan span;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final category = ref.watch(categoryFilterProvider);
    final filters = ref.watch(listFiltersProvider);
    final genre = ref.watch(genreFilterProvider);
    final l10n = context.l10n;
    final code = category.category.name;
    // 조건(무료만·예약 없이)이나 관심 분류 칩을 골라서 비었으면 조건 끄기를 먼저 권함
    if (filters.isNotEmpty || genre != null) {
      return StatusView(
        title: span == EmptySpan.day
            ? l10n.emptyFilteredDay(code)
            : l10n.emptyFilteredMonth(code),
        actionLabel: l10n.clearFilters,
        onAction: () {
          ref.read(listFiltersProvider.notifier).clear();
          ref.read(genreFilterProvider.notifier).set(null);
        },
      );
    }
    final next = switch (category) {
      CategoryFilter.popup => CategoryFilter.exhibition,
      CategoryFilter.fair => CategoryFilter.popup,
      CategoryFilter.exhibition => null,
    };
    return StatusView(
      title: span == EmptySpan.day
          ? l10n.emptyOpenDay(code)
          : l10n.emptyOpenMonth(code),
      actionLabel: next == null ? null : l10n.seeCategory(next.label(l10n)),
      onAction: next == null
          ? null
          : () => ref.read(categoryFilterProvider.notifier).set(next),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
