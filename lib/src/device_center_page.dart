import 'package:android_tv_remote/android_tv_remote.dart';
import 'package:flutter/material.dart';

/// Device management and one-tap controls, backed by the existing remote state.
class DeviceCenterPage extends StatelessWidget {
  const DeviceCenterPage({
    super.key,
    required this.connected,
    required this.connecting,
    this.discovering = false,
    this.canReconnect = false,
    this.onReconnect,
    required this.deviceName,
    required this.deviceHost,
    required this.savedDeviceCount,
    required this.favoriteCount,
    required this.historyCount,
    required this.lastAction,
    required this.onDiscover,
    required this.onSavedDevices,
    required this.onDiagnostics,
    required this.onSettings,
    required this.onOpenRemote,
    required this.onOpenKeyboard,
    required this.onSend,
  });

  final bool connected;
  final bool connecting;
  final bool discovering;
  final bool canReconnect;
  final VoidCallback? onReconnect;
  final String deviceName;
  final String deviceHost;
  final int savedDeviceCount;
  final int favoriteCount;
  final int historyCount;
  final String lastAction;
  final VoidCallback onDiscover;
  final VoidCallback onSavedDevices;
  final VoidCallback onDiagnostics;
  final VoidCallback onSettings;
  final VoidCallback onOpenRemote;
  final VoidCallback onOpenKeyboard;
  final Future<void> Function(RemoteKeyCode key) onSend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final statusColor = connected
        ? const Color(0xFF25B887)
        : connecting
        ? const Color(0xFFFFB454)
        : scheme.outline;
    final statusLabel = connected
        ? 'ONLINE'
        : connecting
        ? 'MENGHUBUNGKAN'
        : 'OFFLINE';

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
      children: [
        Text(
          'Device Center',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w900,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Pusat kendali perangkat, koneksi, dan pintasan TV kamu.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(19),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(25),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                scheme.primaryContainer,
                scheme.surfaceContainerHighest,
              ],
            ),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.connected_tv_rounded, color: scheme.primary),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'KONEKSI PERANGKAT',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.05,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          statusLabel,
                          style: TextStyle(
                            color: statusColor,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 19),
              Text(
                connected ? deviceName : 'Belum ada TV aktif',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                connected
                    ? (deviceHost.isEmpty ? 'Terhubung melalui jaringan lokal' : deviceHost)
                    : connecting
                    ? 'Sesi koneksi sedang disiapkan. Tunggu beberapa saat.'
                    : 'Hubungkan HP dan TV ke jaringan lokal yang sama.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 17),
              Wrap(
                spacing: 9,
                runSpacing: 9,
                children: [
                  FilledButton.icon(
                    onPressed: connecting || discovering ? null : onDiscover,
                    icon: discovering
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.wifi_find_rounded),
                    label: Text(discovering ? 'Mencari TV…' : 'Cari TV'),
                  ),
                  if (connected)
                    OutlinedButton.icon(
                      onPressed: onOpenRemote,
                      icon: const Icon(Icons.gamepad_rounded),
                      label: const Text('Buka Remote'),
                    )
                  else if (canReconnect && onReconnect != null)
                    OutlinedButton.icon(
                      onPressed: connecting ? null : onReconnect,
                      icon: const Icon(Icons.replay_rounded),
                      label: const Text('Sambung ulang'),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 13),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.65,
          children: [
            _DeviceMetric(
              icon: Icons.devices_rounded,
              label: 'TV tersimpan',
              value: savedDeviceCount.toString(),
            ),
            _DeviceMetric(
              icon: Icons.star_rounded,
              label: 'Favorit',
              value: favoriteCount.toString(),
            ),
            _DeviceMetric(
              icon: Icons.history_rounded,
              label: 'Riwayat',
              value: historyCount.toString(),
            ),
            _DeviceMetric(
              icon: Icons.network_check_rounded,
              label: 'Status',
              value: statusLabel,
            ),
          ],
        ),
        const SizedBox(height: 21),
        _SectionHeading(
          title: 'QUICK CONTROL',
          subtitle: connected
              ? 'Perintah cepat tanpa berpindah ke halaman remote.'
              : 'Hubungkan TV untuk mengaktifkan pintasan kontrol.',
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 9,
          runSpacing: 9,
          children: [
            _QuickControl(
              label: 'Home',
              icon: Icons.home_rounded,
              enabled: connected,
              onPressed: () => onSend(RemoteKeyCode.home),
            ),
            _QuickControl(
              label: 'Back',
              icon: Icons.arrow_back_rounded,
              enabled: connected,
              onPressed: () => onSend(RemoteKeyCode.back),
            ),
            _QuickControl(
              label: 'Play / Pause',
              icon: Icons.play_arrow_rounded,
              enabled: connected,
              onPressed: () => onSend(RemoteKeyCode.mediaPlayPause),
            ),
            _QuickControl(
              label: 'Mute',
              icon: Icons.volume_off_rounded,
              enabled: connected,
              onPressed: () => onSend(RemoteKeyCode.volumeMute),
            ),
            _QuickControl(
              label: 'Volume −',
              icon: Icons.volume_down_rounded,
              enabled: connected,
              onPressed: () => onSend(RemoteKeyCode.volumeDown),
            ),
            _QuickControl(
              label: 'Volume +',
              icon: Icons.volume_up_rounded,
              enabled: connected,
              onPressed: () => onSend(RemoteKeyCode.volumeUp),
            ),
          ],
        ),
        const SizedBox(height: 21),
        _SectionHeading(
          title: 'MANAJEMEN & TOOLS',
          subtitle: 'Atur perangkat dan periksa kondisi aplikasi.',
        ),
        const SizedBox(height: 10),
        _DeviceAction(
          icon: Icons.devices_other_rounded,
          title: 'Perangkat tersimpan',
          subtitle: 'Pilih, sambungkan, favoritkan, atau hapus TV',
          onTap: onSavedDevices,
        ),
        const SizedBox(height: 9),
        _DeviceAction(
          icon: Icons.keyboard_rounded,
          title: 'Keyboard TV',
          subtitle: 'Kirim teks dari keyboard HP',
          onTap: onOpenKeyboard,
        ),
        const SizedBox(height: 9),
        _DeviceAction(
          icon: Icons.monitor_heart_outlined,
          title: 'Diagnostik sistem',
          subtitle: 'Lihat status protokol dan catatan koneksi',
          onTap: onDiagnostics,
        ),
        const SizedBox(height: 9),
        _DeviceAction(
          icon: Icons.tune_rounded,
          title: 'Pengaturan aplikasi',
          subtitle: 'Tema, warna aksen, feedback, dan timeout',
          onTap: onSettings,
        ),
        const SizedBox(height: 15),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.bolt_rounded, color: scheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Aktivitas terakhir',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      lastAction,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: Text(
            'PADUKA REZZ TV REMOTE · DEVICE CENTER',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              letterSpacing: 1.0,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.labelLarge?.copyWith(
            letterSpacing: 1.0,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _DeviceMetric extends StatelessWidget {
  const _DeviceMetric({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: scheme.primary, size: 20),
          const SizedBox(height: 7),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickControl extends StatelessWidget {
  const _QuickControl({
    required this.label,
    required this.icon,
    required this.enabled,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonalIcon(
      onPressed: enabled ? onPressed : null,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
    );
  }
}

class _DeviceAction extends StatelessWidget {
  const _DeviceAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: scheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
