import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../data/event_summary.dart';

/// 서버 searchTokens와 같은 규칙: 소문자, 공백 제거 (functions/src/lib/event-fields.ts)
String normalizeSearch(String text) =>
    text.toLowerCase().replaceAll(RegExp(r'\s+'), '');

final _meaningful = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// 검색할 만한지: 글자·숫자가 두 개 이상 (공백·특수문자만이면 안내만, UC-06)
bool isSearchable(String query) => _meaningful.allMatches(query).length >= 2;

/// Firestore에 보낼 조각: 정리한 검색어의 첫 두 글자
String firstToken(String query) =>
    String.fromCharCodes(normalizeSearch(query).runes.take(2));

/// 검색 결과 한 건 (브랜드는 앱에서 검색어를 한 번 더 거를 때만 씀)
@immutable
class SearchHit {
  const SearchHit({required this.event, this.brand});

  final EventSummary event;
  final String? brand;

  /// 검색어 전체가 행사명이나 브랜드에 들어 있는지 (API-003 앱 처리)
  bool matches(String query) {
    final q = normalizeSearch(query);
    // 번역 제목으로도 찾음 ("chiikawa"로 검색, 다국어 2단계)
    return normalizeSearch(event.title).contains(q) ||
        event.titles.values.any((t) => normalizeSearch(t).contains(q)) ||
        (brand != null && normalizeSearch(brand!).contains(q));
  }

  @override
  bool operator ==(Object other) =>
      other is SearchHit && other.event == event && other.brand == brand;

  @override
  int get hashCode => Object.hash(event, brand);
}

/// 한 쪽 결과. [cursor]는 다음 쪽 요청에 그대로 넘깁니다 (null이면 끝).
typedef SearchPage = ({List<SearchHit> hits, Object? cursor});

/// API-003. 위젯·상태는 이것만 부르고, 테스트는 가짜로 바꿉니다.
abstract interface class SearchRepository {
  Future<SearchPage> page(String token, {Object? after});
}

class FirestoreSearchRepository implements SearchRepository {
  FirestoreSearchRepository(this._db);
  final FirebaseFirestore _db;

  static const pageSize = 20;

  @override
  Future<SearchPage> page(String token, {Object? after}) async {
    var q = _db
        .collection('events')
        .where('searchTokens', arrayContains: token)
        .where('status', isEqualTo: 'published')
        .orderBy('endDate', descending: true)
        .limit(pageSize);
    if (after is DocumentSnapshot) q = q.startAfterDocument(after);
    final snap = await q.get();
    return (
      hits: [
        for (final d in snap.docs)
          SearchHit(
            event: EventSummary.fromMap({...d.data(), 'id': d.id}),
            brand: d.data()['brand'] as String?,
          ),
      ],
      cursor: snap.docs.length == pageSize ? snap.docs.last : null,
    );
  }
}

final searchRepositoryProvider = Provider<SearchRepository>(
  (ref) => FirestoreSearchRepository(ref.watch(firestoreProvider)),
);

/// 화면 상태 (SCR-005 3절)
sealed class SearchState {
  const SearchState();
}

/// 입력 전 또는 지운 뒤
class SearchIdle extends SearchState {
  const SearchIdle();
}

/// 두 글자가 안 됨
class SearchTooShort extends SearchState {
  const SearchTooShort();
}

class SearchResults extends SearchState {
  const SearchResults({
    required this.query,
    required this.hits,
    required this.cursor,
    this.loading = false,
    this.loadingMore = false,
    this.error,
  });

  final String query;
  final IList<SearchHit> hits;
  final Object? cursor;

  /// 새 검색어로 찾는 중 (이전 결과는 그대로 보임)
  final bool loading;
  final bool loadingMore;
  final Object? error;

  bool get hasNext => cursor != null;

  SearchResults copyWith({
    IList<SearchHit>? hits,
    Object? cursor,
    bool? loading,
    bool? loadingMore,
    Object? error,
  }) => SearchResults(
    query: query,
    hits: hits ?? this.hits,
    cursor: cursor,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    error: error,
  );
}

/// 검색 진행. 화면을 닫으면 사라집니다.
class SearchNotifier extends Notifier<SearchState> {
  /// 걸러 낸 결과가 비면 다음 쪽을 몇 번까지 더 받아 볼지 (읽기 비용 상한 20×이 값)
  static const maxEmptyPages = 3;

  int _request = 0;

  @override
  SearchState build() => const SearchIdle();

  SearchRepository get _repo => ref.read(searchRepositoryProvider);

