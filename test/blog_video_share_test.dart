import 'dart:io';

import 'package:bagan_pilgrimage/services/blog_video_share.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  // Minimal MP4-looking bytes: size + 'ftyp' box.
  final mp4Bytes = <int>[
    0, 0, 0, 24, //
    ...'ftypisom'.codeUnits,
    ...List<int>.filled(64, 7),
  ];

  test('file name is an mp4 slug, with a fallback for Burmese titles', () {
    expect(
      BlogVideoShare.fileName(title: 'Bagan Pagodas!', jobId: 'job1'),
      'bagan-pagodas-job1.mp4',
    );
    expect(
      BlogVideoShare.fileName(title: 'ပုဂံခရီး', jobId: 'job1'),
      'travelnote-blog-video-job1.mp4',
    );
  });

  test('download streams the MP4 to a real .mp4 file', () async {
    final dir = await Directory.systemTemp.createTemp('blog_video_share');
    addTearDown(() => dir.delete(recursive: true));
    final client = MockClient((request) async {
      expect(request.url.toString(), 'https://example.com/video.mp4');
      return http.Response.bytes(mp4Bytes, 200);
    });
    final file = await BlogVideoShare.download(
      url: 'https://example.com/video.mp4',
      title: 'Bagan trip',
      jobId: 'job1',
      client: client,
      directory: dir,
    );
    expect(file.path, endsWith('bagan-trip-job1.mp4'));
    expect(await file.readAsBytes(), mp4Bytes);
    expect(await File('${file.path}.part').exists(), isFalse);
  });

  test('failed download throws and leaves no partial file', () async {
    final dir = await Directory.systemTemp.createTemp('blog_video_share');
    addTearDown(() => dir.delete(recursive: true));
    final client = MockClient(
      (_) async => http.Response('not found', 404),
    );
    await expectLater(
      BlogVideoShare.download(
        url: 'https://example.com/missing.mp4',
        title: 'Bagan trip',
        jobId: 'job1',
        client: client,
        directory: dir,
      ),
      throwsA(isA<HttpException>()),
    );
    expect(await dir.list().toList(), isEmpty);
  });

  test('an HTML error page is not saved as an mp4', () async {
    final dir = await Directory.systemTemp.createTemp('blog_video_share');
    addTearDown(() => dir.delete(recursive: true));
    final client = MockClient(
      (_) async => http.Response('<html>oops</html>', 200),
    );
    await expectLater(
      BlogVideoShare.download(
        url: 'https://example.com/video.mp4',
        title: 'Bagan trip',
        jobId: 'job1',
        client: client,
        directory: dir,
      ),
      throwsA(isA<FormatException>()),
    );
    expect(await dir.list().toList(), isEmpty);
  });
}
