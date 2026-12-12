import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/event_list_tile.dart';
import '../home_providers.dart';

/// C-13 행사 리스트. 결과(IList)만 구독합니다.
///
/// - 높이 고정 리스트(SliverFixedExtentList): 아이템마다 크기를 재지 않아 스크롤이 가볍습니다.
/// - 화면에 보이는 아이템만 만듭니다(builder).
/// - ValueKey(id): 순서가 바뀌어도 아이템 상태(하트 등)를 다시 만들지 않고 옮깁니다.
class EventListSliver extends ConsumerWidget {
  const EventListSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(listViewEventsProvider);
    return switch (events) {
      AsyncData(:final value) when value.isEmpty => const _Message(
        '이 기간에 열리는 곳이 없어요',
      ),
      AsyncData(:final value) => SliverFixedExtentList(
        itemExtent: EventListTile.extent,
        delegate: SliverChildBuilderDelegate(
          (context, i) {
            final e = value[i];
            return EventListTile(key: ValueKey(e.id), event: e);
          },
          childCount: value.length,
          findChildIndexCallback: (key) {
            final id = (key as ValueKey<String>).value;
            final i = value.indexWhere((e) => e.id == id);
            return i < 0 ? null : i;
          },
        ),
      ),
      AsyncError() => const _Message('인터넷 연결을 확인해 주세요'),
      // TODO(CMP-08): 스켈레톤
      _ => const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: Center(child: CircularProgressIndicator()),
        ),
      ),
    };
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
