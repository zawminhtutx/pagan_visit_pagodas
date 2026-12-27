import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';

class FriendsPage extends StatefulWidget {
  const FriendsPage({super.key});

  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> {
  final _query = TextEditingController();
  List<FriendRequest> _requests = const [];
  List<Friendship> _friends = const [];
  List<SocialUser> _found = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _query.dispose();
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
    try {
      final requests = await ApiClient.instance.friendRequests();
      final friends = await ApiClient.instance.friends();
      if (!mounted) return;
      setState(() {
        _requests = requests;
        _friends = friends;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _search(String value) async {
    if (value.trim().length < 2) {
      setState(() => _found = const []);
      return;
    }
    try {
      final found = await ApiClient.instance.searchPeople(value.trim());
      if (mounted) setState(() => _found = found);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _add(SocialUser user) async {
    try {
      await ApiClient.instance.sendFriendRequest(user.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${user.displayName} ထံ တောင်းခံပြီးပါပြီ။')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!AppSettings.instance.isLoggedIn) {
      return Scaffold(
        appBar: AppBar(title: const Text('သူငယ်ချင်းများ')),
        body: Center(
          child: FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SignupPage()),
            ),
            child: const Text('အကောင့်ဝင်၍ သူငယ်ချင်း ရှာမည်'),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('သူငယ်ချင်းများ')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(_error!),
                    ),
                  TextField(
                    controller: _query,
                    decoration: const InputDecoration(
                      hintText: 'အမည် သို့မဟုတ် email ရှာမည်',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: _search,
                  ),
                  if (_found.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text('ရှာတွေ့သူများ', style: Theme.of(context).textTheme.titleMedium),
                    for (final user in _found)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(child: Text(user.initial)),
                        title: Text(user.displayName),
                        subtitle: Text(user.email),
                        trailing: TextButton(
                          onPressed: () => _add(user),
                          child: const Text('Add'),
                        ),
                      ),
                  ],
                  const SizedBox(height: 16),
                  Text('တောင်းခံချက်', style: Theme.of(context).textTheme.titleMedium),
                  if (_requests.isEmpty)
                    const ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('တောင်းခံချက် မရှိပါ။'),
                    ),
                  for (final item in _requests)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(child: Text(item.from.initial)),
                      title: Text(item.from.displayName),
                      subtitle: Text(item.from.email),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(
                            onPressed: () async {
                              await ApiClient.instance.acceptFriendRequest(item.id);
                              await _refresh();
                            },
                            child: const Text('လက်ခံ'),
                          ),
                          TextButton(
                            onPressed: () async {
                              await ApiClient.instance.declineFriendRequest(item.id);
                              await _refresh();
                            },
                            child: const Text('ငြင်း'),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  Text('သူငယ်ချင်းများ', style: Theme.of(context).textTheme.titleMedium),
                  if (_friends.isEmpty)
                    const ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('သူငယ်ချင်း မရှိသေးပါ။'),
                    ),
                  for (final item in _friends)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(child: Text(item.peer.initial)),
                      title: Text(item.peer.displayName),
                      subtitle: Text(item.peer.email),
                    ),
                ],
              ),
            ),
    );
  }
}
