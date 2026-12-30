/// Community correction / rating / comment / recommendation models.
///
/// Backend contract (travel_note, prefix `/api/v1`, login required):
/// - `POST /corrections` {targetType, targetId, changes, reason}
/// - `GET /me/corrections`
/// - `POST /transit-correction-reports` {cityId, lineId, lineName,
///   stopId, stopName, issueType, description, suggestedName,
///   suggestedLatitude, suggestedLongitude, suggestedFrom,
///   suggestedTo} — wrong transit line/stop reports (YBS 2017 data
///   may be outdated); admin approval applies the fix to the catalog.
/// - `GET /me/transit-correction-reports` — own reports with status.
/// - `PUT /ratings` {targetType, targetId, stars}
/// - `GET /ratings?targetType=&targetId=` -> {average, count, myStars}
/// - `GET/POST /comments`, `DELETE /comments/:id`
/// - `GET /recommendations?targetType=&targetId=`
///
/// Parsing is deliberately tolerant (list or wrapped map, nested author,
/// alternate key spellings) so a slightly different backend shape degrades
/// to empty states instead of crashing the detail screens.
abstract final class CommunityTarget {
  static const place = 'place';
  static const city = 'city';
  static const ybsRoute = 'ybs_route';
  static const transitRoute = 'transit_route';
  static const transitCorrection = 'transit_correction';
}

String _str(Object? value) => value?.toString().trim() ?? '';

Map<String, dynamic> _map(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};

/// Normalises a list response that may be a bare list or wrapped under
/// one of [keys] (e.g. `{comments: [...]}`).
List<Map<String, dynamic>> communityListFrom(
  Object? raw,
  List<String> keys,
) {
  Object? list = raw;
  if (raw is Map) {
    for (final key in [...keys, 'items', 'data', 'results']) {
      if (raw[key] is List) {
        list = raw[key];
        break;
      }
    }
  }
  if (list is! List) return const [];
  return [
    for (final item in list)
      if (item is Map) Map<String, dynamic>.from(item),
  ];
}

DateTime? _date(Object? value) =>
    DateTime.tryParse(_str(value))?.toLocal();

class RatingSummary {
  const RatingSummary({
    this.average = 0,
    this.count = 0,
    this.myStars,
  });

  factory RatingSummary.fromJson(Map<String, dynamic> json) {
    final body = _map(json['rating']).isNotEmpty
        ? _map(json['rating'])
        : json;
    return RatingSummary(
      average: (body['average'] as num?)?.toDouble() ??
          (body['averageStars'] as num?)?.toDouble() ??
          0,
      count: (body['count'] as num?)?.toInt() ??
          (body['ratingCount'] as num?)?.toInt() ??
          0,
      myStars: (body['myStars'] as num?)?.toInt() ??
          (body['myRating'] as num?)?.toInt(),
    );
  }

  final double average;
  final int count;
  final int? myStars;
}

class CommunityComment {
  const CommunityComment({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.authorAvatar,
    required this.text,
    required this.isMine,
    this.createdAt,
  });

  factory CommunityComment.fromJson(
    Map<String, dynamic> json, {
    String myUserId = '',
  }) {
    final author = _map(json['author']).isNotEmpty
        ? _map(json['author'])
        : _map(json['user']);
    final authorId = _str(json['authorId']).isNotEmpty
        ? _str(json['authorId'])
        : _str(author['id']);
    return CommunityComment(
      id: _str(json['id']),
      authorId: authorId,
      authorName: _str(json['authorName']).isNotEmpty
          ? _str(json['authorName'])
          : _str(author['name']),
      authorAvatar: _str(json['authorAvatar']).isNotEmpty
          ? _str(json['authorAvatar'])
          : _str(author['avatarUrl'] ?? author['avatar']),
      text: _str(json['text'] ?? json['body'] ?? json['content']),
      isMine: json['isMine'] == true ||
          json['mine'] == true ||
          (myUserId.isNotEmpty && authorId == myUserId),
      createdAt: _date(json['createdAt']),
    );
  }

  final String id;
  final String authorId;
  final String authorName;
  final String authorAvatar;
  final String text;
  final bool isMine;
  final DateTime? createdAt;
}

/// A user recommendation shown under a place / route (read-only in the
/// app; there is no POST endpoint in the contract).
class UserRecommendation {
  const UserRecommendation({
    required this.id,
    required this.authorName,
    required this.title,
    required this.text,
    this.stars,
    this.createdAt,
  });

