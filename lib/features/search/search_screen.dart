import 'dart:async';

import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/event_summary.dart';
import '../../shared/widgets/event_list_tile.dart';
import '../../shared/widgets/event_thumbnail.dart';
import '../../shared/widgets/status_view.dart';
import '../../theme/offhour_theme.dart';
import 'popular_providers.dart';
import 'search_providers.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels.dart';

/// SCR-005 검색. 입력 후 300ms 멈추면 찾고, 키보드 검색 버튼은 바로 찾습니다.
/// 입력칸이 비어 있으면 "지금 많이 찜한 곳" 순위(C-05)를 보이고, 한 글자라도 치면 바로 감춥니다.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  static const debounce = Duration(milliseconds: 300);

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

/// 화면은 입력칸과 조각 배치만 합니다. 글자를 쳐도 화면 전체는 다시 그려지지 않고,
/// X 버튼(`_ClearButton`)·진행 막대(`_SearchProgress`)·결과(`_SearchBody`)가 각자 다시 그려집니다.
class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  SearchNotifier get _search => ref.read(searchProvider.notifier);

  void _changed(String text) {
    _debounce?.cancel();
    if (text.trim().isEmpty) {
      _search.search('');
      return;
    }
    _debounce = Timer(SearchScreen.debounce, () => _search.search(text));
  }

  void _submitted(String text) {
    _debounce?.cancel();
    _search.search(text);
  }

  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    _search.search('');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: _changed,
          onSubmitted: _submitted,
          decoration: InputDecoration(
            hintText: context.l10n.searchHint,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
          ),
        ),
        actions: [_ClearButton(controller: _controller, onClear: _clear)],
        bottom: const _SearchProgress(),
      ),
      // 입력칸이 비었는지만 봅니다. 글자를 칠 때마다 이 builder가 돌아도 같은 child(검색 결과)를
      // 그대로 돌려주므로 결과 쪽은 다시 그려지지 않습니다.
      body: ValueListenableBuilder(
        valueListenable: _controller,
        builder: (_, value, results) =>
            value.text.isEmpty ? const _IdleBody() : results!,
        child: _SearchBody(onRetry: () => _submitted(_controller.text)),
      ),
    );
  }
}

/// 검색어가 있을 때만 X 버튼. 입력칸만 듣습니다.
class _ClearButton extends StatelessWidget {
  const _ClearButton({required this.controller, required this.onClear});

  final TextEditingController controller;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: controller,
    builder: (_, value, _) => value.text.isEmpty
        ? const SizedBox.shrink()
        : IconButton(
            tooltip: context.l10n.clearSearch,
            onPressed: onClear,
            icon: const Icon(Symbols.close),
          ),
  );
}

/// 새 검색어로 찾는 중이면 앱바 아래 진행 막대. 그 여부만 구독합니다.
class _SearchProgress extends ConsumerWidget implements PreferredSizeWidget {
  const _SearchProgress();

  @override
  Size get preferredSize => const Size.fromHeight(2);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = ref.watch(
      searchProvider.select((s) => s is SearchResults && s.loading),
    );
    return loading
        ? const LinearProgressIndicator(minHeight: 2)
        : const SizedBox(height: 2);
  }
}

enum _View { idle, tooShort, error, firstLoading, empty, results }

/// 어떤 화면을 보일지만 고릅니다. 결과가 늘거나 진행 표시가 바뀌어도 [_View]가 같으면 다시 그리지 않습니다.
({_View view, String? query}) _viewOf(SearchState s) => switch (s) {
  SearchIdle() => (view: _View.idle, query: null),
  SearchTooShort() => (view: _View.tooShort, query: null),
  SearchResults(error: != null) => (view: _View.error, query: null),
  // 첫 검색 중: 진행 막대만 (결과 자리는 비움)
  SearchResults(loading: true) when s.hits.isEmpty => (
    view: _View.firstLoading,
    query: null,
  ),
  // 몇 쪽을 걸러도 맞는 게 없으면 결과 없음으로 (더 있을 수는 있지만 드묾)
  SearchResults() when s.hits.isEmpty => (view: _View.empty, query: s.query),
  SearchResults() => (view: _View.results, query: null),
};

class _SearchBody extends ConsumerWidget {
  const _SearchBody({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:view, :query) = ref.watch(searchProvider.select(_viewOf));
    return switch (view) {
      // 글자를 쳤지만 아직 찾기 전(300ms 대기)
      _View.idle => const SizedBox.shrink(),
      _View.tooShort => _Hint(context.l10n.searchTooShort),
      _View.error => StatusView.error(onRetry: onRetry),
      _View.firstLoading => const SizedBox.shrink(),
      _View.empty => _NoResult(query: query!),
      _View.results => const _ResultList(),
    };
  }
}

