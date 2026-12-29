import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/screens/settings/premium_page.dart';
import 'package:bagan_pilgrimage/services/premium_service.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// Notice shown when a trip hits its plan's per-trip photo/video limit
/// (client-side guard or a server `PREMIUM_REQUIRED` rejection), with
/// a button straight to the Premium page. Trip recording itself is
/// never interrupted — only adding that moment is.
Future<void> showPremiumLimitNotice(
  BuildContext context, {
  required bool video,
}) async {
  final l10n = context.l10n;
  final config = PremiumService.config;
  final isPremium = PremiumService.isPremium;
  final limit = video
      ? (isPremium ? config.premiumVideosPerTrip : config.freeVideosPerTrip)
      : (isPremium ? config.premiumPhotosPerTrip : config.freePhotosPerTrip);
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(
        Icons.workspace_premium,
        color: Brand.terracotta,
        size: 32,
      ),
      title: Text(
        isPremium ? l10n.premiumPlanLimitTitle : l10n.premiumLimitTitle,
      ),
      content: Text(
        isPremium
            ? (video
                  ? l10n.premiumPlanLimitVideoBody(limit)
                  : l10n.premiumPlanLimitPhotoBody(limit))
            : (video
                  ? l10n.premiumLimitVideoBody(limit, config.premiumVideosPerTrip)
                  : l10n.premiumLimitPhotoBody(
                      limit,
                      config.premiumPhotosPerTrip,
                    )),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            Navigator.of(dialogContext).pop();
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PremiumPage()),
            );
          },
          style: FilledButton.styleFrom(
            backgroundColor: Brand.terracotta,
            foregroundColor: Colors.white,
          ),
          child: Text(l10n.premiumViewPremium),
        ),
      ],
    ),
  );
}
