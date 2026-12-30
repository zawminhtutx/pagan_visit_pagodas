import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/screens/video/trip_video_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/trip_video_job_card.dart';

class CreateVideoPage extends StatefulWidget {
  const CreateVideoPage({
    super.key,
    this.source,
  });

  final TripVideoSource? source;

  @override
  State<CreateVideoPage> createState() => _CreateVideoPageState();
}

class _CreateVideoPageState extends State<CreateVideoPage> {
  static const _accent = Brand.terracotta;
  final picker = ImagePicker();
  TripVideoSource? source;
  String orientation = 'Horizontal';
  bool includeSpeed = true;
  bool _loading = true;
  List<TripLog> _logs = const [];

  @override
  void initState() {
    super.initState();
    source = widget.source;
    _boot();
  }

  Future<void> _boot() async {
    final app = await JourneyStore.loadApp();
    final logs = <TripLog>[];
    for (final journey in app.cities.values) {
      for (final log in journey.tripLogs) {
        if (!log.isOpen && log.track.length >= 2) logs.add(log);
      }
    }
    logs.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    var next = source;
    if (next == null && logs.isNotEmpty) {
      next = await _fromLog(logs.first, app.profile);
    } else if (next != null && next.moments.isEmpty && next.log != null) {
      next = next.copyWith(moments: await _momentsOf(next.log!));
    }
    if (!mounted) return;
    setState(() {
      _logs = logs;
      source = next;
      _loading = false;
    });
  }

  Future<TripVideoSource> _fromLog(TripLog log, UserProfileData profile) async {
    return TripVideoSource.fromLog(
      log,
      profile: profile,
      authorId: AppSettings.instance.authUserId,
    ).copyWith(moments: await _momentsOf(log));
  }

  Future<List<TripVideoMoment>> _momentsOf(TripLog log) async {
    final points = [for (final point in log.track) point.point];
    final items = <TripVideoMoment>[];
    for (final item in log.timeline) {
      final file = await TripMediaStore.resolve(item.relativePath);
      if (!await file.exists()) continue;
      final progress = item.point != null && points.length >= 2
          ? progressAlongPath(points, item.point!)
          : progressFromTrackTime(log.track, item.capturedAt);
      items.add(
        TripVideoMoment(
          uri: file.path,
          isVideo: item.isVideo,
          point: item.point ??
              (points.length >= 2 ? pointAlong(points, progress) : null),
          progress: progress,
        ),
      );
    }
    items.sort((a, b) => a.progress.compareTo(b.progress));
    return items;
  }

