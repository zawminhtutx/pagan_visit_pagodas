// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for my.
class AppLocalizationsMy extends AppLocalizations {
  AppLocalizationsMy([String locale = 'my']) : super(locale);

  @override
  String get appTitle => 'Travel Note';

  @override
  String get language => 'ဘာသာစကား';

  @override
  String get languageSubtitle => 'App ဘာသာစကား ရွေးရန်';

  @override
  String get cancel => 'မလုပ်တော့ပါ';

  @override
  String get save => 'သိမ်းမည်';

  @override
  String get edit => 'ပြင်ဆင်ရန်';

  @override
  String get share => 'မျှဝေမည်';

  @override
  String get all => 'အားလုံး';

  @override
  String get friends => 'သူငယ်ချင်းများ';

  @override
  String get currentLocation => 'လက်ရှိတည်နေရာ';

  @override
  String get currentPlace => 'လက်ရှိနေရာ';

  @override
  String get addPlace => 'နေရာထည့်ရန်';

  @override
  String placeSaved(String name) {
    return '$name ကို သိမ်းပြီးပါပြီ။';
  }

  @override
  String get signInWithGoogle => 'Google ဖြင့် ဝင်မည်';

  @override
  String get signUpWithGoogle => 'Google ဖြင့် စာရင်းသွင်း';

  @override
  String get liveMap => 'Live မြေပုံ';

  @override
  String get pickCity => 'မြို့ရွေးရန်';

  @override
  String get addCity => 'မြို့ထည့်ရန်';

  @override
  String get open => 'ဖွင့်မည်';

  @override
  String get tripInProgress => 'ခရီးစဉ် ဆက်လုပ်နေသည်';

  @override
  String get navHome => 'ပင်မ';

  @override
  String get navClips => 'Clips';

  @override
  String get navMap => 'မြေပုံ';

  @override
  String get navExplore => 'လေ့လာရန်';

  @override
  String get navTrip => 'ခရီးစဉ်';

  @override
  String get navRecords => 'မှတ်တမ်း';

  @override
  String cityMapTitle(String city) {
    return '$city မြေပုံ';
  }

  @override
  String cityTripTitle(String city) {
    return '$city ခရီးစဉ်';
  }

  @override
  String cityRecordsTitle(String city) {
    return '$city မှတ်တမ်း';
  }

  @override
  String cityPlacesTitle(String city) {
    return '$city လည်ပတ်စရာ';
  }

  @override
  String get traveler => 'ခရီးသည်';

  @override
  String get likeSignInPrompt => 'Like ပေးရန် အကောင့်ဝင်ပါ။';

  @override
  String get commentNeedsInternet => 'မှတ်ချက် ရေးရန် internet လိုပါသည်။';

  @override
  String get internetRequired =>
      'Internet connection လိုအပ်ပါသည်။ ဒီလုပ်ဆောင်ချက်ကို internet ရှိမှသာ လုပ်နိုင်ပါသည် — ချိတ်ဆက်ပြီး ထပ်ကြိုးစားပါ။';

  @override
  String get offlineBanner =>
      'Offline ဖြစ်နေသည် — internet လိုသော လုပ်ဆောင်ချက်များ သုံးမရပါ။';

  @override
  String get commentServerOnly => 'Server ပို့စ်မှသာ မှတ်ချက် ရေးနိုင်သည်။';

  @override
  String get deletePostTitle => 'ဤပို့စ် ဖျက်မည်လား';

  @override
  String get offlineSavedPosts => 'Offline  •  သိမ်းထားသော ပို့စ်များကို ပြနေသည်';

  @override
  String get emptyFeed => 'ခရီးစဉ် ပြီးဆုံးရင် ပို့စ် ဒီမှာ ပေါ်လာမယ်။
ခရီးစဉ် စတင်ပြီး finish လုပ်လိုက်ပါ။';

  @override
  String get post => 'ပို့စ်';

  @override
  String get shareGreatPlace => 'လည်ပတ်ကောင်းတဲ့ နေရာ မျှဝေမည်';

  @override
  String get searchByPlaceName => 'နေရာအမည်ဖြင့် ရှာရန်';

  @override
  String get nearby => 'အနီးအနား';

  @override
  String placeCount(int count) {
    return '$count နေရာ';
  }

  @override
  String exploreEmptyCityHint(String city) {
    return '$city တွင် လည်ပတ်ကောင်းသော နေရာကို ထည့်ပြီး အားလုံး သို့မဟုတ် သူငယ်ချင်းများနှင့် မျှဝေပါ။ ဘုရား၊ စားသောက်ဆိုင်၊ ရှုခင်း၊ ကစားကွင်း စသဖြင့် ထည့်နိုင်သည်။';
  }

  @override
  String get exploreHint => 'နေရာတစ်ခုကို ဖွင့်ပြီး မျှဝေနိုင်သည်။ မရောက်ဖူးသေးသော နေရာများကို ရှာကြည့်ပါ။';

  @override
  String get exploreNoPlaces => 'ဤမြို့တွင် နေရာမရှိသေးပါ။ လည်ပတ်ကောင်းတဲ့ နေရာ ထည့်ပြီး အသုံးပြုသူများ သို့မဟုတ် သူငယ်ချင်းများနှင့် မျှဝေပါ။';

  @override
  String mapProgress(String label) {
    return 'ရောက်ရှိပြီး $label';
  }

  @override
  String get mapLongPressHint => 'လမ်းညွှန်ရန် မြေပုံပေါ် ကြာကြာနှိပ်ပြီး နေရာရွေးပါ';

  @override
  String get shareWithWhom => 'မည်သူ့ကို မျှဝေမည်';

  @override
  String get writeAsPost => 'ပို့စ်အဖြစ် ရေးမည်';

  @override
  String sharedToFriends(String name) {
    return '$name ကို သူငယ်ချင်းများသို့ မျှဝေပြီးပါပြီ။';
  }

  @override
  String sharedToEveryone(String name) {
    return '$name ကို အားလုံးသို့ မျှဝေပြီးပါပြီ။';
  }

  @override
  String placeUpdated(String name) {
    return '$name ကို ပြင်ပြီးပါပြီ။';
  }

  @override
  String sharedBy(String name) {
    return 'မျှဝေသူ  •  $name';
  }

  @override
  String get shareToEveryoneOrFriends => 'အားလုံး / သူငယ်ချင်းများသို့ မျှဝေမည်';

  @override
  String get editHistory => 'သမိုင်းပြင်ဆင်ရန်';

  @override
  String get personalNote => 'ကိုယ်ပိုင်မှတ်စု';

  @override
  String get historyAndAbout => 'သမိုင်းနှင့် အကြောင်းအရာ';

  @override
  String get noHistoryYet => 'ဤနေရာအတွက် သမိုင်းအချက်အလက် မထည့်သွင်းရသေးပါ။';

  @override
  String get writeNote => 'မှတ်စုရေးရန်';

  @override
  String get noNoteYet => 'မှတ်စုမရှိသေးပါ။';

  @override
  String get visited => 'ရောက်ပြီး';

  @override
  String get markVisited => 'ရောက်ပြီးဟု မှတ်မည်';

  @override
  String get markedWantToGo => 'သွားချင်ဟု မှတ်ထား';

  @override
  String get wantToGo => 'သွားချင်သည်';

  @override
  String get noLocationYet => 'တည်နေရာအချက်အလက် မရရှိသေးပါ';

  @override
  String get location => 'တည်နေရာ';

  @override
  String get wantToGoPeople => 'သွားချင်သူများ';

  @override
  String get visitedPeople => 'ရောက်ပြီးသူများ';

  @override
  String get enterMyanmarName => 'မြန်မာအမည် ထည့်ပါ။';

  @override
  String get enterLatLng => 'Latitude နှင့် Longitude ထည့်ပါ။';

  @override
  String get myanmarNameLabel => 'မြန်မာအမည် *';

  @override
  String get englishNameLabel => 'English အမည်';

  @override
  String get latitudeLabel => 'Latitude *';

  @override
  String get longitudeLabel => 'Longitude *';

  @override
  String get tappedPointHint => 'နှိပ်ထားသောနေရာကို မြေပုံပေါ်မှာ ပြထားသည်။ နေရာရွှေ့ချင်ရင် မြေပုံကို နှိပ်ပါ။';

  @override
  String get currentPointHint => 'လက်ရှိတည်နေရာကို မြေပုံပေါ်မှာ ပြထားသည်။ နေရာရွှေ့ချင်ရင် မြေပုံကို နှိပ်ပါ။';

  @override
  String get historyAboutLabel => 'သမိုင်း / အကြောင်းအရာ';

  @override
  String get shareVisibilityLoggedOut => 'အကောင့်ဝင်မှ အားလုံး / သူငယ်ချင်းများ မြင်ရမည်။';

  @override
  String get addNewPlace => 'နေရာအသစ်ထည့်ရန်';

  @override
  String get editPlace => 'နေရာပြင်ဆင်ရန်';

  @override
  String get placeKind => 'နေရာအမျိုးအစား';

  @override
  String get searchPlaceKind => 'အမျိုးအစားရှာရန်  (ကော်ဖီ၊ ဟိုတယ်၊ ဆေးရုံ)';

  @override
  String get noMatchingKind => 'ကိုက်ညီသောအမျိုးအစား မရှိပါ။';

  @override
  String get settings => 'ဆက်တင်';

