/// A travel country (နိုင်ငံ) from `GET /api/v1/countries`.
///
/// Myanmar is the default: every city that existed before countries were
/// added belongs to it, and the picker falls back to it when the backend
/// has no country endpoint yet (old backend).
class TravelCountry {
  const TravelCountry({
    required this.id,
    required this.mmName,
    required this.engName,
    this.code = '',
    this.cityCount = 0,
  });

  final String id;
  final String code;
  final String mmName;
  final String engName;
  final int cityCount;

  static const defaultCountryId = 'myanmar';

  static const myanmar = TravelCountry(
    id: defaultCountryId,
    code: 'MM',
    mmName: 'မြန်မာ',
    engName: 'Myanmar',
  );

  /// Bundled pilgrimage countries: always offered in country selects
  /// (see withPilgrimageCountries), even before the backend country
  /// list carries them.
  static const india = TravelCountry(
    id: 'india',
    code: 'IN',
    mmName: 'အိန္ဒိယ',
    engName: 'India',
  );

  static const nepal = TravelCountry(
    id: 'nepal',
    code: 'NP',
    mmName: 'နီပေါ',
    engName: 'Nepal',
  );

  String get displayName => mmName.isNotEmpty ? mmName : engName;

  factory TravelCountry.fromJson(Map<String, dynamic> json) => TravelCountry(
    id: json['id']?.toString() ?? '',
    code: json['code']?.toString() ?? '',
    mmName: json['mmName']?.toString() ?? '',
    engName: json['engName']?.toString() ?? '',
    cityCount: (json['cityCount'] as num?)?.toInt() ?? 0,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': code,
    'mmName': mmName,
    'engName': engName,
    'cityCount': cityCount,
  };

  @override
  bool operator ==(Object other) => other is TravelCountry && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
