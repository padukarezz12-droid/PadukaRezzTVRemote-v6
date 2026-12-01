import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:paduka_rezz_tv_remote/src/core/device_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences preferences;
  late DeviceManagerStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    preferences = await SharedPreferences.getInstance();
    store = DeviceManagerStore(preferences);
  });

  test('favorites are persisted and can be removed', () async {
    await store.setFavorite('tv-bedroom', true);
    await store.setFavorite('tv-living-room', true);
    expect(
      store.loadFavoriteIds(),
      containsAll(<String>['tv-bedroom', 'tv-living-room']),
    );

    await store.setFavorite('tv-bedroom', false);
    expect(store.loadFavoriteIds(), <String>{'tv-living-room'});
  });

  test('connection history updates last-connected time and count', () async {
    final firstTime = DateTime(2026, 11, 28, 20);
    final secondTime = DateTime(2026, 11, 29, 21);

    await store.recordConnection(
      deviceId: 'tv-1',
      deviceName: 'TV Kamar',
      host: '192.168.1.20',
      connectedAt: firstTime,
    );
    await store.recordConnection(
      deviceId: 'tv-1',
      deviceName: 'TV Kamar Baru',
      host: '192.168.1.21',
      connectedAt: secondTime,
    );

    final history = store.loadHistory();
    expect(history, hasLength(1));
    expect(history.single.deviceName, 'TV Kamar Baru');
    expect(history.single.host, '192.168.1.21');
    expect(history.single.connectionCount, 2);
    expect(history.single.lastConnectedAt, secondTime);
  });

  test('history is capped at the configured maximum', () async {
    for (var i = 0; i < DeviceManagerStore.maxHistoryEntries + 5; i++) {
      await store.recordConnection(
        deviceId: 'tv-$i',
        deviceName: 'TV $i',
        connectedAt: DateTime(2026, 11, 1).add(Duration(minutes: i)),
      );
    }

    expect(
      store.loadHistory(),
      hasLength(DeviceManagerStore.maxHistoryEntries),
    );
    expect(
      store.loadHistory().first.deviceId,
      'tv-${DeviceManagerStore.maxHistoryEntries + 4}',
    );
  });

  test('favorite metadata ignores blank and oversized identifiers', () async {
    await preferences.setStringList('device_favorite_ids_v1', <String>[
      'tv-1',
      '  ',
      List<String>.filled(257, 'x').join(),
      'tv-1',
    ]);
    expect(store.loadFavoriteIds(), <String>{'tv-1'});
  });

  test('history metadata bounds untrusted display strings', () async {
    await store.recordConnection(
      deviceId: 'tv-bounds',
      deviceName: List<String>.filled(200, 'T').join(),
      host: List<String>.filled(300, '1').join(),
    );
    final entry = store.loadHistory().single;
    expect(entry.deviceName.length, DeviceManagerStore.maxDeviceNameLength);
    expect(entry.host!.length, DeviceManagerStore.maxHostLength);
  });

  test('malformed optional history is ignored safely', () async {
    await preferences.setString(
      'device_connection_history_v1',
      '{not valid json',
    );
    expect(store.loadHistory(), isEmpty);
  });

  test('removing a device clears its favorite and history metadata', () async {
    await store.setFavorite('tv-1', true);
    await store.recordConnection(
      deviceId: 'tv-1',
      deviceName: 'TV 1',
      connectedAt: DateTime(2026, 11, 29),
    );

    await store.removeDevice('tv-1');
    expect(store.loadFavoriteIds(), isEmpty);
    expect(store.loadHistory(), isEmpty);
  });
}
