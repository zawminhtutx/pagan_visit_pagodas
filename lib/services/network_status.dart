import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Single source of truth for "does the device have a network".
///
/// The app is online/offline hybrid: transit, recommended places,
/// own locations and trip GPS work from the local DB, while posts,
/// friends, likes/comments, accounts, shared places and corrections
/// need the server. [JourneySync] used to own the connectivity
/// listener, which made it unusable from [ApiClient] (circular
/// import); this standalone service lets the API layer fast-fail
/// with a clear "internet required" notice and lets the UI show an
/// offline banner, while JourneySync still re-notifies its own
/// listeners and syncs on reconnect.
class NetworkStatus extends ChangeNotifier {
  NetworkStatus._();
  static final NetworkStatus instance = NetworkStatus._();

  bool _online = true;
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  /// Last known connectivity. Optimistically true until [start]
  /// (called from main before runApp) reads the real value, so a
  /// cold start never flashes an offline banner.
  bool get online => _online;
  bool get offline => !_online;

  static bool hasNetwork(List<ConnectivityResult> results) =>
      results.any((item) => item != ConnectivityResult.none);

  Future<void> start() async {
    await refresh();
    _subscription ??= Connectivity().onConnectivityChanged.listen(_apply);
  }

  Future<bool> refresh() async {
    try {
      _apply(await Connectivity().checkConnectivity());
    } catch (_) {
      // Platform without connectivity support: assume online and
      // let the request itself fail with a server error.
    }
    return _online;
  }

  void _apply(List<ConnectivityResult> results) {
    final next = hasNetwork(results);
    if (next == _online) return;
    _online = next;
    notifyListeners();
  }

  /// Test hook: set the state without a platform channel.
  @visibleForTesting
  void debugSetOnline(bool value) {
    if (_online == value) return;
    _online = value;
    notifyListeners();
  }
}
