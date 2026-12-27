import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/places/add_custom_place_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/widgets/confirm_dialog.dart';

class EditPagePage extends StatefulWidget {
  const EditPagePage({super.key, this.existing});

  final BusinessPage? existing;

  @override
  State<EditPagePage> createState() => _EditPagePageState();
}

class _EditPagePageState extends State<EditPagePage> {
  final _name = TextEditingController();
  final _about = TextEditingController();
  String _avatarUrl = '';
  String _category = PlaceKind.shop.id;
  TripCity _city = TripSession.city;
  BusinessPage? _page;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (!AppSettings.instance.isLoggedIn) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('User account ရှိမှ Page ဖွင့်နိုင်သည်။'),
          ),
        );
        Navigator.of(context).pop();
      });
    }
    final existing = widget.existing;
    if (existing != null) {
      _page = existing;
      _name.text = existing.name;
      _about.text = existing.about;
      _avatarUrl = existing.avatarUrl;
      _category = existing.category.isEmpty ? PlaceKind.shop.id : existing.category;
      _city = cityById(existing.cityId) ??
          TripCity(
            id: existing.cityId,
            mmName: existing.cityMmName,
            engName: existing.cityEngName,
            latitude: existing.cityLatitude,
            longitude: existing.cityLongitude,
          );
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    super.dispose();
  }

  Map<String, dynamic> _body() => {
    'name': _name.text.trim(),
    'about': _about.text.trim(),
    'avatarUrl': _avatarUrl,
    'category': _category,
    'cityId': _city.id,
    'cityMmName': _city.mmName,
    'cityEngName': _city.engName,
    'cityLatitude': _city.latitude,
    'cityLongitude': _city.longitude,
  };

  Future<void> _reload() async {
    if (_page == null) return;
    final pages = await ApiClient.instance.myPages();
    for (final page in pages) {
      if (page.id == _page!.id) {
        if (mounted) setState(() => _page = page);
        return;
      }
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    if (!AppSettings.instance.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('User account ရှိမှ Page ဖွင့်နိုင်သည်။')),
      );
      return;
    }
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Page အမည် ထည့်ပါ။')),
      );
      return;
    }
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final avatar = await ProfilePhoto.toApiUrl(_avatarUrl);
      final body = {..._body(), if (avatar != null) 'avatarUrl': avatar};
      final saved = _page == null
          ? await ApiClient.instance.createPage(body)
          : await ApiClient.instance.updatePage(_page!.id, body);
      if (!mounted) return;
      setState(() {
        _page = saved;
        _avatarUrl = saved.avatarUrl.isNotEmpty ? saved.avatarUrl : _avatarUrl;
      });
      messenger.showSnackBar(
        const SnackBar(content: Text('Page သိမ်းပြီးပါပြီ။')),
      );
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addPlace() async {
    if (_page == null) {
      await _save();
      if (_page == null || !mounted) return;
    }
    final raw = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => const AddCustomPlacePage()),
    );
    if (raw == null || _page == null) return;
    setState(() => _busy = true);
    try {
      await ApiClient.instance.addPagePlace(_page!.id, {
        'mmName': raw['mmName'],
        'engName': raw['engName'],
        'description': raw['description'],
        'kind': raw['kind'],
        'latitude': raw['latitude'],
        'longitude': raw['longitude'],
      });
      await _reload();
      await BaganRepository.refreshRemote();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deletePlace(PagePlace place) async {
    if (_page == null) return;
    final ok = await confirmAction(
      context,
      title: 'ဤနေရာ ဖျက်မည်လား',
      message: place.mmName,
    );
    if (!ok) return;
    await ApiClient.instance.deletePagePlace(_page!.id, place.id);
    await _reload();
  }

  Future<void> _addRoute() async {
    if (_page == null || _page!.places.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ခရီးစဉ်မထည့်မီ နေရာ အရင် ထည့်ပါ။')),
      );
      return;
    }
    final selected = <String>{};
    final name = TextEditingController();
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text('အကြံပြုခရီးစဉ်'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(
                    labelText: 'ခရီးစဉ်အမည်',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final place in _page!.places)
                        CheckboxListTile(
                          value: selected.contains(place.id),
                          title: Text(place.mmName),
                          onChanged: (value) => setDialog(() {
                            if (value == true) {
                              selected.add(place.id);
                            } else {
                              selected.remove(place.id);
                            }
                          }),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('မလုပ်တော့ပါ'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('ထည့်မည်'),
            ),
          ],
        ),
      ),
    );
    if (created != true || _page == null) return;
    setState(() => _busy = true);
    try {
      await ApiClient.instance.addPageRoute(_page!.id, {
        'name': name.text.trim(),
        'placeIds': selected.toList(),
      });
      await _reload();
      await BaganRepository.refreshRemote();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      name.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteRoute(PageRouteItem route) async {
    if (_page == null) return;
    final ok = await confirmAction(
      context,
      title: 'ဤခရီးစဉ် ဖျက်မည်လား',
      message: route.name,
    );
    if (!ok) return;
    await ApiClient.instance.deletePageRoute(_page!.id, route.id);
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cities = CityRegistry.all;
    final kinds = PlaceKind.values;
    return Scaffold(
      appBar: AppBar(
        title: Text(_page == null ? 'Page ဖွင့်မည်' : 'Page ပြင်ဆင်ရန်'),
        actions: [
          TextButton(
            onPressed: _busy ? null : _save,
            child: const Text('သိမ်းမည်'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_busy) const LinearProgressIndicator(),
          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 44,
                  backgroundImage: ProfilePhoto.provider(_avatarUrl),
                  child: ProfilePhoto.provider(_avatarUrl) == null
                      ? const Icon(Icons.storefront, size: 40)
                      : null,
                ),
                TextButton.icon(
                  onPressed: _busy
                      ? null
                      : () async {
                          try {
                            final path =
                                await ProfilePhoto.pickCompressedDataUrl();
                            if (mounted) setState(() => _avatarUrl = path);
                          } catch (_) {}
                        },
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Page ပုံ'),
                ),
              ],
            ),
          ),
          TextField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Page အမည်',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _about,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'အကြောင်းအရာ',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: cities.any((city) => city.id == _city.id)
                ? _city.id
                : cities.first.id,
            decoration: const InputDecoration(
              labelText: 'မြို့',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final city in cities)
                DropdownMenuItem(value: city.id, child: Text(city.mmName)),
            ],
            onChanged: (value) {
              final city = cityById(value ?? '');
              if (city != null) setState(() => _city = city);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: kinds.any((kind) => kind.id == _category)
                ? _category
                : PlaceKind.shop.id,
            decoration: const InputDecoration(
              labelText: 'လုပ်ငန်းအမျိုးအစား',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final kind in kinds)
                DropdownMenuItem(value: kind.id, child: Text(kind.label)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _category = value);
            },
          ),
          const SizedBox(height: 24),
          Text('လည်ပတ်စရာ နေရာများ', style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'ဤနေရာများသည် ရွေးထားသော မြို့ရဲ့ recommended ခရီးစဉ်ထဲ ပါမည်။',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          if (_page?.places.isEmpty ?? true)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('နေရာ မထည့်ရသေးပါ။'),
            )
          else
            for (final place in _page!.places)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(place.mmName),
                subtitle: Text(PlaceKind.fromId(place.kind).label),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _deletePlace(place),
                ),
              ),
          OutlinedButton.icon(
            onPressed: _busy ? null : _addPlace,
            icon: const Icon(Icons.add_location_alt_outlined),
            label: const Text('နေရာ ထည့်မည်'),
          ),
          const SizedBox(height: 24),
          Text('အကြံပြုခရီးစဉ်', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          if (_page?.routes.isEmpty ?? true)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('ခရီးစဉ် မထည့်ရသေးပါ။'),
            )
          else
            for (final route in _page!.routes)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(route.name),
                subtitle: Text('${route.placeIds.length} နေရာ'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _deleteRoute(route),
                ),
              ),
          OutlinedButton.icon(
            onPressed: _busy ? null : _addRoute,
            icon: const Icon(Icons.route_outlined),
            label: const Text('ခရီးစဉ် ထည့်မည်'),
          ),
        ],
      ),
    );
  }
}
