import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/transit.dart';
import 'package:bagan_pilgrimage/widgets/searchable_select_box.dart';

void main() {
  group('searchable country/city select', () {
    const options = [
      SearchableSelectOption(
        value: '',
        label: 'မြို့အားလုံး',
        searchText: 'all cities',
      ),
      SearchableSelectOption(
        value: 'bangkok',
        label: 'ဘန်ကောက်',
        searchText: 'ဘန်ကောက် Bangkok',
      ),
      SearchableSelectOption(
        value: 'prague',
        label: 'ပရက်ဂ်',
        searchText: 'ပရက်ဂ် Prague Praha',
      ),
      SearchableSelectOption(
        value: 'yangon',
        label: 'ရန်ကုန်',
        searchText: 'ရန်ကုန် Yangon',
      ),
    ];

    test('empty query keeps every option for picking', () {
      expect(filterSearchableOptions(options, ''), hasLength(4));
      expect(filterSearchableOptions(options, '  '), hasLength(4));
    });

    test('typing filters by English or Burmese name', () {
      expect(
        filterSearchableOptions(options, 'bang').single.value,
        'bangkok',
      );
      expect(
        filterSearchableOptions(options, 'ပရက်').single.value,
        'prague',
      );
      expect(filterSearchableOptions(options, 'zzz'), isEmpty);
    });
  });

  group('Thailand/Czechia transit entry', () {
    test('Bangkok and Prague resolve from id or English name', () {
      expect(transitEntryCityIdFor('bangkok'), 'bangkok');
      expect(transitEntryCityIdFor('city-bangkok'), 'bangkok');
      expect(transitEntryCityIdFor('x', engName: 'Bangkok'), 'bangkok');
      expect(transitEntryCityIdFor('prague'), 'prague');
      expect(transitEntryCityIdFor('city-prague'), 'prague');
      expect(transitEntryCityIdFor('x', engName: 'Prague'), 'prague');
      expect(transitEntryCityIdFor('chiang-mai'), isNull);
    });
  });
}
