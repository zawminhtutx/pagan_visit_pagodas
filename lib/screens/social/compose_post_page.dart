import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/post_media_strip.dart';
import 'package:bagan_pilgrimage/widgets/post_route_map.dart';

class ComposePostPage extends StatefulWidget {
  const ComposePostPage({
    super.key,
    required this.data,
    this.log,
    this.route,
    this.place,
    this.existing,
  });

  final BaganData data;
  final TripLog? log;
  final TravelRoute? route;
  final Pagoda? place;
  final TravelPost? existing;

  @override
  State<ComposePostPage> createState() => _ComposePostPageState();
}

class _ComposePostPageState extends State<ComposePostPage> {
  final _caption = TextEditingController();
  final _focus = FocusNode();
  PostVisibility _visibility = PostVisibility.public;
  bool _busy = false;
  bool _loading = true;
  AppUserData _app = const AppUserData.empty();
  TripLog? _log;
  TravelRoute? _route;
  Pagoda? _place;
  List<Pagoda> _community = const [];
  List<PostMedia> _media = const [];
  List<PostPathPoint> _path = const [];

  bool get _editing => widget.existing != null;
  bool get _canPost =>
      _caption.text.trim().isNotEmpty ||
      _media.isNotEmpty ||
      _route != null ||
      _previewPath.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _log = widget.log;
    _place = widget.place;
    _route = widget.route ??
        (widget.place == null ? null : _routeFromPlace(widget.place!));
    if (widget.existing == null) {
      _path = _pathFromPlace(widget.place);
    }
    final existing = widget.existing;
    if (existing != null) {
      _caption.text = _statusFrom(existing);
      _visibility = existing.visibility;
      _media = existing.media;
      _path = existing.path;
    }
    _caption.addListener(() => setState(() {}));
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_editing) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _caption.dispose();
    _focus.dispose();
    super.dispose();
  }

  String _statusFrom(TravelPost post) {
    final title = post.title.trim();
    final caption = post.caption.trim();
    final routeName = post.routeName.trim();
    final generic = title == routeName || title == 'ခရီးမှတ်တမ်း' || title == 'နေရာ';
    if (caption.isEmpty) return generic ? '' : title;
    if (title.isNotEmpty && title != caption && !generic) {
      return '$title\n$caption';
    }
    return caption;
  }

  Future<void> _load() async {
    final app = await JourneyStore.loadApp();
    var media = _media;
    var path = _path;
    if (widget.existing == null && _log != null) {
      path = path.isEmpty ? _pathOf(_log) : path;
      if (media.isEmpty) media = await _mediaFromLog(_log!);
    }
    var community = const <Pagoda>[];
    try {
      final cityId = TripSession.hasCity ? TripSession.city.id : '';
      final rows = await ApiClient.instance.sharedPlaces(cityId: cityId);
      community = [for (final row in rows) Pagoda.fromSharedJson(row)];
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _app = app;
      _community = community;
      _route ??= _routeOf(_log, app);
      _media = media;
      _path = path;
      _loading = false;
    });
  }

  TravelRoute? _routeOf(TripLog? log, AppUserData app) {
    if (log == null) return widget.route;
    for (final route in widget.data.routes) {
      if (route.id == log.routeId) return route;
    }
    final journey = app.journeyFor(TripSession.city.id);
    for (final raw in journey.customRoutes) {
      final route = TravelRoute.fromLocalJson(raw);
      if (route.id == log.routeId) return route;
    }
    return TravelRoute(
      id: log.routeId,
      name: log.routeName,
      description: '',
      placeIds: const [],
    );
  }

  List<TripLog> get _completedLogs {
    final logs = <TripLog>[];
    for (final journey in _app.cities.values) {
      for (final log in journey.tripLogs) {
        if (!log.isOpen) logs.add(log);
      }
    }
    logs.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return logs;
  }

  List<TravelRoute> get _routes {
    final journey = _app.journeyFor(TripSession.city.id);
    final routes = [
      ...widget.data.routes,
      for (final raw in journey.customRoutes) TravelRoute.fromLocalJson(raw),
    ];
    final current = _route;
    if (current != null && routes.every((route) => route.id != current.id)) {
      routes.insert(0, current);
    }
    return routes;
  }

  List<ItineraryStop> get _stops {
    final route = _route;
    if (route == null) return const [];
    final extras = [
      ..._app.journeyFor(TripSession.city.id).customPlaces.map(Pagoda.fromLocalJson),
      ..._community,
      if (_place != null) _place!,
    ];
    final places = widget.data.uniquePlaces(route.placeIds, extra: extras);
    if (places.isEmpty) {
      final place = _place;
      if (place != null) return [_stopFromPlace(place)];
      return [ItineraryStop(id: route.id, name: route.name)];
    }
    return [
      for (final place in places) _stopFromPlace(place),
    ];
  }

  ItineraryStop _stopFromPlace(Pagoda place) => ItineraryStop(
    id: place.id,
    name: place.mmName,
    subtitle: place.engName,
    latitude: place.latitude,
    longitude: place.longitude,
  );

  List<PostPathPoint> _pathFromPlace(Pagoda? place) {
    if (place == null || !place.hasLocation) return const [];
    return [
      PostPathPoint(latitude: place.latitude!, longitude: place.longitude!),
    ];
  }

  List<PostPathPoint> get _previewPath {
    if (_path.isNotEmpty) return _path;
    final fromPlace = _pathFromPlace(_place);
    if (fromPlace.isNotEmpty) return fromPlace;
    return [
      for (final stop in _stops)
        if (stop.hasLocation)
          PostPathPoint(latitude: stop.latitude!, longitude: stop.longitude!),
    ];
  }

  List<PostPathPoint> _pathOf(TripLog? log) {
    if (log == null || log.track.isEmpty) return const [];
    return PostPathPoint.sample([
      for (final point in log.track)
        PostPathPoint(latitude: point.latitude, longitude: point.longitude),
    ]);
  }

  Future<List<PostMedia>> _mediaFromLog(TripLog log) async {
    final items = <PostMedia>[];
    for (final item in log.timeline.take(8)) {
      final file = await TripMediaStore.resolve(item.relativePath);
      if (!await file.exists()) continue;
      if (item.isVideo) {
        items.add(PostMedia(url: 'file:${file.path}', isVideo: true));
        continue;
      }
      final bytes = await file.readAsBytes();
      if (bytes.length <= 2_500_000) {
        items.add(
          PostMedia(url: 'data:image/jpeg;base64,${base64Encode(bytes)}'),
        );
      } else {
        items.add(PostMedia(url: 'file:${file.path}'));
      }
    }
    return items;
  }

  Future<void> _selectLog(TripLog? log) async {
    final extra = log == null ? const <PostMedia>[] : await _mediaFromLog(log);
    if (!mounted) return;
    setState(() {
      _log = log;
      _place = null;
      _route = _routeOf(log, _app) ?? _route;
      _path = _pathOf(log);
      if (extra.isNotEmpty) {
        final seen = {for (final item in _media) item.url};
        _media = [
          ..._media,
          ...extra.where((item) => !seen.contains(item.url)),
        ].take(8).toList();
      }
    });
  }

  Future<void> _addPhoto() async {
    final item = await PostMediaStore.pickImage();
    if (item != null && mounted) setState(() => _media = [..._media, item]);
  }

  Future<void> _addVideo() async {
    final item = await PostMediaStore.pickVideo();
    if (item != null && mounted) setState(() => _media = [..._media, item]);
  }

  void _removeMedia(int index) {
    setState(() {
      final next = [..._media]..removeAt(index);
      _media = next;
    });
  }

  String get _derivedTitle {
    final text = _caption.text.trim();
    if (text.isEmpty) return _route?.name ?? 'နေရာ';
    final first = text.split('\n').first.trim();
    if (first.length <= 80) return first;
    return '${first.substring(0, 80)}…';
  }

  Future<void> _submit() async {
    if (_busy || !_canPost) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final profile = _app.profile;
      final log = _log;
      final now = DateTime.now();
      final existing = widget.existing;
      final title = _derivedTitle;
      final caption = _caption.text.trim();
      var post = existing?.copyWith(
            title: title,
            caption: caption,
            visibility: _visibility,
            media: _media,
            path: _previewPath.isEmpty ? existing.path : _previewPath,
          ) ??
          TravelPost(
            id: 'post-${now.microsecondsSinceEpoch}',
            title: title,
            caption: caption,
            visibility: _visibility,
            createdAt: now,
            mode: log?.mode ?? AppSettings.instance.lastMode,
            cityId: TripSession.city.id,
            cityName: TripSession.city.mmName,
            routeId: _route?.id ?? '',
            routeName: _route?.name ?? title,
            stops: _stops,
            distanceMeters: log?.distanceMeters ?? 0,
            durationSec:
                log?.movingDurationAt(log.endedAt ?? now).inSeconds ?? 0,
            path: _previewPath,
            authorName: profile.shortName,
            authorUsername: profile.username,
            authorId: AppSettings.instance.authUserId,
            tripLogId: log?.id,
            media: _media,
          );
      final saved = existing == null
          ? await SocialService.instance.publish(post)
          : await SocialService.instance.updatePost(post);
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickPrivacy() async {
    final picked = await showModalBottomSheet<PostVisibility>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                'မည်သူ့ကို ပြမည်',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            for (final item in PostVisibility.values)
              ListTile(
                leading: Icon(item.icon),
                title: Text(item.label),
                subtitle: Text(item.hint),
                trailing: _visibility == item
                    ? const Icon(Icons.check, color: Brand.terracotta)
                    : null,
                onTap: () => Navigator.pop(context, item),
              ),
          ],
        ),
      ),
    );
    if (picked != null) setState(() => _visibility = picked);
  }

  TravelRoute _routeFromPlace(Pagoda place) => TravelRoute(
    id: 'place-${place.id}',
    name: place.mmName,
    description: place.kind.label,
    placeIds: [place.id],
    cityId: TripSession.city.id,
  );

  List<Pagoda> get _sharePlaces {
    return Pagoda.mergeUnique([
      ...widget.data.places,
      ..._app
          .journeyFor(TripSession.city.id)
          .customPlaces
          .map(Pagoda.fromLocalJson),
      ..._community,
      if (_place != null) _place!,
    ]);
  }

  Future<void> _pickPlace() async {
    final places = _sharePlaces;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: ListView(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  'လည်ပတ်ကောင်းတဲ့ နေရာ ထည့်မည်',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              if (_route != null && _log == null)
                ListTile(
                  leading: const Icon(Icons.close),
                  title: const Text('နေရာ ဖြုတ်မည်'),
                  onTap: () {
                    Navigator.pop(context);
                    setState(() {
                      _log = null;
                      _place = null;
                      _route = null;
                      _path = const [];
                    });
                  },
                ),
              if (places.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'ဤမြို့တွင် နေရာမရှိသေးပါ။ လေ့လာရန်တွင် နေရာထည့်ပြီးမှ မျှဝေပါ။',
                    textAlign: TextAlign.center,
                  ),
                )
              else
                for (final place in places)
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: place.kind.color.withValues(alpha: 0.18),
                      child: Icon(place.kind.icon, color: place.kind.color),
                    ),
                    title: Text(place.mmName),
                    subtitle: Text(
                      [
                        place.kind.label,
                        place.engName,
                      ].where((text) => text.isNotEmpty).join('  •  '),
                    ),
                    selected: _route?.placeIds.contains(place.id) ?? false,
                    onTap: () {
                      Navigator.pop(context);
                      setState(() {
                        _log = null;
                        _place = place;
                        _route = _routeFromPlace(place);
                        _path = _pathFromPlace(place);
                      });
                    },
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickTrip() async {
    final logs = _completedLogs;
    final routes = _routes;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: ListView(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  'ခရီးစဉ် ထည့်မည်',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              if (_log != null || _route != null)
                ListTile(
                  leading: const Icon(Icons.close),
                  title: const Text('ခရီးစဉ် ဖြုတ်မည်'),
                  onTap: () {
                    Navigator.pop(context);
                    setState(() {
                      _log = null;
                      _place = null;
                      _route = null;
                      _path = const [];
                    });
                  },
                ),
              if (logs.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Text(
                    'သွားခဲ့သော ခရီး',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              for (final log in logs)
                ListTile(
                  leading: Icon(log.mode.icon),
                  title: Text(log.routeName),
                  subtitle: Text(
                    '${TripLog.formatKm(log.distanceMeters)}  ·  ${TripLog.formatClock(log.movingDurationAt(log.endedAt ?? DateTime.now()))}',
                  ),
                  selected: _log?.id == log.id,
                  onTap: () {
                    Navigator.pop(context);
                    _selectLog(log);
                  },
                ),
              if (routes.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Text(
                    'ခရီးစဉ်လမ်းကြောင်း',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              for (final route in routes)
                ListTile(
                  leading: const Icon(Icons.route_outlined),
                  title: Text(route.name),
                  selected: _route?.id == route.id && _log == null,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() {
                      _log = null;
                      _place = null;
                      _route = route;
                      _path = const [];
                    });
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final name = _app.profile.shortName;
    final avatar = ProfilePhoto.provider(_app.profile.avatarUrl);
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'ပို့စ် ပြင်မည်' : 'ပို့စ် ဖန်တီးမည်'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10, top: 10, bottom: 10),
            child: FilledButton(
              onPressed: _busy || !_canPost ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: Brand.terracotta,
                disabledBackgroundColor: const Color(0xFFB0B3B8),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              child: Text(_editing ? 'သိမ်းမည်' : 'တင်မည်'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_busy) const LinearProgressIndicator(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: const Color(0xFFE4E6EB),
                      backgroundImage: avatar,
                      child: avatar == null
                          ? Text(
                              name.characters.first,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            )
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 4),
                          InkWell(
                            onTap: _pickPrivacy,
                            borderRadius: BorderRadius.circular(6),
                            child: Ink(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE4E6EB),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(_visibility.icon, size: 14),
                                  const SizedBox(width: 4),
                                  Text(
                                    _visibility.label,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const Icon(Icons.arrow_drop_down, size: 18),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _caption,
                  focusNode: _focus,
                  maxLines: null,
                  minLines: 5,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(fontSize: 20, height: 1.35),
                  decoration: InputDecoration(
                    hintText: 'ဒီနေရာ ဘာကြောင့် သွားသင့်လဲ၊ $name?',
                    hintStyle: const TextStyle(
                      fontSize: 20,
                      color: Color(0xFF8A8D91),
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
                if (_media.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _ComposerMediaGrid(
                    media: _media,
                    onRemove: _removeMedia,
                  ),
                ],
                if (_previewPath.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _TripAttachment(
                    title: _route?.name ?? _log?.routeName ?? 'ခရီးစဉ်',
                    path: _previewPath,
                    stops: _stops,
                    onRemove: () => setState(() {
                      _log = null;
                      _place = null;
                      _route = null;
                      _path = const [];
                    }),
                  ),
                ],
              ],
            ),
          ),
          SafeArea(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0xFFCED0D4))),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'ပို့စ်တွင် ထည့်မည်',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      tooltip: 'ဓာတ်ပုံ',
                      color: const Color(0xFF45BD62),
                      onPressed: _busy ? null : _addPhoto,
                      icon: const Icon(Icons.photo_library_outlined),
                    ),
                    IconButton(
                      tooltip: 'ဗီဒီယို',
                      color: const Color(0xFFF02849),
                      onPressed: _busy ? null : _addVideo,
                      icon: const Icon(Icons.videocam_outlined),
                    ),
                    IconButton(
                      tooltip: 'နေရာ',
                      color: const Color(0xFF1A73E8),
                      onPressed: _busy || _editing ? null : _pickPlace,
                      icon: const Icon(Icons.place_outlined),
                    ),
                    IconButton(
                      tooltip: 'ခရီးစဉ်',
                      color: Brand.terracotta,
                      onPressed: _busy || _editing ? null : _pickTrip,
                      icon: const Icon(Icons.route_outlined),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ComposerMediaGrid extends StatelessWidget {
  const _ComposerMediaGrid({required this.media, required this.onRemove});

  final List<PostMedia> media;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    if (media.length == 1) {
      return _tile(context, 0, height: 280);
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: media.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
      ),
      itemBuilder: (context, index) => _tile(context, index),
    );
  }

  Widget _tile(BuildContext context, int index, {double? height}) {
    final item = media[index];
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: Colors.black,
              child: MediaFill(url: item.url, isVideo: item.isVideo),
            ),
            Positioned(
              top: 6,
              right: 6,
              child: Material(
                color: Colors.black54,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => onRemove(index),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.close, color: Colors.white, size: 18),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TripAttachment extends StatelessWidget {
  const _TripAttachment({
    required this.title,
    required this.path,
    required this.stops,
    required this.onRemove,
  });

  final String title;
  final List<PostPathPoint> path;
  final List<ItineraryStop> stops;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFCED0D4)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            child: PostRouteMap(path: path, stops: stops, height: 180),
          ),
          ListTile(
            dense: true,
            title: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              path.length <= 1 && stops.length <= 1
                  ? 'နေရာ'
                  : (stops.isEmpty ? 'ခရီးလမ်းကြောင်း' : '${stops.length} နေရာ'),
            ),
            trailing: IconButton(
              tooltip: 'ဖြုတ်မည်',
              onPressed: onRemove,
              icon: const Icon(Icons.close),
            ),
          ),
        ],
      ),
    );
  }
}
