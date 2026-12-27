import 'package:flutter/services.dart';

import 'package:bagan_pilgrimage/services/app_settings.dart';

class PageStudioLauncher {
  PageStudioLauncher._();

  static const _channel = MethodChannel('bagan_pilgrimage/page_studio');

  static Future<String> open({String pageId = ''}) async {
    final settings = AppSettings.instance;
    if (!settings.isLoggedIn) return 'login';
    try {
      final result = await _channel.invokeMethod<String>('openPageStudio', {
        'token': settings.authToken,
        'email': settings.authEmail,
        'name': settings.authName,
        'userId': settings.authUserId,
        'provider': settings.authProvider,
        'apiBaseUrl': settings.apiBaseUrl,
        'pageId': pageId,
      });
      return result ?? 'missing';
    } on MissingPluginException {
      return 'missing';
    } on PlatformException {
      return 'missing';
    }
  }
}
