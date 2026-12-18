import 'package:cached_network_image/cached_network_image.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show
        CupertinoActionSheet,
        CupertinoActionSheetAction,
        showCupertinoModalPopup;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/analytics.dart';
import '../../core/providers.dart';
import '../../core/seoul_time.dart';
import '../../data/event_detail.dart';
import '../../data/event_summary.dart';
import '../../shared/widgets/event_thumbnail.dart';
import '../../shared/widgets/dn_badge.dart';
import '../../shared/widgets/event_tags.dart';
import '../../shared/widgets/save_button.dart';
import '../../shared/widgets/skeleton.dart';
import '../../shared/widgets/status_view.dart';
import '../../theme/offhour_theme.dart';
import '../saves/saves_providers.dart';
import 'external_actions.dart';
import '../../l10n/dates.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels.dart';

/// SCR-014 행사 상세.
///
/// 목록에서 들어오면 [initial](이름·이미지·기간)로 바로 그리고, 나머지는 API-002가 오면 채웁니다.
/// 알림에서 들어오면 [initial]이 없어 전부 스켈레톤으로 시작합니다.
/// 찜 바는 찜 여부만 따로 구독합니다 (찜해도 화면 전체가 다시 그려지지 않음).
class EventDetailScreen extends ConsumerWidget {
  const EventDetailScreen({super.key, required this.eventId, this.initial});

  final String eventId;
  final EventSummary? initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(eventDetailProvider(eventId));
    if (async case AsyncData(value: null)) {
      return EventNotFound(eventId: eventId);
    }
    final detail = async.value;
    final summary = detail?.summary ?? initial;
    final today = ref.watch(todayProvider);
    final ended =
        summary != null &&
        SeoulTime.daysUntil(summary.endDate, today: today) < 0;

    final Widget body = switch (async) {
      _ when detail != null => _DetailBody(detail: detail, ended: ended),
      // Riverpod이 자동 재시도하는 동안에도 오류는 남아 있으므로 hasError로 판단
      _ when async.hasError => StatusView.error(
        onRetry: () => ref.invalidate(eventDetailProvider(eventId)),
      ),
      _ => const _BodySkeleton(),
    };

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          _ImageHeader(summary: summary, detail: detail),
          if (ended) const SliverToBoxAdapter(child: _EndedBanner()),
          SliverToBoxAdapter(
            child: summary == null
                ? const _HeadlineSkeleton()
                : _Headline(summary: summary, brand: detail?.brand),
          ),
          SliverToBoxAdapter(child: body),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
      bottomNavigationBar: summary == null
          ? null
          : _SaveBar(event: summary, ended: ended),
    );
  }
}

void _toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(
    SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
  );

/// C-01 대표 이미지 (4:5, 화면 너비 꽉) + 뒤로·공유.
class _ImageHeader extends ConsumerWidget {
  const _ImageHeader({required this.summary, required this.detail});

  final EventSummary? summary;
  final EventDetail? detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final colors = context.colors;
    final bg = Theme.of(context).colorScheme.surface;
    final event = summary;

    final fallback = ColoredBox(
      color: colors.surface2,
      child: event == null
          ? null
          : Center(
              child: Icon(
                categoryIcon(event.category),
                size: 48,
                color: colors.text3,
              ),
            ),
    );

    return SliverAppBar(
      pinned: true,
      expandedHeight: width * 1.25,
      backgroundColor: bg,
      actions: [
        Builder(
          builder: (button) => IconButton(
            tooltip: context.l10n.share,
            icon: const Icon(Symbols.ios_share),
            onPressed: detail == null
                ? null
                : () {
                    final box = button.findRenderObject() as RenderBox?;
                    ref.read(analyticsProvider).shareClick(detail!.summary.id);
                    ref
                        .read(externalActionsProvider)
                        .share(
                          shareMessage(context.l10n, detail!),
                          origin: box == null
                              ? null
                              : box.localToGlobal(Offset.zero) & box.size,
                        );
                  },
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            if (event == null || event.imageUrl.isEmpty)
              fallback
            else
              CachedNetworkImage(
                imageUrl: event.imageUrl,
                fit: BoxFit.cover,
                memCacheWidth: (width * dpr).round(),
                fadeInDuration: const Duration(milliseconds: 120),
                placeholder: (_, _) => fallback,
                errorWidget: (_, _, _) => fallback,
              ),
            // 위 80: 상태 바·버튼 가독성, 아래 64: 본문과 이어지게 (DESIGN 6절)
            Align(
              alignment: Alignment.topCenter,
              child: _Fade(
                height: 80,
                from: bg.withValues(alpha: 0.6),
                to: bg.withValues(alpha: 0),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: _Fade(height: 64, from: bg.withValues(alpha: 0), to: bg),
            ),
          ],
        ),
      ),
    );
  }
}

