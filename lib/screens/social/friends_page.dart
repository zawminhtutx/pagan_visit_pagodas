import 'dart:async';

import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// Friends: search, contact suggestions, incoming/sent requests,
/// friend list, and discovery privacy settings.
///
/// Command labels stay English (Add Friend / Accept / Decline / Cancel);
/// descriptive text is localized my/en. Other users' emails and phone
/// numbers are never shown — the backend does not return them.
class FriendsPage extends StatefulWidget {
  const FriendsPage({super.key});

  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> {
  final _query = TextEditingController();
  final _phone = TextEditingController();
  Timer? _debounce;

  List<FriendRequest> _requests = const [];
  List<FriendRequest> _sent = const [];
  List<Friendship> _friends = const [];
  List<SocialUser> _found = const [];
  List<SocialUser> _suggestions = const [];
  bool _searched = false;
  bool _loading = true;
  bool _loadingContacts = false;
  bool _contactsChecked = false;
  String? _error;
  final Set<String> _busy = {};

  // Discovery settings (own profile).
  bool _isPrivate = false;
  bool _discoverable = true;
  bool _settingsLoaded = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!AppSettings.instance.isLoggedIn) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    // Load each section independently and keep the previous list on
    // failure: one failing endpoint (e.g. sent requests on an older
    // backend) must not blank the friend list, and a failed refresh
    // after accepting must not undo the accepted friend shown below.
    Future<T?> load<T>(Future<T> future) async {
      try {
        return await future;
      } catch (error) {
        if (mounted) setState(() => _error = _message(error));
        return null;
      }
    }

