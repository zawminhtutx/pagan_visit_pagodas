import 'package:bagan_pilgrimage/models/pagoda.dart';
import 'package:bagan_pilgrimage/models/place_kind.dart';

/// One Add Location submission (နေရာအသစ် တင်သွင်းမှု).
///
/// Backend contract:
///   POST /place-submissions {name, kind, cityId?, cityName?,
///     countryId?, lat, lng, description?, phone?, openingHours?,
///     photoUrls: [], videoUrls: [], visibility,
///     locationVerified} -> submission (PUBLIC requires
///     locationVerified:true, 400 otherwise)
///   GET  /place-submissions/mine
///   GET  /place-submissions/approved?cityId=
/// All login-required. PRIVATE/FRIENDS publish immediately to that
/// audience; PUBLIC stays PENDING until an admin approves it.
/// Parsing is tolerant (wrapped/bare, lat|latitude, photoUrls|images)
/// so the app keeps working while the backend shape settles.
class PlaceSubmission {
  const PlaceSubmission({
    required this.id,
    required this.name,
    this.engName = '',
    this.kind = PlaceKind.other,
    this.cityId = '',
    this.cityName = '',
    this.countryId = '',
    this.latitude,
    this.longitude,
    this.description = '',
    this.address = '',
    this.phone = '',
    this.openingHours = '',
    this.photoUrls = const [],
    this.videoUrls = const [],
    this.visibility = 'PUBLIC',
    this.status = 'PENDING',
    this.adminNote = '',
    this.authorId = '',
    this.authorName = '',
  });

  final String id;
  final String name;
  final String engName;
  final PlaceKind kind;
  final String cityId;
  final String cityName;
  final String countryId;
  final double? latitude;
  final double? longitude;
  final String description;
  final String address;
  final String phone;
  final String openingHours;
  final List<String> photoUrls;
  final List<String> videoUrls;

  /// PRIVATE (only me) / FRIENDS / PUBLIC (all logged-in users).
  final String visibility;

  /// PENDING / APPROVED / REJECTED.
  final String status;
  final String adminNote;
  final String authorId;
  final String authorName;

  bool get isPending => status.toUpperCase() == 'PENDING';
  bool get isApproved => status.toUpperCase() == 'APPROVED';
  bool get isRejected => status.toUpperCase() == 'REJECTED';

  static List<String> _urls(dynamic raw) => [
    for (final item in raw as List? ?? const [])
      if (item.toString().trim().isNotEmpty) item.toString().trim(),
  ];

  static double? _num(dynamic raw) =>
      raw is num ? raw.toDouble() : double.tryParse('${raw ?? ''}');

  factory PlaceSubmission.fromJson(Map<String, dynamic> json) {
    final row = json['submission'] is Map
        ? Map<String, dynamic>.from(json['submission'] as Map)
        : json;
    final author = row['author'] is Map
        ? Map<String, dynamic>.from(row['author'] as Map)
        : const <String, dynamic>{};
    return PlaceSubmission(
      id: row['id']?.toString() ?? '',
      name: (row['name'] ?? row['mmName'])?.toString() ?? '',
      engName: row['engName']?.toString() ?? '',
      kind: PlaceKind.fromId(row['kind']?.toString()),
      cityId: row['cityId']?.toString() ?? '',
      cityName: row['cityName']?.toString() ?? '',
      countryId: row['countryId']?.toString() ?? '',
      latitude: _num(row['lat'] ?? row['latitude']),
      longitude: _num(row['lng'] ?? row['longitude']),
      description: row['description']?.toString() ?? '',
      address: row['address']?.toString() ?? '',
      phone: row['phone']?.toString() ?? '',
      openingHours: row['openingHours']?.toString() ?? '',
      photoUrls: _urls(row['photoUrls'] ?? row['images']),
      videoUrls: _urls(row['videoUrls'] ?? row['videos']),
      visibility: (row['visibility']?.toString() ?? 'PUBLIC').toUpperCase(),
      status: (row['status']?.toString() ?? 'PENDING').toUpperCase(),
      adminNote:
          (row['adminNote'] ?? row['reviewNote'] ?? row['note'])
              ?.toString() ??
          '',
      authorId:
          (row['authorId'] ?? row['ownerId'] ?? row['userId'] ?? author['id'])
              ?.toString() ??
          '',
      authorName:
          (row['authorName'] ?? author['name'])?.toString() ?? '',
    );
  }

  static List<PlaceSubmission> listFrom(dynamic raw) {
    final List<dynamic> items = switch (raw) {
      final List<dynamic> list => list,
      final Map map =>
        (map['submissions'] ?? map['items'] ?? map['data'])
                as List<dynamic>? ??
            const <dynamic>[],
      _ => const <dynamic>[],
    };
    return [
      for (final item in items)
        if (item is Map)
          PlaceSubmission.fromJson(Map<String, dynamic>.from(item)),
    ].where((item) => item.id.isNotEmpty).toList();
  }

  /// Map pin / Explore card form. The `submission-<id>` id is the
  /// dedupe key when merging with catalog/community places.
  Pagoda toPagoda({String cityFallback = ''}) => Pagoda(
    id: 'submission-$id',
    mmName: name,
    engName: engName,
    latitude: latitude,
    longitude: longitude,
    description: description.isEmpty ? null : description,
    kind: kind,
    cityId: cityId.isNotEmpty ? cityId : cityFallback,
    images: photoUrls,
    videos: videoUrls,
    address: address,
    phone: phone,
    openingHours: openingHours,
    authorId: authorId,
    authorName: authorName,
    visibility: visibility,
    clientId: 'submission-$id',
  );
}
