import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/account_settings.dart';

void main() {
  test('parses flat and nested settings, defaults when absent', () {
    final flat = AccountSettingsData.fromJson({
      'defaultPostVisibility': 'FRIENDS',
      'friendRequestPolicy': 'NOBODY',
      'liveLocationSharing': false,
      'notifyLikes': false,
    });
    expect(flat.defaultPostVisibility, 'FRIENDS');
    expect(flat.friendRequestPolicy, 'NOBODY');
    expect(flat.liveLocationSharing, isFalse);
    expect(flat.notifyLikes, isFalse);
    expect(flat.notifyComments, isTrue);

    final nested = AccountSettingsData.fromJson({
      'settings': {'default_visibility': 'private'},
    });
    // Unknown key spelling is ignored; known snake key parses.
    expect(
      AccountSettingsData.fromJson({
        'settings': {'default_post_visibility': 'private'},
      }).defaultPostVisibility,
      'PRIVATE',
    );
    expect(nested.defaultPostVisibility, 'PUBLIC');
    expect(const AccountSettingsData().toJson()['friendRequestPolicy'], 'EVERYONE');
  });

  test('privacy visibility controls parse and round-trip', () {
    final data = AccountSettingsData.fromJson({
      'isPrivate': true,
      'discoverableByContacts': false,
      'locationSharingEnabled': false,
    });
    expect(data.isPrivate, isTrue);
    expect(data.discoverableByContacts, isFalse);
    expect(data.liveLocationSharing, isFalse);
    expect(data.copyWith(isPrivate: false).toJson()['isPrivate'], isFalse);
    // Defaults: discoverable, not private (user can opt in to private).
    expect(const AccountSettingsData().isPrivate, isFalse);
    expect(const AccountSettingsData().discoverableByContacts, isTrue);
  });
}
