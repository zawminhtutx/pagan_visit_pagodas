/// A possible duplicate of a place being published (roadmap item 7).
///
/// Shape from `GET /places/duplicates` and from the `possibleDuplicates`
/// array that `POST /places` may include (warning only, never a block):
/// `{id, mmName, engName, kind, cityId, latitude, longitude, distanceM,
/// matchReasons}`.
class PlaceDuplicate {
  const PlaceDuplicate({
    required this.id,
    required this.mmName,
    required this.engName,
    required this.kind,
    required this.cityId,
    this.latitude,
    this.longitude,
    this.distanceM,
    this.matchReasons = const [],
  });

  factory PlaceDuplicate.fromJson(Map<String, dynamic> json) =>
      PlaceDuplicate(
        id: json['id']?.toString() ?? '',
        mmName: json['mmName']?.toString() ?? '',
        engName: json['engName']?.toString() ?? '',
        kind: json['kind']?.toString() ?? 'other',
        cityId: json['cityId']?.toString() ?? '',
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        distanceM: (json['distanceM'] as num?)?.toDouble(),
        matchReasons: [
          for (final item in json['matchReasons'] as List? ?? const [])
            item.toString(),
        ],
      );

  /// Parse a `duplicates` / `possibleDuplicates` list, skipping junk rows.
  static List<PlaceDuplicate> listFrom(Object? raw) => [
    for (final item in raw as List? ?? const [])
      if (item is Map)
        PlaceDuplicate.fromJson(Map<String, dynamic>.from(item)),
  ];

  final String id;
  final String mmName;
  final String engName;
  final String kind;
  final String cityId;
  final double? latitude;
  final double? longitude;

  /// Distance from the place being published, in metres, when known.
  final double? distanceM;
  final List<String> matchReasons;

  String get displayName => mmName.isNotEmpty ? mmName : engName;

  /// "120 m" / "1.2 km" (မီတာ / ကီလိုမီတာ in Burmese), '' when unknown.
  String distanceLabel({required bool isMy}) {
    final distance = distanceM;
    if (distance == null) return '';
    if (distance < 1000) {
      return isMy ? '${distance.round()} မီတာ' : '${distance.round()} m';
    }
    final km = (distance / 1000).toStringAsFixed(1);
    return isMy ? '$km ကီလိုမီတာ' : '$km km';
  }

  /// Fallback shared-place JSON when fetching the full place fails, so the
  /// duplicate can still be opened from the warning dialog.
  Map<String, dynamic> toSharedJson() => {
    'id': id,
    'mmName': mmName,
    'engName': engName,
    'kind': kind,
    'cityId': cityId,
    'latitude': latitude,
    'longitude': longitude,
  };
}

/// Reasons for `POST /places/:id/report` (နေရာတိုင်ကြားရန် အကြောင်းရင်း).
enum PlaceReportReason {
  spam('spam', 'အမှိုက်ပို့စ်/စပမ်း', 'Spam'),
  duplicate('duplicate', 'နေရာထပ်နေသည်', 'Duplicate place'),
  wrongInfo('wrong_info', 'အချက်အလက်မှား', 'Wrong information'),
  inappropriate('inappropriate', 'မသင့်လျော်', 'Inappropriate'),
  other('other', 'အခြား', 'Other');

  const PlaceReportReason(this.apiValue, this.myLabel, this.enLabel);

  final String apiValue;
  final String myLabel;
  final String enLabel;

  String label({required bool isMy}) => isMy ? myLabel : enLabel;
}
