import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_my.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   locale: const Locale('my'),
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built from the application bundle.
/// To configure the locales supported by your app, you will need to edit this
/// file.
///
/// First, open your project's ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('my'),
    Locale('en'),
  ];


  /// No description provided for @{appTitle}.
  ///
  /// In en, this message translates to:
  /// **'Travel Note'**
  String get appTitle;

  /// No description provided for @{language}.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @{languageSubtitle}.
  ///
  /// In en, this message translates to:
  /// **'Choose the app language'**
  String get languageSubtitle;

  /// No description provided for @{cancel}.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @{save}.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @{edit}.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @{share}.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @{all}.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @{friends}.
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get friends;

  /// No description provided for @{currentLocation}.
  ///
  /// In en, this message translates to:
  /// **'Current location'**
  String get currentLocation;

  /// No description provided for @{currentPlace}.
  ///
  /// In en, this message translates to:
  /// **'Current place'**
  String get currentPlace;

  /// No description provided for @{addPlace}.
  ///
  /// In en, this message translates to:
  /// **'Add a place'**
  String get addPlace;

  /// No description provided for @{placeSaved}.
  ///
  /// In en, this message translates to:
  /// **'{name} saved.'**
  String placeSaved(String name);

  /// No description provided for @{signInWithGoogle}.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google'**
  String get signInWithGoogle;

  /// No description provided for @{signUpWithGoogle}.
  ///
  /// In en, this message translates to:
  /// **'Sign up with Google'**
  String get signUpWithGoogle;

  /// No description provided for @{liveMap}.
  ///
  /// In en, this message translates to:
  /// **'Live map'**
  String get liveMap;

  /// No description provided for @{pickCity}.
  ///
  /// In en, this message translates to:
  /// **'Pick a city'**
  String get pickCity;

  /// No description provided for @{addCity}.
  ///
  /// In en, this message translates to:
  /// **'Add a city'**
  String get addCity;

  /// No description provided for @{open}.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @{tripInProgress}.
  ///
  /// In en, this message translates to:
  /// **'Trip in progress'**
  String get tripInProgress;

  /// No description provided for @{navHome}.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @{navClips}.
  ///
  /// In en, this message translates to:
  /// **'Clips'**
  String get navClips;

  /// No description provided for @{navMap}.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get navMap;

  /// No description provided for @{navExplore}.
  ///
  /// In en, this message translates to:
  /// **'Explore'**
  String get navExplore;

  /// No description provided for @{navTrip}.
  ///
  /// In en, this message translates to:
  /// **'Trip'**
  String get navTrip;

  /// No description provided for @{navRecords}.
  ///
  /// In en, this message translates to:
  /// **'Records'**
  String get navRecords;

  /// No description provided for @{cityMapTitle}.
  ///
  /// In en, this message translates to:
  /// **'{city} map'**
  String cityMapTitle(String city);

  /// No description provided for @{cityTripTitle}.
  ///
  /// In en, this message translates to:
  /// **'{city} trip'**
  String cityTripTitle(String city);

  /// No description provided for @{cityRecordsTitle}.
  ///
  /// In en, this message translates to:
  /// **'{city} records'**
  String cityRecordsTitle(String city);

  /// No description provided for @{cityPlacesTitle}.
  ///
  /// In en, this message translates to:
  /// **'Places to visit in {city}'**
  String cityPlacesTitle(String city);

  /// No description provided for @{traveler}.
  ///
  /// In en, this message translates to:
  /// **'Traveler'**
  String get traveler;

  /// No description provided for @{likeSignInPrompt}.
  ///
  /// In en, this message translates to:
  /// **'Sign in to like.'**
  String get likeSignInPrompt;

  /// No description provided for @{commentNeedsInternet}.
  ///
  /// In en, this message translates to:
  /// **'Internet is required to write a comment.'**
  String get commentNeedsInternet;

  /// No description provided for @{internetRequired}.
  ///
  /// In en, this message translates to:
  /// **'Internet connection is required. This action only works with internet — please connect and try again.'**
  String get internetRequired;

  /// No description provided for @{offlineBanner}.
  ///
  /// In en, this message translates to:
  /// **'You are offline — actions that need internet are unavailable.'**
  String get offlineBanner;

  /// No description provided for @{commentServerOnly}.
  ///
  /// In en, this message translates to:
  /// **'Only server posts can be commented on.'**
  String get commentServerOnly;

  /// No description provided for @{deletePostTitle}.
  ///
  /// In en, this message translates to:
  /// **'Delete this post?'**
  String get deletePostTitle;

  /// No description provided for @{offlineSavedPosts}.
  ///
  /// In en, this message translates to:
  /// **'Offline  •  Showing saved posts'**
  String get offlineSavedPosts;

  /// No description provided for @{emptyFeed}.
  ///
  /// In en, this message translates to:
  /// **'Share great places to visit.
