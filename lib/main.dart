import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import 'package:bagan_pilgrimage/app.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';
import 'package:bagan_pilgrimage/services/journey_store.dart';
import 'package:bagan_pilgrimage/services/journey_sync.dart';
import 'package:bagan_pilgrimage/services/live_trip_tracker.dart';
import 'package:bagan_pilgrimage/services/network_status.dart';
import 'package:bagan_pilgrimage/services/push_notifications.dart';
import 'package:bagan_pilgrimage/services/story_publish.dart';
import 'package:bagan_pilgrimage/services/trip_keep_alive.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterForegroundTask.initCommunicationPort();
  await AppSettings.instance.load();
  await NetworkStatus.instance.start();
  TripKeepAlive.init();
  JourneyStore.afterWrite = JourneySync.schedule;
  await JourneySync.start();
  await StoryPublishQueue.instance.restore();
  await LiveTripTracker.instance.restoreOpenTrip();
  // Push notifications: no-op until Firebase is configured
  // (google-services.json); never blocks startup on failure.
  await PushNotifications.instance.init();
  runApp(const BaganPilgrimageApp());
}
