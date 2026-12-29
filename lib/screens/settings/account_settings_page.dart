import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/auth/account_change_page.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/screens/settings/legal_page.dart';
import 'package:bagan_pilgrimage/screens/settings/profile_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/confirm_dialog.dart';

/// Account settings (အကောင့် ဆက်တင်), social-app style sections:
/// profile info, password/security, privacy, notifications (master
/// push toggle + per-type), blocked users, language, data export,
/// legal pages, deactivate/delete, logout.
///
/// Server contract: PATCH /me/profile (existing), POST /me/password
/// (existing change-password endpoint), GET/PATCH /me/settings,
/// GET /me/blocked, DELETE /me/blocks/:userId, GET /me/export,
/// POST /me/deactivate, DELETE /me/account.
class AccountSettingsPage extends StatefulWidget {
  const AccountSettingsPage({super.key});

  @override
  State<AccountSettingsPage> createState() => _AccountSettingsPageState();
}

class _AccountSettingsPageState extends State<AccountSettingsPage> {
  final _settings = AppSettings.instance;
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _bio = TextEditingController();
  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();

  UserProfileData _profile = const UserProfileData.empty();
  AccountSettingsData _account = const AccountSettingsData();
  List<SocialUser> _blocked = const [];
  bool _loading = true;
  bool _busy = false;
  bool _pushBusy = false;
  String? _settingsError;
  String? _blockedError;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_refresh);
    _load();
  }

  @override
  void dispose() {
    _settings.removeListener(_refresh);
    for (final controller in [
      _name,
      _username,
      _bio,
      _currentPassword,
      _newPassword,
      _confirmPassword,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    if (!_settings.isLoggedIn) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    final profile = await SocialService.instance.loadProfile();
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _name.text = profile.displayName;
      _username.text = profile.username;
      _bio.text = profile.bio;
    });
    // Settings and blocked list load independently: one failing
    // endpoint (older backend) must not blank the whole screen.
    try {
      final account = await ApiClient.instance.getAccountSettings();
      if (mounted) {
        setState(() {
          _account = account;
          _settingsError = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _settingsError = _message(error));
    }
    await _loadBlocked();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadBlocked() async {
    try {
      final blocked = await ApiClient.instance.blockedUsers();
      if (mounted) {
        setState(() {
          _blocked = blocked;
          _blockedError = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _blockedError = _message(error));
    }
  }

  String _message(Object error) =>
      error.toString().replaceFirst('Exception: ', '');

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      _snack(_message(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveProfile() => _run(() async {
    final next = _profile.copyWith(
      displayName: _name.text.trim(),
      username: _username.text.trim(),
      bio: _bio.text.trim(),
    );
    final saved = await SocialService.instance.saveProfile(next);
    if (!mounted) return;
    setState(() => _profile = saved);
    _snack(context.l10n.profileSaved);
  });

  Future<void> _changePassword() async {
    final l10n = context.l10n;
    if (_newPassword.text.length < 8) {
      _snack(l10n.passwordTooShort);
      return;
    }
    if (_newPassword.text != _confirmPassword.text) {
      _snack(l10n.passwordMismatch);
      return;
    }
    await _run(() async {
      await ApiClient.instance.changePassword(
        currentPassword: _currentPassword.text,
        newPassword: _newPassword.text,
      );
      _currentPassword.clear();
      _newPassword.clear();
      _confirmPassword.clear();
      if (mounted) _snack(context.l10n.passwordChanged);
    });
  }

  /// Optimistic settings patch with revert + message on failure.
  Future<void> _patchSettings(
    AccountSettingsData next,
    Map<String, dynamic> patch,
  ) async {
    final previous = _account;
    setState(() => _account = next);
    try {
      final saved = await ApiClient.instance.patchAccountSettings(patch);
      if (mounted) setState(() => _account = saved);
    } catch (_) {
      if (!mounted) return;
      setState(() => _account = previous);
      _snack(context.l10n.settingsSaveFailed);
    }
  }

  Future<void> _setPush(bool value) async {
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
        if (message != null) _snack(message);
      } else {
        await PushNotifications.instance.disableFromSettings();
      }
    } finally {
      if (mounted) setState(() => _pushBusy = false);
    }
  }

  Future<void> _unblock(SocialUser user) => _run(() async {
    await ApiClient.instance.unblockUser(user.id);
    if (!mounted) return;
    setState(() {
      _blocked = [
        for (final item in _blocked)
          if (item.id != user.id) item,
      ];
    });
    _snack(context.l10n.unblockedMessage);
  });

  Future<void> _exportData() => _run(() async {
    final data = await ApiClient.instance.exportMyData();
    final json = const JsonEncoder.withIndent('  ').convert(data);
    // Save a copy in app documents and copy to clipboard for sharing.
    try {
      final directory = await getApplicationDocumentsDirectory();
      await File(
        '${directory.path}${Platform.pathSeparator}my-data-export.json',
      ).writeAsString(json);
    } catch (_) {}
    await Clipboard.setData(ClipboardData(text: json));
    if (mounted) _snack(context.l10n.dataExported);
  });

  Future<void> _deactivate() async {
    final l10n = context.l10n;
    final confirmed = await confirmAction(
      context,
      title: l10n.deactivateConfirmTitle,
      message: l10n.deactivateConfirmMessage,
      confirmLabel: 'Deactivate',
    );
    if (!confirmed || !mounted) return;
    await _run(() async {
      await ApiClient.instance.deactivateAccount();
      await GoogleAuth.signOut();
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    });
  }

  Future<void> _deleteAccount() async {
    final l10n = context.l10n;
    final confirmed = await confirmAction(
      context,
      title: l10n.deleteAccountConfirmTitle,
      message: l10n.deleteAccountConfirmMessage,
      confirmLabel: 'Delete account',
    );
    if (!confirmed || !mounted) return;
    await _run(() async {
      // Unregister push while auth still works, then delete, then
      // clear every local session for this account.
      try {
        await ApiClient.instance.unregisterDeviceToken();
      } catch (_) {}
      await ApiClient.instance.deleteAccount();
      await GoogleAuth.signOut(all: true);
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!_settings.isLoggedIn) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.accountSettingsTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.manage_accounts_outlined, size: 48),
                const SizedBox(height: 16),
                Text(l10n.accountSignInPrompt, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SignupPage()),
                  ),
                  child: Text(l10n.signIn),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.accountSettingsTitle)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  if (_settingsError != null)
                    _errorNote(context, _settingsError!),
                  _profileSection(context),
                  _passwordSection(context),
                  _privacySection(context),
                  _notificationsSection(context),
                  _blockedSection(context),
                  _languageSection(context),
                  _dataSection(context),
                  _legalSection(context),
                  _dangerSection(context),
                ],
              ),
            ),
    );
  }

  Widget _section(
    BuildContext context, {
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        elevation: 0,
        color: Brand.cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: Brand.terracotta, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Brand.terracotta,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ...children,
            ],
          ),
        ),
      ),
    );
  }

  Widget _errorNote(BuildContext context, String message) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(
      message,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );

  Widget _field(
    TextEditingController controller, {
    required String label,
    String? hint,
    bool readOnly = false,
    bool obscure = false,
    int maxLines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      readOnly: readOnly,
      obscureText: obscure,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        helperText: hint,
        border: const OutlineInputBorder(),
        filled: readOnly,
      ),
    ),
  );

  Widget _profileSection(BuildContext context) {
    final l10n = context.l10n;
    final avatar = ProfilePhoto.provider(_profile.avatarUrl);
    return _section(
      context,
      icon: Icons.person_outline,
      title: l10n.profileInfoSection,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: Brand.terracotta,
              foregroundColor: Brand.gold,
              backgroundImage: avatar,
              child: avatar == null
                  ? Text(_profile.shortName.characters.first)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _profile.shortName,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ProfilePage()),
              ),
              child: const Text('Edit photos'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _field(_name, label: l10n.displayNameLabel),
        _field(_username, label: l10n.usernameLabel),
        _field(_bio, label: l10n.bioLabel, maxLines: 3),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextFormField(
            initialValue: _settings.authEmail,
            readOnly: true,
            decoration: InputDecoration(
              labelText: l10n.emailLabel,
              helperText: l10n.emailReadOnlyHint,
              border: const OutlineInputBorder(),
              filled: true,
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            onPressed: _busy ? null : _saveProfile,
            child: const Text('Save'),
          ),
        ),
      ],
    );
  }

  Widget _passwordSection(BuildContext context) {
    final l10n = context.l10n;
    return _section(
      context,
      icon: Icons.lock_outline,
      title: l10n.passwordSection,
      children: [
        if (_settings.isGoogleAccount) ...[
          Text(l10n.googlePasswordHint),
          const SizedBox(height: 12),
        ],
        _field(
          _currentPassword,
          label: l10n.currentPasswordLabel,
          obscure: true,
        ),
        _field(_newPassword, label: l10n.newPasswordLabel, obscure: true),
        _field(
          _confirmPassword,
          label: l10n.confirmPasswordLabel,
          obscure: true,
        ),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            onPressed: _busy ? null : _changePassword,
            child: const Text('Change password'),
          ),
        ),
      ],
    );
  }

  Widget _choiceGroup({
    required String groupValue,
    required ValueChanged<String> onChanged,
    required List<(String, String)> options,
  }) => RadioGroup<String>(
    groupValue: groupValue,
    onChanged: (next) {
      if (next != null) onChanged(next);
    },
    child: Column(
      children: [
        for (final (value, label) in options)
          RadioListTile<String>(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: value,
            title: Text(label),
          ),
      ],
    ),
  );

  Widget _privacySection(BuildContext context) {
    final l10n = context.l10n;
    return _section(
      context,
      icon: Icons.privacy_tip_outlined,
      title: l10n.privacySection,
      children: [
        Text(
          l10n.defaultVisibilityTitle,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        Text(
          l10n.defaultVisibilityHint,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        _choiceGroup(
          groupValue: _account.defaultPostVisibility,
          onChanged: (value) => _patchSettings(
            _account.copyWith(defaultPostVisibility: value),
            {'defaultPostVisibility': value},
          ),
          options: [
            ('PUBLIC', l10n.visibilityPublic),
            ('FRIENDS', l10n.visibilityFriends),
            ('PRIVATE', l10n.visibilityPrivate),
          ],
        ),
        const Divider(height: 24),
        Text(
          l10n.friendRequestPolicyTitle,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        _choiceGroup(
          groupValue: _account.friendRequestPolicy,
          onChanged: (value) => _patchSettings(
            _account.copyWith(friendRequestPolicy: value),
            {'friendRequestPolicy': value},
          ),
          options: [
            ('EVERYONE', l10n.policyEveryone),
            ('FRIENDS_OF_FRIENDS', l10n.policyFriendsOfFriends),
            ('NOBODY', l10n.policyNobody),
          ],
        ),
        const Divider(height: 24),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.friendsPrivateProfile),
          subtitle: Text(l10n.friendsPrivateProfileHint),
          value: _account.isPrivate,
          onChanged: (value) => _patchSettings(
            _account.copyWith(isPrivate: value),
            {'isPrivate': value},
          ),
        ),
        const Divider(height: 24),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.friendsDiscoverable),
          subtitle: Text(l10n.friendsDiscoverableHint),
          value: _account.discoverableByContacts,
          onChanged: (value) => _patchSettings(
            _account.copyWith(discoverableByContacts: value),
            {'discoverableByContacts': value},
          ),
        ),
        const Divider(height: 24),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.liveSharingTitle),
          subtitle: Text(l10n.liveSharingHint),
          value: _account.liveLocationSharing,
          onChanged: (value) => _patchSettings(
            _account.copyWith(liveLocationSharing: value),
            {'liveLocationSharing': value},
          ),
        ),
      ],
    );
  }

  Widget _notificationsSection(BuildContext context) {
    final l10n = context.l10n;
    Widget typeSwitch(
      String label,
      bool value,
      AccountSettingsData Function(bool) next,
      String key,
    ) => SwitchListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(label),
      value: value,
      onChanged: (v) => _patchSettings(next(v), {key: v}),
    );
    return _section(
      context,
      icon: Icons.notifications_outlined,
      title: l10n.notificationsSectionTitle,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.pushNotificationsTitle),
          subtitle: Text(l10n.pushNotificationsSubtitle),
          value: _settings.pushNotificationsEnabled,
          onChanged: _pushBusy ? null : _setPush,
        ),
        const Divider(height: 24),
        typeSwitch(
          l10n.notifyFriendRequests,
          _account.notifyFriendRequests,
          (v) => _account.copyWith(notifyFriendRequests: v),
          'notifyFriendRequests',
        ),
        typeSwitch(
          l10n.notifyComments,
          _account.notifyComments,
          (v) => _account.copyWith(notifyComments: v),
          'notifyComments',
        ),
        typeSwitch(
          l10n.notifyLikes,
          _account.notifyLikes,
          (v) => _account.copyWith(notifyLikes: v),
          'notifyLikes',
        ),
        typeSwitch(
          l10n.notifyFriendShares,
          _account.notifyFriendShares,
          (v) => _account.copyWith(notifyFriendShares: v),
          'notifyFriendShares',
        ),
      ],
    );
  }

  Widget _blockedSection(BuildContext context) {
    final l10n = context.l10n;
    return _section(
      context,
      icon: Icons.block_outlined,
      title: l10n.blockedSection,
      children: [
        if (_blockedError != null) ...[
          Text(l10n.blockedLoadFailed),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _loadBlocked, child: const Text('Retry')),
        ] else if (_blocked.isEmpty)
          Text(l10n.blockedEmpty)
        else
          for (final user in _blocked)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: Brand.terracotta,
                foregroundColor: Brand.gold,
                backgroundImage: user.avatarUrl.startsWith('http')
                    ? NetworkImage(user.avatarUrl)
                    : null,
                child: user.avatarUrl.startsWith('http')
                    ? null
                    : Text(user.initial),
              ),
              title: Text(user.displayName),
              subtitle: user.handle.isEmpty ? null : Text(user.handle),
              trailing: OutlinedButton(
                onPressed: _busy ? null : () => _unblock(user),
                child: const Text('Unblock'),
              ),
            ),
      ],
    );
  }

  Widget _languageSection(BuildContext context) {
    final l10n = context.l10n;
    return _section(
      context,
      icon: Icons.language_outlined,
      title: l10n.language,
      children: [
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
        Text(l10n.languageSubtitle, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }

  Widget _dataSection(BuildContext context) {
    final l10n = context.l10n;
    return _section(
      context,
      icon: Icons.download_outlined,
      title: l10n.dataSection,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.downloadDataTitle),
          subtitle: Text(l10n.downloadDataHint),
          trailing: const Icon(Icons.chevron_right),
          onTap: _busy ? null : _exportData,
        ),
      ],
    );
  }

  Widget _legalSection(BuildContext context) {
    final l10n = context.l10n;
    return _section(
      context,
      icon: Icons.description_outlined,
      title: l10n.legalSection,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.termsTitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const LegalPage(privacy: false)),
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.privacyPolicyTitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const LegalPage(privacy: true)),
          ),
        ),
      ],
    );
  }

  Widget _dangerSection(BuildContext context) {
    final l10n = context.l10n;
    final error = Theme.of(context).colorScheme.error;
    return _section(
      context,
      icon: Icons.manage_accounts_outlined,
      title: l10n.dangerSection,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.logout),
          title: Text(l10n.logOut),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const AccountChangePage(fromLogout: true),
            ),
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.pause_circle_outline),
          title: Text(l10n.deactivateTitle),
          subtitle: Text(l10n.deactivateHint),
          onTap: _busy ? null : _deactivate,
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.delete_forever_outlined, color: error),
          title: Text(l10n.deleteAccountTitle, style: TextStyle(color: error)),
          subtitle: Text(l10n.deleteAccountHint),
          onTap: _busy ? null : _deleteAccount,
        ),
      ],
    );
  }
}
