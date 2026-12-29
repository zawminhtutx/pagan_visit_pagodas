import 'package:bagan_pilgrimage/models/reaction.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('same emoji again unlikes', () {
    final next = nextReactionState(
      liked: true,
      reaction: '❤️',
      likeCount: 3,
      tapped: '❤️',
    );
    expect(next.liked, isFalse);
    expect(next.reaction, '');
    expect(next.likeCount, 2);
  });

  test('liked with empty reaction is a plain like: 👍 tap unlikes', () {
    final next = nextReactionState(
      liked: true,
      reaction: '',
      likeCount: 1,
      tapped: '👍',
    );
    expect(next.liked, isFalse);
    expect(next.likeCount, 0);
  });

  test('different emoji replaces, count unchanged', () {
    final next = nextReactionState(
      liked: true,
      reaction: '👍',
      likeCount: 3,
      tapped: '😆',
    );
    expect(next.liked, isTrue);
    expect(next.reaction, '😆');
    expect(next.likeCount, 3);
  });

  test('first tap adds one reaction', () {
    final next = nextReactionState(
      liked: false,
      reaction: '',
      likeCount: 0,
      tapped: '😮',
    );
    expect(next.liked, isTrue);
    expect(next.reaction, '😮');
    expect(next.likeCount, 1);
  });

  test('main like button toggles the current emoji', () {
    final off = nextReactionState(liked: true, reaction: '😢', likeCount: 2);
    expect(off.liked, isFalse);
    expect(off.likeCount, 1);
    final on = nextReactionState(liked: false, reaction: '', likeCount: 2);
    expect(on.liked, isTrue);
    expect(on.reaction, '👍');
    expect(on.likeCount, 3);
  });
}
