import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';

/// Report a shared place (နေရာ တိုင်ကြားရန်, roadmap item 7).
///
/// Login required: routes to signup first, like place reviews do. Returns
/// true when a report was sent, so the caller can show the success
/// snackbar on its own (still-mounted) context.
Future<bool> showPlaceReportSheet(
  BuildContext context, {
  required Pagoda place,
}) async {
  if (!AppSettings.instance.isLoggedIn) {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const SignupPage()));
    if (!context.mounted || !AppSettings.instance.isLoggedIn) return false;
  }
  if (!context.mounted) return false;
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _PlaceReportSheet(place: place),
  );
  return sent ?? false;
}

class _PlaceReportSheet extends StatefulWidget {
  const _PlaceReportSheet({required this.place});
  final Pagoda place;

  @override
  State<_PlaceReportSheet> createState() => _PlaceReportSheetState();
}

class _PlaceReportSheetState extends State<_PlaceReportSheet> {
  final _detail = TextEditingController();
  PlaceReportReason _reason = PlaceReportReason.spam;
  bool _sending = false;
  String? _error;

  bool get _isMy => Localizations.localeOf(context).languageCode == 'my';
  String _t(String my, String en) => _isMy ? my : en;

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ApiClient.instance.reportPlace(
        widget.place.id,
        _reason.apiValue,
        _detail.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          4,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _t('နေရာ တိုင်ကြားရန်', 'Report place'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.place.mmName,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              RadioGroup<PlaceReportReason>(
                groupValue: _reason,
                onChanged: (value) {
                  if (value != null) setState(() => _reason = value);
                },
                child: Column(
                  children: [
                    for (final reason in PlaceReportReason.values)
                      RadioListTile<PlaceReportReason>(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: reason,
                        title: Text(reason.label(isMy: _isMy)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _detail,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: _t(
                    'အသေးစိတ် (မထည့်လည်းရသည်)',
                    'Detail (optional)',
                  ),
                  border: const OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _sending
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: Text(_t('မလုပ်တော့ပါ', 'Cancel')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _sending ? null : _submit,
                      child: _sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_t('တိုင်ကြားမည်', 'Report')),
                    ),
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
