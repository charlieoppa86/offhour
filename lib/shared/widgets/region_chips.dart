import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/regions.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels.dart';

/// 지역 칩 (SCR-002 온보딩 · SCR-017 지역 선택 시트가 함께 씀, DESIGN 8-2).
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

/// 모든 지역 코드 (칩 화면에서 "전체 지역"은 칩이 모두 칠해진 상태로 보여 줌, 2026-12-26)
final ISet<String> allRegions = Regions.names.keys.toISet();

/// 저장값 → 칩 화면의 선택: 빈 집합(= 전체 지역)이면 모든 지역을 고른 것으로 보여 줍니다.
ISet<String> expandRegions(ISet<String> saved) =>
    saved.isEmpty ? allRegions : saved;

/// 고른 지역을 저장할 값으로: 다 고르거나 하나도 안 고르면 빈 집합(= 전체 지역).
/// 나중에 지역이 늘어도 "전체"가 새 지역을 자동으로 포함하게 합니다 (SCR-002 UC-03, SCR-017 UC-03).
ISet<String> normalizeRegions(ISet<String> selected) =>
    selected.length >= Regions.names.length ? const ISetConst({}) : selected;

/// 칩 화면에서 "전체 지역"으로 볼 선택인지 (하나도 안 고름 = 전체)
bool isAllRegions(ISet<String> selected) =>
    selected.isEmpty || selected.length >= Regions.names.length;
