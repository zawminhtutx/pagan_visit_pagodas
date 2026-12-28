import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/services/story_publish.dart';

void main() {
  test('legacy job without createdAt is stale (dropped on restore)', () {
    // Jobs persisted before createdAt existed are the stuck-upload
    // case: defaulting them to "now" reset their age every launch,
    // so stale cleanup never dropped them.
    final job = StoryPublishJob.fromJson({
      'id': 'story-1',
      'filePath': '/tmp/story.jpg',
      'isVideo': false,
      'caption': '',
      'visibility': 'FRIENDS',
      'status': 'uploading',
    });
    expect(job.isStale, isTrue);
  });

  test('fresh job with createdAt is not stale', () {
    final job = StoryPublishJob.fromJson({
      'id': 'story-2',
      'filePath': '/tmp/story.jpg',
      'isVideo': false,
      'caption': '',
      'visibility': 'FRIENDS',
      'status': 'queued',
      'createdAt': DateTime.now().toIso8601String(),
    });
    expect(job.isStale, isFalse);
  });
}
