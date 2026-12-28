import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/screens/social/story_video_trim_page.dart';

void main() {
  const duration = Duration(minutes: 3);

  test('range within one minute is unchanged', () {
    final result = clampStoryTrimRange(
      value: const RangeValues(10000, 50000),
      previous: const RangeValues(0, 60000),
      duration: duration,
    );
    expect(result.start, 10000);
    expect(result.end, 50000);
  });

  test('moving the end handle past 60s pulls the start forward', () {
    final result = clampStoryTrimRange(
      value: const RangeValues(0, 90000),
      previous: const RangeValues(0, 60000),
      duration: duration,
    );
    expect(result.end - result.start, 60000);
    expect(result.end, 90000);
  });

  test('moving the start handle back past 60s pulls the end back', () {
    final result = clampStoryTrimRange(
      value: const RangeValues(0, 120000),
      previous: const RangeValues(60000, 120000),
      duration: duration,
    );
    expect(result.end - result.start, 60000);
    expect(result.start, 0);
  });

  test('range is clamped inside the video and at least 1 second', () {
    final result = clampStoryTrimRange(
      value: const RangeValues(179500, 200000),
      previous: const RangeValues(120000, 180000),
      duration: duration,
    );
    expect(result.end, 180000);
    expect(result.end - result.start, greaterThanOrEqualTo(1000));
  });

  test('formatTrimTime pads minutes and seconds', () {
    expect(formatTrimTime(const Duration(seconds: 65)), '01:05');
    expect(formatTrimTime(Duration.zero), '00:00');
  });
}
