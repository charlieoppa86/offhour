import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/event_genres.dart';
import '../../data/event_summary.dart';
import '../../features/splash/splash_screen.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels.dart';
import '../../theme/offhour_theme.dart';
import '../home/home_providers.dart';

/// 카테고리 카드의 종류별 색 (2026-12-26). 디자인은 같고 색만 다름: 팝업 라임 · 전시 시안 · 박람회 핑크.
/// 이 화면의 카드에만 씁니다 (DESIGN.md 1-4 예외).
Color categoryAccent(EventCategory c) => switch (c) {
  EventCategory.popup => OffhourPalette.lime500,
  EventCategory.exhibition => OffhourPalette.cyan500,
  EventCategory.fair => OffhourPalette.pink500,
};

/// 분류마다 카드 오른쪽 위에 크게 얹는 아이콘 (2026-12-26)
IconData genreIcon(EventCategory c, String g) => switch ((c, g)) {
  (EventCategory.popup, 'fashion_beauty') => Symbols.apparel,
  (EventCategory.popup, 'fnb') => Symbols.restaurant,
  (EventCategory.popup, 'entertainment') => Symbols.theater_comedy,
  (EventCategory.popup, 'living') => Symbols.chair,
  (EventCategory.popup, 'tech') => Symbols.devices,
  (EventCategory.exhibition, 'art') => Symbols.palette,
  (EventCategory.exhibition, 'photo') => Symbols.photo_camera,
  (EventCategory.exhibition, 'craft') => Symbols.design_services,
  (EventCategory.exhibition, 'experience') => Symbols.touch_app,
  (EventCategory.exhibition, 'history') => Symbols.account_balance,
  (EventCategory.fair, 'art') => Symbols.brush,
  (EventCategory.fair, 'living') => Symbols.chair,
  (EventCategory.fair, 'food') => Symbols.lunch_dining,
  (EventCategory.fair, 'family') => Symbols.family_restroom,
  (EventCategory.fair, 'beauty') => Symbols.spa,
  (EventCategory.fair, 'hobby') => Symbols.sports_esports,
  _ => Symbols.category,
};

