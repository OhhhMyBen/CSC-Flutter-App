import 'package:flutter/material.dart';

import '../services/local_storage_service.dart';

/// User-adjustable app settings (theme) persisted in SharedPreferences.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._storage) {
    _themeMode = _parse(_storage.getString(LocalStorageService.themeModeKey));
  }

  final LocalStorageService _storage;
  ThemeMode _themeMode = ThemeMode.system;

  ThemeMode get themeMode => _themeMode;

  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == _themeMode) return;
    _themeMode = mode;
    notifyListeners();
    await _storage.setString(LocalStorageService.themeModeKey, mode.name);
  }

  static ThemeMode _parse(String? value) {
    for (final mode in ThemeMode.values) {
      if (mode.name == value) return mode;
    }
    return ThemeMode.system;
  }
}