/// 입력 전: "지금 많이 찜한 곳" 순위. 순위가 없거나(찜이 아직 없음) 받기 전·실패면 안내 문구만.
class _IdleBody extends ConsumerWidget {
  const _IdleBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final popular = ref.watch(popularEventsProvider).value;
    if (popular == null || popular.isEmpty) {
      return _Hint(context.l10n.searchIdleHint);
    }
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          child: Text(
            context.l10n.popularNow,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        for (final (i, e) in popular.indexed) PopularRow(rank: i + 1, event: e),
      ],
    );
  }
}

/// 인기 순위 한 줄: 순위 · 작은 썸네일 · 제목 · 종류·지역·기간. 누르면 행사 상세.
class PopularRow extends StatelessWidget {
  const PopularRow({super.key, required this.rank, required this.event});

  final int rank;
  final EventSummary event;

  static String _md(DateTime d) => '${d.month}.${d.day}';

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return MergeSemantics(
      child: InkWell(
        onTap: () => context.push('/event/${event.id}', extra: event),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  '$rank',
                  semanticsLabel: context.l10n.rankSemantics(rank),
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              EventThumbnail(
                url: event.imageUrl,
                category: event.category,
                width: 48,
                height: 48,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.titleFor(context.l10n.localeName),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${event.category.label(context.l10n)} · '
                      '${regionName(context.l10n, event.region)}'
                      ' · ${_md(event.startDate)}~${_md(event.endDate)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        color: context.colors.text2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: context.colors.text2),
    ),
  );
}

/// C-04 결과 없음 → 제보로 (검색어를 행사명에 미리 채움)
class _NoResult extends StatelessWidget {
  const _NoResult({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 40, 20, 0),
      child: Column(
        children: [
          Icon(Symbols.search_off, size: 48, color: context.colors.text3),
          const SizedBox(height: 12),
          Text(
            context.l10n.searchNoResult(query),
            textAlign: TextAlign.center,
            style: textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            context.l10n.searchNoResultBody,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(color: context.colors.text2),
          ),
          const SizedBox(height: 16),
          FilledButton.tonal(
            onPressed: () => context.push(
              Uri(
                path: '/submit',
                queryParameters: {'title': query},
              ).toString(),
            ),
            child: Text(context.l10n.tellUs),
          ),
        ],
      ),
    );
  }
}

/// C-03 세 구역 목록. 끝에 가까워지면 다음 쪽을 부릅니다. 스크롤을 시작하면 키보드를 닫습니다.
/// 구역은 [searchSectionsProvider]가 계산하고, 더 불러오기 표시는 [_LoadingMore]만 다시 그립니다.
class _ResultList extends ConsumerWidget {
  const _ResultList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sections = ref.watch(searchSectionsProvider);
    final extent = EventListTile.extentOf(context);

    List<Widget> section(
      String title,
      IList<SearchHit> hits, {
      bool ended = false,
    }) => [
      if (hits.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Text(title, style: Theme.of(context).textTheme.titleSmall),
          ),
        ),
        SliverFixedExtentList(
          itemExtent: extent,
          delegate: SliverChildBuilderDelegate(
            (_, i) {
              final tile = EventListTile(
                key: ValueKey(hits[i].event.id),
                event: hits[i].event,
                showSave: !ended,
              );
              return ended ? Opacity(opacity: 0.5, child: tile) : tile;
            },
            childCount: hits.length,
            findChildIndexCallback: (key) {
              final i = hits.indexWhere((h) => ValueKey(h.event.id) == key);
              return i < 0 ? null : i;
            },
          ),
        ),
      ],
    ];

    // 스크롤할 때뿐 아니라 목록 크기가 정해질 때(ScrollMetricsNotification)도 확인해,
    // 결과가 짧아 스크롤이 안 되는 경우에도 다음 쪽을 부릅니다.
    return NotificationListener<Notification>(
      onNotification: (n) {
        if (n is ScrollStartNotification && n.dragDetails != null) {
          FocusScope.of(context).unfocus();
        }
        final metrics = switch (n) {
          ScrollNotification(:final metrics) => metrics,
          ScrollMetricsNotification(:final metrics) => metrics,
          _ => null,
        };
        if (metrics != null && metrics.extentAfter < 300) {
          ref.read(searchProvider.notifier).loadMore();
        }
        return false;
      },
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          ...section(context.l10n.sectionOngoing, sections.ongoing),
          ...section(context.l10n.sectionUpcoming, sections.upcoming),
          ...section(context.l10n.sectionEnded, sections.ended, ended: true),
          const SliverToBoxAdapter(child: _LoadingMore()),
        ],
      ),
    );
  }
}

/// 목록 끝 다음 쪽 불러오는 중 표시. 그 여부만 구독합니다.
class _LoadingMore extends ConsumerWidget {
  const _LoadingMore();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loadingMore = ref.watch(
      searchProvider.select((s) => s is SearchResults && s.loadingMore),
    );
    return SizedBox(
      height: 64,
      child: loadingMore
          ? const Center(child: CircularProgressIndicator.adaptive())
          : null,
    );
  }
}
