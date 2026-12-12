import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/local_keys.dart';
import '../../core/providers.dart';
import '../../shared/widgets/placeholder_screen.dart';

/// SCR-002 온보딩 지역 선택. TODO(SCR-002): 11개 지역 복수 선택 칩.
class RegionOnboardingScreen extends ConsumerWidget {
  const RegionOnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> finish() async {
      await ref
          .read(sharedPreferencesProvider)
          .setBool(LocalKeys.onboardingDone, true);
      if (context.mounted) context.go('/home');
    }

    return PlaceholderScreen(
      screenId: 'SCR-002',
      title: '주로 어디에서 놀아요?',
      showAppBar: false,
      links: [('시작하기', finish), ('건너뛰기', finish)],
    );
  }
}
