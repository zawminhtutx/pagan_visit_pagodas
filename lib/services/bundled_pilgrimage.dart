import 'package:bagan_pilgrimage/models/country_catalog.dart';
import 'package:bagan_pilgrimage/models/recommended_place.dart';
import 'package:bagan_pilgrimage/models/trip_city.dart';

/// Bundled India + Nepal Buddhist pilgrimage fallback.
///
/// Server-first still wins: [mergeBundledPilgrimageCities] /
/// [mergeBundledPilgrimagePlaces] only add a bundled row when the
/// downloaded (or cached) dataset has no row with the same id or the
/// same English name in the same country, so once the backend dataset
/// carries India/Nepal its rows (and photoUrls) replace these without
/// duplicates. Until then — old backend, offline, no cache — Explore,
/// Map pins and the custom-trip picker still show the pilgrimage
/// cities/places. Photos are Wikimedia Commons files served through
/// Special:FilePath thumbnails. Bundled rows carry one cover photo
/// each; the drawer gallery derives it (with Wikimedia Commons
/// credit) and the backend `photos` array replaces it with the
/// full credited gallery once the dataset is downloaded.

final bundledPilgrimageCities = <RecommendedCity>[
  RecommendedCity(id: 'city-lumbini', mmName: 'လုမ္ဗိနီ', engName: 'Lumbini', regionMmName: 'လုမ္ဗိနီပြည်နယ်', regionEngName: 'Lumbini Province', latitude: 27.4696, longitude: 83.2756, placeCount: 3, source: 'bundled-pilgrimage', catalogCityId: 'lumbini', countryId: 'nepal'),
  RecommendedCity(id: 'city-kapilavastu', mmName: 'ကပိလဝတ်', engName: 'Kapilavastu', regionMmName: 'လုမ္ဗိနီပြည်နယ်', regionEngName: 'Lumbini Province', latitude: 27.575, longitude: 83.054, placeCount: 2, source: 'bundled-pilgrimage', catalogCityId: 'kapilavastu', countryId: 'nepal'),
  RecommendedCity(id: 'city-kathmandu', mmName: 'ခတ္တမန္ဒူ', engName: 'Kathmandu', regionMmName: 'ဘာဂမာတီ', regionEngName: 'Bagmati', latitude: 27.7172, longitude: 85.324, placeCount: 3, source: 'bundled-pilgrimage', catalogCityId: 'kathmandu', countryId: 'nepal'),
  RecommendedCity(id: 'city-bodh-gaya', mmName: 'ဗောဓိဂယာ', engName: 'Bodh Gaya', regionMmName: 'ဘီဟာ', regionEngName: 'Bihar', latitude: 24.6961, longitude: 84.9914, placeCount: 3, source: 'bundled-pilgrimage', catalogCityId: 'bodh-gaya', countryId: 'india'),
  RecommendedCity(id: 'city-rajgir', mmName: 'ရာဇဂြိုဟ်', engName: 'Rajgir', regionMmName: 'ဘီဟာ', regionEngName: 'Bihar', latitude: 25.028, longitude: 85.42, placeCount: 3, source: 'bundled-pilgrimage', catalogCityId: 'rajgir', countryId: 'india'),
  RecommendedCity(id: 'city-nalanda', mmName: 'နာလန္ဒာ', engName: 'Nalanda', regionMmName: 'ဘီဟာ', regionEngName: 'Bihar', latitude: 25.1358, longitude: 85.4437, placeCount: 2, source: 'bundled-pilgrimage', catalogCityId: 'nalanda', countryId: 'india'),
  RecommendedCity(id: 'city-varanasi', mmName: 'ဗာရာဏသီ (မိဂဒါဝုန်)', engName: 'Varanasi (Sarnath)', regionMmName: 'ဥတ္တရပရာဒေ့ရှ်', regionEngName: 'Uttar Pradesh', latitude: 25.3809, longitude: 83.0246, placeCount: 3, source: 'bundled-pilgrimage', catalogCityId: 'varanasi', countryId: 'india'),
  RecommendedCity(id: 'city-kushinagar', mmName: 'ကုသိနာရုံ', engName: 'Kushinagar', regionMmName: 'ဥတ္တရပရာဒေ့ရှ်', regionEngName: 'Uttar Pradesh', latitude: 26.7397, longitude: 83.8889, placeCount: 2, source: 'bundled-pilgrimage', catalogCityId: 'kushinagar', countryId: 'india'),
  RecommendedCity(id: 'city-vaishali', mmName: 'ဝေသာလီ', engName: 'Vaishali', regionMmName: 'ဘီဟာ', regionEngName: 'Bihar', latitude: 25.987, longitude: 85.128, placeCount: 3, source: 'bundled-pilgrimage', catalogCityId: 'vaishali', countryId: 'india'),
  RecommendedCity(id: 'city-sankassa', mmName: 'သင်္ကဿ', engName: 'Sankassa', regionMmName: 'ဥတ္တရပရာဒေ့ရှ်', regionEngName: 'Uttar Pradesh', latitude: 27.333, longitude: 79.283, placeCount: 2, source: 'bundled-pilgrimage', catalogCityId: 'sankassa', countryId: 'india'),
  RecommendedCity(id: 'city-sravasti', mmName: 'သာဝတ္ထိ', engName: 'Sravasti', regionMmName: 'ဥတ္တရပရာဒေ့ရှ်', regionEngName: 'Uttar Pradesh', latitude: 27.5167, longitude: 82.05, placeCount: 3, source: 'bundled-pilgrimage', catalogCityId: 'sravasti', countryId: 'india'),
];

