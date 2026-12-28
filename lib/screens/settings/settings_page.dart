import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/auth/account_change_page.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/screens/community/community_section.dart';
import 'package:bagan_pilgrimage/screens/settings/account_settings_page.dart';
import 'package:bagan_pilgrimage/screens/settings/feedback_page.dart';
import 'package:bagan_pilgrimage/screens/settings/profile_page.dart';
import 'package:bagan_pilgrimage/widgets/account_switcher.dart';
import 'package:bagan_pilgrimage/widgets/confirm_dialog.dart';
import 'package:bagan_pilgrimage/widgets/google_logo.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.data});
  final BaganData data;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _store = JourneyStore();
  final _settings = AppSettings.instance;
  bool _pushBusy = false;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettings);
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettings);
    super.dispose();
  }

  void _onSettings() {
    if (mounted) setState(() {});
  }

  Future<void> _exportBackup() async {
    final raw = await _store.exportRaw();
    await Clipboard.setData(ClipboardData(text: raw));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.backupCopied)),
    );
  }

  Future<void> _importBackup() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.importBackupTitle),
        content: TextField(
          controller: controller,
          maxLines: 8,
          decoration: InputDecoration(
            hintText: context.l10n.importBackupHint,
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(context.l10n.importAction),
          ),
        ],
      ),
    );
    if (result == null || result.trim().isEmpty) return;
    if (!mounted) return;
    final confirmed = await confirmAction(
      context,
      title: context.l10n.importBackupConfirmTitle,
      message: context.l10n.importBackupConfirmMessage,
      confirmLabel: context.l10n.importAction,
    );
    if (!confirmed) return;
    try {
      await _store.importRaw(result);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.backupImported)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.backupInvalidJson)),
      );
    }
  }

  Future<void> _setPushNotifications(bool value) async {
    if (_pushBusy) return;
    setState(() => _pushBusy = true);
    try {
      if (value) {
        final result = await PushNotifications.instance.enableFromSettings();
        if (!mounted) return;
        final message = switch (result) {
          PushEnableResult.enabled => null,
          PushEnableResult.permissionDenied =>
            context.l10n.pushPermissionDenied,
          PushEnableResult.unavailable => context.l10n.pushUnavailable,
        };
        if (message != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(message)));
        }
      } else {
        await PushNotifications.instance.disableFromSettings();
      }
    } finally {
      if (mounted) setState(() => _pushBusy = false);
    }
  }

  String _syncStatus() {
    if (!JourneySync.online) {
      return context.l10n.syncOffline;
    }
    final at = _settings.lastSyncAt;
    if (at == null) return context.l10n.syncOnlineHint;
    final stamp =
        '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    return context.l10n.lastSync(stamp);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loggedIn = _settings.isLoggedIn;
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.settings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(context.l10n.account, style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.person_outline),
            title: Text(context.l10n.profile),
            subtitle: Text(
              loggedIn ? _settings.authEmail : context.l10n.profileSubtitle,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ProfilePage(data: widget.data),
              ),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.manage_accounts_outlined),
            title: Text(context.l10n.accountSettingsTitle),
            subtitle: Text(context.l10n.accountSettingsSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const AccountSettingsPage(),
              ),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.email_outlined),
            title: Text(context.l10n.hideEmail),
            subtitle: Text(context.l10n.hideEmailSubtitle),
            value: _settings.hideAccountEmail,
            onChanged: _settings.setHideAccountEmail,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.rate_review_outlined),
            title: Text(context.l10n.feedbackTitle),
            subtitle: Text(context.l10n.feedbackSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const FeedbackPage()),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.edit_note_outlined),
            title: Text(context.l10n.communityMyProposals),
            subtitle: Text(context.l10n.communityMyProposalsSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const MyProposalsPage()),
            ),
          ),
          if (loggedIn) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: _settings.isGoogleAccount
                  ? const GoogleLogo(size: 22)
                  : const Icon(Icons.verified_user_outlined),
              title: Text(_settings.authEmail),
              subtitle: Text(_syncStatus()),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const AccountChangePage(fromLogout: true),
                ),
              ),
              child: Text(context.l10n.logOut),
            ),
          ] else
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SignupPage()),
              ),
              icon: const GoogleLogo(size: 20, boxed: true),
              label: Text(context.l10n.signUpWithGoogle),
            ),
          const Divider(height: 32),
          Text(
            context.l10n.notificationsSectionTitle,
            style: theme.textTheme.titleLarge,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.notifications_outlined),
            title: Text(context.l10n.pushNotificationsTitle),
            subtitle: Text(context.l10n.pushNotificationsSubtitle),
            value: _settings.pushNotificationsEnabled,
            onChanged: _pushBusy ? null : _setPushNotifications,
          ),
          const Divider(height: 32),
          Text(context.l10n.language, style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: [
              for (final language in AppLocales.all)
                ButtonSegment(
                  value: language.code,
                  label: Text(language.nativeName),
                ),
            ],
            selected: {_settings.localeCode},
            onSelectionChanged: (selection) =>
                _settings.setLocaleCode(selection.first),
          ),
          const SizedBox(height: 4),
          Text(
            context.l10n.languageSubtitle,
            style: theme.textTheme.bodySmall,
          ),
          const Divider(height: 32),
          Text(context.l10n.tripSection, style: theme.textTheme.titleLarge),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.my_location_outlined),
            title: Text(context.l10n.autoDetectLocationTitle),
            subtitle: Text(context.l10n.autoDetectLocationSubtitle),
            value: _settings.autoDetectLocation,
            // Turning this on clears the manual country/city lock (see
            // AppSettings.setAutoDetectLocation); detection then runs on
            // the next launch.
            onChanged: _settings.setAutoDetectLocation,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.l10n.autoPauseTitle),
            subtitle: Text(context.l10n.autoPauseSubtitle),
            value: _settings.autoPause,
            onChanged: _settings.setAutoPause,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.l10n.keepAwakeTitle),
            subtitle: Text(context.l10n.keepAwakeSubtitle),
            value: _settings.keepAwake,
            onChanged: (value) async {
              await _settings.setKeepAwake(value);
              await LiveTripTracker.instance.applySettings();
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.l10n.lastTransport),
            subtitle: Text(_settings.lastMode.label),
            leading: Icon(_settings.lastMode.icon),
          ),
          const Divider(height: 32),
          Text(context.l10n.backup, style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _exportBackup,
                  icon: const Icon(Icons.copy_all_outlined),
                  label: Text(context.l10n.exportBackup),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _importBackup,
                  icon: const Icon(Icons.paste_outlined),
                  label: Text(context.l10n.importBackup),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(context.l10n.settingsStorageNote),
          const SizedBox(height: 24),
          Text(context.l10n.versionLabel(AppVersion.label), style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}
