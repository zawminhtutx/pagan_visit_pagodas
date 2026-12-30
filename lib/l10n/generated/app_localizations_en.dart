// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for en.
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Travel Note';

  @override
  String get language => 'Language';

  @override
  String get languageSubtitle => 'Choose the app language';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get edit => 'Edit';

  @override
  String get share => 'Share';

  @override
  String get all => 'All';

  @override
  String get friends => 'Friends';

  @override
  String get currentLocation => 'Current location';

  @override
  String get currentPlace => 'Current place';

  @override
  String get addPlace => 'Add a place';

  @override
  String placeSaved(String name) {
    return '$name saved.';
  }

  @override
  String get signInWithGoogle => 'Sign in with Google';

  @override
  String get signUpWithGoogle => 'Sign up with Google';

  @override
  String get liveMap => 'Live map';

  @override
  String get pickCity => 'Pick a city';

  @override
  String get addCity => 'Add a city';

  @override
  String get open => 'Open';

  @override
  String get tripInProgress => 'Trip in progress';

  @override
  String get navHome => 'Home';

  @override
  String get navClips => 'Clips';

  @override
  String get navMap => 'Map';

  @override
  String get navExplore => 'Explore';

  @override
  String get navTrip => 'Trip';

  @override
  String get navRecords => 'Records';

  @override
  String cityMapTitle(String city) {
    return '$city map';
  }

  @override
  String cityTripTitle(String city) {
    return '$city trip';
  }

  @override
  String cityRecordsTitle(String city) {
    return '$city records';
  }

  @override
  String cityPlacesTitle(String city) {
    return 'Places to visit in $city';
  }

  @override
  String get traveler => 'Traveler';

  @override
  String get likeSignInPrompt => 'Sign in to like.';

  @override
  String get commentNeedsInternet => 'Internet is required to write a comment.';

  @override
  String get internetRequired =>
      'Internet connection is required. This action only works with internet — please connect and try again.';

  @override
  String get offlineBanner =>
      'You are offline — actions that need internet are unavailable.';

  @override
  String get commentServerOnly => 'Only server posts can be commented on.';

  @override
  String get deletePostTitle => 'Delete this post?';

  @override
  String get offlineSavedPosts => 'Offline  •  Showing saved posts';

  @override
  String get emptyFeed => 'Trip posts will appear here.
