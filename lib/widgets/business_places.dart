import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/business_place.dart';
import 'package:bagan_pilgrimage/services/business_places.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// UI for sponsored business listings: gold map pin, Explore
/// section + advertise banner, and the shared detail sheet.
/// Terracotta/cream/gold to match the rest of the app; sponsored
/// content is always labelled so it never reads as an organic
/// recommended place.

IconData businessCategoryIcon(String category) => switch (category) {
  'SHOP' => Icons.storefront_outlined,
  'RESORT' => Icons.villa_outlined,
  'KTV' => Icons.mic_outlined,
  'RESTAURANT' => Icons.restaurant_outlined,
  'HOTEL' => Icons.hotel_outlined,
  'CAFE' => Icons.local_cafe_outlined,
  _ => Icons.storefront_outlined,
};

String businessCategoryLabel(String category, {required bool isMy}) =>
    switch (category) {
      'SHOP' => isMy ? 'ဆိုင်' : 'Shop',
      'RESORT' => isMy ? 'အပန်းဖြေစခန်း' : 'Resort',
      'KTV' => 'KTV',
      'RESTAURANT' => isMy ? 'စားသောက်ဆိုင်' : 'Restaurant',
      'HOTEL' => isMy ? 'ဟိုတယ်' : 'Hotel',
      'CAFE' => isMy ? 'ကော်ဖီဆိုင်' : 'Café',
      _ => isMy ? 'လုပ်ငန်း' : 'Business',
    };

bool _isMy(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'my';

/// Tap-to-call with a copy fallback: if no dialer can open (or the
/// launch fails), the number is copied instead of dead-ending.
Future<void> callPhoneNumber(BuildContext context, String phone) async {
  final number = phone.trim();
  if (number.isEmpty) return;
  var launched = false;
  try {
    launched = await launchUrl(Uri(scheme: 'tel', path: number));
  } catch (_) {
    launched = false;
  }
  if (!launched && context.mounted) {
    await copyPhoneNumber(context, number);
  }
}

Future<void> copyPhoneNumber(BuildContext context, String phone) async {
  await Clipboard.setData(ClipboardData(text: phone.trim()));
  if (!context.mounted) return;
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(context.l10n.businessPhoneCopied)));
}

class SponsoredBadge extends StatelessWidget {
  const SponsoredBadge({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: Brand.gold,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star, size: compact ? 11 : 13, color: Brand.terracotta),
          const SizedBox(width: 3),
          Text(
            context.l10n.businessSponsored,
            style: TextStyle(
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.w800,
              color: Brand.terracotta,
            ),
          ),
        ],
      ),
    );
  }
}

/// Distinct gold sponsored pin for the map: category icon in a gold
/// disc with a star, name + Sponsored label chip underneath.
class BusinessMapPin extends StatelessWidget {
  const BusinessMapPin({super.key, required this.place, required this.onTap});

