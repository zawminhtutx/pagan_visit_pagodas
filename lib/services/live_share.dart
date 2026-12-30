import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';

class LiveShare extends ChangeNotifier {
  LiveShare._();
  static final LiveShare instance = LiveShare._();

  final _api = ApiClient.instance;
  String? sessionId;
  String? tripId;
  PostVisibility visibility = PostVisibility.friends;
  DateTime? _lastPush;

  bool get isSharing => sessionId != null && sessionId!.isNotEmpty;

  Future<void> start({
    required String title,
    required String mode,
    required PostVisibility visibility,
    LatLng? here,
  }) async {
    // PRIVATE is never silently widened to PUBLIC: private means
    // no live broadcast at all.
    if (visibility == PostVisibility.private) {
      throw ApiException('Private ဖြစ်လို့ live မမျှဝေပါ။');
    }
    if (!AppSettings.instance.isLoggedIn) {
      throw ApiException('Live မျှဝေရန် အကောင့်ဝင်ပါ။');
    }
    this.visibility = visibility;
    tripId = await _api.createTrip(title: title, mode: mode);
    try {
      await _api.startTrip(tripId!);
    } catch (_) {}
    final live = await _api.startLiveBroadcast(
      tripId: tripId!,
      visibility: this.visibility,
      latitude: here?.latitude,
      longitude: here?.longitude,
    );
    sessionId = live['id']?.toString();
    notifyListeners();
    if (here != null) await push(here, force: true);
  }

  Future<void> push(LatLng point, {bool force = false}) async {
    final id = sessionId;
    if (id == null || id.isEmpty) return;
    final now = DateTime.now();
    if (!force &&
        _lastPush != null &&
        now.difference(_lastPush!) < const Duration(seconds: 8)) {
      return;
    }
    _lastPush = now;
    try {
      await _api.updateLiveLocation(
        sessionId: id,
        latitude: point.latitude,
        longitude: point.longitude,
      );
    } catch (_) {}
  }

  Future<void> stop() async {
    final id = sessionId;
    sessionId = null;
    tripId = null;
    notifyListeners();
    if (id == null || id.isEmpty) return;
    try {
      await _api.endLive(id);
    } catch (_) {}
  }
}
