import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../home_providers.dart';

/// 리스트 보기 위쪽: 기간 칩 줄 + (정렬 · 개수). 줄 자체는 상태가 없습니다.
class ListControls extends StatelessWidget {
  const ListControls({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListPeriodChips(),
        Padding(
          padding: EdgeInsets.fromLTRB(20, 4, 12, 4),
          child: Row(
            children: [
              ListCount(),
              SizedBox(width: 8),
              // 큰 글자에서는 정렬 버튼이 남은 폭 안에서 줄어듭니다 (넘치지 않게).
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: ListSortButton(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// C-11 기간 칩. listPeriodProvider만 구독합니다.
class ListPeriodChips extends ConsumerWidget {
  const ListPeriodChips({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(listPeriodProvider);
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          for (final p in ListPeriod.values) ...[
            ChoiceChip(
              label: Text(p.label),
              selected: p == selected,
              onSelected: (_) => ref.read(listPeriodProvider.notifier).set(p),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

/// "12곳". 결과 목록이 아니라 **개수만** select로 구독하므로,
/// 정렬만 바뀌어 순서가 달라져도 이 글자는 다시 그려지지 않습니다.
class ListCount extends ConsumerWidget {
  const ListCount({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(
      listViewEventsProvider.select((a) => a.value?.length),
    );
    if (count == null) return const SizedBox.shrink();
    return Text(
      '$count곳',
      style: Theme.of(context).textTheme.labelLarge
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
  }
}

/// C-12 정렬. listSortProvider만 구독합니다.
class ListSortButton extends ConsumerWidget {
  const ListSortButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(listSortProvider);
    return MenuAnchor(
      menuChildren: [
        for (final s in ListSort.values)
          MenuItemButton(
            onPressed: () => ref.read(listSortProvider.notifier).set(s),
            child: Text(s.label),
          ),
      ],
      builder: (context, controller, _) => TextButton(
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        child: Text(
          '${sort.label} ▾',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}
