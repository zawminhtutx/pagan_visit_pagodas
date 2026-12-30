import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';

class GoogleAuth {
  GoogleAuth._();

  /// Same Google Cloud *web* client as Travel Note so the backend can verify
  /// the idToken. Do not replace this with the Android client ID.
  static const webClientId =
      '1045153833295-mbqckaa62napsqhlo8jbq40k63cv4vpv.apps.googleusercontent.com';

  /// Android OAuth client for this app package + signing SHA.
  /// Play Services matches it by package/SHA; it is not used as serverClientId.
  static const androidClientId =
      '1045153833295-cp58ifl54i6c64oia86bvv3egnu8m12j.apps.googleusercontent.com';
  static const androidPackage = 'com.baganpilgrimage.bagan_pilgrimage';
  static const debugSha1 =
      'AA:95:C2:72:27:88:9A:0E:4F:44:29:C8:4C:C1:5B:49:A1:02:57:E9';
  static const debugSha256 =
      'A0:76:0A:59:CC:DF:71:E4:B4:CA:B0:BC:9C:F7:63:4B:07:EF:8E:52:47:85:7F:B9:96:BE:C0:C6:FA:93:22:66';
  static const releaseSha1 =
      'F5:4A:37:6A:44:CD:B6:28:0E:DE:51:D8:D7:A1:D2:32:E5:A3:0E:C8';
  static const releaseSha256 =
      '9C:5D:9A:AA:D7:A4:1E:39:30:F7:7A:6D:D6:55:2F:A1:C6:AA:44:BA:18:8D:45:A7:5E:FD:27:11:B9:DA:56:7C';

  static String get androidSetupMessage =>
      'Google ဝင်မရပါ။ Google Cloud ထဲက Android OAuth client မှာ '
      'ဤ app ရဲ့ release SHA-1 ကို ထည့်ရန် လိုသည်။\n'
      'Package: $androidPackage\n'
      'SHA-1: $releaseSha1';

  /// Sign in with Google.
  ///
  /// The account picker is shown on EVERY sign-in, not only on
  /// account change: the google_sign_in plugin silently returns the
  /// Google account already signed in on the device, so without
  /// clearing the plugin session first the Gmail account list never
  /// appears, not all device accounts are visible, and the user is
  /// signed straight back into the previous account without being
  /// able to choose. Signing the plugin session out first (plugin
  /// only — the app session/saved accounts are untouched, so
  /// cancelling the picker keeps the current account) makes
  /// signIn() show the full account list again, exactly like the
  /// first sign-in. Picking the same Gmail signs back into that
  /// account; picking an already-registered Gmail logs into the
  /// existing backend account (the backend matches by googleSub,
  /// then by email, and links them — no duplicate account or error).
  ///
  /// [forceAccountPicker] is kept for call-site compatibility; the
  /// picker is now always forced.
  static Future<void> signIn({bool forceAccountPicker = false}) async {
    const serverClientId = String.fromEnvironment(
      'GOOGLE_SERVER_CLIENT_ID',
      defaultValue: webClientId,
    );
    const overrideWebClientId = String.fromEnvironment(
      'GOOGLE_WEB_CLIENT_ID',
      defaultValue: webClientId,
    );
    final effectiveWebClientId = overrideWebClientId.isNotEmpty
        ? overrideWebClientId
        : serverClientId;
    if (serverClientId.isEmpty && effectiveWebClientId.isEmpty) {
      throw ApiException('Google client ID မထည့်ရသေးပါ။');
    }

    try {
      final googleSignIn = GoogleSignIn(
        clientId: kIsWeb ? effectiveWebClientId : null,
        serverClientId: kIsWeb ? null : serverClientId,
        scopes: const ['openid', 'email', 'profile'],
      );
      try {
        await googleSignIn.signOut();
      } catch (_) {
        // No plugin session to clear; signIn() shows the picker anyway.
      }
      final account = await googleSignIn.signIn();
      if (account == null) {
        throw ApiException('Google ဝင်ခြင်းကို ပယ်ဖျက်ခဲ့သည်။');
      }
      final auth = await account.authentication;
      final idToken = auth.idToken;
      final accessToken = auth.accessToken;
      if ((idToken == null || idToken.isEmpty) &&
          (accessToken == null || accessToken.isEmpty)) {
        throw ApiException('Google did not return a sign-in token');
      }
      await ApiClient.instance.loginGoogle(
        idToken: idToken,
        accessToken: accessToken,
      );
      await AppSettings.instance.setAuthProvider('google');
      if (AppSettings.instance.authName.isEmpty &&
          (account.displayName ?? '').isNotEmpty) {
        await AppSettings.instance.setSession(
          token: AppSettings.instance.authToken,
          email: AppSettings.instance.authEmail,
          name: account.displayName ?? '',
          provider: 'google',
        );
      }
    } on ApiException {
      rethrow;
    } on PlatformException catch (exception) {
      if (exception.code == 'sign_in_failed' ||
          exception.message?.contains('10:') == true) {
        throw ApiException(androidSetupMessage);
      }
      throw ApiException(exception.message ?? exception.code);
    } catch (exception) {
      final message = exception.toString().replaceFirst('Exception: ', '');
      if (message.contains('Null check operator used on a null value') ||
          message.contains('ApiException: 10')) {
        throw ApiException(androidSetupMessage);
      }
      throw ApiException(message);
    }
  }

  static Future<void> signOut({bool all = false}) async {
    // Unregister push while the auth token still works, so this
    // device stops receiving the signed-out account's notifications.
    try {
      await ApiClient.instance.unregisterDeviceToken();
    } catch (_) {}
    try {
      await GoogleSignIn(
        serverClientId: kIsWeb ? null : webClientId,
      ).signOut();
    } catch (_) {}
    if (all) {
      await AppSettings.instance.clearAllSessions();
    } else {
      await AppSettings.instance.clearSession(forgetCurrent: true);
    }
  }
}
