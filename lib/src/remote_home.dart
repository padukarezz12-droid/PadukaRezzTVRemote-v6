import 'dart:async';

import 'package:android_tv_remote/android_tv_remote.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'app_info.dart';
import 'core/app_error.dart' as ae;
import 'core/connection_manager.dart' as cm;
import 'core/device_manager.dart';
import 'core/pairing_code.dart';
import 'diagnostics/diagnostics_page.dart';
import 'keyboard_text_patch.dart';

class RemoteHome extends StatefulWidget {
  const RemoteHome({super.key});

  @override
  State<RemoteHome> createState() => _RemoteHomeState();
}

class _RemoteHomeState extends State<RemoteHome> with WidgetsBindingObserver {
  final AndroidTVRemote _remote = AndroidTVRemote.instance;
  final cm.ConnectionManager _manager = cm.ConnectionManager();
  DeviceManagerStore? _deviceStore;
  Set<String> _favoriteDeviceIds = <String>{};
  List<DeviceHistoryEntry> _deviceHistory = <DeviceHistoryEntry>[];
  final TextEditingController _textController = TextEditingController();
  final FocusNode _keyboardFocus = FocusNode();
  static const MethodChannel _discoveryChannel = MethodChannel(
    'com.padukarezz.tvremote/discovery',
  );
  StreamSubscription<ConnState>? _stateSubscription;
  Timer? _keyboardTimer;
  Future<void> _keyboardWriteQueue = Future<void>.value();

  ConnState _connectionState = ConnState.disconnected;
  List<SavedDevice> _savedDevices = [];
  String? _activeDeviceId;
  String _activeDeviceName = 'Belum terhubung';
  String _activeDeviceHost = '';
  String _lastKeyboardText = '';
  bool _isDiscovering = false;
  bool _isConnecting = false;
  bool _liveKeyboard = true;
  bool _autoReconnect = true;
  bool _hapticsEnabled = true;
  int _selectedTab = 0;
  String _lastAction = 'Siap mengontrol TV';

  bool get _connected => _connectionState == ConnState.connected;

  void _selectTab(int index) {
    if (index != 2) _keyboardFocus.unfocus();
    setState(() => _selectedTab = index);
  }

