import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';

void main() {
  test('default language is Burmese', () {
    expect(AppLocales.defaultCode, 'my');
    expect(AppLocales.byCode('unknown').code, 'my');
    expect(AppLocales.supported, [const Locale('my'), const Locale('en')]);
  });

  test('my and en strings resolve, including placeholders', () {
    final my = lookupAppLocalizations(const Locale('my'));
    final en = lookupAppLocalizations(const Locale('en'));
    expect(my.settings, 'ဆက်တင်');
    expect(en.settings, 'Settings');
    expect(my.placeCount(3), '3 နေရာ');
    expect(en.placeCount(3), '3 places');
    expect(en.cityMapTitle('Bagan'), 'Bagan map');
  });
}
