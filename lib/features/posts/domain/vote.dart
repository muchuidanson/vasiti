/// Vote values stored in `post_votes.value`. 0 means no vote.
abstract final class Vote {
  static const up = 1;
  static const down = -1;
  static const none = 0;

  /// The caller's vote after tapping [tapped] while their vote is [current]:
  /// tapping the active vote removes it, otherwise it replaces it.
  static int next(int current, int tapped) => current == tapped ? none : tapped;
}

/// Totals for a post plus the current user's vote.
class VoteTally {
  const VoteTally({
    required this.upvotes,
    required this.downvotes,
    required this.myVote,
  });

  static const none = VoteTally(upvotes: 0, downvotes: 0, myVote: Vote.none);

  final int upvotes;
  final int downvotes;
  final int myVote;

  int get score => upvotes - downvotes;

  /// Expected totals once the current user's vote becomes [vote].
  VoteTally withMyVote(int vote) => VoteTally(
    upvotes: upvotes - (myVote == Vote.up ? 1 : 0) + (vote == Vote.up ? 1 : 0),
    downvotes:
        downvotes - (myVote == Vote.down ? 1 : 0) + (vote == Vote.down ? 1 : 0),
    myVote: vote,
  );

  @override
  bool operator ==(Object other) =>
      other is VoteTally &&
      other.upvotes == upvotes &&
      other.downvotes == downvotes &&
      other.myVote == myVote;

  @override
  int get hashCode => Object.hash(upvotes, downvotes, myVote);

  @override
  String toString() => 'VoteTally(+$upvotes, -$downvotes, mine: $myVote)';
}
