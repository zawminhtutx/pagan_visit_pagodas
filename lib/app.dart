import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/screens/home/home_page.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';
import 'package:bagan_pilgrimage/services/push_notifications.dart';
import 'package:bagan_pilgrimage/services/story_publish.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/offline_notice.dart';

class BaganPilgrimageApp extends StatefulWidget {
  const BaganPilgrimageApp({super.key});

  @override
  State<BaganPilgrimageApp> createState() => _BaganPilgrimageAppState();
}

class _BaganPilgrimageAppState extends State<BaganPilgrimageApp> {
  final _messenger = PushNotifications.messengerKey;
  String? _shownPublishMessage;

  @override
  void initState() {
    super.initState();
    StoryPublishQueue.instance.addListener(_onPublish);
  }

  @override
  void dispose() {
    StoryPublishQueue.instance.removeListener(_onPublish);
    super.dispose();
  }

  void _onPublish() {
    final queue = StoryPublishQueue.instance;
    final message = queue.lastMessage;
    if (message == null || message == _shownPublishMessage) return;
    _shownPublishMessage = message;
    if (queue.isBusy && !queue.lastFailed) return;
    _messenger.currentState?.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppSettings.instance,
    builder: (context, _) => MaterialApp(
      onGenerateTitle: (context) => context.l10n.appTitle,
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messenger,
      navigatorKey: PushNotifications.navigatorKey,
      // Default Burmese ('my'); changed in Settings, persisted by AppSettings.
      locale: AppLocales.localeOf(AppSettings.instance.localeCode),
      supportedLocales: AppLocales.supported,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Brand.terracotta),
        useMaterial3: true,
      ),
      // App-wide offline indicator: local features keep working,
      // online-only actions explain themselves via ensureOnline /
      // the API layer's internet-required notice.
      builder: (context, child) => Column(
        children: [
          const OfflineBanner(),
          Expanded(child: child ?? const SizedBox.shrink()),
        ],
      ),
      home: const WithForegroundTask(child: BaganHomePage()),
    ),
  );
}
