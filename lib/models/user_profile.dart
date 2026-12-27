class UserProfileData {
  const UserProfileData({
    this.displayName = '',
    this.username = '',
    this.bio = '',
    this.city = '',
    this.region = '',
    this.country = '',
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
  final String occupation;
  final String gender;
  final String avatarUrl;
  final String coverUrl;

  bool get isEmpty =>
      displayName.trim().isEmpty && username.trim().isEmpty && bio.trim().isEmpty;

  String get handle => username.trim().isEmpty ? '' : '@${username.trim()}';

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
    occupation: occupation ?? this.occupation,
    gender: gender ?? this.gender,
    avatarUrl: avatarUrl ?? this.avatarUrl,
    coverUrl: coverUrl ?? this.coverUrl,
  );
}