    final results = await Future.wait([
      load(ApiClient.instance.friendRequests()),
      load(ApiClient.instance.sentFriendRequests()),
      load(ApiClient.instance.friends()),
    ]);
    if (!mounted) return;
    setState(() {
      if (results[0] != null) _requests = results[0] as List<FriendRequest>;
      if (results[1] != null) _sent = results[1] as List<FriendRequest>;
      if (results[2] != null) _friends = results[2] as List<Friendship>;
      _loading = false;
    });
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final profile = await ApiClient.instance.friendDiscoverySettings();
      if (!mounted) return;
      setState(() {
        _phone.text = profile['phone']?.toString() ?? '';
        _isPrivate = profile['isPrivate'] == true;
        _discoverable = profile['discoverableByContacts'] != false;
        _settingsLoaded = true;
      });
    } catch (_) {
      // Settings are secondary; the lists above already loaded.
    }
  }

  String _message(Object error) =>
      error.toString().replaceFirst('Exception: ', '');

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    if (value.trim().length < 2) {
      setState(() {
        _found = const [];
        _searched = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(value));
  }

  Future<void> _search(String value) async {
    try {
      final found = await ApiClient.instance.searchPeople(value.trim());
      if (!mounted) return;
      setState(() {
        _found = found;
        _searched = true;
      });
    } catch (error) {
      _snack(_message(error));
    }
  }

  Future<void> _findFromContacts() async {
    final l10n = context.l10n;
    setState(() => _loadingContacts = true);
    try {
      final result = await ContactSuggestions.load();
      if (!mounted) return;
      setState(() {
        _loadingContacts = false;
        _contactsChecked = true;
        _suggestions = result.users;
      });
      switch (result.status) {
        case ContactSuggestionsStatus.permissionDenied:
          _snack(l10n.friendsContactsDenied);
        case ContactSuggestionsStatus.noContacts:
          _snack(l10n.friendsContactsNone);
        case ContactSuggestionsStatus.ok:
          if (result.users.isEmpty) _snack(l10n.friendsContactsNone);
      }
    } catch (error) {
      if (mounted) setState(() => _loadingContacts = false);
      _snack(_message(error));
    }
  }

  /// Run an action for one user, disabling their buttons meanwhile and
  /// refreshing the lists so every section agrees afterwards.
  Future<void> _act(String userId, Future<void> Function() action) async {
    if (_busy.contains(userId)) return;
    setState(() => _busy.add(userId));
    try {
      await action();
      await _refresh();
      if (_searched) await _search(_query.text);
      if (_contactsChecked) {
        // Keep suggestion buttons truthful without re-reading contacts:
        // drop anyone who just became a friend.
        final friendIds = _friends.map((f) => f.peer.id).toSet();
        if (mounted) {
          setState(() {
            _suggestions = _suggestions
                .where((u) => !friendIds.contains(u.id))
                .map((u) {
                  // Re-derive from the refreshed lists for every row
                  // (Codex P2 on #24): a canceled/declined request must
                  // not leave a stale Requested/Accept state behind.
                  final sent = _sent.where((r) => r.to?.id == u.id);
                  if (sent.isNotEmpty) {
                    return u.copyWith(
                      relationship: FriendRelationship.pendingOutgoing,
                      requestId: sent.first.id,
                    );
                  }
                  final incoming = _requests.where(
                    (r) => r.from.id == u.id,
                  );
                  if (incoming.isNotEmpty) {
                    return u.copyWith(
                      relationship: FriendRelationship.pendingIncoming,
                      requestId: incoming.first.id,
                    );
                  }
                  return u.copyWith(
                    relationship: FriendRelationship.none,
                    requestId: '',
                  );
                })
                .toList();
          });
        }
      }
    } catch (error) {
      _snack(_message(error));
    } finally {
      if (mounted) setState(() => _busy.remove(userId));
    }
  }

  /// Accept an incoming request: call the API, then immediately move
  /// the person into the friend list (the refresh in [_act] then
  /// reconciles with the server). Accepting previously only relied
  /// on that refresh, so any refresh failure left the request
  /// showing and the new friend missing.
  Future<void> _accept(SocialUser user, String requestId) {
    final l10n = context.l10n;
    return _act(user.id, () async {
      await ApiClient.instance.acceptFriendRequest(requestId);
      if (!mounted) return;
      setState(() {
        _requests = [
          for (final item in _requests)
            if (item.id != requestId) item,
        ];
        if (!_friends.any((item) => item.peer.id == user.id)) {
          _friends = [
            Friendship(id: requestId, peer: user),
            ..._friends,
          ];
        }
      });
      _snack(l10n.friendsAccepted(user.displayName));
    });
  }

  Future<void> _add(SocialUser user) {
    final l10n = context.l10n;
    return _act(user.id, () async {
      await ApiClient.instance.sendFriendRequest(user.id);
      _snack(l10n.friendsRequestSent(user.displayName));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!AppSettings.instance.isLoggedIn) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.friends)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.group_outlined, size: 48),
                const SizedBox(height: 16),
                Text(l10n.friendsSignInPrompt, textAlign: TextAlign.center),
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
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.friends),
            if (_requests.isNotEmpty) ...[
              const SizedBox(width: 8),
              Badge(label: Text('${_requests.length}')),
            ],
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  TextField(
                    controller: _query,
                    decoration: InputDecoration(
                      hintText: l10n.friendsSearchHint,
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      filled: true,
                      fillColor: Brand.cream,
                    ),
                    textInputAction: TextInputAction.search,
                    onChanged: _onQueryChanged,
                    onSubmitted: _search,
                  ),
                  if (_searched) ...[
                    _sectionTitle(context, l10n.friendsSearchResults),
                    if (_found.isEmpty)
                      _emptyNote(context, l10n.friendsSearchEmpty)
                    else
                      for (final user in _found) _userTile(context, user),
                  ],
                  _contactsCard(context),
                  _sectionTitle(
                    context,
                    l10n.friendsRequestsTitle,
                    badge: _requests.length,
                  ),
                  if (_requests.isEmpty)
                    _emptyNote(context, l10n.friendsRequestsEmpty)
                  else
                    for (final item in _requests)
                      _personTile(
                        context,
                        item.from,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FilledButton(
                              onPressed: _busy.contains(item.from.id)
                                  ? null
                                  : () => _accept(item.from, item.id),
                              child: const Text('Accept'),
                            ),
                            const SizedBox(width: 4),
                            TextButton(
                              onPressed: _busy.contains(item.from.id)
                                  ? null
                                  : () => _act(
                                      item.from.id,
                                      () => ApiClient.instance
                                          .declineFriendRequest(item.id),
                                    ),
                              child: const Text('Decline'),
                            ),
                          ],
                        ),
                      ),
                  _sectionTitle(context, l10n.friendsSentTitle),
                  if (_sent.isEmpty)
                    _emptyNote(context, l10n.friendsSentEmpty)
                  else
                    for (final item in _sent)
                      if (item.to != null)
                        _personTile(
                          context,
                          item.to!,
                          trailing: TextButton(
                            onPressed: _busy.contains(item.to!.id)
                                ? null
                                : () => _act(
                                    item.to!.id,
                                    () => ApiClient.instance
                                        .cancelFriendRequest(item.id),
                                  ),
                            child: const Text('Cancel'),
                          ),
                        ),
                  _sectionTitle(context, l10n.friends),
                  if (_friends.isEmpty)
                    _emptyNote(context, l10n.friendsEmpty)
                  else
                    for (final item in _friends)
                      _personTile(context, item.peer),
                  if (_settingsLoaded) _settingsCard(context),
                ],
              ),
            ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title, {int badge = 0}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 20, 2, 8),
      child: Row(
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Brand.terracotta,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (badge > 0) ...[
            const SizedBox(width: 8),
            Badge(label: Text('$badge')),
          ],
        ],
      ),
    );
  }

  Widget _emptyNote(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );

  Widget _avatar(SocialUser user) {
    final hasPhoto = user.avatarUrl.startsWith('http');
    return CircleAvatar(
      radius: 22,
      backgroundColor: Brand.terracotta,
      foregroundColor: Brand.gold,
      backgroundImage: hasPhoto ? NetworkImage(user.avatarUrl) : null,
      child: hasPhoto
          ? null
          : Text(
              user.initial,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
    );
  }

  Widget _personTile(
    BuildContext context,
    SocialUser user, {
    Widget? trailing,
    String? subtitle,
  }) {
    final sub = subtitle ?? (user.handle.isEmpty ? null : user.handle);
    return Card(
      elevation: 0,
      color: Brand.cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: _avatar(user),
        title: Text(
          user.displayName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: sub == null ? null : Text(sub),
        trailing: trailing,
      ),
    );
  }

  /// Search / suggestion row with the relationship-aware action.
  Widget _userTile(BuildContext context, SocialUser user) {
    final busy = _busy.contains(user.id);
    final Widget trailing = switch (user.relationship) {
      FriendRelationship.friends => const Chip(
        label: Text('Friends'),
        avatar: Icon(Icons.check, size: 16),
        visualDensity: VisualDensity.compact,
      ),
      FriendRelationship.pendingOutgoing => TextButton(
        onPressed: busy || user.requestId.isEmpty
            ? null
            : () => _act(
                user.id,
                () => ApiClient.instance.cancelFriendRequest(user.requestId),
              ),
        child: const Text('Cancel'),
      ),
      FriendRelationship.pendingIncoming => FilledButton(
        onPressed: busy || user.requestId.isEmpty
            ? null
            : () => _accept(user, user.requestId),
        child: const Text('Accept'),
      ),
      FriendRelationship.none => FilledButton.icon(
        onPressed: busy ? null : () => _add(user),
        icon: const Icon(Icons.person_add_outlined, size: 18),
        label: const Text('Add Friend'),
      ),
    };
    return _personTile(context, user, trailing: trailing);
  }

  Widget _contactsCard(BuildContext context) {
    final l10n = context.l10n;
    return Card(
      elevation: 0,
      color: Brand.cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.only(top: 20),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.contacts_outlined, color: Brand.terracotta),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.friendsSuggestionsTitle,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Brand.terracotta,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(l10n.friendsSuggestionsHint),
            const SizedBox(height: 6),
            Text(
              l10n.friendsContactsPrivacy,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _loadingContacts ? null : _findFromContacts,
              icon: _loadingContacts
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.person_search_outlined, size: 18),
              label: const Text('Find from Contacts'),
            ),
            if (_suggestions.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final user in _suggestions)
                _personTile(
                  context,
                  user,
                  subtitle: user.handle.isEmpty
                      ? l10n.friendsFromContacts
                      : '${user.handle} · ${l10n.friendsFromContacts}',
                  trailing: _suggestionAction(user),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _suggestionAction(SocialUser user) {
    final busy = _busy.contains(user.id);
    return switch (user.relationship) {
      FriendRelationship.pendingOutgoing => const Chip(
        label: Text('Requested'),
        visualDensity: VisualDensity.compact,
      ),
      FriendRelationship.pendingIncoming => FilledButton(
        onPressed: busy || user.requestId.isEmpty
            ? null
            : () => _accept(user, user.requestId),
        child: const Text('Accept'),
      ),
      _ => FilledButton.icon(
        onPressed: busy ? null : () => _add(user),
        icon: const Icon(Icons.person_add_outlined, size: 18),
        label: const Text('Add Friend'),
      ),
    };
  }

  Widget _settingsCard(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(context, l10n.friendsSettingsTitle),
        Card(
          elevation: 0,
          color: Brand.cream,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: l10n.friendsPhoneLabel,
                    helperText: l10n.friendsPhoneHint,
                    helperMaxLines: 3,
                    prefixIcon: const Icon(Icons.phone_outlined),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: () async {
                      try {
                        await ApiClient.instance
                            .updateFriendDiscoverySettings(
                              phone: _phone.text.trim(),
                            );
                        _snack(l10n.friendsPhoneSaved);
                      } catch (error) {
                        _snack(_message(error));
                      }
                    },
                    child: Text(l10n.save),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.friendsPrivateProfile),
                  subtitle: Text(l10n.friendsPrivateProfileHint),
                  value: _isPrivate,
                  onChanged: (value) async {
                    setState(() => _isPrivate = value);
                    try {
                      await ApiClient.instance.updateFriendDiscoverySettings(
                        isPrivate: value,
                      );
                    } catch (error) {
                      if (mounted) setState(() => _isPrivate = !value);
                      _snack(_message(error));
                    }
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.friendsDiscoverable),
                  subtitle: Text(l10n.friendsDiscoverableHint),
                  value: _discoverable,
                  onChanged: (value) async {
                    setState(() => _discoverable = value);
                    try {
                      await ApiClient.instance.updateFriendDiscoverySettings(
                        discoverableByContacts: value,
                      );
                    } catch (error) {
                      if (mounted) setState(() => _discoverable = !value);
                      _snack(_message(error));
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
