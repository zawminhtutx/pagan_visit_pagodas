import 'package:flutter_test/flutter_test.dart';
import 'package:bagan_pilgrimage/models/profile_options.dart';
import 'package:bagan_pilgrimage/models/user_profile.dart';

void main() {
  test('Myanmar regions and cities', () {
    expect(profileRegionsForCountry('myanmar').length, 15);
    expect(profileCitiesForRegion('myanmar', 'ရန်ကုန်တိုင်း'), contains('ရန်ကုန်'));
    expect(profileRegionsForCountry('thailand'), isNotEmpty);
    expect(profileRegionsForCountry('france'), isEmpty);
  });
  test('legacy value kept in select values', () {
    expect(profileSelectValues(profileOccupations, 'ပန်းချီဆရာ'),
        contains('ပန်းချီဆရာ'));
    expect(profileSelectValues(profileOccupations, '').first, '');
  });
  test('profile ids round-trip to api body', () {
    const p = UserProfileData(
        country: 'မြန်မာ', countryId: 'myanmar', city: 'ရန်ကုန်', cityId: 'yangon');
    expect(p.toApiBody()['countryId'], 'myanmar');
    expect(UserProfileData.fromJson(p.toJson()).cityId, 'yangon');
  });
}