Share places around the city — pagodas, restaurants, viewpoints, playgrounds and more — with everyone or with friends.'**
  String get emptyFeed;

  /// No description provided for @{post}.
  ///
  /// In en, this message translates to:
  /// **'Post'**
  String get post;

  /// No description provided for @{shareGreatPlace}.
  ///
  /// In en, this message translates to:
  /// **'Share a great place to visit'**
  String get shareGreatPlace;

  /// No description provided for @{searchByPlaceName}.
  ///
  /// In en, this message translates to:
  /// **'Search by place name'**
  String get searchByPlaceName;

  /// No description provided for @{nearby}.
  ///
  /// In en, this message translates to:
  /// **'Nearby'**
  String get nearby;

  /// No description provided for @{placeCount}.
  ///
  /// In en, this message translates to:
  /// **'{count} places'**
  String placeCount(int count);

  /// No description provided for @{exploreEmptyCityHint}.
  ///
  /// In en, this message translates to:
  /// **'Add a great place to visit in {city} and share it with everyone or with friends. You can add pagodas, restaurants, viewpoints, playgrounds and more.'**
  String exploreEmptyCityHint(String city);

  /// No description provided for @{exploreHint}.
  ///
  /// In en, this message translates to:
  /// **'Open a place to share it. Search for places you have not visited yet.'**
  String get exploreHint;

  /// No description provided for @{exploreNoPlaces}.
  ///
  /// In en, this message translates to:
  /// **'No places in this city yet. Add a great place to visit and share it with other users or friends.'**
  String get exploreNoPlaces;

  /// No description provided for @{mapProgress}.
  ///
  /// In en, this message translates to:
  /// **'Progress {label}'**
  String mapProgress(String label);

  /// No description provided for @{mapLongPressHint}.
  ///
  /// In en, this message translates to:
  /// **'Long-press the map to add a new place'**
  String get mapLongPressHint;

  /// No description provided for @{shareWithWhom}.
  ///
  /// In en, this message translates to:
  /// **'Who do you want to share with?'**
  String get shareWithWhom;

  /// No description provided for @{writeAsPost}.
  ///
  /// In en, this message translates to:
  /// **'Write as a post'**
  String get writeAsPost;

  /// No description provided for @{sharedToFriends}.
  ///
  /// In en, this message translates to:
  /// **'{name} shared with friends.'**
  String sharedToFriends(String name);

  /// No description provided for @{sharedToEveryone}.
  ///
  /// In en, this message translates to:
  /// **'{name} shared with everyone.'**
  String sharedToEveryone(String name);

  /// No description provided for @{placeUpdated}.
  ///
  /// In en, this message translates to:
  /// **'{name} updated.'**
  String placeUpdated(String name);

  /// No description provided for @{sharedBy}.
  ///
  /// In en, this message translates to:
  /// **'Shared by  •  {name}'**
  String sharedBy(String name);

  /// No description provided for @{shareToEveryoneOrFriends}.
  ///
  /// In en, this message translates to:
  /// **'Share with everyone / friends'**
  String get shareToEveryoneOrFriends;

  /// No description provided for @{editHistory}.
  ///
  /// In en, this message translates to:
  /// **'Edit history'**
  String get editHistory;

  /// No description provided for @{personalNote}.
  ///
  /// In en, this message translates to:
  /// **'Personal note'**
  String get personalNote;

  /// No description provided for @{historyAndAbout}.
  ///
  /// In en, this message translates to:
  /// **'History and about'**
  String get historyAndAbout;

  /// No description provided for @{noHistoryYet}.
  ///
  /// In en, this message translates to:
  /// **'No history has been added for this place yet.'**
  String get noHistoryYet;

  /// No description provided for @{writeNote}.
  ///
  /// In en, this message translates to:
  /// **'Write a note'**
  String get writeNote;

  /// No description provided for @{noNoteYet}.
  ///
  /// In en, this message translates to:
  /// **'No note yet.'**
  String get noNoteYet;

  /// No description provided for @{visited}.
  ///
  /// In en, this message translates to:
  /// **'Visited'**
  String get visited;

  /// No description provided for @{markVisited}.
  ///
  /// In en, this message translates to:
  /// **'Mark as visited'**
  String get markVisited;

  /// No description provided for @{markedWantToGo}.
  ///
  /// In en, this message translates to:
  /// **'Marked as want to go'**
  String get markedWantToGo;

  /// No description provided for @{wantToGo}.
  ///
  /// In en, this message translates to:
  /// **'Want to go'**
  String get wantToGo;

  /// No description provided for @{noLocationYet}.
  ///
  /// In en, this message translates to:
  /// **'Location information not available yet'**
  String get noLocationYet;

  /// No description provided for @{location}.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get location;

  /// No description provided for @{wantToGoPeople}.
  ///
  /// In en, this message translates to:
  /// **'People who want to go'**
  String get wantToGoPeople;

  /// No description provided for @{visitedPeople}.
  ///
  /// In en, this message translates to:
  /// **'People who have visited'**
  String get visitedPeople;

  /// No description provided for @{enterMyanmarName}.
  ///
  /// In en, this message translates to:
  /// **'Please enter the Myanmar name.'**
  String get enterMyanmarName;

  /// No description provided for @{enterLatLng}.
  ///
  /// In en, this message translates to:
  /// **'Please enter latitude and longitude.'**
  String get enterLatLng;

  /// No description provided for @{myanmarNameLabel}.
  ///
  /// In en, this message translates to:
  /// **'Myanmar name *'**
  String get myanmarNameLabel;

  /// No description provided for @{englishNameLabel}.
  ///
  /// In en, this message translates to:
  /// **'English name'**
  String get englishNameLabel;

  /// No description provided for @{latitudeLabel}.
  ///
  /// In en, this message translates to:
  /// **'Latitude *'**
  String get latitudeLabel;

  /// No description provided for @{longitudeLabel}.
  ///
  /// In en, this message translates to:
  /// **'Longitude *'**
  String get longitudeLabel;

  /// No description provided for @{tappedPointHint}.
  ///
  /// In en, this message translates to:
  /// **'The tapped place is shown on the map. Tap the map to move it.'**
  String get tappedPointHint;

  /// No description provided for @{currentPointHint}.
  ///
  /// In en, this message translates to:
  /// **'Your current location is shown on the map. Tap the map to move it.'**
  String get currentPointHint;

  /// No description provided for @{historyAboutLabel}.
  ///
  /// In en, this message translates to:
  /// **'History / about'**
  String get historyAboutLabel;

  /// No description provided for @{shareVisibilityLoggedOut}.
  ///
  /// In en, this message translates to:
  /// **'Sign in so everyone / friends can see it.'**
  String get shareVisibilityLoggedOut;

  /// No description provided for @{addNewPlace}.
  ///
  /// In en, this message translates to:
  /// **'Add a new place'**
  String get addNewPlace;

  /// No description provided for @{editPlace}.
  ///
  /// In en, this message translates to:
  /// **'Edit place'**
  String get editPlace;

  /// No description provided for @{placeKind}.
  ///
  /// In en, this message translates to:
  /// **'Place type'**
  String get placeKind;

  /// No description provided for @{searchPlaceKind}.
  ///
  /// In en, this message translates to:
  /// **'Search types  (coffee, hotel, hospital)'**
  String get searchPlaceKind;

  /// No description provided for @{noMatchingKind}.
  ///
  /// In en, this message translates to:
  /// **'No matching type.'**
  String get noMatchingKind;

  /// No description provided for @{settings}.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @{account}.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @{profile}.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @{profileSubtitle}.
  ///
  /// In en, this message translates to:
  /// **'Edit name, photo and bio'**
  String get profileSubtitle;

  /// No description provided for @{hideEmail}.
  ///
  /// In en, this message translates to:
  /// **'Hide email'**
  String get hideEmail;

  /// No description provided for @{hideEmailSubtitle}.
  ///
  /// In en, this message translates to:
  /// **'Email is not shown in the profile menu.'**
  String get hideEmailSubtitle;

  /// No description provided for @{logOut}.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logOut;

  /// No description provided for @{tripSection}.
  ///
  /// In en, this message translates to:
  /// **'Trip'**
  String get tripSection;

  /// No description provided for @{autoPauseTitle}.
  ///
  /// In en, this message translates to:
  /// **'Auto pause when stopped'**
  String get autoPauseTitle;

  /// No description provided for @{autoPauseSubtitle}.
  ///
  /// In en, this message translates to:
  /// **'Automatically pauses the trip when you stop.'**
  String get autoPauseSubtitle;

  /// No description provided for @{keepAwakeTitle}.
  ///
  /// In en, this message translates to:
  /// **'Keep screen on'**
  String get keepAwakeTitle;

  /// No description provided for @{keepAwakeSubtitle}.
  ///
  /// In en, this message translates to:
  /// **'Prevent the screen from turning off while travelling.'**
  String get keepAwakeSubtitle;

  /// No description provided for @{voiceGuidanceTitle}.
  ///
  /// In en, this message translates to:
  /// **'Voice guidance'**
  String get voiceGuidanceTitle;

  /// No description provided for @{voiceGuidanceSubtitle}.
  ///
  /// In en, this message translates to:
  /// **'Announces every 1 km and route turns by voice. Works offline.'**
  String get voiceGuidanceSubtitle;

  /// No description provided for @{lastTransport}.
  ///
  /// In en, this message translates to:
  /// **'Last selected transport'**
  String get lastTransport;

  /// No description provided for @{syncOffline}.
  ///
  /// In en, this message translates to:
  /// **'Offline. You can keep using the app on your phone.'**
  String get syncOffline;

  /// No description provided for @{syncOnlineHint}.
  ///
  /// In en, this message translates to:
  /// **'Online. Posts will be uploaded/downloaded automatically.'**
  String get syncOnlineHint;

  /// No description provided for @{lastSync}.
  ///
  /// In en, this message translates to:
  /// **'Last sync {time}'**
  String lastSync(String time);

  /// No description provided for @{settingsStorageNote}.
  ///
  /// In en, this message translates to:
  /// **'Stored on your phone; when signed in, posts are uploaded/downloaded automatically.'**
  String get settingsStorageNote;

  /// No description provided for @{versionLabel}.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String versionLabel(String version);

  /// No description provided for @{signUpOrSignIn}.
  ///
  /// In en, this message translates to:
  /// **'Sign up / Sign in'**
  String get signUpOrSignIn;

  /// No description provided for @{signupIntro}.
  ///
  /// In en, this message translates to:
  /// **'Travel Note is for sharing great places to visit in your city and country with other users and friends. Search for places you have not visited yet — pagodas, restaurants, viewpoints, playgrounds and more — and share them.'**
  String get signupIntro;

  /// No description provided for @{googleSignInHint}.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your Google account. Once signed in, you will not need to sign in again.'**
  String get googleSignInHint;

  /// No description provided for @{orEmail}.
  ///
  /// In en, this message translates to:
  /// **'or email'**
  String get orEmail;


  /// No description provided for @{passwordLabel}.
  ///
  /// In en, this message translates to:
  /// **'Password (at least 8 characters)'**
  String get passwordLabel;

  /// No description provided for @{signIn}.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @{signUp}.
  ///
  /// In en, this message translates to:
  /// **'Sign up'**
  String get signUp;

  /// No description provided for @{signupOfflineNote}.
  ///
  /// In en, this message translates to:
  /// **'With internet, posts can be uploaded to the Travel Note server. Without it, they are stored on your phone.'**
  String get signupOfflineNote;

  /// No description provided for @{logOutOfAccount}.
  ///
  /// In en, this message translates to:
  /// **'Log out of account'**
  String get logOutOfAccount;

  /// No description provided for @{switchAccount}.
  ///
  /// In en, this message translates to:
  /// **'Switch account'**
  String get switchAccount;

  /// No description provided for @{noOtherAccount}.
  ///
  /// In en, this message translates to:
  /// **'There is no other account on this phone yet. You can log out completely.'**
  String get noOtherAccount;

  /// No description provided for @{tapSavedAccount}.
  ///
  /// In en, this message translates to:
  /// **'Tap a saved account to switch to it.'**
  String get tapSavedAccount;

  /// No description provided for @{currentAccount}.
  ///
  /// In en, this message translates to:
  /// **'Current account'**
  String get currentAccount;

  /// No description provided for @{addAccount}.
  ///
  /// In en, this message translates to:
  /// **'Add another account'**
  String get addAccount;

  /// No description provided for @{logOutCompletely}.
  ///
  /// In en, this message translates to:
  /// **'Log out completely'**
  String get logOutCompletely;

  /// No description provided for @{logOutOfThisAccount}.
  ///
  /// In en, this message translates to:
  /// **'Log out of this account'**
  String get logOutOfThisAccount;

  /// No description provided for @{logOutOfAll}.
  ///
  /// In en, this message translates to:
  /// **'Log out of all'**
  String get logOutOfAll;

  /// No description provided for @{logOutConfirmTitle}.
  ///
  /// In en, this message translates to:
  /// **'Log out?'**
  String get logOutConfirmTitle;

  /// No description provided for @{logOutConfirmMessage}.
  ///
  /// In en, this message translates to:
  /// **'This account will be removed from this phone. You can sign in again anytime.'**
  String get logOutConfirmMessage;

  /// No description provided for @{logOutAllConfirmMessage}.
  ///
  /// In en, this message translates to:
  /// **'All saved accounts will be removed from this phone. You can sign in again anytime.'**
  String get logOutAllConfirmMessage;

  /// No description provided for @{travelPosts}.
  ///
  /// In en, this message translates to:
  /// **'Travel posts'**
  String get travelPosts;

  /// No description provided for @{emptySocialFeed}.
  ///
  /// In en, this message translates to:
  /// **'Share great places to visit. Share pagodas, restaurants, viewpoints, playgrounds and more with everyone or with friends.'**
  String get emptySocialFeed;

  /// No description provided for @{pickTravelCountry}.
  ///
  /// In en, this message translates to:
  /// **'Pick a travel country'**
  String get pickTravelCountry;

  /// No description provided for @{cityCount}.
  ///
  /// In en, this message translates to:
  /// **'{count} cities'**
  String cityCount(int count);

  /// No description provided for @{deleteCityTitle}.
  ///
  /// In en, this message translates to:
  /// **'Delete city'**
  String get deleteCityTitle;

  /// No description provided for @{deleteCityMessage}.
  ///
  /// In en, this message translates to:
  /// **'{city} and the records in this city will be deleted.'**
  String deleteCityMessage(String city);

  /// No description provided for @{delete}.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @{pickTripCity}.
  ///
  /// In en, this message translates to:
  /// **'Pick a trip city'**
  String get pickTripCity;

  /// No description provided for @{travelCountry}.
  ///
  /// In en, this message translates to:
  /// **'Travel country'**
  String get travelCountry;

  /// No description provided for @{searchCityHint}.
  ///
  /// In en, this message translates to:
  /// **'Search cities  (Bagan, Yangon, Inle)'**
  String get searchCityHint;

  /// No description provided for @{searchCountryHint}.
  ///
  /// In en, this message translates to:
  /// **'Search countries  (Thailand, ထိုင်း, TH)'**
  String get searchCountryHint;

  /// No description provided for @{customCityHint}.
  ///
  /// In en, this message translates to:
  /// **'You can add a city that is not in the list yourself and use it on this device.'**
  String get customCityHint;

  /// No description provided for @{sortedNearestFirst}.
  ///
  /// In en, this message translates to:
  /// **'Sorted by nearest to your current location.'**
  String get sortedNearestFirst;

  /// No description provided for @{noCitiesInCountry}.
  ///
  /// In en, this message translates to:
  /// **'No cities in this country yet.
