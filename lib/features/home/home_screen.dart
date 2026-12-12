import 'package:material_ui/material_ui.dart';

import 'widgets/home_filter_bar.dart';
import 'widgets/home_top_bar.dart';
import 'widgets/home_view_body.dart';

/// SCR-003 홈. 이 화면 자체는 어떤 상태도 구독하지 않고 조각만 배치합니다.
/// 각 조각이 자기에게 필요한 값만 구독하므로, 무엇을 바꿔도 화면 전체가 다시 그려지지 않습니다.
///
///   HomeTopBar      ─ ViewModeToggle (보기 모드만 구독)
///   HomeFilterBar   ─ CategoryChips (종류만) · RegionFilterChip (지역만)
///   HomeViewBody    ─ 보기 모드만 구독해 캘린더/리스트 중 하나를 붙임
///     └ 리스트: ListPeriodChips (기간만) · ListSortButton (정렬만) · ListCount (개수만) · EventListSliver (결과만)
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: HomeTopBar()),
            SliverToBoxAdapter(child: HomeFilterBar()),
            HomeViewBody(),
          ],
        ),
      ),
    );
  }
}
