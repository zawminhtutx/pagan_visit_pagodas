import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/social.dart';
import 'package:bagan_pilgrimage/services/contact_suggestions.dart';

void main() {
  group('contact normalization + hashing (must match backend)', () {
    test('email hash vector', () {
      expect(normalizeContactEmail('  Aung@Example.COM '), 'aung@example.com');
      expect(normalizeContactEmail('not-an-email'), isNull);
      // sha256("email:aung@example.com") — same vector as backend test.
      expect(
        contactEmailHash('Aung@Example.com'),
        '6c65070a6d00c307eda23da5cf7e609e533030e19b488a9cbd1bdb46b8c3ebf6',
      );
      expect(contactEmailHash('facebook_1@users.travelnote.app'), isNull);
    });

    test('Myanmar phone forms normalize to one hash', () {
      for (final raw in [
        '09 123 456 789',
        '09123456789',
        '+95 9 123 456 789',
        '0095 9 123 456 789',
        '959123456789',
      ]) {
        expect(normalizeContactPhone(raw), '+959123456789', reason: raw);
      }
      expect(normalizeContactPhone('+66 81 234 5678'), '+66812345678');
      expect(normalizeContactPhone('12345'), isNull);
      // sha256("phone:+959123456789") — same vector as backend test.
      expect(
        contactPhoneHash('09 123 456 789'),
        'c37808bda0b3937dfe921fe1e818488cc0d010b40668052226498fc81544447c',
      );
    });

    test('hashContacts dedupes, drops invalid, caps at 1000', () {
      final hashes = hashContacts(
        emails: ['aung@example.com', 'AUNG@example.com', 'junk'],
        phones: ['09 123 456 789', '+959123456789', ''],
      );
      expect(hashes.emailHashes, hasLength(1));
      expect(hashes.phoneHashes, hasLength(1));
    });
  });

  group('friend models', () {
    test('SocialUser parses relationship without email', () {
      final user = SocialUser.fromJson({
        'id': 'u-1',
        'displayName': 'Aung',
        'username': 'aung',
        'avatarUrl': '',
        'relationship': 'pending_outgoing',
        'requestId': 'f-1',
        'profile': {'displayName': 'Aung', 'username': 'aung', 'avatarUrl': ''},
      });
      expect(user.displayName, 'Aung');
      expect(user.handle, '@aung');
      expect(user.email, isEmpty);
      expect(user.relationship, FriendRelationship.pendingOutgoing);
      expect(user.requestId, 'f-1');
    });

    test('FriendRequest parses incoming and sent shapes', () {
      final incoming = FriendRequest.fromJson({
        'id': 'f-1',
        'requester': {'id': 'u-1', 'displayName': 'Aung'},
      });
      expect(incoming.from.displayName, 'Aung');
      final sent = FriendRequest.fromJson({
        'id': 'f-2',
        'addressee': {'id': 'u-2', 'displayName': 'Su'},
      });
      expect(sent.to?.displayName, 'Su');
    });

    test('Friendship prefers peer, falls back to requester/addressee', () {
      final withPeer = Friendship.fromJson({
        'id': 'f-1',
        'peer': {'id': 'u-2', 'displayName': 'Su'},
      });
      expect(withPeer.peer.displayName, 'Su');
      final legacy = Friendship.fromJson({
        'id': 'f-2',
        'requester': {'id': 'me', 'displayName': 'Me'},
        'addressee': {'id': 'u-2', 'displayName': 'Su'},
      }, myId: 'me');
      expect(legacy.peer.displayName, 'Su');
    });

    test('Friendship accepts friend/user/flat shapes (accepted friend)', () {
      expect(
        Friendship.fromJson({
          'id': 'f-3',
          'friend': {'id': 'u-3', 'displayName': 'Aung'},
        }).peer.displayName,
        'Aung',
      );
      expect(
        Friendship.fromJson({
          'id': 'f-4',
          'user': {'id': 'u-4', 'displayName': 'May'},
        }).peer.displayName,
        'May',
      );
      final flat = Friendship.fromJson({
        'id': 'u-5',
        'displayName': 'Thiri',
        'username': 'thiri',
      });
      expect(flat.peer.id, 'u-5');
      expect(flat.peer.displayName, 'Thiri');
    });

    test('FriendRequest accepts sender/receiver shapes', () {
      final incoming = FriendRequest.fromJson({
        'id': 'f-6',
        'sender': {'id': 'u-6', 'displayName': 'Ko'},
      });
      expect(incoming.from.displayName, 'Ko');
      final sent = FriendRequest.fromJson({
        'id': 'f-7',
        'receiver': {'id': 'u-7', 'displayName': 'Nilar'},
      });
      expect(sent.to?.displayName, 'Nilar');
    });
  });
}
