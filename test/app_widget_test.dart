import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paduka_rezz_tv_remote/src/app.dart';

void main() {
  testWidgets('startup error screen renders a safe recovery message', (
    tester,
  ) async {
    await tester.pumpWidget(
      const PadukaRezzApp(startupError: 'Koneksi storage gagal (E-INT-01)'),
    );

    expect(find.text('Inisialisasi aplikasi gagal'), findsOneWidget);
    expect(find.text('Koneksi storage gagal (E-INT-01)'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            (widget.data ?? '').startsWith('Tutup lalu buka kembali aplikasi.'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('application theme uses Material 3', (tester) async {
    await tester.pumpWidget(const PadukaRezzApp(startupError: 'Tes'));

    final context = tester.element(find.byType(Scaffold));
    expect(Theme.of(context).useMaterial3, isTrue);
  });
}
