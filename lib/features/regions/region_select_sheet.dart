import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/region_chips.dart';
import '../home/home_providers.dart';
import '../../l10n/l10n.dart';

/// SCR-017 지역 선택 (바텀시트, /region-select).
///
/// 칩을 눌러도 시트 안의 임시 선택만 바뀌고, "적용"을 눌러야 저장(LS-02)합니다.
/// 끌어내리거나 바깥을 눌러 닫으면 변경을 버립니다.
/// 저장값은 홈 지역 칩·설정 "관심 지역"이 함께 씁니다(selectedRegionsProvider).
class RegionSelectSheet extends ConsumerStatefulWidget {
  const RegionSelectSheet({super.key});

  @override
  ConsumerState<RegionSelectSheet> createState() => _RegionSelectSheetState();
}

class _RegionSelectSheetState extends ConsumerState<RegionSelectSheet> {
  // 열 때 한 번만 읽습니다 (적용 전에는 홈 상태를 건드리지 않음).
  // 전체 지역(빈 집합)이면 칩이 모두 칠해진 상태로 엽니다.
  late ISet<String> _draft = expandRegions(ref.read(selectedRegionsProvider));

  void _toggle(String code) => setState(
    () =>
        _draft = _draft.contains(code) ? _draft.remove(code) : _draft.add(code),
  );

  void _apply() {
    ref.read(selectedRegionsProvider.notifier).set(normalizeRegions(_draft));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final count = _draft.length;
    final all = isAllRegions(_draft);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    context.l10n.whichRegions,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleLarge,
                  ),
                ),
              ),
              TextButton(
                onPressed: all
                    ? null
                    : () => setState(() => _draft = allRegions),
                child: Text(context.l10n.regionsAll),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // 작은 화면·큰 글자에서는 칩 영역만 스크롤 (제목·적용 버튼은 고정)
          Flexible(
            child: SingleChildScrollView(
              child: RegionChips(selected: _draft, onToggle: _toggle),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _apply,
            child: Text(
              all
                  ? context.l10n.showAllRegions
                  : context.l10n.showNRegions(count),
            ),
          ),
        ],
      ),
    );
  }
}