Start a trip and finish it to share your journey.';

  @override
  String get post => 'Post';

  @override
  String get shareGreatPlace => 'Share a great place to visit';

  @override
  String get searchByPlaceName => 'Search by place name';

  @override
  String get nearby => 'Nearby';

  @override
  String placeCount(int count) {
    return '$count places';
  }

  @override
  String exploreEmptyCityHint(String city) {
    return 'Add a great place to visit in $city and share it with everyone or with friends. You can add pagodas, restaurants, viewpoints, playgrounds and more.';
  }

  @override
  String get exploreHint => 'Open a place to share it. Search for places you have not visited yet.';

  @override
  String get exploreNoPlaces => 'No places in this city yet. Add a great place to visit and share it with other users or friends.';

  @override
  String mapProgress(String label) {
    return 'Arrived $label';
  }

  @override
  String get mapLongPressHint => 'Long-press the map to select places for directions';

  @override
  String get shareWithWhom => 'Who do you want to share with?';

  @override
  String get writeAsPost => 'Write as a post';

  @override
  String sharedToFriends(String name) {
    return '$name shared with friends.';
  }

  @override
  String sharedToEveryone(String name) {
    return '$name shared with everyone.';
  }

  @override
  String placeUpdated(String name) {
    return '$name updated.';
  }

  @override
  String sharedBy(String name) {
    return 'Shared by  •  $name';
  }

  @override
  String get shareToEveryoneOrFriends => 'Share with everyone / friends';

  @override
  String get editHistory => 'Edit history';

  @override
  String get personalNote => 'Personal note';

  @override
  String get historyAndAbout => 'History and about';

  @override
  String get noHistoryYet => 'No history has been added for this place yet.';

  @override
  String get writeNote => 'Write a note';

  @override
  String get noNoteYet => 'No note yet.';

  @override
  String get visited => 'Visited';

  @override
  String get markVisited => 'Mark as visited';

  @override
  String get markedWantToGo => 'Marked as want to go';

  @override
  String get wantToGo => 'Want to go';

  @override
  String get noLocationYet => 'Location information not available yet';

  @override
  String get location => 'Location';

  @override
  String get wantToGoPeople => 'People who want to go';

  @override
  String get visitedPeople => 'People who have visited';

  @override
  String get enterMyanmarName => 'Please enter the Myanmar name.';

  @override
  String get enterLatLng => 'Please enter latitude and longitude.';

  @override
  String get myanmarNameLabel => 'Myanmar name *';

  @override
  String get englishNameLabel => 'English name';

  @override
  String get latitudeLabel => 'Latitude *';

  @override
  String get longitudeLabel => 'Longitude *';

  @override
  String get tappedPointHint => 'The tapped place is shown on the map. Tap the map to move it.';

  @override
  String get currentPointHint => 'Your current location is shown on the map. Tap the map to move it.';

  @override
  String get historyAboutLabel => 'History / about';

  @override
  String get shareVisibilityLoggedOut => 'Sign in so everyone / friends can see it.';

  @override
  String get addNewPlace => 'Add a new place';

  @override
  String get editPlace => 'Edit place';

  @override
  String get placeKind => 'Place type';

  @override
  String get searchPlaceKind => 'Search types  (coffee, hotel, hospital)';

  @override
  String get noMatchingKind => 'No matching type.';

  @override
  String get settings => 'Settings';

  @override
  String get account => 'Account';

  @override
  String get profile => 'Profile';

  @override
  String get profileSubtitle => 'Edit name, photo and bio';

  @override
  String get hideEmail => 'Hide email';

  @override
  String get hideEmailSubtitle => 'Email is not shown in the profile menu.';

  @override
  String get logOut => 'Log out';

  @override
  String get tripSection => 'Trip';

  @override
  String get autoPauseTitle => 'Auto pause when stopped';

  @override
  String get autoPauseSubtitle => 'Automatically pauses the trip when you stop.';

  @override
  String get keepAwakeTitle => 'Keep screen on';

  @override
  String get keepAwakeSubtitle => 'Prevent the screen from turning off while travelling.';

  @override
  String get voiceGuidanceTitle => 'Voice guidance';

  @override
  String get voiceGuidanceSubtitle =>
      'Announces every 1 km and route turns by voice. Works offline.';

  @override
  String get lastTransport => 'Last selected transport';

  @override
  String get syncOffline => 'Offline. You can keep using the app on your phone.';

  @override
  String get syncOnlineHint => 'Online. Posts will be uploaded/downloaded automatically.';

  @override
  String lastSync(String time) {
    return 'Last sync $time';
  }

  @override
  String get settingsStorageNote => 'Stored on your phone; when signed in, posts are uploaded/downloaded automatically.';

  @override
  String versionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get signUpOrSignIn => 'Sign up / Sign in';

  @override
  String get signupIntro => 'Travel Note is for sharing great places to visit in your city and country with other users and friends. Search for places you have not visited yet — pagodas, restaurants, viewpoints, playgrounds and more — and share them.';

  @override
  String get googleSignInHint => 'Sign in with your Google account. Once signed in, you will not need to sign in again.';

  @override
  String get orEmail => 'or email';


  @override
  String get passwordLabel => 'Password (at least 8 characters)';

  @override
  String get signIn => 'Sign in';

  @override
  String get signUp => 'Sign up';

  @override
  String get signupOfflineNote => 'With internet, posts can be uploaded to the Travel Note server. Without it, they are stored on your phone.';

  @override
  String get logOutOfAccount => 'Log out of account';

  @override
  String get switchAccount => 'Switch account';

  @override
  String get noOtherAccount => 'There is no other account on this phone yet. You can log out completely.';

  @override
  String get tapSavedAccount => 'Tap a saved account to switch to it.';

  @override
  String get currentAccount => 'Current account';

  @override
  String get addAccount => 'Add another account';

  @override
  String get logOutCompletely => 'Log out completely';

  @override
  String get logOutOfThisAccount => 'Log out of this account';

  @override
  String get logOutOfAll => 'Log out of all';

  @override
  String get logOutConfirmTitle => 'Log out?';

  @override
  String get logOutConfirmMessage =>
      'This account will be removed from this phone. You can sign in again anytime.';

  @override
  String get logOutAllConfirmMessage =>
      'All saved accounts will be removed from this phone. You can sign in again anytime.';

  @override
  String get travelPosts => 'Travel posts';

  @override
  String get emptySocialFeed => 'Trip posts will appear here once a trip is finished.';

  @override
  String get pickTravelCountry => 'Pick a travel country';

  @override
  String cityCount(int count) {
    return '$count cities';
  }

  @override
  String get deleteCityTitle => 'Delete city';

  @override
  String deleteCityMessage(String city) {
    return '$city and the records in this city will be deleted.';
  }

  @override
  String get delete => 'Delete';

  @override
  String get pickTripCity => 'Pick a trip city';

  @override
  String get travelCountry => 'Travel country';

  @override
  String get searchCityHint => 'Search cities  (Bagan, Yangon, Inle)';

  @override
  String get searchCountryHint => 'Search countries  (Thailand, ထိုင်း, TH)';

  @override
  String get customCityHint => 'You can add a city that is not in the list yourself and use it on this device.';

  @override
  String get sortedNearestFirst => 'Sorted by nearest to your current location.';

  @override
  String get noCitiesInCountry => 'No cities in this country yet.\nUse “Add a city” below to add one yourself.';

  @override
  String get hasRecommendedTrip => 'Recommended trip included';

  @override
  String get customCityStored => 'Custom city  •  Stored on this device';

  @override
  String get addOwnPlacesHint => 'Add your own places to use it';

  @override
  String get deleteAction => 'Delete';

  @override
  String get enterCityName => 'Please enter the city name.';

  @override
  String get pickLocationOnMap => 'Tap the map to pick a location.';

  @override
  String get editCity => 'Edit city';

  @override
  String get cityNameLabel => 'City name *';

  @override
  String get useCurrentLocation => 'Use current location';

  @override
  String get pickCityCenterHint => 'Tap the map to pick the city centre. It is stored only on this device.';

  @override
  String get autoDetectLocationTitle => 'Auto-select by location';

  @override
  String get autoDetectLocationSubtitle => 'Use GPS to select your country and nearest city automatically. A manual choice is never overridden.';

  @override
  String autoDetectedCity(String city) {
    return 'Selected $city based on your location.';
  }

  @override
  String countryNotAvailableYet(String country) {
    return 'Trip data for $country is not available yet. Keeping your current selection.';
  }

  @override
  String get yourCountry => 'your country';

  @override
  String get startTripFromHere => 'Start a trip';

  @override
  String get startTripFromHereHint => 'From your current location. Finish whenever you choose.';

  @override
  String get startTripButton => 'Start Trip';

  @override
  String get tripReadyTitle => 'Ready to start';

  @override
  String get tripReadyHint => 'Showing where you are now. The trip begins only when you tap Start.';

  @override
  String get startTripNow => 'Start';

  @override
  String get currentLocationLabel => 'Current location';

  @override
  String get tripTitleLabel => 'Trip title';

  @override
  String tripStartedFrom(String place) {
    return 'Started from $place';
  }

  @override
  String get tripNoGpsHint => 'No GPS fix. You can still start; the trip will have no start coordinates.';

  @override
  String defaultFreeTripTitle(String place, String date) {
    return '$place trip • $date';
  }

  @override
  String defaultFreeTripTitleNoPlace(String date) {
    return 'Trip • $date';
  }

  @override
  String get ongoingTrip => 'Ongoing trip';

  @override
  String get elapsedTime => 'Elapsed';

  @override
  String tripStartedAt(String time) {
    return 'Started $time';
  }

  @override
  String get finishTrip => 'Finish';

  @override
  String get finishTripConfirmTitle => 'Finish this trip?';

  @override
  String get finishTripConfirmMessage => 'The end time and place will be saved and the trip added to your history.';

  @override
  String get cancelTrip => 'Cancel Trip';

  @override
  String get cancelTripConfirmTitle => 'Cancel this trip?';

  @override
  String get cancelTripConfirmMessage => 'The trip will stop now and be deleted. It will not be saved as private or public, and will not appear on your timeline.';

  @override
  String get tripFinished => 'Trip finished';

  @override
  String get tripCancelled => 'Trip cancelled';

  @override
  String get tripCancelledLabel => 'Cancelled';

  @override
  String get openTripMap => 'Open Map';

  @override
  String get tripHistoryEmpty => 'No trips yet.';

  @override
  String get tripLogsTitle => 'Trip history';

  @override
  String get routeTripLogsTitle => 'Trips on this route';

  @override
  String get visibilityLabel => 'Visibility';


  @override
  String get tripSyncPending => 'Not synced yet';

  @override
  String get locating => 'Finding your location…';

  @override
  String get tripAlreadyOngoing => 'A trip is already ongoing. Finish or cancel it first.';

  @override
  String get continueTrip => 'Continue';

  @override
  String get deleteTripConfirmTitle => 'Delete this trip record?';

  @override
  String deleteTripConfirmMessage(String name) {
    return '$name and its photos/videos will be deleted.';
  }

  @override
  String get replayTitle => 'Route replay';

  @override
  String get replayHint => 'Watch the route again; your photos and videos appear where you took them.';

  @override
  String get replayNoMedia => 'No photos or videos on this trip yet. The route will replay on its own.';

  @override
  String get replayNoRoute => 'No route track for this trip. Your photos and videos will play in order.';

  @override
  String get replayEmpty => 'No route or photos/videos to replay yet.';

  @override
  String replayMomentCount(int count) {
    return '$count moments';
  }

  @override
  String get replayPhoto => 'Photo';

  @override
  String get replayVideo => 'Video';

  @override
  String get attachFromGallery => 'Attach from gallery';

  @override
  String get replayFinished => 'Replay finished';

  @override
  String get momentAdded => 'Moment added to this trip.';

  @override
  String get galleryAutoTitle => 'Photos & videos from this trip';

  @override
  String get galleryAutoHint => 'Found in your gallery from while you were travelling. Tap − to remove any you do not want in the replay or post.';

  @override
  String get galleryAutoLimitedHint => 'Only selected photos can be checked. You can allow more in Settings, or add the rest manually.';

  @override
  String get galleryAutoDeniedHint => 'Gallery permission is off, so photos taken during the trip cannot be added automatically. You can still attach them manually.';

  @override
  String galleryAutoAdded(int count) {
    return '$count gallery moments added to this trip.';
  }

  @override
  String get galleryAutoTruncated => 'Only the first photos/videos are shown; attach any others manually.';
  @override
  String get statsTitle => 'Your travels so far';

  @override
  String get statsTotalKm => 'Total distance';

  @override
  String get statsCitiesVisited => 'Cities visited';

  @override
  String get statsCountriesVisited => 'Countries visited';

  @override
  String get statsTrips => 'Trips finished';

  @override
  String get statsEmptyHint => 'Finish your first trip and your totals will grow here.';

  @override
  String get statsOfflineNote => 'Showing totals from this device. Connect to sync with the server.';

  @override
  String get tripSettingsTitle => 'Trip settings';

  @override
  String get tripTitleHint => 'Leave empty to use the default title';

  @override
  String get tripActivityLabel => 'Transport type';

  @override
  String get liveShareLabel => 'Live share';

  @override
  String get liveShareHint => 'Share your live location during this trip';

  @override
  String get liveShareSignIn => 'Sign in to use live share.';

  @override
  String get liveShareFailed => 'Live share could not start. Your trip has started.';

  @override
  String get statsByTransportTitle => 'By transport type';

  @override
  String statsPlacesCount(int count) {
    return '$count places';
  }

  @override
  String statsTripsCount(int count) {
    return '$count trips';
  }

  @override
  String get finishShareTitle => 'Share this trip?';

  @override
  String get finishShareHint => 'Choose who can see this trip as a post. Nothing is shared publicly unless you choose Public here.';

  @override
  String get finishSharePublicHint => 'Everyone can see it in the feed and Clips';

  @override
  String get finishShareFriendsHint => 'Only your friends can see it';

  @override
  String get finishSharePrivateHint => 'Only on your own timeline and profile';

  @override
  String get finishShareCaptionLabel => 'Auto-written trip caption';

  @override
  String get finishShareCaptionHint => 'Edit before sharing';

  @override
  String get friendSearchTitle => 'Find friends';

  @override
  String get liveMapYou => 'You';

  @override
  String get tripPickerTitle => 'Choose a trip';

  @override
  String get tripPickerSearchHint => 'Search by trip, route or city';

  @override
  String get tripPickerYourTrips => 'Your trips';

  @override
  String get tripPickerRecommended => 'Recommended routes';

  @override
  String get tripPickerEmpty => 'No trips or routes match. Try another name or city.';

  @override
  String tripPickerPlaces(int count) {
    return '$count places';
  }

  @override
  String get clipPostedNotice => 'Posted to Clips';

  @override
  String get clipReplayHint => 'Tap to watch the route replay with its moments.';

  @override
  String get clipDeleteConfirmTitle => 'Delete this clip?';

  @override
  String get clipDeleteConfirmMessage => 'The clip leaves Clips. Your trip and its replay stay in trip history.';

  @override
  String get clipDeleted => 'Clip deleted.';

  @override
  String get clipDeleteFailed => 'Could not delete the clip. Try again when you are online.';

  @override
  String get clipPrivateNote => 'Only you can see this clip.';

  @override
  String get tripDetailDistance => 'Distance';

  @override
  String get tripDetailDuration => 'Duration';

  @override
  String get tripDetailPaused => 'Paused';

  @override
  String get tripDetailPlacesVisited => 'Places visited';

  @override
  String get tripDetailNoPlaces => 'No places recorded on this trip yet.';

  @override
  String get tripDetailMoments => 'Moments';

  @override
  String get tripDetailTimeline => 'Trip timeline';

  @override
  String get tripDetailNoMoments => 'No photos or videos on this trip yet.';

  @override
  String get tripDetailRouteTrim => 'Route trim';

  @override
  String get shareCardTitle => 'Share this trip';

  @override
  String get shareCardHint => 'Preview your trip summary card before sharing it.';

  @override
  String get shareCardFailed => 'Could not create the share card. Try again.';
  String get recommendedPlacesTitle => 'Recommended places';

  @override
  String get recommendedPlacesSubtitle => 'Hand-picked places across Myanmar';

  @override
  String get recommendedLoginPrompt => 'Log in to see recommended places across Myanmar.';

  @override
  String get recommendedEmpty => 'No recommended places match. Try another city or search.';

  @override
  String get recommendedOffline => 'Offline';

  @override
  String get recommendedLoadError => 'Could not load recommended places. Check your connection and try again.';

  @override
  String get whyVisit => 'Why visit';

  @override
  String get beautyDescription => 'Beauty';

  @override
  String get aboutThisPlace => 'About this place';

  String get backgroundTrackingNote => 'Recording continues in the background. Allow location "Always" so it also survives closing the app.';

  @override

  String mediaPendingCount(int count) {
    return '$count photos/videos waiting to upload';
  }

  @override

  String get mediaUploading => 'Uploading…';

  @override

  String get mediaSyncBlocked => 'Could not upload. It stays on this phone.';

  @override

  String get mediaTooLarge => 'Too large to upload (over 40 MB). It stays on this phone.';

  @override

  String get mediaQueuedNote => 'Saved on this phone. It will upload when you are back online.';

  String get friendsSearchHint => 'Search by name or @username';

  @override
  String get friendsSearchEmpty => 'No one found. Check the spelling, or search their full email.';

  @override
  String get friendsRequestsTitle => 'Friend requests';

  @override
  String get friendsRequestsEmpty => 'No new friend requests.';

  @override
  String get friendsSentTitle => 'Sent requests';

  @override
  String get friendsSentEmpty => 'You have not sent any requests.';

  @override
  String get friendsEmpty => 'No friends yet. Search above or find people from your contacts.';

  @override
  String get friendsSuggestionsTitle => 'People you may know';

  @override
  String get friendsSuggestionsHint => 'Friends from your phone contacts who already use Travel Note.';

  @override
  String get friendsContactsPrivacy => 'Your contacts stay on your phone. Only scrambled codes (hashes) of emails and phone numbers are sent to check who is already here — names and numbers are never uploaded or stored.';

  @override
  String get friendsContactsDenied => 'Contacts permission was not allowed, so suggestions cannot be checked. You can allow it in system Settings.';

  @override
  String get friendsContactsNone => 'None of your contacts are on Travel Note yet.';

  @override
  String get friendsFromContacts => 'In your contacts';

  @override
  String get friendsSignInPrompt => 'Sign in to find friends and see requests.';

  @override
  String friendsRequestSent(String name) {
    return 'Request sent to $name.';
  }

  @override
  String get friendsSettingsTitle => 'Discovery & privacy';

  @override
  String get friendsPhoneLabel => 'Your phone number';

  @override
  String get friendsPhoneHint => '09 123 456 789 — so friends who have your number can find you. It is never shown to anyone.';

  @override
  String get friendsPhoneSaved => 'Phone number saved.';

  @override
  String get friendsPrivateProfile => 'Private profile';

  @override
  String get friendsPrivateProfileHint => 'Hide me from search and contact suggestions. People cannot send me new friend requests.';

  @override
  String get friendsDiscoverable => 'Findable from contacts';

  @override
  String get friendsDiscoverableHint => 'Let people who have my email or phone in their contacts find me as a suggestion.';

  @override
  String get friendsSearchResults => 'Search results';
  String get storyTrimTitle => 'Trim video';

  @override
  String get storyTrimHint => 'Stories can be up to 1 minute. Drag the handles to choose the part to post.';

  @override
  String storyTrimSelected(String start, String end, int seconds) {
    return '$start – $end • ${seconds}s selected';
  }

  @override
  String get storyTrimming => 'Trimming…';

  @override
  String get storyTrimFailed => 'Could not trim this video. Adjust the range and tap Share to try again.';
  String get communityTitle => 'Community';

  @override
  String get communityLoginHint => 'Log in to rate, comment and suggest corrections.';

  @override
  String get communityRatingTitle => 'Rating';

  @override
  String get communityNoRatings => 'No ratings yet. Be the first to rate.';

  @override
  String communityRatingCount(String count) {
    return '$count ratings';
  }

  @override
  String get communityTapToRate => 'Tap a star to rate.';

  @override
  String communityMyRating(String stars) {
    return 'Your rating: $stars stars';
  }

  @override
  String get communityRecommendationsTitle => 'User recommendations';

  @override
  String get communityNoRecommendations => 'No user recommendations yet.';

  @override
  String get communityCommentsTitle => 'Comments';

  @override
  String get communityNoComments => 'No comments yet. Write the first one.';

  @override
  String get communityCommentHint => 'Write a comment…';

  @override
  String get communityUnavailable => 'Not available yet. Please try again later.';

  @override
  String get communitySuggestCorrection => 'Suggest a correction';

  @override
  String get communitySuggestCityCorrection => 'Suggest a city correction';

  @override
  String get communityCorrectionHint => 'An admin reviews every suggestion. It becomes official only after approval.';

  @override
  String get communityFieldName => 'Name';

  @override
  String get communityFieldEngName => 'English name';

  @override
  String get communityFieldDescription => 'Description';

  @override
  String get communityFieldLocationNote => 'Location note';

  @override
  String get communityFieldFrom => 'From';

  @override
  String get communityFieldTo => 'To';

  @override
  String get communityFieldStopsNote => 'Stops note';

  @override
  String get communityFieldReason => 'Reason for the correction';

  @override
  String get communityCorrectionNeedChange => 'Change at least one field and give a reason.';

  @override
  String get communityCorrectionSent => 'Suggestion sent. Thank you — an admin will review it.';

  @override
  String get communityMyProposals => 'My correction suggestions';

  @override
  String get communityMyProposalsSubtitle => 'Suggestions you sent to the admin';

  @override
  String get communityNoProposals => 'You have not suggested any corrections yet.';

  @override
  String get communityStatusPending => 'Pending review';

  @override
  String get communityStatusApproved => 'Approved';

  @override
  String get communityStatusRejected => 'Rejected';

  @override
  String get communityTargetPlace => 'Place';

  @override
  String get communityTargetCity => 'City';

  @override
  String get communityTargetYbsRoute => 'YBS route';

  @override
  String get communityDeleteCommentTitle => 'Delete this comment?';

  @override
  String get feedbackTitle => 'Send feedback to the developer team';

  @override
  String get feedbackSubtitle => 'Report a problem or suggest an improvement';

  @override
  String get feedbackIntro => 'Tell the developer team what went wrong or what would make the app better. Your app version and device info are attached automatically.';

  @override
  String get feedbackCategory => 'What is this about?';

  @override
  String get feedbackCategoryError => 'Error — something is broken';

  @override
  String get feedbackCategoryUi => 'UI — design and usability';

  @override
  String get feedbackCategoryData => 'Data — wrong or missing information';

  @override
  String get feedbackCategoryOther => 'Other — ideas and suggestions';

  @override
  String get feedbackMessageLabel => 'Your message';

  @override
  String get feedbackMessageHint => 'Describe what happened, and what you expected instead…';

  @override
  String get feedbackAttachHint => 'A screenshot helps the team see the problem. It is optional.';

  @override
  String get feedbackScreenshotAttached => 'Screenshot attached';

  @override
  String get feedbackScreenshotTooLarge => 'That screenshot is too large. Please choose a smaller image.';

  @override
  String get feedbackMessageRequired => 'Please write a message first.';

  @override
  String get feedbackLoginRequired => 'Sign in first so the developer team can follow up on your feedback.';

  @override
  String get feedbackSuccessTitle => 'Feedback sent';

  @override
  String get feedbackSuccessBody => 'Thank you — the developer team will review it. You can check its status below.';

  @override
  String get feedbackErrorOffline => 'Could not send. Check your connection and tap Send feedback again — your message is kept here.';

  @override
  String get feedbackMyTitle => 'My feedback';

  @override
  String get feedbackMyEmpty => 'You have not sent any feedback yet.';

  @override
  String get feedbackStatusNew => 'Received';

  @override
  String get feedbackStatusInProgress => 'In progress';

  @override
  String get feedbackStatusDone => 'Done';

  @override
  String get feedbackStatusRejected => 'Closed';

  @override
  String get notificationsSectionTitle => 'Notifications';

  @override
  String get pushNotificationsTitle => 'Push notifications';

  @override
  String get pushNotificationsSubtitle => 'Get notified about friend requests, shared places and trip activity.';

  @override
  String get pushPermissionDenied => 'Notifications are turned off for this app. Allow them in your phone Settings, then try again.';

  @override
  String get pushUnavailable => 'Push notifications are not set up in this build yet.';

  @override
  String get pushNotificationTitle => 'New notification';

  @override
  String friendsAccepted(String name) => '$name is now your friend.';

  @override
  String get accountSettingsTitle => 'Account settings';

  @override
  String get accountSettingsSubtitle => 'Profile, privacy, notifications and your data';

  @override
  String get profileInfoSection => 'Profile info';

  @override
  String get displayNameLabel => 'Name';

  @override
  String get usernameLabel => 'Username';

  @override
  String get bioLabel => 'Bio';

  @override
  String get emailLabel => 'Email';

  @override
  String get emailReadOnlyHint => 'Email cannot be changed here.';

  @override
  String get profileSaved => 'Profile saved.';

  @override
  String get passwordSection => 'Password & security';

  @override
  String get currentPasswordLabel => 'Current password';

  @override
  String get newPasswordLabel => 'New password';

  @override
  String get confirmPasswordLabel => 'Confirm new password';

  @override
  String get passwordMismatch => 'New passwords do not match.';

  @override
  String get passwordTooShort => 'Use at least 8 characters.';

  @override
  String get passwordChanged => 'Password changed.';

  @override
  String get googlePasswordHint => 'You signed in with Google, so there may be no password to change.';

  @override
  String get privacySection => 'Privacy';

  @override
  String get defaultVisibilityTitle => 'Who can see my posts & trips';

  @override
  String get defaultVisibilityHint => 'Default for new posts and trips. You can change it per post.';

  @override
  String get visibilityPublic => 'Everyone';

  @override
  String get visibilityFriends => 'Friends only';

  @override
  String get visibilityPrivate => 'Only me';

  @override
  String get friendRequestPolicyTitle => 'Who can send me friend requests';

  @override
  String get policyEveryone => 'Everyone';

  @override
  String get policyFriendsOfFriends => 'Friends of friends';

  @override
  String get policyNobody => 'Nobody';

  @override
  String get liveSharingTitle => 'Live location sharing';

  @override
  String get liveSharingHint => 'Allow sharing your live trip location with friends.';

  @override
  String get notifyFriendRequests => 'Friend requests';

  @override
  String get notifyComments => 'Comments';

  @override
  String get notifyLikes => 'Likes';

  @override
  String get notifyFriendShares => 'Places shared by friends';

  @override
  String get blockedSection => 'Blocked users';

  @override
  String get blockedEmpty => 'You have not blocked anyone.';

  @override
  String get blockedLoadFailed => 'Could not load blocked users.';

  @override
  String get unblockedMessage => 'Unblocked.';

  @override
  String get dataSection => 'Your data';

  @override
  String get downloadDataTitle => 'Download my data';

  @override
  String get downloadDataHint => 'Export your profile, posts, trips and settings as JSON.';

  @override
  String get dataExported => 'Data exported and copied. Keep it somewhere safe.';

  @override
  String get legalSection => 'About';

  @override
  String get termsTitle => 'Terms of Service';

  @override
  String get privacyPolicyTitle => 'Privacy Policy';

  @override
  String get dangerSection => 'Account';

  @override
  String get deactivateTitle => 'Deactivate account';

  @override
  String get deactivateHint => 'Hide your profile until you sign in again.';

  @override
  String get deactivateConfirmTitle => 'Deactivate your account?';

  @override
  String get deactivateConfirmMessage => 'Your profile and posts will be hidden until you sign in again.';

  @override
  String get deleteAccountTitle => 'Delete account';

  @override
  String get deleteAccountHint => 'Permanently delete your account and data. This cannot be undone.';

  @override
  String get deleteAccountConfirmTitle => 'Delete your account forever?';

  @override
  String get deleteAccountConfirmMessage => 'Your profile, posts, trips and settings will be permanently deleted.';

  @override
  String get settingsSaveFailed => 'Could not save. Check your connection and try again.';

  @override
  String get accountSignInPrompt => 'Sign in to manage your account settings.';

  @override
  String get postDetailTitle => 'Post';

  @override
  String get routeSection => 'Trip route';

  @override
  String get photosSection => 'Photos & videos';

  @override
  String get noRouteRecord => 'No route record attached to this post.';

  @override
  String get premiumTitle => 'Premium';

  @override
  String get premiumSettingsSubtitle => 'More trip photos & videos, higher quality';

  @override
  String get premiumHeroBody => 'Keep more moments of every trip — Premium raises the per-trip photo and video limits.';

  @override
  String get premiumCurrentPlan => 'Current plan';

  @override
  String get premiumStatusPremium => 'Premium active';

  @override
  String get premiumStatusFree => 'Free plan';

  @override
  String premiumUntil(String date) {
    return 'Premium until $date';
  }

  @override
  String get premiumViewPremium => 'View Premium';

  @override
  String get premiumRequiredNotice => 'This moment could not upload: the per-trip limit for your plan is reached.';

  @override
  String get premiumFreePlan => 'Free';

  @override
  String get premiumPremiumPlan => 'Premium';

  @override
  String premiumFreePhotos(int count) {
    return '$count photos per trip';
  }

  @override
  String premiumFreeVideos(int count) {
    return '$count videos per trip';
  }

  @override
  String premiumUnlimitedPhotos(int count) {
    return '$count photos per trip';
  }

  @override
  String premiumUnlimitedVideos(int count) {
    return '$count videos per trip';
  }

  @override
  String get premiumStandardQuality => 'Standard photo quality';

  @override
  String get premiumHigherQuality => 'Higher photo quality (no downscaling)';

  @override
  String get premiumManualActivationTitle => 'How to activate';

  @override
  String get premiumManualActivationBody => 'Buy a 1, 2 or 3 month package from the admin/developer and enter the package code below — Premium starts right away and stacks on any time you already have.';

  @override
  String get premiumLoginPrompt => 'Sign in to see your Premium status and activate Premium on your account.';

  @override
  String get premiumOfflineNote => 'Showing the last price and status saved on this phone. Connect to the internet to refresh.';

  @override
  String get premiumPriceNote => 'Package prices and per-trip limits are set by the admin and may change; the values shown here are the latest from the server.';

  @override
  String get premiumLimitTitle => 'Free limit reached';

  @override
  String premiumLimitPhotoBody(int count, int premiumCount) {
    return 'Free trips can add up to $count photos per trip. Go Premium for $premiumCount photos per trip.';
  }

  @override
  String premiumLimitVideoBody(int count, int premiumCount) {
    return 'Free trips can add up to $count videos per trip. Go Premium for $premiumCount videos per trip.';
  }

  @override
  String get premiumPackagesTitle => 'Packages';

  @override
  String premiumPackageMonths(int months) {
    return '$months month package';
  }

  @override
  String premiumPackageMonthsPlural(int months) {
    return '$months months package';
  }

  @override
  String get premiumRedeemTitle => 'Enter package code';

  @override
  String get premiumRedeemHint => 'TN-XXXX-XXXX-XXXX';

  @override
  String get premiumRedeemButton => 'Activate Premium';

  @override
  String premiumRedeemSuccess(String date) {
    return 'Premium activated until $date.';
  }

  @override
  String get premiumRedeemInvalid => 'Package code not found. Check the code and try again.';

  @override
  String get premiumRedeemUsed => 'This package code has already been used.';

  @override
  String get premiumRedeemError => 'Could not activate. Check your internet and try again.';

  @override
  String get premiumBuyTitle => 'Buy Premium';

  @override
  String get premiumBuyBody => 'Choose a package, transfer the amount to the KPay or WavePay number below, then send the purchase request. Premium starts after the admin checks the transfer and approves it.';

  @override
  String premiumPayTo(String method, String phone) {
    return 'Pay with $method: $phone';
  }

  @override
  String get premiumPayerPhone => 'Your KPay/WavePay phone (optional)';

  @override
  String get premiumTxnRef => 'Transaction ID / last digits (optional)';

  @override
  String get premiumSendRequest => 'Send purchase request';

  @override
  String get premiumRequestSent => 'Purchase request sent. Premium starts after admin approval.';

  @override
  String get premiumRequestError => 'Could not send the request. Check your internet and try again.';

  @override
  String get premiumRequestPendingExists => 'You already have a pending purchase request. Cancel it first to send a different one.';

  @override
  String get premiumCancelRequest => 'Cancel request';

  @override
  String premiumRequestPending(String summary) {
    return 'Pending approval: $summary. Premium starts after the admin checks your transfer.';
  }

  @override
  String premiumRequestApproved(String date) {
    return 'Purchase approved — Premium until $date.';
  }

  @override
  String get premiumRequestRejected => 'Your last purchase request was not approved. Check the transfer and send a new request.';

  @override
  String get premiumPhoneCopied => 'Phone number copied.';

  @override
  String get premiumPlanLimitTitle => 'Premium limit reached';

  @override
  String premiumPlanLimitPhotoBody(int count) {
    return 'Premium trips can add up to $count photos per trip. Remove a photo to add another.';
  }

  @override
  String premiumPlanLimitVideoBody(int count) {
    return 'Premium trips can add up to $count videos per trip. Remove a video to add another.';
  }

  @override
  String get postSettingsTitle => 'Post settings';

  @override
  String get postSettingsSubtitle => 'Choose which post types show on your timeline.';

  @override
  String get editProfileTitle => 'Edit profile';

  @override
  String get savedTripsTitle => 'Saved Trips';

  @override
  String get myChoicesTripsTitle => 'My Choices Trips';

  @override
  String get ybsLinesTitle => 'YBS bus lines';

  @override
  String get ybsChooseLineTitle => 'Choose a YBS line';

  @override
  String get pickPlaceOnMapTitle => 'Pick a place on the map';

  @override
  String get selectedTripsTitle => 'Selected trips';

  @override
  String get savedPlacesTitle => 'Saved places';

  @override
  String get createStoryTitle => 'Create story';

  @override
  String get liveRouteTitle => 'Live route';

  @override
  String get tripReplayTitle => 'Trip replay';

  @override
  String directionsToTitle(String name) {
    return 'Directions to $name';
  }

  @override
  String get videoJobTitle => 'Create video';

  @override
  String get videoJobBody => 'Turn this trip into a shareable video: route, photos and videos in one film.';

  @override
  String get videoJobStandard => 'Standard';

  @override
  String get videoJobStandardBody => 'Free · 720p · TravelNote watermark';

  @override
  String get videoJobPremium => 'Premium';

  @override
  String get videoJobPremiumBody => 'HD · no watermark · Premium effects';

  @override
  String get videoJobCreate => 'Create';

  @override
  String get videoJobQueued => 'Queued — waiting to render…';

  @override
  String get videoJobRendering => 'Rendering your video…';

  @override
  String get videoJobReady => 'Your video is ready';

  @override
  String get videoJobFailed => 'Video rendering failed';

  @override
  String get videoJobPending => 'Pending';

  @override
  String get videoJobPendingBody => 'Saved on this phone. It will be created automatically for this trip when internet returns.';

  @override
  String get videoJobRetry => 'Retry';

  @override
  String get videoJobWatch => 'Watch';

  @override
  String get videoJobShare => 'Share video file';

  @override
  String get videoJobShareDownloading =>
      'Downloading the video file to share…';

  @override
  String get videoJobLogin => 'Sign in to create a video for this trip.';

  @override
  String get videoJobSavedPending => 'No internet — saved as Pending. It will be created when you are back online.';

  @override
  String get videoJobCreateFailed => 'Could not start the video. Try again.';

  @override
  String get videoJobPremiumRequired => 'The Premium style needs Premium.';

  @override
  String get videoJobCancelPending => 'Cancel pending';

  @override
  String get videoJobWatermark => 'watermark';

  @override
  String get videoJobNoWatermark => 'no watermark';

  @override
  String get videoJobHeading => 'Share your trip replay';

  @override
  String get videoJobAttachedTitle => 'Trip video';

  @override
  String get videoJobSave => 'Save';

  @override
  String get videoJobSaveFirst => 'Create the video first — when it is ready, Save stores the MP4 in your gallery.';

  @override
  String get videoJobSavedToGallery => 'Video saved to gallery';

  @override
  String get videoJobSavePreview => 'Save preview image';

  @override
  String get businessSponsored => 'Sponsored';

  @override
  String get businessSectionTitle => 'Sponsored businesses';

  @override
  String get businessAdvertiseTitle => 'Advertise your business here';

  @override
  String get businessAdvertiseBody => 'Shops, resorts, KTV, restaurants, hotels and cafés can appear on the map and in Explore. Contact the admin to advertise (KPay/WavePay).';

  @override
  String get businessCall => 'Call';

  @override
  String get businessCopyPhone => 'Copy phone number';

  @override
  String get businessPhoneCopied => 'Phone number copied.';

  @override
  String get addLocationPhotos => 'Photos (up to 6)';

  @override
  String get addLocationVideos => 'Videos (up to 2)';

  @override
  String get addLocationAddPhotos => 'Add photos';

  @override
  String get addLocationAddVideo => 'Add video';

  @override
  String get addLocationAddress => 'Address';

  @override
  String get addLocationAddressHint => 'Type the address — the pin moves to it';

  @override
  String get addLocationPhone => 'Phone (optional)';

  @override
  String get addLocationOpeningHours => 'Opening hours (e.g. 9:00 AM – 9:00 PM)';

  @override
  String get addLocationCity => 'City';

  @override
  String get addLocationSubmit => 'Submit place';

  @override
  String get addLocationSubmitting => 'Uploading & submitting…';

  @override
  String get addLocationLoginRequired => 'Please log in to add a place.';

  @override
  String get addLocationPending => 'Submitted for admin approval. It will appear for everyone once approved (pending).';

  @override
  String get addLocationPublishedPrivate => 'Published — only you can see this place.';

  @override
  String get addLocationPublishedFriends => 'Published — your friends can now see this place.';

  @override
  String get addLocationFailed => 'Could not submit. Check your connection and try again.';

  @override
  String get addLocationChecklistTitle => 'Before publishing to everyone';

  @override
  String get addLocationCheckPin => 'Pin location verified on the map';

  @override
  String get addLocationCheckCategory => 'Category selected';

  @override
  String get addLocationCheckPhoto => 'At least 1 photo added';

  @override
  String get addLocationCheckHours => 'Opening hours filled in';

  @override
  String get addLocationVerifyPinHint => 'Tap the map, use GPS, or tap this row to confirm the pin.';

  @override
  String get addLocationAddressNotFound => 'Address not found — pin kept where it is. You can move it on the map.';

  @override
  String get addLocationAddressMoved => 'Pin moved to the address.';

  @override
  String get myPlaceSubmissions => 'My submitted places';

  @override
  String get myPlaceSubmissionsEmpty => 'No submitted places yet.';

  @override
  String get placeStatusPending => 'Pending approval';

  @override
  String get placeStatusApproved => 'Approved';

  @override
  String get placeStatusRejected => 'Rejected';

  @override
  String get placeAdminNote => 'Admin note';
  @override
  String get placePhotos => "Photos";
  @override
  String get noPlacePhotos => "No photos yet";
  @override
  String get viewDetails => "Details";
  @override
  String get directionsAction => "Directions";
  @override
  String get satelliteMap => "Satellite map";
  @override
  String get streetMap => "Street map";
  @override
  String get compassNorth => "Compass — tap for north";
  @override
  String get addToTrip => "Add to trip";
  @override
  String get removeFromTrip => "Remove from trip";

}
