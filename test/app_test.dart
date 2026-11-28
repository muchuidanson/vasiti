import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vasiti/app/app.dart';
import 'package:vasiti/core/config/app_config.dart';

Widget _app(AppConfig config) => ProviderScope(
  overrides: [appConfigProvider.overrideWithValue(config)],
  child: const VasitiApp(),
);

void main() {
  testWidgets('shows the Vasiti welcome screen without Supabase', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const AppConfig(supabaseUrl: '', supabasePublishableKey: '')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Vasiti'), findsOneWidget);
    expect(find.text('Backend not configured'), findsOneWidget);
  });

  testWidgets('reports configured backend when credentials are present', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const AppConfig(
          supabaseUrl: 'https://example.supabase.co',
          supabasePublishableKey: 'sb_publishable_test',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Backend configured'), findsOneWidget);
  });
}
