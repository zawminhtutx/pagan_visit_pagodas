import 'package:flutter/material.dart';

enum PlaceGroup {
  worship('ဘာသာရေးနှင့် ယဉ်ကျေးမှု'),
  food('အစားအသောက်'),
  lodging('တည်းခိုရန်'),
  shopping('ဈေးဝယ်'),
  recreation('အပန်းဖြေနှင့် အားကစား'),
  transport('သွားလာရေး'),
  health('ကျန်းမာရေး'),
  services('ဝန်ဆောင်မှု'),
  public('အများပြည်သူ');

  const PlaceGroup(this.label);
  final String label;
}

enum PlaceKind {
  pagoda(
    'pagoda',
    'ဘုရား',
    Icons.temple_buddhist,
    Color(0xff9b3c20),
    PlaceGroup.worship,
  ),
  monastery(
    'monastery',
    'ကျောင်းတိုက်',
    Icons.home_work,
    Color(0xff8d6e63),
    PlaceGroup.worship,
  ),
  church(
    'church',
    'ဘုရားရှိခိုးကျောင်း',
    Icons.church,
    Color(0xff5d4037),
    PlaceGroup.worship,
  ),
  mosque(
    'mosque',
    'ဗလီ',
    Icons.mosque,
    Color(0xff6d4c41),
    PlaceGroup.worship,
  ),
  museum(
    'museum',
    'ပြတိုက်',
    Icons.museum,
    Color(0xffef6c00),
    PlaceGroup.worship,
  ),
  stupa(
    'stupa',
    'စေတီ',
    Icons.temple_buddhist,
    Color(0xffa0522d),
    PlaceGroup.worship,
  ),
  historical(
    'historical',
    'သမိုင်းဝင်နေရာ',
    Icons.account_balance,
    Color(0xff6d4c41),
    PlaceGroup.worship,
  ),
  castle(
    'castle',
    'ရဲတိုက်',
    Icons.castle,
    Color(0xff546e7a),
    PlaceGroup.worship,
  ),
  palace(
    'palace',
    'နန်းတော်',
    Icons.castle,
    Color(0xff8e24aa),
    PlaceGroup.worship,
  ),
  restaurant(
    'restaurant',
    'စားသောက်ဆိုင်',
    Icons.restaurant,
    Color(0xffea4335),
    PlaceGroup.food,
  ),
  coffee(
    'coffee',
    'ကော်ဖီဆိုင်',
    Icons.local_cafe,
    Color(0xff795548),
    PlaceGroup.food,
  ),
  teaShop(
    'teaShop',
    'လက်ဖက်ရည်ဆိုင်',
    Icons.emoji_food_beverage,
    Color(0xff6d4c41),
    PlaceGroup.food,
  ),
  streetFood(
    'streetFood',
    'လမ်းဘေးအစားအစာ',
    Icons.fastfood,
    Color(0xffe65100),
    PlaceGroup.food,
  ),
  bakery(
    'bakery',
    'မုန့်ဆိုင်',
    Icons.bakery_dining,
    Color(0xffd84315),
    PlaceGroup.food,
  ),
  bar(
    'bar',
    'ဘား',
    Icons.local_bar,
    Color(0xffc2185b),
    PlaceGroup.food,
  ),
  iceCream(
    'iceCream',
    'ရေခဲမုန့်',
    Icons.icecream,
    Color(0xffec407a),
    PlaceGroup.food,
  ),
  hotel(
    'hotel',
    'ဟိုတယ်',
    Icons.hotel,
    Color(0xff1a73e8),
    PlaceGroup.lodging,
  ),
  guesthouse(
    'guesthouse',
    'ဧည့်ရိပ်သာ',
    Icons.house,
    Color(0xff1565c0),
    PlaceGroup.lodging,
  ),
  campground(
    'campground',
    'စခန်းချရန်',
    Icons.night_shelter,
    Color(0xff2e7d32),
    PlaceGroup.lodging,
  ),
  shop(
    'shop',
    'ဆိုင်',
    Icons.storefront,
    Color(0xffa142f4),
    PlaceGroup.shopping,
  ),
  market(
    'market',
    'ဈေး',
    Icons.store,
    Color(0xff8e24aa),
    PlaceGroup.shopping,
  ),
  supermarket(
    'supermarket',
    'စူပါမားကတ်',
    Icons.local_grocery_store,
    Color(0xff7b1fa2),
    PlaceGroup.shopping,
  ),
  convenience(
    'convenience',
    'အဆင်ပြေဆိုင်',
    Icons.local_convenience_store,
    Color(0xff6a1b9a),
    PlaceGroup.shopping,
  ),
  mall(
    'mall',
    'ဈေးဝယ်စင်တာ',
    Icons.local_mall,
    Color(0xff9c27b0),
    PlaceGroup.shopping,
  ),
  souvenir(
    'souvenir',
    'အမှတ်တရဆိုင်',
    Icons.card_giftcard,
    Color(0xffab47bc),
    PlaceGroup.shopping,
  ),
  clothing(
    'clothing',
    'အဝတ်အထည်',
    Icons.checkroom,
    Color(0xff8e24aa),
    PlaceGroup.shopping,
  ),
  park(
    'park',
    'ပန်းခြံ',
    Icons.park,
    Color(0xff34a853),
    PlaceGroup.recreation,
  ),
  beach(
    'beach',
    'ကမ်းခြေ',
    Icons.beach_access,
    Color(0xff039be5),
    PlaceGroup.recreation,
  ),
  nature(
    'nature',
    'သဘာဝနေရာ',
    Icons.nature,
    Color(0xff2e7d32),
    PlaceGroup.recreation,
  ),
  island(
    'island',
    'ကျွန်း',
    Icons.waves,
    Color(0xff00838f),
    PlaceGroup.recreation,
  ),
  playground(
    'playground',
    'ကစားကွင်း',
    Icons.sports_soccer,
    Color(0xff2e7d32),
    PlaceGroup.recreation,
  ),
  stadium(
    'stadium',
    'အားကစားကွင်း',
    Icons.stadium,
    Color(0xff1b5e20),
    PlaceGroup.recreation,
  ),
  gym(
    'gym',
    'ကြံ့ခိုင်ရေး',
    Icons.fitness_center,
    Color(0xff43a047),
    PlaceGroup.recreation,
  ),
  viewpoint(
    'viewpoint',
    'ရှုခင်း',
    Icons.photo_camera,
    Color(0xff00838f),
    PlaceGroup.recreation,
  ),
  cinema(
    'cinema',
    'ရုပ်ရှင်ရုံ',
    Icons.movie,
    Color(0xff6a1b9a),
    PlaceGroup.recreation,
  ),
  spa(
    'spa',
    'စပါ',
    Icons.spa,
    Color(0xff00897b),
    PlaceGroup.recreation,
  ),
  busStop(
    'busStop',
    'ဘတ်စကားမှတ်တိုင်',
    Icons.directions_bus,
    Color(0xff5f6368),
    PlaceGroup.transport,
  ),
  taxi(
    'taxi',
    'တက္ကစီ',
    Icons.local_taxi,
    Color(0xfff9a825),
    PlaceGroup.transport,
  ),
  parking(
    'parking',
    'ကားရပ်နားရန်',
    Icons.local_parking,
    Color(0xff1a73e8),
    PlaceGroup.transport,
  ),
  gasStation(
    'gasStation',
    'ဆီဆိုင်',
    Icons.local_gas_station,
    Color(0xfff9ab00),
    PlaceGroup.transport,
  ),
  boat(
    'boat',
    'လှေဆိပ်',
    Icons.directions_boat,
    Color(0xff0277bd),
    PlaceGroup.transport,
  ),
  airport(
    'airport',
    'လေဆိပ်',
    Icons.local_airport,
    Color(0xff546e7a),
    PlaceGroup.transport,
  ),
  hospital(
    'hospital',
    'ဆေးရုံ',
    Icons.local_hospital,
    Color(0xffd93025),
    PlaceGroup.health,
  ),
  clinic(
    'clinic',
    'ဆေးခန်း',
    Icons.medical_services,
    Color(0xffe53935),
    PlaceGroup.health,
  ),
  pharmacy(
    'pharmacy',
    'ဆေးဆိုင်',
    Icons.local_pharmacy,
    Color(0xffc62828),
    PlaceGroup.health,
  ),
  bank(
    'bank',
    'ဘဏ်',
    Icons.account_balance,
    Color(0xff3949ab),
    PlaceGroup.services,
  ),
  atm(
    'atm',
    'ATM',
    Icons.atm,
    Color(0xff5c6bc0),
    PlaceGroup.services,
  ),
  police(
    'police',
    'ရဲစခန်း',
    Icons.local_police,
    Color(0xff1a237e),
    PlaceGroup.services,
  ),
  postOffice(
    'postOffice',
    'စာပို့ရုံး',
    Icons.local_post_office,
    Color(0xff6d4c41),
    PlaceGroup.services,
  ),
  salon(
    'salon',
    'အလှပြင်ဆိုင်',
    Icons.content_cut,
    Color(0xffec407a),
    PlaceGroup.services,
  ),
  laundry(
    'laundry',
    'အဝတ်လျှော်',
    Icons.local_laundry_service,
    Color(0xff26a69a),
    PlaceGroup.services,
  ),
  school(
    'school',
    'ကျောင်း',
    Icons.school,
    Color(0xff1565c0),
    PlaceGroup.services,
  ),
  toilet(
    'toilet',
    'သန့်စင်ခန်း',
    Icons.wc,
    Color(0xff00838f),
    PlaceGroup.public,
  ),
  drinkingWater(
    'drinkingWater',
    'ရေသောက်ရန်',
    Icons.water_drop,
    Color(0xff0288d1),
    PlaceGroup.public,
  ),
  information(
    'information',
    'ခရီးသွားအချက်အလက်',
    Icons.info,
    Color(0xff1976d2),
    PlaceGroup.public,
  ),
  other(
    'other',
    'အခြား',
    Icons.place,
    Color(0xff607d8b),
    PlaceGroup.public,
  );

