import 'package:flutter/foundation.dart';

import 'app_error.dart';

/// App-level link state. Mapped from the remote library's state in one place.
enum LinkState { disconnected, connecting, pairing, connected, error }

/// What the UI is allowed to claim about the connection.
enum ConnectionStatus {
  connectedWifi,
  connecting,
  pairingRequired,
  disconnected,
  timeout,
  permissionRequired,
  unsupportedDevice,
  error,
}

extension ConnectionStatusLabel on ConnectionStatus {
  String get label {
    switch (this) {
      case ConnectionStatus.connectedWifi:
        return 'Terhubung via Wi-Fi';
      case ConnectionStatus.connecting:
        return 'Menghubungkan…';
      case ConnectionStatus.pairingRequired:
        return 'Pairing diperlukan';
      case ConnectionStatus.disconnected:
        return 'Terputus';
      case ConnectionStatus.timeout:
        return 'Koneksi timeout';
      case ConnectionStatus.permissionRequired:
        return 'Izin diperlukan';
      case ConnectionStatus.unsupportedDevice:
        return 'Perangkat tidak didukung';
      case ConnectionStatus.error:
        return 'Error koneksi';
    }
  }
}

/// Single source of truth for connection status and the error log.
///
/// Rule: [ConnectionStatus.connectedWifi] is only ever reported when the
/// underlying link state is [LinkState.connected].
class ConnectionManager extends ChangeNotifier {
  ConnectionManager({this.maxLogEntries = 50});

  final int maxLogEntries;
  final List<AppError> _errors = <AppError>[];

  LinkState _state = LinkState.disconnected;
  DateTime _stateChangedAt = DateTime.now();
  DateTime? _lastConnectedAt;
  bool _userInitiatedDisconnect = false;
  String deviceName = '';
  String deviceHost = '';

  LinkState get linkState => _state;
  DateTime? get lastConnectedAt => _lastConnectedAt;
  List<AppError> get errors => List<AppError>.unmodifiable(_errors);
  AppError? get lastError => _errors.isEmpty ? null : _errors.last;

  ConnectionStatus get status {
    switch (_state) {
      case LinkState.connected:
        return ConnectionStatus.connectedWifi;
      case LinkState.connecting:
        return ConnectionStatus.connecting;
      case LinkState.pairing:
        return ConnectionStatus.pairingRequired;
      case LinkState.error:
      case LinkState.disconnected:
        final err = lastError;
        if (err != null &&
            !err.time.isBefore(
              _stateChangedAt.subtract(const Duration(seconds: 30)),
            )) {
          switch (err.category) {
            case ErrorCategory.connection:
              if (err.code == errTimeout) return ConnectionStatus.timeout;
              break;
            case ErrorCategory.permission:
              return ConnectionStatus.permissionRequired;
            case ErrorCategory.protocol:
              return ConnectionStatus.unsupportedDevice;
            case ErrorCategory.pairing:
              return ConnectionStatus.pairingRequired;
            default:
              break;
          }
        }
        return _state == LinkState.error
            ? ConnectionStatus.error
            : ConnectionStatus.disconnected;
    }
  }

  bool _disposed = false;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void setDevice(String name, String host) {
    deviceName = name;
    deviceHost = host;
    notifyListeners();
  }

  /// Call right before a disconnect that the user asked for.
  void markUserDisconnect() => _userInitiatedDisconnect = true;

  void updateState(LinkState next, {DateTime? now}) {
    if (next == _state) return;
    final previous = _state;
    final time = now ?? DateTime.now();
    _state = next;
    _stateChangedAt = time;
    if (next == LinkState.connected) {
      _lastConnectedAt = time;
      _userInitiatedDisconnect = false;
    } else if (previous == LinkState.connected && !_userInitiatedDisconnect) {
      _addError(unexpectedDisconnectError(now: time));
    }
    if (next == LinkState.disconnected) _userInitiatedDisconnect = false;
    notifyListeners();
  }

  void recordError(AppError error) {
    _addError(error);
    notifyListeners();
  }

  void clearErrors() {
    _errors.clear();
    notifyListeners();
  }

  void _addError(AppError error) {
    if (maxLogEntries <= 0) return;
    _errors.add(error);
    if (_errors.length > maxLogEntries) {
      _errors.removeRange(0, _errors.length - maxLogEntries);
    }
  }
}
