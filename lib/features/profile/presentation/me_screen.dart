import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/data/auth_repository_provider.dart';
import '../../auth/domain/auth_failure.dart';
import '../../auth/presentation/auth_failure_message.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/profile.dart';
import 'profile_providers.dart';

class MeScreen extends ConsumerWidget {
  const MeScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(authRepositoryProvider).signOut();
    } on AuthFailure catch (failure) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(authFailureMessage(failure))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final email = ref.watch(authStateProvider).value?.email;
    final profile = ref.watch(myProfileProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Me')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.alternate_email),
                  title: const Text('Email'),
                  subtitle: Text(email ?? '—'),
                ),
                _InstitutionTile(profile: profile),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const ListTile(
            leading: Icon(Icons.badge_outlined),
            title: Text('Your profile is coming soon'),
            subtitle: Text('Your student profile and badges will appear here.'),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => _signOut(context, ref),
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
          ),
        ],
      ),
    );
  }
}

class _InstitutionTile extends StatelessWidget {
  const _InstitutionTile({required this.profile});

  final AsyncValue<Profile?> profile;

  @override
  Widget build(BuildContext context) {
    const icon = Icon(Icons.school_outlined);
    return switch (profile) {
      AsyncData(value: final p?) when p.hasVerifiedInstitutionEmail => ListTile(
        leading: icon,
        title: Text('Institutional email · ${p.institutionName}'),
        subtitle: const Text(
          'Confirms access to a university inbox, not student enrolment.',
        ),
      ),
      AsyncData(value: _?) => const ListTile(
        leading: icon,
        title: Text('No institutional email linked'),
        subtitle: Text('Student verification is not available yet.'),
      ),
      AsyncLoading() => const ListTile(
        leading: icon,
        title: Text('Loading profile…'),
      ),
      _ => const ListTile(leading: icon, title: Text('Profile unavailable')),
    };
  }
}