  final BusinessPlace place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Brand.gold,
              shape: BoxShape.circle,
              border: Border.all(color: Brand.terracotta, width: 2),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 4,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  businessCategoryIcon(place.category),
                  size: 18,
                  color: Brand.terracotta,
                ),
                const Positioned(
                  right: 1,
                  top: 1,
                  child: Icon(Icons.star, size: 9, color: Brand.terracotta),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Brand.cream,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Brand.gold, width: 1.4),
            ),
            child: Text(
              '${context.l10n.businessSponsored} • ${place.name}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Brand.terracotta,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Advertise here" banner: shops/resorts/KTV etc. can put their
/// business on the map by contacting the admin. Tap calls, the
/// copy button copies the number.
class AdvertiseBusinessBanner extends StatelessWidget {
  const AdvertiseBusinessBanner({super.key});

  @override
  Widget build(BuildContext context) {
    const phone = BusinessPlacesService.adminPhone;
    return Material(
      color: Brand.cream,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => callPhoneNumber(context, phone),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Brand.gold, width: 1.4),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                  color: Brand.gold,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.campaign_outlined,
                  color: Brand.terracotta,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.businessAdvertiseTitle,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: Brand.terracotta,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.l10n.businessAdvertiseBody,
                      style: const TextStyle(fontSize: 12, height: 1.3),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      phone,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Brand.terracotta,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: context.l10n.businessCopyPhone,
                icon: const Icon(
                  Icons.copy_outlined,
                  color: Brand.terracotta,
                  size: 19,
                ),
                onPressed: () => copyPhoneNumber(context, phone),
              ),
              IconButton(
                tooltip: context.l10n.businessCall,
                icon: const Icon(
                  Icons.call_outlined,
                  color: Brand.terracotta,
                  size: 19,
                ),
                onPressed: () => callPhoneNumber(context, phone),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Explore's sponsored/business section for the selected city (or
/// the selected country in the all-cities view). The advertise
/// banner always shows; the cards row appears only when the city
/// actually has listings, so an empty city adds no empty-section
/// noise and never disturbs the lists below.
class BusinessPlacesSection extends StatefulWidget {
  const BusinessPlacesSection({
    super.key,
    required this.cityKeys,
    required this.countryKey,
  });

  /// Names of the selected city (English, id, Burmese); empty in
  /// the all-cities view.
  final List<String> cityKeys;
  final String countryKey;

  @override
  State<BusinessPlacesSection> createState() => _BusinessPlacesSectionState();
}

class _BusinessPlacesSectionState extends State<BusinessPlacesSection> {
  List<BusinessPlace> _places = const [];
  int _loadSeq = 0;

  String get _scopeKey => '${widget.cityKeys.join('|')}#${widget.countryKey}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(BusinessPlacesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldScope = '${oldWidget.cityKeys.join('|')}#${oldWidget.countryKey}';
    if (oldScope != _scopeKey) _load();
  }

  Future<void> _load() async {
    final seq = ++_loadSeq;
    final places = widget.cityKeys.isEmpty
        ? await BusinessPlacesService.forCountry(widget.countryKey)
        : await BusinessPlacesService.forCity(widget.cityKeys);
    if (mounted && seq == _loadSeq) {
      setState(() => _places = places);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AdvertiseBusinessBanner(),
          if (_places.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.star,
                  size: 17,
                  color: Brand.terracotta,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    context.l10n.businessSectionTitle,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Brand.terracotta,
                    ),
                  ),
                ),
                const SponsoredBadge(compact: true),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 118,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _places.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) =>
                    _BusinessCard(place: _places[index]),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BusinessCard extends StatelessWidget {
  const _BusinessCard({required this.place});

  final BusinessPlace place;

  @override
  Widget build(BuildContext context) {
    final isMy = _isMy(context);
    return Material(
      color: Brand.cream,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => showBusinessPlaceSheet(context, place),
        child: Container(
          width: 218,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Brand.terracotta.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: place.hasPhoto
                    ? Image.network(
                        place.photoUrl,
                        width: 62,
                        height: 98,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _photoFallback(),
                      )
                    : _photoFallback(),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SponsoredBadge(compact: true),
                    const SizedBox(height: 5),
                    Text(
                      place.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        businessCategoryLabel(place.category, isMy: isMy),
                        if (place.city.isNotEmpty) place.city,
                      ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                    if (place.description.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        place.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, height: 1.25),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _photoFallback() {
    return Container(
      width: 62,
      height: 98,
      color: Brand.gold.withValues(alpha: 0.35),
      child: Icon(
        businessCategoryIcon(place.category),
        color: Brand.terracotta,
        size: 28,
      ),
    );
  }
}

/// Shared detail sheet for a sponsored listing (map pin tap and
/// Explore card tap land here).
Future<void> showBusinessPlaceSheet(
  BuildContext context,
  BusinessPlace place,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Brand.cream,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (sheetContext) {
      final isMy = _isMy(sheetContext);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Brand.terracotta.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              if (place.hasPhoto) ...[
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.network(
                    place.photoUrl,
                    height: 190,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      place.name,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Brand.terracotta,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const SponsoredBadge(),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    businessCategoryIcon(place.category),
                    size: 17,
                    color: Brand.terracotta,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      [
                        businessCategoryLabel(place.category, isMy: isMy),
                        if (place.city.isNotEmpty) place.city,
                        if (place.country.isNotEmpty) place.country,
                      ].join(' • '),
                      style: const TextStyle(fontSize: 13.5),
                    ),
                  ),
                ],
              ),
              if (place.description.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  place.description,
                  style: const TextStyle(fontSize: 14, height: 1.45),
                ),
              ],
              if (place.hasPhone) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Brand.terracotta,
                          foregroundColor: Brand.cream,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                        onPressed: () =>
                            callPhoneNumber(sheetContext, place.phone),
                        icon: const Icon(Icons.call_outlined, size: 18),
                        label: Text(
                          '${sheetContext.l10n.businessCall} ${place.phone}',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      tooltip: sheetContext.l10n.businessCopyPhone,
                      icon: const Icon(
                        Icons.copy_outlined,
                        color: Brand.terracotta,
                      ),
                      onPressed: () =>
                          copyPhoneNumber(sheetContext, place.phone),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}
