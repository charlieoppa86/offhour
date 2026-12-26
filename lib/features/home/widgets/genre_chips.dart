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

    // 칩은 누르는 영역이 48 (보이는 모양은 그 가운데). 예전엔 줄 높이 48에 위아래 여백 8을 줘
    // 칩이 32로 눌리면서 글자가 아래로 치우쳤음 (2026-12-26) → 여백 없이 칸 높이 안에서 가운데 정렬
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          _centered(
            ChoiceChip(
              label: Text(l10n.genreAll),
              selected: selected == null,
              showCheckmark: false,
              onSelected: (_) => pick(null),
            ),
          ),
          for (final g in genres) ...[
            const SizedBox(width: 8),
            _centered(
              ChoiceChip(
                label: Text(genreName(l10n, category, g)),
                selected: selected == g,
                showCheckmark: false,
                onSelected: (_) => pick(selected == g ? null : g),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 가로 목록은 칸 높이를 꽉 채워 주므로, 칩을 제 크기로 가운데에 둡니다
Widget _centered(Widget chip) => Center(child: chip);