  @override
  String get account => 'အကောင့်';

  @override
  String get profile => 'ပရိုဖိုင်';

  @override
  String get profileSubtitle => 'အမည်၊ ပုံ၊ bio တို့ကို ပြင်ဆင်ရန်';

  @override
  String get hideEmail => 'အီးမေးလ် ဖျောက်မည်';

  @override
  String get hideEmailSubtitle => 'Profile menu တွင် အီးမေးလ် မပြပါ။';

  @override
  String get logOut => 'ထွက်မည်';

  @override
  String get tripSection => 'ခရီးထွက်ခြင်း';

  @override
  String get autoPauseTitle => 'ရပ်နားချိန် auto pause';

  @override
  String get autoPauseSubtitle => 'ရပ်နေရင် ခရီးစဉ်ကို အလိုအလျောက် ခဏရပ်သည်။';

  @override
  String get keepAwakeTitle => 'မျက်နှာပြင် လင်းထားမည်';

  @override
  String get keepAwakeSubtitle => 'ခရီးသွားနေစဉ် စခရင် ပိတ်မသွားစေရန်။';

  @override
  String get voiceGuidanceTitle => 'အသံလမ်းညွှန်';

  @override
  String get voiceGuidanceSubtitle =>
      '၁ ကီလိုမီတာ ပြည့်တိုင်းနှင့် အကွေ့ရောက်ရင် အသံနှင့် ပြောမည်။ Offline ရသည်။';

  @override
  String get lastTransport => 'နောက်ဆုံးရွေးထားသော ယာဉ်';

  @override
  String get syncOffline => 'Offline ဖြစ်နေသည်။ ဖုန်းထဲတွင် ဆက်သုံးနိုင်သည်။';

  @override
  String get syncOnlineHint => 'Internet ရှိသည်။ ပို့စ်များကို အလိုအလျောက် တင်/ဆွဲယူမည်။';

  @override
  String lastSync(String time) {
    return 'နောက်ဆုံး sync $time';
  }

  @override
  String get settingsStorageNote => 'ဖုန်းထဲတွင် သိမ်းပြီး၊ အကောင့်ဝင်ထားရင် ပို့စ်များကို အလိုအလျောက် တင်/ဆွဲယူသည်။';

  @override
  String versionLabel(String version) {
    return 'ဗားရှင်း $version';
  }

  @override
  String get signUpOrSignIn => 'စာရင်းသွင်း / ဝင်မည်';

  @override
  String get signupIntro => 'မိမိနေထိုင်ရာ မြို့၊ နိုင်ငံတွင်း လည်ပတ်ကောင်းသော နေရာများကို အသုံးပြုသူများနှင့် သူငယ်ချင်းများအား မျှဝေရန် Travel Note ဖြစ်သည်။ ဘုရား၊ စားသောက်ဆိုင်၊ ရှုခင်း၊ ကစားကွင်း စသဖြင့် မရောက်ဖူးသေးသော နေရာများကို ရှာပြီး မျှဝေနိုင်သည်။';

  @override
  String get googleSignInHint => 'Google အကောင့်ဖြင့် ဝင်ပါ။ တစ်ကြိမ်ဝင်ပြီးရင် နောက်တစ်ခါ ထပ်ဝင်စရာ မလိုပါ။';

  @override
  String get orEmail => 'သို့မဟုတ် email';


  @override
  String get passwordLabel => 'Password (အနည်းဆုံး ၈ လုံး)';

  @override
  String get signIn => 'ဝင်မည်';

  @override
  String get signUp => 'စာရင်းသွင်း';

  @override
  String get signupOfflineNote => 'Internet မိနေရင် Travel Note server သို့ ပို့စ် တင်နိုင်သည်။ မရှိရင် ဖုန်းထဲတွင် သိမ်းထားမည်။';

  @override
  String get logOutOfAccount => 'အကောင့်မှ ထွက်မည်';

  @override
  String get switchAccount => 'အကောင့်ပြောင်းမည်';

  @override
  String get noOtherAccount => 'ဤဖုန်းတွင် အခြားအကောင့် မရှိသေးပါ။ အပြီးထွက်နိုင်သည်။';

  @override
  String get tapSavedAccount => 'သိမ်းထားသော အကောင့်ကို နှိပ်ပြီး ပြောင်းဝင်နိုင်သည်။';

  @override
  String get currentAccount => 'လက်ရှိအကောင့်';

  @override
  String get addAccount => 'အကောင့်ထပ်ထည့်မည်';

  @override
  String get logOutCompletely => 'အပြီးထွက်မည်';

  @override
  String get logOutOfThisAccount => 'ဤအကောင့်မှ ထွက်မည်';

  @override
  String get logOutOfAll => 'အားလုံးမှ ထွက်မည်';

  @override
  String get logOutConfirmTitle => 'ထွက်မည်လား?';

  @override
  String get logOutConfirmMessage =>
      'ဤအကောင့်ကို ဤဖုန်းမှ ဖယ်ရှားမည်။ နောက်မှ ပြန်ဝင်နိုင်သည်။';

  @override
  String get logOutAllConfirmMessage =>
      'သိမ်းထားသော အကောင့်အားလုံးကို ဤဖုန်းမှ ဖယ်ရှားမည်။ နောက်မှ ပြန်ဝင်နိုင်သည်။';

  @override
  String get travelPosts => 'ခရီးပို့စ်';

  @override
  String get emptySocialFeed => 'ခရီးစဉ် ပြီးဆုံးရင် ပို့စ် ဒီမှာ ပေါ်လာမယ်။';

  @override
  String get pickTravelCountry => 'ခရီးသွားနိုင်ငံ ရွေးရန်';

  @override
  String cityCount(int count) {
    return 'မြို့ $count မြို့';
  }

  @override
  String get deleteCityTitle => 'မြို့ဖျက်မည်';

  @override
  String deleteCityMessage(String city) {
    return '$city နှင့် ဤမြို့ထဲက မှတ်တမ်းများကို ဖျက်မည်။';
  }

  @override
  String get delete => 'ဖျက်မည်';

  @override
  String get pickTripCity => 'ခရီးစဉ်မြို့ ရွေးရန်';

  @override
  String get travelCountry => 'ခရီးသွားနိုင်ငံ';

  @override
  String get searchCityHint => 'မြို့ရှာရန်  (ပုဂံ၊ ရန်ကုန်၊ အင်းလေး)';

  @override
  String get searchCountryHint => 'နိုင်ငံရှာရန်  (ထိုင်း၊ Thailand, TH)';

  @override
  String get customCityHint => 'စာရင်းမှာ မပါသော မြို့ကို ကိုယ်တိုင် ထည့်၍ ဤစက်တွင် သုံးနိုင်သည်။';

  @override
  String get sortedNearestFirst => 'လက်ရှိနေရာနှင့် အနီးဆုံးက စီထားသည်။';

  @override
  String get noCitiesInCountry => 'ဤနိုင်ငံတွင် မြို့ မရှိသေးပါ။\nအောက်က “မြို့ထည့်ရန်” ဖြင့် ကိုယ်တိုင် ထည့်နိုင်သည်။';

  @override
  String get hasRecommendedTrip => 'အကြံပြုခရီးစဉ် ပါရှိသည်';

  @override
  String get customCityStored => 'ကိုယ်ထည့်မြို့  •  ဤစက်တွင် သိမ်းသည်';

  @override
  String get addOwnPlacesHint => 'ကိုယ်တိုင် နေရာထည့်၍ သုံးနိုင်သည်';

  @override
  String get deleteAction => 'ဖျက်ရန်';

  @override
  String get enterCityName => 'မြို့အမည် ထည့်ပါ။';

  @override
  String get pickLocationOnMap => 'မြေပုံပေါ် နှိပ်၍ တည်နေရာ ရွေးပါ။';

  @override
  String get editCity => 'မြို့ပြင်ဆင်ရန်';

  @override
  String get cityNameLabel => 'မြို့အမည် *';

  @override
  String get useCurrentLocation => 'လက်ရှိတည်နေရာ သုံးမည်';

  @override
  String get pickCityCenterHint => 'မြေပုံပေါ် နှိပ်၍ မြို့ဗဟို ရွေးပါ။ ဤစက်တွင်ပဲ သိမ်းမည်။';

  @override
  String get autoDetectLocationTitle => 'တည်နေရာအလိုက် အလိုအလျောက် ရွေးရန်';

  @override
  String get autoDetectLocationSubtitle => 'GPS ဖြင့် ရောက်နေသော နိုင်ငံနှင့် အနီးဆုံးမြို့ကို အလိုအလျောက် ရွေးပေးမည်။ ကိုယ်တိုင် ရွေးထားလျှင် မပြောင်းပါ။';

  @override
  String autoDetectedCity(String city) {
    return 'တည်နေရာအလိုက် $city ကို ရွေးထားပါသည်။';
  }

  @override
  String countryNotAvailableYet(String country) {
    return '$country အတွက် ခရီးစဉ်အချက်အလက် မရသေးပါ။ လက်ရှိ ရွေးထားသည်ကိုပဲ ဆက်သုံးပါမည်။';
  }

  @override
  String get yourCountry => 'သင့်နိုင်ငံ';

  @override
  String get startTripFromHere => 'ခရီးစတင်မည်';

  @override
  String get startTripFromHereHint => 'From your current location. Finish whenever you choose.';

