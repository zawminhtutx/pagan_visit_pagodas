import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/places/place_detail_page.dart';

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
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(icon),
            const SizedBox(height: 8),
            Text('$count', style: Theme.of(context).textTheme.headlineSmall),
            Text(label),
            const SizedBox(height: 4),
            Text(
              'စာရင်းကြည့်ရန်',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    ),
  );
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
