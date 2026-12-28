import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/services/app_settings.dart';

/// Post/comment timestamps (ပို့စ် အချိန်): relative time plus the
/// exact date/time alongside, in Burmese or English. Tapping shows
/// the full exact date/time in a dialog. Pure formatting helpers are
/// top-level so they are unit-testable.

const _monthsEn = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

const _monthsMy = [
  'ဇန်နဝါရီ', 'ဖေဖော်ဝါရီ', 'မတ်', 'ဧပြီ', 'မေ', 'ဇွန်',
  'ဇူလိုင်', 'ဩဂုတ်', 'စက်တင်ဘာ', 'အောက်တိုဘာ', 'နိုဝင်ဘာ', 'ဒီဇင်ဘာ',
];

String _myDigits(String value) => value.replaceAllMapped(
  RegExp(r'[0-9]'),
  (match) => '၀၁၂၃၄၅၆၇၈၉'[int.parse(match.group(0)!)],
);

/// e.g. en `5m ago`, `3h ago`, `2d ago`; my `၅ မိနစ်အရင်` …
String formatRelativeTime(
  DateTime time, {
  required String localeCode,
  DateTime? now,
}) {
  final my = localeCode == 'my';
  final delta = (now ?? DateTime.now()).difference(time);
  String num(int value) => my ? _myDigits('$value') : '$value';
  if (delta.isNegative || delta.inMinutes < 1) {
    return my ? 'ယခုလေးတင်' : 'Just now';
  }
  if (delta.inMinutes < 60) {
    return my ? '${num(delta.inMinutes)} မိနစ်အရင်' : '${delta.inMinutes}m ago';
  }
  if (delta.inHours < 24) {
    return my ? '${num(delta.inHours)} နာရီအရင်' : '${delta.inHours}h ago';
  }
  if (delta.inDays < 7) {
    return my ? '${num(delta.inDays)} ရက်အရင်' : '${delta.inDays}d ago';
  }
  if (delta.inDays < 30) {
    final weeks = delta.inDays ~/ 7;
    return my ? '${num(weeks)} ပတ်အရင်' : '${weeks}w ago';
  }
  return formatExactDateTime(time, localeCode: localeCode);
}

/// e.g. en `28 Dec 2026, 4:41 PM`; my `၂၀၂၆ ဒီဇင်ဘာ ၂၈၊ ညနေ ၄:၄၁`.
String formatExactDateTime(DateTime time, {required String localeCode}) {
  final local = time.toLocal();
  final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  if (localeCode == 'my') {
    final period = local.hour < 12
        ? 'မနက်'
        : (local.hour < 18 ? 'ညနေ' : 'ည');
    return _myDigits(
      '${local.year} ${_monthsMy[local.month - 1]} ${local.day}၊ '
      '$period $hour12:$minute',
    );
  }
  final period = local.hour < 12 ? 'AM' : 'PM';
  return '${local.day} ${_monthsEn[local.month - 1]} ${local.year}, '
      '$hour12:$minute $period';
}

/// Relative + exact, e.g. `5m ago · 28 Dec 2026, 4:41 PM`.
/// [compact] shows relative only (comments); tapping either form
/// opens the exact date/time.
class PostTimeText extends StatelessWidget {
  const PostTimeText(
    this.time, {
    super.key,
    this.compact = false,
    this.style,
    this.color,
  });

  final DateTime time;
  final bool compact;
  final TextStyle? style;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final localeCode = AppSettings.instance.localeCode;
    final relative = formatRelativeTime(time, localeCode: localeCode);
    final exact = formatExactDateTime(time, localeCode: localeCode);
    final text = compact || relative == exact ? relative : '$relative · $exact';
    final theme = Theme.of(context);
    return Tooltip(
      message: exact,
      child: InkWell(
        onTap: () => showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(localeCode == 'my' ? 'တင်သည့်အချိန်' : 'Posted'),
            content: Text(exact),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style:
              style ??
              theme.textTheme.bodySmall?.copyWith(
                color: color ?? theme.colorScheme.onSurfaceVariant,
              ),
        ),
      ),
    );
  }
}
