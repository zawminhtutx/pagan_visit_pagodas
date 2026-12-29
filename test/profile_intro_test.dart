import 'package:flutter_test/flutter_test.dart';
import 'package:bagan_pilgrimage/models/user_profile.dart';

void main() {
  test('introItems lists filled fields in order, compact labels', () {
    const profile = UserProfileData(
      occupation: ' Developer ',
      city: 'Mandalay',
      region: 'Mandalay Region',
      country: 'Myanmar',
      gender: 'male',
    );
    expect(profile.introItems, [
      (kind: 'occupation', text: 'Developer'),
      (kind: 'city', text: 'Mandalay တွင် နေသည်'),
      (kind: 'from', text: 'Mandalay Region, Myanmar မှ'),
      (kind: 'gender', text: 'ကျား'),
    ]);
  });

  test('introItems skips empty/blank fields', () {
    const profile = UserProfileData(city: '  ', country: 'Myanmar');
    expect(profile.introItems, [(kind: 'from', text: 'Myanmar မှ')]);
    expect(const UserProfileData.empty().introItems, isEmpty);
  });
}
