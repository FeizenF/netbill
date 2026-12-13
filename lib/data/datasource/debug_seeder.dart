import 'package:flutter/foundation.dart';
import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/utils/formatters.dart';
import 'package:netbill/core/utils/password_hasher.dart';
import 'package:netbill/data/datasource/netbill_database.dart';

/// Mengisi data demo awal HANYA pada mode debug (`kDebugMode`) jika database masih kosong.
/// Berisi 1 akun admin dan 3 pelanggan dengan kondisi berbeda sesuai AGENTS.md & PROMPT_NETBILL.md.
class DebugSeeder {
  DebugSeeder._();

  static Future<void> seedIfNeeded(
    NetBillDatabase database, {
    bool forceInTest = false,
  }) async {
    if (!kDebugMode && !forceInTest) return;

    final db = await database.database;
    final userCount =
        (await db.rawQuery('SELECT COUNT(*) AS cnt FROM users')).first['cnt']
            as int? ??
        0;
    if (userCount > 0) return;

    final now = DateTime.now();
    final currentPeriod = AppFormatters.toPeriodKey(now);
    final prevMonth = DateTime(now.year, now.month - 1, 1);
    final prevPeriod = AppFormatters.toPeriodKey(prevMonth);
    final currentDueDate = DateTime(now.year, now.month, 20);
    final prevDueDate = DateTime(prevMonth.year, prevMonth.month, 20);

    await db.transaction((txn) async {
      // 1. Pengaturan default ISP
      await txn.update(
        'settings',
        {
          'nama_isp': 'NetBill RT/RW Net',
          'whatsapp_number': '081234567890',
          'alasan_penolakan_default':
              'Foto bukti transfer kurang jelas atau nominal tidak sesuai.',
          'tanggal_cicilan': 20,
          'updated_at': now.toIso8601String(),
        },
        where: 'id = 1',
      );

      // 2. Metode pembayaran
      await txn.insert('payment_methods', {
        'nama': 'Bank BCA',
        'tipe': PaymentMethodType.bank,
        'nomor_rekening': '1234567890',
        'atas_nama': 'Budi Hartono (Admin NetBill)',
        'gambar_qris': null,
        'is_active': 1,
        'created_at': now.toIso8601String(),
      });
      await txn.insert('payment_methods', {
        'nama': 'Bank BRI',
        'tipe': PaymentMethodType.bank,
        'nomor_rekening': '009801234567501',
        'atas_nama': 'Budi Hartono (Admin NetBill)',
        'gambar_qris': null,
        'is_active': 1,
        'created_at': now.toIso8601String(),
      });
      await txn.insert('payment_methods', {
        'nama': 'QRIS NetBill',
        'tipe': PaymentMethodType.qris,
        'nomor_rekening': 'ID1020030040050 (NMID NetBill RT/RW Net)',
        'atas_nama': 'NetBill RT/RW Net',
        'gambar_qris': null,
        'is_active': 1,
        'created_at': now.toIso8601String(),
      });

      // 3. Paket internet
      final pkg10Id = await txn.insert('internet_packages', {
        'nama': 'Rumahan 10 Mbps',
        'kecepatan': '10 Mbps',
        'harga': 150000,
        'masa_berlaku_hari': 30,
        'biaya_pasang': 150000,
        'urutan': 1,
        'is_active': 1,
      });
      final pkg20Id = await txn.insert('internet_packages', {
        'nama': 'Keluarga 20 Mbps',
        'kecepatan': '20 Mbps',
        'harga': 225000,
        'masa_berlaku_hari': 30,
        'biaya_pasang': 150000,
        'urutan': 2,
        'is_active': 1,
      });
      await txn.insert('internet_packages', {
        'nama': 'Usaha 50 Mbps',
        'kecepatan': '50 Mbps',
        'harga': 375000,
        'masa_berlaku_hari': 30,
        'biaya_pasang': 200000,
        'urutan': 3,
        'is_active': 1,
      });

      // 4. Akun Admin (demo debug)
      final adminUserId = await txn.insert('users', {
        'username': 'admin',
        'password_hash': PasswordHasher.hash('admin123'),
        'role': UserRole.admin,
        'created_at': now.toIso8601String(),
      });

      // 5. Pelanggan 1: Aktif — Tagihan bulan ini BELUM DIBAYAR, bulan lalu LUNAS
      final user1Id = await txn.insert('users', {
        'username': '081234567801',
        'password_hash': PasswordHasher.hash('pelanggan123'),
        'role': UserRole.customer,
        'created_at': now.toIso8601String(),
      });
      final cust1Id = await txn.insert('customers', {
        'user_id': user1Id,
        'nomor_pelanggan': 'NB-0001',
        'nama': 'Siti Aminah',
        'no_hp': '081234567801',
        'alamat_pemasangan': 'Jl. Melati No. 14, RT 03/RW 05',
        'nomor_router': 'ZTE F609 - SN 48575443A1B2',
        'status_layanan': ServiceStatus.active,
        'paket_id': pkg20Id,
        'created_at': now.toIso8601String(),
      });

      final inv1PrevId = await txn.insert('invoices', {
        'customer_id': cust1Id,
        'package_id': pkg20Id,
        'periode': prevPeriod,
        'amount': 225000,
        'due_date': prevDueDate.toIso8601String(),
        'status': InvoiceStatus.paid,
        'created_at': prevMonth.toIso8601String(),
        'updated_at': prevMonth.toIso8601String(),
      });
      await txn.insert('payments', {
        'invoice_id': inv1PrevId,
        'amount': 225000,
        'status': PaymentStatus.approved,
        'verified_at': prevDueDate
            .subtract(const Duration(days: 4))
            .toIso8601String(),
        'verified_by': adminUserId,
        'payment_method_name': 'Bank BCA',
        'created_at': prevDueDate
            .subtract(const Duration(days: 5))
            .toIso8601String(),
      });

      final inv1CurrId = await txn.insert('invoices', {
        'customer_id': cust1Id,
        'package_id': pkg20Id,
        'periode': currentPeriod,
        'amount': 225000,
        'due_date': currentDueDate.toIso8601String(),
        'status': InvoiceStatus.unpaid,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });

      await txn.insert('notifications', {
        'user_id': user1Id,
        'type': NotificationType.invoiceNew,
        'title': 'Tagihan ${AppFormatters.periodLabel(currentPeriod)} tersedia',
        'message':
            'Tagihan sebesar Rp225.000 sudah terbit. Jatuh tempo pada ${AppFormatters.date(currentDueDate)}.',
        'read': 0,
        'related_id': inv1CurrId,
        'created_at': now.toIso8601String(),
      });

      await txn.insert('complaints', {
        'customer_id': cust1Id,
        'kategori': 'Koneksi lambat / putus-putus',
        'keterangan': 'Kecepatan menurun pada malam hari sejak kemarin.',
        'status': ComplaintStatus.inProgress,
        'teknisi': 'Dedi Kurniawan',
        'jadwal_datang': 'Besok, 10.00 - 12.00 WIB',
        'admin_response': 'Teknisi dijadwalkan memeriksa redaman kabel optik.',
        'created_at': now.subtract(const Duration(days: 1)).toIso8601String(),
        'updated_at': now.toIso8601String(),
      });

      // 6. Pelanggan 2: Aktif — Tagihan bulan ini LUNAS
      final user2Id = await txn.insert('users', {
        'username': '081234567802',
        'password_hash': PasswordHasher.hash('pelanggan123'),
        'role': UserRole.customer,
        'created_at': now.toIso8601String(),
      });
      final cust2Id = await txn.insert('customers', {
        'user_id': user2Id,
        'nomor_pelanggan': 'NB-0002',
        'nama': 'Ahmad Fauzi',
        'no_hp': '081234567802',
        'alamat_pemasangan': 'Jl. Kenanga Blok B2, RT 01/RW 02',
        'nomor_router': 'Huawei HG8245H - SN 48575443C9D0',
        'status_layanan': ServiceStatus.active,
        'paket_id': pkg10Id,
        'created_at': now.toIso8601String(),
      });

      final inv2CurrId = await txn.insert('invoices', {
        'customer_id': cust2Id,
        'package_id': pkg10Id,
        'periode': currentPeriod,
        'amount': 150000,
        'due_date': currentDueDate.toIso8601String(),
        'status': InvoiceStatus.paid,
        'created_at': now.subtract(const Duration(days: 3)).toIso8601String(),
        'updated_at': now.subtract(const Duration(days: 2)).toIso8601String(),
      });
      await txn.insert('payments', {
        'invoice_id': inv2CurrId,
        'amount': 150000,
        'status': PaymentStatus.approved,
        'verified_at': now.subtract(const Duration(days: 2)).toIso8601String(),
        'verified_by': adminUserId,
        'payment_method_name': 'Bank BRI',
        'created_at': now.subtract(const Duration(days: 2)).toIso8601String(),
      });
      await txn.insert('notifications', {
        'user_id': user2Id,
        'type': NotificationType.paymentApproved,
        'title': 'Pembayaran diverifikasi',
        'message':
            'Pembayaran tagihan ${AppFormatters.periodLabel(currentPeriod)} sebesar Rp150.000 telah diterima.',
        'read': 0,
        'related_id': inv2CurrId,
        'created_at': now.subtract(const Duration(days: 2)).toIso8601String(),
      });

      // 7. Pelanggan 3: Terisolir — Tagihan bulan lalu & bulan ini belum dibayar (1 ditolak)
      final user3Id = await txn.insert('users', {
        'username': '081234567803',
        'password_hash': PasswordHasher.hash('pelanggan123'),
        'role': UserRole.customer,
        'created_at': now.toIso8601String(),
      });
      final cust3Id = await txn.insert('customers', {
        'user_id': user3Id,
        'nomor_pelanggan': 'NB-0003',
        'nama': 'Rudi Santoso',
        'no_hp': '081234567803',
        'alamat_pemasangan': 'Jl. Anggrek No. 7, RT 04/RW 01',
        'nomor_router': 'TP-Link WR840N - SN 2210458891',
        'status_layanan': ServiceStatus.isolated,
        'paket_id': pkg10Id,
        'created_at': now.toIso8601String(),
      });

      final inv3PrevId = await txn.insert('invoices', {
        'customer_id': cust3Id,
        'package_id': pkg10Id,
        'periode': prevPeriod,
        'amount': 150000,
        'due_date': prevDueDate.toIso8601String(),
        'status': InvoiceStatus.rejected,
        'created_at': prevMonth.toIso8601String(),
        'updated_at': now.subtract(const Duration(days: 5)).toIso8601String(),
      });
      await txn.insert('payments', {
        'invoice_id': inv3PrevId,
        'amount': 150000,
        'status': PaymentStatus.rejected,
        'verified_at': now.subtract(const Duration(days: 5)).toIso8601String(),
        'verification_reason':
            'Foto struk terpotong dan nominal transfer tidak terbaca.',
        'verified_by': adminUserId,
        'payment_method_name': 'Bank BCA',
        'created_at': now.subtract(const Duration(days: 6)).toIso8601String(),
      });
      await txn.insert('invoices', {
        'customer_id': cust3Id,
        'package_id': pkg10Id,
        'periode': currentPeriod,
        'amount': 150000,
        'due_date': currentDueDate.toIso8601String(),
        'status': InvoiceStatus.unpaid,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
      await txn.insert('notifications', {
        'user_id': user3Id,
        'type': NotificationType.serviceStatus,
        'title': 'Layanan sementara terisolir',
        'message':
            'Layanan internet Anda sementara dibatasi karena tagihan belum diselesaikan. Mohon unggah ulang bukti pembayaran.',
        'read': 0,
        'related_id': inv3PrevId,
        'created_at': now.subtract(const Duration(days: 4)).toIso8601String(),
      });
    });
  }
}
