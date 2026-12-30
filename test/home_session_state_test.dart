import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';
import 'package:bagan_pilgrimage/widgets/friend_search_section.dart';

/// Regression: home tab stayed mounted across sign-in, but the
/// "Find friends" card was a const child, so it kept showing the
/// sign-in prompt (and the feed stayed empty) after login, while
/// the AppBar already showed the logged-in avatar/live icons.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    // flutter_secure_storage channel: accept every call, store nothing.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel(
            'plugins.it_nomads.com/flutter_secure_storage',
          ),
          (_) async => null,
        );
    await AppSettings.instance.load();
    await AppSettings.instance.clearSession();
  });

  testWidgets('friend card follows sign-in and sign-out', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('my'),
        supportedLocales: AppLocales.supported,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const Scaffold(body: FriendSearchSection()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);

    await AppSettings.instance.setSession(
      token: 'token-a',
      email: 'a@example.com',
      name: 'Account A',
      userId: 'user-a',
    );
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);

    await AppSettings.instance.clearSession();
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });
}
