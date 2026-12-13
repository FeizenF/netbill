import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:netbill/data/datasource/debug_seeder.dart';
import 'package:netbill/data/datasource/netbill_database.dart';
import 'package:netbill/main.dart';

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  int maxAttempts = 30,
}) async {
  for (var i = 0; i < maxAttempts; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await initializeDateFormatting('id_ID');
  });

  testWidgets(
    'App shows AuthScreen, logs in customer, switches tabs, logs out, and logs in admin without assertion errors',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      late Directory tempDir;
      late NetBillDatabase db;

      await tester.runAsync(() async {
        tempDir = await Directory.systemTemp.createTemp('netbill_widget_');
        db = NetBillDatabase(customPath: p.join(tempDir.path, 'widget.db'));
        await DebugSeeder.seedIfNeeded(db, forceInTest: true);
      });

      try {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(NetBillApp(database: db));
        await _pumpUntilFound(tester, find.text('Masuk ke akun Anda'));

        // Login sebagai pelanggan 1
        await tester.enterText(
          find.byType(TextFormField).at(0),
          '081234567801',
        );
        await tester.enterText(
          find.byType(TextFormField).at(1),
          'pelanggan123',
        );
        final loginBtn = find.widgetWithText(FilledButton, 'Masuk');
        await tester.ensureVisible(loginBtn);
        await tester.pump();
        await tester.tap(loginBtn);
        await tester.pump();

        await _pumpUntilFound(tester, find.text('Tagihan bulan ini'));
        expect(find.text('Rp225.000'), findsOneWidget);

        // Buka Notifikasi lalu kembali
        await tester.tap(find.byTooltip('Notifikasi'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await _pumpUntilFound(tester, find.text('Notifikasi'));
        await tester.tap(find.byType(BackButton));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // Pindah ke tab Tagihan -> Bantuan -> Akun
        await tester.tap(find.text('Tagihan'));
        await tester.pump();
        await _pumpUntilFound(tester, find.text('Tagihan & Pembayaran'));

        await tester.tap(find.text('Bantuan'));
        await tester.pump();
        await _pumpUntilFound(tester, find.text('Bantuan & Pengaduan'));

        await tester.tap(find.text('Akun'));
        await tester.pump();
        await _pumpUntilFound(tester, find.textContaining('NB-0001'));

        // Uji buka & tutup dialog Ubah nomor HP (regresi _dependents.isEmpty)
        final editPhoneTile = find.text('Ubah nomor HP');
        await tester.dragUntilVisible(
          editPhoneTile,
          find.byType(ListView).first,
          const Offset(0, -150),
        );
        await tester.pump();
        await tester.tap(editPhoneTile);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Nomor HP baru'), findsOneWidget);
        await tester.tap(find.widgetWithText(TextButton, 'Batal'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // Uji buka & tutup dialog Ubah kata sandi
        final editPassTile = find.text('Ubah kata sandi');
        await tester.dragUntilVisible(
          editPassTile,
          find.byType(ListView).first,
          const Offset(0, -150),
        );
        await tester.pump();
        await tester.tap(editPassTile);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Kata sandi saat ini'), findsOneWidget);
        await tester.tap(find.widgetWithText(TextButton, 'Batal'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // Scroll ke tombol Keluar dan logout
        final logoutBtn = find.text('Keluar dari akun');
        await tester.dragUntilVisible(
          logoutBtn,
          find.byType(ListView).first,
          const Offset(0, -150),
        );
        await tester.pump();
        await tester.tap(logoutBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.widgetWithText(FilledButton, 'Keluar'));
        await tester.pump();
        await _pumpUntilFound(tester, find.text('Masuk ke akun Anda'));

        // Login sebagai Admin
        await tester.enterText(find.byType(TextFormField).at(0), 'admin');
        await tester.enterText(find.byType(TextFormField).at(1), 'admin123');
        await tester.ensureVisible(find.widgetWithText(FilledButton, 'Masuk'));
        await tester.pump();
        await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
        await tester.pump();
        await _pumpUntilFound(tester, find.text('Admin NetBill'));

        // Buka Kelola Pelanggan lalu kembali
        await tester.tap(find.text('Kelola Pelanggan'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await _pumpUntilFound(tester, find.textContaining('Siti Aminah'));
        await tester.tap(find.byType(BackButton));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // Logout admin
        await tester.tap(find.byTooltip('Keluar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.widgetWithText(FilledButton, 'Keluar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await _pumpUntilFound(tester, find.text('Masuk ke akun Anda'));
      } finally {
        await tester.runAsync(() async {
          await db.close();
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });
      }
    },
  );
}
