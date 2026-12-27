/// Want-to-go / visited marks (သွားချင် / ရောက်ပြီး) kept on the server, so
/// they survive a phone change and friends can coordinate
/// ("ဖုန်းပြောင်းရင် မပျောက်၊ သူငယ်ချင်းနဲ့ ညှိလို့ရ").
///
/// Locally these are the journey's `favoritePlaceIds` (want-to-go) and
/// `visitedPlaceIds`, stored per city as plain string ids — catalog ids,
/// "local-…" custom ids, or a shared place's server uuid. The server keys a
/// mark by `placeKey = "<cityId>:<placeId>"` and links `sharedPlaceId` when
/// the place is a SharedPlace.
enum PlaceStateKind {
  wantToGo('WANT_TO_GO', 'သွားချင်'),
  visited('VISITED', 'ရောက်ပြီး');

  const PlaceStateKind(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

class PlaceState {
  const PlaceState({
    required this.placeKey,
    required this.cityId,
    required this.placeId,
    this.sharedPlaceId = '',
    this.wantToGo = false,
    this.visited = false,
    this.wantToGoAt,
    this.visitedAt,
    this.wantToGoUpdatedAt,
    this.visitedUpdatedAt,
    this.userId = '',
    this.userName = '',
    this.userAvatar = '',
  });

  factory PlaceState.fromJson(Map<String, dynamic> json) => PlaceState(
    placeKey: json['placeKey']?.toString() ?? '',
    cityId: json['cityId']?.toString() ?? '',
    placeId: json['placeId']?.toString() ?? '',
    sharedPlaceId: json['sharedPlaceId']?.toString() ?? '',
    wantToGo: json['wantToGo'] == true,
    visited: json['visited'] == true,
    wantToGoAt: DateTime.tryParse(json['wantToGoAt']?.toString() ?? ''),
    visitedAt: DateTime.tryParse(json['visitedAt']?.toString() ?? ''),
    wantToGoUpdatedAt: DateTime.tryParse(
      json['wantToGoUpdatedAt']?.toString() ?? '',
    ),
    visitedUpdatedAt: DateTime.tryParse(
      json['visitedUpdatedAt']?.toString() ?? '',
    ),
    userId: json['userId']?.toString() ?? '',
    userName: json['userName']?.toString() ?? '',
    userAvatar: json['userAvatar']?.toString() ?? '',
  );

  final String placeKey;
  final String cityId;
  final String placeId;
  final String sharedPlaceId;
  final bool wantToGo;
  final bool visited;
  final DateTime? wantToGoAt;
  final DateTime? visitedAt;

  /// Last-edit clocks per flag; the merge is last-write-wins on these.
  final DateTime? wantToGoUpdatedAt;
  final DateTime? visitedUpdatedAt;

  /// Only set on friend rows (`GET /friend-place-states`).
  final String userId;
  final String userName;
  final String userAvatar;

  bool valueFor(PlaceStateKind kind) =>
      kind == PlaceStateKind.wantToGo ? wantToGo : visited;

  DateTime? updatedAtFor(PlaceStateKind kind) =>
      kind == PlaceStateKind.wantToGo ? wantToGoUpdatedAt : visitedUpdatedAt;

  String get displayName => userName.isNotEmpty ? userName : 'ခရီးသည်';
}
