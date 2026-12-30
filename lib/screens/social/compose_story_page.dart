import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/social/story_video_trim_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/post_media_strip.dart';

class ComposeStoryPage extends StatefulWidget {
  const ComposeStoryPage({super.key});

  @override
  State<ComposeStoryPage> createState() => _ComposeStoryPageState();
}

class _ComposeStoryPageState extends State<ComposeStoryPage>
    with WidgetsBindingObserver {
  final _caption = TextEditingController();
  PostMedia? _media;
  PostVisibility _visibility = PostVisibility.friends;
  bool _busy = false;
  bool _trimming = false;

  // Inline trim state, only for story videos longer than one minute.
  // The original file stays selected; trimming runs on Share, in one go.
  VideoPlayerController? _preview;
  Duration? _videoDuration;
  RangeValues? _trimRange;

  bool get _needsTrim => _preview != null && _trimRange != null;
  Duration get _trimStart =>
      Duration(milliseconds: _trimRange!.start.round());
  Duration get _trimEnd => Duration(milliseconds: _trimRange!.end.round());
  bool _picking = false;
  bool _denied = false;
  bool _permanentlyDenied = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_media == null) _pick();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _caption.dispose();
    _preview?.removeListener(_loopPreviewInRange);
    _preview?.dispose();
    super.dispose();
  }

  void _clearMedia() {
    _preview?.removeListener(_loopPreviewInRange);
    _preview?.dispose();
    setState(() {
      _media = null;
      _preview = null;
      _videoDuration = null;
      _trimRange = null;
    });
  }

  /// Keeps the inline preview looping inside the selected trim range.
  void _loopPreviewInRange() {
    final player = _preview;
    if (player == null || _trimRange == null || !player.value.isInitialized) {
      return;
    }
    final position = player.value.position;
    if (position >= _trimEnd ||
        position < _trimStart - const Duration(milliseconds: 400)) {
      player.seekTo(_trimStart);
      if (!player.value.isPlaying) player.play();
    }
  }

  void _onTrimChanged(RangeValues range) {
    setState(() => _trimRange = range);
    final player = _preview;
    if (player == null) return;
    // Jump the preview to the new start so the user sees the cut point.
    player.seekTo(_trimStart);
    if (!player.value.isPlaying) player.play();
  }

  void _togglePreview() {
    final player = _preview;
    if (player == null) return;
    setState(() {
      if (player.value.isPlaying) {
        player.pause();
      } else {
        if (player.value.position >= _trimEnd) player.seekTo(_trimStart);
        player.play();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (_media != null || _picking || !_permanentlyDenied) return;
    _pick();
  }

  Future<void> _pick() async {
    if (_picking || _busy) return;
    setState(() {
      _picking = true;
      _denied = false;
    });
    try {
      final access = await GalleryAccess.ensure();
      if (!mounted) return;
      if (!access.allowed) {
        setState(() {
          _denied = true;
          _permanentlyDenied = access.permanentlyDenied;
        });
        return;
      }
      final item = await PostMediaStore.pickGalleryMedia();
      if (item == null || !mounted) return;
      if (item.isVideo) {
        final preview = await _openPreview(item.url);
        if (!mounted) {
          await preview?.dispose();
          return;
        }
        final duration = preview?.value.duration;
        if (preview != null &&
            duration != null &&
            duration > maxStoryVideo) {
          // Longer than one minute: stay on this compose screen and show
          // the inline trim controls; Share trims and posts in one go.
          preview.addListener(_loopPreviewInRange);
          setState(() {
            _media = item;
            _preview = preview;
            _videoDuration = duration;
            _trimRange = RangeValues(
              0,
              maxStoryVideo.inMilliseconds.toDouble(),
            );
          });
          await preview.play();
          return;
        }
        await preview?.dispose();
      }
      setState(() => _media = item);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _requestAccess() async {
    if (_permanentlyDenied) {
      await GalleryAccess.openSettings();
      return;
    }
    await _pick();
  }

  Future<VideoPlayerController?> _openPreview(String url) async {
    final path = url.startsWith('file:') ? url.substring(5) : url;
    final player = VideoPlayerController.file(File(path));
    try {
      await player.initialize();
      return player;
    } catch (_) {
      await player.dispose();
      return null;
    }
  }

  Future<void> _submit() async {
    final media = _media;
    if (media == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Story အတွက် ပုံ သို့မဟုတ် ဗီဒီယို ရွေးပါ။')),
      );
      return;
    }
    if (!AppSettings.instance.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Story တင်ရန် အကောင့်ဝင်ပါ။')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      var toPost = media;
      if (_needsTrim) {
        // Trim and post in one go, from this same screen.
        setState(() => _trimming = true);
        await _preview?.pause();
        final path = media.url.startsWith('file:')
            ? media.url.substring(5)
            : media.url;
        final trimmed = await VideoTrim.trim(
          inputPath: path,
          start: _trimStart,
          end: _trimEnd,
        );
        if (!mounted) return;
        setState(() => _trimming = false);
        if (trimmed == null) {
          // Keep the original selection and range so the user can
          // adjust and tap Share again to retry.
          setState(() => _busy = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.storyTrimFailed)),
          );
          return;
        }
        toPost = PostMedia(url: 'file:$trimmed', isVideo: true);
      }
      await StoryPublishQueue.instance.enqueue(
        media: toPost,
        caption: _caption.text.trim(),
        visibility: _visibility.apiValue,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _trimming = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_media == null) return _picker();
    return _editor();
  }

  Widget _picker() {
    return Scaffold(
      backgroundColor: const Color(0xFF18191A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF18191A),
        foregroundColor: Colors.white,
        title: Text(context.l10n.createStoryTitle),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: _denied
            ? _permissionDenied()
            : _PickTile(
                color: Brand.terracotta,
                icon: Icons.photo_library_rounded,
                label: 'Gallery မှ ပုံ သို့မဟုတ် ဗီဒီယို ရွေးပါ',
                busy: _picking,
                onTap: _pick,
              ),
      ),
    );
  }

  Widget _permissionDenied() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.photo_library_outlined,
              color: Colors.white70,
              size: 56,
            ),
            const SizedBox(height: 16),
            const Text(
              'Story တင်ရန် gallery ခွင့်ပြုချက် လိုအပ်ပါသည်။ ပုံနှင့် ဗီဒီယို နှစ်မျိုးလုံး ရွေးနိုင်ပါတယ်။',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 16, height: 1.4),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _requestAccess,
              style: FilledButton.styleFrom(
                backgroundColor: Brand.terracotta,
                foregroundColor: Colors.white,
              ),
              child: Text(
                _permanentlyDenied ? 'Settings ဖွင့်မည်' : 'ခွင့်ပြုရန်',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _editor() {
    final media = _media!;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (_needsTrim)
              FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: _preview!.value.size.width == 0
                      ? 720
                      : _preview!.value.size.width,
                  height: _preview!.value.size.height == 0
                      ? 1280
                      : _preview!.value.size.height,
                  child: VideoPlayer(_preview!),
                ),
              )
            else
              MediaFill(
                url: media.url,
                isVideo: media.isVideo,
                autoplay: true,
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x99000000),
                    Color(0x00000000),
                    Color(0x00000000),
                    Color(0xCC000000),
                  ],
                  stops: [0, 0.18, 0.62, 1],
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
                    child: Row(
                      children: [
                        IconButton(
                          color: Colors.white,
                          onPressed: _busy ? null : _clearMedia,
                          icon: const Icon(Icons.close),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: _busy
                              ? null
                              : () => setState(() {
                                  _visibility = _visibility ==
                                          PostVisibility.public
                                      ? PostVisibility.friends
                                      : PostVisibility.public;
                                }),
                          icon: Icon(
                            _visibility == PostVisibility.public
                                ? Icons.public
                                : Icons.group,
                            color: Colors.white,
                            size: 18,
                          ),
                          label: Text(
                            _visibility.label,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 4),
                        FilledButton(
                          onPressed: _busy ? null : _submit,
                          style: FilledButton.styleFrom(
                            backgroundColor: Brand.terracotta,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                          ),
                          child: _busy
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    ),
                                    if (_trimming) ...[
                                      const SizedBox(width: 8),
                                      Text(context.l10n.storyTrimming),
                                    ],
                                  ],
                                )
                              : const Text('Share'),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  if (_needsTrim)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                      child: ValueListenableBuilder<VideoPlayerValue>(
                        valueListenable: _preview!,
                        builder: (context, value, _) => StoryTrimPanel(
                          duration: _videoDuration!,
                          range: _trimRange!,
                          onChanged: _onTrimChanged,
                          isPlaying: value.isPlaying,
                          onTogglePlay: _togglePreview,
                          enabled: !_busy,
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                    child: TextField(
                      controller: _caption,
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                      maxLines: 3,
                      minLines: 1,
                      decoration: InputDecoration(
                        hintText: 'စာတို ရေးပါ…',
                        hintStyle: const TextStyle(color: Colors.white70),
                        filled: true,
                        fillColor: const Color(0x66000000),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickTile extends StatelessWidget {
  const _PickTile({
    required this.color,
    required this.icon,
    required this.label,
    required this.onTap,
    this.busy = false,
  });

  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: busy ? null : onTap,
        borderRadius: BorderRadius.circular(16),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy)
                const SizedBox(
                  width: 48,
                  height: 48,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 3,
                  ),
                )
              else
                Icon(icon, color: Colors.white, size: 56),
              const SizedBox(height: 12),
              Text(
                busy ? 'Gallery ဖွင့်နေသည်…' : label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

