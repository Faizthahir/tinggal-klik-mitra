import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tinggal_klik_mitra/core/theme/app_theme.dart';
import 'package:tinggal_klik_mitra/core/widgets/widget_gallery_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sizes = <Size>[
    Size(320, 640),
    Size(360, 800),
    Size(393, 873),
    Size(412, 915),
    Size(600, 960),
  ];
  const scales = <double>[1.0, 1.3];

  for (final size in sizes) {
    for (final scale in scales) {
      testWidgets(
          'gallery tidak overflow pada ${size.width}x${size.height}, skala $scale',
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
                child: const WidgetGalleryPage(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final scrollable = find.byType(Scrollable).first;
        for (var step = 0; step < 8; step++) {
          await tester.drag(scrollable, const Offset(0, -560));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        for (var step = 0; step < 8; step++) {
          await tester.drag(scrollable, const Offset(0, 560));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      });
    }
  }
}
