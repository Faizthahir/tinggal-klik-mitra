import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../domain/providers/auth_provider.dart';
import 'theme/app_theme_mode.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class TinggalKlikApp extends StatefulWidget {
  const TinggalKlikApp({super.key});

  @override
  State<TinggalKlikApp> createState() => _TinggalKlikAppState();
}

class _TinggalKlikAppState extends State<TinggalKlikApp> {
  late final router = createRouter(context.read<AuthProvider>());

  @override
  void dispose() {
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: appThemeMode,
      builder: (context, mode, _) => MaterialApp.router(
        title: 'Tinggal Klik Mitra',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: mode,
        routerConfig: router,
      ),
    );
  }
}
