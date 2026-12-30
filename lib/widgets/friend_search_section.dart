import 'dart:async';

import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// "Find friends" search on the home/post feed: search people by
/// name or @username and send friend requests without leaving the
/// feed. Relationship state comes from the search API (already
/// friends / requested / incoming request), so buttons are truthful.
/// Descriptive text is localized my/en; command labels stay English
/// (Add Friend / Accept / Cancel / Sign in / Retry).
class FriendSearchSection extends StatefulWidget {
  const FriendSearchSection({super.key});

  @override
  State<FriendSearchSection> createState() => _FriendSearchSectionState();
}

class _FriendSearchSectionState extends State<FriendSearchSection> {
  final _query = TextEditingController();
  Timer? _debounce;
  List<SocialUser> _results = const [];
  bool _searched = false;
  bool _searching = false;
  String? _error;
  final Set<String> _busy = {};

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    if (value.trim().length < 2) {
      setState(() {
        _results = const [];
        _searched = false;
        _searching = false;
        _error = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), _search);
  }

  Future<void> _search() async {
    final query = _query.text.trim();
    if (query.length < 2) return;
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final found = await ApiClient.instance.searchPeople(query);
      if (!mounted || _query.text.trim() != query) return;
      setState(() {
        _results = found;
        _searched = true;
        _searching = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _searched = true;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _act(SocialUser user, Future<void> Function() action) async {
    if (_busy.contains(user.id)) return;
    setState(() => _busy.add(user.id));
    try {
      await action();
      await _search();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(user.id));
    }
  }

  Future<void> _accept(SocialUser user) {
    final l10n = context.l10n;
    return _act(user, () async {
      await ApiClient.instance.acceptFriendRequest(user.requestId);
      if (!mounted) return;
      setState(() {
        _results = [
          for (final item in _results)
            if (item.id == user.id)
              item.copyWith(
                relationship: FriendRelationship.friends,
                requestId: '',
              )
            else
              item,
        ];
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.friendsAccepted(user.displayName))),
      );
    });
  }

  Future<void> _add(SocialUser user) {
    final l10n = context.l10n;
    return _act(user, () async {
      await ApiClient.instance.sendFriendRequest(user.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.friendsRequestSent(user.displayName))),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Listen to the session directly: this card is mounted once on
    // the home tab and must swap sign-in prompt <-> search field
    // when the user signs in/out or switches account, even if an
    // ancestor rebuild skips this subtree (it was a const child).
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) => _buildCard(context),
    );
  }

  Widget _buildCard(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final loggedIn = AppSettings.instance.isLoggedIn;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Brand.cream,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Brand.gold.withValues(alpha: 0.55)),
          boxShadow: [
            BoxShadow(
              color: Brand.terracotta.withValues(alpha: 0.08),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Brand.gold, Brand.terracotta],
                    ),
                  ),
                  child: const Icon(
                    Icons.person_search_rounded,
                    color: Brand.cream,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  l10n.friendSearchTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Brand.terracotta,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (!loggedIn) ...[
              Text(
                l10n.friendsSignInPrompt,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF6B4A3A),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SignupPage()),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: Brand.terracotta,
                    foregroundColor: Brand.cream,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Sign in'),
                ),
              ),
            ] else ...[
              TextField(
                controller: _query,
                onChanged: _onChanged,
                onSubmitted: (_) => _search(),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: l10n.friendsSearchHint,
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: Brand.terracotta,
                  ),
                  suffixIcon: _searching
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : _query.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear_rounded),
                          onPressed: () {
                            _query.clear();
                            _onChanged('');
                          },
                        ),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: Brand.terracotta,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _error!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _searching ? null : _search,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ] else if (_searched && !_searching && _results.isEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  l10n.friendsSearchEmpty,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: const Color(0xFF6B4A3A),
                    height: 1.4,
                  ),
                ),
              ],
              for (final user in _results) _resultTile(user),
            ],
          ],
        ),
      ),
    );
  }

  Widget _resultTile(SocialUser user) {
    final busy = _busy.contains(user.id);
    final Widget action = switch (user.relationship) {
      FriendRelationship.friends => const Chip(
        label: Text('Friends'),
        avatar: Icon(Icons.check, size: 16),
        visualDensity: VisualDensity.compact,
      ),
      FriendRelationship.pendingOutgoing => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Chip(
            label: Text('Requested'),
            visualDensity: VisualDensity.compact,
          ),
          if (user.requestId.isNotEmpty)
            TextButton(
              onPressed: busy
                  ? null
                  : () => _act(
                      user,
                      () => ApiClient.instance.cancelFriendRequest(
                        user.requestId,
                      ),
                    ),
              child: const Text('Cancel'),
            ),
        ],
      ),
      FriendRelationship.pendingIncoming => FilledButton(
        onPressed: busy || user.requestId.isEmpty
            ? null
            : () => _accept(user),
        style: FilledButton.styleFrom(
          backgroundColor: Brand.terracotta,
          foregroundColor: Brand.cream,
        ),
        child: const Text('Accept'),
      ),
      FriendRelationship.none => FilledButton.icon(
        onPressed: busy ? null : () => _add(user),
        icon: busy
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Brand.cream,
                ),
              )
            : const Icon(Icons.person_add_outlined, size: 18),
        label: const Text('Add Friend'),
        style: FilledButton.styleFrom(
          backgroundColor: Brand.terracotta,
          foregroundColor: Brand.cream,
        ),
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: Brand.gold.withValues(alpha: 0.35),
            backgroundImage: user.avatarUrl.isEmpty
                ? null
                : NetworkImage(user.avatarUrl),
            child: user.avatarUrl.isEmpty
                ? Text(
                    user.initial,
                    style: const TextStyle(
                      color: Brand.terracotta,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF3E2A20),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (user.handle.isNotEmpty)
                  Text(
                    user.handle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFF8A6A58)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          action,
        ],
      ),
    );
  }
}
