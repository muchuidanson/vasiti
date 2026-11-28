import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';
import '../domain/engagement_repository.dart';
import '../domain/media_picker.dart';
import '../domain/posts_repository.dart';
import 'image_picker_media_picker.dart';
import 'supabase_engagement_repository.dart';
import 'supabase_posts_repository.dart';
import 'unconfigured_engagement_repository.dart';
import 'unconfigured_posts_repository.dart';

final postsRepositoryProvider = Provider<PostsRepository>((ref) {
  if (!ref.watch(appConfigProvider).isSupabaseConfigured) {
    return const UnconfiguredPostsRepository();
  }
  return SupabasePostsRepository(Supabase.instance.client);
});

final engagementRepositoryProvider = Provider<EngagementRepository>((ref) {
  if (!ref.watch(appConfigProvider).isSupabaseConfigured) {
    return const UnconfiguredEngagementRepository();
  }
  return SupabaseEngagementRepository(Supabase.instance.client);
});

final mediaPickerProvider = Provider<MediaPicker>(
  (ref) => ImagePickerMediaPicker(),
);
