import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/places/place_detail_page.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// One records entry (saved places / routes / posts / trip history),
/// shown in the records screen's two-column grid.
class JourneyCount extends StatelessWidget {
  const JourneyCount({
    super.key,
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final int count;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Brand.cream,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Brand.gold.withValues(alpha: 0.55)),
            boxShadow: [
              BoxShadow(
                color: Brand.terracotta.withValues(alpha: 0.10),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Brand.gold, Brand.terracotta],
                  ),
                ),
                child: Icon(icon, color: Brand.cream, size: 25),
              ),
              const SizedBox(height: 10),
              Text(
                '$count',
                maxLines: 1,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: Brand.terracotta,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF3E2A20),
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'စာရင်းကြည့်ရန်',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: const Color(0xFF8A6A58),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 15,
                    color: Color(0xFF8A6A58),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class JourneySection extends StatelessWidget {
  const JourneySection({
    super.key,
    required this.title,
    required this.places,
    required this.onChanged,
    this.onEdit,
    this.onDelete,
  });
  final String title;
  final List<Pagoda> places;
  final VoidCallback onChanged;
  final ValueChanged<Pagoda>? onEdit;
  final ValueChanged<Pagoda>? onDelete;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge),
      if (places.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('မရှိသေးပါ။'),
        )
      else
        ...places.map(
          (place) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(place.kind.icon, color: place.kind.color),
            title: Text(place.mmName),
            subtitle: Text(
              [
                place.kind.label,
                if (place.engName.isNotEmpty) place.engName,
              ].join('  •  '),
            ),
            trailing: !(place.isCustom && (onEdit != null || onDelete != null))
                ? null
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (onEdit != null && place.isCustom)
                        IconButton(
                          tooltip: 'ပြင်ဆင်ရန်',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => onEdit!(place),
                        ),
                      if (onDelete != null && place.isCustom)
                        IconButton(
                          tooltip: 'ဖျက်ရန်',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => onDelete!(place),
                        ),
                    ],
                  ),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PlaceDetailPage(place: place),
                ),
              );
              onChanged();
            },
          ),
        ),
    ],
  );
}
