import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

class AccountChangePage extends StatefulWidget {
  const AccountChangePage({super.key, this.fromLogout = false});

  final bool fromLogout;

  @override
  State<AccountChangePage> createState() => _AccountChangePageState();
}

class _AccountChangePageState extends State<AccountChangePage> {
  final _settings = AppSettings.instance;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_refresh);
    if (_settings.isLoggedIn) {
      _settings.rememberAccount();
    }
  }

  @override
  void dispose() {
    _settings.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _switchTo(SavedAccount account) async {
    await _run(() async {
      if (_settings.isLoggedIn) {
        await _settings.rememberAccount();
      }
      await _settings.switchAccount(account);
      await JourneySync.syncNow();
    });
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _addAccount() async {
    final navigator = Navigator.of(context);
    if (_settings.isLoggedIn) {
      await _settings.rememberAccount();
    }
    if (!mounted) return;
    final added = await navigator.push<bool>(
      MaterialPageRoute(
        builder: (_) => const SignupPage(forceGoogleAccountPicker: true),
      ),
    );
    if (!mounted) return;
    if (added == true) {
      navigator.popUntil((route) => route.isFirst);
    }
  }

  Future<bool> _confirmLogout({required bool all}) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.logOutConfirmTitle),
        content: Text(
          all
              ? context.l10n.logOutAllConfirmMessage
              : context.l10n.logOutConfirmMessage,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.logOut),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _logoutCurrent() async {
    if (!await _confirmLogout(all: false)) return;
    if (!mounted) return;
    await _run(() async {
      await _settings.rememberAccount();
      await GoogleAuth.signOut();
    });
    if (!mounted) return;
    if (_settings.savedAccounts.isEmpty) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _logoutAll() async {
    if (!await _confirmLogout(all: true)) return;
    if (!mounted) return;
    await _run(() => GoogleAuth.signOut(all: true));
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = _settings.isLoggedIn;
    final others = _settings.otherAccounts;
    final saved = _settings.savedAccounts;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.fromLogout ? context.l10n.logOutOfAccount : context.l10n.switchAccount),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            others.isEmpty
                ? context.l10n.noOtherAccount
                : context.l10n.tapSavedAccount,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          if (loggedIn)
            _accountTile(
              name: _settings.authName.isNotEmpty
                  ? _settings.authName
                  : (_settings.hideAccountEmail
                        ? context.l10n.currentAccount
                        : _settings.authEmail),
              email: _settings.hideAccountEmail ? '' : _settings.authEmail,
              avatarUrl: _avatarFor(
                userId: _settings.authUserId,
                email: _settings.authEmail,
              ),
              selected: true,
            ),
          for (final account in others)
            _accountTile(
              name: account.displayName,
              email: _settings.hideAccountEmail ? '' : account.email,
              avatarUrl: account.avatarUrl,
              onTap: _busy ? null : () => _switchTo(account),
            ),
          if (!loggedIn)
            for (final account in saved)
              _accountTile(
                name: account.displayName,
                email: _settings.hideAccountEmail ? '' : account.email,
                avatarUrl: account.avatarUrl,
                onTap: _busy ? null : () => _switchTo(account),
              ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              backgroundColor: const Color(0xFFE4E6EB),
              child: Icon(Icons.add, color: Brand.terracotta),
            ),
            title: Text(context.l10n.addAccount),
            onTap: _busy ? null : _addAccount,
          ),
          if (_busy) const LinearProgressIndicator(),
          const SizedBox(height: 24),
          if (loggedIn && others.isEmpty)
            FilledButton(
              onPressed: _busy ? null : _logoutCurrent,
              style: FilledButton.styleFrom(
                backgroundColor: Brand.terracotta,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(context.l10n.logOutCompletely),
            )
          else if (loggedIn) ...[
            OutlinedButton(
              onPressed: _busy ? null : _logoutCurrent,
              child: Text(context.l10n.logOutOfThisAccount),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy ? null : _logoutAll,
              child: Text(context.l10n.logOutOfAll),
            ),
          ] else if (saved.isEmpty)
            FilledButton(
              onPressed: _busy ? null : () {
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
              style: FilledButton.styleFrom(
                backgroundColor: Brand.terracotta,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(context.l10n.logOutCompletely),
            ),
        ],
      ),
    );
  }

  String _avatarFor({required String userId, required String email}) {
    for (final account in _settings.savedAccounts) {
      if (account.userId == userId ||
          account.email.toLowerCase() == email.toLowerCase()) {
        return account.avatarUrl;
      }
    }
    return '';
  }

  Widget _accountTile({
    required String name,
    required String email,
    required String avatarUrl,
    bool selected = false,
    VoidCallback? onTap,
  }) {
    final photo = ProfilePhoto.provider(avatarUrl);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundImage: photo,
        child: photo == null
            ? Text(name.isEmpty ? '?' : name.characters.first)
            : null,
      ),
      title: Text(name),
      subtitle: email.isEmpty ? null : Text(email),
      trailing: selected
          ? const Icon(Icons.check_circle, color: Brand.terracotta)
          : const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

