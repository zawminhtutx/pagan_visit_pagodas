import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/widgets/post_time.dart';

void main() {
  final now = DateTime(2026, 12, 28, 16, 41);

  test('relative time en/my', () {
    expect(
      formatRelativeTime(
        now.subtract(const Duration(minutes: 5)),
        localeCode: 'en',
        now: now,
      ),
      '5m ago',
    );
    expect(
      formatRelativeTime(
        now.subtract(const Duration(minutes: 5)),
        localeCode: 'my',
        now: now,
      ),
      '၅ မိနစ်အရင်',
    );
    expect(
      formatRelativeTime(
        now.subtract(const Duration(hours: 3)),
        localeCode: 'en',
        now: now,
      ),
      '3h ago',
    );
    expect(
      formatRelativeTime(
        now.subtract(const Duration(days: 2)),
        localeCode: 'my',
        now: now,
      ),
      '၂ ရက်အရင်',
    );
    expect(formatRelativeTime(now, localeCode: 'en', now: now), 'Just now');
  });

  test('exact date/time en/my', () {
    expect(
      formatExactDateTime(now, localeCode: 'en'),
      '28 Dec 2026, 4:41 PM',
    );
    expect(
      formatExactDateTime(now, localeCode: 'my'),
      '၂၀၂၆ ဒီဇင်ဘာ ၂၈၊ ညနေ ၄:၄၁',
    );
    // Older than a month: relative falls back to exact.
    expect(
      formatRelativeTime(
        DateTime(2026, 1, 2, 9, 5),
        localeCode: 'en',
        now: now,
      ),
      '2 Jan 2026, 9:05 AM',
    );
  });
}