class _Fade extends StatelessWidget {
  const _Fade({required this.height, required this.from, required this.to});

  final double height;
  final Color from;
  final Color to;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [from, to],
        ),
      ),
    ),
  );
}

/// C-10 이미 끝난 행사 안내
class _EndedBanner extends StatelessWidget {
  const _EndedBanner();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface2,
          borderRadius: const BorderRadius.all(Radius.circular(12)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Symbols.event_busy, color: colors.text2),
              const SizedBox(width: 12),
              Text(
                context.l10n.endedEvent,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// C-02 칩 · C-03 행사명 · C-04 기간·D-n
class _Headline extends ConsumerWidget {
  const _Headline({required this.summary, this.brand});

  final EventSummary summary;
  final String? brand;

  static String _day(AppLocalizations l, DateTime d) =>
      '${shortMd(d)} (${weekdayShort(l, d)})';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.colors;
    final daysLeft = SeoulTime.daysUntil(
      summary.endDate,
      today: ref.watch(todayProvider),
    );
    final started = !summary.startDate.isAfter(ref.watch(todayProvider));

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            children: [
              _InfoChip(summary.category.label(context.l10n)),
              if (summary.region.isNotEmpty)
                _InfoChip(regionName(context.l10n, summary.region)),
            ],
          ),
          const SizedBox(height: 12),
          if (brand != null)
            Text(
              brand!,
              style: textTheme.labelLarge?.copyWith(color: colors.text2),
            ),
          GestureDetector(
            onLongPress: () {
              Clipboard.setData(ClipboardData(text: summary.title));
              HapticFeedback.selectionClick();
              _toast(context, context.l10n.titleCopied);
            },
            child: Text(
              summary.titleFor(context.l10n.localeName),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: textTheme.headlineSmall,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${_day(context.l10n, summary.startDate)} ~ '
                '${_day(context.l10n, summary.endDate)}',
                style: textTheme.bodyMedium?.copyWith(color: colors.text2),
              ),
              NewBadge(event: summary, trailingGap: 0),
              DnBadge(startDate: summary.startDate, endDate: summary.endDate),
              if (started && daysLeft >= 1 && daysLeft <= 7)
                Text(
                  context.l10n.endingSoon,
                  style: textTheme.labelMedium?.copyWith(color: colors.urgent),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Chip(
    label: Text(label),
    visualDensity: VisualDensity.compact,
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );
}

/// C-05 정보 목록 · C-06 행동 버튼 · C-08 신고 진입
class _DetailBody extends ConsumerWidget {
  const _DetailBody({required this.detail, required this.ended});

  final EventDetail detail;
  final bool ended;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final showDirections = !ended && detail.address.isNotEmpty;
    final url = detail.officialUrl == null
        ? null
        : Uri.tryParse(detail.officialUrl!);

    Widget info(
      IconData icon,
      String label,
      String value, {
      VoidCallback? onLongPress,
    }) => ListTile(
      leading: Icon(icon, color: colors.text2),
      title: Text(
        label,
        style: textTheme.labelMedium?.copyWith(color: colors.text2),
      ),
      subtitle: Text(value, style: textTheme.bodyMedium),
      onLongPress: onLongPress,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (detail.address.isNotEmpty)
          info(
            Symbols.location_on,
            context.l10n.address,
            detail.address,
            onLongPress: () {
              Clipboard.setData(ClipboardData(text: detail.address));
              HapticFeedback.selectionClick();
              _toast(context, context.l10n.addressCopied);
            },
          ),
        info(
          Symbols.schedule,
          context.l10n.openingHours,
          detail.openingHoursFor(context.l10n.localeName) ??
              context.l10n.openingHoursUnknown,
        ),
        if (detail.summary.entry case final entry?)
          info(
            Symbols.how_to_reg,
            context.l10n.entry,
            entry.detail(context.l10n),
          ),
        if (detail.summary.admission case final admission?)
          info(
            Symbols.confirmation_number,
            context.l10n.admission,
            admission.label(context.l10n),
          ),
        if (detail.sourceName.isNotEmpty)
          info(Symbols.info, context.l10n.source, detail.sourceName),
        if (showDirections || url != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Row(
              children: [
                if (showDirections)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _directions(context, ref),
                      icon: const Icon(Symbols.directions),
                      label: Text(context.l10n.directions),
                    ),
                  ),
                if (showDirections && url != null) const SizedBox(width: 8),
                if (url != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          ref.read(externalActionsProvider).open(url),
                      icon: const Icon(Symbols.open_in_new),
                      label: Text(context.l10n.officialPage),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        Center(
          child: TextButton(
            onPressed: () => context.push('/event/${detail.summary.id}/report'),
            style: TextButton.styleFrom(foregroundColor: colors.text3),
            child: Text(context.l10n.reportWrongInfo),
          ),
        ),
      ],
    );
  }

  /// C-11 지도 선택 (iOS는 액션 시트, 안드로이드는 바텀시트)
  Future<void> _directions(BuildContext context, WidgetRef ref) async {
    final platform = Theme.of(context).platform;
    final apps = MapApp.forPlatform(
      platform,
      korean: context.l10n.localeName == 'ko',
    );
    final l10n = context.l10n;
    final title = Text(l10n.whichMap);

    final cupertino =
        platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
    final picked = await (cupertino
        ? showCupertinoModalPopup<MapApp>(
            context: context,
            builder: (sheet) => CupertinoActionSheet(
              title: title,
              actions: [
                for (final app in apps)
                  CupertinoActionSheetAction(
                    onPressed: () => Navigator.pop(sheet, app),
                    child: Text(app.label(l10n)),
                  ),
              ],
              cancelButton: CupertinoActionSheetAction(
                onPressed: () => Navigator.pop(sheet),
                child: Text(l10n.cancel),
              ),
            ),
          )
        : showModalBottomSheet<MapApp>(
            context: context,
            showDragHandle: true,
            builder: (sheet) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: DefaultTextStyle.merge(
                      style: Theme.of(sheet).textTheme.titleMedium,
                      child: title,
                    ),
                  ),
                  for (final app in apps)
                    ListTile(
                      title: Text(app.label(l10n)),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                      ),
                      onTap: () => Navigator.pop(sheet, app),
                    ),
                ],
              ),
            ),
          ));
    if (picked == null) return;
    await openMap(ref.read(externalActionsProvider), picked, detail.address);
  }
}

