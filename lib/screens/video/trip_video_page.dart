import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/video/video_share_page.dart';
import 'package:bagan_pilgrimage/widgets/trip_flyover.dart';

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

  Future<void> _share() async {
    final posted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => VideoSharePage(source: widget.source),
      ),
    );
    if (posted == true && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          TripFlyover(
            source: widget.source,
            onFinished: _share,
          ),
          SafeArea(
            child: Stack(
              children: [
                Positioned(
                  top: 4,
                  left: 4,
                  child: IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ),
                Positioned(
                  top: 4,
                  right: 8,
                  child: TextButton(
                    onPressed: _share,
                    child: const Text(
                      'Next',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  bottom: 8,
                  child: Text(
                    '${widget.source.authorName} · ${dayPartTitle(widget.source.when)}',
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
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