  factory UserRecommendation.fromJson(Map<String, dynamic> json) {
    final author = _map(json['author']).isNotEmpty
        ? _map(json['author'])
        : _map(json['user']);
    return UserRecommendation(
      id: _str(json['id']),
      authorName: _str(json['authorName']).isNotEmpty
          ? _str(json['authorName'])
          : _str(author['name']),
      title: _str(json['title']),
      text: _str(json['text'] ?? json['body'] ?? json['note']),
      stars: (json['stars'] as num?)?.toInt() ??
          (json['rating'] as num?)?.toInt(),
      createdAt: _date(json['createdAt']),
    );
  }

  final String id;
  final String authorName;
  final String title;
  final String text;
  final int? stars;
  final DateTime? createdAt;
}

/// One correction proposal (အမှားပြင်ရန် အကြံပြုချက်) sent to the admin.
/// Approved proposals become the official data on the backend.
class CorrectionProposal {
  const CorrectionProposal({
    required this.id,
    required this.targetType,
    required this.targetId,
    required this.targetTitle,
    required this.changes,
    required this.reason,
    required this.status,
    this.createdAt,
    this.reviewNote = '',
  });

  /// Maps a `GET /me/transit-correction-reports` item onto the shape
  /// the Settings "My correction suggestions" list already renders.
  factory CorrectionProposal.fromTransitJson(Map<String, dynamic> json) {
    final lineName = _str(json['lineName'] ?? json['lineId']);
    final stopName = _str(json['stopName']);
    final suggested = <String, dynamic>{
      if (_str(json['issueType']).isNotEmpty)
        'issueType': _str(json['issueType']),
      if (_str(json['suggestedName']).isNotEmpty)
        'suggestedName': _str(json['suggestedName']),
      if (json['suggestedLatitude'] != null)
        'suggestedLatitude': json['suggestedLatitude'],
      if (json['suggestedLongitude'] != null)
        'suggestedLongitude': json['suggestedLongitude'],
      if (_str(json['suggestedFrom']).isNotEmpty)
        'suggestedFrom': _str(json['suggestedFrom']),
      if (_str(json['suggestedTo']).isNotEmpty)
        'suggestedTo': _str(json['suggestedTo']),
    };
    return CorrectionProposal(
      id: _str(json['id']),
      targetType: CommunityTarget.transitCorrection,
      targetId: _str(json['lineId']),
      targetTitle: stopName.isEmpty ? lineName : '$lineName · $stopName',
      changes: suggested,
      reason: _str(json['description'] ?? json['reason']),
      status: _str(json['status']).toLowerCase().isEmpty
          ? 'pending'
          : _str(json['status']).toLowerCase(),
      createdAt: _date(json['createdAt']),
      reviewNote: _str(json['reviewNote']),
    );
  }

  factory CorrectionProposal.fromJson(Map<String, dynamic> json) =>
      CorrectionProposal(
        id: _str(json['id']),
        targetType: _str(json['targetType']),
        targetId: _str(json['targetId']),
        targetTitle: _str(json['targetTitle'] ?? json['targetName']),
        changes: _map(json['changes']),
        reason: _str(json['reason']),
        status: _str(json['status']).toLowerCase().isEmpty
            ? 'pending'
            : _str(json['status']).toLowerCase(),
        createdAt: _date(json['createdAt']),
      );

  final String id;
  final String targetType;
  final String targetId;
  final String targetTitle;
  final Map<String, dynamic> changes;
  final String reason;

  /// `pending` | `approved` | `rejected` (unknown values shown as-is).
  final String status;
  final DateTime? createdAt;

  /// Admin review note (transit reports), shown when present.
  final String reviewNote;

  /// Short human summary of the proposed changes, e.g. `name: …`.
  String get changesSummary => [
        for (final entry in changes.entries)
          if (_str(entry.value).isNotEmpty)
            '${entry.key}: ${_str(entry.value)}',
      ].join('\n');
}


/// Issue types for a transit correction report (`issueType` in
/// `POST /transit-correction-reports`; backend enum, do not rename).
abstract final class TransitIssueType {
  static const wrongStopName = 'wrong_stop_name';
  static const stopMissing = 'missing_stop';
  static const stopRemoved = 'stop_no_longer_exists';
  static const wrongLocation = 'wrong_stop_location';
  static const wrongRoute = 'line_changed';
  static const lineNoLongerRuns = 'line_discontinued';
  static const other = 'other';

  static const all = [
    wrongStopName,
    stopMissing,
    stopRemoved,
    wrongLocation,
    wrongRoute,
    lineNoLongerRuns,
    other,
  ];
}

/// One stop of a transit line, as offered in the report form's stop
/// picker. YBS stops have no server id, so [id] may be empty and the
/// report then carries [name] only.
class TransitCorrectionStop {
  const TransitCorrectionStop({
    this.id = '',
    required this.name,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String name;
  final double? latitude;
  final double? longitude;
}
