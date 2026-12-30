import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/services/app_settings.dart';

SavedAccount account({
  String userId = '',
  String email = '',
  String name = '',
  String token = 'token',
  String avatarUrl = '',
}) => SavedAccount(
  userId: userId,
  email: email,
  name: name,
  token: token,
  avatarUrl: avatarUrl,
);

void main() {
  group('AppSettings.dedupeAccounts', () {
    test('collapses repeats of the same account, keeps distinct ones', () {
      final result = AppSettings.dedupeAccounts([
        account(name: 'Zaw Min Htut', token: 'a1', avatarUrl: 'photo'),
        account(name: 'Zaw Min Htut', token: 'b1'),
        account(name: 'Online boy', token: 'c1', avatarUrl: 'boy'),
        account(name: 'Zaw Min Htut', token: 'a2', avatarUrl: 'photo'),
        account(name: 'Zaw Min Htut', token: 'b2'),
        account(name: 'Online boy', token: 'c2', avatarUrl: 'boy'),
      ]);
      expect(result.map((a) => a.token), ['a1', 'b1', 'c1']);
    });

    test('matches on user id, email (any case) and token', () {
      final result = AppSettings.dedupeAccounts([
        account(userId: '1', email: 'a@example.com', token: 't1'),
        account(userId: '1', token: 't2'),
        account(email: 'A@Example.com', token: 't3'),
        account(userId: '2', email: 'b@example.com', token: 't1'),
        account(userId: '3', email: 'c@example.com', token: 't4'),
      ]);
      expect(result, hasLength(2));
      expect(result.first.token, 't1');
    });

    test('fills empty fields of the kept entry from duplicates', () {
      final result = AppSettings.dedupeAccounts([
        account(userId: '1', name: 'Zaw', token: 'new'),
        account(
          userId: '1',
          email: 'zaw@example.com',
          token: 'old',
          avatarUrl: 'photo',
        ),
      ]);
      expect(result, hasLength(1));
      expect(result.single.email, 'zaw@example.com');
      expect(result.single.avatarUrl, 'photo');
      expect(result.single.token, 'new');
    });

    test('same name with different emails stays separate', () {
      final result = AppSettings.dedupeAccounts([
        account(email: 'one@example.com', name: 'Zaw', token: 't1'),
        account(email: 'two@example.com', name: 'Zaw', token: 't2'),
      ]);
      expect(result, hasLength(2));
    });
  });
}
