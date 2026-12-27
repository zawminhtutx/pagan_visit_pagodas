import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class LocationService {
  const LocationService();

  Future<LatLng> current() async {
    await ensurePermission();
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
    return LatLng(position.latitude, position.longitude);
  }

  Future<LatLng?> currentOrNull() async {
    try {
      return await current();
    } catch (_) {
      return null;
    }
  }

  static double metersBetween(LatLng from, LatLng to) =>
      Geolocator.distanceBetween(
        from.latitude,
        from.longitude,
        to.latitude,
        to.longitude,
      );

  static String formatDistance(double meters) {
    if (!meters.isFinite) return '';
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  Future<void> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception('Location service ကို ဖွင့်ပေးပါ။');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Location permission ကို ခွင့်ပြုပေးပါ။');
    }
  }

  Stream<Position> watchTrip({bool ownNotification = true}) async* {
    await ensurePermission();
    yield* Geolocator.getPositionStream(
      locationSettings: Platform.isAndroid && ownNotification
          ? AndroidSettings(
              accuracy: LocationAccuracy.bestForNavigation,
              distanceFilter: 5,
              intervalDuration: const Duration(seconds: 2),
              foregroundNotificationConfig: const ForegroundNotificationConfig(
                notificationTitle: 'ခရီးမှတ်တမ်း',
                notificationText: 'ခရီးစဉ် လမ်းကြောင်း မှတ်တမ်းတင်နေပါသည်။',
                enableWakeLock: true,
                setOngoing: true,
              ),
            )
          : const LocationSettings(
              accuracy: LocationAccuracy.bestForNavigation,
              distanceFilter: 5,
            ),
    );
  }
}