final bundledPilgrimagePlaces = <RecommendedPlace>[
  RecommendedPlace(id: 'lumbini-maya-devi-temple', cityId: 'city-lumbini', mmName: 'မာယာဒေဝီ ဘုရားကျောင်း', engName: 'Maya Devi Temple', latitude: 27.4696, longitude: 83.2756, whyVisit: 'သိဒ္ဓတ္ထမင်းသား ဖွားမြင်တော်မူရာနေရာ။', whyVisitEn: 'Birthplace of Prince Siddhartha.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'lumbini', countryId: 'nepal', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Lumbini%20Maya%20Devi%20Temple%202.jpg?width=800'),
  RecommendedPlace(id: 'lumbini-ashoka-pillar', cityId: 'city-lumbini', mmName: 'အာသောကကျောက်တိုင် (လုမ္ဗိနီ)', engName: 'Ashoka Pillar, Lumbini', latitude: 27.47, longitude: 83.276, whyVisit: 'အာသောကမင်းကြီး စိုက်ထူခဲ့သော ကျောက်တိုင်။', whyVisitEn: 'Pillar erected by Emperor Ashoka.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'lumbini', countryId: 'nepal', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Lumbini%20Maya%20Devi%20Temple%202.jpg?width=800'),
  RecommendedPlace(id: 'lumbini-world-peace-pagoda', cityId: 'city-lumbini', mmName: 'ကမ္ဘာ့ငြိမ်းချမ်းရေး စေတီ (လုမ္ဗိနီ)', engName: 'World Peace Pagoda, Lumbini', latitude: 27.498, longitude: 83.273, whyVisit: 'လုမ္ဗိနီ ဥယျာဉ်အတွင်းရှိ ငြိမ်းချမ်းရေးစေတီ။', whyVisitEn: 'Peace pagoda in the Lumbini monastic zone.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'lumbini', countryId: 'nepal', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Lumbini%20Maya%20Devi%20Temple%202.jpg?width=800'),
  RecommendedPlace(id: 'kapilavastu-tilaurakot', cityId: 'city-kapilavastu', mmName: 'တိလောရကော့ (ကပိလဝတ် နန်းတော်ဟောင်း)', engName: 'Tilaurakot (ancient Kapilavastu)', latitude: 27.575, longitude: 83.054, whyVisit: 'သိဒ္ဓတ္ထမင်းသား ၂၉ နှစ်တိုင် နေထိုင်ခဲ့ရာ ကပိလဝတ်မြို့ဟောင်း။', whyVisitEn: 'Ancient Kapilavastu, where Siddhartha lived until age 29.', kind: 'museum', source: 'bundled-pilgrimage', catalogCityId: 'kapilavastu', countryId: 'nepal', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Kapilavastu.jpg?width=800'),
  RecommendedPlace(id: 'kapilavastu-kudan', cityId: 'city-kapilavastu', mmName: 'ကုဒါန် (နိဂြောဓာရုံ)', engName: 'Kudan (Nigrodharama)', latitude: 27.548, longitude: 83.038, whyVisit: 'ဘုရားရှင် ကပိလဝတ်သို့ ပြန်ကြွစဉ် သီတင်းသုံးရာနေရာ။', whyVisitEn: 'Where the Buddha stayed on returning to Kapilavastu.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'kapilavastu', countryId: 'nepal', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Kapilavastu.jpg?width=800'),
  RecommendedPlace(id: 'kathmandu-swayambhunath', cityId: 'city-kathmandu', mmName: 'ဆွာယမ္ဘူနာထ စေတီ', engName: 'Swayambhunath Stupa', latitude: 27.7149, longitude: 85.2904, whyVisit: 'ခတ္တမန္ဒူ တောင်ကုန်းပေါ်ရှိ ရှေးဟောင်းစေတီ။', whyVisitEn: 'Ancient stupa on a hill west of Kathmandu.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'kathmandu', countryId: 'nepal', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Swayambhunath%20Stupa%202%2C%20Kathmandu%2C%20Nepal.jpg?width=800'),
  RecommendedPlace(id: 'kathmandu-boudhanath', cityId: 'city-kathmandu', mmName: 'ဗောဓနာထ စေတီ', engName: 'Boudhanath Stupa', latitude: 27.7215, longitude: 85.362, whyVisit: 'နီပေါ၏ အကြီးဆုံး စေတီများအနက် တစ်ဆူ။', whyVisitEn: 'One of the largest stupas in Nepal.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'kathmandu', countryId: 'nepal', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Boudhanath%20stupa%2C%20Kathmandu%2001.jpg?width=800'),
  RecommendedPlace(id: 'kathmandu-kopan-monastery', cityId: 'city-kathmandu', mmName: 'ကိုပန် ကျောင်းတိုက်', engName: 'Kopan Monastery', latitude: 27.743, longitude: 85.363, whyVisit: 'ခတ္တမန္ဒူအနီးရှိ တိဘက်ဗုဒ္ဓဘာသာ ကျောင်းတိုက်။', whyVisitEn: 'Tibetan Buddhist monastery near Kathmandu.', kind: 'monastery', source: 'bundled-pilgrimage', catalogCityId: 'kathmandu', countryId: 'nepal', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Swayambhunath%20Stupa%202%2C%20Kathmandu%2C%20Nepal.jpg?width=800'),
  RecommendedPlace(id: 'bodh-gaya-mahabodhi-temple', cityId: 'city-bodh-gaya', mmName: 'မဟာဗောဓိ စေတီ', engName: 'Mahabodhi Temple', latitude: 24.6961, longitude: 84.9914, whyVisit: 'ဘုရားရှင် ဗောဓိညာဏ်ရတော်မူရာနေရာ။', whyVisitEn: 'Where the Buddha attained enlightenment.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'bodh-gaya', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Mahabodhitemple.jpg?width=800'),
  RecommendedPlace(id: 'bodh-gaya-bodhi-tree', cityId: 'city-bodh-gaya', mmName: 'ဗောဓိပင်', engName: 'Bodhi Tree', latitude: 24.696, longitude: 84.99, whyVisit: 'မဟာဗောဓိစေတီ အနောက်ဘက်ရှိ ဗောဓိပင်။', whyVisitEn: 'The Bodhi tree west of the Mahabodhi Temple.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'bodh-gaya', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Mahabodhitemple.jpg?width=800'),
  RecommendedPlace(id: 'bodh-gaya-great-buddha', cityId: 'city-bodh-gaya', mmName: 'ဗုဒ္ဓရုပ်ပွားတော်ကြီး (ဗောဓိဂယာ)', engName: 'Great Buddha Statue, Bodh Gaya', latitude: 24.689, longitude: 84.984, whyVisit: 'ဗောဓိဂယာရှိ ထိုင်တော်မူ ရုပ်ပွားတော်ကြီး။', whyVisitEn: 'Large seated Buddha statue in Bodh Gaya.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'bodh-gaya', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Mahabodhitemple.jpg?width=800'),
  RecommendedPlace(id: 'rajgir-gridhrakuta', cityId: 'city-rajgir', mmName: 'ဂိဇ္ဈကုဋ်တောင်', engName: 'Gridhrakuta (Vulture Peak)', latitude: 25.001, longitude: 85.446, whyVisit: 'ဘုရားရှင် တရားဟောတော်မူခဲ့ရာ ဂိဇ္ဈကုဋ်တောင်။', whyVisitEn: 'Vulture Peak, where the Buddha taught.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'rajgir', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Wonderlane%20Vulture%20Peak%20%28Grdhrakuta%29%20in%20Rajgir.jpg?width=800'),
  RecommendedPlace(id: 'rajgir-venuvana', cityId: 'city-rajgir', mmName: 'ဝေဠုဝန် ကျောင်းတိုက်', engName: 'Venuvana Monastery', latitude: 25.021, longitude: 85.413, whyVisit: 'ဗိမ္ဗိသာရမင်းကြီး လှူဒါန်းခဲ့သော ဝေဠုဝန်ကျောင်း။', whyVisitEn: 'Bamboo grove monastery donated by King Bimbisara.', kind: 'monastery', source: 'bundled-pilgrimage', catalogCityId: 'rajgir', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Wonderlane%20Vulture%20Peak%20%28Grdhrakuta%29%20in%20Rajgir.jpg?width=800'),
  RecommendedPlace(id: 'rajgir-saptaparni-cave', cityId: 'city-rajgir', mmName: 'သတ္တပဏ္ဏိ ဂူ', engName: 'Saptaparni Cave', latitude: 25.006, longitude: 85.403, whyVisit: 'ပထမသင်္ဂါယနာ တင်ခဲ့ရာနေရာအနီး။', whyVisitEn: 'Near the site of the First Buddhist Council.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'rajgir', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Wonderlane%20Vulture%20Peak%20%28Grdhrakuta%29%20in%20Rajgir.jpg?width=800'),
  RecommendedPlace(id: 'nalanda-university-ruins', cityId: 'city-nalanda', mmName: 'နာလန္ဒာ တက္ကသိုလ် အပျက်အစီးများ', engName: 'Nalanda University Ruins', latitude: 25.1358, longitude: 85.4437, whyVisit: 'ရှေးဟောင်း ဗုဒ္ဓဘာသာ တက္ကသိုလ်ကြီး၏ အပျက်အစီးများ။', whyVisitEn: 'Ruins of the ancient Buddhist university.', kind: 'museum', source: 'bundled-pilgrimage', catalogCityId: 'nalanda', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Nalanda%20Ruins%20%281%29.jpg?width=800'),
  RecommendedPlace(id: 'nalanda-sariputta-stupa', cityId: 'city-nalanda', mmName: 'သာရိပုတ္တရာ စေတီ (နာလန္ဒာ)', engName: 'Sariputta Stupa, Nalanda', latitude: 25.1365, longitude: 85.4445, whyVisit: 'နာလန္ဒာရှိ အရှင်သာရိပုတ္တရာနှင့် ဆက်နွယ်သော စေတီ။', whyVisitEn: 'Stupa associated with Sariputta at Nalanda.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'nalanda', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Temple%203%20-%20Sariputta%20Stupa%20-%20Nalanda%20Mahavihara%20%2810%29.jpg?width=800'),
  RecommendedPlace(id: 'varanasi-dhamek-stupa', cityId: 'city-varanasi', mmName: 'ဓမ္မေခစေတီ (မိဂဒါဝုန်)', engName: 'Dhamek Stupa, Sarnath', latitude: 25.3809, longitude: 83.0246, whyVisit: 'ဓမ္မစကြာတရားဦး ဟောတော်မူရာနေရာ။', whyVisitEn: 'Where the Buddha gave his first sermon.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'varanasi', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Dhamekh%20Stupa%2C%20Sarnath0098.jpg?width=800'),
  RecommendedPlace(id: 'varanasi-chaukhandi-stupa', cityId: 'city-varanasi', mmName: 'ချောက်ခန္ဒီ စေတီ', engName: 'Chaukhandi Stupa', latitude: 25.375, longitude: 83.022, whyVisit: 'ပဉ္စဝဂ္ဂီတို့နှင့် တွေ့ဆုံရာနေရာ အထိမ်းအမှတ်။', whyVisitEn: 'Marks where the Buddha met the five ascetics.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'varanasi', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Dhamekh%20Stupa%2C%20Sarnath0098.jpg?width=800'),
  RecommendedPlace(id: 'varanasi-mulagandha-kuti-vihar', cityId: 'city-varanasi', mmName: 'မူလဂန္ဓကုဋီ ဝိဟာရ', engName: 'Mulagandha Kuti Vihar', latitude: 25.381, longitude: 83.026, whyVisit: 'မိဂဒါဝုန်ရှိ ခေတ်သစ်ကျောင်းတိုက်။', whyVisitEn: 'Modern temple at Sarnath.', kind: 'monastery', source: 'bundled-pilgrimage', catalogCityId: 'varanasi', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Dhamekh%20Stupa%2C%20Sarnath0098.jpg?width=800'),
  RecommendedPlace(id: 'kushinagar-mahaparinirvana-temple', cityId: 'city-kushinagar', mmName: 'မဟာပရိနိဗ္ဗာန် ဘုရားကျောင်း', engName: 'Mahaparinirvana Temple', latitude: 26.7397, longitude: 83.8889, whyVisit: 'ဘုရားရှင် ပရိနိဗ္ဗာန်ပြုတော်မူရာနေရာ။', whyVisitEn: 'Where the Buddha attained parinirvana.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'kushinagar', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Kusinara.jpg?width=800'),
  RecommendedPlace(id: 'kushinagar-ramabhar-stupa', cityId: 'city-kushinagar', mmName: 'ရာမာဘာရ် စေတီ', engName: 'Ramabhar Stupa', latitude: 26.727, longitude: 83.897, whyVisit: 'ဘုရားရှင်၏ ရုပ်ကလာပ်ကို မီးသင်္ဂြိုဟ်ရာနေရာ။', whyVisitEn: 'Cremation site of the Buddha.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'kushinagar', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Kusinara.jpg?width=800'),
  RecommendedPlace(id: 'vaishali-ashoka-pillar', cityId: 'city-vaishali', mmName: 'အာသောကကျောက်တိုင် (ဝေသာလီ)', engName: 'Ashoka Pillar, Vaishali', latitude: 25.987, longitude: 85.128, whyVisit: 'ဝေသာလီရှိ ခြင်္သေ့ရုပ် အာသောကကျောက်တိုင်။', whyVisitEn: 'Lion-capital Ashoka pillar at Vaishali.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'vaishali', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Ashoka%20pillar%20at%20Vaishali%2C%20Bihar%2C%20India.jpg?width=800'),
  RecommendedPlace(id: 'vaishali-relic-stupa', cityId: 'city-vaishali', mmName: 'ဓာတ်တော်စေတီ (ဝေသာလီ)', engName: 'Relic Stupa, Vaishali', latitude: 25.986, longitude: 85.114, whyVisit: 'လိစ္ဆဝီမင်းတို့ တည်ခဲ့သော ဓာတ်တော်စေတီ။', whyVisitEn: 'Relic stupa built by the Licchavis.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'vaishali', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Ashoka%20pillar%20at%20Vaishali%2C%20Bihar%2C%20India.jpg?width=800'),
  RecommendedPlace(id: 'vaishali-kutagarasala', cityId: 'city-vaishali', mmName: 'ကုဋာဂါရသာလာ ကျောင်း', engName: 'Kutagarasala Vihara', latitude: 25.988, longitude: 85.129, whyVisit: 'ဘုရားရှင် ဝေသာလီ၌ သီတင်းသုံးခဲ့ရာကျောင်း။', whyVisitEn: 'Where the Buddha stayed at Vaishali.', kind: 'monastery', source: 'bundled-pilgrimage', catalogCityId: 'vaishali', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Ashoka%20pillar%20at%20Vaishali%2C%20Bihar%2C%20India.jpg?width=800'),
  RecommendedPlace(id: 'sankassa-ashoka-pillar', cityId: 'city-sankassa', mmName: 'အာသောကကျောက်တိုင် (သင်္ကဿ)', engName: 'Ashoka Pillar, Sankassa', latitude: 27.333, longitude: 79.283, whyVisit: 'တာဝတိံသာမှ ဆင်းသက်တော်မူရာနေရာ အထိမ်းအမှတ်။', whyVisitEn: 'Marks the descent from Tavatimsa heaven.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'sankassa', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Amorous%20Couple%20circa%202nd%20century%20CE%2C%20Sankisa%2C%20Uttar%20Pradesh%2C%20Mathura%20School%20of%20Art%2C%20Indian%20Museum%20Kolkata.jpg?width=800'),
  RecommendedPlace(id: 'sankassa-bisari-devi-temple', cityId: 'city-sankassa', mmName: 'ဘီဆာရီ ဒေဝီ ဘုရားကျောင်း', engName: 'Bisari Devi Temple', latitude: 27.334, longitude: 79.284, whyVisit: 'သင်္ကဿရှိ ရှေးဟောင်းစေတီကုန်းပေါ်မှ ဘုရားကျောင်း။', whyVisitEn: 'Temple on the ancient stupa mound at Sankassa.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'sankassa', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Amorous%20Couple%20circa%202nd%20century%20CE%2C%20Sankisa%2C%20Uttar%20Pradesh%2C%20Mathura%20School%20of%20Art%2C%20Indian%20Museum%20Kolkata.jpg?width=800'),
  RecommendedPlace(id: 'sravasti-jetavana', cityId: 'city-sravasti', mmName: 'ဇေတဝန် ကျောင်းတိုက်', engName: 'Jetavana Monastery', latitude: 27.5167, longitude: 82.05, whyVisit: 'အနာထပိဏ်သူဌေး လှူဒါန်းခဲ့သော ဇေတဝန်ကျောင်း။', whyVisitEn: 'Jetavana, donated by Anathapindika.', kind: 'monastery', source: 'bundled-pilgrimage', catalogCityId: 'sravasti', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Jetavana.jpg?width=800'),
  RecommendedPlace(id: 'sravasti-anandabodhi-tree', cityId: 'city-sravasti', mmName: 'အာနန္ဒာဗောဓိပင်', engName: 'Anandabodhi Tree', latitude: 27.517, longitude: 82.051, whyVisit: 'ဇေတဝန်အတွင်းရှိ အာနန္ဒာဗောဓိပင်။', whyVisitEn: 'Anandabodhi tree inside Jetavana.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'sravasti', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Mulagandhakuti.jpg?width=800'),
  RecommendedPlace(id: 'sravasti-angulimala-stupa', cityId: 'city-sravasti', mmName: 'အင်္ဂုလိမာလ စေတီ', engName: 'Angulimala Stupa', latitude: 27.52, longitude: 82.045, whyVisit: 'သာဝတ္ထိရှိ အင်္ဂုလိမာလနှင့် ဆက်နွယ်သော စေတီ။', whyVisitEn: 'Stupa associated with Angulimala at Sravasti.', kind: 'pagoda', source: 'bundled-pilgrimage', catalogCityId: 'sravasti', countryId: 'india', photoUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Jetavana.jpg?width=800'),
];


/// One stop of the recommended India + Nepal pilgrimage route, in
/// visiting order.
class PilgrimageRouteStop {
  const PilgrimageRouteStop({
    required this.order,
    required this.cityId,
    required this.placeId,
    required this.mmName,
    required this.engName,
    required this.noteMm,
    required this.noteEn,
  });

  final int order;
  final String cityId;
  final String placeId;
  final String mmName;
  final String engName;
  final String noteMm;
  final String noteEn;

  String name({required bool isMy}) => isMy ? mmName : engName;
  String note({required bool isMy}) => isMy ? noteMm : noteEn;
}

/// Recommended pilgrimage order. The four great holy sites run
/// Lumbini (birth) -> Bodh Gaya (enlightenment) -> Sarnath, Varanasi
/// (first sermon) -> Kushinagar (parinirvana); the other stops sit
/// between them in a practical overland sequence, ending in Kathmandu.
const bundledPilgrimageRouteStops = <PilgrimageRouteStop>[
  PilgrimageRouteStop(order: 1, cityId: 'city-lumbini', placeId: 'lumbini-maya-devi-temple', mmName: 'လုမ္ဗိနီ', engName: 'Lumbini', noteMm: 'ဖွားမြင်တော်မူရာ', noteEn: 'Birthplace'),
  PilgrimageRouteStop(order: 2, cityId: 'city-kapilavastu', placeId: 'kapilavastu-tilaurakot', mmName: 'ကပိလဝတ်', engName: 'Kapilavastu', noteMm: 'မင်းသားဘဝ နေထိုင်ခဲ့ရာ', noteEn: 'Where the prince grew up'),
  PilgrimageRouteStop(order: 3, cityId: 'city-sravasti', placeId: 'sravasti-jetavana', mmName: 'သာဝတ္ထိ', engName: 'Sravasti', noteMm: 'ဇေတဝန်ကျောင်း', noteEn: 'Jetavana Monastery'),
  PilgrimageRouteStop(order: 4, cityId: 'city-sankassa', placeId: 'sankassa-ashoka-pillar', mmName: 'သင်္ကဿ', engName: 'Sankassa', noteMm: 'တာဝတိံသာမှ ဆင်းသက်ရာနေရာ', noteEn: 'Descent from Tavatimsa'),
  PilgrimageRouteStop(order: 5, cityId: 'city-vaishali', placeId: 'vaishali-ashoka-pillar', mmName: 'ဝေသာလီ', engName: 'Vaishali', noteMm: 'နောက်ဆုံးဝါဆိုခဲ့ရာဒေသ', noteEn: 'Last rainy-season region'),
  PilgrimageRouteStop(order: 6, cityId: 'city-rajgir', placeId: 'rajgir-gridhrakuta', mmName: 'ရာဇဂြိုဟ်', engName: 'Rajgir', noteMm: 'ဂိဇ္ဈကုဋ်တောင်', noteEn: 'Vulture Peak'),
  PilgrimageRouteStop(order: 7, cityId: 'city-nalanda', placeId: 'nalanda-university-ruins', mmName: 'နာလန္ဒာ', engName: 'Nalanda', noteMm: 'ရှေးဟောင်း တက္ကသိုလ်ကြီး', noteEn: 'Ancient university'),
  PilgrimageRouteStop(order: 8, cityId: 'city-bodh-gaya', placeId: 'bodh-gaya-mahabodhi-temple', mmName: 'ဗောဓိဂယာ', engName: 'Bodh Gaya', noteMm: 'ဗောဓိညာဏ်ရတော်မူရာ', noteEn: 'Enlightenment'),
  PilgrimageRouteStop(order: 9, cityId: 'city-varanasi', placeId: 'varanasi-dhamek-stupa', mmName: 'ဗာရာဏသီ (မိဂဒါဝုန်)', engName: 'Varanasi (Sarnath)', noteMm: 'ဓမ္မစကြာတရားဦး ဟောတော်မူရာ', noteEn: 'First sermon'),
  PilgrimageRouteStop(order: 10, cityId: 'city-kushinagar', placeId: 'kushinagar-mahaparinirvana-temple', mmName: 'ကုသိနာရုံ', engName: 'Kushinagar', noteMm: 'ပရိနိဗ္ဗာန်ပြုတော်မူရာ', noteEn: 'Parinirvana'),
  PilgrimageRouteStop(order: 11, cityId: 'city-kathmandu', placeId: 'kathmandu-swayambhunath', mmName: 'ခတ္တမန္ဒူ', engName: 'Kathmandu', noteMm: 'ဆွာယမ္ဘူနာထနှင့် ဗောဓနာထ စေတီများ', noteEn: 'Swayambhunath and Boudhanath stupas'),
];

/// Whether the India + Nepal pilgrimage route card belongs on the
/// current Explore selection. Like the Bagan route (Bagan only), the
/// card is scoped to its own places: it shows only when India or
/// Nepal is the selected country and either no city is picked yet
/// (all-cities view of that country) or the picked city is one of
/// the pilgrimage cities. It must never appear under another
/// country/city (e.g. Mandalay, Myanmar).
bool showPilgrimageRouteCard({
  required String countryId,
  required String cityId,
}) {
  final country = normalizeRecommendedCountryId(countryId);
  if (country != 'india' && country != 'nepal') return false;
  final city = cityId.trim().toLowerCase();
  if (city.isEmpty) return true;
  return bundledPilgrimageCities.any(
    (bundled) =>
        bundled.countryId == country &&
        (bundled.id == city ||
            bundled.catalogCityId == city ||
            'city-${bundled.catalogCityId}' == city),
  );
}

/// Server/cached cities plus any bundled pilgrimage city the dataset
/// does not carry yet (same id, or same English name in the same
/// country). Myanmar/Thailand/Czechia rows pass through untouched.
List<RecommendedCity> mergeBundledPilgrimageCities(
  List<RecommendedCity> cities,
) {
  final merged = [...cities];
  for (final bundled in bundledPilgrimageCities) {
    final present = merged.any(
      (city) =>
          city.id == bundled.id ||
          city.catalogCityId == bundled.catalogCityId &&
              normalizeRecommendedCountryId(city.countryId) ==
                  bundled.countryId ||
          normalizePlaceName(city.engName) ==
                  normalizePlaceName(bundled.engName) &&
              normalizeRecommendedCountryId(city.countryId) ==
                  bundled.countryId,
    );
    if (!present) merged.add(bundled);
  }
  return merged;
}

/// Server/cached places plus bundled pilgrimage places not yet in the
/// dataset. A server row for the same place (same id, or same English
/// name in India/Nepal) wins, so backend photoUrls take over as soon
/// as they ship.
List<RecommendedPlace> mergeBundledPilgrimagePlaces(
  List<RecommendedPlace> places,
) {
  final merged = [...places];
  for (final bundled in bundledPilgrimagePlaces) {
    final present = merged.any(
      (place) =>
          place.id == bundled.id ||
          normalizePlaceName(place.engName) ==
                  normalizePlaceName(bundled.engName) &&
              normalizeRecommendedCountryId(place.countryId) ==
                  bundled.countryId,
    );
    if (!present) merged.add(bundled);
  }
  return merged;
}

/// Countries pinned to the top of every country select, in this
/// order: the countries that actually carry recommended places.
/// The backend `/countries` list is every ISO country (~249,
/// alphabetical), so without pinning, India sat ~100 rows down and
/// Nepal ~160 — on the phone that read as "India/Nepal not showing"
/// even though both rows (and the bundled dataset) were present.
const featuredCountryIds = [
  'myanmar',
  'india',
  'nepal',
  'thailand',
  'czechia',
];

/// Country select options with India and Nepal always present, even
/// before/without a backend `/countries` update (or offline), and
/// the featured countries ([featuredCountryIds]) pinned first so
/// they are visible without searching/scrolling the full ISO list.
/// Existing server rows (any id spelling: `india` / `IN` /
/// `country-india`) are kept as-is and never duplicated; the rest
/// keep their server order.
List<TravelCountry> withPilgrimageCountries(List<TravelCountry> countries) {
  final merged = [...countries];
  for (final bundled in const [TravelCountry.india, TravelCountry.nepal]) {
    final present = merged.any(
      (country) =>
          normalizeRecommendedCountryId(country.id) == bundled.id ||
          normalizeRecommendedCountryId(country.code) == bundled.id,
    );
    if (!present) merged.add(bundled);
  }
  TravelCountry? featured(String id) {
    for (final country in merged) {
      if (normalizeRecommendedCountryId(country.id) == id ||
          normalizeRecommendedCountryId(country.code) == id) {
        return country;
      }
    }
    return null;
  }

  final pinned = <TravelCountry>[];
  for (final id in featuredCountryIds) {
    final country = featured(id);
    if (country != null && !pinned.contains(country)) pinned.add(country);
  }
  return [
    ...pinned,
    for (final country in merged)
      if (!pinned.contains(country)) country,
  ];
}

/// Bundled pilgrimage cities of [countryId] as picker cities, for
/// selects fed by the local registry + server city list only (the
/// Map/Places city picker): without these, picking India/Nepal
/// there showed no Bodh Gaya/Lumbini/... until the backend catalog
/// carried them. Empty for every other country.
List<TripCity> bundledPilgrimageTripCities(String countryId) {
  final country = normalizeRecommendedCountryId(countryId);
  if (country != 'india' && country != 'nepal') return const [];
  return [
    for (final city in bundledPilgrimageCities)
      if (city.countryId == country)
        TripCity(
          id: city.catalogCityId.isNotEmpty
              ? city.catalogCityId
              : city.id,
          mmName: city.mmName,
          engName: city.engName,
          latitude: city.latitude ?? 0,
          longitude: city.longitude ?? 0,
          countryId: city.countryId,
          available: true,
        ),
  ];
}
