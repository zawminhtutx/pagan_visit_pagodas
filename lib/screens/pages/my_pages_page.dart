import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/screens/pages/edit_page_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/widgets/account_switcher.dart';
import 'package:bagan_pilgrimage/widgets/confirm_dialog.dart';

class MyPagesPage extends StatefulWidget {
  const MyPagesPage({super.key});

  @override
  State<MyPagesPage> createState() => _MyPagesPageState();
}

class _MyPagesPageState extends State<MyPagesPage> {
  late Future<List<BusinessPage>> _pages = _load();

  Future<List<BusinessPage>> _load() async {
    if (!AppSettings.instance.isLoggedIn) return const [];
    return ApiClient.instance.myPages();
  }

  void _refresh() => setState(() => _pages = _load());

  Future<void> _login() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SignupPage()),
    );
    _refresh();
  }

  Future<void> _open({BusinessPage? page}) async {
    if (!AppSettings.instance.isLoggedIn) {
      await _login();
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => EditPagePage(existing: page)),
    );
    _refresh();
  }

  Future<void> _delete(BusinessPage page) async {
    final ok = await confirmAction(
      context,
      title: 'ဤ Page ဖျက်မည်လား',
      message: page.name,
    );
    if (!ok) return;
    await ApiClient.instance.deletePage(page.id);
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = AppSettings.instance.isLoggedIn;
    return Scaffold(
      appBar: AppBar(
        title: const Text('လုပ်ငန်း Page'),
        actions: [
          if (loggedIn)
            TextButton(
              onPressed: () => openPagesApp(context, fallbackInApp: false),
              child: const Text('Pages app'),
            ),
        ],
      ),
      floatingActionButton: loggedIn
          ? FloatingActionButton.extended(
              onPressed: () => _open(),
              icon: const Icon(Icons.add),
              label: const Text('Page ဖွင့်မည်'),
            )
          : null,
      body: !loggedIn
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'User account မရှိရင် Page ဖွင့်လို့ မရပါ။ ခရီးမှတ်တမ်းမှာ အကောင့်ဝင်ပြီးမှ Page ဖွင့်နိုင်သည်။',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _login,
                      child: const Text('အကောင့်ဝင်မည်'),
                    ),
                  ],
                ),
              ),
            )
          : FutureBuilder<List<BusinessPage>>(
              future: _pages,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      snapshot.error.toString().replaceFirst('Exception: ', ''),
                    ),
                  );
                }
                final pages = snapshot.data ?? const [];
                if (pages.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Text(
                        'Page မရှိသေးပါ။ လုပ်ငန်းအတွက် Page ဖွင့်ပြီး လည်ပတ်စရာ နေရာများ ထည့်ပါ။',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                  itemCount: pages.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final page = pages[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundImage: ProfilePhoto.provider(page.avatarUrl),
                        child: ProfilePhoto.provider(page.avatarUrl) == null
                            ? const Icon(Icons.storefront)
                            : null,
                      ),
                      title: Text(page.name),
                      subtitle: Text(
                        [
                          page.cityMmName.isEmpty ? page.cityId : page.cityMmName,
                          '${page.places.length} နေရာ',
                          '${page.routes.length} ခရီးစဉ်',
                        ].join('  •  '),
                      ),
                      trailing: IconButton(
                        tooltip: 'ဖျက်မည်',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _delete(page),
                      ),
                      onTap: () => _open(page: page),
                    );
                  },
                );
              },
            ),
    );
  }
}
