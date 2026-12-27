import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/widgets/account_switcher.dart';

class ProfileAvatar extends StatefulWidget {
  const ProfileAvatar({
    super.key,
    this.radius = 16,
    this.tappable = true,
    this.onTap,
    this.data,
  });

  final double radius;
  final bool tappable;
  final VoidCallback? onTap;
  final BaganData? data;

  @override
  State<ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends State<ProfileAvatar> {
  final _settings = AppSettings.instance;
  String _avatarUrl = '';

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onChanged);
    JourneySync.instance.addListener(_onChanged);
    _load();
  }

  @override
  void dispose() {
    _settings.removeListener(_onChanged);
    JourneySync.instance.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    setState(() {});
    _load();
  }

  Future<void> _load() async {
    final url = (await JourneyStore.loadApp()).profile.avatarUrl;
    if (mounted && url != _avatarUrl) setState(() => _avatarUrl = url);
  }

  Future<void> _openProfile() async {
    await showAccountSwitcher(context, data: widget.data);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loggedIn = _settings.isLoggedIn;
    final photo = loggedIn &&
            (JourneySync.online || !_avatarUrl.startsWith('http'))
        ? ProfilePhoto.provider(_avatarUrl)
        : null;
    final avatar = CircleAvatar(
      radius: widget.radius,
      backgroundColor: theme.colorScheme.primaryContainer,
      foregroundColor: theme.colorScheme.onPrimaryContainer,
      backgroundImage: photo,
      child: photo == null
          ? Icon(Icons.person_outline, size: widget.radius)
          : null,
    );
    if (!widget.tappable) return avatar;
    return IconButton(
      tooltip: 'ပရိုဖိုင်',
      padding: EdgeInsets.zero,
      onPressed: widget.onTap ?? _openProfile,
      icon: avatar,
    );
  }
}
