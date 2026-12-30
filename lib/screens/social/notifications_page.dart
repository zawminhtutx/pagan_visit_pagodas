import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/screens/places/place_detail_page.dart';
import 'package:bagan_pilgrimage/screens/social/friends_page.dart';
import 'package:bagan_pilgrimage/screens/social/post_detail_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/widgets/post_time.dart';

/// Bell with unread badge for the app bars (home / social hub).
/// Hidden when logged out; refreshes on account change and after the
/// notifications page closes.
class NotificationsButton extends StatefulWidget {
  const NotificationsButton({super.key});

  @override
  State<NotificationsButton> createState() => _NotificationsButtonState();
}

class _NotificationsButtonState extends State<NotificationsButton> {
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    AppSettings.instance.addListener(_onAccount);
    _load();
  }

  @override
  void dispose() {
    AppSettings.instance.removeListener(_onAccount);
    super.dispose();
  }

  void _onAccount() {
    if (!AppSettings.instance.isLoggedIn && mounted) {
      setState(() => _unread = 0);
    }
    _load();
  }

  Future<void> _load() async {
    if (!ApiClient.instance.isLoggedIn) return;
    try {
      final count = await ApiClient.instance.notificationUnreadCount();
      if (mounted) setState(() => _unread = count);
    } catch (_) {
      // Badge is best-effort; the list page surfaces real errors.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!AppSettings.instance.isLoggedIn) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'အသိပေးချက်များ',
      visualDensity: VisualDensity.compact,
      icon: Badge(
        isLabelVisible: _unread > 0,
        label: Text(_unread > 99 ? '99+' : '$_unread'),
        child: const Icon(Icons.notifications_outlined),
      ),
      onPressed: () async {
        await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const NotificationsPage()),
        );
        _load();
      },
    );
  }
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<AppNotification> _items = const [];
  bool _loading = true;
  String _error = '';
  final Set<String> _busyRequests = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!ApiClient.instance.isLoggedIn) {
      setState(() {
        _loading = false;
        _items = const [];
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final items = await ApiClient.instance.notifications();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _markRead(AppNotification item) async {
    if (item.isRead) return;
    setState(() {
      _items = [
        for (final row in _items)
          if (row.id == item.id) row.copyWith(isRead: true) else row,
      ];
    });
    try {
      await ApiClient.instance.markNotificationRead(item.id);
    } catch (_) {
      // Keep the optimistic read state; next refresh reconciles.
    }
  }

  Future<void> _markAllRead() async {
    setState(() {
      _items = [for (final row in _items) row.copyWith(isRead: true)];
    });
    try {
      await ApiClient.instance.markAllNotificationsRead();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
      _load();
    }
  }

  Future<void> _open(AppNotification item) async {
    await _markRead(item);
    if (!mounted) return;
    // Friend request / accepted notices land on the Friends screen,
    // where the request can be accepted and the friend list shows.
    if (item.type.contains('FRIEND_REQUEST') ||
        item.type == 'FRIEND_ACCEPTED' ||
        item.type == 'FRIEND_ADDED') {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const FriendsPage()));
      return;
    }
    // Like/comment (and any trip) notice opens the post itself.
    if (item.tripId.isNotEmpty) {
      try {
        final post = await ApiClient.instance.tripPostById(item.tripId);
        if (!mounted) return;
        await Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => PostDetailPage(post: post)));
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ဤ post ကို ဖွင့်၍ မရတော့ပါ။')),
        );
      }
      return;
    }
    var place = item.place;
    if (place == null && item.placeId.isNotEmpty) {
      try {
        place = await ApiClient.instance.sharedPlaceById(item.placeId);
      } catch (_) {
        place = null;
      }
    }
    if (!mounted) return;
    if (place == null) {
      if (item.isFriendSharedPlace) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ဤနေရာကို ဖွင့်၍ မရတော့ပါ။')),
        );
      }
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PlaceDetailPage(place: place!)),
    );
  }


  void _replace(AppNotification next) {
    setState(() {
      _items = [
        for (final row in _items)
          if (row.id == next.id) next else row,
      ];
    });
  }

  Future<void> _acceptRequest(AppNotification item) async {
    if (_busyRequests.contains(item.id)) return;
    setState(() => _busyRequests.add(item.id));
    try {
      await ApiClient.instance.acceptFriendRequest(item.friendRequestId);
      await _markRead(item);
      // Facebook style: request actions disappear, notice now reads
      // "you are now friends".
      _replace(
        item.copyWith(isRead: true, friendRequestStatus: 'accepted'),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
      _load();
    } finally {
      if (mounted) setState(() => _busyRequests.remove(item.id));
    }
  }

  Future<void> _declineRequest(AppNotification item) async {
    if (_busyRequests.contains(item.id)) return;
    setState(() => _busyRequests.add(item.id));
    try {
      await ApiClient.instance.declineFriendRequest(item.friendRequestId);
      await _markRead(item);
      _replace(
        item.copyWith(isRead: true, friendRequestStatus: 'declined'),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
      _load();
    } finally {
      if (mounted) setState(() => _busyRequests.remove(item.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread = _items.any((item) => !item.isRead);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.notificationsSectionTitle),
        actions: [
          if (hasUnread)
            TextButton(
              onPressed: _markAllRead,
              child: const Text('အားလုံး ဖတ်ပြီး'),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : !ApiClient.instance.isLoggedIn
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'အသိပေးချက်များ ကြည့်ရန် အကောင့်ဝင်ပါ။',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : _error.isNotEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _load,
                      child: const Text('ထပ်စမ်းမည်'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: _items.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(32),
                      children: const [
                        SizedBox(height: 48),
                        Icon(Icons.notifications_none_outlined, size: 48),
                        SizedBox(height: 16),
                        Text(
                          'အသိပေးချက် မရှိသေးပါ။ သူငယ်ချင်းက နေရာမျှဝေလျှင် ဤနေရာတွင် ပေါ်လာမည်။',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: _items.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final item = _items[index];
                        final placeName = item.place?.mmName ?? '';
                        return ListTile(
                          tileColor: item.isRead
                              ? null
                              : Theme.of(
                                  context,
                                ).colorScheme.primaryContainer.withValues(
                                  alpha: 0.35,
                                ),
                          leading: CircleAvatar(
                            backgroundImage: item.actorAvatar.startsWith('http')
                                ? NetworkImage(item.actorAvatar)
                                : null,
                            child: item.actorAvatar.startsWith('http')
                                ? null
                                : Text(
                                    item.actorName.isEmpty
                                        ? 'ခ'
                                        : item.actorName.characters.first,
                                  ),
                          ),
                          title: Text(
                            item.displayMessage.isNotEmpty
                                ? item.displayMessage
                                : placeName.isNotEmpty
                                ? '“$placeName” နေရာကို မျှဝေထားပါတယ်'
                                : 'အသိပေးချက်',
                            style: TextStyle(
                              fontWeight: item.isRead
                                  ? FontWeight.normal
                                  : FontWeight.w700,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (placeName.isNotEmpty) Text(placeName),
                              PostTimeText(item.createdAt, compact: true),
                              if (item.showFriendRequestActions)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Row(
                                    children: [
                                      FilledButton(
                                        onPressed:
                                            _busyRequests.contains(item.id)
                                            ? null
                                            : () => _acceptRequest(item),
                                        child: const Text('လက်ခံမည်'),
                                      ),
                                      const SizedBox(width: 8),
                                      OutlinedButton(
                                        onPressed:
                                            _busyRequests.contains(item.id)
                                            ? null
                                            : () => _declineRequest(item),
                                        child: const Text('ငြင်းမည်'),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                          trailing: item.isRead
                              ? null
                              : const Icon(Icons.circle, size: 10),
                          onTap: () => _open(item),
                        );
                      },
                    ),
            ),
    );
  }
}