  @override
  String get startTripButton => 'Start Trip';

  @override
  String get tripReadyTitle => 'စတင်ရန် အသင့်';

  @override
  String get tripReadyHint => 'လက်ရှိနေရာကို ပြထားပါသည်။ Start နှိပ်မှသာ ခရီး စတင်မည်။';

  @override
  String get startTripNow => 'Start';

  @override
  String get currentLocationLabel => 'လက်ရှိနေရာ';

  @override
  String get tripTitleLabel => 'ခရီးအမည်';

  @override
  String tripStartedFrom(String place) {
    return '$place ကနေ စတင်သည်';
  }

  @override
  String get tripNoGpsHint => 'GPS မရပါ။ စတင်နေရာ coordinates မပါဘဲ ခရီး စတင်နိုင်ပါသည်။';

  @override
  String defaultFreeTripTitle(String place, String date) {
    return '$place ခရီး • $date';
  }

  @override
  String defaultFreeTripTitleNoPlace(String date) {
    return 'ခရီး • $date';
  }

  @override
  String get ongoingTrip => 'လုပ်နေသော ခရီး';

  @override
  String get elapsedTime => 'ကြာချိန်';

  @override
  String tripStartedAt(String time) {
    return 'စတင်ချိန် $time';
  }

  @override
  String get finishTrip => 'Finish';

  @override
  String get finishTripConfirmTitle => 'ခရီး ပြီးဆုံးမည်လား';

  @override
  String get finishTripConfirmMessage => 'ပြီးဆုံးချိန်နှင့် နေရာကို သိမ်းပြီး ခရီးမှတ်တမ်းထဲ ထည့်မည်။';

  @override
  String get cancelTrip => 'Cancel Trip';

  @override
  String get cancelTripConfirmTitle => 'ခရီး ပယ်ဖျက်မည်လား';

  @override
  String get cancelTripConfirmMessage => 'ခရီးကို ယခု ရပ်ပြီး ဖျက်ပစ်မည်။ Private/Public အဖြစ် မသိမ်းပါ၊ timeline မှာလည်း မပေါ်ပါ။';

  @override
  String get tripFinished => 'ခရီး ပြီးဆုံးပါပြီ';

  @override
  String get tripCancelled => 'ခရီး ပယ်ဖျက်ပြီးပါပြီ';

  @override
  String get tripCancelledLabel => 'ပယ်ဖျက်ထားသည်';

  @override
  String get openTripMap => 'Open Map';

  @override
  String get tripHistoryEmpty => 'ခရီးထွက်မှတ်တမ်း မရှိသေးပါ။';

  @override
  String get tripLogsTitle => 'ခရီးထွက်မှတ်တမ်း';

  @override
  String get routeTripLogsTitle => 'ဤခရီးစဉ်မှတ်တမ်း';

  @override
  String get visibilityLabel => 'မြင်နိုင်မှု';


  @override
  String get tripSyncPending => 'Server သို့ မပို့ရသေးပါ';

  @override
  String get locating => 'တည်နေရာ ရှာနေသည်…';

  @override
  String get tripAlreadyOngoing => 'ခရီးတစ်ခု လုပ်နေဆဲပါ။ အရင် ပြီးဆုံး/ပယ်ဖျက်ပါ။';

  @override
  String get continueTrip => 'ဆက်လုပ်ရန်';

  @override
  String get deleteTripConfirmTitle => 'ဤခရီးမှတ်တမ်း ဖျက်မည်လား';

  @override
  String deleteTripConfirmMessage(String name) {
    return '$name နှင့် ပုံ/ဗီဒီယိုများကို ဖျက်မည်။';
  }

  @override
  String get replayTitle => 'လမ်းကြောင်း ပြန်ကြည့်ရန်';

  @override
  String get replayHint => 'လမ်းကြောင်းကို ပြန်ကြည့်ပါ။ ရိုက်ခဲ့သော နေရာများတွင် ဓာတ်ပုံ/ဗီဒီယိုများ ပေါ်လာမည်။';

  @override
  String get replayNoMedia => 'ဤခရီးတွင် ဓာတ်ပုံ/ဗီဒီယို မရှိသေးပါ။ လမ်းကြောင်းသာ ပြန်ပြမည်။';

  @override
  String get replayNoRoute => 'ဤခရီးတွင် လမ်းကြောင်း မှတ်တမ်း မရှိပါ။ ဓာတ်ပုံ/ဗီဒီယိုများကို အစဉ်လိုက် ပြမည်။';

  @override
  String get replayEmpty => 'ပြန်ကြည့်ရန် လမ်းကြောင်း သို့မဟုတ် ဓာတ်ပုံ/ဗီဒီယို မရှိသေးပါ။';

  @override
  String replayMomentCount(int count) {
    return 'အမှတ်တရ $count ခု';
  }

  @override
  String get replayPhoto => 'ဓာတ်ပုံ';

  @override
  String get replayVideo => 'ဗီဒီယို';

  @override
  String get attachFromGallery => 'Gallery မှ ထည့်ရန်';

  @override
  String get replayFinished => 'ပြန်ကြည့်ခြင်း ပြီးပါပြီ';

  @override
  String get momentAdded => 'ဤခရီးသို့ အမှတ်တရ ထည့်ပြီးပါပြီ။';

  @override
  String get galleryAutoTitle => 'ဤခရီးအတွင်း ရိုက်ထားသော ပုံနှင့် ဗီဒီယိုများ';

  @override
  String get galleryAutoHint => 'ခရီးသွားနေစဉ် gallery တွင် ရိုက်ထားသည်များကို တွေ့ရှိပါသည်။ Replay သို့မဟုတ် post တွင် မပါစေလိုသည်များကို − နှိပ်၍ ဖယ်ရှားပါ။';

  @override
  String get galleryAutoLimitedHint => 'ရွေးထားသော ပုံများကိုသာ စစ်ဆေးနိုင်ပါသည်။ Settings တွင် ထပ်ခွင့်ပြုနိုင်သလို ကျန်သည်များကို ကိုယ်တိုင်လည်း ထည့်နိုင်ပါသည်။';

  @override
  String get galleryAutoDeniedHint => 'Gallery ခွင့်ပြုချက် ပိတ်ထားသောကြောင့် ခရီးအတွင်း ရိုက်ထားသော ပုံများကို အလိုအလျောက် မထည့်နိုင်ပါ။ ကိုယ်တိုင်ရွေး၍ ထည့်နိုင်ပါသည်။';

  @override
  String galleryAutoAdded(int count) {
    return 'Gallery မှ အမှတ်တရ $count ခု ဤခရီးသို့ ထည့်ပြီးပါပြီ။';
  }

  @override
  String get galleryAutoTruncated => 'ပထမဆုံး ပုံ/ဗီဒီယိုများကိုသာ ပြထားပါသည်။ ကျန်သည်များကို ကိုယ်တိုင်ထည့်ပါ။';
  @override
  String get statsTitle => 'သင်၏ ခရီးသွား စုစုပေါင်း';

  @override
  String get statsTotalKm => 'စုစုပေါင်း အကွာအဝေး';

  @override
  String get statsCitiesVisited => 'ရောက်ဖူးသော မြို့များ';

  @override
  String get statsCountriesVisited => 'ရောက်ဖူးသော နိုင်ငံများ';

  @override
  String get statsTrips => 'ပြီးဆုံးသော ခရီးများ';

  @override
  String get statsEmptyHint => 'ပထမခရီးကို ပြီးဆုံးအောင် သွားလိုက်ပါ။ စုစုပေါင်းများ ဒီမှာ တိုးလာမည်။';

  @override
  String get statsOfflineNote => 'ဒီဖုန်းထဲက စုစုပေါင်းကို ပြထားသည်။ Server နှင့် ချိတ်ဆက်ရန် အင်တာနက် ဖွင့်ပါ။';

  @override
  String get tripSettingsTitle => 'ခရီး ဆက်တင်';

  @override
  String get tripTitleHint => 'မဖြည့်လျှင် ပုံမှန်အမည် သုံးမည်';

  @override
  String get tripActivityLabel => 'သွားလာမည့် ယာဉ်';

  @override
  String get liveShareLabel => 'Live မျှဝေမည်';

  @override
  String get liveShareHint => 'ခရီးအတွင်း လက်ရှိနေရာကို တိုက်ရိုက် မျှဝေမည်';

  @override
  String get liveShareSignIn => 'Live မျှဝေရန် အကောင့်ဝင်ပါ။';

  @override
  String get liveShareFailed => 'Live မျှဝေမှု မစတင်နိုင်ပါ။ ခရီးတော့ စတင်ပြီးပါပြီ။';

  @override
  String get statsByTransportTitle => 'ယာဉ်အမျိုးအစားအလိုက်';

  @override
  String statsPlacesCount(int count) {
    return 'နေရာ $count ခု';
  }

  @override
  String statsTripsCount(int count) {
    return 'ခရီး $count ကြိမ်';
  }

  @override
  String get finishShareTitle => 'ဒီခရီးကို မျှဝေမလား';

  @override
  String get finishShareHint => 'ဒီခရီးကို ပို့စ်အဖြစ် ဘယ်သူတွေ မြင်ရမလဲ ရွေးပါ။ ဒီမှာ Public မရွေးလျှင် လူထုသို့ မမျှဝေပါ။';

  @override
  String get finishSharePublicHint => 'လူတိုင်း Feed နှင့် Clips တွင် မြင်ရမည်';

