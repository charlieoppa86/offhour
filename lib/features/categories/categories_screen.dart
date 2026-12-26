import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/event_genres.dart';
import '../../data/event_summary.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels.dart';
import '../../theme/offhour_theme.dart';
import '../home/home_providers.dart';

/// 카테고리 탭 (2026-12-26): 팝업·전시·박람회별 관심 분류를 칸으로 모아 보여 줌 ("무엇"을 먼저 고르는 사람).
/// 칸에는 관심 지역에서 지금 열렸거나 곧 열리는 행사 수. 0개인 칸·칸이 없는 종류는 숨깁니다.
/// 칸을 누르면 이 탭 안의 분류 목록 화면(/categories/:category/:genre).
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  static const _order = [
    EventCategory.popup,
    EventCategory.exhibition,
    EventCategory.fair,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final regions = ref.watch(selectedRegionsProvider);
    final sections = [
      for (final c in _order)
        (category: c, counts: ref.watch(genreCountsProvider(c))),
    ];
    final textTheme = Theme.of(context).textTheme;
    final any = sections.any((s) => s.counts.values.any((n) => n > 0));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabCategories)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Text(
            l10n.categoriesScope(regionsSummary(l10n, regions)),
            style: textTheme.bodyMedium?.copyWith(color: context.colors.text2),
          ),
          if (!any)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Text(
                l10n.categoriesEmpty,
                textAlign: TextAlign.center,
                style: textTheme.bodyLarge,
              ),
            ),
          for (final s in sections)
            if (s.counts.values.any((n) => n > 0)) ...[
              const SizedBox(height: 24),
              Semantics(
                header: true,
                child: Text(
                  s.category.label(l10n),
                  style: textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 12),
              _GenreGrid(category: s.category, counts: s.counts),
            ],
        ],
      ),
    );
  }
}

class _GenreGrid extends StatelessWidget {
  const _GenreGrid({required this.category, required this.counts});

  final EventCategory category;
  final IMap<String, int> counts;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final genres = [
      for (final g in EventGenres.of(category))
        if ((counts[g] ?? 0) > 0) g,
    ];
    // 2열. 큰 글자·긴 언어 이름에서도 칸 높이가 글에 맞게 늘어나도록 Wrap + 고정 너비
    return LayoutBuilder(
      builder: (context, box) {
        final width = (box.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final g in genres)
              SizedBox(
                width: width,
                child: _GenreTile(
                  label: genreName(l10n, category, g),
                  count: l10n.countPlaces(counts[g]!),
                  onTap: () => context.go('/categories/${category.name}/$g'),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _GenreTile extends StatelessWidget {
  const _GenreTile({
    required this.label,
    required this.count,
    required this.onTap,
  });

  final String label;
  final String count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: context.colors.surface2,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                count,
                style: textTheme.bodyMedium?.copyWith(
                  color: context.colors.text2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
