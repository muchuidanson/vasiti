/// The signed-in user's row in `public.profiles`.
class Profile {
  const Profile({
    required this.id,
    this.displayName,
    this.institutionName,
    this.institutionEmailVerifiedAt,
  });

  final String id;
  final String? displayName;
  final String? institutionName;

  /// Set server-side when the confirmed email matches a configured
  /// institution domain. Proves inbox access, not student enrolment.
  final DateTime? institutionEmailVerifiedAt;

  bool get hasVerifiedInstitutionEmail =>
      institutionEmailVerifiedAt != null && institutionName != null;
}