  @override
  String get finishShareFriendsHint => 'သူငယ်ချင်းများသာ မြင်ရမည်';

  @override
  String get finishSharePrivateHint => 'ကိုယ့် Timeline နှင့် Profile တွင်သာ ရှိမည်';

  @override
  String get finishShareCaptionLabel => 'ခရီးအကြောင်း အလိုအလျောက် ရေးထားသည်';

  @override
  String get finishShareCaptionHint => 'ပြင်ဆင်ရေးသားနိုင်သည်';

  @override
  String get friendSearchTitle => 'သူငယ်ချင်း ရှာမည်';

  @override
  String get liveMapYou => 'သင်';

  @override
  String get tripPickerTitle => 'ခရီးစဉ် ရွေးမည်';

  @override
  String get tripPickerSearchHint => 'ခရီး၊ လမ်းကြောင်း သို့မဟုတ် မြို့ဖြင့် ရှာမည်';

  @override
  String get tripPickerYourTrips => 'သွားခဲ့သော ခရီးများ';

  @override
  String get tripPickerRecommended => 'အကြံပြုထားသော လမ်းကြောင်းများ';

  @override
  String get tripPickerEmpty => 'ကိုက်ညီသော ခရီး/လမ်းကြောင်း မရှိပါ။ အမည် သို့မဟုတ် မြို့ ပြောင်းရှာကြည့်ပါ။';

  @override
  String tripPickerPlaces(int count) {
    return 'နေရာ $count ခု';
  }

  @override
  String get clipPostedNotice => 'Clips မှာ တင်ထားပြီ';

  @override
  String get clipReplayHint => 'လမ်းကြောင်းနှင့် အမှတ်တရများကို ပြန်ကြည့်ရန် နှိပ်ပါ။';

  @override
  String get clipDeleteConfirmTitle => 'ဤ Clip ကို ဖျက်မည်လား';

  @override
  String get clipDeleteConfirmMessage => 'Clip သည် Clips မှ ပျောက်သွားမည်။ သင့်ခရီးနှင့် ပြန်ကြည့်မှုက ခရီးမှတ်တမ်းမှာ ကျန်နေမည်။';

  @override
  String get clipDeleted => 'Clip ဖျက်ပြီးပါပြီ။';

  @override
  String get clipDeleteFailed => 'Clip ကို ဖျက်မရပါ။ အင်တာနက် ရသောအခါ ထပ်ကြိုးစားပါ။';

  @override
  String get clipPrivateNote => 'သင်တစ်ယောက်သာ မြင်ရသည်။';

  @override
  String get tripDetailDistance => 'အကွာအဝေး';

  @override
  String get tripDetailDuration => 'ကြာချိန်';

  @override
  String get tripDetailPaused => 'ရပ်နားချိန်';

  @override
  String get tripDetailPlacesVisited => 'ရောက်ခဲ့သော နေရာများ';

  @override
  String get tripDetailNoPlaces => 'ဤခရီးတွင် နေရာများ မမှတ်တမ်းတင်ရသေးပါ။';

  @override
  String get tripDetailMoments => 'အမှတ်တရများ';

  @override
  String get tripDetailTimeline => 'ခရီးလမ်းမှတ်တမ်း';

  @override
  String get tripDetailNoMoments => 'ဤခရီးတွင် ဓာတ်ပုံ သို့မဟုတ် ဗီဒီယို မရှိသေးပါ။';

  @override
  String get tripDetailRouteTrim => 'လမ်းကြောင်း trim';

  @override
  String get shareCardTitle => 'ဤခရီးကို မျှဝေရန်';

  @override
  String get shareCardHint => 'မမျှဝေမီ ခရီးအကျဉ်းချုပ် card ကို ကြိုကြည့်ပါ။';

  @override
  String get shareCardFailed => 'Share card ဖန်တီး၍ မရပါ။ ထပ်ကြိုးစားပါ။';
  String get recommendedPlacesTitle => 'အကြံပြုထားသော နေရာများ';

  @override
  String get recommendedPlacesSubtitle => 'မြန်မာနိုင်ငံတစ်ဝန်း ရွေးချယ်ထားသော နေရာများ';

  @override
  String get recommendedLoginPrompt => 'မြန်မာနိုင်ငံတစ်ဝန်း အကြံပြုနေရာများ ကြည့်ရန် Login ဝင်ပါ။';

  @override
  String get recommendedEmpty => 'ကိုက်ညီသော အကြံပြုနေရာ မရှိပါ။ အခြားမြို့ သို့မဟုတ် ရှာဖွေမှုကို စမ်းကြည့်ပါ။';

  @override
  String get recommendedOffline => 'Offline';

  @override
  String get recommendedLoadError => 'အကြံပြုနေရာများ မရသေးပါ။ အင်တာနက်ကို စစ်ပြီး ထပ်စမ်းကြည့်ပါ။';

  @override
  String get whyVisit => 'ဘာကြောင့် သွားသင့်သလဲ';

  @override
  String get beautyDescription => 'အလှအပ';

  @override
  String get aboutThisPlace => 'ဤနေရာအကြောင်း';

  String get backgroundTrackingNote => 'နောက်ခံတွင်လည်း မှတ်တမ်းတင်နေပါသည်။ App ပိတ်လိုက်လျှင်လည်း ဆက်မှတ်နိုင်ရန် Location ကို Always ခွင့်ပြုပါ။';

  @override

  String mediaPendingCount(int count) {
    return 'ဓာတ်ပုံ/ဗီဒီယို $count ခု တင်ရန် စောင့်နေသည်';
  }

  @override

  String get mediaUploading => 'တင်နေသည်…';

  @override

  String get mediaSyncBlocked => 'တင်မရပါ။ ဒီဖုန်းထဲမှာပဲ ရှိနေမည်။';

  @override

  String get mediaTooLarge => 'ဖိုင်ကြီးလွန်း၍ တင်မရပါ (40 MB ကျော်)။ ဒီဖုန်းထဲမှာပဲ ရှိနေမည်။';

  @override

  String get mediaQueuedNote => 'ဒီဖုန်းထဲ သိမ်းထားပြီ။ အင်တာနက် ရသောအခါ အလိုအလျောက် တင်မည်။';

  String get friendsSearchHint => 'အမည် သို့မဟုတ် @username ဖြင့် ရှာမည်';

  @override
  String get friendsSearchEmpty => 'ရှာမတွေ့ပါ။ စာလုံးပေါင်း စစ်ပါ၊ သို့မဟုတ် email အပြည့်အစုံဖြင့် ရှာပါ။';

  @override
  String get friendsRequestsTitle => 'သူငယ်ချင်း တောင်းခံချက်များ';

  @override
  String get friendsRequestsEmpty => 'တောင်းခံချက် အသစ် မရှိပါ။';

  @override
  String get friendsSentTitle => 'ပို့ထားသော တောင်းခံချက်များ';

  @override
  String get friendsSentEmpty => 'တောင်းခံချက် ပို့ထားခြင်း မရှိပါ။';

  @override
  String get friendsEmpty => 'သူငယ်ချင်း မရှိသေးပါ။ အပေါ်မှာ ရှာပါ၊ သို့မဟုတ် ဖုန်း contacts မှ ရှာပါ။';

  @override
  String get friendsSuggestionsTitle => 'သိနိုင်ခြေရှိသူများ';

  @override
  String get friendsSuggestionsHint => 'ဖုန်း contacts ထဲမှ Travel Note သုံးနေပြီးသား သူငယ်ချင်းများ။';

  @override
  String get friendsContactsPrivacy => 'Contacts များသည် ဖုန်းထဲမှာပဲ ရှိပါသည်။ Email နှင့် ဖုန်းနံပါတ်များ၏ scrambled code (hash) များကိုသာ ပို့၍ စစ်ဆေးပါသည် — အမည်နှင့် နံပါတ်များကို လုံးဝ မတင်ပို့ပါ၊ မသိမ်းပါ။';

  @override
  String get friendsContactsDenied => 'Contacts permission မပေးထားသဖြင့် စစ်ဆေး၍ မရပါ။ System Settings တွင် ခွင့်ပြုနိုင်ပါသည်။';

  @override
  String get friendsContactsNone => 'Contacts ထဲမှ မည်သူမျှ Travel Note တွင် မရှိသေးပါ။';

  @override
  String get friendsFromContacts => 'Contacts ထဲမှ';

  @override
  String get friendsSignInPrompt => 'သူငယ်ချင်း ရှာရန်နှင့် တောင်းခံချက်များ ကြည့်ရန် အကောင့်ဝင်ပါ။';

  @override
  String friendsRequestSent(String name) {
    return '$name ထံ တောင်းခံပြီးပါပြီ။';
  }

  @override
  String get friendsSettingsTitle => 'ရှာတွေ့နိုင်မှု နှင့် ကိုယ်ရေးကိုယ်တာ';

  @override
  String get friendsPhoneLabel => 'သင့်ဖုန်းနံပါတ်';

  @override
  String get friendsPhoneHint => '09 123 456 789 — သင့်နံပါတ် ရှိသော သူငယ်ချင်းများ ရှာတွေ့နိုင်ရန်။ မည်သူ့ကိုမျှ မပြပါ။';

  @override
  String get friendsPhoneSaved => 'ဖုန်းနံပါတ် သိမ်းပြီးပါပြီ။';

