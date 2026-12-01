import 'package:flutter/material.dart';

import '../app_settings.dart';

/// Semantic color tokens shared by dashboard, remote controls and tools.
/// ThemeMode.system is resolved through AppSettingsStore.isDark.
bool get isDarkPalette => AppSettingsStore.instance.isDark;

Color get ink => isDarkPalette
    ? const Color(0xFF080E19)
    : const Color(0xFFF3F6FB);
Color get panel => isDarkPalette
    ? const Color(0xFF111C2D)
    : const Color(0xFFFFFFFF);
Color get panelSoft => isDarkPalette
    ? const Color(0xFF152338)
    : const Color(0xFFEDF2F8);
Color get accent => AppSettingsStore.instance.accentColor;
Color get accentBlue => const Color(0xFF4A8DFF);
Color get textPrimary => isDarkPalette
    ? const Color(0xFFF2F6FC)
    : const Color(0xFF172338);
Color get textSecondary => isDarkPalette
    ? const Color(0xFFADBAD0)
    : const Color(0xFF5D6B80);
Color get textMuted => isDarkPalette
    ? const Color(0xFF8796AB)
    : const Color(0xFF8995A7);
Color get borderSubtle => isDarkPalette
    ? const Color(0xFF2B3A50)
    : const Color(0xFFDCE4EF);
Color get navigationSurface => isDarkPalette
    ? const Color(0xFF0D1625)
    : const Color(0xFFFFFFFF);