Use “Add a city” below to add one yourself.'**
  String get noCitiesInCountry;

  /// No description provided for @{hasRecommendedTrip}.
  ///
  /// In en, this message translates to:
  /// **'Recommended trip included'**
  String get hasRecommendedTrip;

  /// No description provided for @{customCityStored}.
  ///
  /// In en, this message translates to:
  /// **'Custom city  •  Stored on this device'**
  String get customCityStored;

  /// No description provided for @{addOwnPlacesHint}.
  ///
  /// In en, this message translates to:
  /// **'Add your own places to use it'**
  String get addOwnPlacesHint;

  /// No description provided for @{deleteAction}.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteAction;

  /// No description provided for @{enterCityName}.
  ///
  /// In en, this message translates to:
  /// **'Please enter the city name.'**
  String get enterCityName;

  /// No description provided for @{pickLocationOnMap}.
  ///
  /// In en, this message translates to:
  /// **'Tap the map to pick a location.'**
  String get pickLocationOnMap;

  /// No description provided for @{editCity}.
  ///
  /// In en, this message translates to:
  /// **'Edit city'**
  String get editCity;

  /// No description provided for @{cityNameLabel}.
  ///
  /// In en, this message translates to:
  /// **'City name *'**
  String get cityNameLabel;

  /// No description provided for @{useCurrentLocation}.
  ///
  /// In en, this message translates to:
  /// **'Use current location'**
  String get useCurrentLocation;

  /// No description provided for @{pickCityCenterHint}.
  ///
  /// In en, this message translates to:
  /// **'Tap the map to pick the city centre. It is stored only on this device.'**
  String get pickCityCenterHint;

  /// No description provided for @{autoDetectLocationTitle}.
  ///
  /// In en, this message translates to:
  /// **'Auto-select by location'**
  String get autoDetectLocationTitle;

  /// No description provided for @{autoDetectLocationSubtitle}.
  ///
  /// In en, this message translates to:
  /// **'Use GPS to select your country and nearest city automatically. A manual choice is never overridden.'**
  String get autoDetectLocationSubtitle;

  /// No description provided for @{autoDetectedCity}.
  ///
  /// In en, this message translates to:
  /// **'Selected {city} based on your location.'**
  String autoDetectedCity(String city);

  /// No description provided for @{countryNotAvailableYet}.
  ///
  /// In en, this message translates to:
  /// **'Trip data for {country} is not available yet. Keeping your current selection.'**
  String countryNotAvailableYet(String country);

  /// No description provided for @{yourCountry}.
  ///
  /// In en, this message translates to:
  /// **'your country'**
  String get yourCountry;

  /// No description provided for @{startTripFromHere}.
  ///
  /// In en, this message translates to:
  /// **'Start a trip'**
  String get startTripFromHere;

  /// No description provided for @{startTripFromHereHint}.
  ///
  /// In en, this message translates to:
  /// **'From your current location. Finish whenever you choose.'**
  String get startTripFromHereHint;

  /// No description provided for @{startTripButton}.
  ///
  /// In en, this message translates to:
  /// **'Start Trip'**
  String get startTripButton;

  /// No description provided for @{tripReadyTitle}.
  ///
  /// In en, this message translates to:
  /// **'Ready to start'**
  String get tripReadyTitle;

  /// No description provided for @{tripReadyHint}.
  ///
  /// In en, this message translates to:
  /// **'Showing where you are now. The trip begins only when you tap Start.'**
  String get tripReadyHint;

  /// No description provided for @{startTripNow}.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get startTripNow;

  /// No description provided for @{currentLocationLabel}.
  ///
  /// In en, this message translates to:
  /// **'Current location'**
  String get currentLocationLabel;

  /// No description provided for @{tripTitleLabel}.
  ///
  /// In en, this message translates to:
  /// **'Trip title'**
  String get tripTitleLabel;

  /// No description provided for @{tripStartedFrom}.
  ///
  /// In en, this message translates to:
  /// **'Started from {place}'**
  String tripStartedFrom(String place);

  /// No description provided for @{tripNoGpsHint}.
  ///
  /// In en, this message translates to:
  /// **'No GPS fix. You can still start; the trip will have no start coordinates.'**
  String get tripNoGpsHint;

  /// No description provided for @{defaultFreeTripTitle}.
  ///
  /// In en, this message translates to:
  /// **'{place} trip • {date}'**
  String defaultFreeTripTitle(String place, String date);

  /// No description provided for @{defaultFreeTripTitleNoPlace}.
  ///
  /// In en, this message translates to:
  /// **'Trip • {date}'**
  String defaultFreeTripTitleNoPlace(String date);

  /// No description provided for @{ongoingTrip}.
  ///
  /// In en, this message translates to:
  /// **'Ongoing trip'**
  String get ongoingTrip;

  /// No description provided for @{elapsedTime}.
  ///
  /// In en, this message translates to:
  /// **'Elapsed'**
  String get elapsedTime;

  /// No description provided for @{tripStartedAt}.
  ///
  /// In en, this message translates to:
  /// **'Started {time}'**
  String tripStartedAt(String time);

  /// No description provided for @{finishTrip}.
  ///
  /// In en, this message translates to:
  /// **'Finish trip'**
  String get finishTrip;

  /// No description provided for @{finishTripConfirmTitle}.
  ///
  /// In en, this message translates to:
  /// **'Finish this trip?'**
  String get finishTripConfirmTitle;

  /// No description provided for @{finishTripConfirmMessage}.
  ///
  /// In en, this message translates to:
  /// **'The end time and place will be saved and the trip added to your history.'**
  String get finishTripConfirmMessage;

  /// No description provided for @{cancelTrip}.
  ///
  /// In en, this message translates to:
  /// **'Cancel trip'**
  String get cancelTrip;

  /// No description provided for @{cancelTripConfirmTitle}.
  ///
  /// In en, this message translates to:
  /// **'Cancel this trip?'**
  String get cancelTripConfirmTitle;

  /// No description provided for @{cancelTripConfirmMessage}.
  ///
  /// In en, this message translates to:
  /// **'The trip will stop now and stay in your history as cancelled. You can delete it there.'**
  String get cancelTripConfirmMessage;

  /// No description provided for @{tripFinished}.
  ///
  /// In en, this message translates to:
  /// **'Trip finished'**
  String get tripFinished;

  /// No description provided for @{tripCancelled}.
  ///
  /// In en, this message translates to:
  /// **'Trip cancelled'**
  String get tripCancelled;

  /// No description provided for @{tripCancelledLabel}.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get tripCancelledLabel;

  /// No description provided for @{openTripMap}.
  ///
  /// In en, this message translates to:
  /// **'Open map'**
  String get openTripMap;

  /// No description provided for @{tripHistoryEmpty}.
  ///
  /// In en, this message translates to:
  /// **'No trips yet.'**
  String get tripHistoryEmpty;

  /// No description provided for @{tripLogsTitle}.
  ///
  /// In en, this message translates to:
  /// **'Trip history'**
  String get tripLogsTitle;

  /// No description provided for @{routeTripLogsTitle}.
  ///
  /// In en, this message translates to:
  /// **'Trips on this route'**
  String get routeTripLogsTitle;

  /// No description provided for @{visibilityLabel}.
  ///
  /// In en, this message translates to:
  /// **'Visibility'**
  String get visibilityLabel;


  /// No description provided for @{tripSyncPending}.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get tripSyncPending;

  /// No description provided for @{locating}.
  ///
  /// In en, this message translates to:
  /// **'Finding your location…'**
  String get locating;

  /// No description provided for @{tripAlreadyOngoing}.
  ///
  /// In en, this message translates to:
  /// **'A trip is already ongoing. Finish or cancel it first.'**
  String get tripAlreadyOngoing;

  /// No description provided for @{continueTrip}.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueTrip;

  /// No description provided for @{deleteTripConfirmTitle}.
  ///
  /// In en, this message translates to:
  /// **'Delete this trip record?'**
  String get deleteTripConfirmTitle;

  /// No description provided for @{deleteTripConfirmMessage}.
  ///
  /// In en, this message translates to:
  /// **'{name} and its photos/videos will be deleted.'**
  String deleteTripConfirmMessage(String name);

  /// No description provided for @{replayTitle}.
  ///
  /// In en, this message translates to:
  /// **'Route replay'**
  String get replayTitle;

  /// No description provided for @{replayHint}.
  ///
  /// In en, this message translates to:
  /// **'Watch the route again; your photos and videos appear where you took them.'**
  String get replayHint;

  /// No description provided for @{replayNoMedia}.
  ///
  /// In en, this message translates to:
  /// **'No photos or videos on this trip yet. The route will replay on its own.'**
  String get replayNoMedia;

  /// No description provided for @{replayNoRoute}.
  ///
  /// In en, this message translates to:
  /// **'No route track for this trip. Your photos and videos will play in order.'**
  String get replayNoRoute;

  /// No description provided for @{replayEmpty}.
  ///
  /// In en, this message translates to:
  /// **'No route or photos/videos to replay yet.'**
  String get replayEmpty;

  /// No description provided for @{replayMomentCount}.
  ///
  /// In en, this message translates to:
  /// **'{count} moments'**
  String replayMomentCount(int count);

  /// No description provided for @{replayPhoto}.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get replayPhoto;

  /// No description provided for @{replayVideo}.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get replayVideo;

  /// No description provided for @{attachFromGallery}.
  ///
  /// In en, this message translates to:
  /// **'Attach from gallery'**
  String get attachFromGallery;

  /// No description provided for @{replayFinished}.
  ///
  /// In en, this message translates to:
  /// **'Replay finished'**
  String get replayFinished;

  /// No description provided for @{momentAdded}.
  ///
  /// In en, this message translates to:
  /// **'Moment added to this trip.'**
  String get momentAdded;

  /// No description provided for @{galleryAutoTitle}.
  ///
  /// In en, this message translates to:
  /// **'Photos & videos from this trip'**
  String get galleryAutoTitle;

  /// No description provided for @{galleryAutoHint}.
  ///
  /// In en, this message translates to:
  /// **'Found in your gallery from while you were travelling. Tap − to remove any you do not want in the replay or post.'**
  String get galleryAutoHint;

  /// No description provided for @{galleryAutoLimitedHint}.
  ///
  /// In en, this message translates to:
  /// **'Only selected photos can be checked. You can allow more in Settings, or add the rest manually.'**
  String get galleryAutoLimitedHint;

  /// No description provided for @{galleryAutoDeniedHint}.
  ///
  /// In en, this message translates to:
  /// **'Gallery permission is off, so photos taken during the trip cannot be added automatically. You can still attach them manually.'**
  String get galleryAutoDeniedHint;

  /// No description provided for @{galleryAutoAdded}.
  ///
  /// In en, this message translates to:
  /// **'{count} gallery moments added to this trip.'**
  String galleryAutoAdded(int count);

  /// No description provided for @{galleryAutoTruncated}.
  ///
  /// In en, this message translates to:
  /// **'Only the first photos/videos are shown; attach any others manually.'**
  String get galleryAutoTruncated;


  /// No description provided for @{statsTitle}.
  ///
  /// In en, this message translates to:
  /// **'Your travels so far'**
  String get statsTitle;

  /// No description provided for @{statsTotalKm}.
  ///
  /// In en, this message translates to:
  /// **'Total distance'**
  String get statsTotalKm;

  /// No description provided for @{statsCitiesVisited}.
  ///
  /// In en, this message translates to:
  /// **'Cities visited'**
  String get statsCitiesVisited;

  /// No description provided for @{statsCountriesVisited}.
  ///
  /// In en, this message translates to:
  /// **'Countries visited'**
  String get statsCountriesVisited;

  /// No description provided for @{statsTrips}.
  ///
  /// In en, this message translates to:
  /// **'Trips finished'**
  String get statsTrips;

  /// No description provided for @{statsEmptyHint}.
  ///
  /// In en, this message translates to:
  /// **'Finish your first trip and your totals will grow here.'**
  String get statsEmptyHint;

  /// No description provided for @{statsOfflineNote}.
  ///
  /// In en, this message translates to:
  /// **'Showing totals from this device. Connect to sync with the server.'**
  String get statsOfflineNote;

  /// No description provided for @{tripSettingsTitle}.
  ///
  /// In en, this message translates to:
  /// **'Trip settings'**
  String get tripSettingsTitle;

  /// No description provided for @{tripTitleHint}.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to use the default title'**
  String get tripTitleHint;

  /// No description provided for @{tripActivityLabel}.
  ///
  /// In en, this message translates to:
  /// **'Transport type'**
  String get tripActivityLabel;

  /// No description provided for @{liveShareLabel}.
  ///
  /// In en, this message translates to:
  /// **'Live share'**
  String get liveShareLabel;

  /// No description provided for @{liveShareHint}.
  ///
  /// In en, this message translates to:
  /// **'Share your live location during this trip'**
  String get liveShareHint;

  /// No description provided for @{liveShareSignIn}.
  ///
  /// In en, this message translates to:
  /// **'Sign in to use live share.'**
  String get liveShareSignIn;

  /// No description provided for @{liveShareFailed}.
  ///
  /// In en, this message translates to:
  /// **'Live share could not start. Your trip has started.'**
  String get liveShareFailed;

  /// No description provided for @{statsByTransportTitle}.
  ///
  /// In en, this message translates to:
  /// **'By transport type'**
  String get statsByTransportTitle;

  /// No description provided for @{statsPlacesCount}.
  ///
  /// In en, this message translates to:
  /// **'{count} places'**
  String statsPlacesCount(int count);

  /// No description provided for @{statsTripsCount}.
  ///
  /// In en, this message translates to:
  /// **'{count} trips'**
  String statsTripsCount(int count);

  /// No description provided for @{finishShareTitle}.
  ///
  /// In en, this message translates to:
  /// **'Share this trip?'**
  String get finishShareTitle;

  /// No description provided for @{finishShareHint}.
  ///
  /// In en, this message translates to:
  /// **'Choose who can see this trip as a post. Nothing is shared publicly unless you choose Public here.'**
  String get finishShareHint;

  /// No description provided for @{finishSharePublicHint}.
  ///
  /// In en, this message translates to:
  /// **'Everyone can see it in the feed and Clips'**
  String get finishSharePublicHint;

  /// No description provided for @{finishShareFriendsHint}.
  ///
  /// In en, this message translates to:
  /// **'Only your friends can see it'**
  String get finishShareFriendsHint;

  /// No description provided for @{finishSharePrivateHint}.
  ///
  /// In en, this message translates to:
  /// **'Only on your own timeline and profile'**
  String get finishSharePrivateHint;

  /// No description provided for @{finishShareCaptionLabel}.
  ///
  /// In en, this message translates to:
  /// **'Auto-written trip caption'**
  String get finishShareCaptionLabel;

  /// No description provided for @{finishShareCaptionHint}.
  ///
  /// In en, this message translates to:
  /// **'Edit before sharing'**
  String get finishShareCaptionHint;

  /// No description provided for @{friendSearchTitle}.
  ///
  /// In en, this message translates to:
  /// **'Find friends'**
  String get friendSearchTitle;

  /// No description provided for @{liveMapYou}.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get liveMapYou;

  /// No description provided for @{tripPickerTitle}.
  ///
  /// In en, this message translates to:
  /// **'Choose a trip'**
  String get tripPickerTitle;

  /// No description provided for @{tripPickerSearchHint}.
  ///
  /// In en, this message translates to:
  /// **'Search by trip, route or city'**
  String get tripPickerSearchHint;

  /// No description provided for @{tripPickerYourTrips}.
  ///
  /// In en, this message translates to:
  /// **'Your trips'**
  String get tripPickerYourTrips;

  /// No description provided for @{tripPickerRecommended}.
  ///
  /// In en, this message translates to:
  /// **'Recommended routes'**
  String get tripPickerRecommended;

  /// No description provided for @{tripPickerEmpty}.
  ///
  /// In en, this message translates to:
  /// **'No trips or routes match. Try another name or city.'**
  String get tripPickerEmpty;

  /// No description provided for @{tripPickerPlaces}.
  ///
  /// In en, this message translates to:
  /// **'{count} places'**
  String tripPickerPlaces(int count);

  /// No description provided for @{clipPostedNotice}.
  ///
  /// In en, this message translates to:
  /// **'Posted to Clips'**
  String get clipPostedNotice;

  /// No description provided for @{clipReplayHint}.
  ///
  /// In en, this message translates to:
  /// **'Tap to watch the route replay with its moments.'**
  String get clipReplayHint;

  /// No description provided for @{clipDeleteConfirmTitle}.
  ///
  /// In en, this message translates to:
  /// **'Delete this clip?'**
  String get clipDeleteConfirmTitle;

  /// No description provided for @{clipDeleteConfirmMessage}.
  ///
  /// In en, this message translates to:
  /// **'The clip leaves Clips. Your trip and its replay stay in trip history.'**
  String get clipDeleteConfirmMessage;

  /// No description provided for @{clipDeleted}.
  ///
  /// In en, this message translates to:
  /// **'Clip deleted.'**
  String get clipDeleted;

  /// No description provided for @{clipDeleteFailed}.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the clip. Try again when you are online.'**
  String get clipDeleteFailed;

  /// No description provided for @{clipPrivateNote}.
  ///
  /// In en, this message translates to:
  /// **'Only you can see this clip.'**
  String get clipPrivateNote;

  /// No description provided for @{tripDetailDistance}.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get tripDetailDistance;

  /// No description provided for @{tripDetailDuration}.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get tripDetailDuration;

  /// No description provided for @{tripDetailPaused}.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get tripDetailPaused;

  /// No description provided for @{tripDetailPlacesVisited}.
  ///
  /// In en, this message translates to:
  /// **'Places visited'**
  String get tripDetailPlacesVisited;

  /// No description provided for @{tripDetailNoPlaces}.
  ///
  /// In en, this message translates to:
  /// **'No places recorded on this trip yet.'**
  String get tripDetailNoPlaces;

  /// No description provided for @{tripDetailMoments}.
  ///
  /// In en, this message translates to:
  /// **'Moments'**
  String get tripDetailMoments;

  /// No description provided for @{tripDetailTimeline}.
  ///
  /// In en, this message translates to:
  /// **'Trip timeline'**
  String get tripDetailTimeline;

  /// No description provided for @{tripDetailNoMoments}.
  ///
  /// In en, this message translates to:
  /// **'No photos or videos on this trip yet.'**
  String get tripDetailNoMoments;

  /// No description provided for @{tripDetailRouteTrim}.
  ///
  /// In en, this message translates to:
  /// **'Route trim'**
  String get tripDetailRouteTrim;

  /// No description provided for @{shareCardTitle}.
  ///
  /// In en, this message translates to:
  /// **'Share this trip'**
  String get shareCardTitle;

  /// No description provided for @{shareCardHint}.
  ///
  /// In en, this message translates to:
  /// **'Preview your trip summary card before sharing it.'**
  String get shareCardHint;

  /// No description provided for @{shareCardFailed}.
  ///
  /// In en, this message translates to:
  /// **'Could not create the share card. Try again.'**
  String get shareCardFailed;
  /// No description provided for @{recommendedPlacesTitle}.
  ///
  /// In en, this message translates to:
  /// **'Recommended places'**
  String get recommendedPlacesTitle;

  /// No description provided for @{recommendedPlacesSubtitle}.
  ///
  /// In en, this message translates to:
  /// **'Hand-picked places across Myanmar'**
  String get recommendedPlacesSubtitle;

  /// No description provided for @{recommendedLoginPrompt}.
  ///
  /// In en, this message translates to:
  /// **'Log in to see recommended places across Myanmar.'**
  String get recommendedLoginPrompt;

  /// No description provided for @{recommendedEmpty}.
  ///
  /// In en, this message translates to:
  /// **'No recommended places match. Try another city or search.'**
  String get recommendedEmpty;

  /// No description provided for @{recommendedOffline}.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get recommendedOffline;

  /// No description provided for @{recommendedLoadError}.
  ///
  /// In en, this message translates to:
  /// **'Could not load recommended places. Check your connection and try again.'**
  String get recommendedLoadError;

  /// No description provided for @{whyVisit}.
  ///
  /// In en, this message translates to:
  /// **'Why visit'**
  String get whyVisit;

  /// No description provided for @{beautyDescription}.
  ///
  /// In en, this message translates to:
  /// **'Beauty'**
  String get beautyDescription;

  /// No description provided for @{aboutThisPlace}.
  ///
  /// In en, this message translates to:
  /// **'About this place'**
  String get aboutThisPlace;
  /// No description provided for @{backgroundTrackingNote}.
  ///
  /// In en, this message translates to:
  /// **'Recording continues in the background. Allow location "Always" so it also survives closing the app.'**
  String get backgroundTrackingNote;

  /// No description provided for @{mediaPendingCount}.
  ///
  /// In en, this message translates to:
  /// **'{count} photos/videos waiting to upload'**
  String mediaPendingCount(int count);

  /// No description provided for @{mediaUploading}.
  ///
  /// In en, this message translates to:
  /// **'Uploading…'**
  String get mediaUploading;

  /// No description provided for @{mediaSyncBlocked}.
  ///
  /// In en, this message translates to:
  /// **'Could not upload. It stays on this phone.'**
  String get mediaSyncBlocked;

  /// No description provided for @{mediaTooLarge}.
  ///
  /// In en, this message translates to:
  /// **'Too large to upload (over 40 MB). It stays on this phone.'**
  String get mediaTooLarge;

  /// No description provided for @{mediaQueuedNote}.
  ///
  /// In en, this message translates to:
  /// **'Saved on this phone. It will upload when you are back online.'**
  String get mediaQueuedNote;
  /// No description provided for @{friendsSearchHint}.
  ///
  /// In en, this message translates to:
  /// **'Search by name or @username'**
  String get friendsSearchHint;

  /// No description provided for @{friendsSearchEmpty}.
  ///
  /// In en, this message translates to:
  /// **'No one found. Check the spelling, or search their full email.'**
  String get friendsSearchEmpty;

  /// No description provided for @{friendsRequestsTitle}.
  ///
  /// In en, this message translates to:
  /// **'Friend requests'**
  String get friendsRequestsTitle;

  /// No description provided for @{friendsRequestsEmpty}.
  ///
  /// In en, this message translates to:
  /// **'No new friend requests.'**
  String get friendsRequestsEmpty;

  /// No description provided for @{friendsSentTitle}.
  ///
  /// In en, this message translates to:
  /// **'Sent requests'**
  String get friendsSentTitle;

  /// No description provided for @{friendsSentEmpty}.
  ///
  /// In en, this message translates to:
  /// **'You have not sent any requests.'**
  String get friendsSentEmpty;

  /// No description provided for @{friendsEmpty}.
  ///
  /// In en, this message translates to:
  /// **'No friends yet. Search above or find people from your contacts.'**
  String get friendsEmpty;

  /// No description provided for @{friendsSuggestionsTitle}.
  ///
  /// In en, this message translates to:
  /// **'People you may know'**
  String get friendsSuggestionsTitle;

  /// No description provided for @{friendsSuggestionsHint}.
  ///
  /// In en, this message translates to:
  /// **'Friends from your phone contacts who already use Travel Note.'**
  String get friendsSuggestionsHint;

  /// No description provided for @{friendsContactsPrivacy}.
  ///
  /// In en, this message translates to:
  /// **'Your contacts stay on your phone. Only scrambled codes (hashes) of emails and phone numbers are sent to check who is already here — names and numbers are never uploaded or stored.'**
  String get friendsContactsPrivacy;

  /// No description provided for @{friendsContactsDenied}.
  ///
  /// In en, this message translates to:
  /// **'Contacts permission was not allowed, so suggestions cannot be checked. You can allow it in system Settings.'**
  String get friendsContactsDenied;

  /// No description provided for @{friendsContactsNone}.
  ///
  /// In en, this message translates to:
  /// **'None of your contacts are on Travel Note yet.'**
  String get friendsContactsNone;

  /// No description provided for @{friendsFromContacts}.
  ///
  /// In en, this message translates to:
  /// **'In your contacts'**
  String get friendsFromContacts;

  /// No description provided for @{friendsSignInPrompt}.
  ///
  /// In en, this message translates to:
  /// **'Sign in to find friends and see requests.'**
  String get friendsSignInPrompt;

  /// No description provided for @{friendsRequestSent}.
  ///
  /// In en, this message translates to:
  /// **'Request sent to {name}.'**
  String friendsRequestSent(String name);

  /// No description provided for @{friendsSettingsTitle}.
  ///
  /// In en, this message translates to:
  /// **'Discovery & privacy'**
  String get friendsSettingsTitle;

  /// No description provided for @{friendsPhoneLabel}.
  ///
  /// In en, this message translates to:
  /// **'Your phone number'**
  String get friendsPhoneLabel;

  /// No description provided for @{friendsPhoneHint}.
  ///
  /// In en, this message translates to:
  /// **'09 123 456 789 — so friends who have your number can find you. It is never shown to anyone.'**
  String get friendsPhoneHint;

  /// No description provided for @{friendsPhoneSaved}.
  ///
  /// In en, this message translates to:
  /// **'Phone number saved.'**
  String get friendsPhoneSaved;

  /// No description provided for @{friendsPrivateProfile}.
  ///
  /// In en, this message translates to:
  /// **'Private profile'**
  String get friendsPrivateProfile;

  /// No description provided for @{friendsPrivateProfileHint}.
  ///
  /// In en, this message translates to:
  /// **'Hide me from search and contact suggestions. People cannot send me new friend requests.'**
  String get friendsPrivateProfileHint;

  /// No description provided for @{friendsDiscoverable}.
  ///
  /// In en, this message translates to:
  /// **'Findable from contacts'**
  String get friendsDiscoverable;

  /// No description provided for @{friendsDiscoverableHint}.
  ///
  /// In en, this message translates to:
  /// **'Let people who have my email or phone in their contacts find me as a suggestion.'**
  String get friendsDiscoverableHint;

  /// No description provided for @{friendsSearchResults}.
  ///
  /// In en, this message translates to:
  /// **'Search results'**
  String get friendsSearchResults;
  /// No description provided for @{storyTrimTitle}.
  ///
  /// In en, this message translates to:
  /// **'Trim video'**
  String get storyTrimTitle;

  /// No description provided for @{storyTrimHint}.
  ///
  /// In en, this message translates to:
  /// **'Stories can be up to 1 minute. Drag the handles to choose the part to post.'**
  String get storyTrimHint;

  /// No description provided for @{storyTrimSelected}.
  ///
  /// In en, this message translates to:
  /// **'{start} – {end} • {seconds}s selected'**
  String storyTrimSelected(String start, String end, int seconds);

  /// No description provided for @{storyTrimming}.
  ///
  /// In en, this message translates to:
  /// **'Trimming…'**
  String get storyTrimming;

  /// No description provided for @{storyTrimFailed}.
  ///
  /// In en, this message translates to:
  /// **'Could not trim this video. Adjust the range and tap Share to try again.'**
  String get storyTrimFailed;
  /// No description provided for @{communityTitle}.
  ///
  /// In en, this message translates to:
  /// **'Community'**
  String get communityTitle;

  /// No description provided for @{communityLoginHint}.
  ///
  /// In en, this message translates to:
  /// **'Log in to rate, comment and suggest corrections.'**
  String get communityLoginHint;

  /// No description provided for @{communityRatingTitle}.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get communityRatingTitle;

  /// No description provided for @{communityNoRatings}.
  ///
  /// In en, this message translates to:
  /// **'No ratings yet. Be the first to rate.'**
  String get communityNoRatings;

  /// No description provided for @{communityRatingCount}.
  ///
  /// In en, this message translates to:
  /// **'{count} ratings'**
  String communityRatingCount(String count);

  /// No description provided for @{communityTapToRate}.
  ///
  /// In en, this message translates to:
  /// **'Tap a star to rate.'**
  String get communityTapToRate;

  /// No description provided for @{communityMyRating}.
  ///
  /// In en, this message translates to:
  /// **'Your rating: {stars} stars'**
  String communityMyRating(String stars);

  /// No description provided for @{communityRecommendationsTitle}.
  ///
  /// In en, this message translates to:
  /// **'User recommendations'**
  String get communityRecommendationsTitle;

  /// No description provided for @{communityNoRecommendations}.
  ///
  /// In en, this message translates to:
  /// **'No user recommendations yet.'**
  String get communityNoRecommendations;

  /// No description provided for @{communityCommentsTitle}.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get communityCommentsTitle;

  /// No description provided for @{communityNoComments}.
  ///
  /// In en, this message translates to:
  /// **'No comments yet. Write the first one.'**
  String get communityNoComments;

  /// No description provided for @{communityCommentHint}.
  ///
  /// In en, this message translates to:
  /// **'Write a comment…'**
  String get communityCommentHint;

  /// No description provided for @{communityUnavailable}.
  ///
  /// In en, this message translates to:
  /// **'Not available yet. Please try again later.'**
  String get communityUnavailable;

  /// No description provided for @{communitySuggestCorrection}.
  ///
  /// In en, this message translates to:
  /// **'Suggest a correction'**
  String get communitySuggestCorrection;

  /// No description provided for @{communitySuggestCityCorrection}.
  ///
  /// In en, this message translates to:
  /// **'Suggest a city correction'**
  String get communitySuggestCityCorrection;

  /// No description provided for @{communityCorrectionHint}.
  ///
  /// In en, this message translates to:
  /// **'An admin reviews every suggestion. It becomes official only after approval.'**
  String get communityCorrectionHint;

  /// No description provided for @{communityFieldName}.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get communityFieldName;

  /// No description provided for @{communityFieldEngName}.
  ///
  /// In en, this message translates to:
  /// **'English name'**
  String get communityFieldEngName;

  /// No description provided for @{communityFieldDescription}.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get communityFieldDescription;

  /// No description provided for @{communityFieldLocationNote}.
  ///
  /// In en, this message translates to:
  /// **'Location note'**
  String get communityFieldLocationNote;

  /// No description provided for @{communityFieldFrom}.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get communityFieldFrom;

  /// No description provided for @{communityFieldTo}.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get communityFieldTo;

  /// No description provided for @{communityFieldStopsNote}.
  ///
  /// In en, this message translates to:
  /// **'Stops note'**
  String get communityFieldStopsNote;

  /// No description provided for @{communityFieldReason}.
  ///
  /// In en, this message translates to:
  /// **'Reason for the correction'**
  String get communityFieldReason;

  /// No description provided for @{communityCorrectionNeedChange}.
  ///
  /// In en, this message translates to:
  /// **'Change at least one field and give a reason.'**
  String get communityCorrectionNeedChange;

  /// No description provided for @{communityCorrectionSent}.
  ///
  /// In en, this message translates to:
  /// **'Suggestion sent. Thank you — an admin will review it.'**
  String get communityCorrectionSent;

  /// No description provided for @{communityMyProposals}.
  ///
  /// In en, this message translates to:
  /// **'My correction suggestions'**
  String get communityMyProposals;

  /// No description provided for @{communityMyProposalsSubtitle}.
  ///
  /// In en, this message translates to:
  /// **'Suggestions you sent to the admin'**
  String get communityMyProposalsSubtitle;

  /// No description provided for @{communityNoProposals}.
  ///
  /// In en, this message translates to:
  /// **'You have not suggested any corrections yet.'**
  String get communityNoProposals;

  /// No description provided for @{communityStatusPending}.
  ///
  /// In en, this message translates to:
  /// **'Pending review'**
  String get communityStatusPending;

  /// No description provided for @{communityStatusApproved}.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get communityStatusApproved;

  /// No description provided for @{communityStatusRejected}.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get communityStatusRejected;

  /// No description provided for @{communityTargetPlace}.
  ///
  /// In en, this message translates to:
  /// **'Place'**
  String get communityTargetPlace;

  /// No description provided for @{communityTargetCity}.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get communityTargetCity;

  /// No description provided for @{communityTargetYbsRoute}.
  ///
  /// In en, this message translates to:
  /// **'YBS route'**
  String get communityTargetYbsRoute;

  /// No description provided for @{communityDeleteCommentTitle}.
  ///
  /// In en, this message translates to:
  /// **'Delete this comment?'**
  String get communityDeleteCommentTitle;

  /// No description provided for @{feedbackTitle}.
  ///
  /// In en, this message translates to:
  /// **'Send feedback to the developer team'**
  String get feedbackTitle;

  /// No description provided for @{feedbackSubtitle}.
  ///
  /// In en, this message translates to:
  /// **'Report a problem or suggest an improvement'**
  String get feedbackSubtitle;

  /// No description provided for @{feedbackIntro}.
  ///
  /// In en, this message translates to:
  /// **'Tell the developer team what went wrong or what would make the app better. Your app version and device info are attached automatically.'**
  String get feedbackIntro;

  /// No description provided for @{feedbackCategory}.
  ///
  /// In en, this message translates to:
  /// **'What is this about?'**
  String get feedbackCategory;

  /// No description provided for @{feedbackCategoryError}.
  ///
  /// In en, this message translates to:
  /// **'Error — something is broken'**
  String get feedbackCategoryError;

  /// No description provided for @{feedbackCategoryUi}.
  ///
  /// In en, this message translates to:
  /// **'UI — design and usability'**
  String get feedbackCategoryUi;

  /// No description provided for @{feedbackCategoryData}.
  ///
  /// In en, this message translates to:
  /// **'Data — wrong or missing information'**
  String get feedbackCategoryData;

  /// No description provided for @{feedbackCategoryOther}.
  ///
  /// In en, this message translates to:
  /// **'Other — ideas and suggestions'**
  String get feedbackCategoryOther;

  /// No description provided for @{feedbackMessageLabel}.
  ///
  /// In en, this message translates to:
  /// **'Your message'**
  String get feedbackMessageLabel;

  /// No description provided for @{feedbackMessageHint}.
  ///
  /// In en, this message translates to:
  /// **'Describe what happened, and what you expected instead…'**
  String get feedbackMessageHint;

  /// No description provided for @{feedbackAttachHint}.
  ///
  /// In en, this message translates to:
  /// **'A screenshot helps the team see the problem. It is optional.'**
  String get feedbackAttachHint;

  /// No description provided for @{feedbackScreenshotAttached}.
  ///
  /// In en, this message translates to:
  /// **'Screenshot attached'**
  String get feedbackScreenshotAttached;

  /// No description provided for @{feedbackScreenshotTooLarge}.
  ///
  /// In en, this message translates to:
  /// **'That screenshot is too large. Please choose a smaller image.'**
  String get feedbackScreenshotTooLarge;

  /// No description provided for @{feedbackMessageRequired}.
  ///
  /// In en, this message translates to:
  /// **'Please write a message first.'**
  String get feedbackMessageRequired;

  /// No description provided for @{feedbackLoginRequired}.
  ///
  /// In en, this message translates to:
  /// **'Sign in first so the developer team can follow up on your feedback.'**
  String get feedbackLoginRequired;

  /// No description provided for @{feedbackSuccessTitle}.
  ///
  /// In en, this message translates to:
  /// **'Feedback sent'**
  String get feedbackSuccessTitle;

  /// No description provided for @{feedbackSuccessBody}.
  ///
  /// In en, this message translates to:
  /// **'Thank you — the developer team will review it. You can check its status below.'**
  String get feedbackSuccessBody;

  /// No description provided for @{feedbackErrorOffline}.
  ///
  /// In en, this message translates to:
  /// **'Could not send. Check your connection and tap Send feedback again — your message is kept here.'**
  String get feedbackErrorOffline;

  /// No description provided for @{feedbackMyTitle}.
  ///
  /// In en, this message translates to:
  /// **'My feedback'**
  String get feedbackMyTitle;

  /// No description provided for @{feedbackMyEmpty}.
  ///
  /// In en, this message translates to:
  /// **'You have not sent any feedback yet.'**
  String get feedbackMyEmpty;

  /// No description provided for @{feedbackStatusNew}.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get feedbackStatusNew;

  /// No description provided for @{feedbackStatusInProgress}.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get feedbackStatusInProgress;

  /// No description provided for @{feedbackStatusDone}.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get feedbackStatusDone;

  /// No description provided for @{feedbackStatusRejected}.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get feedbackStatusRejected;

  /// **'Notifications'**
  String get notificationsSectionTitle;

  /// **'Push notifications'**
  String get pushNotificationsTitle;

  /// **'Get notified about friend requests, shared places and trip activity.'**
  String get pushNotificationsSubtitle;

  /// **'Notifications are turned off for this app. Allow them in your phone Settings, then try again.'**
  String get pushPermissionDenied;

  /// **'Push notifications are not set up in this build yet.'**
  String get pushUnavailable;

  /// **'New notification'**
  String get pushNotificationTitle;

  /// **'{name} is now your friend.'**
  String friendsAccepted(String name);

  /// **'Account settings'**
  String get accountSettingsTitle;

  /// **'Profile, privacy, notifications and your data'**
  String get accountSettingsSubtitle;

  /// **'Profile info'**
  String get profileInfoSection;

  /// **'Name'**
  String get displayNameLabel;

  /// **'Username'**
  String get usernameLabel;

  /// **'Bio'**
  String get bioLabel;

  /// **'Email'**
  String get emailLabel;

  /// **'Email cannot be changed here.'**
  String get emailReadOnlyHint;

  /// **'Profile saved.'**
  String get profileSaved;

  /// **'Password & security'**
  String get passwordSection;

  /// **'Current password'**
  String get currentPasswordLabel;

  /// **'New password'**
  String get newPasswordLabel;

  /// **'Confirm new password'**
  String get confirmPasswordLabel;

  /// **'New passwords do not match.'**
  String get passwordMismatch;

  /// **'Use at least 8 characters.'**
  String get passwordTooShort;

  /// **'Password changed.'**
  String get passwordChanged;

  /// **'You signed in with Google, so there may be no password to change.'**
  String get googlePasswordHint;

  /// **'Privacy'**
  String get privacySection;

  /// **'Who can see my posts & trips'**
  String get defaultVisibilityTitle;

  /// **'Default for new posts and trips. You can change it per post.'**
  String get defaultVisibilityHint;

  /// **'Everyone'**
  String get visibilityPublic;

  /// **'Friends only'**
  String get visibilityFriends;

  /// **'Only me'**
  String get visibilityPrivate;

  /// **'Who can send me friend requests'**
  String get friendRequestPolicyTitle;

  /// **'Everyone'**
  String get policyEveryone;

  /// **'Friends of friends'**
  String get policyFriendsOfFriends;

  /// **'Nobody'**
  String get policyNobody;

  /// **'Live location sharing'**
  String get liveSharingTitle;

  /// **'Allow sharing your live trip location with friends.'**
  String get liveSharingHint;

  /// **'Friend requests'**
  String get notifyFriendRequests;

  /// **'Comments'**
  String get notifyComments;

  /// **'Likes'**
  String get notifyLikes;

  /// **'Places shared by friends'**
  String get notifyFriendShares;

  /// **'Blocked users'**
  String get blockedSection;

  /// **'You have not blocked anyone.'**
  String get blockedEmpty;

  /// **'Could not load blocked users.'**
  String get blockedLoadFailed;

  /// **'Unblocked.'**
  String get unblockedMessage;

  /// **'Your data'**
  String get dataSection;

  /// **'Download my data'**
  String get downloadDataTitle;

  /// **'Export your profile, posts, trips and settings as JSON.'**
  String get downloadDataHint;

  /// **'Data exported and copied. Keep it somewhere safe.'**
  String get dataExported;

  /// **'About'**
  String get legalSection;

  /// **'Terms of Service'**
  String get termsTitle;

  /// **'Privacy Policy'**
  String get privacyPolicyTitle;

  /// **'Account'**
  String get dangerSection;

  /// **'Deactivate account'**
  String get deactivateTitle;

  /// **'Hide your profile until you sign in again.'**
  String get deactivateHint;

  /// **'Deactivate your account?'**
  String get deactivateConfirmTitle;

  /// **'Your profile and posts will be hidden until you sign in again.'**
  String get deactivateConfirmMessage;

  /// **'Delete account'**
  String get deleteAccountTitle;

  /// **'Permanently delete your account and data. This cannot be undone.'**
  String get deleteAccountHint;

  /// **'Delete your account forever?'**
  String get deleteAccountConfirmTitle;

  /// **'Your profile, posts, trips and settings will be permanently deleted.'**
  String get deleteAccountConfirmMessage;

  /// **'Could not save. Check your connection and try again.'**
  String get settingsSaveFailed;

  /// **'Sign in to manage your account settings.'**
  String get accountSignInPrompt;

  /// **'Post'**
  String get postDetailTitle;

  /// **'Trip route'**
  String get routeSection;

  /// **'Photos & videos'**
  String get photosSection;

  /// **'No route record attached to this post.'**
  String get noRouteRecord;

  /// **'Premium'**
  String get premiumTitle;

  /// **'Unlimited trip photos & videos, higher quality'**
  String get premiumSettingsSubtitle;

  /// **'Keep every moment of the trip — no per-trip photo or video limit.'**
  String get premiumHeroBody;

  /// **'Current plan'**
  String get premiumCurrentPlan;

  /// **'Premium active'**
  String get premiumStatusPremium;

  /// **'Free plan'**
  String get premiumStatusFree;

  /// No description provided for @{premiumUntil}.
  ///
  /// In en, this message translates to:
  /// **'Premium until {date}'**
  String premiumUntil(String date);

  /// **'Free'**
  String get premiumFreePlan;

  /// **'Premium'**
  String get premiumPremiumPlan;

  /// No description provided for @{premiumFreePhotos}.
  ///
  /// In en, this message translates to:
  /// **'{count} photos per trip'**
  String premiumFreePhotos(int count);

  /// No description provided for @{premiumFreeVideos}.
  ///
  /// In en, this message translates to:
  /// **'{count} videos per trip'**
  String premiumFreeVideos(int count);

  /// **'Unlimited photos per trip'**
  String premiumUnlimitedPhotos(int count);

  /// **'Unlimited videos per trip'**
  String premiumUnlimitedVideos(int count);

  /// **'Standard photo quality'**
  String get premiumStandardQuality;

  /// **'Higher photo quality (no downscaling)'**
  String get premiumHigherQuality;

  /// **'How to activate'**
  String get premiumManualActivationTitle;

  /// **'Online payment is not available yet. Pay manually and contact the admin/developer — after payment, the admin activates Premium on your account.'**
  String get premiumManualActivationBody;

  /// **'Sign in to see your Premium status and activate Premium on your account.'**
  String get premiumLoginPrompt;

  /// **'Showing the last price and status saved on this phone. Connect to the internet to refresh.'**
  String get premiumOfflineNote;

  /// **'The price and free limits are set by the admin and may change; the values shown here are the latest from the server.'**
  String get premiumPriceNote;

  /// **'Free limit reached'**
  String get premiumLimitTitle;

  /// No description provided for @{premiumLimitPhotoBody}.
  ///
  /// In en, this message translates to:
  /// **'Free trips can add up to {count} photos per trip. Go Premium for unlimited photos and videos.'**
  String premiumLimitPhotoBody(int count, int premiumCount);

  /// No description provided for @{premiumLimitVideoBody}.
  ///
  /// In en, this message translates to:
  /// **'Free trips can add up to {count} videos per trip. Go Premium for unlimited photos and videos.'**
  String premiumLimitVideoBody(int count, int premiumCount);

  /// **'View Premium'**
  String get premiumViewPremium;

  /// **'This moment could not upload: the free per-trip limit is reached. Go Premium for unlimited photos and videos.'**
  String get premiumRequiredNotice;

  String get businessSponsored;

  String get businessSectionTitle;

  String get businessAdvertiseTitle;

  String get businessAdvertiseBody;

  String get businessCall;

  String get businessCopyPhone;

  String get businessPhoneCopied;

  /// No description provided for @{addLocationPhotos}.
  ///
  /// In en, this message translates to:
  /// **'Photos (up to 6)'**
  String get addLocationPhotos;

  /// No description provided for @{addLocationVideos}.
  ///
  /// In en, this message translates to:
  /// **'Videos (up to 2)'**
  String get addLocationVideos;

  /// No description provided for @{addLocationAddPhotos}.
  ///
  /// In en, this message translates to:
  /// **'Add photos'**
  String get addLocationAddPhotos;

  /// No description provided for @{addLocationAddVideo}.
  ///
  /// In en, this message translates to:
  /// **'Add video'**
  String get addLocationAddVideo;

  /// No description provided for @{addLocationAddress}.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get addLocationAddress;

  /// No description provided for @{addLocationAddressHint}.
  ///
  /// In en, this message translates to:
  /// **'Type the address — the pin moves to it'**
  String get addLocationAddressHint;

  /// No description provided for @{addLocationPhone}.
  ///
  /// In en, this message translates to:
  /// **'Phone (optional)'**
  String get addLocationPhone;

  /// No description provided for @{addLocationOpeningHours}.
  ///
  /// In en, this message translates to:
  /// **'Opening hours (e.g. 9:00 AM – 9:00 PM)'**
  String get addLocationOpeningHours;

  /// No description provided for @{addLocationCity}.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get addLocationCity;

  /// No description provided for @{addLocationSubmit}.
  ///
  /// In en, this message translates to:
  /// **'Submit place'**
  String get addLocationSubmit;

  /// No description provided for @{addLocationSubmitting}.
  ///
  /// In en, this message translates to:
  /// **'Uploading & submitting…'**
  String get addLocationSubmitting;

  /// No description provided for @{addLocationLoginRequired}.
  ///
  /// In en, this message translates to:
  /// **'Please log in to add a place.'**
  String get addLocationLoginRequired;

  /// No description provided for @{addLocationPending}.
  ///
  /// In en, this message translates to:
  /// **'Submitted for admin approval. It will appear for everyone once approved (pending).'**
  String get addLocationPending;

  /// No description provided for @{addLocationPublishedPrivate}.
  ///
  /// In en, this message translates to:
  /// **'Published — only you can see this place.'**
  String get addLocationPublishedPrivate;

  /// No description provided for @{addLocationPublishedFriends}.
  ///
  /// In en, this message translates to:
  /// **'Published — your friends can now see this place.'**
  String get addLocationPublishedFriends;

  /// No description provided for @{addLocationFailed}.
  ///
  /// In en, this message translates to:
  /// **'Could not submit. Check your connection and try again.'**
  String get addLocationFailed;

  /// No description provided for @{addLocationChecklistTitle}.
  ///
  /// In en, this message translates to:
  /// **'Before publishing to everyone'**
  String get addLocationChecklistTitle;

  /// No description provided for @{addLocationCheckPin}.
  ///
  /// In en, this message translates to:
  /// **'Pin location verified on the map'**
  String get addLocationCheckPin;

  /// No description provided for @{addLocationCheckCategory}.
  ///
  /// In en, this message translates to:
  /// **'Category selected'**
  String get addLocationCheckCategory;

  /// No description provided for @{addLocationCheckPhoto}.
  ///
  /// In en, this message translates to:
  /// **'At least 1 photo added'**
  String get addLocationCheckPhoto;

  /// No description provided for @{addLocationCheckHours}.
  ///
  /// In en, this message translates to:
  /// **'Opening hours filled in'**
  String get addLocationCheckHours;

  /// No description provided for @{addLocationVerifyPinHint}.
  ///
  /// In en, this message translates to:
  /// **'Tap the map, use GPS, or tap this row to confirm the pin.'**
  String get addLocationVerifyPinHint;

  /// No description provided for @{addLocationAddressNotFound}.
  ///
  /// In en, this message translates to:
  /// **'Address not found — pin kept where it is. You can move it on the map.'**
  String get addLocationAddressNotFound;

  /// No description provided for @{addLocationAddressMoved}.
  ///
  /// In en, this message translates to:
  /// **'Pin moved to the address.'**
  String get addLocationAddressMoved;

  /// No description provided for @{myPlaceSubmissions}.
  ///
  /// In en, this message translates to:
  /// **'My submitted places'**
  String get myPlaceSubmissions;

  /// No description provided for @{myPlaceSubmissionsEmpty}.
  ///
  /// In en, this message translates to:
  /// **'No submitted places yet.'**
  String get myPlaceSubmissionsEmpty;

  /// No description provided for @{placeStatusPending}.
  ///
  /// In en, this message translates to:
  /// **'Pending approval'**
  String get placeStatusPending;

  /// No description provided for @{placeStatusApproved}.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get placeStatusApproved;

  /// No description provided for @{placeStatusRejected}.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get placeStatusRejected;

  /// No description provided for @{placeAdminNote}.
  ///
  /// In en, this message translates to:
  /// **'Admin note'**
  String get placeAdminNote;

  /// No description provided for @{placePhotos}.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get placePhotos;

  /// No description provided for @{noPlacePhotos}.
  ///
  /// In en, this message translates to:
  /// **'No photos yet'**
  String get noPlacePhotos;

  /// No description provided for @{viewDetails}.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get viewDetails;

  /// No description provided for @{directionsAction}.
  ///
  /// In en, this message translates to:
  /// **'Directions'**
  String get directionsAction;

  /// No description provided for @{satelliteMap}.
  ///
  /// In en, this message translates to:
  /// **'Satellite map'**
  String get satelliteMap;

  /// No description provided for @{streetMap}.
  ///
  /// In en, this message translates to:
  /// **'Street map'**
  String get streetMap;

  /// No description provided for @{compassNorth}.
  ///
  /// In en, this message translates to:
  /// **'Compass — tap for north'**
  String get compassNorth;

  /// No description provided for @{addToTrip}.
  ///
  /// In en, this message translates to:
  /// **'Add to trip'**
  String get addToTrip;

  /// No description provided for @{removeFromTrip}.
  ///
  /// In en, this message translates to:
  /// **'Remove from trip'**
  String get removeFromTrip;

}


