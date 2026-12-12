import 'package:material_ui/material_ui.dart';

/// 바텀시트를 라우트로 여는 Page (ia.md 2절: /home/day/:date 등).
/// 주소로 열고 뒤로 가기로 닫을 수 있어, 알림·딥링크에서도 같은 시트를 엽니다.
class SheetPage<T> extends Page<T> {
  const SheetPage({required this.child, super.key});

  final Widget child;

  @override
  Route<T> createRoute(BuildContext context) => ModalBottomSheetRoute<T>(
    settings: this,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => child,
  );
}
