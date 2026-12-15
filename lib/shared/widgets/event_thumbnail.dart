import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/event_summary.dart';
import '../../theme/offhour_theme.dart';

/// 행사 썸네일 (4:5). 화면에 보이는 크기로만 디코딩해(memCacheWidth) 메모리와 스크롤 부담을 줄입니다.
class EventThumbnail extends StatelessWidget {
  const EventThumbnail({
    super.key,
    required this.url,
    required this.category,
    this.width = 72,
    this.height = 90,
  });

  final String url;
  final EventCategory category;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final fallback = _Fallback(category: category);
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(8)),
      child: SizedBox(
        width: width,
        height: height,
        child: url.isEmpty
            ? fallback
            : CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                memCacheWidth: (width * dpr).round(),
                fadeInDuration: const Duration(milliseconds: 120),
                placeholder: (_, _) => fallback,
                errorWidget: (_, _, _) => fallback,
              ),
      ),
    );
  }
}

/// 이미지가 없을 때 보이는 종류 아이콘 (DESIGN.md 6절). 썸네일과 상세 화면이 함께 씁니다.
IconData categoryIcon(EventCategory c) => switch (c) {
  EventCategory.exhibition => Symbols.palette,
  EventCategory.popup => Symbols.storefront,
  EventCategory.fair => Symbols.festival,
};

/// 이미지가 없거나 실패하면 surface2 바탕 + 종류 아이콘 (DESIGN.md 6절)
class _Fallback extends StatelessWidget {
  const _Fallback({required this.category});

  final EventCategory category;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ColoredBox(
      color: colors.surface2,
      child: Center(child: Icon(categoryIcon(category), color: colors.text3)),
    );
  }
}
