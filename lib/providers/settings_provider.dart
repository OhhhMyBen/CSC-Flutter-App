import 'package:flutter/material.dart';

import '../app/theme/app_theme.dart';
import '../services/local_storage_service.dart';

/// User-adjustable app settings (theme) persisted in SharedPreferences.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._storage) {
    _appThemeMode = _parse(_storage.getString(LocalStorageService.themeModeKey));
  }

  final LocalStorageService _storage;
  AppThemeMode _appThemeMode = AppThemeMode.system;

  AppThemeMode get appThemeMode => _appThemeMode;

  ThemeMode get themeMode {
    switch (_appThemeMode) {
      case AppThemeMode.system:
        return ThemeMode.system;
      case AppThemeMode.light:
      case AppThemeMode.sepia:
        return ThemeMode.light;
      case AppThemeMode.dark:
      case AppThemeMode.oled:
      case AppThemeMode.dim:
      case AppThemeMode.highContrast:
        return ThemeMode.dark;
    }
  }

  Future<void> setAppThemeMode(AppThemeMode mode) async {
    if (mode == _appThemeMode) return;
    _appThemeMode = mode;
    notifyListeners();
    await _storage.setString(LocalStorageService.themeModeKey, mode.name);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    switch (mode) {
      case ThemeMode.system:
        await setAppThemeMode(AppThemeMode.system);
      case ThemeMode.light:
        await setAppThemeMode(AppThemeMode.light);
      case ThemeMode.dark:
        await setAppThemeMode(AppThemeMode.dark);
    }
  }

  static AppThemeMode _parse(String? value) {
    for (final mode in AppThemeMode.values) {
      if (mode.name == value) return mode;
    }
    return AppThemeMode.system;
  }
}
