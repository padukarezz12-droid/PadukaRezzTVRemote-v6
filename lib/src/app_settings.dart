import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small, versioned preferences store for app-wide presentation and feedback.
/// Existing remote preferences remain in their original keys for compatibility.
class AppSettingsStore extends ChangeNotifier {
  AppSettingsStore();

  static final AppSettingsStore instance = AppSettingsStore();

  static const String themeModeKey = 'app_theme_mode_v1';
  static const String accentPresetKey = 'app_accent_preset_v1';
  static const String soundFeedbackKey = 'sound_feedback_enabled';
  static const String connectionTimeoutKey = 'connection_timeout_seconds';

  static const int minConnectionTimeoutSeconds = 5;
  static const int maxConnectionTimeoutSeconds = 60;
  static const int defaultConnectionTimeoutSeconds = 20;

  static const List<Color> accentPresets = <Color>[
    Color(0xFF38D6C2), // Teal
    Color(0xFF4A8DFF), // Blue
    Color(0xFF9A7BFF), // Violet
    Color(0xFFFFB454), // Amber
    Color(0xFFFF6F91), // Rose
  ];

  static const List<String> accentPresetNames = <String>[
    'Teal',
    'Blue',
    'Violet',
    'Amber',
    'Rose',
  ];

  ThemeMode _themeMode = ThemeMode.dark;
  int _accentPresetIndex = 0;
  bool _soundFeedbackEnabled = false;
  int _connectionTimeoutSeconds = defaultConnectionTimeoutSeconds;
  String? _persistenceWarning;

  ThemeMode get themeMode => _themeMode;
  int get accentPresetIndex => _accentPresetIndex;
  Color get accentColor => accentPresets[_accentPresetIndex];
  bool get soundFeedbackEnabled => _soundFeedbackEnabled;
  int get connectionTimeoutSeconds => _connectionTimeoutSeconds;
  String? get persistenceWarning => _persistenceWarning;

  bool get isDark {
    switch (_themeMode) {
      case ThemeMode.dark:
        return true;
      case ThemeMode.light:
        return false;
      case ThemeMode.system:
        return PlatformDispatcher.instance.platformBrightness ==
            Brightness.dark;
    }
  }

  Future<void> load() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final storedTheme = preferences.getString(themeModeKey);
      _themeMode = ThemeMode.values.firstWhere(
        (mode) => mode.name == storedTheme,
        orElse: () => ThemeMode.dark,
      );
      _accentPresetIndex = (preferences.getInt(accentPresetKey) ?? 0)
          .clamp(0, accentPresets.length - 1)
          .toInt();
      _soundFeedbackEnabled = preferences.getBool(soundFeedbackKey) ?? false;
      _connectionTimeoutSeconds = _clampTimeout(
        preferences.getInt(connectionTimeoutKey) ??
            defaultConnectionTimeoutSeconds,
      );
      _persistenceWarning = null;
    } catch (_) {
      // Optional presentation settings must never block remote startup.
      _persistenceWarning =
          'Penyimpanan pengaturan tidak tersedia; perubahan hanya berlaku sementara.';
    }
    notifyListeners();
  }

  Future<void> _persist(
    Future<bool> Function(SharedPreferences preferences) write,
  ) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await write(preferences);
      _persistenceWarning = saved
          ? null
          : 'Pengaturan belum berhasil disimpan ke perangkat.';
    } catch (_) {
      _persistenceWarning =
          'Penyimpanan pengaturan gagal; perubahan hanya berlaku sementara.';
    }
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode value) async {
    if (_themeMode == value) return;
    _themeMode = value;
    notifyListeners();
    await _persist((preferences) => preferences.setString(themeModeKey, value.name));
  }

  Future<void> setAccentPreset(int value) async {
    final next = value.clamp(0, accentPresets.length - 1).toInt();
    if (_accentPresetIndex == next) return;
    _accentPresetIndex = next;
    notifyListeners();
    await _persist((preferences) => preferences.setInt(accentPresetKey, next));
  }

  Future<void> setSoundFeedbackEnabled(bool value) async {
    if (_soundFeedbackEnabled == value) return;
    _soundFeedbackEnabled = value;
    notifyListeners();
    await _persist((preferences) => preferences.setBool(soundFeedbackKey, value));
  }

  Future<void> setConnectionTimeoutSeconds(int value) async {
    final next = _clampTimeout(value);
    if (_connectionTimeoutSeconds == next) return;
    _connectionTimeoutSeconds = next;
    notifyListeners();
    await _persist((preferences) => preferences.setInt(connectionTimeoutKey, next));
  }

  static int _clampTimeout(int value) => value
      .clamp(minConnectionTimeoutSeconds, maxConnectionTimeoutSeconds)
      .toInt();
}
