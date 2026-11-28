enum PodVisibility { public, private }

enum PodRole {
  owner,
  admin,
  member;

  bool get canManage => this == owner || this == admin;
}

/// A pod as seen by the signed-in user. Never carries user ids.
class Pod {
  const Pod({
    required this.id,
    required this.name,
    required this.visibility,
    required this.memberCount,
    required this.createdAt,
    this.description,
    this.myRole,
    this.hasPendingInvite = false,
    this.isRemoved = false,
    this.lastMessageAt,
  });

  final String id;
  final String name;
  final String? description;
  final PodVisibility visibility;
  final int memberCount;

  /// Null when the signed-in user is not a current member.
  final PodRole? myRole;
  final bool hasPendingInvite;

  /// The signed-in user was removed by an owner or admin.
  final bool isRemoved;
  final DateTime? lastMessageAt;
  final DateTime createdAt;

  bool get isMember => myRole != null;
  bool get canManage => myRole?.canManage ?? false;
  bool get isPrivate => visibility == PodVisibility.private;
}

/// A current member. [id] is the membership handle used for moderation; it is
/// not a user id.
class PodMember {
  const PodMember({
    required this.id,
    required this.role,
    required this.joinedAt,
    this.displayName,
    this.isMe = false,
  });

  final String id;
  final String? displayName;
  final PodRole role;
  final DateTime joinedAt;
  final bool isMe;
}

/// A pending invite addressed to the signed-in user.
class PodInvite {
  const PodInvite({
    required this.id,
    required this.podId,
    required this.podName,
    required this.visibility,
    required this.memberCount,
    required this.createdAt,
    this.podDescription,
    this.invitedByDisplayName,
  });

  final String id;
  final String podId;
  final String podName;
  final String? podDescription;
  final PodVisibility visibility;
  final int memberCount;
  final String? invitedByDisplayName;
  final DateTime createdAt;
}

/// A chat message. Deleted messages keep their place with no body or author.
class PodMessage {
  const PodMessage({
    required this.id,
    required this.createdAt,
    this.body,
    this.authorDisplayName,
    this.isMine = false,
    this.isDeleted = false,
    this.isPending = false,
  });

  final String id;
  final String? body;
  final String? authorDisplayName;
  final bool isMine;
  final bool isDeleted;

  /// Shown locally while sending; not yet confirmed by the server.
  final bool isPending;
  final DateTime createdAt;

  PodMessage deleted() =>
      PodMessage(id: id, createdAt: createdAt, isDeleted: true);
}

/// Keyset position: items strictly older than ([createdAt], [id]).
class PodCursor {
  const PodCursor({required this.createdAt, required this.id});

  final DateTime createdAt;
  final String id;
}
