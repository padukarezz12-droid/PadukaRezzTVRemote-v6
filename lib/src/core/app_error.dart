import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// High-level grouping of failures shown in System Diagnostics.
enum ErrorCategory {
  network,
  connection,
  authentication,
  pairing,
  permission,
  protocol,
  internal,
}

/// A classified, user-friendly description of a failure.
///
/// [technical] is sanitized (no pairing codes / tokens) and truncated so it is
/// safe to show or copy into a diagnostic report.
class AppError {
  const AppError({
    required this.code,
    required this.category,
    required this.time,
    required this.message,
    required this.causes,
    required this.solution,
    required this.retryable,
    this.technical = '',
  });

  final String code;
  final ErrorCategory category;
  final DateTime time;
  final String message;
  final List<String> causes;
  final String solution;
  final bool retryable;
  final String technical;
}

const String errNetworkUnavailable = 'E-NET-01';
const String errTvUnreachable = 'E-NET-02';
const String errTimeout = 'E-CON-01';
const String errUnexpectedDisconnect = 'E-CON-02';
const String errAuthFailed = 'E-AUTH-01';
const String errPairingFailed = 'E-PAIR-01';
const String errPermissionDenied = 'E-PERM-01';
const String errUnsupportedProtocol = 'E-PROTO-01';
const String errPlatform = 'E-INT-01';
const String errUnknown = 'E-INT-99';

final RegExp _authorizationHeaderPattern = RegExp(
  r'(authorization\s*:\s*)(?:bearer\s+)?[^\r\n]+',
  caseSensitive: false,
);
final RegExp _secretPattern = RegExp(
  r'((?:pairing[ _-]*)?(?:code|pin)|access[ _-]?token|refresh[ _-]?token|token|secret|password|passwd|api[ _-]*key|private[ _-]*key|authorization)\s*[:=]\s*(?:bearer\s+)?[^\s&;,]+',
  caseSensitive: false,
);
final RegExp _bearerPattern = RegExp(
  r'\bBearer\s+[A-Za-z0-9._~+/=-]+',
  caseSensitive: false,
);

/// Removes common credential formats and limits the technical detail length.
/// Never place raw exception text in diagnostics or logs.
String sanitizeTechnical(String input, {int maxLength = 240}) {
  if (maxLength <= 0) return '';
  var out = input
      .replaceAllMapped(_authorizationHeaderPattern, (m) => '${m.group(1)}***')
      .replaceAllMapped(_secretPattern, (m) => '${m.group(1)}=***')
      .replaceAll(_bearerPattern, 'Bearer ***');
  out = out.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (out.length > maxLength) out = '${out.substring(0, maxLength)}…';
  return out;
}

AppError _build(
  String code,
  ErrorCategory category,
  String message,
  List<String> causes,
  String solution,
  bool retryable,
  Object error,
  DateTime? now,
) {
  return AppError(
    code: code,
    category: category,
    time: now ?? DateTime.now(),
    message: message,
    causes: causes,
    solution: solution,
    retryable: retryable,
    technical: sanitizeTechnical(error.toString()),
  );
}

