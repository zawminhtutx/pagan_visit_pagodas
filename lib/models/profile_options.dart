/// Select-box options for Edit Profile (အလုပ်အကိုင် / မြို့ /
/// တိုင်း-ပြည်နယ် / နိုင်ငံ).
///
/// Country comes from the server (`GET /countries`, 249 countries) and
/// city from `GET /countries/:id/cities`, so the server knows exactly
/// which country/city a user is from. Occupation and Myanmar
/// state/region are known lists below; Thailand/Czechia regions are
/// included for the countries with catalog cities. Other countries
/// have no region list yet — the region box then only offers the
/// current value / empty, and city still comes from the server list.

const profileOccupations = <String>[
  'ကျောင်းသား / ကျောင်းသူ',
  'ဆရာ / ဆရာမ',
  'အစိုးရဝန်ထမ်း',
  'ကုမ္ပဏီဝန်ထမ်း',
  'စီးပွားရေးလုပ်ငန်းရှင်',
  'ဆိုင်ရှင် / ဈေးရောင်း',
  'လယ်သမား',
  'ဆောက်လုပ်ရေးလုပ်သား',
  'ယာဉ်မောင်း',
  'ဆရာဝန် / သူနာပြု',
  'အင်ဂျင်နီယာ',
  'IT / ပရိုဂရမ်မာ',
  'ဒီဇိုင်နာ / ဓာတ်ပုံဆရာ',
  'ခရီးသွားလုပ်ငန်း / ဧည့်လမ်းညွှန်',
  'ဟိုတယ် / စားသောက်ဆိုင်',
  'အိမ်ရှင်မ',
  'အငြိမ်းစား',
  'အခြား',
];

/// Myanmar states/regions (တိုင်း / ပြည်နယ်) with their main cities.
/// City names match the server catalog names where they exist so a
/// picked city can also resolve to a catalog city id.
const myanmarRegions = <String, List<String>>{
  'ရန်ကုန်တိုင်း': ['ရန်ကုန်', 'သန်လျင်', 'တွံတေး'],
  'မန္တလေးတိုင်း': ['မန္တလေး', 'ပုဂံ', 'ပြင်ဦးလွင်', 'မိတ္ထီလာ', 'ကျောက်ဆည်'],
  'နေပြည်တော်': ['နေပြည်တော်', 'ပျဉ်းမနား'],
  'ပဲခူးတိုင်း': ['ပဲခူး', 'တောင်ငူ', 'ပြည်', 'သာယာဝတီ'],
  'ဧရာဝတီတိုင်း': ['ပုသိမ်', 'ဟင်္သာတ', 'မြောင်းမြ', 'ချောင်းသာ', 'ငွေဆောင်'],
  'စစ်ကိုင်းတိုင်း': ['မုံရွာ', 'စစ်ကိုင်း', 'ရွှေဘို', 'ကလေး'],
  'မကွေးတိုင်း': ['မကွေး', 'ပခုက္ကူ', 'ချောက်', 'ဂန့်ဂေါ'],
  'တနင်္သာရီတိုင်း': ['ထားဝယ်', 'မြိတ်', 'ကော့သောင်း'],
  'ရှမ်းပြည်နယ်': ['တောင်ကြီး', 'အင်းလေး', 'ကလော', 'လားရှိုး', 'ကျိုင်းတုံ', 'တာချီလိတ်'],
  'ကချင်ပြည်နယ်': ['မြစ်ကြီးနား', 'ဗန်းမော်', 'ပူတာအို'],
  'ကယားပြည်နယ်': ['လွိုင်ကော်'],
  'ကရင်ပြည်နယ်': ['ဘားအံ', 'မြဝတီ', 'ကျိုက်ထီးရိုး'],
  'ချင်းပြည်နယ်': ['ဟားခါး', 'ဖလမ်း', 'တီးတိန်'],
  'မွန်ပြည်နယ်': ['မော်လမြိုင်', 'သထုံ', 'ရေး'],
  'ရခိုင်ပြည်နယ်': ['စစ်တွေ', 'မြောက်ဦး', 'ငပလီ', 'သံတွဲ'],
};

const thailandRegions = <String>[
  'Bangkok',
  'Chiang Mai',
  'Chiang Rai',
  'Phuket',
  'Chon Buri',
  'Surat Thani',
  'Khon Kaen',
  'Nakhon Ratchasima',
  'Songkhla',
  'Udon Thani',
  'အခြား',
];

const czechiaRegions = <String>[
  'Prague',
  'Central Bohemian',
  'South Moravian',
  'Moravian-Silesian',
  'Olomouc',
  'Plzeň',
  'Liberec',
  'Hradec Králové',
  'South Bohemian',
  'Pardubice',
  'Zlín',
  'Vysočina',
  'Karlovy Vary',
  'Ústí nad Labem',
  'အခြား',
];

/// Region/state options for a country id; empty when unknown.
List<String> profileRegionsForCountry(String countryId) {
  switch (countryId) {
    case 'myanmar':
      return myanmarRegions.keys.toList();
    case 'thailand':
      return thailandRegions;
    case 'czechia':
      return czechiaRegions;
    default:
      return const [];
  }
}

/// Known cities of a Myanmar region (empty for other countries —
/// their cities come from the server catalog).
List<String> profileCitiesForRegion(String countryId, String region) {
  if (countryId != 'myanmar') return const [];
  return myanmarRegions[region] ?? const [];
}

/// Dropdown items that always include [current] (legacy free-text
/// values) so an old profile never loses its value or crashes the
/// dropdown, plus an empty "not selected" entry.
List<String> profileSelectValues(List<String> options, String current) {
  final values = <String>['', ...options];
  final trimmed = current.trim();
  if (trimmed.isNotEmpty && !values.contains(trimmed)) {
    values.insert(1, trimmed);
  }
  return values;
}
