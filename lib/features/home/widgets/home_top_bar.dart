import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../home_providers.dart';

/// 홈 상단: 로고 · 검색 · 보기 전환. 바뀌는 건 보기 전환 버튼뿐이라 그 부분만 Consumer입니다.
class HomeTopBar extends StatelessWidget {
  const HomeTopBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
      child: Row(
        children: [
          Text('오프아워', style: Theme.of(context).textTheme.titleLarge),
          const Spacer(),
          IconButton(
            tooltip: '검색',
            onPressed: () => context.go('/home/search'),
            icon: const Icon(Symbols.search),
          ),
          const ViewModeToggle(),
        ],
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
      tooltip: isCalendar ? '리스트로 보기' : '캘린더로 보기',
      onPressed: () => ref
          .read(homeViewProvider.notifier)
          .set(isCalendar ? HomeView.list : HomeView.calendar),
      icon: Icon(isCalendar ? Symbols.view_agenda : Symbols.calendar_month),
    );
  }
}
