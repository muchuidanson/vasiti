import '../domain/comment_rules.dart';
import '../domain/post_failure.dart';
import '../domain/post_rules.dart';

String postFailureMessage(PostFailure failure) => switch (failure.type) {
  PostFailureType.empty => 'Write something or add a photo or video.',
  PostFailureType.tooLong =>
    'Posts can be up to ${PostRules.maxBodyLength} characters.',
  PostFailureType.tooManyMedia =>
    'You can attach up to ${PostRules.maxAttachments} files.',
  PostFailureType.mediaTooLarge =>
    'A file is too large. Images up to 10 MB, videos up to 50 MB.',
  PostFailureType.invalidMedia =>
    "One of the files isn't a supported photo or video.",
  PostFailureType.uploadFailed =>
    "Couldn't upload your media. Please try again.",
  PostFailureType.commentEmpty => 'Write something first.',
  PostFailureType.commentTooLong =>
    'Comments can be up to ${CommentRules.maxBodyLength} characters.',
  PostFailureType.postNotFound => 'This post is no longer available.',
  PostFailureType.commentNotFound => 'This comment has been deleted.',
  PostFailureType.invalidReply => 'You can only reply to top-level comments.',
  PostFailureType.notCommentAuthor => 'You can only delete your own comments.',
  PostFailureType.network =>
    "Can't reach the server. Check your connection and try again.",
  PostFailureType.notAuthenticated =>
    'Your session has ended. Please sign in again.',
  PostFailureType.notConfigured =>
    "Posts are unavailable because the app isn't connected to a backend.",
  PostFailureType.unknown => 'Something went wrong. Please try again.',
};
