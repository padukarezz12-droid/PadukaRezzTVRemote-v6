import 'package:android_tv_remote/android_tv_remote.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paduka_rezz_tv_remote/src/device_center_page.dart';

void main() {
  testWidgets('shows connected device and management summaries', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DeviceCenterPage(
            connected: true,
            connecting: false,
            deviceName: 'TV Ruang Tamu',
            deviceHost: '192.168.1.20',
            savedDeviceCount: 3,
            favoriteCount: 2,
            historyCount: 7,
            lastAction: 'Terhubung ke TV Ruang Tamu',
            onDiscover: () {},
            onSavedDevices: () {},
            onDiagnostics: () {},
            onSettings: () {},
            onOpenRemote: () {},
            onOpenKeyboard: () {},
            onSend: (_) async {},
          ),
        ),
      ),
    );

    expect(find.text('Device Center'), findsOneWidget);
    expect(find.text('TV Ruang Tamu'), findsOneWidget);
    expect(find.text('192.168.1.20'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('ONLINE'), findsNWidgets(2));
  });

  testWidgets('quick control sends only the selected key', (tester) async {
    RemoteKeyCode? sentKey;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DeviceCenterPage(
            connected: true,
            connecting: false,
            deviceName: 'TV Test',
            deviceHost: '',
            savedDeviceCount: 1,
            favoriteCount: 0,
            historyCount: 1,
            lastAction: 'Ready',
            onDiscover: () {},
            onSavedDevices: () {},
            onDiagnostics: () {},
            onSettings: () {},
            onOpenRemote: () {},
            onOpenKeyboard: () {},
            onSend: (key) async => sentKey = key,
          ),
        ),
      ),
    );

    await tester.scrollUntilVisible(
      find.text('Home'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Home'));
    await tester.pump();
    expect(sentKey, RemoteKeyCode.home);
  });

  testWidgets('quick controls stay disabled while disconnected', (
    tester,
  ) async {
    RemoteKeyCode? sentKey;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DeviceCenterPage(
            connected: false,
            connecting: false,
            deviceName: 'Belum terhubung',
            deviceHost: '',
            savedDeviceCount: 0,
            favoriteCount: 0,
            historyCount: 0,
            lastAction: 'Belum ada aktivitas',
            onDiscover: () {},
            onSavedDevices: () {},
            onDiagnostics: () {},
            onSettings: () {},
            onOpenRemote: () {},
            onOpenKeyboard: () {},
            onSend: (key) async => sentKey = key,
          ),
        ),
      ),
    );

    await tester.scrollUntilVisible(
      find.text('Home'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    final homeButton = tester.widget<FilledButton>(
      find.ancestor(of: find.text('Home'), matching: find.byType(FilledButton)),
    );
    expect(homeButton.onPressed, isNull);
    expect(sentKey, isNull);
  });
}
