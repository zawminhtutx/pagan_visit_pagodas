import 'package:flutter/widgets.dart';

class AppLanguage {
  const AppLanguage({required this.code, required this.nativeName});

  final String code;
  final String nativeName;

  Locale get locale => Locale(code);
}

/// Add a language later: append here and add `lib/l10n/app_<code>.arb`.
abstract final class AppLocales {
  static const myanmar = AppLanguage(code: 'my', nativeName: 'မြန်မာ');
  static const english = AppLanguage(code: 'en', nativeName: 'English');

  static const all = [myanmar, english];
  static const defaultCode = 'my';

  static List<Locale> get supported => [
    for (final language in all) language.locale,
  ];

  static bool isSupported(String code) =>
      all.any((language) => language.code == code);

  static AppLanguage byCode(String code) {
    for (final language in all) {
      if (language.code == code) return language;
    }
    return myanmar;
  }

  static Locale localeOf(String code) => byCode(code).locale;
}
