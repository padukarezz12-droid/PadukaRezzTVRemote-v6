import 'package:flutter/material.dart';

import 'app_info.dart';
import 'app_settings.dart';
import 'design/app_theme.dart';
import 'remote_home.dart';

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
          theme: AppTheme.build(
            brightness: Brightness.light,
            seedColor: settings.accentColor,
          ),
          darkTheme: AppTheme.build(
            brightness: Brightness.dark,
            seedColor: settings.accentColor,
          ),
          themeMode: settings.themeMode,
          home: startupError == null
              ? const RemoteHome()
              : _StartupErrorScreen(message: startupError!),
        );
      },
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
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Icon(
                      Icons.error_outline_rounded,
                      color: colorScheme.error,
                      size: 46,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Inisialisasi aplikasi gagal',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Tutup lalu buka kembali aplikasi. Jika masalah berulang, perbarui aplikasi dan pastikan Android TV Remote Service aktif di TV.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
