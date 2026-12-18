import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../theme/offhour_theme.dart';
import '../home_providers.dart';
import '../../../l10n/l10n.dart';
import '../../../l10n/labels.dart';

/// C-03 종류 탭: 팝업 | 전시 | 박람회. 팝업이 기본이고, 나머지는 원할 때 눌러서 봅니다.
/// categoryFilterProvider만 구독합니다. 두 보기(캘린더·리스트)에 함께 적용됩니다.
class CategoryTabs extends ConsumerWidget {
  const CategoryTabs({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(categoryFilterProvider);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
      // 탭 3개가 가장 작은 화면(320)·글자 2배에서도 한 줄에 들어가게 여백을 좁게 (박람회 추가 2026-12-16)
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            // 탭 이름이 긴 언어(영어 "Exhibition" 등)·큰 글자에서는 글자를 줄여 한 줄에 맞춤 (다국어, 2026-12-18)
            for (final c in CategoryFilter.values)
              _Tab(
                label: c.label(context.l10n),
                selected: c == selected,
                onTap: () {
                  if (c == selected) return;
                  HapticFeedback.selectionClick();
                  ref.read(categoryFilterProvider.notifier).set(c);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = context.colors;
    return Flexible(
      child: Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 64),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: selected ? scheme.primary : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: selected ? scheme.onSurface : colors.text3,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