  @override
  String get friendsPrivateProfile => 'ကိုယ်ပိုင် profile';

  @override
  String get friendsPrivateProfileHint => 'Search နှင့် contact အကြံပြုချက်များမှ ဖျောက်ထားမည်။ တောင်းခံချက် အသစ် ပို့၍ မရပါ။';

  @override
  String get friendsDiscoverable => 'Contacts မှ ရှာတွေ့နိုင်သည်';

  @override
  String get friendsDiscoverableHint => 'ကျွန်ုပ်၏ email သို့မဟုတ် ဖုန်းနံပါတ် contacts ထဲ ရှိသူများ အကြံပြုချက်အဖြစ် ရှာတွေ့နိုင်သည်။';

  @override
  String get friendsSearchResults => 'ရှာတွေ့သူများ';
  String get storyTrimTitle => 'ဗီဒီယို ဖြတ်ရန်';

  @override
  String get storyTrimHint => 'Story က ၁ မိနစ်အထိပဲ ရပါတယ်။ တင်ချင်တဲ့ အပိုင်းကို လက်ကိုင်တွေ ဆွဲပြီး ရွေးပါ။';

  @override
  String storyTrimSelected(String start, String end, int seconds) {
    return '$start – $end • $seconds စက္ကန့် ရွေးထားသည်';
  }

  @override
  String get storyTrimming => 'Trimming…';

  @override
  String get storyTrimFailed => 'ဗီဒီယို ဖြတ်မရပါ။ အပိုင်းကို ပြန်ညှိပြီး Share နှိပ်ကာ ထပ်စမ်းပါ။';
  String get communityTitle => 'အသိုင်းအဝိုင်း';

  @override
  String get communityLoginHint => 'အဆင့်သတ်မှတ်ရန်၊ မှတ်ချက်ပေးရန်နှင့် အမှားပြင်ရန် အကြံပြုရန် Login ဝင်ပါ။';

  @override
  String get communityRatingTitle => 'အဆင့်သတ်မှတ်ချက်';

  @override
  String get communityNoRatings => 'အဆင့်သတ်မှတ်ချက် မရှိသေးပါ။ ပထမဆုံး သတ်မှတ်ပေးပါ။';

  @override
  String communityRatingCount(String count) {
    return 'အဆင့်သတ်မှတ်ချက် $count ခု';
  }

  @override
  String get communityTapToRate => 'အဆင့်သတ်မှတ်ရန် ကြယ်ကို နှိပ်ပါ။';

  @override
  String communityMyRating(String stars) {
    return 'သင့်အဆင့်: ကြယ် $stars လုံး';
  }

  @override
  String get communityRecommendationsTitle => 'အသုံးပြုသူများ၏ အကြံပြုချက်များ';

  @override
  String get communityNoRecommendations => 'အသုံးပြုသူအကြံပြုချက် မရှိသေးပါ။';

  @override
  String get communityCommentsTitle => 'မှတ်ချက်များ';

  @override
  String get communityNoComments => 'မှတ်ချက် မရှိသေးပါ။ ပထမဆုံး ရေးပေးပါ။';

  @override
  String get communityCommentHint => 'မှတ်ချက် ရေးပါ…';

  @override
  String get communityUnavailable => 'မရသေးပါ။ နောက်မှ ပြန်ကြိုးစားပါ။';

  @override
  String get communitySuggestCorrection => 'အမှားပြင်ရန် အကြံပြုမည်';

  @override
  String get communitySuggestCityCorrection => 'မြို့အချက်အလက် ပြင်ရန် အကြံပြုမည်';

  @override
  String get communityCorrectionHint => 'အကြံပြုချက်တိုင်းကို Admin က စစ်ဆေးပါသည်။ အတည်ပြုပြီးမှသာ တရားဝင် ဖြစ်လာပါမည်။';

  @override
  String get communityFieldName => 'အမည်';

  @override
  String get communityFieldEngName => 'အင်္ဂလိပ်အမည်';

  @override
  String get communityFieldDescription => 'ဖော်ပြချက်';

  @override
  String get communityFieldLocationNote => 'တည်နေရာမှတ်ချက်';

  @override
  String get communityFieldFrom => 'မှ';

  @override
  String get communityFieldTo => 'သို့';

  @override
  String get communityFieldStopsNote => 'မှတ်တိုင်မှတ်ချက်';

  @override
  String get communityFieldReason => 'ပြင်ဆင်ရန် အကြောင်းရင်း';

  @override
  String get communityCorrectionNeedChange => 'အနည်းဆုံး တစ်ခု ပြင်ပြီး အကြောင်းရင်း ရေးပါ။';

  @override
  String get communityCorrectionSent => 'အကြံပြုချက် ပို့ပြီးပါပြီ။ ကျေးဇူးတင်ပါသည် — Admin က စစ်ဆေးပါမည်။';

  @override
  String get communityMyProposals => 'ကျွန်ုပ်၏ ပြင်ဆင်အကြံပြုချက်များ';

  @override
  String get communityMyProposalsSubtitle => 'Admin ထံ ပို့ထားသော အကြံပြုချက်များ';

  @override
  String get communityNoProposals => 'ပြင်ဆင်အကြံပြုချက် မပို့ရသေးပါ။';

  @override
  String get communityStatusPending => 'စစ်ဆေးဆဲ';

  @override
  String get communityStatusApproved => 'အတည်ပြုပြီး';

  @override
  String get communityStatusRejected => 'ငြင်းပယ်ပြီး';

  @override
  String get communityTargetPlace => 'နေရာ';

  @override
  String get communityTargetCity => 'မြို့';

  @override
  String get communityTargetYbsRoute => 'YBS ယာဉ်လိုင်း';

  @override
  String get communityDeleteCommentTitle => 'ဤမှတ်ချက်ကို ဖျက်မလား?';

  @override
  String get feedbackTitle => 'Developer team သို့ အကြံပေးမည်';

  @override
  String get feedbackSubtitle => 'ပြဿနာ တိုင်ကြားရန် သို့မဟုတ် တိုးတက်အောင် အကြံပေးရန်';

  @override
  String get feedbackIntro => 'ဘာပြဿနာ ဖြစ်ခဲ့သည်၊ သို့မဟုတ် app ပိုကောင်းအောင် ဘာလုပ်သင့်သည်ကို developer team သို့ ပြောပြပါ။ App version နှင့် device အချက်အလက်ကို အလိုအလျောက် တွဲပို့ပေးပါမည်။';

  @override
  String get feedbackCategory => 'ဤအကြံပြုချက်သည် ဘာနှင့်ပတ်သက်သနည်း?';

  @override
  String get feedbackCategoryError => 'Error — တစ်ခုခု ပျက်နေသည်';

  @override
  String get feedbackCategoryUi => 'UI — ဒီဇိုင်းနှင့် သုံးရလွယ်ကူမှု';

  @override
  String get feedbackCategoryData => 'Data — အချက်အလက် မှားနေသည်/လိုနေသည်';

  @override
  String get feedbackCategoryOther => 'Other — အကြံဉာဏ်နှင့် အကြံပြုချက်များ';

  @override
  String get feedbackMessageLabel => 'သင်၏ စာသား';

  @override
  String get feedbackMessageHint => 'ဘာဖြစ်ခဲ့သည်နှင့် ဘာဖြစ်သင့်သည်ကို ရေးပြပါ…';

  @override
  String get feedbackAttachHint => 'Screenshot တွဲပေးလျှင် team က ပြဿနာကို မြင်ရလွယ်ပါသည်။ မတွဲဘဲလည်း ရပါသည်။';

  @override
  String get feedbackScreenshotAttached => 'Screenshot တွဲထားပြီး';

  @override
  String get feedbackScreenshotTooLarge => 'Screenshot ဖိုင် ကြီးလွန်းပါသည်။ ပိုသေးသော ပုံကို ရွေးပါ။';

  @override
  String get feedbackMessageRequired => 'စာသား အရင် ရေးပေးပါ။';

  @override
  String get feedbackLoginRequired => 'Developer team က ပြန်လည်ဆက်သွယ်နိုင်ရန် အကောင့် အရင် ဝင်ပေးပါ။';

  @override
  String get feedbackSuccessTitle => 'အကြံပြုချက် ပို့ပြီးပါပြီ';

  @override
  String get feedbackSuccessBody => 'ကျေးဇူးတင်ပါသည် — developer team က စစ်ဆေးပါမည်။ အခြေအနေကို အောက်တွင် ကြည့်နိုင်ပါသည်။';

  @override
  String get feedbackErrorOffline => 'ပို့၍ မရပါ။ ကွန်ရက်ကို စစ်ပြီး Send feedback ကို ထပ်နှိပ်ပါ — ရေးထားသော စာသား ပျောက်မသွားပါ။';

  @override
  String get feedbackMyTitle => 'ကျွန်ုပ် ပို့ထားသော အကြံပြုချက်များ';

  @override
  String get feedbackMyEmpty => 'အကြံပြုချက် မပို့ရသေးပါ။';

  @override
  String get feedbackStatusNew => 'လက်ခံရရှိပြီး';

  @override
  String get feedbackStatusInProgress => 'လုပ်ဆောင်နေဆဲ';

  @override
  String get feedbackStatusDone => 'ပြီးစီးပြီး';

  @override
  String get feedbackStatusRejected => 'ပိတ်သိမ်းပြီး';

