import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/widgets/google_logo.dart';
import 'package:bagan_pilgrimage/widgets/offline_notice.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key, this.forceGoogleAccountPicker = false});

  /// True when opened from account change / add-account: tapping
  /// "Sign in with Google" must show the Gmail account list first
  /// (like the first sign-in) instead of silently re-using the
  /// Google account already signed in on the device.
  final bool forceGoogleAccountPicker;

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
    // Account sign-in/up is online-only: say so before opening
    // the Gmail account picker or sending credentials.
    if (!await ensureOnline(context)) return;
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
      appBar: AppBar(title: Text(context.l10n.signUpOrSignIn)),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            context.l10n.signupIntro,
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 12),
          Text(
            context.l10n.googleSignInHint,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _busy
                  ? null
                  : () => _run(
                      () => GoogleAuth.signIn(
                        forceAccountPicker: widget.forceGoogleAccountPicker,
                      ),
                    ),
            icon: const GoogleLogo(size: 22, boxed: true),
            label: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(context.l10n.signInWithGoogle),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(context.l10n.orEmail),
              ),
              const Expanded(child: Divider()),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: context.l10n.emailLabel,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: InputDecoration(
              labelText: context.l10n.passwordLabel,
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
                  child: Text(context.l10n.signIn),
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
                  child: Text(context.l10n.signUp),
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
            context.l10n.signupOfflineNote,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
