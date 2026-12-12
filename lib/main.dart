import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/providers.dart';
import 'core/seoul_time.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SeoulTime.init();
  await initializeDateFormatting('ko_KR');

  // TODO(Firebase): `flutterfire configure` 후 아래 주석을 풉니다 (README 참고).
  // await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final prefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const OffhourApp(),
    ),
  );
}
