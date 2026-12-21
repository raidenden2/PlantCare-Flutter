import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:perawatan_tanaman/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    // Gunakan penyimpanan tiruan agar test tidak bergantung pada perangkat.
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets('PlantCareApp menampilkan halaman utama', (tester) async {
    await tester.pumpWidget(const PlantCareApp());

    // Tunggu proses load selesai tanpa menunggu animasi berulang berhenti.
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        break;
      }
    }

    // Uji elemen utama halaman, bukan nama tanaman contoh yang dapat
    // berbeda jika data tanaman sudah tersimpan.
    expect(find.text('Perawatan Tanaman'), findsOneWidget);
    expect(find.text('Halo, Plant Parent! 🌱'), findsOneWidget);
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Tanaman'), findsOneWidget);
    expect(find.text('Riwayat'), findsOneWidget);
  });
}
