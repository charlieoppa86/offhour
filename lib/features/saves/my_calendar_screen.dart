import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/event_list_tile.dart';
import '../../theme/offhour_theme.dart';
import 'saves_sync.dart';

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

  @override
  Widget build(BuildContext context) {
    final sections = ref.watch(mySectionsProvider);
    final count = sections == null
        ? null
        : sections.upcoming.length + sections.ended.length;

    return Scaffold(
      body: RefreshIndicator.adaptive(
        onRefresh: () => ref.read(savesSyncProvider).run(force: true),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar.large(
              title: const Text('내 캘린더'),
              actions: [
                if (count != null && count > 0)
                  Padding(
                    padding: const EdgeInsets.only(right: 20),
                    child: Text(
                      '찜 $count',
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(color: context.colors.text2),
                    ),
                  ),
              ],
            ),
            ...switch (sections) {
              // 캐시가 올라오기 전 아주 잠깐: 아무것도 그리지 않음 (스켈레톤 없음)
              null => const <Widget>[],
              final s when s.upcoming.isEmpty && s.ended.isEmpty => const [
                SliverFillRemaining(hasScrollBody: false, child: _Empty()),
              ],
              final s => [
                if (s.upcoming.isNotEmpty) ...[
                  const _SectionTitle('가볼 곳'),
                  SliverFixedExtentList(
                    itemExtent: EventListTile.extentOf(context),
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => _SavedTile(
                        key: ValueKey(s.upcoming[i].summary.id),
                        saved: s.upcoming[i],
                      ),
                      childCount: s.upcoming.length,
                      findChildIndexCallback: (key) => s.upcoming.indexWhere(
                        (e) => ValueKey(e.summary.id) == key,
                      ),
                    ),
                  ),
                ],
                if (s.ended.isNotEmpty)
                  SliverToBoxAdapter(child: _EndedSection(ended: s.ended)),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            },
          ],
        ),
      ),
    );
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
      SaveChange.period => '기간이 바뀌었어요',
      SaveChange.removed => '정보가 내려간 행사예요',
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
        '끝난 행사 ${ended.length}',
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
          Text('아직 찜한 곳이 없어요', style: textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(
            '캘린더에서 가고 싶은 곳을 찜해 보세요',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(color: colors.text2),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => context.go('/home'),
            child: const Text('캘린더 보러 가기'),
          ),
        ],
      ),
    );
  }
}
