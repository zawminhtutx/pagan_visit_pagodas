import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/auth/account_change_page.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/screens/pages/edit_page_page.dart';
import 'package:bagan_pilgrimage/screens/pages/my_pages_page.dart';
import 'package:bagan_pilgrimage/screens/settings/profile_page.dart';
import 'package:bagan_pilgrimage/screens/settings/settings_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';

Future<void> openPagesApp(
  BuildContext context, {
  String pageId = '',
  bool fallbackInApp = true,
}) async {
  if (!AppSettings.instance.isLoggedIn) {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SignupPage()),
    );
    if (!context.mounted || !AppSettings.instance.isLoggedIn) return;
  }
  final result = await PageStudioLauncher.open(pageId: pageId);
  if (!context.mounted) return;
  if (result == 'opened') return;
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Pages app မရှိသေးပါ။ ထည့်ပြီးရင် User app ကနေ တန်းဝင်နိုင်သည်။'),
    ),
  );
  if (!fallbackInApp) return;
  await Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => const MyPagesPage()),
  );
}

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
  late final Future<List<BusinessPage>> _pages = _load();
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

  Future<List<BusinessPage>> _load() async {
    if (!AppSettings.instance.isLoggedIn) return const [];
    try {
      return await ApiClient.instance.myPages();
    } catch (_) {
      return const [];
    }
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
                  ? const Text('Page ဖွင့်ရန် user account ဝင်ပါ')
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
              )
            else ...[
              ListTile(
                leading: const Icon(Icons.storefront),
                title: const Text('Pages app ဖွင့်မည်'),
                subtitle: const Text('User app session နဲ့ တန်းဝင်မည်'),
                onTap: () {
                  Navigator.pop(context);
                  openPagesApp(context);
                },
              ),
              FutureBuilder<List<BusinessPage>>(
                future: _pages,
                builder: (context, snapshot) {
                  final pages = snapshot.data ?? const [];
                  if (pages.isEmpty) {
                    return ListTile(
                      leading: const Icon(Icons.add_business_outlined),
                      title: const Text('Page အသစ် ဖွင့်မည်'),
                      onTap: () {
                        Navigator.pop(context);
                        openPagesApp(context);
                      },
                    );
                  }
                  return Column(
                    children: [
                      for (final page in pages)
                        ListTile(
                          leading: CircleAvatar(
                            backgroundImage: ProfilePhoto.provider(page.avatarUrl),
                            child: ProfilePhoto.provider(page.avatarUrl) == null
                                ? const Icon(Icons.storefront)
                                : null,
                          ),
                          title: Text(page.name),
                          subtitle: Text(
                            page.cityMmName.isEmpty ? page.cityId : page.cityMmName,
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            openPagesApp(context, pageId: page.id);
                          },
                          trailing: IconButton(
                            tooltip: 'ဒီ app မှာ ပြင်မည်',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () {
                              Navigator.pop(context);
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => EditPagePage(existing: page),
                                ),
                              );
                            },
                          ),
                        ),
                      ListTile(
                        leading: const Icon(Icons.add_business_outlined),
                        title: const Text('Page အသစ် ဖွင့်မည်'),
                        onTap: () {
                          Navigator.pop(context);
                          openPagesApp(context);
                        },
                      ),
                    ],
                  );
                },
              ),
            ],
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
              title: const Text('ဆက်တင်'),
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

