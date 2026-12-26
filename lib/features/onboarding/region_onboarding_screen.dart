import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/region_chips.dart';
import '../../theme/offhour_theme.dart';
import '../home/home_providers.dart';
import '../notifications/notification_gateways.dart';
import '../notifications/notification_providers.dart';
import 'notification_onboarding_screen.dart';
import '../../core/app_language.dart';
import '../../l10n/l10n.dart';
import '../settings/language_sheet.dart';

/// SCR-002 온보딩 지역 선택. 첫 실행 때만 보이고, 건너뛸 수 있습니다.
/// 칩 그룹은 SCR-017 지역 선택 시트와 같은 [RegionChips].
class RegionOnboardingScreen extends ConsumerStatefulWidget {
  const RegionOnboardingScreen({super.key});

  @override
  ConsumerState<RegionOnboardingScreen> createState() =>
      _RegionOnboardingScreenState();
}

class _RegionOnboardingScreenState
    extends ConsumerState<RegionOnboardingScreen> {
  // 처음에는 전체 지역 = 칩이 모두 칠해진 상태 (2026-12-26). 눌러서 빼거나 다시 넣음
  ISet<String> _selected = allRegions;

  bool _leaving = false;

  /// [regions]가 있으면 지역 저장(LS-02) → 알림 권한을 물을 수 있으면 알림 안내(SCR-019),
  /// 이미 허용·거부됐거나 확인에 실패하면 바로 온보딩 완료(LS-01) → 홈.
  /// 저장이 실패해도 막지 않고 넘어갑니다 (SCR-002 에러 상태).
  Future<void> _finish({ISet<String>? regions}) async {
    if (_leaving) return;
    _leaving = true;
    if (regions != null) {
      ref.read(selectedRegionsProvider.notifier).set(normalizeRegions(regions));
    }
    final permission = await ref
        .read(notificationPermissionProvider.future)
        .catchError((_) => NotiPermission.granted);
    if (!mounted) return;
    if (permission == NotiPermission.requestable) {
      context.go('/onboarding/notifications');
    } else {
      finishOnboarding(ref, context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final n = _selected.length;
    final all = isAllRegions(_selected);
    return PopScope(
      // 안드로이드 뒤로 가기 = 건너뛰기 (앱이 꺼지지 않게, UC-04)
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish();
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          actions: [
            // 언어가 맞지 않는 사람이 첫 화면에서 바로 바꿀 수 있게 (2026-12-18)
            const OnboardingLanguageButton(),
            TextButton(onPressed: _finish, child: Text(context.l10n.skip)),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          context.l10n.onboardingRegionTitle,
                          style: textTheme.headlineSmall,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        n >= 4 && !all
                            ? context.l10n.onboardingRegionAllHint
                            : context.l10n.onboardingRegionHint,
                        style: textTheme.bodyMedium?.copyWith(
                          color: context.colors.text2,
                        ),
                      ),
                      const SizedBox(height: 24),
                      RegionChips(
                        selected: _selected,
                        onToggle: (code) => setState(
                          () => _selected = _selected.contains(code)
                              ? _selected.remove(code)
                              : _selected.add(code),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: FilledButton(
                  onPressed: () => _finish(regions: _selected),
                  child: Text(
                    all
                        ? context.l10n.startAllRegions
                        : context.l10n.startNRegions(n),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 첫 화면 오른쪽 위 언어 버튼: "🌐 English ▾". 누르면 언어 선택 시트.
class OnboardingLanguageButton extends ConsumerWidget {
  const OnboardingLanguageButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(appLanguageProvider);
    return TextButton.icon(
      onPressed: () => showLanguageSheet(context),
      icon: const Icon(Symbols.language, size: 18),
      label: Text('${lang.nativeName} ▾'),
    );
  }
}
