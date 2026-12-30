/// Server-rendered trip video ("Create Video"): the backend renders
/// an MP4 from the trip track + moments and the app polls the job.
///
/// Contract (travel_note backend):
/// - POST /api/v1/trips/:tripId/video-jobs {style} -> 201 {job}
///   (premium style is 403 for non-Premium accounts)
/// - GET /api/v1/trips/:tripId/video-jobs -> {jobs: [...]}
/// - GET /api/v1/video-jobs/:id -> {job}
class TripVideoJob {
  const TripVideoJob({
    required this.id,
    required this.tripId,
    required this.status,
    required this.style,
    this.quality = '',
    this.watermark = false,
    this.videoUrl = '',
    this.error = '',
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String tripId;

  /// queued | rendering | ready | failed (unknown values pass through).
  final String status;

  /// standard | premium.
  final String style;
  final String quality;
  final bool watermark;
  final String videoUrl;
  final String error;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isQueued => status == 'queued';
  bool get isRendering => status == 'rendering';
  bool get isActive => isQueued || isRendering;
  bool get isReady => status == 'ready' && videoUrl.isNotEmpty;
  bool get isFailed => status == 'failed';

  factory TripVideoJob.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(Object? raw) =>
        raw == null ? null : DateTime.tryParse(raw.toString());
    return TripVideoJob(
      id: json['id']?.toString() ?? '',
      tripId: json['tripId']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      style: json['style']?.toString() ?? 'standard',
      quality: json['quality']?.toString() ?? '',
      watermark: json['watermark'] == true,
      videoUrl: json['videoUrl']?.toString() ?? '',
      error: json['error']?.toString() ?? '',
      createdAt: parseDate(json['createdAt']),
      updatedAt: parseDate(json['updatedAt']),
    );
  }

  TripVideoJob copyWith({String? videoUrl}) => TripVideoJob(
    id: id,
    tripId: tripId,
    status: status,
    style: style,
    quality: quality,
    watermark: watermark,
    videoUrl: videoUrl ?? this.videoUrl,
    error: error,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}

/// A create-video request made while offline (or whose request died
/// on the wire), kept on the phone until it can be sent.
///
/// [tripId] is the server trip id when the trip already synced; it is
/// empty when the trip itself was finished offline and has not
/// reached the server yet — then [localTripId] identifies the trip
/// and the retry resolves the server id after trip sync. At least
/// one of the two is always set.
class PendingVideoRequest {
  const PendingVideoRequest({
    required this.tripId,
    required this.localTripId,
    required this.style,
    this.title = '',
    this.queuedAt,
  });

  final String tripId;
  final String localTripId;

  /// standard | premium.
  final String style;
  final String title;
  final DateTime? queuedAt;

  /// One pending request per trip: the server id when known,
  /// otherwise the local log id.
  String get key => tripId.isNotEmpty ? 'srv:$tripId' : 'loc:$localTripId';

  bool matches({String serverTripId = '', String localTripId = ''}) {
    if (serverTripId.isNotEmpty && tripId == serverTripId) return true;
    return localTripId.isNotEmpty && this.localTripId == localTripId;
  }

  Map<String, dynamic> toJson() => {
    'tripId': tripId,
    'localTripId': localTripId,
    'style': style,
    'title': title,
    'queuedAt': queuedAt?.toUtc().toIso8601String(),
  };

  factory PendingVideoRequest.fromJson(Map<String, dynamic> json) =>
      PendingVideoRequest(
        tripId: json['tripId']?.toString() ?? '',
        localTripId: json['localTripId']?.toString() ?? '',
        style: json['style']?.toString() == 'premium'
            ? 'premium'
            : 'standard',
        title: json['title']?.toString() ?? '',
        queuedAt: json['queuedAt'] == null
            ? null
            : DateTime.tryParse(json['queuedAt'].toString()),
      );

  PendingVideoRequest copyWith({String? tripId}) => PendingVideoRequest(
    tripId: tripId ?? this.tripId,
    localTripId: localTripId,
    style: style,
    title: title,
    queuedAt: queuedAt,
  );
}

/// Pure pending-list helpers (unit-tested; the store in
/// VideoJobService persists the result in the per-account local DB).
abstract final class PendingVideoRequests {
  /// The pending request for one trip, or null.
  static PendingVideoRequest? forTrip(
    List<PendingVideoRequest> pending, {
    String serverTripId = '',
    String localTripId = '',
  }) {
    for (final request in pending) {
      if (request.matches(
        serverTripId: serverTripId,
        localTripId: localTripId,
      )) {
        return request;
      }
    }
    return null;
  }

  /// Adds [request], replacing any older pending request for the
  /// same trip (tapping Create Video again with another style while
  /// offline must not queue two renders).
  static List<PendingVideoRequest> upsert(
    List<PendingVideoRequest> pending,
    PendingVideoRequest request,
  ) => [
    for (final item in pending)
      if (!item.matches(
        serverTripId: request.tripId,
        localTripId: request.localTripId,
      ))
        item,
    request,
  ];

  /// Drops the pending request for one trip (after the server
  /// accepted it, or the user cancelled it).
  static List<PendingVideoRequest> remove(
    List<PendingVideoRequest> pending, {
    String serverTripId = '',
    String localTripId = '',
  }) => [
    for (final item in pending)
      if (!item.matches(
        serverTripId: serverTripId,
        localTripId: localTripId,
      ))
        item,
  ];
}
