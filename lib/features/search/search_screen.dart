import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../shared/widgets/event_list_tile.dart';
import '../../shared/widgets/status_view.dart';
import '../../theme/offhour_theme.dart';
import 'search_providers.dart';

/// SCR-005 검색. 입력 후 300ms 멈추면 찾고, 키보드 검색 버튼은 바로 찾습니다.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  static const debounce = Duration(milliseconds: 300);

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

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
    setState(() {}); // X 버튼 보이기·숨기기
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
    setState(() {});
    _search.search('');
  }

  @override
  Widget build(BuildContext context) {
    final loading = ref.watch(
      searchProvider.select((s) => s is SearchResults && s.loading),
    );
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: _changed,
          onSubmitted: _submitted,
          decoration: const InputDecoration(
            hintText: '전시, 팝업, 브랜드 검색',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
          ),
        ),
        actions: [
          if (_controller.text.isNotEmpty)
            IconButton(
              tooltip: '검색어 지우기',
              onPressed: _clear,
              icon: const Icon(Symbols.close),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(2),
          child: loading
              ? const LinearProgressIndicator(minHeight: 2)
              : const SizedBox(height: 2),
        ),
      ),
      body: _SearchBody(onRetry: () => _submitted(_controller.text)),
    );
  }
}

class _SearchBody extends ConsumerWidget {
  const _SearchBody({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(searchProvider);
    return switch (state) {
      SearchIdle() => const _Hint('행사 이름이나 브랜드를 입력해 주세요'),
      SearchTooShort() => const _Hint('두 글자 이상 입력해 주세요'),
      SearchResults(error: != null) => StatusView.error(onRetry: onRetry),
      // 첫 검색 중: 진행 막대만 (결과 자리는 비움)
      SearchResults(loading: true) when state.hits.isEmpty =>
        const SizedBox.shrink(),
      // 몇 쪽을 걸러도 맞는 게 없으면 결과 없음으로 (더 있을 수는 있지만 드묾)
      SearchResults() when state.hits.isEmpty => _NoResult(query: state.query),
      final SearchResults s => _ResultList(results: s),
    };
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
            "'$query' 행사가 아직 없어요",
            textAlign: TextAlign.center,
            style: textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            '알려주시면 확인하고 등록할게요',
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
            child: const Text('알려주세요'),
          ),
        ],
      ),
    );
  }
}

/// C-03 세 구역 목록. 끝에 가까워지면 다음 쪽을 부릅니다. 스크롤을 시작하면 키보드를 닫습니다.
class _ResultList extends ConsumerWidget {
  const _ResultList({required this.results});

  final SearchResults results;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sections = splitSections(results.hits, ref.watch(todayProvider));

    List<Widget> section(
      String title,
      List<SearchHit> hits, {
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
          itemExtent: EventListTile.extentOf(context),
          delegate: SliverChildBuilderDelegate((_, i) {
            final tile = EventListTile(
              key: ValueKey(hits[i].event.id),
              event: hits[i].event,
              showSave: !ended,
            );
            return ended ? Opacity(opacity: 0.5, child: tile) : tile;
          }, childCount: hits.length),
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
          ...section('진행 중', sections.ongoing),
          ...section('열릴 예정', sections.upcoming),
          ...section('끝났어요', sections.ended, ended: true),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 64,
              child: results.loadingMore
                  ? const Center(child: CircularProgressIndicator.adaptive())
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}