  @override
  String get notificationsSectionTitle => 'အသိပေးချက်များ';

  @override
  String get pushNotificationsTitle => 'Push အသိပေးချက်များ';

  @override
  String get pushNotificationsSubtitle => 'သူငယ်ချင်း တောင်းခံချက်၊ မျှဝေထားသော နေရာနှင့် ခရီးစဉ် အခြေအနေများကို အသိပေးမည်။';

  @override
  String get pushPermissionDenied => 'ဤ app အတွက် အသိပေးချက်များ ပိတ်ထားပါသည်။ ဖုန်း Settings တွင် ခွင့်ပြုပြီး ထပ်စမ်းပါ။';

  @override
  String get pushUnavailable => 'ဤ build တွင် push အသိပေးချက် မတပ်ဆင်ရသေးပါ။';

  @override
  String get pushNotificationTitle => 'အသိပေးချက် အသစ်';

  @override
  String friendsAccepted(String name) => '$name သည် သင်၏ သူငယ်ချင်း ဖြစ်သွားပါပြီ။';

  @override
  String get accountSettingsTitle => 'အကောင့် ဆက်တင်';

  @override
  String get accountSettingsSubtitle => 'ပရိုဖိုင်၊ privacy၊ အသိပေးချက်နှင့် သင်၏ data';

  @override
  String get profileInfoSection => 'ပရိုဖိုင် အချက်အလက်';

  @override
  String get displayNameLabel => 'အမည်';

  @override
  String get usernameLabel => 'Username';

  @override
  String get bioLabel => 'ကိုယ်ရေး';

  @override
  String get emailLabel => 'အီးမေးလ်';

  @override
  String get emailReadOnlyHint => 'အီးမေးလ်ကို ဤနေရာတွင် ပြင်၍ မရပါ။';

  @override
  String get profileSaved => 'ပရိုဖိုင် သိမ်းပြီးပါပြီ။';

  @override
  String get passwordSection => 'စကားဝှက်နှင့် လုံခြုံရေး';

  @override
  String get currentPasswordLabel => 'လက်ရှိ စကားဝှက်';

  @override
  String get newPasswordLabel => 'စကားဝှက် အသစ်';

  @override
  String get confirmPasswordLabel => 'စကားဝှက် အသစ် အတည်ပြုပါ';

  @override
  String get passwordMismatch => 'စကားဝှက် အသစ် နှစ်ခု မတူပါ။';

  @override
  String get passwordTooShort => 'အနည်းဆုံး စာလုံး ၈ လုံး သုံးပါ။';

  @override
  String get passwordChanged => 'စကားဝှက် ပြောင်းပြီးပါပြီ။';

  @override
  String get googlePasswordHint => 'Google ဖြင့် ဝင်ထားသောကြောင့် ပြောင်းရန် စကားဝှက် မရှိနိုင်ပါ။';

  @override
  String get privacySection => 'Privacy';

  @override
  String get defaultVisibilityTitle => 'ကျွန်ုပ်၏ ပို့စ်နှင့် ခရီးစဉ်များကို မည်သူ မြင်နိုင်သနည်း';

  @override
  String get defaultVisibilityHint => 'ပို့စ်/ခရီးစဉ် အသစ်များအတွက် ပုံသေ။ ပို့စ်တစ်ခုချင်းစီတွင် ပြင်နိုင်သည်။';

  @override
  String get visibilityPublic => 'အားလုံး';

  @override
  String get visibilityFriends => 'သူငယ်ချင်းများသာ';

  @override
  String get visibilityPrivate => 'ကိုယ်တိုင်သာ';

  @override
  String get friendRequestPolicyTitle => 'မည်သူက သူငယ်ချင်း တောင်းခံနိုင်သနည်း';

  @override
  String get policyEveryone => 'အားလုံး';

  @override
  String get policyFriendsOfFriends => 'သူငယ်ချင်း၏ သူငယ်ချင်းများ';

  @override
  String get policyNobody => 'မည်သူမျှ မရ';

  @override
  String get liveSharingTitle => 'Live တည်နေရာ မျှဝေခြင်း';

  @override
  String get liveSharingHint => 'ခရီးစဉ် live တည်နေရာကို သူငယ်ချင်းများနှင့် မျှဝေခွင့်ပြုသည်။';

  @override
  String get notifyFriendRequests => 'သူငယ်ချင်း တောင်းခံချက်များ';

  @override
  String get notifyComments => 'မှတ်ချက်များ';

  @override
  String get notifyLikes => 'ကြိုက်နှစ်သက်မှုများ';

  @override
  String get notifyFriendShares => 'သူငယ်ချင်း မျှဝေသော နေရာများ';

  @override
  String get blockedSection => 'ပိတ်ထားသော အသုံးပြုသူများ';

  @override
  String get blockedEmpty => 'မည်သူ့ကိုမျှ မပိတ်ထားပါ။';

  @override
  String get blockedLoadFailed => 'ပိတ်ထားသူများ စာရင်း ယူ၍ မရပါ။';

  @override
  String get unblockedMessage => 'ပိတ်ထားခြင်း ဖြုတ်ပြီးပါပြီ။';

  @override
  String get dataSection => 'သင်၏ data';

  @override
  String get downloadDataTitle => 'ကျွန်ုပ်၏ data ဒေါင်းလုဒ်';

  @override
  String get downloadDataHint => 'ပရိုဖိုင်၊ ပို့စ်၊ ခရီးစဉ်နှင့် ဆက်တင်များကို JSON အဖြစ် ထုတ်ယူသည်။';

  @override
  String get dataExported => 'Data ထုတ်ယူပြီး ကူးယူထားပါသည်။ လုံခြုံသောနေရာတွင် သိမ်းပါ။';

  @override
  String get legalSection => 'အကြောင်း';

  @override
  String get termsTitle => 'အသုံးပြုမှု စည်းကမ်းချက်များ';

  @override
  String get privacyPolicyTitle => 'Privacy မူဝါဒ';

  @override
  String get dangerSection => 'အကောင့်';

  @override
  String get deactivateTitle => 'အကောင့် ယာယီ ပိတ်မည်';

  @override
  String get deactivateHint => 'ပြန်ဝင်သည်အထိ ပရိုဖိုင်ကို ဖျောက်ထားသည်။';

  @override
  String get deactivateConfirmTitle => 'အကောင့် ယာယီ ပိတ်မည်လား။';

  @override
  String get deactivateConfirmMessage => 'ပြန်ဝင်သည်အထိ ပရိုဖိုင်နှင့် ပို့စ်များ ဖျောက်ထားမည်။';

  @override
  String get deleteAccountTitle => 'အကောင့် ဖျက်မည်';

  @override
  String get deleteAccountHint => 'အကောင့်နှင့် data ကို အပြီးတိုင် ဖျက်သည်။ ပြန်ယူ၍ မရပါ။';

  @override
  String get deleteAccountConfirmTitle => 'အကောင့်ကို အပြီးတိုင် ဖျက်မည်လား။';

  @override
  String get deleteAccountConfirmMessage => 'ပရိုဖိုင်၊ ပို့စ်၊ ခရီးစဉ်နှင့် ဆက်တင်များ အပြီးတိုင် ပျက်သွားမည်။';

  @override
  String get settingsSaveFailed => 'သိမ်း၍ မရပါ။ ကွန်ရက် စစ်ပြီး ထပ်စမ်းပါ။';

  @override
  String get accountSignInPrompt => 'အကောင့် ဆက်တင် စီမံရန် အကောင့်ဝင်ပါ။';

  @override
  String get postDetailTitle => 'ပို့စ်';

  @override
  String get routeSection => 'ခရီးစဉ် လမ်းကြောင်း';

  @override
  String get photosSection => 'ဓာတ်ပုံနှင့် ဗီဒီယိုများ';

  @override
  String get noRouteRecord => 'ဤပို့စ်တွင် လမ်းကြောင်း မှတ်တမ်း မပါပါ။';

  @override
  String get premiumTitle => 'Premium';

  @override
  String get premiumSettingsSubtitle => 'ခရီးစဉ် ဓာတ်ပုံ/ဗီဒီယို ပိုထည့်နိုင်၊ အရည်အသွေး ပိုကောင်း';

  @override
  String get premiumHeroBody => 'ခရီးစဉ်ရဲ့ အမှတ်တရတွေ ပိုသိမ်းထားပါ — Premium က ခရီးစဉ်တစ်ခုအတွက် ဓာတ်ပုံ/ဗီဒီယို ကန့်သတ်ချက် ပိုများပါတယ်။';

  @override
  String get premiumCurrentPlan => 'လက်ရှိ အစီအစဉ်';

  @override
  String get premiumStatusPremium => 'Premium ရထားသည်';

  @override
  String get premiumStatusFree => 'အခမဲ့ အစီအစဉ်';

  @override
  String premiumUntil(String date) {
    return 'Premium သက်တမ်း $date အထိ';
  }

  @override
  String get premiumViewPremium => 'Premium ကြည့်မည်';

  @override
  String get premiumRequiredNotice => 'ဤအမှတ်တရ တင်၍ မရပါ — သင့်အစီအစဉ်၏ ခရီးစဉ်လိုက် ကန့်သတ်ချက် ပြည့်သွားပြီ။';

  @override
  String get premiumFreePlan => 'အခမဲ့';

  @override
  String get premiumPremiumPlan => 'Premium';

