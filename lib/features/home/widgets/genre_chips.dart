import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/l10n.dart';
import '../../../l10n/labels.dart';
import '../home_providers.dart';

/// 관심 분류 칩 (2026-12-26): [전체] [미술] [역사·과학] … 종류 탭 바로 아래, 두 보기(캘린더·리스트)에 함께 적용.
/// 종류마다 칩이 다르고, 행사가 적은 분류는 숨깁니다 ([visibleGenresProvider]). 보일 칩이 없으면 줄 자체를 숨김.
/// 한 행사가 여러 칩에 들어갈 수 있습니다 (단어 규칙 자동 분류 + 운영자 수정).
class GenreChips extends ConsumerWidget {
  const GenreChips({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final genres = ref.watch(visibleGenresProvider);
    if (genres.isEmpty) return const SizedBox.shrink();
    final category = ref.watch(categoryFilterProvider).category;
    final selected = ref.watch(genreFilterProvider);
    final l10n = context.l10n;

    void pick(String? g) {
      if (g == selected) return;
      HapticFeedback.selectionClick();
      ref.read(genreFilterProvider.notifier).set(g);
    }

    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          ChoiceChip(
            label: Text(l10n.genreAll),
            selected: selected == null,
            showCheckmark: false,
            onSelected: (_) => pick(null),
          ),
          for (final g in genres) ...[
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text(genreName(l10n, category, g)),
              selected: selected == g,
              showCheckmark: false,
              onSelected: (_) => pick(selected == g ? null : g),
            ),
          ],
        ],
      ),
    );
  }
}
