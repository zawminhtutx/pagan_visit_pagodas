import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// Longest story video, in seconds.
const maxStoryVideo = Duration(seconds: 60);

/// Clamps a trim [value] (milliseconds) to a valid story range:
/// at most [maxStoryVideo] long, at least 1 second, inside [duration].
/// When the range would exceed the cap, the handle that moved wins,
/// matching how Facebook's trimmer behaves.
RangeValues clampStoryTrimRange({
  required RangeValues value,
  required RangeValues previous,
  required Duration duration,
}) {
  final maxMs = duration.inMilliseconds.toDouble();
  var start = value.start.clamp(0.0, maxMs);
  var end = value.end.clamp(0.0, maxMs);
  final capMs = maxStoryVideo.inMilliseconds.toDouble();
  if (end - start > capMs) {
    if (value.start != previous.start) {
      start = end - capMs;
    } else {
      end = start + capMs;
    }
  }
  if (end - start < 1000) {
    end = (start + 1000).clamp(0.0, maxMs);
    if (end - start < 1000) start = (end - 1000).clamp(0.0, maxMs);
  }
  return RangeValues(start, end);
}

String formatTrimTime(Duration value) {
  final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

/// Inline trim controls shown on the story compose screen when the
/// selected video is longer than one minute (Facebook-style): a timeline
/// with start/end handles over the compose screen itself, instead of a
/// separate trim page. Trimming itself happens when the user taps Share.
class StoryTrimPanel extends StatelessWidget {
  const StoryTrimPanel({
    super.key,
    required this.duration,
    required this.range,
    required this.onChanged,
    required this.isPlaying,
    required this.onTogglePlay,
    this.enabled = true,
  });

  /// Full length of the source video.
  final Duration duration;

  /// Selected range, in milliseconds.
  final RangeValues range;
  final ValueChanged<RangeValues> onChanged;
  final bool isPlaying;
  final VoidCallback onTogglePlay;
  final bool enabled;

  Duration get _start => Duration(milliseconds: range.start.round());
  Duration get _end => Duration(milliseconds: range.end.round());

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final maxMs = duration.inMilliseconds.toDouble().clamp(1000.0, 1e9);
    final selectedSeconds = (_end - _start).inSeconds;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: BoxDecoration(
        color: const Color(0xCC18191A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Brand.terracotta,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.content_cut_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.storyTrimTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Brand.gold.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${selectedSeconds}s / 60s',
                  style: const TextStyle(
                    color: Brand.gold,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            l10n.storyTrimHint,
            style: const TextStyle(color: Colors.white70, fontSize: 12.5),
          ),
          Row(
            children: [
              IconButton(
                onPressed: enabled ? onTogglePlay : null,
                tooltip: isPlaying ? 'Pause' : 'Preview',
                icon: Icon(
                  isPlaying
                      ? Icons.pause_circle_filled_rounded
                      : Icons.play_circle_filled_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: Brand.gold,
                    inactiveTrackColor: Colors.white24,
                    thumbColor: Colors.white,
                    overlayColor: Brand.gold.withValues(alpha: 0.2),
                    rangeThumbShape: const RoundRangeSliderThumbShape(
                      enabledThumbRadius: 10,
                    ),
                    trackHeight: 6,
                  ),
                  child: RangeSlider(
                    min: 0,
                    max: maxMs,
                    values: RangeValues(
                      range.start.clamp(0.0, maxMs),
                      range.end.clamp(0.0, maxMs),
                    ),
                    onChanged: enabled
                        ? (value) => onChanged(
                            clampStoryTrimRange(
                              value: value,
                              previous: range,
                              duration: duration,
                            ),
                          )
                        : null,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 48, right: 12, bottom: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  formatTrimTime(_start),
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                // Expanded so the localized range sentence wraps on
                // narrow phones instead of overflowing the row
                // (Codex P2 on #25).
                Expanded(
                  child: Text(
                    l10n.storyTrimSelected(
                      formatTrimTime(_start),
                      formatTrimTime(_end),
                      selectedSeconds,
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  formatTrimTime(_end),
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
