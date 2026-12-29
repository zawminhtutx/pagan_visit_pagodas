import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/network_status.dart';
import 'package:bagan_pilgrimage/widgets/offline_notice.dart';

Widget _app(Widget child) => MaterialApp(
  locale: const Locale('my'),
  supportedLocales: AppLocales.supported,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  home: Scaffold(body: child),
);

void main() {
  tearDown(() => NetworkStatus.instance.debugSetOnline(true));

  test('hasNetwork treats only none as offline', () {
    expect(NetworkStatus.hasNetwork([ConnectivityResult.none]), isFalse);
    expect(NetworkStatus.hasNetwork([ConnectivityResult.wifi]), isTrue);
    expect(
      NetworkStatus.hasNetwork([
        ConnectivityResult.none,
        ConnectivityResult.mobile,
      ]),
      isTrue,
    );
  });

  test('internet-required notice exists in Burmese and English', () {
    final my = lookupAppLocalizations(const Locale('my'));
    final en = lookupAppLocalizations(const Locale('en'));
    expect(my.internetRequired, contains('Internet'));
    expect(en.internetRequired, contains('Internet connection is required'));
    expect(my.offlineBanner, contains('Offline'));
    expect(en.offlineBanner, contains('offline'));
  });

  test('offline ApiException is flagged for the UI', () {
    final error = ApiException('x', isOffline: true);
    expect(error.isOffline, isTrue);
    expect(ApiException('y').isOffline, isFalse);
  });

  testWidgets('banner shows only while offline', (tester) async {
    NetworkStatus.instance.debugSetOnline(false);
    await tester.pumpWidget(_app(const OfflineBanner()));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.wifi_off), findsOneWidget);
    expect(find.textContaining('Offline'), findsOneWidget);

    NetworkStatus.instance.debugSetOnline(true);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.wifi_off), findsNothing);
  });

  testWidgets('ensureOnline blocks offline with a clear notice', (
    tester,
  ) async {
    NetworkStatus.instance.debugSetOnline(false);
    late BuildContext captured;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) {
            captured = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    // No connectivity platform channel in tests: refresh() keeps
    // the debug state instead of throwing.
    expect(await ensureOnline(captured), isFalse);
    await tester.pump();
    expect(find.textContaining('Internet connection'), findsOneWidget);
  });
}