  @override
  String premiumFreePhotos(int count) {
    return 'ခရီးစဉ်တစ်ခုလျှင် ဓာတ်ပုံ $count ပုံ';
  }

  @override
  String premiumFreeVideos(int count) {
    return 'ခရီးစဉ်တစ်ခုလျှင် ဗီဒီယို $count ခု';
  }

  @override
  String premiumUnlimitedPhotos(int count) {
    return 'ခရီးစဉ်တစ်ခုလျှင် ဓာတ်ပုံ $count ပုံ';
  }

  @override
  String premiumUnlimitedVideos(int count) {
    return 'ခရီးစဉ်တစ်ခုလျှင် ဗီဒီယို $count ခု';
  }

  @override
  String get premiumStandardQuality => 'ဓာတ်ပုံ အရည်အသွေး ပုံမှန်';

  @override
  String get premiumHigherQuality => 'ဓာတ်ပုံ အရည်အသွေး ပိုကောင်း (အရွယ်အစား မလျှော့)';

  @override
  String get premiumManualActivationTitle => 'ဘယ်လို ဖွင့်ရမလဲ';

  @override
  String get premiumManualActivationBody => 'admin/developer ထံမှ ၁ လ၊ ၂ လ သို့မဟုတ် ၃ လ package ဝယ်ပြီး အောက်မှာ package code ထည့်ပါ — Premium ချက်ချင်း စတင်ပြီး ရှိပြီးသား သက်တမ်းပေါ် ထပ်ပေါင်းပေးမည်။';

  @override
  String get premiumLoginPrompt => 'သင့် Premium အခြေအနေကို ကြည့်ရန်နှင့် အကောင့်တွင် Premium ဖွင့်ရန် အကောင့်ဝင်ပါ။';

  @override
  String get premiumOfflineNote => 'ဒီဖုန်းမှာ နောက်ဆုံး သိမ်းထားတဲ့ ဈေးနှုန်းနှင့် အခြေအနေကို ပြထားသည်။ အသစ်ကြည့်ရန် internet ချိတ်ပါ။';

  @override
  String get premiumPriceNote => 'Package ဈေးနှုန်းနှင့် ခရီးစဉ်လိုက် ကန့်သတ်ချက်များကို admin က သတ်မှတ်ထားပြီး ပြောင်းနိုင်သည်။ ဤနေရာတွင် ပြထားသည်မှာ server မှ နောက်ဆုံး တန်ဖိုးများဖြစ်သည်။';

  @override
  String get premiumLimitTitle => 'အခမဲ့ အကန့်အသတ် ပြည့်သွားပြီ';

  @override
  String premiumLimitPhotoBody(int count, int premiumCount) {
    return 'အခမဲ့ ခရီးစဉ်တွင် ဓာတ်ပုံ $count ပုံအထိပဲ ထည့်နိုင်သည်။ Premium ယူရင် ခရီးစဉ်တစ်ခုလျှင် ဓာတ်ပုံ $premiumCount ပုံအထိ ထည့်နိုင်မည်။';
  }

  @override
  String premiumLimitVideoBody(int count, int premiumCount) {
    return 'အခမဲ့ ခရီးစဉ်တွင် ဗီဒီယို $count ခုအထိပဲ ထည့်နိုင်သည်။ Premium ယူရင် ခရီးစဉ်တစ်ခုလျှင် ဗီဒီယို $premiumCount ခုအထိ ထည့်နိုင်မည်။';
  }

  @override
  String get premiumPackagesTitle => 'Package များ';

  @override
  String premiumPackageMonths(int months) {
    return '$months လ package';
  }

  @override
  String premiumPackageMonthsPlural(int months) {
    return '$months လ package';
  }

  @override
  String get premiumRedeemTitle => 'Package code ထည့်ပါ';

  @override
  String get premiumRedeemHint => 'TN-XXXX-XXXX-XXXX';

  @override
  String get premiumRedeemButton => 'Premium ဖွင့်မည်';

  @override
  String premiumRedeemSuccess(String date) {
    return 'Premium ကို $date အထိ ဖွင့်ပြီးပါပြီ။';
  }

  @override
  String get premiumRedeemInvalid => 'Package code မတွေ့ပါ။ Code ကို စစ်ပြီး ထပ်ကြိုးစားပါ။';

  @override
  String get premiumRedeemUsed => 'ဒီ package code ကို သုံးပြီးသားဖြစ်သည်။';

  @override
  String get premiumRedeemError => 'ဖွင့်၍ မရပါ။ Internet စစ်ပြီး ထပ်ကြိုးစားပါ။';

  @override
  String get premiumBuyTitle => 'Premium ဝယ်မည်';

  @override
  String get premiumBuyBody => 'Package ရွေးပြီး အောက်က KPay / WavePay နံပါတ်ကို ငွေလွှဲပါ၊ ပြီးရင် ဝယ်ယူမှုတောင်းဆိုချက် ပို့ပါ။ Admin က ငွေလွှဲ စစ်ပြီး အတည်ပြုပြီးမှ Premium စပါမယ်။';

  @override
  String premiumPayTo(String method, String phone) {
    return '$method ဖြင့် ငွေချေရန်: $phone';
  }

  @override
  String get premiumPayerPhone => 'သင့် KPay/WavePay ဖုန်းနံပါတ် (မထည့်လည်းရ)';

  @override
  String get premiumTxnRef => 'Transaction ID / နောက်ဆုံးဂဏန်းများ (မထည့်လည်းရ)';

  @override
  String get premiumSendRequest => 'ဝယ်ယူမှု တောင်းဆိုချက် ပို့မည်';

  @override
  String get premiumRequestSent => 'တောင်းဆိုချက် ပို့ပြီးပါပြီ။ Admin အတည်ပြုပြီးမှ Premium စပါမယ်။';

  @override
  String get premiumRequestError => 'တောင်းဆိုချက် မပို့နိုင်ပါ။ Internet စစ်ပြီး ပြန်ကြိုးစားပါ။';

  @override
  String get premiumRequestPendingExists => 'စောင့်ဆိုင်းနေတဲ့ တောင်းဆိုချက် ရှိပြီးသားပါ။ အသစ်ပို့ချင်ရင် အရင် ပယ်ဖျက်ပါ။';

  @override
  String get premiumCancelRequest => 'တောင်းဆိုချက် ပယ်ဖျက်မည်';

  @override
  String premiumRequestPending(String summary) {
    return 'အတည်ပြုရန် စောင့်နေသည်: $summary။ Admin က ငွေလွှဲ စစ်ပြီးမှ Premium စပါမယ်။';
  }

  @override
  String premiumRequestApproved(String date) {
    return 'ဝယ်ယူမှု အတည်ပြုပြီး — Premium $date အထိ။';
  }

  @override
  String get premiumRequestRejected => 'နောက်ဆုံး တောင်းဆိုချက် အတည်မပြုပါ။ ငွေလွှဲ ပြန်စစ်ပြီး တောင်းဆိုချက် အသစ် ပို့ပါ။';

  @override
  String get premiumPhoneCopied => 'ဖုန်းနံပါတ် ကူးယူပြီးပါပြီ။';

  @override
  String get premiumPlanLimitTitle => 'Premium ကန့်သတ်ချက် ပြည့်သွားပြီ';

  @override
  String premiumPlanLimitPhotoBody(int count) {
    return 'Premium ခရီးစဉ်တွင် ဓာတ်ပုံ $count ပုံအထိပဲ ထည့်နိုင်သည်။ နောက်တစ်ပုံ ထည့်ရန် တစ်ပုံ ဖယ်ပါ။';
  }

  @override
  String premiumPlanLimitVideoBody(int count) {
    return 'Premium ခရီးစဉ်တွင် ဗီဒီယို $count ခုအထိပဲ ထည့်နိုင်သည်။ နောက်တစ်ခု ထည့်ရန် တစ်ခုဖယ်ပါ။';
  }

  @override
  String get postSettingsTitle => 'ပို့စ် ဆက်တင်';

  @override
  String get postSettingsSubtitle => 'Timeline မှာ ပြမည့် ပို့စ်အမျိုးအစား ရွေးပါ။';

  @override
  String get editProfileTitle => 'ပရိုဖိုင် ပြင်မည်';

  @override
  String get savedTripsTitle => 'သိမ်းထားသော ခရီးစဉ်များ';

  @override
  String get myChoicesTripsTitle => 'ကျွန်ုပ်ရွေးထားသော ခရီးစဉ်';

  @override
  String get ybsLinesTitle => 'YBS ယာဉ်လိုင်းများ';

  @override
  String get ybsChooseLineTitle => 'YBS လိုင်းရွေးရန်';

  @override
  String get pickPlaceOnMapTitle => 'မြေပုံပေါ်မှာ နေရာရွေးရန်';

  @override
  String get selectedTripsTitle => 'ရွေးထားသော ခရီးစဉ်များ';

  @override
  String get savedPlacesTitle => 'မှတ်ထားသော နေရာများ';

  @override
  String get createStoryTitle => 'Story ဖန်တီးမည်';

  @override
  String get liveRouteTitle => 'Live လမ်းကြောင်း';

  @override
  String get tripReplayTitle => 'ခရီးပြန်ကြည့်';

  @override
  String directionsToTitle(String name) {
    return '$name သို့ လမ်းညွှန်';
  }

  @override
  String get videoJobTitle => 'ဗီဒီယို ဖန်တီးမည်';

