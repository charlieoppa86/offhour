import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../features/home/calendar_providers.dart';
import '../features/saves/saves_sync.dart';
import '../l10n/l10n.dart';

/// 하단 탭 바 (CMP-06): 홈 · 카테고리 · 찜한 곳 · 설정 (카테고리 2026-12-26). 탭마다 화면 기록을 따로 유지합니다.
class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final tabs = [
      (icon: Symbols.home, label: l10n.tabHome),
      (icon: Symbols.category, label: l10n.tabCategories),
      (icon: Symbols.favorite, label: l10n.tabSaved),
      (icon: Symbols.settings, label: l10n.tabSettings),
    ];
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: (i) {
            final again = i == navigationShell.currentIndex;
            // 홈 탭을 다시 누르면 캘린더도 이번 달로 (SCR-003 C-08)
            if (again && i == 0) {
              ref.read(focusedMonthProvider.notifier).goToday();
            }
            // 찜한 곳 탭을 열 때마다: 1시간이 지났으면 찜한 행사 최신 정보 비교 (API-010)
            if (i == 2) ref.read(savesSyncProvider).run();
            navigationShell.goBranch(i, initialLocation: again);
          },
          destinations: [
            for (final t in tabs)
              NavigationDestination(
                icon: Icon(t.icon),
                selectedIcon: Icon(t.icon, fill: 1),
                label: t.label,
              ),
          ],
        ),
      ),
    );
  }
}
