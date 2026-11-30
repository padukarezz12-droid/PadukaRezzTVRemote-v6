import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:paduka_rezz_tv_remote/src/app_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppSettingsStore settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    settings = AppSettingsStore();
  });

  test('uses safe dark defaults', () {
    expect(settings.themeMode, ThemeMode.dark);
    expect(settings.accentPresetIndex, 0);
    expect(settings.soundFeedbackEnabled, isFalse);
    expect(
      settings.connectionTimeoutSeconds,
      AppSettingsStore.defaultConnectionTimeoutSeconds,
    );
  });

  test('persists theme, accent and sound preferences', () async {
    await settings.setThemeMode(ThemeMode.light);
    await settings.setAccentPreset(3);
    await settings.setSoundFeedbackEnabled(true);

    final restored = AppSettingsStore();
    await restored.load();

    expect(restored.themeMode, ThemeMode.light);
    expect(restored.accentPresetIndex, 3);
    expect(restored.soundFeedbackEnabled, isTrue);
  });

  test('connection timeout is clamped to supported bounds', () async {
    await settings.setConnectionTimeoutSeconds(1);
    expect(
      settings.connectionTimeoutSeconds,
      AppSettingsStore.minConnectionTimeoutSeconds,
    );

    await settings.setConnectionTimeoutSeconds(120);
    expect(
      settings.connectionTimeoutSeconds,
      AppSettingsStore.maxConnectionTimeoutSeconds,
    );
  });

  test('invalid stored accent and timeout values are normalized', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      AppSettingsStore.accentPresetKey: 99,
      AppSettingsStore.connectionTimeoutKey: -10,
      AppSettingsStore.themeModeKey: 'unknown',
    });

    final restored = AppSettingsStore();
    await restored.load();

    expect(
      restored.accentPresetIndex,
      AppSettingsStore.accentPresets.length - 1,
    );
    expect(
      restored.connectionTimeoutSeconds,
      AppSettingsStore.minConnectionTimeoutSeconds,
    );
    expect(restored.themeMode, ThemeMode.dark);
  });
}
