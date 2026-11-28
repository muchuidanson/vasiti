enum PostFailureType {
  empty,
  tooLong,
  tooManyMedia,
  mediaTooLarge,
  invalidMedia,
  uploadFailed,
  commentEmpty,
  commentTooLong,
  postNotFound,
  commentNotFound,
  invalidReply,
  notCommentAuthor,
  network,
  notAuthenticated,
  notConfigured,
  unknown,
}

class PostFailure implements Exception {
  const PostFailure(this.type, {this.debugMessage});

  final PostFailureType type;
  final String? debugMessage;

  @override
  String toString() => 'PostFailure($type, $debugMessage)';
}
