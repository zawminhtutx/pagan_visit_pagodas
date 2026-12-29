import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/services/network_status.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// Shows the standard "internet connection is required" notice
/// (Burmese/English by app language) for online-only actions:
/// posting/sharing, friends, like/comment, account sign-in/up,
/// shared places and corrections.
void showOfflineNotice(BuildContext context) {
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Row(
        children: [
          const Icon(Icons.wifi_off, color: Colors.white, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(context.l10n.internetRequired)),
        ],
      ),
    ),
  );
}

/// Guard for online-only actions. Returns true when online; when
/// offline it shows [showOfflineNotice] and returns false, so the
/// caller just does `if (!await ensureOnline(context)) return;`
/// instead of failing silently or after a long server timeout.
Future<bool> ensureOnline(BuildContext context) async {
  if (await NetworkStatus.instance.refresh()) return true;
  if (context.mounted) showOfflineNotice(context);
  return false;
}

/// Slim offline indicator shown app-wide (MaterialApp builder)
/// while the device has no network, so users know why online-only
/// actions are unavailable while local features keep working.
/// Renders nothing when online.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NetworkStatus.instance,
      builder: (context, _) {
        final offline = NetworkStatus.instance.offline;
        return AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          child: offline
              ? Material(
                  color: Brand.terracotta,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.wifi_off,
                            color: Colors.white,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              context.l10n.offlineBanner,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        );
      },
    );
  }
}
