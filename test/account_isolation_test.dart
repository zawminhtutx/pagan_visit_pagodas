import 'dart:convert';

import 'package:bagan_pilgrimage/models/user_profile.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Regression tests for: signing up with a different email showed the
/// profile of the already-signed-up account. The backend always created
/// a fresh user/token; the leak was on-device: one shared local data
/// file/profile photo for every account, plus a session that could keep
/// the previous account's user id.
String _tokenFor(String userId) {
  String part(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${part({'alg': 'none'})}.${part({'sub': userId})}.signature';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.instance.load();
  });

  test('new sign-up session does not keep the previous user id', () async {
    final settings = AppSettings.instance;
    await settings.setSession(
      token: _tokenFor('user-a'),
      email: 'a@example.com',
      name: 'Account A',
      userId: 'user-a',
      provider: 'google',
      avatarUrl: 'file:/photos/profile_avatar_user-a.jpg',
    );
    expect(settings.authUserId, 'user-a');

    // Sign up as a different email. Even if the caller passes no userId,
    // the session must belong to the new account, not account A.
    await settings.setSession(
      token: _tokenFor('user-b'),
      email: 'b@example.com',
      name: '',
      provider: 'email',
    );
    expect(settings.authEmail, 'b@example.com');
    expect(settings.authUserId, 'user-b');
    expect(settings.authName, isEmpty);

    // The saved-account list keeps both, and B did not inherit A's photo.
    final saved = {
      for (final account in settings.savedAccounts) account.email: account,
    };
    expect(saved['a@example.com']?.avatarUrl, contains('user-a'));
    expect(saved['b@example.com']?.avatarUrl, isEmpty);
    expect(settings.otherAccounts.map((account) => account.email), [
      'a@example.com',
    ]);
  });

  test('refreshing the same session keeps user id and provider', () async {
    final settings = AppSettings.instance;
    final token = _tokenFor('user-a');
    await settings.setSession(
      token: token,
      email: 'a@example.com',
      name: 'Account A',
      userId: 'user-a',
      provider: 'google',
    );
    // loadProfile()/saveProfile() refresh only the display name.
    await settings.setSession(
      token: token,
      email: 'a@example.com',
      name: 'Renamed A',
    );
    expect(settings.authUserId, 'user-a');
    expect(settings.authProvider, 'google');
    expect(settings.authName, 'Renamed A');
  });

  test('signing in again with same/existing Gmail switches back, no duplicate', () async {
    final settings = AppSettings.instance;
    // Account A signs in with Gmail, then account B is added.
    await settings.setSession(
      token: _tokenFor('user-a'),
      email: 'a@example.com',
      name: 'Account A',
      userId: 'user-a',
      provider: 'google',
    );
    await settings.setSession(
      token: _tokenFor('user-b'),
      email: 'b@example.com',
      name: 'Account B',
      userId: 'user-b',
      provider: 'google',
    );
    expect(settings.authEmail, 'b@example.com');

    // Account change -> Gmail picker -> picks the same/existing Gmail A.
    // The backend returns the existing user A (fresh token); the app
    // must switch back to A and keep exactly one saved entry per Gmail.
    await settings.setSession(
      token: '${_tokenFor('user-a')}-fresh',
      email: 'a@example.com',
      name: 'Account A',
      userId: 'user-a',
      provider: 'google',
    );
    expect(settings.authEmail, 'a@example.com');
    expect(settings.authUserId, 'user-a');
    expect(
      settings.savedAccounts.map((account) => account.email).toList()..sort(),
      ['a@example.com', 'b@example.com'],
    );
    expect(settings.otherAccounts.map((account) => account.email), [
      'b@example.com',
    ]);
  });

  test('local journey/profile data file is per account', () {
    expect(
      JourneyStore.dataFileNameFor('user-a'),
      isNot(JourneyStore.dataFileNameFor('user-b')),
    );
    expect(
      JourneyStore.dataFileNameFor(''),
      isNot(JourneyStore.dataFileNameFor('user-a')),
    );
    // Ids are sanitized so they can never escape the documents folder.
    expect(JourneyStore.dataFileNameFor('../user-a'), isNot(contains('/')));
  });

  test('guest data is claimed only when guest wrote it last', () {
    // Another account wrote local data last: a new sign-up must not
    // claim it (that was the wrong-profile bug).
    expect(
      JourneyStore.shouldClaimGuestData(
        lastWriterOwnerId: 'user-a',
        guestFileExists: true,
        userFileExists: false,
      ),
      isFalse,
    );
    // Guest use wrote it last: signing up keeps the offline data.
    expect(
      JourneyStore.shouldClaimGuestData(
        lastWriterOwnerId: '',
        guestFileExists: true,
        userFileExists: false,
      ),
      isTrue,
    );
    // Never recorded (pre-fix install) or the account already has data:
    // never claim.
    expect(
      JourneyStore.shouldClaimGuestData(
        lastWriterOwnerId: null,
        guestFileExists: true,
        userFileExists: false,
      ),
      isFalse,
    );
    expect(
      JourneyStore.shouldClaimGuestData(
        lastWriterOwnerId: '',
        guestFileExists: true,
        userFileExists: true,
      ),
      isFalse,
    );
  });

  test('empty server profile does not inherit cached photo', () {
    const local = UserProfileData(
      displayName: 'Account A',
      username: 'account_a',
      avatarUrl: 'file:/photos/profile_avatar.jpg',
      coverUrl: 'file:/photos/profile_cover.jpg',
    );
    // Brand-new account B: server profile is empty.
    final merged = SocialService.mergeRemoteProfile(
      local: local,
      remote: const UserProfileData.empty(),
    );
    expect(merged.displayName, isEmpty);
    expect(merged.username, isEmpty);
    expect(merged.avatarUrl, isEmpty);
    expect(merged.coverUrl, isEmpty);
  });

  test('established server profile wins over cached fields', () {
    const local = UserProfileData(
      displayName: 'Old Name',
      avatarUrl: 'https://example.com/old.jpg',
    );
    const remote = UserProfileData(
      displayName: 'Account B',
      username: 'account_b',
      avatarUrl: 'https://example.com/b.jpg',
    );
    final merged = SocialService.mergeRemoteProfile(
      local: local,
      remote: remote,
    );
    expect(merged.displayName, 'Account B');
    expect(merged.avatarUrl, 'https://example.com/b.jpg');
  });

  test('name-only server profile does not inherit previous photos', () {
    // Google sign-up/switch: server profile has a display name but no
    // photos yet, so it is not "empty". The cached local files are the
    // previous account's (legacy shared names) and must not carry over.
    const local = UserProfileData(
      displayName: 'Account A',
      avatarUrl: 'file:/photos/profile_avatar.jpg',
      coverUrl: 'file:/photos/profile_cover_user-a.jpg',
    );
    const remote = UserProfileData(displayName: 'Account B');
    final merged = SocialService.mergeRemoteProfile(
      local: local,
      remote: remote,
      userId: 'user-b',
    );
    expect(merged.displayName, 'Account B');
    expect(merged.avatarUrl, isEmpty);
    expect(merged.coverUrl, isEmpty);
  });

  test('server photos win over stale local photo files on switch', () {
    const local = UserProfileData(
      displayName: 'Account A',
      avatarUrl: 'file:/photos/profile_avatar_user-b.jpg',
      coverUrl: 'file:/photos/profile_cover_user-b.jpg',
    );
    const remote = UserProfileData(
      displayName: 'Account B',
      avatarUrl: 'data:image/jpeg;base64,BBBB',
      coverUrl: 'https://example.com/b-cover.jpg',
    );
    final merged = SocialService.mergeRemoteProfile(
      local: local,
      remote: remote,
      userId: 'user-b',
    );
    expect(merged.avatarUrl, 'data:image/jpeg;base64,BBBB');
    expect(merged.coverUrl, 'https://example.com/b-cover.jpg');
  });

  test('own locally picked photo kept only when server has none', () {
    const local = UserProfileData(
      avatarUrl: 'file:/photos/profile_avatar_user-b.jpg',
    );
    final merged = SocialService.mergeRemoteProfile(
      local: local,
      remote: const UserProfileData(displayName: 'Account B'),
      userId: 'user-b',
    );
    // File does not exist in the test environment, so preferLocalFile
    // falls back to empty rather than a broken path.
    expect(merged.avatarUrl, isEmpty);
    expect(
      ProfilePhoto.isOwnedBy(
        'file:/photos/profile_avatar_user-b.jpg',
        'user-b',
        cover: false,
      ),
      isTrue,
    );
    expect(
      ProfilePhoto.isOwnedBy(
        'file:/photos/profile_avatar_user-a.jpg',
        'user-b',
        cover: false,
      ),
      isFalse,
    );
    expect(
      ProfilePhoto.isOwnedBy(
        'file:/photos/profile_avatar.jpg',
        'user-b',
        cover: false,
      ),
      isFalse,
    );
  });

  test('accountKey falls back to email, never shared guest bucket', () async {
    final settings = AppSettings.instance;
    await settings.setSession(
      token: 'opaque-token-a',
      email: 'A@Example.com',
      name: 'Account A',
    );
    expect(settings.authUserId, isEmpty);
    expect(settings.accountKey, 'a@example.com');
    await settings.setSession(
      token: 'opaque-token-b',
      email: 'b@example.com',
      name: 'Account B',
    );
    expect(settings.accountKey, 'b@example.com');
    expect(
      JourneyStore.dataFileNameFor(settings.accountKey),
      isNot(JourneyStore.dataFileNameFor('a@example.com')),
    );
  });

  test('profile photos are stored per account', () {
    expect(
      ProfilePhoto.avatarFileNameFor('user-a'),
      isNot(ProfilePhoto.avatarFileNameFor('user-b')),
    );
    expect(
      ProfilePhoto.coverFileNameFor('user-a'),
      isNot(ProfilePhoto.coverFileNameFor('user-b')),
    );
    expect(ProfilePhoto.avatarFileNameFor(''), contains('guest'));
  });
}
