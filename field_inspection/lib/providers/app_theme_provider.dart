import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/theme/app_theme.dart';

enum AppHandedness { right, left }

final appThemeModeProvider =
    StateNotifierProvider<AppThemeNotifier, AppThemeMode>(
      (ref) => AppThemeNotifier(),
    );

class AppThemeNotifier extends StateNotifier<AppThemeMode> {
  static const _persistKey = 'mobile_app_theme_mode_v1';

  AppThemeNotifier() : super(AppThemeMode.lightDashboard) {
    _hydrate();
  }

  Future<void> toggle() async {
    final next = state == AppThemeMode.lightDashboard
        ? AppThemeMode.darkField
        : AppThemeMode.lightDashboard;
    await setMode(next);
  }

  Future<void> setMode(AppThemeMode mode) async {
    if (state == mode) return;
    state = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_persistKey, mode.name);
    } catch (_) {
      // Non-fatal theme preference persistence failure.
    }
  }

  Future<void> _hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_persistKey);
      if (raw == null || raw.isEmpty) return;
      state = AppThemeMode.values.byName(raw);
    } catch (_) {
      // Ignore corrupted or unavailable persisted theme state.
    }
  }
}

final appHandednessProvider =
    StateNotifierProvider<AppHandednessNotifier, AppHandedness>(
      (ref) => AppHandednessNotifier(),
    );

class AppHandednessNotifier extends StateNotifier<AppHandedness> {
  static const _persistKey = 'mobile_app_handedness_v1';

  AppHandednessNotifier() : super(AppHandedness.right) {
    _hydrate();
  }

  Future<void> toggle() async {
    final next = state == AppHandedness.right
        ? AppHandedness.left
        : AppHandedness.right;
    await setMode(next);
  }

  Future<void> setMode(AppHandedness mode) async {
    if (state == mode) return;
    state = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_persistKey, mode.name);
    } catch (_) {
      // Non-fatal handedness preference persistence failure.
    }
  }

  Future<void> _hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_persistKey);
      if (raw == null || raw.isEmpty) return;
      state = AppHandedness.values.byName(raw);
    } catch (_) {
      // Ignore corrupted or unavailable persisted handedness state.
    }
  }
}
