import 'package:flutter/material.dart';

import 'app_info.dart';
import 'app_settings.dart';
import 'remote_home.dart';
import 'design/app_palette.dart';

export 'design/app_palette.dart';

class PadukaRezzApp extends StatelessWidget {
  const PadukaRezzApp({super.key, this.startupError});

  final String? startupError;

  @override
  Widget build(BuildContext context) {
    final settings = AppSettingsStore.instance;
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) {
        return MaterialApp(
          title: appName,
          debugShowCheckedModeBanner: false,
          theme: _buildTheme(Brightness.light, settings.accentColor),
          darkTheme: _buildTheme(Brightness.dark, settings.accentColor),
          themeMode: settings.themeMode,
          home: startupError == null
              ? const RemoteHome()
              : _StartupErrorScreen(message: startupError!),
        );
      },
    );
  }

  ThemeData _buildTheme(Brightness brightness, Color seedColor) {
    final isDark = brightness == Brightness.dark;
    final background = isDark
        ? const Color(0xFF080B12)
        : const Color(0xFFF4F7FB);
    final surface = isDark ? const Color(0xFF111827) : Colors.white;
    final softSurface = isDark
        ? const Color(0xFF172235)
        : const Color(0xFFEDF2F8);
    final foreground = isDark
        ? const Color(0xFFF5F7FB)
        : const Color(0xFF172033);
    final muted = isDark
        ? const Color(0xFFB7C1D0)
        : const Color(0xFF59677B);
    final scheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: brightness,
      surface: surface,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      cardColor: surface,
      dividerColor: isDark ? Colors.white12 : const Color(0xFFDDE4ED),
      splashFactory: InkSparkle.splashFactory,
      textTheme: ThemeData(brightness: brightness).textTheme.apply(
        bodyColor: foreground,
        displayColor: foreground,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: foreground,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark
            ? const Color(0xFF0E1522)
            : Colors.white,
        indicatorColor: seedColor.withValues(alpha: 0.16),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            color: selected ? seedColor : muted,
            fontSize: 10,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          );
        }),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        modalBackgroundColor: surface,
        showDragHandle: true,
        dragHandleColor: isDark ? Colors.white24 : const Color(0xFFB8C2D0),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark
            ? const Color(0xFF243044)
            : const Color(0xFF26364D),
        contentTextStyle: const TextStyle(color: Colors.white),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: softSurface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: isDark ? Colors.white10 : const Color(0xFFDDE4ED),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: seedColor, width: 1.4),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: seedColor,
          foregroundColor: isDark
              ? const Color(0xFF061516)
              : const Color(0xFFFFFFFF),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: foreground,
          side: BorderSide(
            color: isDark ? Colors.white12 : const Color(0xFFDDE4ED),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return seedColor;
          return isDark ? Colors.white70 : const Color(0xFF8995A7);
        }),
      ),
    );
  }
}

class _StartupErrorScreen extends StatelessWidget {
  const _StartupErrorScreen({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  color: colorScheme.error,
                  size: 48,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Inisialisasi aplikasi gagal',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 8),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 18),
                const Text(
                  'Tutup lalu buka kembali aplikasi. Jika masalah berulang, perbarui aplikasi dan pastikan Android TV Remote Service aktif di TV.',
                  textAlign: TextAlign.center,
                  style: TextStyle(height: 1.4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
