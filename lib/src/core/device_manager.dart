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
        id.trim().length > 256 ||
        name is! String ||
        timestamp is! String ||
        count is! int) {
      return null;
    }

    final parsedTime = DateTime.tryParse(timestamp);
    if (parsedTime == null || count < 1) return null;
    final rawHost = value['host'];
    final trimmedName = name.trim();
    final safeName = trimmedName.isEmpty
        ? 'Android TV'
        : trimmedName.substring(
            0,
            trimmedName.length.clamp(0, DeviceManagerStore.maxDeviceNameLength).toInt(),
          );
    final host = rawHost is String ? rawHost.trim() : '';
    return DeviceHistoryEntry(
      deviceId: id.trim(),
      deviceName: safeName,
      host: host.isEmpty
          ? null
          : host.substring(
              0,
              host.length.clamp(0, DeviceManagerStore.maxHostLength).toInt(),
            ),
      lastConnectedAt: parsedTime,
      connectionCount: count.clamp(1, 2147483647).toInt(),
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
  static const int maxFavoriteEntries = 100;
  static const int maxDeviceNameLength = 120;
  static const int maxHostLength = 253;

  final SharedPreferences _preferences;

  Set<String> loadFavoriteIds() {
    try {
      final stored =
          _preferences.getStringList(_favoritesKey) ?? const <String>[];
      return stored
          .map((id) => id.trim())
          .where((id) => id.isNotEmpty && id.length <= 256)
          .take(maxFavoriteEntries)
          .toSet();
    } catch (_) {
      // A malformed optional favorite list must not block app startup.
      return <String>{};
    }
  }

  Future<void> setFavorite(String deviceId, bool favorite) async {
    final id = deviceId.trim();
    if (id.isEmpty) return;
    if (id.length > 256) {
      throw ArgumentError.value(deviceId, 'deviceId', 'Maksimal 256 karakter.');
    }
    final favorites = loadFavoriteIds();
    if (favorite) {
      if (!favorites.contains(id) && favorites.length >= maxFavoriteEntries) {
        throw StateError('Maksimal $maxFavoriteEntries perangkat dapat difavoritkan.');
      }
      favorites.add(id);
    } else {
      favorites.remove(id);
    }
    await _preferences.setStringList(_favoritesKey, favorites.toList()..sort());
  }

  List<DeviceHistoryEntry> loadHistory() {
    try {
      final raw = _preferences.getString(_historyKey);
      if (raw == null || raw.isEmpty || raw.length > 128 * 1024) {
        return const <DeviceHistoryEntry>[];
      }
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const <DeviceHistoryEntry>[];
      final entries = decoded
          .map(DeviceHistoryEntry.fromJson)
          .whereType<DeviceHistoryEntry>()
          .toList(growable: false);
      entries.sort((a, b) => b.lastConnectedAt.compareTo(a.lastConnectedAt));
      return entries.take(maxHistoryEntries).toList(growable: false);
    } catch (_) {
      // Corrupt or mistyped optional history must never prevent startup.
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
    if (id.length > 256) {
      throw ArgumentError.value(deviceId, 'deviceId', 'Maksimal 256 karakter.');
    }

    final now = connectedAt ?? DateTime.now();
    final trimmedName = deviceName.trim();
    final safeName = trimmedName.isEmpty
        ? 'Android TV'
        : trimmedName.substring(
            0,
            trimmedName.length.clamp(0, maxDeviceNameLength).toInt(),
          );
    final trimmedHost = host?.trim();
    final safeHost = trimmedHost == null || trimmedHost.isEmpty
        ? null
        : trimmedHost.substring(0, trimmedHost.length.clamp(0, maxHostLength).toInt());
    final previous = loadHistory();
    final existing = previous.where((entry) => entry.deviceId == id);
    final oldEntry = existing.isEmpty ? null : existing.first;
    final next = <DeviceHistoryEntry>[
      DeviceHistoryEntry(
        deviceId: id,
        deviceName: safeName,
        host: safeHost ?? oldEntry?.host,
        lastConnectedAt: now,
        connectionCount: ((oldEntry?.connectionCount ?? 0) + 1)
            .clamp(1, 2147483647)
            .toInt(),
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
