import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'core/widgets/widget_gallery_page.dart';

void main() => runApp(const WidgetGalleryApp());

class WidgetGalleryApp extends StatelessWidget {
  const WidgetGalleryApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const WidgetGalleryPage(),
      );
}
