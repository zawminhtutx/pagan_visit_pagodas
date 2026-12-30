import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Downloads a rendered trip-blog MP4 so it can be shared to other
/// social apps as an actual video file (Facebook/TikTok/etc. via the
/// system share sheet), not as a link.
///
/// The download is streamed to a `.part` file first and only renamed
/// to the final `.mp4` once complete, so a dropped connection can
/// never hand another app a truncated video. The whole file is never
/// held in memory (Premium renders can be large).
class BlogVideoShare {
  BlogVideoShare._();

  /// Safe file name for the share sheet: ASCII title slug when the
  /// title has one, otherwise a stable TravelNote name. Always `.mp4`
  /// so receiving apps recognise it as a video.
  static String fileName({required String title, required String jobId}) {
    final slug = title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final id = jobId.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '');
    final base = slug.isEmpty ? 'travelnote-blog-video' : slug;
    final suffix = id.isEmpty ? '' : '-$id';
    return '$base$suffix.mp4';
  }

  /// Downloads [url] into the temp directory (or [directory] in
  /// tests) and returns the finished MP4 file. Throws on a non-200
  /// response, an empty body, or a body that is not an MP4, and
  /// removes the partial file in every failure case.
  static Future<File> download({
    required String url,
    required String title,
    required String jobId,
    http.Client? client,
    Directory? directory,
  }) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) {
      throw const FormatException('video url is not valid');
    }
    final dir = directory ?? await getTemporaryDirectory();
    final file = File('${dir.path}/${fileName(title: title, jobId: jobId)}');
    final part = File('${file.path}.part');
    final ownClient = client == null;
    final httpClient = client ?? http.Client();
    IOSink? sink;
    try {
      final response = await httpClient
          .send(http.Request('GET', uri))
          .timeout(const Duration(minutes: 5));
      if (response.statusCode != 200) {
        throw HttpException(
          'video download failed (${response.statusCode})',
          uri: uri,
        );
      }
      sink = part.openWrite();
      var bytes = 0;
      final header = <int>[];
      await for (final chunk in response.stream.timeout(
        const Duration(minutes: 5),
      )) {
        bytes += chunk.length;
        if (header.length < 12) {
          header.addAll(chunk.take(12 - header.length));
        }
        sink.add(chunk);
      }
      await sink.flush();
      await sink.close();
      sink = null;
      if (bytes == 0) {
        throw const FormatException('video download was empty');
      }
      // MP4/MOV files carry an `ftyp` box at bytes 4-8; an HTML
      // error page saved as .mp4 would fail in the receiving app.
      if (header.length >= 8 &&
          String.fromCharCodes(header.sublist(4, 8)) != 'ftyp') {
        throw const FormatException('downloaded file is not an MP4 video');
      }
      if (await file.exists()) await file.delete();
      return await part.rename(file.path);
    } catch (_) {
      try {
        await sink?.close();
      } catch (_) {}
      try {
        if (await part.exists()) await part.delete();
      } catch (_) {}
      rethrow;
    } finally {
      if (ownClient) httpClient.close();
    }
  }
}