/// Maps any thrown object to a stable [AppError]. Pure function, unit tested.
AppError classifyError(Object error, {DateTime? now}) {
  final text = error.toString().toLowerCase();
  final osText = error is SocketException
      ? '${error.message} ${error.osError?.message ?? ''}'.toLowerCase()
      : '';

  if (error is TimeoutException ||
      text.contains('timed out') ||
      text.contains('timeout')) {
    return _build(
      errTimeout,
      ErrorCategory.connection,
      'Koneksi ke TV melewati batas waktu.',
      const [
        'TV mati atau sedang standby',
        'TV dan HP tidak di jaringan Wi-Fi yang sama',
        'Sinyal Wi-Fi lemah',
      ],
      'Nyalakan TV, pastikan satu Wi-Fi, lalu coba lagi.',
      true,
      error,
      now,
    );
  }
  if (error is HandshakeException ||
      error is TlsException ||
      text.contains('handshake') ||
      text.contains('certificate')) {
    return _build(
      errAuthFailed,
      ErrorCategory.authentication,
      'Autentikasi aman (TLS) dengan TV gagal.',
      const [
        'Sertifikat pairing berubah atau TV di-reset',
        'Sesi pairing lama sudah tidak valid',
      ],
      'Hapus perangkat dari daftar tersimpan lalu pasangkan ulang.',
      true,
      error,
      now,
    );
  }
  if (error is SocketException) {
    if (osText.contains('permission') ||
        osText.contains('not permitted') ||
        osText.contains('denied')) {
      return _build(
        errPermissionDenied,
        ErrorCategory.permission,
        'Android menolak akses jaringan.',
        const [
          'Izin jaringan dicabut',
          'Mode hemat data/pembatasan aplikasi aktif',
        ],
        'Periksa izin dan pembatasan jaringan aplikasi di Pengaturan Android.',
        false,
        error,
        now,
      );
    }
    if (osText.contains('network is unreachable') ||
        osText.contains('no route') ||
        osText.contains('failed host lookup') ||
        osText.contains('network is down')) {
      return _build(
        errNetworkUnavailable,
        ErrorCategory.network,
        'Jaringan tidak tersedia.',
        const [
          'Wi-Fi mati atau terputus',
          'HP tidak terhubung ke jaringan lokal',
        ],
        'Aktifkan Wi-Fi dan sambungkan ke jaringan yang sama dengan TV.',
        true,
        error,
        now,
      );
    }
    return _build(
      errTvUnreachable,
      ErrorCategory.network,
      'TV tidak dapat dijangkau.',
      const [
        'TV mati atau standby',
        'Alamat IP TV berubah',
        'Router memblokir komunikasi antar perangkat (AP isolation)',
      ],
      'Nyalakan TV, jalankan scan ulang, atau periksa pengaturan router.',
      true,
      error,
      now,
    );
  }
  if (text.contains('pair') ||
      text.contains('secret') ||
      text.contains('wrong code')) {
    return _build(
      errPairingFailed,
      ErrorCategory.pairing,
      'Pairing dengan TV gagal.',
      const ['Kode pairing salah atau kedaluwarsa', 'Pairing dibatalkan di TV'],
      'Mulai pairing lagi dan masukkan kode yang tampil di layar TV.',
      true,
      error,
      now,
    );
  }
  if (text.contains('permission')) {
    return _build(
      errPermissionDenied,
      ErrorCategory.permission,
      'Izin yang dibutuhkan belum diberikan.',
      const ['Izin ditolak pengguna'],
      'Berikan izin di Pengaturan Android lalu ulangi.',
      false,
      error,
      now,
    );
  }
  if (text.contains('unsupported') ||
      text.contains('not supported') ||
      text.contains('protocol')) {
    return _build(
      errUnsupportedProtocol,
      ErrorCategory.protocol,
      'Perangkat atau fitur ini tidak didukung.',
      const [
        'Firmware TV tidak mendukung Android TV Remote v2',
        'Fitur tidak tersedia di perangkat ini',
      ],
      'Gunakan TV Android/Google TV yang mendukung Remote v2.',
      false,
      error,
      now,
    );
  }
  if (error is PlatformException || error is MissingPluginException) {
    return _build(
      errPlatform,
      ErrorCategory.internal,
      'Terjadi kesalahan pada layanan Android aplikasi.',
      const ['Fungsi native tidak tersedia pada perangkat ini'],
      'Tutup dan buka kembali aplikasi. Jika berulang, laporkan kode error ini.',
      true,
      error,
      now,
    );
  }
  return _build(
    errUnknown,
    ErrorCategory.internal,
    'Terjadi kesalahan internal aplikasi.',
    const ['Kondisi tidak terduga'],
    'Coba lagi. Jika berulang, salin laporan diagnostik dan laporkan.',
    true,
    error,
    now,
  );
}

AppError unexpectedDisconnectError({DateTime? now}) => AppError(
  code: errUnexpectedDisconnect,
  category: ErrorCategory.connection,
  time: now ?? DateTime.now(),
  message: 'Koneksi ke TV terputus tanpa perintah dari Anda.',
  causes: const [
    'TV masuk standby atau dimatikan',
    'Wi-Fi terputus',
    'Sinyal Wi-Fi tidak stabil',
  ],
  solution: 'Nyalakan TV dan sambungkan kembali.',
  retryable: true,
);
