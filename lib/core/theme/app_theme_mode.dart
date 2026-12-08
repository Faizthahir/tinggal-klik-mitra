import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

final appThemeMode = ValueNotifier<ThemeMode>(ThemeMode.light);

const _themePreferenceKey = 'mitra_theme_mode';

Future<void> loadAppThemeMode() async {
  final preferences = await SharedPreferences.getInstance();
  appThemeMode.value = preferences.getString(_themePreferenceKey) == 'dark'
      ? ThemeMode.dark
      : ThemeMode.light;
}

Future<void> setAppThemeMode(ThemeMode mode) async {
  appThemeMode.value = mode;
  final preferences = await SharedPreferences.getInstance();
  await preferences.setString(
    _themePreferenceKey,
    mode == ThemeMode.dark ? 'dark' : 'light',
  );
}