class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['my', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'my':
      return AppLocalizationsMy();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );

  String get premiumPackagesTitle;

  String premiumPackageMonths(int months);

  String premiumPackageMonthsPlural(int months);

  String get premiumRedeemTitle;

  String get premiumRedeemHint;

  String get premiumRedeemButton;

  String premiumRedeemSuccess(String date);

  String get premiumRedeemInvalid;

  String get premiumRedeemUsed;

  String get premiumRedeemError;

  String get premiumBuyTitle;

  String get premiumBuyBody;

  String premiumPayTo(String method, String phone);

  String get premiumPayerPhone;

  String get premiumTxnRef;

  String get premiumSendRequest;

  String get premiumRequestSent;

  String get premiumRequestError;

  String get premiumRequestPendingExists;

  String get premiumCancelRequest;

  String premiumRequestPending(String summary);

  String premiumRequestApproved(String date);

  String get premiumRequestRejected;

  String get premiumPhoneCopied;

  String get premiumPlanLimitTitle;

  String premiumPlanLimitPhotoBody(int count);

  String premiumPlanLimitVideoBody(int count);

  String get postSettingsTitle;

  String get postSettingsSubtitle;

  String get editProfileTitle;

  String get savedTripsTitle;

  String get myChoicesTripsTitle;

  String get ybsLinesTitle;

  String get ybsChooseLineTitle;

  String get pickPlaceOnMapTitle;

  String get selectedTripsTitle;

  String get savedPlacesTitle;

  String get createStoryTitle;

  String get liveRouteTitle;

  String get tripReplayTitle;

  String directionsToTitle(String name);

  String get videoJobTitle;

  String get videoJobBody;

  String get videoJobStandard;

  String get videoJobStandardBody;

  String get videoJobPremium;

  String get videoJobPremiumBody;

  String get videoJobCreate;

  String get videoJobQueued;

  String get videoJobRendering;

  String get videoJobReady;

  String get videoJobFailed;

  String get videoJobPending;

  String get videoJobPendingBody;

  String get videoJobRetry;

  String get videoJobWatch;

  String get videoJobShare;

  String get videoJobShareDownloading;

  String get videoJobLogin;

  String get videoJobSavedPending;

  String get videoJobCreateFailed;

  String get videoJobPremiumRequired;

  String get videoJobCancelPending;

  String get videoJobWatermark;

  String get videoJobNoWatermark;

  String get videoJobHeading;

  String get videoJobAttachedTitle;

  String get videoJobSave;

  String get videoJobSaveFirst;

  String get videoJobSavedToGallery;

  String get videoJobSavePreview;

}
