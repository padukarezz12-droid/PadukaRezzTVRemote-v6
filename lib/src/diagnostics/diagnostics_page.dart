import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app.dart';
import '../app_info.dart';
import '../core/app_error.dart';
import '../core/connection_manager.dart';
import 'diagnostics_service.dart';

class DiagnosticsPage extends StatefulWidget {
  const DiagnosticsPage({super.key, required this.manager, this.onRetry});

  final ConnectionManager manager;

  /// Called when the user taps Retry on a retryable error.
  final Future<void> Function()? onRetry;

  @override
  State<DiagnosticsPage> createState() => _DiagnosticsPageState();
}

class _DiagnosticsPageState extends State<DiagnosticsPage> {
  final DiagnosticsService _service = DiagnosticsService();
  DeviceInfo _info = const DeviceInfo();
  List<DiagnosticCheck>? _checks;
  bool _running = false;
  bool _retrying = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadInfo());
  }

  Future<void> _loadInfo() async {
    final info = await _service.readDeviceInfo();
    if (mounted) setState(() => _info = info);
  }

  Future<void> _run() async {
    if (_running) return;
    setState(() => _running = true);
    try {
      final result = await _service.run(
        linkState: widget.manager.linkState,
        tvHost: widget.manager.deviceHost,
      );
      if (mounted) setState(() => _checks = result);
    } catch (error) {
      if (mounted) {
        final classified = classifyError(error);
        setState(() {
          _checks = <DiagnosticCheck>[
            DiagnosticCheck(
              'Pemeriksaan diagnostik',
              CheckResult.fail,
              '${classified.message} (${classified.code})',
            ),
          ];
        });
      }
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  Future<void> _retry() async {
    final retry = widget.onRetry;
    if (retry == null || _retrying) return;
    setState(() => _retrying = true);
    try {
      await retry();
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  String _report() {
    final m = widget.manager;
    final b = StringBuffer()
      ..writeln('$appName $appVersionLabel')
      ..writeln('Perangkat: ${_info.summary} · ${_info.androidSummary}')
      ..writeln('Status: ${m.status.label}')
      ..writeln(
        'TV: ${m.deviceName.isEmpty ? '-' : m.deviceName} ${m.deviceHost}',
      );
    for (final c in _checks ?? const <DiagnosticCheck>[]) {
      b.writeln('[${c.result.name}] ${c.name}: ${c.detail}');
    }
    for (final e in m.errors.reversed.take(10)) {
      b.writeln(
        '${e.time.toIso8601String()} ${e.code} ${e.message} | ${sanitizeTechnical(e.technical)}',
      );
    }
    return b.toString();
  }

  Color _colorFor(CheckResult r) {
    switch (r) {
      case CheckResult.pass:
        return accent;
      case CheckResult.warn:
        return const Color(0xFFFFB86B);
      case CheckResult.fail:
        return const Color(0xFFFF6B79);
      case CheckResult.unknown:
        return Colors.white38;
    }
  }

  IconData _iconFor(CheckResult r) {
    switch (r) {
      case CheckResult.pass:
        return Icons.check_circle_rounded;
      case CheckResult.warn:
        return Icons.warning_amber_rounded;
      case CheckResult.fail:
        return Icons.cancel_rounded;
      case CheckResult.unknown:
        return Icons.help_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: ink,
        title: const Text('System Diagnostics'),
        actions: [
          IconButton(
            tooltip: 'Salin laporan',
            icon: const Icon(Icons.copy_rounded),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              await Clipboard.setData(ClipboardData(text: _report()));
              if (!mounted) return;
              messenger.showSnackBar(
                const SnackBar(
                  content: Text('Laporan disalin. Tidak dikirim ke mana pun.'),
                ),
              );
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: widget.manager,
        builder: (context, _) {
          final m = widget.manager;
          final err = m.lastError;
          final connected = m.status == ConnectionStatus.connectedWifi;
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
            children: [
              _card(
                children: [
                  Row(
                    children: [
                      Icon(
                        connected ? Icons.wifi_rounded : Icons.wifi_off_rounded,
                        color: connected ? accent : const Color(0xFFFFB86B),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          m.status.label,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _row(
                    'TV aktif',
                    m.deviceName.isEmpty ? 'Belum ada' : m.deviceName,
                  ),
                  _row(
                    'Alamat IP',
                    m.deviceHost.isEmpty ? 'Belum tersedia' : m.deviceHost,
                  ),
                  _row(
                    'Terakhir terhubung',
                    m.lastConnectedAt == null
                        ? 'Belum pernah di sesi ini'
                        : _fmt(m.lastConnectedAt!),
                  ),
                  _row('Protokol', 'Android TV Remote v2 · TLS'),
                ],
              ),
              const SizedBox(height: 12),
              _card(
                title: 'PERANGKAT',
                children: [
                  _row('Aplikasi', '$appName $appVersionLabel'),
                  _row('HP', _info.summary),
                  _row('Sistem', _info.androidSummary),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _running ? null : _run,
                icon: _running
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.play_arrow_rounded),
                label: Text(_running ? 'Memeriksa…' : 'Run Diagnostics'),
              ),
              if (_checks != null) ...[
                const SizedBox(height: 12),
                _card(
                  title: 'HASIL PEMERIKSAAN',
                  children: [
                    for (final c in _checks!)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              _iconFor(c.result),
                              size: 18,
                              color: _colorFor(c.result),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    c.detail,
                                    style: const TextStyle(
                                      color: Colors.white60,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              if (err == null)
                _card(
                  title: 'ERROR TERAKHIR',
                  children: const [
                    Text(
                      'Belum ada error tercatat di sesi ini.',
                      style: TextStyle(color: Colors.white60, fontSize: 12),
                    ),
                  ],
                )
              else
                _card(
                  title: 'ERROR TERAKHIR',
                  children: [
                    Text(
                      '${err.code} · ${err.category.name}',
                      style: const TextStyle(
                        color: Color(0xFFFF6B79),
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      err.message,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    _row('Waktu', _fmt(err.time)),
                    const SizedBox(height: 4),
                    const Text(
                      'Kemungkinan penyebab',
                      style: TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                    for (final cause in err.causes)
                      Text(
                        '• $cause',
                        style: const TextStyle(fontSize: 12, height: 1.4),
                      ),
                    const SizedBox(height: 6),
                    Text(
                      'Solusi: ${err.solution}',
                      style: const TextStyle(fontSize: 12, height: 1.4),
                    ),
                    if (err.technical.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        err.technical,
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 10,
                        ),
                      ),
                    ],
                    if (err.retryable && widget.onRetry != null) ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _retrying ? null : _retry,
                        icon: const Icon(Icons.refresh_rounded),
                        label: Text(_retrying ? 'Mencoba…' : 'Retry'),
                      ),
                    ],
                  ],
                ),
              if (m.errors.length > 1) ...[
                const SizedBox(height: 12),
                _card(
                  title: 'RIWAYAT ERROR (${m.errors.length})',
                  children: [
                    for (final e in m.errors.reversed.take(10))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Text(
                          '${_fmt(e.time)}  ${e.code}  ${e.message}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.white70,
                          ),
                        ),
                      ),
                    TextButton(
                      onPressed: m.clearErrors,
                      child: const Text('Hapus riwayat'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              const Text(
                'Pemeriksaan hanya berjalan saat Anda menekan tombol, dan hanya menyentuh TV yang Anda pilih. '
                'Tidak ada data yang dikirim keluar. Bluetooth belum didukung di versi ini.',
                style: TextStyle(
                  color: Colors.white38,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _fmt(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.day)}/${two(t.month)} ${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: Colors.white60, fontSize: 12),
          ),
        ),
        const SizedBox(width: 14),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );

  Widget _card({String? title, required List<Widget> children}) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: panel,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null) ...[
          Text(
            title,
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 8),
        ],
        ...children,
      ],
    ),
  );
}
