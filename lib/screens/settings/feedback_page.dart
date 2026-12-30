import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/app_version.dart';
import 'package:bagan_pilgrimage/models/feedback.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// "Developer team သို့ အကြံပေးမည်" — send feedback (category, message,
/// optional gallery screenshot) to the developer team and see the status
/// of feedback already sent. App version and platform are attached
/// automatically so the team can reproduce the report.
class FeedbackPage extends StatefulWidget {
  const FeedbackPage({super.key});

  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<FeedbackPage> {
  final _message = TextEditingController();
  FeedbackCategory _category = FeedbackCategory.error;
  Uint8List? _screenshotBytes;
  bool _sending = false;
  String? _error;
  bool _sent = false;

  late Future<List<FeedbackItem>> _mine = _loadMine();

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<List<FeedbackItem>> _loadMine() async {
    if (!AppSettings.instance.isLoggedIn) return const [];
    return ApiClient.instance.myFeedback();
  }

  void _reloadMine() {
    if (mounted) setState(() => _mine = _loadMine());
  }

  String get _platform => Platform.operatingSystem;

  String get _deviceInfo =>
      '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';

  Future<void> _attachScreenshot() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 70,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    if (bytes.length > 2500000) {
      setState(() => _error = context.l10n.feedbackScreenshotTooLarge);
      return;
    }
    setState(() {
      _screenshotBytes = bytes;
      _error = null;
    });
  }

