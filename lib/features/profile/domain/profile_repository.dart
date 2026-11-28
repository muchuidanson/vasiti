import 'profile.dart';

abstract interface class ProfileRepository {
  /// Returns null if no profile row is visible for [userId].
  Future<Profile?> fetchProfile(String userId);
}
