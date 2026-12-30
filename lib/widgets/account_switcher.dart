import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/auth/account_change_page.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/screens/settings/profile_page.dart';
import 'package:bagan_pilgrimage/screens/settings/settings_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';

Future<void> showAccountSwitcher(BuildContext context, {BaganData? data}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => _AccountSwitcherSheet(data: data),
  );
}

class _AccountSwitcherSheet extends StatefulWidget {
  const _AccountSwitcherSheet({this.data});

  final BaganData? data;

  @override
  State<_AccountSwitcherSheet> createState() => _AccountSwitcherSheetState();
}

class _AccountSwitcherSheetState extends State<_AccountSwitcherSheet> {
  String _avatarUrl = '';

  @override
  void initState() {
    super.initState();
    _loadAvatar();
  }

  Future<void> _loadAvatar() async {
    final url = (await JourneyStore.loadApp()).profile.avatarUrl;
    if (mounted && url != _avatarUrl) setState(() => _avatarUrl = url);
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    final loggedIn = settings.isLoggedIn;
    final photo = loggedIn &&
            (JourneySync.online || !_avatarUrl.startsWith('http'))
        ? ProfilePhoto.provider(_avatarUrl)
        : null;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: CircleAvatar(
                radius: 22,
                backgroundImage: photo,
                child: photo == null
                    ? Icon(loggedIn ? Icons.person : Icons.person_outline)
                    : null,
              ),
              title: Text(
                loggedIn
                    ? (settings.authName.isNotEmpty
                        ? settings.authName
                        : (settings.hideAccountEmail
                            ? 'ပရိုဖိုင်'
                            : settings.authEmail))
                    : 'အကောင့်မဝင်ရသေးပါ',
              ),
              subtitle: !loggedIn
                  ? const Text('အကောင့်ဝင်ပြီး ဆက်သုံးပါ')
                  : settings.hideAccountEmail
                      ? null
                      : Text(settings.authEmail),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => loggedIn
                        ? const ProfilePage()
                        : const SignupPage(),
                  ),
                );
              },
            ),
            const Divider(),
            if (!loggedIn)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton(
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SignupPage()),
                    );
                  },
                  child: const Text('အကောင့်ဝင်မည်'),
                ),
              ),
            if (loggedIn || settings.savedAccounts.isNotEmpty) ...[
              const Divider(),
              ListTile(
                leading: const Icon(Icons.swap_horiz),
                title: Text(context.l10n.switchAccount),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AccountChangePage(),
                    ),
                  );
                },
              ),
              if (loggedIn)
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: Text(context.l10n.logOut),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            const AccountChangePage(fromLogout: true),
                      ),
                    );
                  },
                ),
            ],
            const Divider(),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: Text(context.l10n.settings),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openSettings(context),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSettings(BuildContext context) async {
    final data = widget.data;
    final navigator = Navigator.of(context);
    navigator.pop();
    final catalog = data ?? await BaganRepository.loadLocal();
    await navigator.push(
      MaterialPageRoute(builder: (_) => SettingsPage(data: catalog)),
    );
  }
}

