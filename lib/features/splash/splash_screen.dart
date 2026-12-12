import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth.dart';
import '../../core/local_keys.dart';
import '../../core/providers.dart';

/// SCR-001 스플래시. 첫 실행이면 지역 선택, 아니면 홈으로.
/// TODO(SCR-001): 원격 설정, 알림 재예약, 실행 횟수 기록, 사용자 정보 갱신(API-009).
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ref.read(anonymousSignInProvider)(); // AUTH-01, 최대 2초
      if (!mounted) return;
      final prefs = ref.read(sharedPreferencesProvider);
      final done = prefs.getBool(LocalKeys.onboardingDone) ?? false;
      context.go(done ? '/home' : '/onboarding/region');
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}
