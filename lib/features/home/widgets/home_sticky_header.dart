import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../home_providers.dart';
import 'category_tabs.dart';
import 'genre_chips.dart';
import 'list_controls.dart';

/// 스크롤해도 위에 붙어 있는 줄: 종류 탭·관심 분류 칩(두 보기 공통) + 날짜 띠(리스트 보기만).
/// 보기 모드가 리스트인지만 구독합니다. 탭·날짜 칸은 각자 자기 값만 구독합니다.
class HomeStickyHeader extends ConsumerWidget {
  const HomeStickyHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isList = ref.watch(
      homeViewProvider.select((v) => v == HomeView.list),
    );
    return PinnedHeaderSliver(
      child: ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CategoryTabs(),
            const GenreChips(),
            if (isList) ...const [
              SizedBox(height: 8),
              DateStrip(),
              SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}

/// 홈 아무 곳에서나 좌우로 밀면 팝업 ↔ 전시. 왼쪽으로 밀면 다음(전시), 오른쪽으로 밀면 이전(팝업).
/// 날짜 띠·캘린더 달 넘기기처럼 안쪽에서 가로로 움직이는 곳은 그쪽이 먼저 받습니다.
/// 아무것도 구독하지 않고, 손을 뗄 때만 읽습니다.
class CategorySwipeArea extends ConsumerWidget {
  const CategorySwipeArea({super.key, required this.child});

  final Widget child;

  /// 이보다 느린 가로 움직임은 무시 (세로 스크롤 중 살짝 흔들린 손가락)
  static const minVelocity = 300.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        final v = details.primaryVelocity ?? 0;
        if (v.abs() < minVelocity) return;
        const values = CategoryFilter.values;
        final current = ref.read(categoryFilterProvider);
        final next = current.index + (v < 0 ? 1 : -1);
        if (next < 0 || next >= values.length) return;
        HapticFeedback.selectionClick();
        ref.read(categoryFilterProvider.notifier).set(values[next]);
      },
      child: child,
    );
  }
}
