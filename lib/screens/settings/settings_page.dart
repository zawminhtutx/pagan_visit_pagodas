import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/auth/account_change_page.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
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
      const SnackBar(content: Text('Backup ကို clipboard သို့ ကူးယူပြီးပါပြီ။')),
    );
  }

  Future<void> _importBackup() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Backup ပြန်သွင်းရန်'),
        content: TextField(
          controller: controller,
          maxLines: 8,
          decoration: const InputDecoration(
            hintText: 'bagan_user_data.json အကြောင်းအရာကို ကူးထည့်ပါ',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('မလုပ်တော့ပါ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('သွင်းမည်'),
          ),
        ],
      ),
    );
    if (result == null || result.trim().isEmpty) return;
    if (!mounted) return;
    final confirmed = await confirmAction(
      context,
      title: 'Backup ပြန်သွင်းမည်လား',
      message: 'လက်ရှိ မှတ်တမ်းများကို ဤ backup ဖြင့် အစားထိုးမည်။',
      confirmLabel: 'သွင်းမည်',
    );
    if (!confirmed) return;
    try {
      await _store.importRaw(result);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Backup ပြန်သွင်းပြီးပါပြီ။')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Backup JSON ပုံစံမမှန်ပါ။')),
      );
    }
  }

  String _syncStatus() {
    if (!JourneySync.online) {
      return 'Offline ဖြစ်နေသည်။ ဖုန်းထဲတွင် ဆက်သုံးနိုင်သည်။';
    }
    final at = _settings.lastSyncAt;
    if (at == null) return 'Internet ရှိသည်။ ပို့စ်များကို အလိုအလျောက် တင်/ဆွဲယူမည်။';
    final stamp =
        '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    return 'နောက်ဆုံး sync $stamp';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loggedIn = _settings.isLoggedIn;
    return Scaffold(
      appBar: AppBar(title: const Text('ဆက်တင်')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('အကောင့်', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.person_outline),
            title: const Text('ပရိုဖိုင်'),
            subtitle: Text(
              loggedIn ? _settings.authEmail : 'အမည်၊ ပုံ၊ bio တို့ကို ပြင်ဆင်ရန်',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ProfilePage(data: widget.data),
              ),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.email_outlined),
            title: const Text('အီးမေးလ် ဖျောက်မည်'),
            subtitle: const Text('Profile menu တွင် အီးမေးလ် မပြပါ။'),
            value: _settings.hideAccountEmail,
            onChanged: _settings.setHideAccountEmail,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.storefront_outlined),
            title: const Text('လုပ်ငန်း Page'),
            subtitle: Text(
              loggedIn
                  ? 'Pages app ကို user account နဲ့ တန်းဖွင့်မည်'
                  : 'User account ရှိမှ Page ဖွင့်နိုင်သည်',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => openPagesApp(context),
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
              child: const Text('ထွက်မည်'),
            ),
          ] else
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SignupPage()),
              ),
              icon: const GoogleLogo(size: 20, boxed: true),
              label: const Text('Google ဖြင့် စာရင်းသွင်း'),
            ),
          const Divider(height: 32),
          Text('ခရီးထွက်ခြင်း', style: theme.textTheme.titleLarge),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('ရပ်နားချိန် auto pause'),
            subtitle: const Text('ရပ်နေရင် ခရီးစဉ်ကို အလိုအလျောက် ခဏရပ်သည်။'),
            value: _settings.autoPause,
            onChanged: _settings.setAutoPause,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('မျက်နှာပြင် လင်းထားမည်'),
            subtitle: const Text('ခရီးသွားနေစဉ် စခရင် ပိတ်မသွားစေရန်။'),
            value: _settings.keepAwake,
            onChanged: (value) async {
              await _settings.setKeepAwake(value);
              await LiveTripTracker.instance.applySettings();
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('နောက်ဆုံးရွေးထားသော ယာဉ်'),
            subtitle: Text(_settings.lastMode.label),
            leading: Icon(_settings.lastMode.icon),
          ),
          const Divider(height: 32),
          Text('Backup', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _exportBackup,
                  icon: const Icon(Icons.copy_all_outlined),
                  label: const Text('Backup ထုတ်ရန်'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _importBackup,
                  icon: const Icon(Icons.paste_outlined),
                  label: const Text('ပြန်သွင်းရန်'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'ဖုန်းထဲတွင် သိမ်းပြီး၊ အကောင့်ဝင်ထားရင် ပို့စ်များကို အလိုအလျောက် တင်/ဆွဲယူသည်။',
          ),
          const SizedBox(height: 24),
          Text('ဗားရှင်း ${AppVersion.label}', style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}
