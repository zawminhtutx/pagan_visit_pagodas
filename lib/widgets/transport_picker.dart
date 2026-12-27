import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/transport_mode.dart';

class TransportPicker {
  static Future<TransportMode?> show(BuildContext context) {
    return showModalBottomSheet<TransportMode>(
      context: context,
      showDragHandle: true,
      builder: (context) => const TransportPickerSheet(),
    );
  }
}

class TransportPickerSheet extends StatelessWidget {
  const TransportPickerSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('သွားလာမည့် ယာဉ်', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'ခရီးစဉ် စတင်ရန် ယာဉ်အမျိုးအစား ရွေးပါ။',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.05,
            children: [
              for (final mode in TransportMode.values)
                InkWell(
                  onTap: () => Navigator.pop(context, mode),
                  borderRadius: BorderRadius.circular(12),
                  child: Ink(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(mode.icon, size: 32),
                        const SizedBox(height: 8),
                        Text(mode.label, textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
