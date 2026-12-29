/// One emoji reaction per user per post: tapping the same emoji again
/// removes it (unlike), tapping a different emoji replaces it and the
/// count stays the same. A plain like is the 👍 reaction.
const reactionEmojis = ['👍', '❤️', '😆', '😮', '😢'];
const defaultReaction = '👍';

/// The emoji actually shown for a post. Older/server rows may be
/// liked with an empty reaction — that is a plain 👍 like, so tapping
/// 👍 on it must unlike, not "change" to 👍.
String effectiveReaction({required bool liked, required String reaction}) =>
    !liked ? '' : (reaction.isEmpty ? defaultReaction : reaction);

typedef ReactionState = ({bool liked, String reaction, int likeCount});

/// Next state after tapping [tapped] (null = main like button, which
/// toggles the current emoji, or 👍 when there is none yet).
ReactionState nextReactionState({
  required bool liked,
  required String reaction,
  required int likeCount,
  String? tapped,
}) {
  final current = effectiveReaction(liked: liked, reaction: reaction);
  final wanted = tapped ?? (current.isEmpty ? defaultReaction : current);
  if (current == wanted) {
    // Same emoji again: unlike.
    return (
      liked: false,
      reaction: '',
      likeCount: (likeCount - 1).clamp(0, 999999),
    );
  }
  if (current.isEmpty) {
    return (liked: true, reaction: wanted, likeCount: likeCount + 1);
  }
  // Different emoji: replace, count unchanged.
  return (liked: true, reaction: wanted, likeCount: likeCount);
}
