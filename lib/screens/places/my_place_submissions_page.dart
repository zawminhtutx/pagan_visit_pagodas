import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/places/place_detail_page.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// My Add Location submissions with visibility + approval status
/// (ကျွန်ုပ် တင်သွင်းထားသော နေရာများ). Login required server-side;
/// guest/offline shows a clear message instead of crashing.
class MyPlaceSubmissionsPage extends StatefulWidget {
  const MyPlaceSubmissionsPage({super.key});

  @override
  State<MyPlaceSubmissionsPage> createState() =>
      _MyPlaceSubmissionsPageState();
}

class _MyPlaceSubmissionsPageState extends State<MyPlaceSubmissionsPage> {
  late Future<List<PlaceSubmission>> _future = _load();

  Future<List<PlaceSubmission>> _load() async {
    if (!AppSettings.instance.isLoggedIn) {
      throw ApiException(context.l10n.addLocationLoginRequired);
    }
    return ApiClient.instance.myPlaceSubmissions();
  }

  String _statusLabel(PlaceSubmission item) => switch (item.status) {
    'APPROVED' => context.l10n.placeStatusApproved,
    'REJECTED' => context.l10n.placeStatusRejected,
    _ => context.l10n.placeStatusPending,
  };

  Color _statusColor(PlaceSubmission item) => switch (item.status) {
    'APPROVED' => const Color(0xFF4C7A45),
    'REJECTED' => const Color(0xFFB3261E),
    _ => const Color(0xFFD9A441),
  };

  String _visibilityLabel(PlaceSubmission item) => switch (item.visibility) {
    'PRIVATE' => context.l10n.visibilityPrivate,
    'FRIENDS' => context.l10n.visibilityFriends,
    _ => context.l10n.visibilityPublic,
  };

  IconData _visibilityIcon(PlaceSubmission item) =>
      switch (item.visibility) {
        'PRIVATE' => Icons.lock_outline,
        'FRIENDS' => Icons.group_outlined,
        _ => Icons.public,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.myPlaceSubmissions)),
      body: FutureBuilder<List<PlaceSubmission>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.cloud_off_outlined,
                      size: 40,
                      color: Brand.terracotta,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      snapshot.error
                          .toString()
                          .replaceFirst('Exception: ', ''),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => setState(() => _future = _load()),
                      child: Text(context.l10n.videoJobRetry),
                    ),
                  ],
                ),
              ),
            );
          }
          final items = snapshot.data ?? const <PlaceSubmission>[];
          if (items.isEmpty) {
            return Center(child: Text(context.l10n.myPlaceSubmissionsEmpty));
          }
          return RefreshIndicator(
            onRefresh: () async => setState(() => _future = _load()),
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = items[index];
                return Card(
                  clipBehavior: Clip.antiAlias,
                  color: Brand.cream,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: Brand.terracotta.withValues(alpha: 0.28),
                    ),
                  ),
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            PlaceDetailPage(place: item.toPagoda()),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: item.photoUrls.isEmpty
                                ? Container(
                                    width: 64,
                                    height: 64,
                                    color: Brand.terracotta.withValues(
                                      alpha: 0.12,
                                    ),
                                    child: Icon(
                                      item.kind.icon,
                                      color: item.kind.color,
                                    ),
                                  )
                                : Image.network(
                                    item.photoUrls.first,
                                    width: 64,
                                    height: 64,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      width: 64,
                                      height: 64,
                                      color: Brand.terracotta.withValues(
                                        alpha: 0.12,
                                      ),
                                      child: Icon(
                                        item.kind.icon,
                                        color: item.kind.color,
                                      ),
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.name,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      avatar: Icon(
                                        _visibilityIcon(item),
                                        size: 16,
                                        color: Brand.terracotta,
                                      ),
                                      label: Text(_visibilityLabel(item)),
                                    ),
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      backgroundColor: _statusColor(
                                        item,
                                      ).withValues(alpha: 0.16),
                                      label: Text(
                                        _statusLabel(item),
                                        style: TextStyle(
                                          color: _statusColor(item),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (item.cityName.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    item.cityName,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                                if (item.adminNote.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    '${context.l10n.placeAdminNote}: ${item.adminNote}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(color: Brand.terracotta),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right,
                            color: Brand.terracotta,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
