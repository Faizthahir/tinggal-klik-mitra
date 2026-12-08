import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tinggal_klik_mitra/core/router/app_router.dart';
import 'package:tinggal_klik_mitra/data/repositories/mock_auth_repository.dart';
import 'package:tinggal_klik_mitra/data/repositories/property_repository.dart';
import 'package:tinggal_klik_mitra/domain/providers/auth_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('login gate resumes a saved favorite after login', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'onboarding_complete': true});
    final auth = AuthProvider(MockAuthRepository());
    final router = createRouter(auth);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          Provider<PropertyRepository>(create: (_) => DemoPropertyRepository()),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Favorit').first);
    await tester.pumpAndSettle();
    expect(find.text('Masuk dulu untuk melanjutkan'), findsOneWidget);

    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'user@example.test',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'rahasia123');
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pumpAndSettle();

    expect(find.text('Kos berhasil disimpan ke favorit.'), findsOneWidget);
  });
}
