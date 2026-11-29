import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// A privacy-conscious record of a connection made by this installation.
/// Pairing certificates and protocol secrets are never stored in this model.
class DeviceHistoryEntry {
  const DeviceHistoryEntry({
    required this.deviceId,
    required this.deviceName,
    required this.lastConnectedAt,
    required this.connectionCount,
    this.host,
  });

  final String deviceId;
  final String deviceName;
  final String? host;
  final DateTime lastConnectedAt;
  final int connectionCount;

  Map<String, Object?> toJson() => <String, Object?>{
    'deviceId': deviceId,
    'deviceName': deviceName,
    'host': host,
    'lastConnectedAt': lastConnectedAt.toIso8601String(),
    'connectionCount': connectionCount,
  };

  static DeviceHistoryEntry? fromJson(Object? value) {
    if (value is! Map) return null;
    final id = value['deviceId'];
    final name = value['deviceName'];
    final timestamp = value['lastConnectedAt'];
    final count = value['connectionCount'];
    if (id is! String ||
        id.trim().isEmpty ||
        name is! String ||
        timestamp is! String ||
        count is! int) {
      return null;
    }

    final parsedTime = DateTime.tryParse(timestamp);
    if (parsedTime == null || count < 1) return null;
    final rawHost = value['host'];
    return DeviceHistoryEntry(
      deviceId: id,
      deviceName: name,
      host: rawHost is String && rawHost.isNotEmpty ? rawHost : null,
      lastConnectedAt: parsedTime,
      connectionCount: count,
    );
  }
}

/// Persists non-secret device metadata independently from the remote protocol
/// library. The library remains the owner of pairing certificates and devices.
class DeviceManagerStore {
  DeviceManagerStore(this._preferences);

  static const String _favoritesKey = 'device_favorite_ids_v1';
  static const String _historyKey = 'device_connection_history_v1';
  static const int maxHistoryEntries = 25;

  final SharedPreferences _preferences;

  Set<String> loadFavoriteIds() {
    final stored =
        _preferences.getStringList(_favoritesKey) ?? const <String>[];
    return stored.where((id) => id.trim().isNotEmpty).toSet();
  }

  Future<void> setFavorite(String deviceId, bool favorite) async {
    final id = deviceId.trim();
    if (id.isEmpty) return;
    final favorites = loadFavoriteIds();
    if (favorite) {
      favorites.add(id);
    } else {
      favorites.remove(id);
    }
    await _preferences.setStringList(_favoritesKey, favorites.toList()..sort());
  }

  List<DeviceHistoryEntry> loadHistory() {
    final raw = _preferences.getString(_historyKey);
    if (raw == null || raw.isEmpty) return const <DeviceHistoryEntry>[];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const <DeviceHistoryEntry>[];
      final entries = decoded
          .map(DeviceHistoryEntry.fromJson)
          .whereType<DeviceHistoryEntry>()
          .toList(growable: false);
      entries.sort((a, b) => b.lastConnectedAt.compareTo(a.lastConnectedAt));
      return entries.take(maxHistoryEntries).toList(growable: false);
    } on FormatException {
      // Corrupt optional history must never prevent remote control startup.
      return const <DeviceHistoryEntry>[];
    }
  }

  Future<void> recordConnection({
    required String deviceId,
    required String deviceName,
    String? host,
    DateTime? connectedAt,
  }) async {
    final id = deviceId.trim();
    if (id.isEmpty) return;

    final now = connectedAt ?? DateTime.now();
    final previous = loadHistory();
    final existing = previous.where((entry) => entry.deviceId == id);
    final oldEntry = existing.isEmpty ? null : existing.first;
    final next = <DeviceHistoryEntry>[
      DeviceHistoryEntry(
        deviceId: id,
        deviceName: deviceName.trim().isEmpty
            ? 'Android TV'
            : deviceName.trim(),
        host: host == null || host.trim().isEmpty
            ? oldEntry?.host
            : host.trim(),
        lastConnectedAt: now,
        connectionCount: (oldEntry?.connectionCount ?? 0) + 1,
      ),
      ...previous.where((entry) => entry.deviceId != id),
    ]..sort((a, b) => b.lastConnectedAt.compareTo(a.lastConnectedAt));

    await _preferences.setString(
      _historyKey,
      jsonEncode(
        next.take(maxHistoryEntries).map((entry) => entry.toJson()).toList(),
      ),
    );
  }

  Future<void> removeDevice(String deviceId) async {
    final id = deviceId.trim();
    if (id.isEmpty) return;
    await setFavorite(id, false);
    final remaining = loadHistory().where((entry) => entry.deviceId != id);
    await _preferences.setString(
      _historyKey,
      jsonEncode(remaining.map((entry) => entry.toJson()).toList()),
    );
  }

  Future<void> clearHistory() async {
    await _preferences.remove(_historyKey);
  }
}
