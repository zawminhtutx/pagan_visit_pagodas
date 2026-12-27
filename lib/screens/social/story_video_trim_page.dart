import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/services/video_trim.dart';

const _maxStory = Duration(seconds: 60);

class StoryVideoTrimPage extends StatefulWidget {
  const StoryVideoTrimPage({super.key, required this.source});

  final PostMedia source;

  @override
  State<StoryVideoTrimPage> createState() => _StoryVideoTrimPageState();
}

class _StoryVideoTrimPageState extends State<StoryVideoTrimPage> {
  VideoPlayerController? _player;
  Duration _duration = Duration.zero;
  RangeValues _range = const RangeValues(0, 60);
  bool _busy = false;
  String? _error;

  String get _path {
    final url = widget.source.url;
    return url.startsWith('file:') ? url.substring(5) : url;
  }

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final player = VideoPlayerController.file(File(_path));
    try {
      await player.initialize();
    } catch (_) {
      if (mounted) setState(() => _error = 'ဗီဒီယို ဖွင့်မရပါ။');
      await player.dispose();
      return;
    }
    if (!mounted) {
      await player.dispose();
      return;
    }
    final duration = player.value.duration;
    final end = duration.inMilliseconds < _maxStory.inMilliseconds
        ? duration.inMilliseconds.toDouble()
        : _maxStory.inMilliseconds.toDouble();
    setState(() {
      _player = player;
      _duration = duration;
      _range = RangeValues(0, end);
    });
    await player.play();
  }

  Duration get _start => Duration(milliseconds: _range.start.round());
  Duration get _end => Duration(milliseconds: _range.end.round());

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final trimmed = await VideoTrim.trim(
      inputPath: _path,
      start: _start,
      end: _end,
    );
    if (!mounted) return;
    if (trimmed == null) {
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ဗီဒီယို ဖြတ်မရပါ။ ၁ မိနစ်အတွင်း ပြန်ရွေးပါ။'),
        ),
      );
      return;
    }
    Navigator.of(context).pop(
      PostMedia(url: 'file:$trimmed', isVideo: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final player = _player;
    final maxMs = _duration.inMilliseconds.toDouble().clamp(1000, 1e9).toDouble();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: const Text('ဗီဒီယို ဖြတ်မည်'),
          actions: [
            TextButton(
              onPressed: player == null || _busy ? null : _save,
              child: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('ပြီးပြီ', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
        body: _error != null
            ? Center(
                child: Text(_error!, style: const TextStyle(color: Colors.white)),
              )
            : player == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: player.value.aspectRatio == 0
                            ? 9 / 16
                            : player.value.aspectRatio,
                        child: VideoPlayer(player),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                    child: Column(
                      children: [
                        Text(
                          '${_format(_start)} – ${_format(_end)}  •  ၁ မိနစ်အတွင်း ရွေးပါ',
                          style: const TextStyle(color: Colors.white70),
                        ),
                        RangeSlider(
                          min: 0,
                          max: maxMs,
                          values: RangeValues(
                            _range.start.clamp(0, maxMs),
                            _range.end.clamp(0, maxMs),
                          ),
                          onChanged: (value) {
                            var start = value.start;
                            var end = value.end;
                            if (end - start > _maxStory.inMilliseconds) {
                              if (value.start != _range.start) {
                                start = end - _maxStory.inMilliseconds;
                              } else {
                                end = start + _maxStory.inMilliseconds;
                              }
                            }
                            if (end - start < 1000) {
                              end = (start + 1000).clamp(0, maxMs);
                            }
                            setState(() => _range = RangeValues(start, end));
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  String _format(Duration value) {
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
