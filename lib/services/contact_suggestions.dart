import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_contacts/flutter_contacts.dart';

import 'package:bagan_pilgrimage/models/social.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';

/// Contact-based friend suggestions ("people you may know"), privacy-first:
///
/// 1. Nothing is read until the user taps the contacts button and grants
///    the system contacts permission (read-only).
/// 2. Each contact email/phone is normalized ON-DEVICE (the exact rules
///    the backend uses in `lib/friends.ts`) and hashed with SHA-256.
/// 3. Only the hashes are sent to `POST /friends/contact-matches`. Raw
///    names, emails and phone numbers never leave the phone, and the
///    server stores nothing from the request — contacts who are not app
///    users leave no trace server-side.
/// 4. Matches come back as public profiles (name/username/avatar +
///    relationship). No email/phone is ever shown for another user.
///
/// Normalization must stay in lockstep with the backend; the hash
/// vectors are pinned in test/friends_test.dart on both sides.

String? normalizeContactEmail(String raw) {
  final email = raw.trim().toLowerCase();
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) return null;
  return email;
}

/// E.164-ish "+<country><number>". Myanmar local forms are read as
/// Myanmar: "09 123 456 789" -> "+959123456789". International forms
/// keep their country. Anything unrecognized returns null.
String? normalizeContactPhone(String raw) {
  var value = raw.trim().replaceAll(RegExp(r'[\s\-().]'), '');
  if (value.isEmpty) return null;
  if (value.startsWith('00')) value = '+${value.substring(2)}';
  if (value.startsWith('+')) {
    final digits = value.substring(1);
    return RegExp(r'^\d{7,15}$').hasMatch(digits) ? '+$digits' : null;
  }
  if (!RegExp(r'^\d+$').hasMatch(value)) return null;
  if (value.startsWith('0') && value.length >= 8 && value.length <= 12) {
    return '+95${value.substring(1)}';
  }
  if (value.startsWith('95') && value.length >= 10 && value.length <= 13) {
    return '+$value';
  }
  return null;
}

String? contactEmailHash(String raw) {
  final email = normalizeContactEmail(raw);
  if (email == null || email.endsWith('@users.travelnote.app')) return null;
  return sha256.convert(utf8.encode('email:$email')).toString();
}

String? contactPhoneHash(String raw) {
  final phone = normalizeContactPhone(raw);
  if (phone == null) return null;
  return sha256.convert(utf8.encode('phone:$phone')).toString();
}

/// Hashes for a set of raw identifiers, deduped and capped at the
/// backend's 1000-hash limit (emails first, they match most reliably).
({List<String> emailHashes, List<String> phoneHashes}) hashContacts({
  required Iterable<String> emails,
  required Iterable<String> phones,
}) {
  final emailHashes = emails.map(contactEmailHash).whereType<String>().toSet();
  final phoneHashes = phones.map(contactPhoneHash).whereType<String>().toSet();
  final cappedEmails = emailHashes.take(1000).toList();
  final cappedPhones = phoneHashes.take(1000 - cappedEmails.length).toList();
  return (emailHashes: cappedEmails, phoneHashes: cappedPhones);
}

enum ContactSuggestionsStatus { ok, permissionDenied, noContacts }

class ContactSuggestionsResult {
  const ContactSuggestionsResult(this.status, [this.users = const []]);

  final ContactSuggestionsStatus status;
  final List<SocialUser> users;
}

abstract final class ContactSuggestions {
  /// Ask for read-only contacts permission, hash on-device, and fetch
  /// matching app users. Call only from an explicit user action.
  static Future<ContactSuggestionsResult> load() async {
    final status = await FlutterContacts.permissions.request(
      PermissionType.read,
    );
    if (status != PermissionStatus.granted &&
        status != PermissionStatus.limited) {
      return const ContactSuggestionsResult(
        ContactSuggestionsStatus.permissionDenied,
      );
    }
    final contacts = await FlutterContacts.getAll(
      properties: {ContactProperty.phone, ContactProperty.email},
    );
    final hashes = hashContacts(
      emails: contacts.expand((c) => c.emails.map((e) => e.address)),
      phones: contacts.expand((c) => c.phones.map((p) => p.number)),
    );
    if (hashes.emailHashes.isEmpty && hashes.phoneHashes.isEmpty) {
      return const ContactSuggestionsResult(
        ContactSuggestionsStatus.noContacts,
      );
    }
    final users = await ApiClient.instance.contactMatches(
      emailHashes: hashes.emailHashes,
      phoneHashes: hashes.phoneHashes,
    );
    return ContactSuggestionsResult(ContactSuggestionsStatus.ok, users);
  }
}
