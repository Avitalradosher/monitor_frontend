import 'package:flutter/widgets.dart';
import 'package:heart_feedback/l10n/app_localizations.dart';

export 'package:heart_feedback/l10n/app_localizations.dart';

extension AppLocalizationsX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

extension TrailTitles on AppLocalizations {
  String practiceSessionHeader(int number) {
    const ordinals = [
      'first',
      'second',
      'third',
      'fourth',
      'fifth',
      'sixth',
      'seventh',
      'eighth',
    ];
    final ordinal = number >= 1 && number <= ordinals.length
        ? ordinals[number - 1]
        : 'other';
    return practiceStageHeader(ordinal, number);
  }
}
