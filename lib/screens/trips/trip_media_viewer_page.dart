import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/trip_media_store.dart';

class TripMediaViewerPage extends StatefulWidget {
  const TripMediaViewerPage({
    super.key,
    required this.media,
    this.initialIndex = 0,
  });

  final List<TripMedia> media;
  final int initialIndex;

  @override
  State<TripMediaViewerPage> createState() => _TripMediaViewerPageState();
}

class _TripMediaViewerPageState extends State<TripMediaViewerPage> {
  late final PageController _pages = PageController(
    initialPage: widget.initialIndex,
  );
  late int _index = widget.initialIndex;

  TripMedia get _current => widget.media[_index];

  String _coord(TripMedia item) {
    if (!item.hasLocation) return 'တည်နေရာ မရရှိပါ';
    return '${item.latitude!.toStringAsFixed(5)}, ${item.longitude!.toStringAsFixed(5)}';
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${_index + 1} / ${widget.media.length}'),
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pages,
              itemCount: widget.media.length,
              onPageChanged: (index) => setState(() => _index = index),
              itemBuilder: (context, index) {
                final item = widget.media[index];
                return FutureBuilder<File>(
                  future: TripMediaStore.resolve(item.relativePath),
                  builder: (context, snapshot) {
                    final file = snapshot.data;
                    if (file == null) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final hasLocal = file.existsSync();
                    // Server-only moments (another phone / reinstall)
                    // stream from their URL.
                    if (!hasLocal && !item.remoteUrl.startsWith('http')) {
                      return const Center(child: Text('ဖိုင် မတွေ့ပါ'));
                    }
                    if (item.isVideo) {
                      return _VideoView(
                        file: hasLocal ? file : null,
                        remoteUrl: item.remoteUrl,
                      );
                    }
                    return InteractiveViewer(
                      child: hasLocal
                          ? Image.file(file, fit: BoxFit.contain)
                          : Image.network(item.remoteUrl, fit: BoxFit.contain),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _current.caption.trim().isNotEmpty
                        ? _current.caption.trim()
                        : _current.isVideo
                        ? context.l10n.replayVideo
                        : context.l10n.replayPhoto,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_current.capturedAt.hour.toString().padLeft(2, '0')}:${_current.capturedAt.minute.toString().padLeft(2, '0')}  •  ${_coord(_current)}',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VideoView extends StatefulWidget {
  const _VideoView({required this.file, this.remoteUrl = ''});
  final File? file;
  final String remoteUrl;

  @override
  State<_VideoView> createState() => _VideoViewState();
}

class _VideoViewState extends State<_VideoView> {
  late final VideoPlayerController _controller = widget.file != null
      ? VideoPlayerController.file(widget.file!)
      : VideoPlayerController.networkUrl(Uri.parse(widget.remoteUrl));
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _controller.initialize().then((_) {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Center(child: CircularProgressIndicator());
    return GestureDetector(
      onTap: () {
        setState(() {
          _controller.value.isPlaying ? _controller.pause() : _controller.play();
        });
      },
      child: Center(
        child: AspectRatio(
          aspectRatio: _controller.value.aspectRatio == 0
              ? 16 / 9
              : _controller.value.aspectRatio,
          child: Stack(
            alignment: Alignment.center,
            children: [
              VideoPlayer(_controller),
              if (!_controller.value.isPlaying)
                const Icon(Icons.play_circle, size: 64, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}
