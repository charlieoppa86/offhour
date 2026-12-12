import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/local_keys.dart';
import '../../core/providers.dart';

/// SCR-001 스플래시. 첫 실행이면 지역 선택, 아니면 홈으로.
/// TODO(SCR-001): 익명 로그인, 원격 설정, 알림 재예약, 실행 횟수 기록.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final prefs = ref.read(sharedPreferencesProvider);
      final done = prefs.getBool(LocalKeys.onboardingDone) ?? false;
      context.go(done ? '/home' : '/onboarding/region');
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}
