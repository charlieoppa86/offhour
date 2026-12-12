import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/regions.dart';
import '../home_providers.dart';

/// 종류·지역 필터 줄 (두 보기 공통). 줄 자체는 상태가 없고, 칩 묶음이 각자 구독합니다.
class HomeFilterBar extends StatelessWidget {
  const HomeFilterBar({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 48,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [CategoryChips(), SizedBox(width: 8), RegionFilterChip()],
        ),
      ),
    );
  }
}

/// 전체/전시/팝업. categoryFilterProvider만 구독합니다.
class CategoryChips extends ConsumerWidget {
  const CategoryChips({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(categoryFilterProvider);
    return Row(
      children: [
        for (final c in CategoryFilter.values) ...[
          ChoiceChip(
            label: Text(c.label),
            selected: c == selected,
            onSelected: (_) => ref.read(categoryFilterProvider.notifier).set(c),
          ),
          const SizedBox(width: 8),
        ],
      ],
    );
  }
}

/// 지역 칩. selectedRegionsProvider만 구독합니다. 탭하면 지역 선택 시트(SCR-017).
class RegionFilterChip extends ConsumerWidget {
  const RegionFilterChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final regions = ref.watch(selectedRegionsProvider);
    final label = switch (regions.length) {
      0 => '전체 지역',
      1 => Regions.name(regions.first),
      _ => '${Regions.name(regions.first)} 외 ${regions.length - 1}',
    };
    return ActionChip(
      avatar: const Icon(Symbols.location_on, size: 18),
      label: Text(label),
      onPressed: () => context.push('/region-select'),
    );
  }
}
