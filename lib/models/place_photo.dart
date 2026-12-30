/// One photo of a place, with the credit that must travel with it.
///
/// The backend `photos` array (Wikimedia) carries objects like
/// `{url, attribution, license, sourceUrl}`; older payloads and
/// caches carry plain URL strings (`photoUrls` / `images` lists, or
/// a single `photoUrl` / `imageUrl`). [PlacePhoto.listFromJson]
/// accepts every one of those shapes so the gallery works whichever
/// backend version answered, and [toJson] writes the object shape
/// back so the offline cache never strips attribution.
class PlacePhoto {
  const PlacePhoto({
    required this.url,
    this.attribution = '',
    this.license = '',
    this.sourceUrl = '',
  });

  final String url;

  /// Photographer / source credit, e.g. a Wikimedia Commons author.
  /// Empty when the payload carried none; the UI then falls back to
  /// naming Wikimedia Commons for Commons-hosted files.
  final String attribution;
  final String license;
  final String sourceUrl;

  /// Credit line to show under the photo ('' when unknown).
  String get credit {
    final parts = [
      if (attribution.isNotEmpty) attribution,
      if (license.isNotEmpty) license,
    ];
    if (parts.isNotEmpty) return parts.join(' • ');
    if (url.contains('wikimedia.org') || url.contains('wikipedia.org')) {
      return 'Wikimedia Commons';
    }
    return '';
  }

  static String _string(Object? value) => value?.toString().trim() ?? '';

  /// Parse one entry: a URL string, or a map with any of
  /// `url` / `photoUrl` / `imageUrl` / `src` plus optional
  /// `attribution` / `credit` / `author`, `license` / `licence` and
  /// `sourceUrl` / `pageUrl`. Null for junk / empty entries.
  static PlacePhoto? fromJson(Object? raw) {
    if (raw is String) {
      final url = raw.trim();
      return url.isEmpty ? null : PlacePhoto(url: url);
    }
    if (raw is Map) {
      final url = _string(
        raw['url'] ?? raw['photoUrl'] ?? raw['imageUrl'] ?? raw['src'],
      );
      if (url.isEmpty) return null;
      return PlacePhoto(
        url: url,
        attribution: _string(
          raw['attribution'] ?? raw['credit'] ?? raw['author'],
        ),
        license: _string(raw['license'] ?? raw['licence']),
        sourceUrl: _string(raw['sourceUrl'] ?? raw['pageUrl']),
      );
    }
    return null;
  }

  /// Every photo a place row carries, cover first, de-duplicated by
  /// URL (a credited entry wins over a bare string for the same
  /// URL). Reads `photos`, then `photoUrls`, then `images`, then
  /// the single-photo `photoUrl` / `imageUrl` compat fields.
  static List<PlacePhoto> listFromJson(Map<String, dynamic> json) {
    final byUrl = <String, PlacePhoto>{};
    void add(PlacePhoto? photo) {
      if (photo == null) return;
      final existing = byUrl[photo.url];
      if (existing == null ||
          (existing.attribution.isEmpty && photo.attribution.isNotEmpty)) {
        byUrl[photo.url] = photo;
      }
    }

    for (final key in const ['photos', 'photoUrls', 'images']) {
      final raw = json[key];
      if (raw is List) {
        for (final item in raw) {
          add(fromJson(item));
        }
      }
    }
    // Single-photo compat fields are the cover when no list exists;
    // when a list exists they normally repeat its first entry.
    String? cover;
    for (final key in const ['photoUrl', 'imageUrl']) {
      final photo = fromJson(json[key]);
      if (photo != null) {
        cover ??= photo.url;
        add(photo);
      }
    }
    final photos = byUrl.values.toList();
    if (cover != null) {
      final index = photos.indexWhere((photo) => photo.url == cover);
      if (index > 0) photos.insert(0, photos.removeAt(index));
    }
    return photos;
  }

  Map<String, dynamic> toJson() => {
    'url': url,
    if (attribution.isNotEmpty) 'attribution': attribution,
    if (license.isNotEmpty) 'license': license,
    if (sourceUrl.isNotEmpty) 'sourceUrl': sourceUrl,
  };
}
