import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../home_providers.dart';
import '../../../l10n/l10n.dart';
import '../../../l10n/labels.dart';

/// 홈 상단(C-01): 지역 선택 · 검색 · 보기 전환.
/// 지금 어느 지역을 보는지가 맨 위에서 바로 보이게 로고 자리에 지역을 둡니다 (배달 앱 주소 선택처럼).
/// 바뀌는 건 지역 이름과 보기 전환 버튼뿐이라 그 둘만 Consumer입니다.
class HomeTopBar extends StatelessWidget {
  const HomeTopBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        children: [
          const Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: RegionSelector(),
            ),
          ),
          IconButton(
            tooltip: context.l10n.search,
            onPressed: () => context.go('/home/search'),
            icon: const Icon(Symbols.search),
          ),
          const ViewModeToggle(),
        ],
      ),
    );
  }
}

/// C-04 지역 선택. selectedRegionsProvider만 구독합니다. 누르면 지역 선택 시트(SCR-017).
class RegionSelector extends ConsumerWidget {
  const RegionSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = regionsSummary(
      context.l10n,
      ref.watch(selectedRegionsProvider),
    );
    return Semantics(
      button: true,
      label: context.l10n.changeRegionSemantics(label),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push('/region-select'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Symbols.location_on, size: 20),
              const SizedBox(width: 4),
              // 지역 이름이 길거나 글자가 커도 오른쪽 버튼을 밀어내지 않게 줄임표
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const Icon(Symbols.expand_more, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

/// C-10 보기 전환. homeViewProvider만 구독합니다.
class ViewModeToggle extends ConsumerWidget {
  const ViewModeToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(homeViewProvider);
    final isCalendar = view == HomeView.calendar;
    return IconButton(
      tooltip: isCalendar
          ? context.l10n.viewAsList
          : context.l10n.viewAsCalendar,
      onPressed: () => ref
          .read(homeViewProvider.notifier)
          .set(isCalendar ? HomeView.list : HomeView.calendar),
      icon: Icon(isCalendar ? Symbols.view_agenda : Symbols.calendar_month),
    );
  }
}
