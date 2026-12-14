import 'package:material_ui/material_ui.dart';

import 'widgets/home_sticky_header.dart';
import 'widgets/home_top_bar.dart';
import 'widgets/home_view_body.dart';

/// SCR-003 홈. 이 화면 자체는 어떤 상태도 구독하지 않고 조각만 배치합니다.
/// 각 조각이 자기에게 필요한 값만 구독하므로, 무엇을 바꿔도 화면 전체가 다시 그려지지 않습니다.
///
///   CategorySwipeArea ─ 좌우로 밀면 팝업 ↔ 전시 (구독 없음)
///   HomeTopBar        ─ RegionSelector (지역만) · ViewModeToggle (보기 모드만). 스크롤하면 올라감
///   HomeStickyHeader  ─ 위에 고정: CategoryTabs (종류만) + 리스트면 DateStrip (날짜 칸마다 자기 숫자만)
///   HomeViewBody      ─ 보기 모드만 구독해 캘린더/리스트 중 하나를 붙임
///     └ 리스트: ListHeading (고른 날·개수만) · ListSortButton (정렬만) · EventListSliver (결과만)
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: SafeArea(
        bottom: false,
        child: CategorySwipeArea(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: HomeTopBar()),
              HomeStickyHeader(),
              HomeViewBody(),
            ],
          ),
        ),
      ),
    );
  }
}
