import 'package:flutter/material.dart';

import '../app_settings.dart';

/// Centralized semantic colors shared by the app shell, remote UI and tools.
bool get isDarkPalette => AppSettingsStore.instance.isDark;

Color get ink => isDarkPalette
    ? const Color(0xFF080B12)
    : const Color(0xFFF4F7FB);
Color get panel => isDarkPalette ? const Color(0xFF111827) : Colors.white;
Color get panelSoft => isDarkPalette
    ? const Color(0xFF172235)
    : const Color(0xFFEDF2F8);
Color get accent => AppSettingsStore.instance.accentColor;
Color get accentBlue => const Color(0xFF4A8DFF);
Color get textPrimary => isDarkPalette
    ? const Color(0xFFF5F7FB)
    : const Color(0xFF172033);
Color get textSecondary => isDarkPalette
    ? const Color(0xFFB7C1D0)
    : const Color(0xFF59677B);
Color get textMuted => isDarkPalette
    ? const Color(0xFF8793A5)
    : const Color(0xFF8995A7);
Color get borderSubtle => isDarkPalette
    ? const Color(0x29FFFFFF)
    : const Color(0xFFDDE4ED);
Color get navigationSurface => isDarkPalette
    ? const Color(0xFF0E1522)
    : const Color(0xFFFFFFFF);
