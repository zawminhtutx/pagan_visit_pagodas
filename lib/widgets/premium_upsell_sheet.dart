import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/services/app_settings.dart';
import 'package:bagan_pilgrimage/services/trip_blog_style.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// Premium upsell tied to blog quality: shown when a free user taps
/// a premium template/music track, or hits the per-trip photo/video
/// limit. The pitch is the blog itself — unlimited photos/videos in
/// the trip story, HD quality, every template and music track —
/// not generic "more features".
Future<void> showPremiumUpsell(BuildContext context, {String? reason}) {
  final en = AppSettings.instance.localeCode == 'en';
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final theme = Theme.of(context);
      Widget benefit(IconData icon, String my, String enText) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Icon(icon, color: Brand.terracotta, size: 22),
            const SizedBox(width: 12),
            Expanded(child: Text(en ? enText : my)),
          ],
        ),
      );
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.workspace_premium_rounded,
                    color: Brand.gold,
                    size: 34,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      en
                          ? 'Make this trip blog shine'
                          : 'ခရီး blog ကို ပိုလှအောင် လုပ်ပါ',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              if (reason != null && reason.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(reason, style: theme.textTheme.bodyMedium),
              ],
              const SizedBox(height: 14),
              benefit(
                Icons.photo_library_rounded,
                'ခရီးစဉ်တစ်ခု photo/video အကန့်အသတ်မဲ့ (free: photo ၁၀ ပုံ၊ video ၃ ခု)',
                'Unlimited photos/videos per trip (free: 10 photos, 3 videos)',
              ),
              benefit(
                Icons.high_quality_rounded,
                'HD အရည်အသွေး — blog နဲ့ share card ပိုကြည်လင်',
                'HD quality for the blog and share card',
              ),
              benefit(
                Icons.style_rounded,
                'Template အားလုံး (နေဝင်ချိန်၊ ညဉ့်နက် အပါအဝင်)',
                'Every template, including Sunset and Midnight',
              ),
              benefit(
                Icons.music_note_rounded,
                'ဂီတအားလုံး (နေထွက်၊ ပျော်ရွှင် အပါအဝင်)',
                'Every music track, including Sunrise and Celebration',
              ),
              const SizedBox(height: 16),
              Text(
                TripBlogStyle.premiumPriceLabel(en ? 'en' : 'my'),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: Brand.terracotta,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                en
                    ? 'Premium is activated by the admin for now — '
                          'contact the developer team from Settings to upgrade.'
                    : 'လောလောဆယ် Premium ကို admin က ဖွင့်ပေးပါတယ် — '
                          'Settings ထဲက Developer team သို့ ဆက်သွယ်ပါ။',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                // Command labels stay in English.
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      );
    },
  );
}