  SavedDevice? get _lastSavedDevice {
    for (final device in _savedDevices) {
      if (device.id == _activeDeviceId && device.isPaired) return device;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _stateSubscription = _remote.onStateChanged.listen((state) {
      _manager.updateState(_linkStateFrom(state));
      if (!mounted) return;
      setState(() => _connectionState = state);
    });
    unawaited(_initializePreferencesAndDevices());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final subscription = _stateSubscription;
    if (subscription != null) unawaited(subscription.cancel());
    _manager.dispose();
    _keyboardTimer?.cancel();
    _textController.dispose();
    _keyboardFocus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Close the TLS session when the app process is going away so the TV
    // does not keep a stale remote session open.
    if (state == AppLifecycleState.detached) {
      _remote.disconnect();
    }
  }

  Future<void> _initializePreferencesAndDevices() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final deviceStore = DeviceManagerStore(prefs);
      if (!mounted) return;
      setState(() {
        _deviceStore = deviceStore;
        _favoriteDeviceIds = deviceStore.loadFavoriteIds();
        _deviceHistory = deviceStore.loadHistory();
        _autoReconnect = prefs.getBool('auto_reconnect') ?? true;
        _hapticsEnabled = prefs.getBool('haptics_enabled') ?? true;
        _liveKeyboard = prefs.getBool('live_keyboard') ?? true;
      });
      await _loadSavedDevices(allowAutoReconnect: true);
    } catch (error) {
      _reportError(error, 'Inisialisasi preferensi gagal');
    }
  }

  Future<void> _loadSavedDevices({bool allowAutoReconnect = false}) async {
    try {
      final devices = await _remote.getSavedDevices();
      final prefs = await SharedPreferences.getInstance();
      final lastId = prefs.getString('last_device_id');
      if (!mounted) return;
      SavedDevice? previousDevice;
      if (lastId != null) {
        for (final device in devices) {
          if (device.id == lastId) {
            previousDevice = device;
            break;
          }
        }
      }
      setState(() {
        _savedDevices = devices;
        _favoriteDeviceIds =
            _deviceStore?.loadFavoriteIds() ?? _favoriteDeviceIds;
        _deviceHistory = _deviceStore?.loadHistory() ?? _deviceHistory;
        _activeDeviceId ??= lastId;
        if (_activeDeviceId != null) {
          final match = devices.where((d) => d.id == _activeDeviceId);
          if (match.isNotEmpty) {
            _activeDeviceName = match.first.renamed.isNotEmpty
                ? match.first.renamed
                : match.first.name;
            _activeDeviceHost = match.first.host ?? '';
          }
        }
      });
      if (allowAutoReconnect &&
          _autoReconnect &&
          previousDevice != null &&
          previousDevice.isPaired &&
          !_isConnecting &&
          _remote.state == ConnState.disconnected) {
        unawaited(_connectSaved(previousDevice));
      }
    } catch (e) {
      _reportError(e, 'Gagal membaca daftar perangkat');
    }
  }

  Future<void> _discoverDevices() async {
    if (_isDiscovering) return;
    setState(() => _isDiscovering = true);
    var multicastLockRequested = false;
    List<TvDevice>? discovered;

    try {
      // Android can filter multicast packets while the Wi-Fi multicast lock
      // is not held. A subnet-scan fallback is still available if this fails.
      try {
        await _discoveryChannel.invokeMethod<void>('acquireMulticastLock');
        multicastLockRequested = true;
      } on PlatformException {
        // Continue with the library's fallback discovery method.
      } on MissingPluginException {
        // Allows tests and non-Android builds to continue normally.
      }

      discovered = await _remote.discoverDevices(
        timeout: const Duration(seconds: 12),
      );
    } catch (error) {
      _reportError(error, 'Pencarian TV gagal');
    } finally {
      // Release before showing the picker so the Wi-Fi radio is not held
      // while the user decides which device to connect to.
      if (multicastLockRequested) {
        try {
          await _discoveryChannel.invokeMethod<void>('releaseMulticastLock');
        } on PlatformException {
          // MainActivity also releases the lock when the activity is destroyed.
        } on MissingPluginException {
          // No native discovery channel on this platform.
        }
      }
      if (mounted) setState(() => _isDiscovering = false);
    }

    if (discovered != null && mounted) {
      await _showDevicePicker(discovered);
    }
  }

  Future<void> _showDevicePicker(List<TvDevice> devices) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: panel,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pilih Android TV',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                devices.isEmpty
                    ? 'Belum ada TV ditemukan. Pastikan HP dan TV berada di jaringan Wi-Fi yang sama.'
                    : '${devices.length} perangkat ditemukan di jaringan lokal.',
                style: const TextStyle(color: Colors.white60),
              ),
              const SizedBox(height: 14),
              if (devices.isEmpty)
                _EmptyPanel(
                  icon: Icons.wifi_find_rounded,
                  title: 'TV belum ditemukan',
                  subtitle: 'Coba pindai ulang atau periksa koneksi hotspot.',
                  action: TextButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _discoverDevices();
                    },
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Pindai ulang'),
                  ),
                )
              else
                ...devices.map(
                  (device) => ListTile(
                    contentPadding: const EdgeInsets.symmetric(vertical: 4),
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFF1D3845),
                      child: Icon(Icons.tv_rounded, color: accent),
                    ),
                    title: Text(
                      device.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('${device.host}:${device.controlPort}'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.pop(context);
                      _connectDevice(device);
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<String> _requestPairingCode() async {
    final controller = TextEditingController();
    try {
      final code = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, updateDialog) {
            final normalized = PairingCode.normalize(controller.text);
            final isValid = PairingCode.isValid(normalized);
            return AlertDialog(
              backgroundColor: panel,
              title: const Text('Pairing dengan TV'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Masukkan 6 karakter kode HEX yang tampil di layar TV (0–9 dan A–F).',
                    style: TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    keyboardType: TextInputType.text,
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.done,
                    maxLength: PairingCode.length,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F]')),
                      TextInputFormatter.withFunction((oldValue, newValue) {
                        return newValue.copyWith(
                          text: newValue.text.toUpperCase(),
                          selection: newValue.selection,
                        );
                      }),
                    ],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 25,
                      letterSpacing: 8,
                      fontWeight: FontWeight.w800,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'A1B2C3',
                      counterText: '',
                    ),
                    onChanged: (_) => updateDialog(() {}),
                    onSubmitted: (_) {
                      if (isValid) Navigator.pop(dialogContext, normalized);
                    },
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      '${normalized.length}/${PairingCode.length}',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  if (controller.text.isNotEmpty && !isValid)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Kode harus berisi enam karakter hexadecimal (0–9, A–F).',
                        style: TextStyle(
                          color: Colors.orangeAccent,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: controller.text.isEmpty
                          ? null
                          : () {
                              controller.clear();
                              updateDialog(() {});
                            },
                      icon: const Icon(Icons.backspace_outlined, size: 16),
                      label: const Text('Hapus'),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: isValid
                      ? () => Navigator.pop(dialogContext, normalized)
                      : null,
                  child: const Text('Pasangkan'),
                ),
              ],
            );
          },
        ),
      );
      return code ?? '';
    } finally {
      controller.dispose();
    }
  }

  Future<void> _connectDevice(TvDevice device) async {
    if (_isConnecting) return;
    _keyboardTimer?.cancel();
    await _keyboardWriteQueue.catchError((Object _) {});
    if (!mounted) return;
    setState(() => _isConnecting = true);
    try {
      await _remote.connect(device, onPairingCode: _requestPairingCode);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_device_id', device.id);
      await _deviceStore?.recordConnection(
        deviceId: device.id,
        deviceName: device.name,
        host: device.host,
      );
      if (!mounted) return;
      setState(() {
        _textController.clear();
        _activeDeviceId = device.id;
        _activeDeviceName = device.name;
        _activeDeviceHost = device.host;
        _lastKeyboardText = '';
        _lastAction = 'Terhubung ke ${device.name}';
      });
      await _loadSavedDevices();
      _showMessage('Terhubung ke ${device.name}');
    } catch (e) {
      _reportError(e, 'Koneksi gagal');
    } finally {
      if (mounted) setState(() => _isConnecting = false);
    }
  }

  Future<void> _connectSaved(SavedDevice device) async {
    if (_isConnecting) return;
    _keyboardTimer?.cancel();
    await _keyboardWriteQueue.catchError((Object _) {});
    if (!mounted) return;
    setState(() => _isConnecting = true);
    try {
      await _remote.connectToSaved(
        device.id,
        onPairingCode: _requestPairingCode,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_device_id', device.id);
      await _deviceStore?.recordConnection(
        deviceId: device.id,
        deviceName: device.renamed.isNotEmpty ? device.renamed : device.name,
        host: device.host,
      );
      if (!mounted) return;
      setState(() {
        _textController.clear();
        _activeDeviceId = device.id;
        _activeDeviceName = device.renamed.isNotEmpty
            ? device.renamed
            : device.name;
        _activeDeviceHost = device.host ?? '';
        _lastKeyboardText = '';
        _lastAction = 'Terhubung ke $_activeDeviceName';
      });
      _showMessage('Terhubung ke $_activeDeviceName');
    } catch (e) {
      _reportError(e, 'Tidak bisa tersambung');
    } finally {
      if (mounted) setState(() => _isConnecting = false);
    }
  }

  Future<void> _disconnect() async {
    _manager.markUserDisconnect();
    _keyboardTimer?.cancel();
    try {
      await _keyboardWriteQueue.catchError((Object _) {});
      _remote.disconnect();
      _lastKeyboardText = '';
      _lastAction = 'Koneksi diputus';
      if (mounted) _showMessage('Remote terputus');
    } catch (e) {
      _reportError(e, 'Gagal memutus koneksi');
    }
  }

  Future<void> _send(RemoteKeyCode key) async {
    if (!_connected) {
      _showMessage('Hubungkan TV terlebih dahulu.');
      return;
    }
    try {
      if (_hapticsEnabled) HapticFeedback.selectionClick();
      _remote.sendKey(key);
      if (mounted) setState(() => _lastAction = 'Perintah remote dikirim');
    } catch (e) {
      _reportError(e, 'Perintah gagal dikirim');
    }
  }

  Future<void> _sendLongPress(RemoteKeyCode key) async {
    if (!_connected) return;
    try {
      _remote.sendKeyPress(key);
    } catch (_) {
      // Long-press is best-effort; the normal key action remains available.
    }
  }

  Future<void> _releaseLongPress(RemoteKeyCode key) async {
    if (!_connected) return;
    try {
      _remote.sendKeyRelease(key);
    } catch (_) {
      // Ignore release errors after a dropped connection.
    }
  }

  Future<void> _applyKeyboardText(String value) {
    // All text edits are serialized. Without this queue, rapid typing could
    // interleave Backspace and sendText packets and scramble the TV input.
    final operation = _keyboardWriteQueue.catchError((Object _) {}).then((
      _,
    ) async {
      if (!_connected) return;
      final patch = KeyboardTextPatch.between(_lastKeyboardText, value);
      for (var i = 0; i < patch.backspaces; i++) {
        _remote.sendBackspace();
      }
      if (patch.insertText.isNotEmpty) {
        _remote.sendText(patch.insertText);
      }
      _lastKeyboardText = value;
    });
    _keyboardWriteQueue = operation;
    return operation;
  }

  Future<void> _liveType(String value) async {
    if (!_connected || !_liveKeyboard) return;
    _keyboardTimer?.cancel();
    _keyboardTimer = Timer(const Duration(milliseconds: 110), () {
      unawaited(
        _applyKeyboardText(value).catchError((error) {
          _reportError(error, 'Input teks gagal');
        }),
      );
    });
  }

  Future<void> _sendKeyboardText() async {
    if (!_connected) {
      _showMessage('Hubungkan TV terlebih dahulu.');
      return;
    }
    _keyboardTimer?.cancel();
    final value = _textController.text;
    if (value.isEmpty) return;
    try {
      await _applyKeyboardText(value);
      if (mounted) setState(() => _lastAction = 'Teks dikirim ke TV');
      _showMessage('Teks dikirim ke TV.');
      if (_hapticsEnabled) HapticFeedback.lightImpact();
    } catch (e) {
      _reportError(e, 'Gagal mengirim teks');
    }
  }

  Future<void> _confirmKeyboardInput() async {
    if (!_connected) {
      _showMessage('Hubungkan TV terlebih dahulu.');
      return;
    }
    if (_textController.text.isNotEmpty) {
      await _sendKeyboardText();
    }
    await _send(RemoteKeyCode.dpadCenter);
  }

  Future<void> _keyboardBackspace() async {
    if (!_connected) {
      _showMessage('Hubungkan TV terlebih dahulu.');
      return;
    }
    final current = _textController.text;
    final selection = _textController.selection;
    if (current.isNotEmpty) {
      var start = selection.isValid ? selection.start : current.length;
      var end = selection.isValid ? selection.end : current.length;
      if (start == end && start > 0) {
        final previousText = current.substring(0, start);
        final previousRune = previousText.runes.last;
        start -= String.fromCharCode(previousRune).length;
      }
      final updated = current.replaceRange(start, end, '');
      _textController.value = TextEditingValue(
        text: updated,
        selection: TextSelection.collapsed(offset: start),
      );
      if (_liveKeyboard) await _liveType(updated);
      return;
    }

    _keyboardTimer?.cancel();
    try {
      await _keyboardWriteQueue.catchError((Object _) {});
      _remote.sendBackspace();
      if (_lastKeyboardText.isNotEmpty) {
        final runes = _lastKeyboardText.runes.toList(growable: false);
        _lastKeyboardText = String.fromCharCodes(runes.take(runes.length - 1));
      }
    } catch (e) {
      _reportError(e, 'Backspace gagal');
    }
  }

  Future<void> _insertKeyboardText(String value) async {
    final current = _textController.text;
    final selection = _textController.selection;
    final start = selection.isValid ? selection.start : current.length;
    final end = selection.isValid ? selection.end : current.length;
    final updated = current.replaceRange(start, end, value);
    _textController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + value.length),
    );
    if (_liveKeyboard) await _liveType(updated);
  }

  Future<void> _launchApp(String appId) async {
    if (!_connected) {
      _showMessage('Hubungkan TV terlebih dahulu.');
      return;
    }
    try {
      _remote.launchApp(appId);
      if (mounted)
        setState(() => _lastAction = 'Perintah membuka aplikasi dikirim');
      _showMessage('Perintah membuka aplikasi dikirim.');
    } catch (e) {
      _reportError(e, 'Tidak bisa membuka aplikasi');
    }
  }

  Future<void> _renameDevice(SavedDevice device) async {
    final controller = TextEditingController(text: device.renamed);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Ubah nama perangkat'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 32,
          decoration: const InputDecoration(
            hintText: 'Contoh: Xiaomi TV Kamar',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    try {
      await _remote.renameSavedDevice(device.id, name);
      await _loadSavedDevices();
      if (_activeDeviceId == device.id && mounted) {
        setState(() => _activeDeviceName = name);
      }
      _showMessage('Nama perangkat diperbarui.');
    } catch (e) {
      _reportError(e, 'Gagal mengubah nama');
    }
  }

  Future<void> _toggleFavorite(SavedDevice device) async {
    final store = _deviceStore;
    if (store == null) {
      _showMessage('Penyimpanan perangkat belum siap. Coba lagi.');
      return;
    }
    final isFavorite = !_favoriteDeviceIds.contains(device.id);
    try {
      await store.setFavorite(device.id, isFavorite);
      if (!mounted) return;
      setState(() {
        if (isFavorite) {
          _favoriteDeviceIds.add(device.id);
        } else {
          _favoriteDeviceIds.remove(device.id);
        }
      });
      _showMessage(
        isFavorite ? 'TV ditambahkan ke favorit.' : 'TV dihapus dari favorit.',
      );
    } catch (error) {
      _reportError(error, 'Gagal memperbarui favorit');
    }
  }

  String _formatHistoryTime(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(time.day)}/${two(time.month)}/${time.year} ${two(time.hour)}:${two(time.minute)}';
  }

  Future<void> _removeDevice(SavedDevice device) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Hapus perangkat?'),
        content: Text('Pairing tersimpan untuk ${device.name} akan dihapus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      if (_activeDeviceId == device.id && _connected) {
        _manager.markUserDisconnect();
        _remote.disconnect();
      }
      await _remote.removeSavedDevice(device.id);
      await _deviceStore?.removeDevice(device.id);
      if (_activeDeviceId == device.id) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('last_device_id');
        _activeDeviceId = null;
        _activeDeviceName = 'Belum terhubung';
        _activeDeviceHost = '';
      }
      await _loadSavedDevices();
      _showMessage('Perangkat dihapus.');
    } catch (e) {
      _reportError(e, 'Gagal menghapus perangkat');
    }
  }

  cm.LinkState _linkStateFrom(ConnState state) {
    if (state == ConnState.connected) return cm.LinkState.connected;
    if (state == ConnState.connecting) return cm.LinkState.connecting;
    if (state == ConnState.pairing) return cm.LinkState.pairing;
    if (state == ConnState.error) return cm.LinkState.error;
    return cm.LinkState.disconnected;
  }

  void _reportError(Object error, String prefix) {
    final appError = ae.classifyError(error);
    _manager.recordError(appError);
    _showMessage('$prefix: ${appError.message} (${appError.code})');
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: ink,
        titleSpacing: 18,
        title: const Row(
          children: [
            Icon(Icons.tv_rounded, color: accent, size: 23),
            SizedBox(width: 9),
            Text(
              'PADUKA REZZ',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.4,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sistem & pengaturan',
            onPressed: _showSettings,
            icon: const Icon(Icons.tune_rounded),
          ),
          IconButton(
            tooltip: 'Perangkat tersimpan',
            onPressed: _showSavedDevices,
            icon: const Icon(Icons.devices_rounded),
          ),
          IconButton(
            tooltip: 'Cari TV',
            onPressed: _isDiscovering ? null : _discoverDevices,
            icon: _isDiscovering
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.wifi_find_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_selectedTab != 0) ...[
              _ConnectionCard(
                connected: _connected,
                connecting:
                    _isConnecting ||
                    _connectionState == ConnState.connecting ||
                    _connectionState == ConnState.pairing,
                title: _activeDeviceName,
                host: _activeDeviceHost,
                onTap: _connected ? _showSavedDevices : _discoverDevices,
                onDisconnect: _connected ? _disconnect : null,
              ),
              const SizedBox(height: 10),
            ],
            Expanded(
              child: IndexedStack(
                index: _selectedTab,
                children: [
                  _buildDashboardTab(),
                  _buildRemoteTab(),
                  _buildKeyboardTab(),
                  _buildAppsTab(),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xFF0E1522),
        indicatorColor: accent.withValues(alpha: 0.18),
        selectedIndex: _selectedTab,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded, color: accent),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.gamepad_outlined),
            selectedIcon: Icon(Icons.gamepad_rounded, color: accent),
            label: 'Remote',
          ),
          NavigationDestination(
            icon: Icon(Icons.keyboard_outlined),
            selectedIcon: Icon(Icons.keyboard_rounded, color: accent),
            label: 'Keyboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.apps_outlined),
            selectedIcon: Icon(Icons.apps_rounded, color: accent),
            label: 'Aplikasi',
          ),
        ],
      ),
    );
  }

  Widget _buildDashboardTab() {
    final statusColor = _connected
        ? accent
        : _connectionState == ConnState.error
        ? const Color(0xFFFF6B79)
        : const Color(0xFFFFB86B);
    final statusLabel = _connected
        ? 'TERHUBUNG'
        : _isConnecting
        ? 'MENGHUBUNGKAN'
        : _connectionState == ConnState.error
        ? 'KONEKSI GAGAL'
        : 'BELUM TERHUBUNG';
    final lastDevice = _lastSavedDevice;

    return RefreshIndicator(
      color: accent,
      backgroundColor: panel,
      onRefresh: _loadSavedDevices,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF183B49),
                  Color(0xFF152338),
                  Color(0xFF111827),
                ],
              ),
              border: Border.all(color: accent.withValues(alpha: 0.22)),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.07),
                  blurRadius: 26,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.waves_rounded, color: accent, size: 18),
                    const SizedBox(width: 8),
                    const Text(
                      'SMART TV CONTROL CENTER',
                      style: TextStyle(
                        color: Color(0xFFB6D9D7),
                        fontWeight: FontWeight.w900,
                        fontSize: 10,
                        letterSpacing: 1.35,
                      ),
                    ),
                    const Spacer(),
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
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                const Text(
                  'Remote TV,',
                  style: TextStyle(
                    fontSize: 29,
                    fontWeight: FontWeight.w900,
                    height: 1.05,
                  ),
                ),
                const Text(
                  'lebih praktis.',
                  style: TextStyle(
                    color: accent,
                    fontSize: 29,
                    fontWeight: FontWeight.w900,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _connected
                      ? 'Perangkat ${_activeDeviceName.isEmpty ? 'TV kamu' : _activeDeviceName} siap dikontrol.'
                      : 'Hubungkan HP dan TV pada jaringan Wi-Fi yang sama untuk mulai mengontrol.',
                  style: const TextStyle(
                    color: Colors.white70,
                    height: 1.45,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _connected
                            ? () => _selectTab(1)
                            : (_isDiscovering || _isConnecting
                                  ? null
                                  : lastDevice != null
                                  ? () => _connectSaved(lastDevice)
                                  : _discoverDevices),
                        icon: Icon(
                          _connected
                              ? Icons.gamepad_rounded
                              : lastDevice != null
                              ? Icons.refresh_rounded
                              : Icons.wifi_find_rounded,
                        ),
                        label: Text(
                          _connected
                              ? 'Buka Remote'
                              : lastDevice != null
                              ? 'Sambungkan lagi'
                              : 'Cari TV',
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: const Color(0xFF061516),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton.filledTonal(
                      onPressed: _showSavedDevices,
                      tooltip: 'Kelola perangkat',
                      icon: const Icon(Icons.devices_rounded),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.09),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(50, 50),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          _sectionTitle('RINGKASAN SISTEM'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _DashboardMetric(
                  icon: Icons.link_rounded,
                  label: 'Koneksi',
                  value: _connected ? 'Aktif' : 'Offline',
                  color: statusColor,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _DashboardMetric(
                  icon: Icons.devices_rounded,
                  label: 'Perangkat',
                  value: '${_savedDevices.length} tersimpan',
                  color: accentBlue,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _DashboardMetric(
                  icon: Icons.security_rounded,
                  label: 'Protokol',
                  value: 'TLS / v2',
                  color: const Color(0xFFB89CFF),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(child: _sectionTitle('AKSES CEPAT')),
              Text(
                '5 pintasan',
                style: TextStyle(color: Colors.white38, fontSize: 10),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.2,
            children: [
              _DashboardAction(
                icon: Icons.gamepad_rounded,
                title: 'Remote Control',
                subtitle: 'Navigasi TV',
                onTap: () => _selectTab(1),
              ),
              _DashboardAction(
                icon: Icons.keyboard_rounded,
                title: 'Keyboard HP',
                subtitle: 'Kirim teks ke TV',
                onTap: () => _selectTab(2),
              ),
              _DashboardAction(
                icon: Icons.smart_display_rounded,
                title: 'Buka YouTube',
                subtitle: 'Pintasan aplikasi',
                onTap: () => _launchApp('com.google.android.youtube.tv'),
              ),
              _DashboardAction(
                icon: Icons.volume_off_rounded,
                title: 'Mute TV',
                subtitle: 'Kontrol audio',
                onTap: () => _send(RemoteKeyCode.volumeMute),
              ),
              _DashboardAction(
                icon: Icons.power_settings_new_rounded,
                title: 'Power TV',
                subtitle: 'Daya perangkat',
                onTap: () => _send(RemoteKeyCode.power),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(child: _sectionTitle('PERANGKAT TERSIMPAN')),
              TextButton(
                onPressed: _showSavedDevices,
                child: const Text('Kelola'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (_savedDevices.isEmpty)
            _EmptyPanel(
              icon: Icons.tv_rounded,
              title: 'Belum ada TV tersimpan',
              subtitle:
                  'Cari TV di jaringan lokal, lalu masukkan kode pairing yang muncul pada layar TV.',
              action: TextButton.icon(
                onPressed: _discoverDevices,
                icon: const Icon(Icons.wifi_find_rounded),
                label: const Text('Temukan TV'),
              ),
            )
          else
            ..._savedDevices.take(3).map((device) {
              final displayName = device.renamed.isNotEmpty
                  ? device.renamed
                  : device.name;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: panel,
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: Colors.white10),
                ),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFF1D3845),
                    child: Icon(Icons.tv_rounded, color: accent),
                  ),
                  title: Text(
                    displayName,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    '${device.host ?? 'IP belum diketahui'} • ${device.isPaired ? 'Pairing tersimpan' : 'Belum dipasangkan'}',
                  ),
                  trailing: Icon(
                    _connected && _activeDeviceId == device.id
                        ? Icons.check_circle_rounded
                        : Icons.chevron_right_rounded,
                    color: _connected && _activeDeviceId == device.id
                        ? accent
                        : Colors.white54,
                  ),
                  onTap: () => _connectSaved(device),
                ),
              );
            }),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: panelSoft,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.lightbulb_outline_rounded, color: accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Tips koneksi',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Gunakan Wi-Fi atau hotspot yang sama di HP dan TV. Jika TV tidak ditemukan, pastikan perangkat tidak memakai jaringan tamu atau isolasi perangkat.',
                        style: TextStyle(
                          color: Colors.white60,
                          fontSize: 11,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        _lastAction,
                        style: const TextStyle(
                          color: accent,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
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
              'PADUKA REZZ TV REMOTE  •  v$appVersion',
              style: const TextStyle(
                color: Colors.white30,
                fontSize: 9,
                letterSpacing: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRemoteTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _SquareControl(
                  icon: Icons.power_settings_new_rounded,
                  label: 'POWER',
                  color: const Color(0xFFFF6B79),
                  onTap: () => _send(RemoteKeyCode.power),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SquareControl(
                  icon: Icons.input_rounded,
                  label: 'INPUT',
                  onTap: () => _send(RemoteKeyCode.tvInput),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SquareControl(
                  icon: Icons.settings_rounded,
                  label: 'SETTINGS',
                  onTap: () => _send(RemoteKeyCode.settings),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _Dpad(
            onUp: () => _send(RemoteKeyCode.dpadUp),
            onDown: () => _send(RemoteKeyCode.dpadDown),
            onLeft: () => _send(RemoteKeyCode.dpadLeft),
            onRight: () => _send(RemoteKeyCode.dpadRight),
            onCenter: () => _send(RemoteKeyCode.dpadCenter),
            onHoldUp: () => _sendLongPress(RemoteKeyCode.dpadUp),
            onHoldDown: () => _sendLongPress(RemoteKeyCode.dpadDown),
            onHoldLeft: () => _sendLongPress(RemoteKeyCode.dpadLeft),
            onHoldRight: () => _sendLongPress(RemoteKeyCode.dpadRight),
            onReleaseUp: () => _releaseLongPress(RemoteKeyCode.dpadUp),
            onReleaseDown: () => _releaseLongPress(RemoteKeyCode.dpadDown),
            onReleaseLeft: () => _releaseLongPress(RemoteKeyCode.dpadLeft),
            onReleaseRight: () => _releaseLongPress(RemoteKeyCode.dpadRight),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _RoundControl(
                icon: Icons.arrow_back_rounded,
                label: 'BACK',
                onTap: () => _send(RemoteKeyCode.back),
              ),
              _RoundControl(
                icon: Icons.home_rounded,
                label: 'HOME',
                highlighted: true,
                onTap: () => _send(RemoteKeyCode.home),
              ),
              _RoundControl(
                icon: Icons.menu_rounded,
                label: 'MENU',
                onTap: () => _send(RemoteKeyCode.menu),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _sectionTitle('KONTROL MEDIA'),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _MediaButton(
                icon: Icons.skip_previous_rounded,
                label: 'PREV',
                onTap: () => _send(RemoteKeyCode.mediaPrevious),
              ),
              _MediaButton(
                icon: Icons.stop_rounded,
                label: 'STOP',
                onTap: () => _send(RemoteKeyCode.mediaStop),
              ),
              _MediaButton(
                icon: Icons.play_arrow_rounded,
                label: 'PLAY / PAUSE',
                emphasized: true,
                onTap: () => _send(RemoteKeyCode.mediaPlayPause),
              ),
              _MediaButton(
                icon: Icons.skip_next_rounded,
                label: 'NEXT',
                onTap: () => _send(RemoteKeyCode.mediaNext),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _sectionTitle('VOLUME & CHANNEL'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _VerticalControl(
                  title: 'VOLUME',
                  topIcon: Icons.add_rounded,
                  bottomIcon: Icons.remove_rounded,
                  middleIcon: Icons.volume_up_rounded,
                  onTop: () => _send(RemoteKeyCode.volumeUp),
                  onBottom: () => _send(RemoteKeyCode.volumeDown),
                  onMiddle: () => _send(RemoteKeyCode.volumeMute),
                  middleLabel: 'MUTE',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _VerticalControl(
                  title: 'CHANNEL',
                  topIcon: Icons.keyboard_arrow_up_rounded,
                  bottomIcon: Icons.keyboard_arrow_down_rounded,
                  middleIcon: Icons.live_tv_rounded,
                  onTop: () => _send(RemoteKeyCode.channelUp),
                  onBottom: () => _send(RemoteKeyCode.channelDown),
                  onMiddle: () => _send(RemoteKeyCode.guide),
                  middleLabel: 'GUIDE',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _sectionTitle('TOUCHPAD'),
          const SizedBox(height: 10),
          _Touchpad(
            onSwipeUp: () => _send(RemoteKeyCode.dpadUp),
            onSwipeDown: () => _send(RemoteKeyCode.dpadDown),
            onSwipeLeft: () => _send(RemoteKeyCode.dpadLeft),
            onSwipeRight: () => _send(RemoteKeyCode.dpadRight),
            onTap: () => _send(RemoteKeyCode.dpadCenter),
          ),
        ],
      ),
    );
  }

  Widget _buildKeyboardTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Keyboard TV',
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 5),
          const Text(
            'Ketik dari HP dan kirim teks ke kolom input yang sedang aktif di TV.',
            style: TextStyle(color: Colors.white60, height: 1.4),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: panel,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white10),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(Icons.keyboard_rounded, color: accent),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Input teks',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    Switch.adaptive(
                      value: _liveKeyboard,
                      activeColor: accent,
                      onChanged: (value) async {
                        _keyboardTimer?.cancel();
                        // Switching Live off must not erase text already sent to
                        // the TV. Keep the synchronization baseline for later edits.
                        setState(() => _liveKeyboard = value);
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setBool('live_keyboard', value);
                        if (value && _textController.text.isNotEmpty) {
                          await _applyKeyboardText(_textController.text);
                        }
                      },
                    ),
                    const Text('Live', style: TextStyle(color: Colors.white70)),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _textController,
                  focusNode: _keyboardFocus,
                  minLines: 3,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.send,
                  onChanged: _liveType,
                  onSubmitted: (_) => _confirmKeyboardInput(),
                  decoration: InputDecoration(
                    hintText: _connected
                        ? 'Tulis sesuatu untuk TV...'
                        : 'Hubungkan TV untuk mulai mengetik',
                    prefixIcon: const Icon(Icons.edit_rounded),
                    suffixIcon: IconButton(
                      tooltip: 'Hapus teks',
                      onPressed: () {
                        _textController.clear();
                        if (_liveKeyboard) _liveType('');
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _keyboardBackspace,
                        icon: const Icon(Icons.backspace_outlined),
                        label: const Text('Backspace'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: _sendKeyboardText,
                        icon: const Icon(Icons.send_rounded),
                        label: const Text('Kirim ke TV'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Tips: buka kolom pencarian di TV terlebih dahulu. Mode Live mengirim perubahan teks saat kamu mengetik.',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _sectionTitle('TOMBOL CEPAT'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _SquareControl(
                  icon: Icons.keyboard_return_rounded,
                  label: 'ENTER',
                  onTap: _confirmKeyboardInput,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SquareControl(
                  icon: Icons.arrow_back_rounded,
                  label: 'BACK',
                  onTap: () => _send(RemoteKeyCode.back),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SquareControl(
                  icon: Icons.space_bar_rounded,
                  label: 'SPACE',
                  onTap: () => _insertKeyboardText(' '),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _sectionTitle('NUMPAD'),
          const SizedBox(height: 10),
          _NumberPad(
            onNumber: (number) => _send(_numberKey(number)),
            onBackspace: _keyboardBackspace,
            onEnter: _confirmKeyboardInput,
          ),
        ],
      ),
    );
  }

  RemoteKeyCode _numberKey(int number) {
    switch (number) {
      case 0:
        return RemoteKeyCode.key0;
      case 1:
        return RemoteKeyCode.key1;
      case 2:
        return RemoteKeyCode.key2;
      case 3:
        return RemoteKeyCode.key3;
      case 4:
        return RemoteKeyCode.key4;
      case 5:
        return RemoteKeyCode.key5;
      case 6:
        return RemoteKeyCode.key6;
      case 7:
        return RemoteKeyCode.key7;
      case 8:
        return RemoteKeyCode.key8;
      default:
        return RemoteKeyCode.key9;
    }
  }

  Widget _buildAppsTab() {
    final apps = <_TvAppShortcut>[
      _TvAppShortcut(
        'YouTube',
        'com.google.android.youtube.tv',
        Icons.smart_display_rounded,
      ),
      _TvAppShortcut(
        'Netflix',
        'com.netflix.ninja',
        Icons.movie_filter_rounded,
      ),
      _TvAppShortcut(
        'Prime Video',
        'com.amazon.amazonvideo.livingroom',
        Icons.play_circle_fill_rounded,
      ),
      _TvAppShortcut(
        'Disney+',
        'com.disney.disneyplus',
        Icons.auto_awesome_rounded,
      ),
      _TvAppShortcut(
        'Spotify',
        'com.spotify.tv.android',
        Icons.music_note_rounded,
      ),
      _TvAppShortcut('Play Store', 'com.android.vending', Icons.shop_rounded),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Aplikasi TV',
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 5),
          const Text(
            'Pintasan membuka aplikasi populer di TV.',
            style: TextStyle(color: Colors.white60),
          ),
          const SizedBox(height: 18),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: apps.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.55,
            ),
            itemBuilder: (context, index) {
              final app = apps[index];
              return InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _launchApp(app.packageName),
                child: Ink(
                  decoration: BoxDecoration(
                    color: panel,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(app.icon, size: 32, color: accent),
                      const SizedBox(height: 9),
                      Text(
                        app.name,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 22),
          _sectionTitle('PERINTAH SISTEM'),
          const SizedBox(height: 10),
          Wrap(
            spacing: 9,
            runSpacing: 9,
            children: [
              _SystemChip(
                'Info',
                Icons.info_outline_rounded,
                () => _send(RemoteKeyCode.info),
              ),
              _SystemChip(
                'Guide',
                Icons.menu_book_rounded,
                () => _send(RemoteKeyCode.guide),
              ),
              _SystemChip(
                'Settings',
                Icons.settings_rounded,
                () => _send(RemoteKeyCode.settings),
              ),
              _SystemChip(
                'Input',
                Icons.input_rounded,
                () => _send(RemoteKeyCode.tvInput),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _EmptyPanel(
            icon: Icons.tips_and_updates_outlined,
            title: 'Catatan kompatibilitas',
            subtitle:
                'Pintasan aplikasi hanya akan bekerja jika aplikasi tersebut terpasang dan mendukung pembukaan lewat Android TV Remote.',
          ),
        ],
      ),
    );
  }

  Future<void> _showSettings() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: panel,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, updateSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 26),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Sistem & pengaturan',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Atur perilaku aplikasi Paduka Rezz TV Remote.',
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  const SizedBox(height: 14),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _autoReconnect,
                    activeColor: accent,
                    title: const Text('Sambung otomatis'),
                    subtitle: const Text(
                      'Coba sambungkan ke TV terakhir saat aplikasi dibuka.',
                    ),
                    onChanged: (value) async {
                      setState(() => _autoReconnect = value);
                      updateSheet(() {});
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool('auto_reconnect', value);
                    },
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _hapticsEnabled,
                    activeColor: accent,
                    title: const Text('Getaran tombol'),
                    subtitle: const Text(
                      'Getaran ringan saat mengirim perintah remote.',
                    ),
                    onChanged: (value) async {
                      setState(() => _hapticsEnabled = value);
                      updateSheet(() {});
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool('haptics_enabled', value);
                    },
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _liveKeyboard,
                    activeColor: accent,
                    title: const Text('Keyboard Live'),
                    subtitle: const Text(
                      'Kirim perubahan teks ke TV saat mengetik.',
                    ),
                    onChanged: (value) async {
                      _keyboardTimer?.cancel();
                      setState(() => _liveKeyboard = value);
                      updateSheet(() {});
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool('live_keyboard', value);
                      if (value && _textController.text.isNotEmpty) {
                        await _applyKeyboardText(_textController.text);
                      }
                    },
                  ),
                  const Divider(height: 22, color: Colors.white12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.monitor_heart_outlined,
                      color: accent,
                    ),
                    title: const Text('Diagnostik koneksi'),
                    subtitle: const Text(
                      'Lihat protokol, perangkat, dan status sesi.',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _showDiagnostics();
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.dashboard_customize_rounded,
                      color: accent,
                    ),
                    title: const Text('Quick Settings Tile'),
                    subtitle: const Text(
                      'Tambahkan pintasan remote ke panel notifikasi Android.',
                    ),
                    trailing: const Icon(Icons.add_circle_outline_rounded),
                    onTap: () async {
                      try {
                        final result = await _discoveryChannel
                            .invokeMethod<Object?>(
                              'requestAddQuickSettingsTile',
                            );
                        if (!context.mounted) return;
                        Navigator.pop(sheetContext);
                        if (result == 'unsupported') {
                          _showMessage(
                            'Quick Settings Tile memerlukan Android 7.0 atau lebih baru.',
                          );
                        } else if (result == 'manual') {
                          _showMessage(
                            'Buka panel notifikasi → Edit → cari Paduka Rezz TV Remote → Tambahkan.',
                          );
                        } else if (result is int &&
                            (result == 1 || result == 2)) {
                          _showMessage(
                            result == 2
                                ? 'Tile Quick Settings berhasil ditambahkan.'
                                : 'Tile Quick Settings sudah tersedia.',
                          );
                        } else {
                          _showMessage(
                            'Permintaan tile tidak disetujui atau tidak tersedia. Tambahkan lewat Edit Quick Settings.',
                          );
                        }
                      } on PlatformException catch (error) {
                        _reportError(error, 'Quick Settings Tile gagal');
                      } on MissingPluginException {
                        _showMessage(
                          'Fitur tile tidak tersedia pada build ini. Gunakan menu Edit Quick Settings.',
                        );
                      }
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.privacy_tip_outlined,
                      color: accent,
                    ),
                    title: const Text('Izin & privasi'),
                    subtitle: const Text(
                      'Akses internet, status jaringan, Wi-Fi, dan multicast dipakai untuk menemukan serta mengontrol TV di jaringan lokal. Aplikasi tidak meminta akses lokasi, kamera, mikrofon, atau Bluetooth.',
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.info_outline_rounded,
                      color: accent,
                    ),
                    title: const Text('Tentang aplikasi'),
                    subtitle: Text('$appName · versi $appVersion'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      showAboutDialog(
                        context: context,
                        applicationName: appName,
                        applicationVersion: appVersionLabel,
                        applicationLegalese:
                            'Dibuat untuk kontrol Android TV melalui jaringan lokal.',
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showDiagnostics() async {
    _manager.setDevice(
      _activeDeviceId == null ? '' : _activeDeviceName,
      _activeDeviceHost,
    );
    SavedDevice? target;
    for (final saved in _savedDevices) {
      if (saved.id == _activeDeviceId) {
        target = saved;
        break;
      }
    }
    final retryTarget = target;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DiagnosticsPage(
          manager: _manager,
          onRetry: retryTarget == null
              ? null
              : () => _connectSaved(retryTarget),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) => Align(
    alignment: Alignment.centerLeft,
    child: Text(
      title,
      style: const TextStyle(
        color: Colors.white54,
        fontSize: 11,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.5,
      ),
    ),
  );

  Future<void> _showSavedDevices() async {
    await _loadSavedDevices();
    if (!mounted) return;

    final sortedDevices = List<SavedDevice>.of(_savedDevices)
      ..sort((a, b) {
        final aFavorite = _favoriteDeviceIds.contains(a.id);
        final bFavorite = _favoriteDeviceIds.contains(b.id);
        if (aFavorite != bFavorite) return aFavorite ? -1 : 1;
        final aName = a.renamed.isNotEmpty ? a.renamed : a.name;
        final bName = b.renamed.isNotEmpty ? b.renamed : b.name;
        return aName.toLowerCase().compareTo(bName.toLowerCase());
      });
    final recentHistory = _deviceHistory.take(8).toList(growable: false);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: panel,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, updateSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
            child: SizedBox(
              height: MediaQuery.of(sheetContext).size.height * 0.78,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Perangkat tersimpan',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Favorit ditampilkan lebih dahulu. Satu TV dapat aktif pada satu waktu.',
                    style: TextStyle(color: Colors.white60),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView(
                      children: [
                        if (sortedDevices.isEmpty)
                          _EmptyPanel(
                            icon: Icons.devices_other_rounded,
                            title: 'Belum ada perangkat',
                            subtitle:
                                'Cari TV dan selesaikan pairing untuk menyimpannya.',
                            action: TextButton.icon(
                              onPressed: () {
                                Navigator.pop(sheetContext);
                                _discoverDevices();
                              },
                              icon: const Icon(Icons.search_rounded),
                              label: const Text('Cari TV'),
                            ),
                          )
                        else ...[
                          for (final device in sortedDevices)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: panelSoft,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: ListTile(
                                  leading: const CircleAvatar(
                                    backgroundColor: Color(0xFF1D3845),
                                    child: Icon(
                                      Icons.tv_rounded,
                                      color: accent,
                                    ),
                                  ),
                                  title: Text(
                                    device.renamed.isNotEmpty
                                        ? device.renamed
                                        : device.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${device.host ?? 'IP belum diketahui'} • ${device.isPaired ? 'Paired' : 'Belum paired'}',
                                  ),
                                  onTap: () {
                                    Navigator.pop(sheetContext);
                                    _connectSaved(device);
                                  },
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip:
                                            _favoriteDeviceIds.contains(
                                              device.id,
                                            )
                                            ? 'Hapus dari favorit'
                                            : 'Jadikan favorit',
                                        onPressed: () async {
                                          await _toggleFavorite(device);
                                          if (sheetContext.mounted)
                                            updateSheet(() {});
                                        },
                                        icon: Icon(
                                          _favoriteDeviceIds.contains(device.id)
                                              ? Icons.star_rounded
                                              : Icons.star_border_rounded,
                                          color:
                                              _favoriteDeviceIds.contains(
                                                device.id,
                                              )
                                              ? const Color(0xFFFFC857)
                                              : Colors.white54,
                                        ),
                                      ),
                                      PopupMenuButton<String>(
                                        onSelected: (value) {
                                          if (value == 'rename')
                                            _renameDevice(device);
                                          if (value == 'remove')
                                            _removeDevice(device);
                                        },
                                        itemBuilder: (context) => const [
                                          PopupMenuItem(
                                            value: 'rename',
                                            child: Text('Ubah nama'),
                                          ),
                                          PopupMenuItem(
                                            value: 'remove',
                                            child: Text('Hapus pairing'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                        if (recentHistory.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          const Text(
                            'RIWAYAT KONEKSI',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final entry in recentHistory)
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                Icons.history_rounded,
                                color: Colors.white54,
                              ),
                              title: Text(
                                entry.deviceName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                '${_formatHistoryTime(entry.lastConnectedAt)} • ${entry.connectionCount} koneksi',
                              ),
                              trailing: entry.host == null
                                  ? null
                                  : Text(
                                      entry.host!,
                                      style: const TextStyle(
                                        color: Colors.white38,
                                        fontSize: 10,
                                      ),
                                    ),
                            ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () async {
                                await _deviceStore?.clearHistory();
                                if (!mounted) return;
                                setState(
                                  () => _deviceHistory = <DeviceHistoryEntry>[],
                                );
                                if (sheetContext.mounted)
                                  Navigator.pop(sheetContext);
                                _showMessage('Riwayat koneksi dihapus.');
                              },
                              child: const Text('Hapus riwayat'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _discoverDevices();
                      },
                      icon: const Icon(Icons.wifi_find_rounded),
                      label: const Text('Cari perangkat baru'),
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

class _DashboardMetric extends StatelessWidget {
  const _DashboardMetric({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 11),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 19),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(color: Colors.white54, fontSize: 9),
          ),
        ],
      ),
    );
  }
}

class _DashboardAction extends StatelessWidget {
  const _DashboardAction({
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
    return Material(
      color: panel,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: Colors.white10),
          ),
          child: Row(
            children: [
              Container(
                width: 39,
                height: 39,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: accent, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 9,
                        color: Colors.white54,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TvAppShortcut {
  const _TvAppShortcut(this.name, this.packageName, this.icon);
  final String name;
  final String packageName;
  final IconData icon;
}

class _ConnectionCard extends StatelessWidget {
  const _ConnectionCard({
    required this.connected,
    required this.connecting,
    required this.title,
    required this.host,
    required this.onTap,
    this.onDisconnect,
  });

  final bool connected;
  final bool connecting;
  final String title;
  final String host;
  final VoidCallback onTap;
  final VoidCallback? onDisconnect;

  @override
  Widget build(BuildContext context) {
    final color = connected ? accent : Colors.orangeAccent;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
      child: Material(
        color: panel,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.tv_rounded, color: color, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: connecting ? Colors.orangeAccent : color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            connecting
                                ? 'Menyambungkan...'
                                : connected
                                ? 'Terhubung${host.isNotEmpty ? ' • $host' : ''}'
                                : 'Belum terhubung • Ketuk untuk memilih TV',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (connecting)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else if (connected)
                  IconButton(
                    onPressed: onDisconnect,
                    tooltip: 'Putuskan',
                    icon: const Icon(
                      Icons.link_off_rounded,
                      color: Colors.white60,
                    ),
                  )
                else
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.white54,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Dpad extends StatelessWidget {
  const _Dpad({
    required this.onUp,
    required this.onDown,
    required this.onLeft,
    required this.onRight,
    required this.onCenter,
    required this.onHoldUp,
    required this.onHoldDown,
    required this.onHoldLeft,
    required this.onHoldRight,
    required this.onReleaseUp,
    required this.onReleaseDown,
    required this.onReleaseLeft,
    required this.onReleaseRight,
  });

  final VoidCallback onUp, onDown, onLeft, onRight, onCenter;
  final VoidCallback onHoldUp, onHoldDown, onHoldLeft, onHoldRight;
  final VoidCallback onReleaseUp, onReleaseDown, onReleaseLeft, onReleaseRight;

  Widget _key(
    IconData icon,
    VoidCallback tap,
    VoidCallback hold,
    VoidCallback release, {
    double size = 66,
  }) {
    return GestureDetector(
      onTap: tap,
      onLongPressStart: (_) => hold(),
      onLongPressEnd: (_) => release(),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: panelSoft,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white10),
        ),
        child: Icon(icon, color: Colors.white, size: 29),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 258,
      height: 258,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1420),
        borderRadius: BorderRadius.circular(34),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        children: [
          _key(Icons.keyboard_arrow_up_rounded, onUp, onHoldUp, onReleaseUp),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _key(
                Icons.keyboard_arrow_left_rounded,
                onLeft,
                onHoldLeft,
                onReleaseLeft,
              ),
              GestureDetector(
                onTap: onCenter,
                child: Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [accent, Color(0xFF168E9C)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.24),
                        blurRadius: 20,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.circle,
                    color: Colors.white,
                    size: 15,
                  ),
                ),
              ),
              _key(
                Icons.keyboard_arrow_right_rounded,
                onRight,
                onHoldRight,
                onReleaseRight,
              ),
            ],
          ),
          const Spacer(),
          _key(
            Icons.keyboard_arrow_down_rounded,
            onDown,
            onHoldDown,
            onReleaseDown,
          ),
        ],
      ),
    );
  }
}

class _Touchpad extends StatelessWidget {
  const _Touchpad({
    required this.onSwipeUp,
    required this.onSwipeDown,
    required this.onSwipeLeft,
    required this.onSwipeRight,
    required this.onTap,
  });
  final VoidCallback onSwipeUp, onSwipeDown, onSwipeLeft, onSwipeRight, onTap;

  @override
  Widget build(BuildContext context) {
    Offset? start;
    return GestureDetector(
      onTap: onTap,
      onPanStart: (details) => start = details.localPosition,
      onPanEnd: (details) {
        if (start == null) return;
        final delta = details.localPosition - start!;
        if (delta.distance < 18) return;
        if (delta.dx.abs() > delta.dy.abs()) {
          delta.dx > 0 ? onSwipeRight() : onSwipeLeft();
        } else {
          delta.dy > 0 ? onSwipeDown() : onSwipeUp();
        }
      },
      child: Container(
        width: double.infinity,
        height: 116,
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white10),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.gesture_rounded, color: accent, size: 27),
            SizedBox(height: 6),
            Text(
              'Geser untuk navigasi • Ketuk untuk OK',
              style: TextStyle(color: Colors.white60, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _SquareControl extends StatelessWidget {
  const _SquareControl({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = accent,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(17),
      child: Ink(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: Colors.white10),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 21),
            const SizedBox(height: 7),
            Text(
              label,
              style: const TextStyle(
                fontSize: 9,
                color: Colors.white70,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundControl extends StatelessWidget {
  const _RoundControl({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlighted = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: highlighted ? accent.withValues(alpha: 0.18) : panel,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: highlighted
                    ? accent.withValues(alpha: 0.55)
                    : Colors.white10,
              ),
            ),
            child: Icon(
              icon,
              color: highlighted ? accent : Colors.white,
              size: 27,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9,
              color: Colors.white60,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
            ),
          ),
        ],
      ),
    );
  }
}

class _MediaButton extends StatelessWidget {
  const _MediaButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.emphasized = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Column(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: emphasized ? accent.withValues(alpha: 0.18) : panel,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: emphasized ? accent : Colors.white10,
                  ),
                ),
                child: Icon(
                  icon,
                  color: emphasized ? accent : Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 8, color: Colors.white60),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VerticalControl extends StatelessWidget {
  const _VerticalControl({
    required this.title,
    required this.topIcon,
    required this.bottomIcon,
    required this.middleIcon,
    required this.onTop,
    required this.onBottom,
    required this.onMiddle,
    required this.middleLabel,
  });
  final String title;
  final IconData topIcon, bottomIcon, middleIcon;
  final VoidCallback onTop, onBottom, onMiddle;
  final String middleLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 10,
              letterSpacing: 1,
              color: Colors.white54,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton.filledTonal(
                onPressed: onTop,
                icon: Icon(topIcon),
                style: IconButton.styleFrom(backgroundColor: panelSoft),
              ),
              IconButton(
                onPressed: onMiddle,
                icon: Icon(middleIcon, color: accent),
                tooltip: middleLabel,
              ),
              IconButton.filledTonal(
                onPressed: onBottom,
                icon: Icon(bottomIcon),
                style: IconButton.styleFrom(backgroundColor: panelSoft),
              ),
            ],
          ),
          Text(
            middleLabel,
            style: const TextStyle(fontSize: 8, color: Colors.white38),
          ),
        ],
      ),
    );
  }
}

class _NumberPad extends StatelessWidget {
  const _NumberPad({
    required this.onNumber,
    required this.onBackspace,
    required this.onEnter,
  });
  final ValueChanged<int> onNumber;
  final VoidCallback onBackspace;
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 12,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 9,
        mainAxisSpacing: 9,
        childAspectRatio: 2.15,
      ),
      itemBuilder: (context, index) {
        if (index == 9 || index == 11) {
          final isBackspace = index == 9;
          return OutlinedButton(
            onPressed: isBackspace ? onBackspace : onEnter,
            style: OutlinedButton.styleFrom(
              backgroundColor: panel,
              side: const BorderSide(color: Colors.white10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Icon(
              isBackspace
                  ? Icons.backspace_outlined
                  : Icons.keyboard_return_rounded,
            ),
          );
        }
        final number = index == 10 ? 0 : index + 1;
        return OutlinedButton(
          onPressed: () => onNumber(number),
          style: OutlinedButton.styleFrom(
            backgroundColor: panel,
            side: const BorderSide(color: Colors.white10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Text(
            '$number',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        );
      },
    );
  }
}

class _SystemChip extends StatelessWidget {
  const _SystemChip(this.label, this.icon, this.onTap);
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      onPressed: onTap,
      avatar: Icon(icon, color: accent, size: 17),
      label: Text(label),
      backgroundColor: panel,
      side: const BorderSide(color: Colors.white10),
    );
  }
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });
  final IconData icon;
  final String title, subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: panelSoft.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        children: [
          Icon(icon, size: 30, color: accent),
          const SizedBox(height: 8),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 5),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 8), action!],
        ],
      ),
    );
  }
}