  /// 새 검색. 빠르게 바꾸면 마지막 검색어 결과만 반영합니다 (UC-04).
  Future<void> search(String raw) async {
    final query = raw.trim();
    final id = ++_request;
    if (query.isEmpty) {
      state = const SearchIdle();
      return;
    }
    if (!isSearchable(query)) {
      state = const SearchTooShort();
      return;
    }
    state = switch (state) {
      final SearchResults s => s.copyWith(loading: true, cursor: s.cursor),
      _ => SearchResults(
        query: query,
        hits: const IListConst([]),
        cursor: null,
        loading: true,
      ),
    };
    try {
      final (hits, cursor) = await _collect(query, null);
      if (id != _request) return;
      state = SearchResults(query: query, hits: hits.lock, cursor: cursor);
    } catch (e) {
      if (id != _request) return;
      state = SearchResults(
        query: query,
        hits: const IListConst([]),
        cursor: null,
        error: e,
      );
    }
  }

  /// 목록 끝에 닿으면 다음 쪽 (UC-05)
  Future<void> loadMore() async {
    final s = state;
    if (s is! SearchResults || !s.hasNext || s.loading || s.loadingMore) {
      return;
    }
    final id = _request;
    state = s.copyWith(loadingMore: true, cursor: s.cursor);
    try {
      final (hits, cursor) = await _collect(s.query, s.cursor);
      if (id != _request) return;
      state = s.copyWith(hits: s.hits.addAll(hits), cursor: cursor);
    } catch (_) {
      if (id != _request) return;
      // 더 불러오기 실패는 지금 결과를 그대로 두고, 다음에 끝에 닿으면 다시 시도
      state = s.copyWith(cursor: s.cursor);
    }
  }

  /// 한 쪽을 받아 검색어 전체로 거릅니다. 걸러서 비었는데 다음 쪽이 있으면 몇 쪽 더 봅니다.
  Future<(List<SearchHit>, Object?)> _collect(
    String query,
    Object? after,
  ) async {
    final token = firstToken(query);
    final out = <SearchHit>[];
    Object? cursor = after;
    for (var i = 0; i < maxEmptyPages; i++) {
      final page = await _repo.page(token, after: cursor);
      out.addAll(page.hits.where((h) => h.matches(query)));
      cursor = page.cursor;
      if (out.isNotEmpty || cursor == null) break;
    }
    return (out, cursor);
  }
}

final searchProvider =
    NotifierProvider.autoDispose<SearchNotifier, SearchState>(
      SearchNotifier.new,
    );

/// C-03 세 구역: 진행 중(곧 끝나는 순) / 열릴 예정(곧 시작하는 순) / 끝났어요(최근 끝난 순)
/// 구역은 `IList`라 같은 결과면 값이 같음 → 다시 계산해도 목록이 다시 그려지지 않음 (2-3)
typedef SearchSections = ({
  IList<SearchHit> ongoing,
  IList<SearchHit> upcoming,
  IList<SearchHit> ended,
});

/// 검색 결과를 세 구역으로 (2-6: build에서 계산하지 않음).
/// 결과 목록(`hits`)만 골라 보므로 진행 막대·더 불러오기 표시가 바뀌어도 다시 계산하지 않습니다.
final searchSectionsProvider = Provider.autoDispose<SearchSections>((ref) {
  final hits = ref.watch(
    searchProvider.select(
      (s) => s is SearchResults ? s.hits : const IListConst<SearchHit>([]),
    ),
  );
  return splitSections(hits, ref.watch(todayProvider));
});

SearchSections splitSections(Iterable<SearchHit> hits, DateTime today) {
  final ongoing = <SearchHit>[],
      upcoming = <SearchHit>[],
      ended = <SearchHit>[];
  for (final h in hits) {
    if (h.event.endDate.isBefore(today)) {
      ended.add(h);
    } else if (h.event.startDate.isAfter(today)) {
      upcoming.add(h);
    } else {
      ongoing.add(h);
    }
  }
  // 구역마다 상설 전시는 맨 아래
  int Function(SearchHit, SearchHit) permanentLast(
    int Function(SearchHit, SearchHit) then,
  ) => (a, b) {
    final p = EventSummary.permanentLast(a.event, b.event);
    return p != 0 ? p : then(a, b);
  };
  ongoing.sort(
    permanentLast((a, b) => a.event.endDate.compareTo(b.event.endDate)),
  );
  upcoming.sort(
    permanentLast((a, b) => a.event.startDate.compareTo(b.event.startDate)),
  );
  ended.sort(
    permanentLast((a, b) => b.event.endDate.compareTo(a.event.endDate)),
  );
  return (ongoing: ongoing.lock, upcoming: upcoming.lock, ended: ended.lock);
}
