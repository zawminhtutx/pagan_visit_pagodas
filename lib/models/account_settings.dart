/// Server-side account settings (အကောင့် ဆက်တင်): privacy defaults
/// and per-type notification preferences, stored via
/// `GET/PATCH /me/settings`. Parsing is tolerant (flat or nested
/// under `settings`, camelCase or snake_case) so older/newer backend
/// shapes do not break the screen.
class AccountSettingsData {
  const AccountSettingsData({
    this.defaultPostVisibility = 'PUBLIC',
    this.friendRequestPolicy = 'EVERYONE',
    this.liveLocationSharing = true,
    this.isPrivate = false,
    this.discoverableByContacts = true,
    this.notifyFriendRequests = true,
    this.notifyComments = true,
    this.notifyLikes = true,
    this.notifyFriendShares = true,
  });

  factory AccountSettingsData.fromJson(Map<String, dynamic> json) {
    final root = json['settings'] is Map
        ? Map<String, dynamic>.from(json['settings'] as Map)
        : json;
    String pickString(List<String> keys, String fallback) {
      for (final key in keys) {
        final value = root[key]?.toString().trim() ?? '';
        if (value.isNotEmpty) return value.toUpperCase();
      }
      return fallback;
    }

    bool pickBool(List<String> keys, bool fallback) {
      for (final key in keys) {
        final value = root[key];
        if (value is bool) return value;
        if (value != null) return value.toString() == 'true';
      }
      return fallback;
    }

    final visibility = pickString(
      ['defaultPostVisibility', 'defaultVisibility', 'default_post_visibility'],
      'PUBLIC',
    );
    final policy = pickString(
      ['friendRequestPolicy', 'whoCanSendFriendRequests', 'friend_request_policy'],
      'EVERYONE',
    );
    return AccountSettingsData(
      defaultPostVisibility: const ['PUBLIC', 'FRIENDS', 'PRIVATE'].contains(visibility)
          ? visibility
          : 'PUBLIC',
      friendRequestPolicy:
          const ['EVERYONE', 'FRIENDS_OF_FRIENDS', 'NOBODY'].contains(policy)
          ? policy
          : 'EVERYONE',
      liveLocationSharing: pickBool(
        ['liveLocationSharing', 'locationSharing', 'live_location_sharing', 'locationSharingEnabled'],
        true,
      ),
      isPrivate: pickBool(['isPrivate', 'privateProfile'], false),
      discoverableByContacts: pickBool(
        ['discoverableByContacts', 'discoverable'],
        true,
      ),
      notifyFriendRequests: pickBool(
        ['notifyFriendRequests', 'notificationFriendRequests'],
        true,
      ),
      notifyComments: pickBool(['notifyComments', 'notificationComments'], true),
      notifyLikes: pickBool(['notifyLikes', 'notificationLikes'], true),
      notifyFriendShares: pickBool(
        ['notifyFriendShares', 'notificationFriendShares'],
        true,
      ),
    );
  }

  /// PUBLIC / FRIENDS / PRIVATE — default for new posts and trips.
  final String defaultPostVisibility;

  /// EVERYONE / FRIENDS_OF_FRIENDS / NOBODY.
  final String friendRequestPolicy;

  /// Whether live location/trip sharing is allowed at all.
  final bool liveLocationSharing;

  /// Private profile: hidden from friend search/discovery.
  final bool isPrivate;

  /// Whether contacts who have my number can find me.
  final bool discoverableByContacts;

  final bool notifyFriendRequests;
  final bool notifyComments;
  final bool notifyLikes;
  final bool notifyFriendShares;

  Map<String, dynamic> toJson() => {
    'defaultPostVisibility': defaultPostVisibility,
    'friendRequestPolicy': friendRequestPolicy,
    'liveLocationSharing': liveLocationSharing,
    'isPrivate': isPrivate,
    'discoverableByContacts': discoverableByContacts,
    'notifyFriendRequests': notifyFriendRequests,
    'notifyComments': notifyComments,
    'notifyLikes': notifyLikes,
    'notifyFriendShares': notifyFriendShares,
  };

  AccountSettingsData copyWith({
    String? defaultPostVisibility,
    String? friendRequestPolicy,
    bool? liveLocationSharing,
    bool? isPrivate,
    bool? discoverableByContacts,
    bool? notifyFriendRequests,
    bool? notifyComments,
    bool? notifyLikes,
    bool? notifyFriendShares,
  }) => AccountSettingsData(
    defaultPostVisibility: defaultPostVisibility ?? this.defaultPostVisibility,
    friendRequestPolicy: friendRequestPolicy ?? this.friendRequestPolicy,
    liveLocationSharing: liveLocationSharing ?? this.liveLocationSharing,
    isPrivate: isPrivate ?? this.isPrivate,
    discoverableByContacts:
        discoverableByContacts ?? this.discoverableByContacts,
    notifyFriendRequests: notifyFriendRequests ?? this.notifyFriendRequests,
    notifyComments: notifyComments ?? this.notifyComments,
    notifyLikes: notifyLikes ?? this.notifyLikes,
    notifyFriendShares: notifyFriendShares ?? this.notifyFriendShares,
  );
}
