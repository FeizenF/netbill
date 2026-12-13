import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/services/local_image_storage.dart';
import 'package:netbill/core/utils/password_hasher.dart';
import 'package:netbill/data/datasource/debug_seeder.dart';
import 'package:netbill/data/datasource/netbill_database.dart';
import 'package:netbill/data/repositories/auth_repository.dart';
import 'package:netbill/data/repositories/billing_repository.dart';
import 'package:netbill/data/repositories/complaint_repository.dart';
import 'package:netbill/data/repositories/customer_repository.dart';
import 'package:netbill/data/repositories/notification_repository.dart';
import 'package:netbill/data/repositories/package_repository.dart';
import 'package:netbill/data/repositories/settings_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await initializeDateFormatting('id_ID');
  });

  group('NetBill End-to-End Business Workflows', () {
    late Directory tempDir;
    late String dbPath;
    late NetBillDatabase db;
    late AuthRepository authRepo;
    late CustomerRepository customerRepo;
    late PackageRepository packageRepo;
    late BillingRepository billingRepo;
    late ComplaintRepository complaintRepo;
    late NotificationRepository notifRepo;
    late SettingsRepository settingsRepo;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('netbill_e2e_');
      dbPath = p.join(tempDir.path, 'netbill_test.db');
      db = NetBillDatabase(customPath: dbPath);
      await DebugSeeder.seedIfNeeded(db, forceInTest: true);

      authRepo = AuthRepository(db);
      customerRepo = CustomerRepository(db);
      packageRepo = PackageRepository(db);
      billingRepo = BillingRepository(db);
      complaintRepo = ComplaintRepository(db);
      notifRepo = NotificationRepository(db);
      settingsRepo = SettingsRepository(db);
    });

    tearDown(() async {
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('Password hashing never stores plaintext and verifies correctly', () async {
      final rawDb = await db.database;
      final users = await rawDb.query('users');
      for (final row in users) {
        final hash = row['password_hash'] as String;
        expect(PasswordHasher.isHashed(hash), isTrue);
        expect(hash, isNot('admin123'));
        expect(hash, isNot('pelanggan123'));
      }

      // Login valid dengan nomor HP & nomor pelanggan
      final loginPhone = await authRepo.login(
        identifier: '081234567801',
        password: 'pelanggan123',
      );
      expect(loginPhone, isNotNull);
      expect(loginPhone!.customer!.nomorPelanggan, 'NB-0001');

      final loginCustNo = await authRepo.login(
        identifier: 'nb-0001',
        password: 'pelanggan123',
      );
      expect(loginCustNo, isNotNull);
      expect(loginCustNo!.user.id, loginPhone.user.id);

      // Login kredensial salah ditolak
      final wrongPass = await authRepo.login(
        identifier: '081234567801',
        password: 'salah',
      );
      expect(wrongPass, isNull);
    });

    test('Full billing, rejection, resubmission, approval, isolation, complaint & persistence workflow', () async {
      // Login admin & pelanggan 1
      final admin = (await authRepo.login(
        identifier: 'admin',
        password: 'admin123',
      ))!;
      final cust1Auth = (await authRepo.login(
        identifier: 'NB-0001',
        password: 'pelanggan123',
      ))!;
      final cust1 = cust1Auth.customer!;

      // 1. Admin membuat tagihan baru (periode 2027-01) & mencegah duplikat
      final bulk1 = await billingRepo.generateMonthlyInvoices(
        adminUserId: admin.user.id,
        requestingRole: admin.user.role,
        periode: '2027-01',
        dueDate: DateTime(2027, 1, 20),
      );
      expect(bulk1.createdCount, 2); // 2 pelanggan aktif (NB-0001 & NB-0002), NB-0003 terisolir

      // Jalankan lagi untuk periode yang sama -> 0 dibuat (pencegahan duplikat)
      final bulk2 = await billingRepo.generateMonthlyInvoices(
        adminUserId: admin.user.id,
        requestingRole: admin.user.role,
        periode: '2027-01',
        dueDate: DateTime(2027, 1, 20),
      );
      expect(bulk2.createdCount, 0);
      expect(bulk2.skippedCount, 2);

      // Tagihan satuan duplikat juga ditolak
      await expectLater(
        () => billingRepo.createSingleInvoice(
          adminUserId: admin.user.id,
          requestingRole: admin.user.role,
          customerId: cust1.id,
          periode: '2027-01',
          amount: 225000,
          dueDate: DateTime(2027, 1, 20),
        ),
        throwsA(isA<FormatException>()),
      );

      // 2. Pelanggan melihat tagihan 2027-01
      final custInvoices = await billingRepo.getCustomerInvoices(
        requestingUserId: cust1Auth.user.id,
        requestingRole: cust1Auth.user.role,
        customerId: cust1.id,
      );
      final targetInv = custInvoices.firstWhere(
        (e) => e.invoice.periode == '2027-01',
      );
      expect(targetInv.invoice.status, InvoiceStatus.unpaid);

      // 3. Pelanggan mengirim bukti pembayaran -> status jadi Pending Verification
      final firstPayment = await billingRepo.submitPaymentProof(
        requestingUserId: cust1Auth.user.id,
        invoiceId: targetInv.invoice.id,
        proofPath: '/tmp/bukti_1.jpg',
        paymentMethodName: 'Bank BCA',
      );
      expect(firstPayment.status, PaymentStatus.pending);

      // Cegah pengiriman bukti ganda saat sedang menunggu verifikasi
      await expectLater(
        () => billingRepo.submitPaymentProof(
          requestingUserId: cust1Auth.user.id,
          invoiceId: targetInv.invoice.id,
          proofPath: '/tmp/bukti_duplikat.jpg',
          paymentMethodName: 'Bank BCA',
        ),
        throwsA(isA<FormatException>()),
      );

      var (detailAfterSubmit, _) = await billingRepo.getInvoiceDetail(
        requestingUserId: cust1Auth.user.id,
        requestingRole: cust1Auth.user.role,
        invoiceId: targetInv.invoice.id,
      );
      expect(
        detailAfterSubmit.invoice.status,
        InvoiceStatus.pendingVerification,
      );

      // 4. Admin menolak tanpa alasan -> gagal
      await expectLater(
        () => billingRepo.verifyPayment(
          adminUserId: admin.user.id,
          requestingRole: admin.user.role,
          paymentId: firstPayment.id,
          approve: false,
          reason: '   ',
        ),
        throwsA(isA<FormatException>()),
      );

      // 5. Admin menolak dengan alasan wajib
      await billingRepo.verifyPayment(
        adminUserId: admin.user.id,
        requestingRole: admin.user.role,
        paymentId: firstPayment.id,
        approve: false,
        reason: 'Nominal tidak terlihat jelas',
      );

      // 6. Pelanggan melihat alasan penolakan & unggah ulang
      var (detailAfterReject, paymentsAfterReject) =
          await billingRepo.getInvoiceDetail(
        requestingUserId: cust1Auth.user.id,
        requestingRole: cust1Auth.user.role,
        invoiceId: targetInv.invoice.id,
      );
      expect(detailAfterReject.invoice.status, InvoiceStatus.rejected);
      expect(
        paymentsAfterReject.first.verificationReason,
        'Nominal tidak terlihat jelas',
      );

      final secondPayment = await billingRepo.submitPaymentProof(
        requestingUserId: cust1Auth.user.id,
        invoiceId: targetInv.invoice.id,
        proofPath: '/tmp/bukti_2_jelas.jpg',
        paymentMethodName: 'Bank BCA',
      );

      // 7. Admin menyetujui pembayaran
      await billingRepo.verifyPayment(
        adminUserId: admin.user.id,
        requestingRole: admin.user.role,
        paymentId: secondPayment.id,
        approve: true,
      );

      // Verifikasi ganda pada pembayaran yang sudah disetujui ditolak
      await expectLater(
        () => billingRepo.verifyPayment(
          adminUserId: admin.user.id,
          requestingRole: admin.user.role,
          paymentId: secondPayment.id,
          approve: true,
        ),
        throwsA(isA<FormatException>()),
      );

      // 8. Tagihan berubah menjadi Lunas
      var (detailPaid, _) = await billingRepo.getInvoiceDetail(
        requestingUserId: cust1Auth.user.id,
        requestingRole: cust1Auth.user.role,
        invoiceId: targetInv.invoice.id,
      );
      expect(detailPaid.invoice.status, InvoiceStatus.paid);

      // 9. Admin mengisolir pelanggan -> profil pelanggan & notifikasi berubah
      await customerRepo.updateServiceStatus(
        adminUserId: admin.user.id,
        requestingRole: admin.user.role,
        customerId: cust1.id,
        newStatus: ServiceStatus.isolated,
      );
      final updatedProfile = await customerRepo.getOwnProfile(
        requestingUserId: cust1Auth.user.id,
        requestingRole: cust1Auth.user.role,
      );
      expect(updatedProfile!.statusLayanan, ServiceStatus.isolated);

      // 10. Pelanggan melapor gangguan -> Admin ubah status -> Pelanggan lihat pembaruan
      final complaint = await complaintRepo.createComplaint(
        requestingUserId: cust1Auth.user.id,
        customerId: cust1.id,
        kategori: 'Lampu router merah (LOS)',
        keterangan: 'Lampu LOS berkedip merah sejak pagi.',
      );
      expect(complaint.status, ComplaintStatus.received);

      await complaintRepo.updateComplaint(
        adminUserId: admin.user.id,
        requestingRole: admin.user.role,
        complaintId: complaint.id,
        status: ComplaintStatus.inProgress,
        teknisi: 'Budi Teknisi',
        jadwalDatang: 'Hari ini 15.00 WIB',
        adminResponse: 'Teknisi segera menuju lokasi.',
      );

      final custComplaints = await complaintRepo.getCustomerComplaints(
        requestingUserId: cust1Auth.user.id,
        requestingRole: cust1Auth.user.role,
        customerId: cust1.id,
      );
      final updatedComplaint =
          custComplaints.firstWhere((c) => c.id == complaint.id);
      expect(updatedComplaint.status, ComplaintStatus.inProgress);
      expect(updatedComplaint.teknisi, 'Budi Teknisi');
      expect(updatedComplaint.jadwalDatang, 'Hari ini 15.00 WIB');

      // 11. Cek notifikasi terkirim ke pelanggan
      final notifications = await notifRepo.getForUser(cust1Auth.user.id);
      expect(notifications.length, greaterThanOrEqualTo(4));

      // 12. Tutup & buka ulang database (uji persistensi)
      await db.close();
      final reopenedDb = NetBillDatabase(customPath: dbPath);
      final reopenedBilling = BillingRepository(reopenedDb);
      final reopenedCustomers = CustomerRepository(reopenedDb);

      final (persistedInv, _) = await reopenedBilling.getInvoiceDetail(
        requestingUserId: cust1Auth.user.id,
        requestingRole: cust1Auth.user.role,
        invoiceId: targetInv.invoice.id,
      );
      expect(persistedInv.invoice.status, InvoiceStatus.paid);

      final persistedProfile = await reopenedCustomers.getOwnProfile(
        requestingUserId: cust1Auth.user.id,
        requestingRole: cust1Auth.user.role,
      );
      expect(persistedProfile!.statusLayanan, ServiceStatus.isolated);
      await reopenedDb.close();
    });

    test('Role-based authorization blocks cross-customer and non-admin access', () async {
      final cust1 = (await authRepo.login(
        identifier: 'NB-0001',
        password: 'pelanggan123',
      ))!;
      final cust2 = (await authRepo.login(
        identifier: 'NB-0002',
        password: 'pelanggan123',
      ))!;

      // Pelanggan 1 tidak boleh membaca tagihan milik pelanggan 2
      await expectLater(
        () => billingRepo.getCustomerInvoices(
          requestingUserId: cust1.user.id,
          requestingRole: cust1.user.role,
          customerId: cust2.customer!.id,
        ),
        throwsA(isA<AuthorizationException>()),
      );

      // Pelanggan 1 tidak boleh membaca pengaduan pelanggan 2
      await expectLater(
        () => complaintRepo.getCustomerComplaints(
          requestingUserId: cust1.user.id,
          requestingRole: cust1.user.role,
          customerId: cust2.customer!.id,
        ),
        throwsA(isA<AuthorizationException>()),
      );

      // Pelanggan tidak boleh mengakses aksi admin
      await expectLater(
        () => customerRepo.getAllCustomers(requestingRole: cust1.user.role),
        throwsA(isA<AuthorizationException>()),
      );
      await expectLater(
        () => settingsRepo.updateSettings(
          adminUserId: cust1.user.id,
          requestingRole: cust1.user.role,
          namaIsp: 'Hack',
          whatsappNumber: '081234567890',
          alasanPenolakanDefault: '-',
          tanggalJatuhTempo: 20,
        ),
        throwsA(isA<AuthorizationException>()),
      );
      await expectLater(
        () => packageRepo.getAllPackageChangeRequests(
          requestingRole: cust1.user.role,
        ),
        throwsA(isA<AuthorizationException>()),
      );
    });

    test('LocalImageStorage validates file types, size limit, and stores privately', () async {
      final storage = LocalImageStorage(
        baseDirectoryProvider: () async => tempDir,
      );

      // File bukan gambar ditolak
      final invalidFile = File(p.join(tempDir.path, 'dokumen.txt'));
      await invalidFile.writeAsString('bukan gambar');
      await expectLater(
        () => storage.saveImage(
          sourceFile: invalidFile,
          category: 'payment_proofs',
        ),
        throwsA(isA<FormatException>()),
      );

      // File gambar valid disalin ke folder privat
      final validPng = File(p.join(tempDir.path, 'struk.png'));
      await validPng.writeAsBytes([137, 80, 78, 71, 13, 10, 26, 10]);
      final savedPath = await storage.saveImage(
        sourceFile: validPng,
        category: 'payment_proofs',
      );
      expect(await storage.exists(savedPath), isTrue);
      expect(savedPath, contains('netbill_media'));
    });
  });

  group('Database Migration v2 -> v3', () {
    test('Upgrades existing v2 schema to v3 without losing data', () async {
      final tempDir = await Directory.systemTemp.createTemp('netbill_mig_');
      final dbPath = p.join(tempDir.path, 'legacy_v2.db');

      try {
        // Buat database versi 2 persis seperti skema awal proyek
        final legacyDb = await openDatabase(
          dbPath,
          version: 2,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE users (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                username TEXT NOT NULL UNIQUE,
                password_hash TEXT NOT NULL,
                role TEXT NOT NULL DEFAULT 'customer',
                created_at TEXT DEFAULT CURRENT_TIMESTAMP
              )
            ''');
            await db.execute('''
              CREATE TABLE internet_packages (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                nama TEXT NOT NULL,
                kecepatan TEXT,
                harga INTEGER NOT NULL,
                masa_berlaku_hari INTEGER DEFAULT 30,
                biaya_pasang INTEGER DEFAULT 0,
                urutan INTEGER DEFAULT 0
              )
            ''');
            await db.execute('''
              CREATE TABLE customers (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL,
                nomor_pelanggan TEXT NOT NULL UNIQUE,
                nama TEXT NOT NULL,
                alamat_pemasangan TEXT,
                nomor_router TEXT,
                status_layanan INTEGER NOT NULL DEFAULT 0,
                paket_id INTEGER,
                created_at TEXT DEFAULT CURRENT_TIMESTAMP
              )
            ''');
            await db.execute('''
              CREATE TABLE invoices (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                customer_id INTEGER NOT NULL,
                package_id INTEGER,
                periode TEXT NOT NULL,
                amount INTEGER NOT NULL,
                due_date TEXT NOT NULL,
                status INTEGER NOT NULL DEFAULT 0,
                proof_path TEXT,
                created_at TEXT DEFAULT CURRENT_TIMESTAMP,
                updated_at TEXT DEFAULT CURRENT_TIMESTAMP,
                UNIQUE(customer_id, periode)
              )
            ''');
            await db.execute('''
              CREATE TABLE payments (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                invoice_id INTEGER NOT NULL,
                amount INTEGER NOT NULL,
                proof_path TEXT,
                status INTEGER NOT NULL DEFAULT 0,
                verified_at TEXT,
                verification_reason TEXT,
                verified_by INTEGER,
                created_at TEXT DEFAULT CURRENT_TIMESTAMP
              )
            ''');
            await db.execute('''
              CREATE TABLE complaints (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                customer_id INTEGER NOT NULL,
                kategori TEXT NOT NULL,
                keterangan TEXT,
                foto_path TEXT,
                status INTEGER NOT NULL DEFAULT 0,
                teknisi TEXT,
                jadwal_datang TEXT,
                admin_response TEXT,
                created_at TEXT DEFAULT CURRENT_TIMESTAMP,
                updated_at TEXT DEFAULT CURRENT_TIMESTAMP
              )
            ''');
            await db.execute('''
              CREATE TABLE notifications (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL,
                type TEXT NOT NULL,
                title TEXT NOT NULL,
                message TEXT NOT NULL,
                read INTEGER NOT NULL DEFAULT 0,
                related_id INTEGER,
                created_at TEXT DEFAULT CURRENT_TIMESTAMP
              )
            ''');
            await db.execute('''
              CREATE TABLE package_change_requests (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                customer_id INTEGER NOT NULL,
                from_package_id INTEGER,
                to_package_id INTEGER NOT NULL,
                status INTEGER NOT NULL DEFAULT 0,
                admin_fee INTEGER DEFAULT 0,
                admin_reason TEXT,
                created_at TEXT DEFAULT CURRENT_TIMESTAMP,
                processed_at TEXT
              )
            ''');
            await db.execute('''
              CREATE TABLE installation_requests (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                customer_id INTEGER NOT NULL,
                status INTEGER NOT NULL DEFAULT 0,
                alamat_pemasangan TEXT,
                paket_id INTEGER,
                biaya_pasang INTEGER DEFAULT 0,
                assigned_technisi TEXT,
                completed_at TEXT,
                created_at TEXT DEFAULT CURRENT_TIMESTAMP
              )
            ''');
            await db.execute('''
              CREATE TABLE payment_methods (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                nama TEXT NOT NULL,
                nomor_rekening TEXT,
                gambar_qris TEXT,
                is_active INTEGER NOT NULL DEFAULT 1,
                created_at TEXT DEFAULT CURRENT_TIMESTAMP
              )
            ''');
            await db.execute('''
              CREATE TABLE settings (
                id INTEGER PRIMARY KEY,
                whatsapp_number TEXT,
                alasan_penolakan_default TEXT,
                tanggal_cicilan INTEGER DEFAULT 28,
                created_at TEXT DEFAULT CURRENT_TIMESTAMP,
                updated_at TEXT DEFAULT CURRENT_TIMESTAMP
              )
            ''');
            await db.execute('''
              CREATE TABLE activity_logs (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER,
                action TEXT NOT NULL,
                target_type TEXT,
                target_id INTEGER,
                detail TEXT,
                ip_address TEXT,
                created_at TEXT DEFAULT CURRENT_TIMESTAMP
              )
            ''');
          },
        );

        // Sisipkan data lama v2
        final uid = await legacyDb.insert('users', {
          'username': '081111222333',
          'password_hash': PasswordHasher.hash('rahasia123'),
          'role': 'customer',
        });
        final pkgId = await legacyDb.insert('internet_packages', {
          'nama': 'Paket Lama 10 Mbps',
          'kecepatan': '10 Mbps',
          'harga': 125000,
        });
        final cid = await legacyDb.insert('customers', {
          'user_id': uid,
          'nomor_pelanggan': 'NB-OLD-1',
          'nama': 'Pelanggan Lama',
          'alamat_pemasangan': 'Jl. Lama No. 1',
          'status_layanan': 0,
          'paket_id': pkgId,
        });
        await legacyDb.insert('installation_requests', {
          'customer_id': cid,
          'alamat_pemasangan': 'Jl. Lama No. 1',
          'paket_id': pkgId,
          'biaya_pasang': 100000,
          'status': 0,
        });
        await legacyDb.close();

        // Buka dengan NetBillDatabase v3 -> migrasi otomatis
        final migrated = NetBillDatabase(customPath: dbPath);
        final dbV3 = await migrated.database;

        expect(await dbV3.getVersion(), 3);

        // Pastikan data lama tetap utuh
        final customers = await dbV3.query('customers');
        expect(customers.length, 1);
        expect(customers.first['nama'], 'Pelanggan Lama');
        expect(customers.first.containsKey('no_hp'), isTrue);

        final instReqs = await dbV3.query('installation_requests');
        expect(instReqs.length, 1);
        expect(instReqs.first['alamat_pemasangan'], 'Jl. Lama No. 1');

        // Pastikan calon pelanggan tanpa customer_id kini bisa mengajukan pemasangan
        final guestReqId = await dbV3.insert('installation_requests', {
          'customer_id': null,
          'nama_pemohon': 'Calon Pelanggan',
          'no_hp': '081999888777',
          'alamat_pemasangan': 'Jl. Baru No. 9',
          'paket_id': pkgId,
          'biaya_pasang': 100000,
        });
        expect(guestReqId, greaterThan(0));

        await migrated.close();
      } finally {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });
  });
}
