class UserProfileData {
  const UserProfileData({
    this.displayName = '',
    this.username = '',
    this.bio = '',
    this.city = '',
    this.region = '',
    this.country = '',
    this.countryId = '',
    this.cityId = '',
    this.occupation = '',
    this.gender = '',
    this.avatarUrl = '',
    this.coverUrl = '',
  });

  const UserProfileData.empty()
    : displayName = '',
      username = '',
      bio = '',
      city = '',
      region = '',
      country = '',
      countryId = '',
      cityId = '',
      occupation = '',
      gender = '',
      avatarUrl = '',
      coverUrl = '';

  factory UserProfileData.fromJson(Map<String, dynamic> json) =>
      UserProfileData(
        displayName: json['displayName']?.toString() ?? json['name']?.toString() ?? '',
        username: json['username']?.toString() ?? '',
        bio: json['bio']?.toString() ?? '',
        city: json['city']?.toString() ?? '',
        region: json['region']?.toString() ?? '',
        country: json['country']?.toString() ?? '',
        countryId: json['countryId']?.toString() ?? '',
        cityId: json['cityId']?.toString() ?? '',
        occupation: json['occupation']?.toString() ?? '',
        gender: json['gender']?.toString() ?? '',
        avatarUrl: json['avatarUrl']?.toString() ?? '',
        coverUrl: json['coverUrl']?.toString() ?? '',
      );

  final String displayName;
  final String username;
  final String bio;
  final String city;
  final String region;
  final String country;
  /// Server catalog ids of the selected country/city (select boxes),
  /// so the server knows exactly where the user is from. The display
  /// names stay in [country]/[city].
  final String countryId;
  final String cityId;
  final String occupation;
  final String gender;
  final String avatarUrl;
  final String coverUrl;

  bool get isEmpty =>
      displayName.trim().isEmpty && username.trim().isEmpty && bio.trim().isEmpty;

  String get handle => username.trim().isEmpty ? '' : '@${username.trim()}';

  /// Compact Facebook-style intro lines shown under the bio on the
  /// profile timeline. Only fields the user actually filled in are
  /// included; [kind] tells the UI which small icon to draw.
  List<({String kind, String text})> get introItems {
    final items = <({String kind, String text})>[];
    if (occupation.trim().isNotEmpty) {
      items.add((kind: 'occupation', text: occupation.trim()));
    }
    if (city.trim().isNotEmpty) {
      items.add((kind: 'city', text: '${city.trim()} တွင် နေသည်'));
    }
    final from = [
      if (region.trim().isNotEmpty) region.trim(),
      if (country.trim().isNotEmpty) country.trim(),
    ].join(', ');
    if (from.isNotEmpty) {
      items.add((kind: 'from', text: '$from မှ'));
    }
    if (gender.trim().isNotEmpty) {
      final label = switch (gender.trim()) {
        'male' => 'ကျား',
        'female' => 'မ',
        'other' => 'အခြား',
        final raw => raw,
      };
      items.add((kind: 'gender', text: label));
    }
    return items;
  }

  String get shortName {
    final name = displayName.trim();
    if (name.isNotEmpty) return name;
    if (username.trim().isNotEmpty) return username.trim();
    return 'ခရီးသည်';
  }

  Map<String, dynamic> toJson() => {
    'displayName': displayName,
    'username': username,
    'bio': bio,
    'city': city,
    'region': region,
    'country': country,
    'countryId': countryId,
    'cityId': cityId,
    'occupation': occupation,
    'gender': gender,
    'avatarUrl': avatarUrl,
    'coverUrl': coverUrl,
  };

  Map<String, dynamic> toApiBody() => {
    'displayName': displayName.trim(),
    'username': username.trim().isEmpty ? null : username.trim().toLowerCase(),
    'bio': bio.trim(),
    'city': city.trim(),
    'region': region.trim(),
    'country': country.trim(),
    'countryId': countryId.trim(),
    'cityId': cityId.trim(),
    'occupation': occupation.trim(),
    'gender': gender.trim(),
    'avatarUrl': _apiPhoto(avatarUrl),
    'coverUrl': _apiPhoto(coverUrl),
  };

  static String? _apiPhoto(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('data:')) {
      return trimmed;
    }
    return null;
  }

  UserProfileData copyWith({
    String? displayName,
    String? username,
    String? bio,
    String? city,
    String? region,
    String? country,
    String? countryId,
    String? cityId,
    String? occupation,
    String? gender,
    String? avatarUrl,
    String? coverUrl,
  }) => UserProfileData(
    displayName: displayName ?? this.displayName,
    username: username ?? this.username,
    bio: bio ?? this.bio,
    city: city ?? this.city,
    region: region ?? this.region,
    country: country ?? this.country,
    countryId: countryId ?? this.countryId,
    cityId: cityId ?? this.cityId,
    occupation: occupation ?? this.occupation,
    gender: gender ?? this.gender,
    avatarUrl: avatarUrl ?? this.avatarUrl,
    coverUrl: coverUrl ?? this.coverUrl,
  );
}

