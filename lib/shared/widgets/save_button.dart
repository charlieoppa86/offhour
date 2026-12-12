import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/event_summary.dart';
import '../../features/saves/saves_providers.dart';

/// CMP-02 찜 하트. 이 위젯만 isSavedProvider(id)를 구독하므로,
/// 찜을 누르면 리스트 아이템 전체가 아니라 **이 하트만** 다시 그려집니다.
class SaveButton extends ConsumerWidget {
  const SaveButton({super.key, required this.event});

  final EventSummary event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(isSavedProvider(event.id));
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: saved ? '찜 취소' : '찜하기',
      onPressed: () {
        final ok = ref.read(savesControllerProvider).toggle(event);
        if (!ok) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('연결이 불안정해요. 다시 시도해 주세요')),
          );
        }
      },
      icon: Icon(
        Symbols.favorite,
        fill: saved ? 1 : 0,
        color: saved ? scheme.primary : scheme.onSurfaceVariant,
      ),
    );
  }
}