  Future<void> _send() async {
    final l10n = context.l10n;
    final message = _message.text.trim();
    if (message.isEmpty) {
      setState(() => _error = l10n.feedbackMessageRequired);
      return;
    }
    if (!AppSettings.instance.isLoggedIn) {
      setState(() => _error = l10n.feedbackLoginRequired);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
      _sent = false;
    });
    try {
      await ApiClient.instance.submitFeedback(
        category: _category,
        message: message,
        screenshotDataUri: _screenshotBytes == null
            ? null
            : 'data:image/jpeg;base64,${base64Encode(_screenshotBytes!)}',
        appVersion: AppVersion.label,
        platform: _platform,
        deviceInfo: _deviceInfo,
      );
      if (!mounted) return;
      setState(() {
        _sending = false;
        _sent = true;
        _screenshotBytes = null;
      });
      _message.clear();
      _reloadMine();
    } catch (_) {
      if (!mounted) return;
      // Keep the draft (message + screenshot) so nothing is lost offline;
      // the user can simply tap Send again when back online.
      setState(() {
        _sending = false;
        _error = l10n.feedbackErrorOffline;
      });
    }
  }

  String _categoryLabel(FeedbackCategory category) => switch (category) {
    FeedbackCategory.error => context.l10n.feedbackCategoryError,
    FeedbackCategory.ui => context.l10n.feedbackCategoryUi,
    FeedbackCategory.data => context.l10n.feedbackCategoryData,
    FeedbackCategory.other => context.l10n.feedbackCategoryOther,
  };

  IconData _categoryIcon(FeedbackCategory category) => switch (category) {
    FeedbackCategory.error => Icons.bug_report_outlined,
    FeedbackCategory.ui => Icons.palette_outlined,
    FeedbackCategory.data => Icons.storage_outlined,
    FeedbackCategory.other => Icons.lightbulb_outline,
  };

  String _statusLabel(String status) => switch (status) {
    'IN_PROGRESS' || 'REVIEWING' || 'READ' =>
        context.l10n.feedbackStatusInProgress,
    'DONE' || 'RESOLVED' || 'CLOSED' => context.l10n.feedbackStatusDone,
    'REJECTED' => context.l10n.feedbackStatusRejected,
    _ => context.l10n.feedbackStatusNew,
  };

  Color _statusColor(String status) => switch (status) {
    'IN_PROGRESS' || 'REVIEWING' || 'READ' => const Color(0xFFB7791F),
    'DONE' || 'RESOLVED' || 'CLOSED' => const Color(0xFF2E7D32),
    'REJECTED' => const Color(0xFF9E9E9E),
    _ => Brand.terracotta,
  };

  InputDecoration _fieldDecoration({required String label, String? hint}) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(
        color: Brand.terracotta.withValues(alpha: 0.45),
      ),
    );
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      border: border,
      enabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Brand.terracotta, width: 1.6),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final loggedIn = AppSettings.instance.isLoggedIn;
    return Scaffold(
      backgroundColor: Brand.cream,
      appBar: AppBar(
        backgroundColor: Brand.cream,
        title: Text(l10n.feedbackTitle),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Terracotta header card, matching the start-trip brand card.
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Brand.terracotta,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Brand.gold.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.rate_review_outlined,
                    color: Brand.gold,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.feedbackTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: Brand.cream,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.feedbackIntro,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Brand.cream.withValues(alpha: 0.88),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            l10n.feedbackCategory,
            style: theme.textTheme.titleSmall?.copyWith(
              color: Brand.terracotta,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final category in FeedbackCategory.values)
                ChoiceChip(
                  avatar: Icon(
                    _categoryIcon(category),
                    size: 18,
                    color: _category == category
                        ? Brand.gold
                        : Brand.terracotta,
                  ),
                  label: Text(_categoryLabel(category)),
                  selected: _category == category,
                  selectedColor: Brand.terracotta,
                  backgroundColor: Colors.white,
                  side: BorderSide(
                    color: Brand.terracotta.withValues(alpha: 0.45),
                  ),
                  labelStyle: TextStyle(
                    color: _category == category
                        ? Brand.cream
                        : Brand.terracotta,
                    fontWeight: FontWeight.w700,
                  ),
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _category = category),
                ),
            ],
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _message,
            minLines: 4,
            maxLines: 8,
            maxLength: 2000,
            decoration: _fieldDecoration(
              label: l10n.feedbackMessageLabel,
              hint: l10n.feedbackMessageHint,
            ),
          ),
          const SizedBox(height: 6),
          if (_screenshotBytes == null)
            OutlinedButton.icon(
              onPressed: _sending ? null : _attachScreenshot,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text('Attach screenshot'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Brand.terracotta,
                side: BorderSide(
                  color: Brand.terracotta.withValues(alpha: 0.55),
                ),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Brand.terracotta.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(
                      _screenshotBytes!,
                      width: 64,
                      height: 64,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(l10n.feedbackScreenshotAttached)),
                  TextButton(
                    onPressed: _sending
                        ? null
                        : () => setState(() => _screenshotBytes = null),
                    child: const Text('Remove'),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Text(
            l10n.feedbackAttachHint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: Brand.terracotta.withValues(alpha: 0.75),
            ),
          ),
          if (_sent) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5E9),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFA5D6A7)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.check_circle,
                    color: Color(0xFF2E7D32),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.feedbackSuccessTitle,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1B5E20),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(l10n.feedbackSuccessBody),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFEBEE),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFEF9A9A)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.cloud_off_outlined, color: Brand.terracotta),
                  const SizedBox(width: 10),
                  Expanded(child: Text(_error!)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _sending ? null : _send,
            icon: _sending
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Brand.cream,
                    ),
                  )
                : const Icon(Icons.send_outlined),
            label: Text(_sending ? 'Sending…' : 'Send feedback'),
            style: FilledButton.styleFrom(
              backgroundColor: Brand.terracotta,
              foregroundColor: Brand.cream,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (!loggedIn) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SignupPage()),
                );
                _reloadMine();
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: Brand.terracotta,
                side: BorderSide(
                  color: Brand.terracotta.withValues(alpha: 0.55),
                ),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text('Sign in'),
            ),
          ],
          const SizedBox(height: 28),
          Text(
            l10n.feedbackMyTitle,
            style: theme.textTheme.titleMedium?.copyWith(
              color: Brand.terracotta,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          if (!loggedIn)
            Text(l10n.feedbackLoginRequired, style: theme.textTheme.bodyMedium)
          else
            FutureBuilder<List<FeedbackItem>>(
              future: _mine,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return Row(
                    children: [
                      Expanded(child: Text(l10n.feedbackErrorOffline)),
                      TextButton(
                        onPressed: _reloadMine,
                        child: const Text('Retry'),
                      ),
                    ],
                  );
                }
                final items = snapshot.data ?? const <FeedbackItem>[];
                if (items.isEmpty) {
                  return Text(
                    l10n.feedbackMyEmpty,
                    style: theme.textTheme.bodyMedium,
                  );
                }
                return Column(
                  children: [
                    for (final item in items) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Brand.terracotta.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  _categoryIcon(item.category),
                                  size: 18,
                                  color: Brand.terracotta,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    _categoryLabel(item.category),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Brand.terracotta,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _statusColor(
                                      item.status,
                                    ).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    _statusLabel(item.status),
                                    style: TextStyle(
                                      color: _statusColor(item.status),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(item.message),
                            if (item.reply.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Brand.cream,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(item.reply),
                              ),
                            ],
                            if (item.createdAt != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                item.createdAt!.toLocal().toString().split(
                                  '.',
                                ).first,
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}