/// 카테고리 탭 (2026-12-26): 팝업·전시·박람회별 관심 분류를 카드로 모아 보여 줌 ("무엇"을 먼저 고르는 사람).
/// 카드에는 관심 지역에서 지금 열렸거나 곧 열리는 행사 수. 0개인 카드·카드가 없는 종류는 숨깁니다.
/// 카드를 누르면 이 탭 안의 분류 목록 화면(/categories/:category/:genre).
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
    final sections = [
      for (final c in _order)
        (category: c, counts: ref.watch(genreCountsProvider(c))),
    ].where((s) => s.counts.values.any((n) => n > 0)).toList();
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabCategories)),
      body: sections.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  l10n.categoriesEmpty,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyLarge,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                for (final (i, s) in sections.indexed) ...[
                  if (i > 0) const SizedBox(height: 28),
                  _SectionHeader(category: s.category),
                  const SizedBox(height: 12),
                  _GenreGrid(category: s.category, counts: s.counts),
                ],
              ],
            ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.category});

  final EventCategory category;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Row(
        children: [
          Container(
            width: 4,
            height: 18,
            decoration: BoxDecoration(
              color: categoryAccent(category),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            category.label(context.l10n),
            style: Theme.of(context).textTheme.titleLarge,
          ),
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
    // 2열. 큰 글자·긴 언어 이름에서도 카드가 글에 맞게 늘어나도록 Wrap + 고정 너비 + 최소 높이
    return LayoutBuilder(
      builder: (context, box) {
        final width = (box.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final (i, g) in genres.indexed)
              SizedBox(
                width: width,
                child: GenreCard(
                  label: genreName(l10n, category, g),
                  count: l10n.countPlaces(counts[g]!),
                  accent: categoryAccent(category),
                  icon: genreIcon(category, g),
                  crop: GenreCard.crops[i % GenreCard.crops.length],
                  onTap: () => context.go('/categories/${category.name}/$g'),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 스트리트 그래픽 카드: 스플래시와 같은 배경 그림의 한 구석을 크게 잘라 종류 색으로 물들이고,
/// 아래쪽을 어둡게 깔아 분류 이름(흰색)과 행사 수(종류 색)를 올립니다.
class GenreCard extends StatelessWidget {
  const GenreCard({
    super.key,
    required this.label,
    required this.count,
    required this.accent,
    required this.icon,
    required this.crop,
    required this.onTap,
  });

  final String label;
  final String count;
  final Color accent;
  final IconData icon;

  /// 배경 그림에서 보여 줄 구석과 좌우 뒤집기 (카드마다 달라 보이게)
  final ({Alignment at, bool flip}) crop;
  final VoidCallback onTap;

  /// 그림에서 그래피티가 꽉 찬 네 구석만 (가운데는 빈 벽이라 카드가 비어 보임) + 좌우 뒤집어 8가지
  static const crops = [
    (at: Alignment.topLeft, flip: false),
    (at: Alignment.bottomRight, flip: false),
    (at: Alignment.bottomLeft, flip: false),
    (at: Alignment.topRight, flip: false),
    (at: Alignment.topLeft, flip: true),
    (at: Alignment.bottomRight, flip: true),
    (at: Alignment.bottomLeft, flip: true),
    (at: Alignment.topRight, flip: true),
  ];

  static const _zoom = 1.8;
  static const _ratio = 1.3;

  /// 그림을 흑백으로 → 밝은 곳일수록 종류 색에 가깝게 (어두운 벽은 그대로 어둡게)
  static ColorFilter _tint(Color c) {
    const k = 1.15, b = -24.0; // 대비를 조금 올려 벽은 더 어둡고 그래피티는 또렷하게
    List<double> row(double ch) => [
      ch * 0.2126 * k,
      ch * 0.7152 * k,
      ch * 0.0722 * k,
      0,
      b * ch,
    ];
    return ColorFilter.matrix([
      ...row(c.r),
      ...row(c.g),
      ...row(c.b),
      0, 0, 0, 1, 0, //
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        return Material(
          color: OffhourPalette.ink950,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: w / _ratio),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ExcludeSemantics(
                      child: ColorFiltered(
                        colorFilter: _tint(accent),
                        child: Transform.flip(
                          flipX: crop.flip,
                          child: Transform.scale(
                            scale: _zoom,
                            alignment: crop.at,
                            child: Image.asset(
                              SplashScreen.background,
                              fit: BoxFit.cover,
                              alignment: crop.at,
                              // 보이는 크기로만 디코딩 (architecture.md 3-7). 카드 모두 같은 크기 → 캐시 하나
                              cacheWidth: (w * _zoom * dpr).round(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // 글자 대비: 아래쪽을 어둡게
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x330F0F12), Color(0xE60F0F12)],
                          stops: [0.2, 1],
                        ),
                      ),
                    ),
                  ),
                  // 분류 아이콘 스티커: 종류 색 원 위에 검은 아이콘, 살짝 기울여 붙인 느낌
                  Positioned(
                    top: 12,
                    right: 12,
                    child: ExcludeSemantics(
                      child: Transform.rotate(
                        angle: -0.2,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: accent,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: OffhourPalette.ink950,
                              width: 2,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x99000000),
                                blurRadius: 8,
                                offset: Offset(2, 3),
                              ),
                            ],
                          ),
                          child: Icon(
                            icon,
                            size: 26,
                            fill: 1,
                            weight: 600,
                            color: OffhourPalette.ink950,
                          ),
                        ),
                      ),
                    ),
                  ),
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: w / _ratio),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: textTheme.titleLarge?.copyWith(
                              color: OffhourPalette.gray50,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            count,
                            style: textTheme.labelLarge?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
