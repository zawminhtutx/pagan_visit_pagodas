import 'package:flutter/widgets.dart';

import 'package:bagan_pilgrimage/l10n/app_locales.dart';
import 'package:bagan_pilgrimage/l10n/generated/app_localizations.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';

export 'package:bagan_pilgrimage/l10n/app_locales.dart';
export 'package:bagan_pilgrimage/l10n/generated/app_localizations.dart';

extension L10nX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// For services and helpers that have no [BuildContext].
AppLocalizations get l10n =>
    lookupAppLocalizations(AppLocales.localeOf(AppSettings.instance.localeCode));
