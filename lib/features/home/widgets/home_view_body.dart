import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../home_providers.dart';
import 'event_list_sliver.dart';
import 'list_controls.dart';

/// 보기 모드만 구독해 캘린더/리스트 조각을 붙입니다.
/// 기간·정렬·결과가 바뀌어도 이 위젯은 다시 그려지지 않습니다.
class HomeViewBody extends ConsumerWidget {
  const HomeViewBody({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(homeViewProvider);
    return switch (view) {
      HomeView.list => const SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(child: ListControls()),
          EventListSliver(),
          SliverPadding(padding: EdgeInsets.only(bottom: 24)),
        ],
      ),
      // TODO(SCR-003 캘린더 보기): table_calendar + 날짜별 행사 수
      HomeView.calendar => const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: Text('캘린더 보기는 다음 단계에서 만들어요')),
      ),
    };
  }
}