  @override
  String get videoJobBody => 'ဒီခရီးကို လမ်းကြောင်း၊ ဓာတ်ပုံ၊ video ပါတဲ့ မျှဝေနိုင်သော ဗီဒီယိုအဖြစ် ပြောင်းပါ။';

  @override
  String get videoJobStandard => 'Standard';

  @override
  String get videoJobStandardBody => 'အခမဲ့ · 720p · TravelNote watermark ပါမည်';

  @override
  String get videoJobPremium => 'Premium';

  @override
  String get videoJobPremiumBody => 'HD · watermark မပါ · Premium effects ပါမည်';

  @override
  String get videoJobCreate => 'ဖန်တီးမည်';

  @override
  String get videoJobQueued => 'စောင့်ဆိုင်းနေသည် — render လုပ်ရန် တန်းစီနေသည်…';

  @override
  String get videoJobRendering => 'ဗီဒီယို render လုပ်နေသည်…';

  @override
  String get videoJobReady => 'ဗီဒီယို အဆင်သင့်ဖြစ်ပါပြီ';

  @override
  String get videoJobFailed => 'ဗီဒီယို render မအောင်မြင်ပါ';

  @override
  String get videoJobPending => 'စောင့်ဆိုင်းဆဲ';

  @override
  String get videoJobPendingBody => 'ဒီဖုန်းမှာ သိမ်းထားပါသည်။ Internet ပြန်ရရင် ဒီခရီးအတွက် အလိုအလျောက် ဖန်တီးပေးပါမည်။';

  @override
  String get videoJobRetry => 'ထပ်ကြိုးစားမည်';

  @override
  String get videoJobWatch => 'ကြည့်မည်';

  @override
  String get videoJobShare => 'ဗီဒီယို file မျှဝေမည်';

  @override
  String get videoJobShareDownloading =>
      'မျှဝေရန် ဗီဒီယို file ဒေါင်းလုဒ်လုပ်နေသည်…';

  @override
  String get videoJobLogin => 'ဒီခရီးအတွက် ဗီဒီယို ဖန်တီးရန် အကောင့်ဝင်ပါ။';

  @override
  String get videoJobSavedPending => 'Internet မရှိပါ — Pending အဖြစ် သိမ်းထားပါသည်။ Online ပြန်ဖြစ်ရင် ဖန်တီးပေးပါမည်။';

  @override
  String get videoJobCreateFailed => 'ဗီဒီယို စတင်၍ မရပါ။ ထပ်ကြိုးစားပါ။';

  @override
  String get videoJobPremiumRequired => 'Premium style အတွက် Premium လိုအပ်ပါသည်။';

  @override
  String get videoJobCancelPending => 'Pending ဖျက်မည်';

  @override
  String get videoJobWatermark => 'watermark ပါ';

  @override
  String get videoJobNoWatermark => 'watermark မပါ';

  @override
  String get videoJobHeading => 'ခရီးပြန်ကြည့် မျှဝေမည်';

  @override
  String get videoJobAttachedTitle => 'ခရီး ဗီဒီယို';

  @override
  String get videoJobSave => 'Save';

  @override
  String get videoJobSaveFirst => 'ဗီဒီယို အရင် ဖန်တီးပါ — အဆင်သင့်ဖြစ်ရင် Save က MP4 ကို gallery ထဲ သိမ်းပေးပါမည်။';

  @override
  String get videoJobSavedToGallery => 'ဗီဒီယို gallery ထဲ သိမ်းပြီးပါပြီ';

  @override
  String get videoJobSavePreview => 'Preview ပုံ သိမ်းမည်';

  @override
  String get businessSponsored => 'ကြော်ငြာ';

  @override
  String get businessSectionTitle => 'ကြော်ငြာ လုပ်ငန်းများ';

  @override
  String get businessAdvertiseTitle => 'သင့်လုပ်ငန်းကို ဒီမှာ ကြော်ငြာပါ';

  @override
  String get businessAdvertiseBody => 'ဆိုင်၊ အပန်းဖြေစခန်း၊ KTV၊ စားသောက်ဆိုင်၊ ဟိုတယ်နှင့် ကော်ဖီဆိုင်များ မြေပုံနှင့် Explore တွင် ပေါ်နိုင်ပါသည်။ ကြော်ငြာရန် admin ကို ဆက်သွယ်ပါ (KPay/WavePay)။';

  @override
  String get businessCall => 'ဖုန်းဆက်မည်';

  @override
  String get businessCopyPhone => 'ဖုန်းနံပါတ် ကူးယူမည်';

  @override
  String get businessPhoneCopied => 'ဖုန်းနံပါတ် ကူးယူပြီးပါပြီ။';

  @override
  String get addLocationPhotos => 'ဓာတ်ပုံများ (၆ ပုံအထိ)';

  @override
  String get addLocationVideos => 'ဗီဒီယိုများ (၂ ခုအထိ)';

  @override
  String get addLocationAddPhotos => 'ဓာတ်ပုံ ထည့်မည်';

  @override
  String get addLocationAddVideo => 'ဗီဒီယို ထည့်မည်';

  @override
  String get addLocationAddress => 'လိပ်စာ';

  @override
  String get addLocationAddressHint => 'လိပ်စာ ရိုက်ပါ — pin က အဲဒီနေရာသို့ ရွှေ့မည်';

  @override
  String get addLocationPhone => 'ဖုန်းနံပါတ် (မထည့်လည်းရ)';

  @override
  String get addLocationOpeningHours => 'ဖွင့်ချိန် (ဥပမာ မနက် ၉:၀၀ – ည ၉:၀၀)';

  @override
  String get addLocationCity => 'မြို့';

  @override
  String get addLocationSubmit => 'နေရာ တင်သွင်းမည်';

  @override
  String get addLocationSubmitting => 'တင်နေပါသည်…';

  @override
  String get addLocationLoginRequired => 'နေရာ ထည့်ရန် login ဝင်ပေးပါ။';

  @override
  String get addLocationPending => 'Admin အတည်ပြုရန် တင်သွင်းပြီးပါပြီ။ အတည်ပြုပြီးမှ အားလုံး မြင်ရမည် (pending)။';

  @override
  String get addLocationPublishedPrivate => 'တင်ပြီးပါပြီ — ဤနေရာကို ကိုယ်တိုင်သာ မြင်ရမည်။';

  @override
  String get addLocationPublishedFriends => 'တင်ပြီးပါပြီ — သူငယ်ချင်းများ ယခု မြင်ရမည်။';

  @override
  String get addLocationFailed => 'တင်သွင်းမရပါ။ ကွန်ရက် စစ်ပြီး ထပ်ကြိုးစားပါ။';

  @override
  String get addLocationChecklistTitle => 'အားလုံးအတွက် မတင်မီ စစ်ဆေးရန်';

  @override
  String get addLocationCheckPin => 'မြေပုံပေါ် pin တည်နေရာ စစ်ပြီးပြီ';

  @override
  String get addLocationCheckCategory => 'အမျိုးအစား ရွေးပြီးပြီ';

  @override
  String get addLocationCheckPhoto => 'ဓာတ်ပုံ အနည်းဆုံး ၁ ပုံ ထည့်ပြီးပြီ';

  @override
  String get addLocationCheckHours => 'ဖွင့်ချိန် ဖြည့်ပြီးပြီ';

  @override
  String get addLocationVerifyPinHint => 'မြေပုံကို နှိပ်ပါ၊ GPS သုံးပါ၊ သို့မဟုတ် pin အတည်ပြုရန် ဤအတန်းကို နှိပ်ပါ။';

  @override
  String get addLocationAddressNotFound => 'လိပ်စာ ရှာမတွေ့ပါ — pin ကို မူလနေရာတွင် ထားပါသည်။ မြေပုံပေါ် ရွှေ့နိုင်ပါသည်။';

  @override
  String get addLocationAddressMoved => 'Pin ကို လိပ်စာနေရာသို့ ရွှေ့ပြီးပါပြီ။';

  @override
  String get myPlaceSubmissions => 'ကျွန်ုပ် တင်သွင်းထားသော နေရာများ';

  @override
  String get myPlaceSubmissionsEmpty => 'တင်သွင်းထားသော နေရာ မရှိသေးပါ။';

  @override
  String get placeStatusPending => 'အတည်ပြုရန် စောင့်နေသည်';

  @override
  String get placeStatusApproved => 'အတည်ပြုပြီး';

  @override
  String get placeStatusRejected => 'ငြင်းပယ်ထားသည်';

  @override
  String get placeAdminNote => 'Admin မှတ်ချက်';
  @override
  String get placePhotos => "ဓာတ်ပုံများ";
  @override
  String get noPlacePhotos => "ဓာတ်ပုံ မရှိသေးပါ";
  @override
  String get viewDetails => "အသေးစိတ်";
  @override
  String get directionsAction => "လမ်းညွှန်";
  @override
  String get satelliteMap => "ဂြိုဟ်တုမြေပုံ";
  @override
  String get streetMap => "လမ်းမြေပုံ";
  @override
  String get compassNorth => "သံလိုက်အိမ်မြှောင် — မြောက်အရပ်သို့ ပြန်ရန် နှိပ်ပါ";
  @override
  String get addToTrip => "ခရီးစဉ်ထဲ ထည့်မည်";
  @override
  String get removeFromTrip => "ခရီးစဉ်မှ ဖယ်မည်";

}
