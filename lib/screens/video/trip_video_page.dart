import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/video/video_share_page.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/trip_flyover.dart';

/// Trip replay (flyover) screen, styled like the share-replay
/// screen: black background, the route video in a rounded preview
/// card, title underneath, then Replay / Next. Finishing playback
/// no longer jumps straight to share — the user can replay the
/// video as many times as they like, then tap Next (Relive-style
/// create-video -> share).
class TripVideoPage extends StatefulWidget {
  const TripVideoPage({
    super.key,
    required this.source,
    this.landscape = false,
  });

  final TripVideoSource source;
  final bool landscape;

  @override
  State<TripVideoPage> createState() => _TripVideoPageState();
}

class _TripVideoPageState extends State<TripVideoPage> {
  bool _finished = false;
  int _replayKey = 0;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(
      widget.landscape
          ? [
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ]
          : [DeviceOrientation.portraitUp],
    );
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  void _replay() {
    setState(() {
      _finished = false;
      // A fresh flyover restarts from the intro shot.
      _replayKey++;
    });
  }

  Future<void> _share() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => VideoSharePage(source: widget.source),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.source;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      TripFlyover(
                        key: ValueKey(_replayKey),
                        source: source,
                        onFinished: () {
                          if (mounted) setState(() => _finished = true);
                        },
                      ),
                      Positioned(
                        top: 4,
                        left: 4,
                        child: IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close, color: Colors.white),
                        ),
                      ),
                      if (_finished)
                        Center(
                          child: FilledButton.icon(
                            onPressed: _replay,
                            style: FilledButton.styleFrom(
                              backgroundColor: Brand.terracotta,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 14,
                              ),
                            ),
                            icon: const Icon(Icons.replay),
                            label: const Text('Replay'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                dayPartTitle(source.when),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${source.authorName} · '
                '${TripLog.formatKm(source.distanceMeters)} · '
                '${TripLog.formatClock(Duration(seconds: source.durationSec))}',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _replay,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white54),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: const Icon(Icons.replay),
                      label: const Text('Replay'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _share,
                      style: FilledButton.styleFrom(
                        backgroundColor: Brand.terracotta,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: const Icon(Icons.ios_share),
                      label: const Text('Next'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
