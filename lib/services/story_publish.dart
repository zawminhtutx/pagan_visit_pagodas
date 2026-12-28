import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/journey_sync.dart';

enum StoryPublishStatus { queued, uploading, failed, done }

class StoryPublishJob {
  StoryPublishJob({
    required this.id,
    required this.filePath,
    required this.isVideo,
    required this.caption,
    required this.visibility,
    this.status = StoryPublishStatus.queued,
    this.error,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  final String filePath;
  final bool isVideo;
  final String caption;
  final String visibility;
  StoryPublishStatus status;
  String? error;
  final DateTime createdAt;

  /// Stories live 24h; an upload still pending after that is stale.
  bool get isStale =>
      DateTime.now().difference(createdAt) > const Duration(hours: 24);

  bool get isActive =>
      status == StoryPublishStatus.queued ||
      status == StoryPublishStatus.uploading;

  Map<String, dynamic> toJson() => {
    'id': id,
    'filePath': filePath,
    'isVideo': isVideo,
    'caption': caption,
    'visibility': visibility,
    'status': status.name,
    'error': error,
    'createdAt': createdAt.toIso8601String(),
  };

  factory StoryPublishJob.fromJson(Map<String, dynamic> json) =>
      StoryPublishJob(
        id: json['id']?.toString() ?? '',
        filePath: json['filePath']?.toString() ?? '',
        isVideo: json['isVideo'] == true,
        caption: json['caption']?.toString() ?? '',
        visibility: json['visibility']?.toString() ?? 'FRIENDS',
        status: StoryPublishStatus.values.firstWhere(
          (item) => item.name == json['status']?.toString(),
          orElse: () => StoryPublishStatus.queued,
        ),
        error: json['error']?.toString(),
        // Jobs persisted before createdAt existed (the stuck-upload
        // case) must NOT default to now: that reset their age on
        // every launch, so the stale cleanup never dropped them and
        // the progress banner came back forever. Missing/invalid
        // createdAt = epoch = stale = dropped on restore.
        createdAt:
            DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
      );
}

class StoryPublishQueue extends ChangeNotifier {
  StoryPublishQueue._();
  static final StoryPublishQueue instance = StoryPublishQueue._();

  static const _prefsKey = 'story_publish_queue';

  final List<StoryPublishJob> jobs = [];
  String? lastMessage;
  bool lastFailed = false;
  bool _pumping = false;
  bool _netHooked = false;

  StoryPublishJob? get current {
    for (final job in jobs) {
      if (job.status == StoryPublishStatus.uploading) return job;
    }
    for (final job in jobs) {
      if (job.status == StoryPublishStatus.queued) return job;
    }
    return null;
  }

  List<StoryPublishJob> get failed => [
    for (final job in jobs)
      if (job.status == StoryPublishStatus.failed) job,
  ];

  bool get isBusy => current != null;

  Future<void> restore() async {
    _hookNetwork();
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      jobs
        ..clear()
        ..addAll([
          for (final item in decoded)
            if (item is Map)
              StoryPublishJob.fromJson(Map<String, dynamic>.from(item)),
        ]);
      // Clear stuck progress: drop finished, stale (>24h, the story
      // would already have expired) and missing-file jobs instead of
      // showing an upload banner forever. A fresh interrupted upload
      // is re-queued once.
      final dropped = <StoryPublishJob>[];
      jobs.removeWhere((job) {
        final drop =
            job.status == StoryPublishStatus.done ||
            job.status == StoryPublishStatus.failed ||
            job.isStale ||
            !File(job.filePath).existsSync();
        if (drop) dropped.add(job);
        return drop;
      });
      for (final job in dropped) {
        unawaited(_deleteFile(job.filePath));
      }
      if (dropped.isNotEmpty) {
        lastMessage = null;
        lastFailed = false;
        await _persist();
      }
      for (final job in jobs) {
        if (job.status == StoryPublishStatus.uploading) {
          job.status = StoryPublishStatus.queued;
        }
      }
      notifyListeners();
    } catch (_) {
      return;
    }
    unawaited(pump());
  }

  void _hookNetwork() {
    if (_netHooked) return;
    _netHooked = true;
    var wasOnline = JourneySync.online;
    JourneySync.instance.addListener(() {
      final online = JourneySync.online;
      final recovered = online && !wasOnline;
      wasOnline = online;
      if (!recovered) return;
      _requeueInternetFailures();
      unawaited(pump());
    });
  }

  void _requeueInternetFailures() {
    for (final job in jobs) {
      if (job.status != StoryPublishStatus.failed) continue;
      if (!(job.error ?? '').contains('Internet')) continue;
      job.status = StoryPublishStatus.queued;
      job.error = null;
    }
  }

  Future<void> enqueue({
    required PostMedia media,
    String caption = '',
    String visibility = 'FRIENDS',
  }) async {
    final path = await _copyOutgoing(media);
    jobs.add(
      StoryPublishJob(
        id: 'story-${DateTime.now().microsecondsSinceEpoch}',
        filePath: path,
        isVideo: media.isVideo,
        caption: caption,
        visibility: visibility,
      ),
    );
    lastMessage = 'Story နောက်ကွယ်မှ တင်နေပါသည်။';
    lastFailed = false;
    _hookNetwork();
    await _persist();
    notifyListeners();
    unawaited(pump());
  }

  Future<void> retryFailed() async {
    var changed = false;
    for (final job in jobs) {
      if (job.status != StoryPublishStatus.failed) continue;
      job.status = StoryPublishStatus.queued;
      job.error = null;
      changed = true;
    }
    if (!changed) return;
    lastMessage = 'Story ပြန်တင်နေပါသည်။';
    lastFailed = false;
    await _persist();
    notifyListeners();
    unawaited(pump());
  }

  /// Cancel/dismiss a job so its progress banner clears immediately.
  /// An in-flight request may still finish server-side; the local
  /// job is removed either way and never blocks the queue again.
  Future<void> cancelJob(String id) async {
    final removed = jobs.where((job) => job.id == id).toList();
    if (removed.isEmpty) return;
    jobs.removeWhere((job) => job.id == id);
    for (final job in removed) {
      unawaited(_deleteFile(job.filePath));
    }
    if (jobs.isEmpty) {
      lastMessage = null;
      lastFailed = false;
    }
    await _persist();
    notifyListeners();
  }

  Future<void> clearStuck() async {
    final stuck = [
      for (final job in jobs)
        if (job.isStale || job.status == StoryPublishStatus.failed) job,
    ];
    for (final job in stuck) {
      await cancelJob(job.id);
    }
  }

  Future<void> pump() async {
    if (_pumping) return;
    _pumping = true;
    try {
      while (true) {
        StoryPublishJob? next;
        for (final job in jobs) {
          if (job.status == StoryPublishStatus.queued) {
            next = job;
            break;
          }
        }
        if (next == null) break;
        await _upload(next);
      }
    } finally {
      _pumping = false;
    }
  }

  Future<void> _upload(StoryPublishJob job) async {
    job.status = StoryPublishStatus.uploading;
    job.error = null;
    lastMessage = 'Story တင်နေပါသည်…';
    lastFailed = false;
    notifyListeners();
    try {
      if (!File(job.filePath).existsSync()) {
        throw ApiException('Story ဖိုင် မရှိတော့ပါ။ ပြန်ရွေးပါ။');
      }
      await JourneySync.refreshOnline();
      if (!JourneySync.online) {
        throw ApiException('Internet ပြတ်နေလို့ Story မတင်ရသေးပါ။');
      }
      // Hard timeouts: a hung request must fail (retry/cancel in the
      // banner) instead of leaving progress spinning forever.
      final uploaded = await ApiClient.instance
          .uploadStoryMedia(filePath: job.filePath, isVideo: job.isVideo)
          .timeout(const Duration(seconds: 90));
      if (!jobs.any((item) => item.id == job.id)) return; // cancelled
      await ApiClient.instance
          .createStory(
            mediaUrl: uploaded.mediaUrl,
            isVideo: uploaded.isVideo,
            caption: job.caption,
            visibility: job.visibility,
          )
          .timeout(const Duration(seconds: 30));
      job.status = StoryPublishStatus.done;
      lastMessage = 'Story တင်ပြီးပါပြီ။';
      lastFailed = false;
      jobs.removeWhere((item) => item.id == job.id);
      unawaited(_deleteFile(job.filePath));
    } on TimeoutException {
      job.status = StoryPublishStatus.failed;
      job.error = 'Story တင်တာ ကြာလွန်းလို့ ရပ်လိုက်ပါသည်။ ပြန်တင်ပါ။';
      lastMessage = job.error;
      lastFailed = true;
    } catch (error) {
      if (!jobs.any((item) => item.id == job.id)) {
        await _persist();
        notifyListeners();
        return;
      }
      job.status = StoryPublishStatus.failed;
      job.error = _friendly(error);
      lastMessage = job.error;
      lastFailed = true;
    }
    await _persist();
    notifyListeners();
  }

  String _friendly(Object error) {
    final raw = error.toString().replaceFirst('Exception: ', '');
    final lower = raw.toLowerCase();
    if (lower.contains('not found') || lower.contains('404')) {
      return 'Story တင်မရပါ။ ခဏနေမှ ပြန်ကြိုးစားပါ။';
    }
    if (lower.contains('image or video')) {
      return 'Story အတွက် ပုံ သို့မဟုတ် ဗီဒီယို ပြန်ရွေးပါ။';
    }
    if (lower.contains('ချိတ်ဆက်') ||
        lower.contains('socket') ||
        lower.contains('network') ||
        lower.contains('internet') ||
        lower.contains('timed out') ||
        lower.contains('timeout')) {
      return 'Internet ပြတ်နေလို့ Story မတင်ရသေးပါ။';
    }
    return raw;
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final pending = [
      for (final job in jobs)
        if (job.status != StoryPublishStatus.done) job.toJson(),
    ];
    await prefs.setString(_prefsKey, jsonEncode(pending));
  }

  Future<String> _copyOutgoing(PostMedia media) async {
    final directory = await getApplicationDocumentsDirectory();
    final folder = Directory('${directory.path}${Platform.pathSeparator}story_outgoing');
    await folder.create(recursive: true);
    final ext = media.isVideo ? 'mp4' : 'jpg';
    final dest = File(
      '${folder.path}${Platform.pathSeparator}story_${DateTime.now().microsecondsSinceEpoch}.$ext',
    );
    if (media.url.startsWith('file:')) {
      await File(media.url.substring(5)).copy(dest.path);
      return dest.path;
    }
    if (media.url.startsWith('data:')) {
      final comma = media.url.indexOf(',');
      await dest.writeAsBytes(
        base64Decode(media.url.substring(comma + 1)),
        flush: true,
      );
      return dest.path;
    }
    if (File(media.url).existsSync()) {
      await File(media.url).copy(dest.path);
      return dest.path;
    }
    throw ApiException('Story ဖိုင် ဖတ်မရပါ။');
  }

  Future<void> _deleteFile(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}