  Future<void> _pickTrip() async {
    if (_logs.isEmpty) return;
    final selected = await showModalBottomSheet<TripLog>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(
                'ခရီးစဉ် ရွေးပါ',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
            for (final log in _logs)
              ListTile(
                leading: Icon(log.mode.icon),
                title: Text(log.routeName),
                subtitle: Text(
                  '${TripLog.formatKm(log.distanceMeters)}  ·  ${TripLog.formatClock(log.movingDurationAt(log.endedAt ?? DateTime.now()))}',
                ),
                onTap: () => Navigator.pop(context, log),
              ),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;
    final app = await JourneyStore.loadApp();
    final next = await _fromLog(selected, app.profile);
    if (!mounted) return;
    setState(() => source = next);
  }

  Future<void> _pickOrientation() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final option in ['Vertical', 'Horizontal'])
              ListTile(
                title: Text(option == 'Vertical' ? 'ဒေါင်လိုက်' : 'အလျားလိုက်'),
                trailing: orientation == option
                    ? const Icon(Icons.check, color: _accent)
                    : null,
                onTap: () => Navigator.pop(context, option),
              ),
          ],
        ),
      ),
    );
    if (selected != null) setState(() => orientation = selected);
  }

  Future<void> _tagPeople() async {
    if (!AppSettings.instance.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ခရီးအတူသွားသူ ထည့်ရန် အကောင့်ဝင်ပါ။')),
      );
      return;
    }
    List<Friendship> people = const [];
    try {
      people = await ApiClient.instance.friends();
    } catch (_) {}
    if (!mounted) return;
    final chosen = {...?source?.tagged};
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) {
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'အတူသွားသူ ထည့်မည်',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
                if (people.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('သူငယ်ချင်း မရှိသေးပါ'),
                  )
                else
                  for (final friend in people)
                    CheckboxListTile(
                      value: chosen.contains(friend.peer.displayName),
                      title: Text(friend.peer.displayName),
                      onChanged: (value) {
                        setSheet(() {
                          if (value == true) {
                            chosen.add(friend.peer.displayName);
                          } else {
                            chosen.remove(friend.peer.displayName);
                          }
                        });
                      },
                    ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: _accent),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('ပြီးပါပြီ'),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (!mounted || source == null) return;
    setState(() => source = source!.copyWith(tagged: chosen.toList()));
  }

  Future<void> _addMoment() async {
    final current = source;
    if (current == null || current.moments.length >= 10) return;
    try {
      final photo = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 70,
      );
      if (photo == null || !mounted) return;
      setState(() {
        source = current.copyWith(
          moments: [
            ...current.moments,
            TripVideoMoment(uri: photo.path, progress: 0.92),
          ],
        );
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ဓာတ်ပုံကို မဖွင့်နိုင်ပါ')),
      );
    }
  }

  Future<void> _create() async {
    final current = source;
    if (current == null || !current.canPlay) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('လမ်းကြောင်း ရှိသော ခရီးစဉ် ရွေးပါ။')),
      );
      return;
    }
    final posted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TripVideoPage(
          source: current,
          landscape: orientation != 'Vertical',
        ),
      ),
    );
    if (posted == true && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final trip = source;
    final started = trip == null
        ? null
        : (trip.log?.track.isEmpty ?? true
              ? trip.when
              : trip.log!.track.first.at);
    final finished = trip?.log?.track.isEmpty ?? true
        ? trip?.when
        : trip!.log!.track.last.at;
    final speed = trip?.log == null ? 0.0 : maxSpeedKmh(trip!.log!.track);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: Text(
          context.l10n.tripReplayTitle,
          style: TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
              ),
              onPressed: _loading ? null : _create,
              child: const Text('ဖန်တီးမည်'),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : trip == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'လမ်းကြောင်း ရှိသော ခရီးစဉ် မရှိသေးပါ။ ခရီးထွက်ပြီးမှ ဗီဒီယို ဖန်တီးပါ။',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                        child: Text(
                          dayPartTitle(trip.when),
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (trip.log != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                          child: TripVideoJobCard(
                            serverTripId: trip.log!.serverTripId,
                            localTripId: trip.log!.id,
                            title: trip.title,
                          ),
                        ),
                      const Divider(height: 1),
                      _SettingRow(
                        title: 'ခရီးအမျိုးအစား',
                        value: trip.mode.label,
                        onTap: _pickTrip,
                      ),
                      _SettingRow(
                        title: 'ခရီးစဉ်',
                        value: trip.title,
                        onTap: _pickTrip,
                      ),
                      _SettingRow(
                        title: 'ဗီဒီယို အနေအထား',
                        value: orientation == 'Vertical'
                            ? 'ဒေါင်လိုက်'
                            : 'အလျားလိုက်',
                        onTap: _pickOrientation,
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'အတူသွားသူ',
                                    style: TextStyle(fontSize: 16),
                                  ),
                                  Text(
                                    trip.tagged.isEmpty
                                        ? 'ခရီးအတူသွားသူ ထည့်မည်'
                                        : trip.tagged.join(', '),
                                    style: const TextStyle(
                                      color: Color(0xFF6B7280),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _accent,
                                side: const BorderSide(color: _accent),
                                shape: const StadiumBorder(),
                              ),
                              onPressed: _tagPeople,
                              child: const Text('ထည့်မည်'),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
                        child: _RouteTimeline(
                          started: started == null
                              ? 'စတင်'
                              : 'စတင်ချိန် ${clockAmPm(started)}',
                          finished: finished == null
                              ? 'ပြီးဆုံး'
                              : 'ပြီးဆုံးချိန် ${clockAmPm(finished)}',
                          speed: '${speed.toStringAsFixed(0)} km/h',
                          included: includeSpeed,
                          onToggle: () =>
                              setState(() => includeSpeed = !includeSpeed),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 12, 8, 16),
                        child: Row(
                          children: [
                            _Stat(
                              label: 'ကြာချိန်',
                              value: TripLog.formatClock(
                                Duration(seconds: trip.durationSec),
                              ),
                            ),
                            _Stat(
                              label: 'အကွာအဝေး',
                              value: TripLog.formatKm(trip.distanceMeters),
                            ),
                            _Stat(
                              label: 'အမြင့်',
                              value: '${trip.elevationM.round()} m',
                            ),
                          ],
                        ),
                      ),
                      if (trip.photos.isNotEmpty)
                        SizedBox(
                          height: 72,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: trip.photos.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, index) {
                              final uri = trip.photos[index];
                              return ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: uri.startsWith('http')
                                    ? Image.network(
                                        uri,
                                        width: 72,
                                        height: 72,
                                        fit: BoxFit.cover,
                                      )
                                    : Image.file(
                                        File(uri),
                                        width: 72,
                                        height: 72,
                                        fit: BoxFit.cover,
                                      ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.photo_camera_outlined,
                        color: Color(0xFF6B7280),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${trip.photos.length}/10',
                        style: const TextStyle(color: Color(0xFF6B7280)),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: trip.photos.length >= 10 ? null : _addMoment,
                        child: const Text(
                          'အမှတ်တရ ထည့်မည် +',
                          style: TextStyle(color: _accent, fontSize: 16),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.title,
    required this.onTap,
    this.value,
  });

  final String title;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(title, style: const TextStyle(fontSize: 16)),
                ),
                if (value != null)
                  Flexible(
                    child: Text(
                      value!,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: 16,
                      ),
                    ),
                  ),
                const Icon(Icons.chevron_right, color: Color(0xFF9CA3AF)),
              ],
            ),
          ),
          const Divider(height: 1),
        ],
      ),
    );
  }
}

class _RouteTimeline extends StatelessWidget {
  const _RouteTimeline({
    required this.started,
    required this.finished,
    required this.speed,
    required this.included,
    required this.onToggle,
  });

  final String started;
  final String finished;
  final String speed;
  final bool included;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _FlagRow(label: started),
        Padding(
          padding: const EdgeInsets.only(left: 18),
          child: Container(width: 3, height: 16, color: Brand.gold),
        ),
        Material(
          elevation: 2,
          shadowColor: Colors.black12,
          borderRadius: BorderRadius.circular(16),
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Brand.gold, width: 2),
                  ),
                  child: const Icon(
                    Icons.rocket_launch,
                    size: 18,
                    color: Brand.gold,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    speed,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onToggle,
                  icon: Icon(
                    included ? Icons.check_circle : Icons.circle_outlined,
                    color: included
                        ? Brand.terracotta
                        : const Color(0xFF9CA3AF),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 18),
          child: Container(width: 3, height: 16, color: Brand.gold),
        ),
        _FlagRow(label: finished),
      ],
    );
  }
}

class _FlagRow extends StatelessWidget {
  const _FlagRow({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Brand.gold, width: 2),
          ),
          child: const Icon(
            Icons.sports_score,
            size: 18,
            color: Brand.gold,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(label, style: const TextStyle(color: Color(0xFF6B7280))),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
