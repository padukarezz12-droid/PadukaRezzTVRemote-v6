part of 'remote_home.dart';

/// Keeps Device Center composition separate from the connection implementation.
extension _RemoteHomeDeviceCenterBuilder on _RemoteHomeState {
  Widget _buildDeviceCenterTab() {
    final reconnectTarget = _lastSavedDevice;
    return DeviceCenterPage(
      connected: _connected,
      connecting: _isConnecting ||
          _connectionState == ConnState.connecting ||
          _connectionState == ConnState.pairing,
      discovering: _isDiscovering,
      canReconnect: !_connected && reconnectTarget != null,
      onReconnect: reconnectTarget == null
          ? null
          : () => _connectSaved(reconnectTarget),
      deviceName: _activeDeviceName,
      deviceHost: _activeDeviceHost,
      savedDeviceCount: _savedDevices.length,
      favoriteCount: _favoriteDeviceIds.length,
      historyCount: _deviceHistory.length,
      lastAction: _lastAction,
      onDiscover: _discoverDevices,
      onSavedDevices: _showSavedDevices,
      onDiagnostics: _showDiagnostics,
      onSettings: _showSettings,
      onOpenRemote: () => _selectTab(1),
      onOpenKeyboard: () => _selectTab(2),
      onSend: _send,
    );
  }
}