class _HeadlineSkeleton extends StatelessWidget {
  const _HeadlineSkeleton();

  @override
  Widget build(BuildContext context) => const SkeletonPulse(
    child: Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonBox(width: 96, height: 28, radius: 8),
          SizedBox(height: 16),
          SkeletonBox(width: double.infinity, height: 28),
          SizedBox(height: 8),
          SkeletonBox(width: 200, height: 28),
          SizedBox(height: 16),
          SkeletonBox(width: 180, height: 18),
        ],
      ),
    ),
  );
}

/// 로딩 중 운영 시간·출처 칸 (찜 버튼은 바로 사용 가능)
class _BodySkeleton extends StatelessWidget {
  const _BodySkeleton();

  @override
  Widget build(BuildContext context) => SkeletonPulse(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < 3; i++) ...const [
            SkeletonBox(width: 64, height: 14),
            SizedBox(height: 6),
            SkeletonBox(width: double.infinity, height: 18),
            SizedBox(height: 20),
          ],
        ],
      ),
    ),
  );
}

/// C-09 하단 고정 찜 바. 찜 여부만 구독합니다.
/// 끝난 행사는 새로 찜할 수 없고, 이미 찜했다면 취소만 됩니다.
class _SaveBar extends ConsumerWidget {
  const _SaveBar({required this.event, required this.ended});

  final EventSummary event;
  final bool ended;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(isSavedProvider(event.id));
    void toggle() => toggleSaveWithFeedback(context, ref, event);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: SizedBox(
          height: 52,
          child: saved
              ? FilledButton.tonalIcon(
                  onPressed: toggle,
                  icon: const Icon(Symbols.heart_minus),
                  label: Text(context.l10n.unsave),
                )
              : FilledButton.icon(
                  onPressed: ended ? null : toggle,
                  icon: const Icon(Symbols.favorite),
                  label: Text(context.l10n.save),
                ),
        ),
      ),
    );
  }
}

/// 404: 문서가 없거나 숨김·삭제된 행사 (UC-07)
class EventNotFound extends ConsumerWidget {
  const EventNotFound({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(isSavedProvider(eventId));
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        children: [
          Container(
            height: 200,
            color: context.colors.surface2,
            alignment: Alignment.center,
            child: Icon(
              Symbols.event_busy,
              size: 48,
              color: context.colors.text3,
            ),
          ),
          StatusView(
            title: context.l10n.eventNotFound,
            body: context.l10n.eventNotFoundBody,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (saved) ...[
                  FilledButton.tonal(
                    onPressed: () {
                      ref.read(savesControllerProvider).remove(eventId);
                      _toast(context, context.l10n.removedFromSaved);
                    },
                    child: Text(context.l10n.removeFromSaved),
                  ),
                  const SizedBox(height: 8),
                ],
                OutlinedButton(
                  onPressed: () => context.go('/home'),
                  child: Text(context.l10n.goHome),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