  const PlaceKind(this.id, this.label, this.icon, this.color, this.group);

  final String id;
  final String label;
  final IconData icon;
  final Color color;
  final PlaceGroup group;

  /// Kinds the app exists to share: temples, food, views, play.
  static const spotlight = [
    pagoda,
    restaurant,
    viewpoint,
    playground,
  ];

  /// Kind strings older datasets / admin free-text / other surfaces
  /// used for a canonical kind above. Keys are normalized (lowercase,
  /// no spaces, `-` or `_`), like the lookup in [fromId].
  static const _aliases = <String, PlaceKind>{
    // Recommended datasets before 2026-12-30: temple/statue rows and
    // the admin default "place" all used to render as pagoda.
    'temple': pagoda,
    'wat': pagoda,
    'statue': pagoda,
    'place': other,
    'landmark': historical,
    'historic': historical,
    'ruins': historical,
    'ancientcity': historical,
    'bridge': historical,
    'chateau': castle,
    'garden': park,
    'gardens': park,
    'lake': nature,
    'mountain': nature,
    'cave': nature,
    'waterfall': nature,
    'river': nature,
    'hill': viewpoint,
    'tower': viewpoint,
    'hotspring': spa,
    'hotsprings': spa,
    // Generic / business-listing categories (SHOP, RESORT, KTV, ...).
    'shopping': shop,
    'food': restaurant,
    'cafe': coffee,
    'resort': hotel,
    'ktv': bar,
  };

  /// Resolves a served/stored kind id. Unknown, empty and null ids
  /// are [other] — never pagoda: a market, beach or bridge whose
  /// kind string this build does not know must not claim to be a
  /// pagoda (the 2026-12-30 recommended-places bug, where 129 of
  /// 212 places fell through to pagoda).
  static PlaceKind fromId(String? id) {
    final normalized = (id ?? '')
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[\s_-]+'), '');
    if (normalized.isEmpty) return PlaceKind.other;
    for (final kind in PlaceKind.values) {
      if (kind.id.toLowerCase() == normalized) return kind;
    }
    return _aliases[normalized] ?? PlaceKind.other;
  }

  static List<PlaceKind> matching(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return PlaceKind.values;
    return [
      for (final kind in PlaceKind.values)
        if (kind.label.toLowerCase().contains(normalized) ||
            kind.id.toLowerCase().contains(normalized) ||
            kind.group.label.toLowerCase().contains(normalized))
          kind,
    ];
  }
}
