import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/profile.dart';
import '../domain/profile_repository.dart';

class SupabaseProfileRepository implements ProfileRepository {
  SupabaseProfileRepository(this._client);

  final SupabaseClient _client;

  static const _columns =
      'id, display_name, institution_email_verified_at, '
      'institution:institutions(name)';

  @override
  Future<Profile?> fetchProfile(String userId) async {
    final row = await _client
        .from('profiles')
        .select(_columns)
        .eq('id', userId)
        .maybeSingle();
    return row == null ? null : profileFromRow(row);
  }
}

Profile profileFromRow(Map<String, dynamic> row) {
  final institution = row['institution'] as Map<String, dynamic>?;
  final verifiedAt = row['institution_email_verified_at'] as String?;
  return Profile(
    id: row['id'] as String,
    displayName: row['display_name'] as String?,
    institutionName: institution?['name'] as String?,
    institutionEmailVerifiedAt: verifiedAt == null
        ? null
        : DateTime.parse(verifiedAt),
  );
}
