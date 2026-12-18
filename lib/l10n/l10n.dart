import 'package:material_ui/material_ui.dart';

import 'app_localizations.dart';

export 'app_localizations.dart';

/// 화면 문구: `context.l10n.tabHome`
extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
