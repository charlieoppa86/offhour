import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/event_list_tile.dart';
import '../../theme/offhour_theme.dart';
import 'saves_sync.dart';
import '../../l10n/l10n.dart';

/// SCR-006 내 캘린더.
///
/// 휴대폰에 저장된 찜 목록(Firestore 캐시)을 바로 보여 주고, 마지막 비교 후 1시간이 지났으면
/// 뒤에서 행사 원본과 비교(API-010)해 바뀐 항목만 반영합니다. 실패해도 오류 문구는 없습니다.
class MyCalendarScreen extends ConsumerStatefulWidget {
  const MyCalendarScreen({super.key});

  @override
  ConsumerState<MyCalendarScreen> createState() => _MyCalendarScreenState();
}

class _MyCalendarScreenState extends ConsumerState<MyCalendarScreen> {
  @override
  void initState() {
    super.initState();
    // 찜 목록이 휴대폰 캐시에서 올라온 뒤 비교 (탭을 다시 열 때는 MainShell이 부름)
    ref.listenManual(mySectionsProvider, (prev, next) {
      if (prev == null && next != null) ref.read(savesSyncProvider).run();
    }, fireImmediately: true);
  }

  /// 화면은 배치만 합니다. 목록(`_SavedSections`)만 구독합니다.
  /// 앱바는 설정·알림 화면과 같은 기본 AppBar (2026-12-14: 큰 제목·찜 개수 없앰).
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.savedTitle)),
      body: RefreshIndicator.adaptive(
        onRefresh: () => ref.read(savesSyncProvider).run(force: true),
        child: const CustomScrollView(
          physics: AlwaysScrollableScrollPhysics(),
          slivers: [_SavedSections()],
        ),
      ),
    );
  }
}

/// 가볼 곳·끝난 행사 목록 (sliver).
class _SavedSections extends ConsumerWidget {
  const _SavedSections();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(mySectionsProvider)) {
      // 캐시가 올라오기 전 아주 잠깐: 아무것도 그리지 않음 (스켈레톤 없음)
      null => const SliverToBoxAdapter(child: SizedBox.shrink()),
      final s when s.upcoming.isEmpty && s.ended.isEmpty =>
        const SliverFillRemaining(hasScrollBody: false, child: _Empty()),
      final s => SliverMainAxisGroup(
        slivers: [
          if (s.upcoming.isNotEmpty) ...[
            _SectionTitle(context.l10n.toVisit),
            SliverFixedExtentList(
              itemExtent: EventListTile.extentOf(context),
              delegate: SliverChildBuilderDelegate(
                (_, i) => _SavedTile(
                  key: ValueKey(s.upcoming[i].summary.id),
                  saved: s.upcoming[i],
                ),
                childCount: s.upcoming.length,
                findChildIndexCallback: (key) {
                  final i = s.upcoming.indexWhere(
                    (e) => ValueKey(e.summary.id) == key,
                  );
                  return i < 0 ? null : i;
                },
              ),
            ),
          ],
          if (s.ended.isNotEmpty)
            SliverToBoxAdapter(child: _EndedSection(ended: s.ended)),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    };
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    ),
  );
}

/// CMP-01 + C-06 변경 라벨
class _SavedTile extends StatelessWidget {
  const _SavedTile({super.key, required this.saved});

  final SavedEvent saved;

  @override
  Widget build(BuildContext context) => EventListTile(
    event: saved.summary,
    note: switch (saved.change) {
      SaveChange.period => context.l10n.periodChanged,
      SaveChange.removed => context.l10n.eventRemoved,
      null => null,
    },
  );
}

/// C-03 끝난 행사 (기본 접힘, 최근 끝난 순, 흐리게)
class _EndedSection extends StatelessWidget {
  const _EndedSection({required this.ended});

  final IList<SavedEvent> ended;

  @override
  Widget build(BuildContext context) => Theme(
    // ExpansionTile 위아래 구분선 없애기
    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
    child: ExpansionTile(
      title: Text(
        context.l10n.endedCount(ended.length),
        style: Theme.of(context).textTheme.titleSmall,
      ),
      tilePadding: const EdgeInsets.symmetric(horizontal: 20),
      children: [
        for (final s in ended)
          Opacity(
            opacity: 0.5,
            child: SizedBox(
              height: EventListTile.extentOf(context),
              child: _SavedTile(key: ValueKey(s.summary.id), saved: s),
            ),
          ),
      ],
    ),
  );
}

/// C-05 빈 상태
class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 40, 20, 80),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Symbols.favorite, size: 64, color: colors.text3),
          const SizedBox(height: 16),
          Text(context.l10n.noSavedYet, style: textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(
            context.l10n.noSavedHint,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(color: colors.text2),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => context.go('/home'),
            child: Text(context.l10n.goToCalendar),
          ),
        ],
      ),
    );
  }
}
