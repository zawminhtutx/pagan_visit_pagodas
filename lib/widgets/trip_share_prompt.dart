import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// Finish-time share prompt: a finished trip is never posted
/// publicly by default. [initial] is the visibility chosen in the
/// trip settings (pre-selected), but nothing goes public/friends
/// until the user confirms here. Returns the chosen visibility, or
/// null when dismissed — callers must treat dismissal as Only me
/// (PRIVATE), never as the pre-selected public option.
Future<PostVisibility?> showTripSharePrompt(
  BuildContext context, {
  required PostVisibility initial,
}) {
  return showModalBottomSheet<PostVisibility>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => _TripSharePrompt(initial: initial),
  );
}

class _TripSharePrompt extends StatefulWidget {
  const _TripSharePrompt({required this.initial});

  final PostVisibility initial;

  @override
  State<_TripSharePrompt> createState() => _TripSharePromptState();
}

class _TripSharePromptState extends State<_TripSharePrompt> {
  late PostVisibility _selected = widget.initial;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final options = <(PostVisibility, String, String)>[
      (PostVisibility.public, 'Public', l10n.finishSharePublicHint),
      (PostVisibility.friends, 'Friends', l10n.finishShareFriendsHint),
      (PostVisibility.private, 'Only me', l10n.finishSharePrivateHint),
    ];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Brand.gold, Brand.terracotta],
                    ),
                  ),
                  child: const Icon(
                    Icons.ios_share_rounded,
                    color: Brand.cream,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.finishShareTitle,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.finishShareHint,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            for (final (visibility, label, hint) in options) ...[
              _option(visibility, label, hint),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 6),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(_selected),
                style: FilledButton.styleFrom(
                  backgroundColor: Brand.terracotta,
                  foregroundColor: Brand.cream,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  'Confirm',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _option(PostVisibility visibility, String label, String hint) {
    final selected = _selected == visibility;
    final theme = Theme.of(context);
    return Material(
      color: selected ? Brand.terracotta : Brand.cream,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() => _selected = visibility),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? Brand.terracotta
                  : Brand.gold.withValues(alpha: 0.55),
            ),
          ),
          child: Row(
            children: [
              Icon(
                visibility.icon,
                color: selected ? Brand.cream : Brand.terracotta,
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: selected
                            ? Brand.cream
                            : const Color(0xFF3E2A20),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      hint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: selected
                            ? Brand.cream.withValues(alpha: 0.9)
                            : const Color(0xFF6B4A3A),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? Brand.cream : Brand.gold,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
