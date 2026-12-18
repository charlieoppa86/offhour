import 'package:material_ui/material_ui.dart';

import '../../theme/offhour_theme.dart';
import 'event_list_tile.dart';
import '../../l10n/l10n.dart';

/// CMP-08 스켈레톤 (DESIGN 8-9): surface1 ↔ surface2를 1.2초마다 오갑니다.
/// 아래 위젯 전체가 컨트롤러 하나를 함께 씁니다 (아이템마다 애니메이션을 만들지 않음).
/// "동작 줄이기"가 켜져 있으면 움직이지 않습니다.
class SkeletonPulse extends StatefulWidget {
  const SkeletonPulse({super.key, required this.child});

  final Widget child;

  static Animation<Color?>? _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SkeletonScope>()?.color;

  @override
  State<SkeletonPulse> createState() => _SkeletonPulseState();
}

class _SkeletonPulseState extends State<SkeletonPulse>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  Animation<Color?>? _color;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final from = Theme.of(context).colorScheme.surfaceContainerLow;
    final to = context.colors.surface2;
    _color = ColorTween(
      begin: from,
      end: to,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _SkeletonScope(color: _color!, child: widget.child);
}

class _SkeletonScope extends InheritedWidget {
  const _SkeletonScope({required this.color, required super.child});

  final Animation<Color?> color;

  @override
  bool updateShouldNotify(_SkeletonScope old) => old.color != color;
}

/// 스켈레톤 칸 하나. [SkeletonPulse] 아래에서만 반짝입니다.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    required this.width,
    required this.height,
    this.radius = 4,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final color = SkeletonPulse._of(context);
    final fallback = Theme.of(context).colorScheme.surfaceContainerLow;
    final shape = BorderRadius.all(Radius.circular(radius));
    if (color == null) {
      return SizedBox(
        width: width,
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(color: fallback, borderRadius: shape),
        ),
      );
    }
    return AnimatedBuilder(
      animation: color,
      builder: (_, _) => SizedBox(
        width: width,
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color.value ?? fallback,
            borderRadius: shape,
          ),
        ),
      ),
    );
  }
}

/// CMP-01 행사 아이템과 같은 크기의 스켈레톤 [count]개 (리스트 보기·날짜별 시트 로딩).
class EventListSkeletonSliver extends StatelessWidget {
  const EventListSkeletonSliver({super.key, this.count = 5});

  final int count;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Semantics(
        label: context.l10n.loading,
        excludeSemantics: true,
        child: SkeletonPulse(
          child: Column(
            children: [for (var i = 0; i < count; i++) const _TileSkeleton()],
          ),
        ),
      ),
    );
  }
}

class _TileSkeleton extends StatelessWidget {
  const _TileSkeleton();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: EventListTile.extentOf(context),
      child: const Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBox(width: 72, height: 90, radius: 8),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: double.infinity, height: 18),
                  SizedBox(height: 8),
                  SkeletonBox(width: 140, height: 14),
                  Spacer(),
                  SkeletonBox(width: 44, height: 22),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
