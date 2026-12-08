import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tinggal_klik_mitra/core/theme/app_theme.dart';
import 'package:tinggal_klik_mitra/core/widgets/app_bottom_nav.dart';
import 'package:tinggal_klik_mitra/presentation/features/owner/owner_dashboard_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sizes = <Size>[Size(320, 640), Size(393, 873), Size(600, 960)];
  const scales = <double>[1, 1.3];

  for (final size in sizes) {
    for (final scale in scales) {
      testWidgets(
          'dashboard tidak overflow pada ${size.width}x${size.height}, skala $scale',
          (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: Scaffold(
                  body: const OwnerDashboardScreen(),
                  bottomNavigationBar: AppBottomNav(
                    type: AppBottomNavType.owner,
                    selectedIndex: 0,
                    onDestinationSelected: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Tagihan'), findsOneWidget);

        final scrollable = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text('Jatuh tempo terdekat'),
          240,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('Jatuh tempo terdekat'), findsOneWidget);
        expect(tester.takeException(), isNull);
        for (var step = 0; step < 5; step++) {
          await tester.drag(scrollable, const Offset(0, -480));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        for (var step = 0; step < 5; step++) {
          await tester.drag(scrollable, const Offset(0, 480));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      });
    }
  }
}
