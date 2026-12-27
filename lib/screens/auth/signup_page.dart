import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/widgets/google_logo.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      await JourneySync.syncNow();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('စာရင်းသွင်း / ဝင်မည်')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            'မိမိနေထိုင်ရာ မြို့၊ နိုင်ငံတွင်း လည်ပတ်ကောင်းသော နေရာများကို အသုံးပြုသူများနှင့် သူငယ်ချင်းများအား မျှဝေရန် Travel Note ဖြစ်သည်။ ဘုရား၊ စားသောက်ဆိုင်၊ ရှုခင်း၊ ကစားကွင်း စသဖြင့် မရောက်ဖူးသေးသော နေရာများကို ရှာပြီး မျှဝေနိုင်သည်။',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 12),
          Text(
            'Google အကောင့်ဖြင့် ဝင်ပါ။ တစ်ကြိမ်ဝင်ပြီးရင် နောက်တစ်ခါ ထပ်ဝင်စရာ မလိုပါ။',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _busy ? null : () => _run(GoogleAuth.signIn),
            icon: const GoogleLogo(size: 22, boxed: true),
            label: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('Google ဖြင့် ဝင်မည်'),
            ),
          ),
          const SizedBox(height: 24),
          const Row(
            children: [
              Expanded(child: Divider()),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: Text('သို့မဟုတ် email'),
              ),
              Expanded(child: Divider()),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Password (အနည်းဆုံး ၈ လုံး)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonal(
                  onPressed: _busy
                      ? null
                      : () => _run(
                          () => ApiClient.instance.login(
                            email: _email.text.trim(),
                            password: _password.text,
                          ),
                        ),
                  child: const Text('ဝင်မည်'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _run(
                          () => ApiClient.instance.register(
                            email: _email.text.trim(),
                            password: _password.text,
                          ),
                        ),
                  child: const Text('စာရင်းသွင်း'),
                ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Text(
              _error!,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ],
          if (_busy) const Padding(
            padding: EdgeInsets.only(top: 16),
            child: LinearProgressIndicator(),
          ),
          const SizedBox(height: 16),
          Text(
            'Internet မိနေရင် Travel Note server သို့ ပို့စ် တင်နိုင်သည်။ မရှိရင် ဖုန်းထဲတွင် သိမ်းထားမည်။',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
