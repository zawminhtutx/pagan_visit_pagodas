import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Google sign-in always shows the account picker', () {
    final source = File('lib/services/google_auth.dart').readAsStringSync();

    // The plugin session must be cleared before signIn() on every
    // sign-in; gating it on forceAccountPicker made normal sign-in
    // silently reuse the previous Google account without showing
    // the full account list.
    expect(source, isNot(contains('if (forceAccountPicker)')));
    expect(
      source.indexOf('googleSignIn.signOut()'),
      lessThan(source.indexOf('googleSignIn.signIn()')),
    );
  });
}
