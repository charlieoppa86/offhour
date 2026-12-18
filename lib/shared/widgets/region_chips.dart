import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/regions.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels.dart';

/// 지역 칩 11개 (SCR-002 온보딩 · SCR-017 지역 선택 시트가 함께 씀, DESIGN 8-2).
/// 상태를 갖지 않고, 고른 값과 토글 콜백만 받습니다.
class RegionChips extends StatelessWidget {
  const RegionChips({
    super.key,
    required this.selected,
    required this.onToggle,
  });

  final ISet<String> selected;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // 외국어로 볼 때는 현지 표기를 함께 ("Seongsu 성수"): 거리 표지판·지도와 맞춰 보게
    final local = l10n.localeName != 'ko';
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final MapEntry(key: code, value: name) in Regions.names.entries)
          FilterChip(
            label: Text(local ? '${regionName(l10n, code)} $name' : name),
            selected: selected.contains(code),
            onSelected: (_) {
              HapticFeedback.selectionClick();
              onToggle(code);
            },
          ),
      ],
    );
  }
}

/// 고른 지역을 저장할 값으로: 11개를 다 고르면 빈 집합(= 전체 지역).
/// 나중에 지역이 늘어도 "전체"가 새 지역을 자동으로 포함하게 합니다 (SCR-002 UC-03, SCR-017 UC-03).
ISet<String> normalizeRegions(ISet<String> selected) =>
    selected.length >= Regions.names.length ? const ISetConst({}) : selected;
