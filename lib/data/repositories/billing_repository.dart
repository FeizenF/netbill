import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/utils/formatters.dart';
import 'package:netbill/data/datasource/netbill_database.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/auth_repository.dart';

class BulkInvoiceResult {
  final int createdCount;
  final int skippedCount;

  const BulkInvoiceResult({
    required this.createdCount,
    required this.skippedCount,
  });
}

class BillingRepository {
  BillingRepository(this._database);

  final NetBillDatabase _database;

  /// Pelanggan: daftar tagihan miliknya (terurut terbaru dulu).
  Future<List<InvoiceWithDetails>> getCustomerInvoices({
    required int requestingUserId,
    required String requestingRole,
    required int customerId,
  }) async {
    final db = await _database.database;
    final customer = await _authorizeCustomerAccess(
      db: db,
      requestingUserId: requestingUserId,
      requestingRole: requestingRole,
      customerId: customerId,
    );

    final invoiceRows = await db.query(
      'invoices',
      where: 'customer_id = ?',
      whereArgs: [customerId],
      orderBy: 'periode DESC, created_at DESC',
    );
    return _hydrateInvoices(db, invoiceRows, fixedCustomer: customer);
  }

  /// Pelanggan atau Admin: detail satu tagihan beserta riwayat pembayaran.
  Future<(InvoiceWithDetails, List<Payment>)> getInvoiceDetail({
    required int requestingUserId,
    required String requestingRole,
    required int invoiceId,
  }) async {
    final db = await _database.database;
    final rows = await db.query(
      'invoices',
      where: 'id = ?',
      whereArgs: [invoiceId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const FormatException('Tagihan tidak ditemukan.');
    }

    final invoice = Invoice.fromMap(rows.first);
    final customer = await _authorizeCustomerAccess(
      db: db,
      requestingUserId: requestingUserId,
      requestingRole: requestingRole,
      customerId: invoice.customerId,
    );

    final hydrated = (await _hydrateInvoices(
      db,
      rows,
      fixedCustomer: customer,
    ))
        .first;

    final paymentRows = await db.query(
      'payments',
      where: 'invoice_id = ?',
      whereArgs: [invoiceId],
      orderBy: 'created_at DESC, id DESC',
    );
    final payments = paymentRows.map(Payment.fromMap).toList();

    return (hydrated, payments);
  }

  /// Pelanggan: riwayat pembayaran seluruh tagihannya.
  Future<List<PaymentWithDetails>> getCustomerPaymentHistory({
    required int requestingUserId,
    required String requestingRole,
    required int customerId,
  }) async {
    final db = await _database.database;
    final customer = await _authorizeCustomerAccess(
      db: db,
      requestingUserId: requestingUserId,
      requestingRole: requestingRole,
      customerId: customerId,
    );

    final invoiceRows = await db.query(
      'invoices',
      where: 'customer_id = ?',
      whereArgs: [customerId],
    );
    if (invoiceRows.isEmpty) return [];

    final invoiceMap = {
      for (final r in invoiceRows) (r['id'] as int): Invoice.fromMap(r),
    };
    final pkgRows = await db.query('internet_packages');
    final pkgMap = {
      for (final r in pkgRows) (r['id'] as int): InternetPackage.fromMap(r),
    };

    final ids = invoiceMap.keys.toList();
    final placeholders = List.filled(ids.length, '?').join(',');
    final paymentRows = await db.query(
      'payments',
      where: 'invoice_id IN ($placeholders)',
      whereArgs: ids,
      orderBy: 'created_at DESC, id DESC',
    );

    return paymentRows.map((row) {
      final payment = Payment.fromMap(row);
      final invoice = invoiceMap[payment.invoiceId]!;
      return PaymentWithDetails(
        payment: payment,
        invoice: invoice,
        customer: customer,
        package: pkgMap[invoice.packageId],
      );
    }).toList();
  }

  /// Pelanggan: unggah bukti pembayaran (atau unggah ulang bila ditolak) dalam transaksi DB.
  /// Mencegah pengiriman ganda dan pembayaran ganda pada tagihan yang sudah lunas/menunggu.
  Future<Payment> submitPaymentProof({
    required int requestingUserId,
    required int invoiceId,
    required String proofPath,
    required String paymentMethodName,
  }) async {
    if (proofPath.trim().isEmpty) {
      throw const FormatException('Foto bukti pembayaran wajib diunggah.');
    }

    final db = await _database.database;
    final now = DateTime.now().toIso8601String();

    return db.transaction((txn) async {
      final invRows = await txn.query(
        'invoices',
        where: 'id = ?',
        whereArgs: [invoiceId],
        limit: 1,
      );
      if (invRows.isEmpty) {
        throw const FormatException('Tagihan tidak ditemukan.');
      }
      final invoice = Invoice.fromMap(invRows.first);

      // Otorisasi kepemilikan tagihan
      final custRows = await txn.query(
        'customers',
        where: 'id = ? AND user_id = ?',
        whereArgs: [invoice.customerId, requestingUserId],
        limit: 1,
      );
      if (custRows.isEmpty) {
        throw const AuthorizationException(
          'Anda tidak berhak membayar tagihan milik pelanggan lain.',
        );
      }

      if (invoice.status == InvoiceStatus.paid) {
        throw const FormatException('Tagihan ini sudah lunas.');
      }
      if (invoice.status == InvoiceStatus.pendingVerification) {
        throw const FormatException(
          'Bukti pembayaran sudah dikirim dan sedang menunggu verifikasi admin.',
        );
      }

      final pendingPayments = await txn.query(
        'payments',
        where: 'invoice_id = ? AND status = ?',
        whereArgs: [invoiceId, PaymentStatus.pending],
        limit: 1,
      );
      if (pendingPayments.isNotEmpty) {
        throw const FormatException(
          'Masih ada pembayaran yang sedang menunggu verifikasi.',
        );
      }

      final paymentId = await txn.insert('payments', {
        'invoice_id': invoiceId,
        'amount': invoice.amount,
        'proof_path': proofPath,
        'status': PaymentStatus.pending,
        'payment_method_name': paymentMethodName,
        'created_at': now,
      });

      await txn.update(
        'invoices',
        {
          'status': InvoiceStatus.pendingVerification,
          'proof_path': proofPath,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [invoiceId],
      );

      await _database.logActivity(
        executor: txn,
        userId: requestingUserId,
        action: 'submit_payment',
        targetType: 'payments',
        targetId: paymentId,
        detail:
            'Pelanggan mengirim bukti pembayaran tagihan periode ${invoice.periode}',
      );

      final created = await txn.query(
        'payments',
        where: 'id = ?',
        whereArgs: [paymentId],
        limit: 1,
      );
      return Payment.fromMap(created.first);
    });
  }

  /// Admin: buat tagihan bulanan untuk seluruh pelanggan aktif yang memenuhi syarat.
  /// Mencegah duplikasi tagihan pada pelanggan & periode yang sama.
  Future<BulkInvoiceResult> generateMonthlyInvoices({
    required int adminUserId,
    required String requestingRole,
    required String periode,
    required DateTime dueDate,
  }) async {
    _requireAdmin(requestingRole);
    final db = await _database.database;
    final now = DateTime.now().toIso8601String();

    var createdCount = 0;
    var skippedCount = 0;

    await db.transaction((txn) async {
      final activeCustomers = await txn.query(
        'customers',
        where: 'status_layanan = ? AND paket_id IS NOT NULL',
        whereArgs: [ServiceStatus.active],
      );

      final pkgRows = await txn.query('internet_packages');
      final pkgMap = {
        for (final r in pkgRows) (r['id'] as int): InternetPackage.fromMap(r),
      };

      for (final row in activeCustomers) {
        final customer = Customer.fromMap(row);
        final pkg = pkgMap[customer.paketId];
        if (pkg == null) {
          skippedCount++;
          continue;
        }

        final existing = await txn.query(
          'invoices',
          where: 'customer_id = ? AND periode = ?',
          whereArgs: [customer.id, periode],
          limit: 1,
        );
        if (existing.isNotEmpty) {
          skippedCount++;
          continue;
        }

        final invoiceId = await txn.insert('invoices', {
          'customer_id': customer.id,
          'package_id': pkg.id,
          'periode': periode,
          'amount': pkg.harga,
          'due_date': dueDate.toIso8601String(),
          'status': InvoiceStatus.unpaid,
          'created_at': now,
          'updated_at': now,
        });

        await txn.insert('notifications', {
          'user_id': customer.userId,
          'type': NotificationType.invoiceNew,
          'title': 'Tagihan ${AppFormatters.periodLabel(periode)} tersedia',
          'message':
              'Tagihan sebesar ${AppFormatters.rupiah(pkg.harga)} sudah terbit. Jatuh tempo pada ${AppFormatters.date(dueDate)}.',
          'read': 0,
          'related_id': invoiceId,
          'created_at': now,
        });

        createdCount++;
      }

      await _database.logActivity(
        executor: txn,
        userId: adminUserId,
        action: 'generate_invoices',
        targetType: 'invoices',
        detail:
            'Membuat $createdCount tagihan untuk periode $periode ($skippedCount dilewati)',
      );
    });

    return BulkInvoiceResult(
      createdCount: createdCount,
      skippedCount: skippedCount,
    );
  }

  /// Admin: buat tagihan satuan untuk satu pelanggan (juga mencegah duplikat).
  Future<Invoice> createSingleInvoice({
    required int adminUserId,
    required String requestingRole,
    required int customerId,
    required String periode,
    required int amount,
    required DateTime dueDate,
    int? packageId,
  }) async {
    _requireAdmin(requestingRole);
    if (amount <= 0) {
      throw const FormatException('Nominal tagihan harus lebih dari 0.');
    }

    final db = await _database.database;
    final now = DateTime.now().toIso8601String();

    return db.transaction((txn) async {
      final custRows = await txn.query(
        'customers',
        where: 'id = ?',
        whereArgs: [customerId],
        limit: 1,
      );
      if (custRows.isEmpty) {
        throw const FormatException('Pelanggan tidak ditemukan.');
      }
      final customer = Customer.fromMap(custRows.first);

      final existing = await txn.query(
        'invoices',
        where: 'customer_id = ? AND periode = ?',
        whereArgs: [customerId, periode],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        throw FormatException(
          'Tagihan untuk ${customer.nama} pada periode ${AppFormatters.periodLabel(periode)} sudah ada.',
        );
      }

      final invoiceId = await txn.insert('invoices', {
        'customer_id': customerId,
        'package_id': packageId ?? customer.paketId,
        'periode': periode,
        'amount': amount,
        'due_date': dueDate.toIso8601String(),
        'status': InvoiceStatus.unpaid,
        'created_at': now,
        'updated_at': now,
      });

      await txn.insert('notifications', {
        'user_id': customer.userId,
        'type': NotificationType.invoiceNew,
        'title': 'Tagihan ${AppFormatters.periodLabel(periode)} tersedia',
        'message':
            'Tagihan sebesar ${AppFormatters.rupiah(amount)} jatuh tempo pada ${AppFormatters.date(dueDate)}.',
        'read': 0,
        'related_id': invoiceId,
        'created_at': now,
      });

      await _database.logActivity(
        executor: txn,
        userId: adminUserId,
        action: 'create_invoice',
        targetType: 'invoices',
        targetId: invoiceId,
        detail: 'Tagihan dibuat untuk ${customer.nama} periode $periode',
      );

      final created = await txn.query(
        'invoices',
        where: 'id = ?',
        whereArgs: [invoiceId],
        limit: 1,
      );
      return Invoice.fromMap(created.first);
    });
  }

  /// Admin: daftar seluruh tagihan (opsional filter status).
  Future<List<InvoiceWithDetails>> getAllInvoices({
    required String requestingRole,
    int? statusFilter,
  }) async {
    _requireAdmin(requestingRole);
    final db = await _database.database;
    final rows = await db.query(
      'invoices',
      where: statusFilter != null ? 'status = ?' : null,
      whereArgs: statusFilter != null ? [statusFilter] : null,
      orderBy: 'periode DESC, updated_at DESC',
    );
    return _hydrateInvoices(db, rows);
  }

  /// Admin: daftar seluruh pembayaran (opsional filter status).
  Future<List<PaymentWithDetails>> getAllPayments({
    required String requestingRole,
    int? statusFilter,
  }) async {
    _requireAdmin(requestingRole);
    final db = await _database.database;
    final paymentRows = await db.query(
      'payments',
      where: statusFilter != null ? 'status = ?' : null,
      whereArgs: statusFilter != null ? [statusFilter] : null,
      orderBy: 'status ASC, created_at DESC, id DESC',
    );
    if (paymentRows.isEmpty) return [];

    final invRows = await db.query('invoices');
    final invMap = {
      for (final r in invRows) (r['id'] as int): Invoice.fromMap(r),
    };
    final custRows = await db.query('customers');
    final custMap = {
      for (final r in custRows) (r['id'] as int): Customer.fromMap(r),
    };
    final pkgRows = await db.query('internet_packages');
    final pkgMap = {
      for (final r in pkgRows) (r['id'] as int): InternetPackage.fromMap(r),
    };

    final result = <PaymentWithDetails>[];
    for (final row in paymentRows) {
      final payment = Payment.fromMap(row);
      final invoice = invMap[payment.invoiceId];
      if (invoice == null) continue;
      final customer = custMap[invoice.customerId];
      if (customer == null) continue;
      result.add(
        PaymentWithDetails(
          payment: payment,
          invoice: invoice,
          customer: customer,
          package: pkgMap[invoice.packageId],
        ),
      );
    }
    return result;
  }

  /// Admin: setujui atau tolak pembayaran dalam satu transaksi database.
  /// Mencegah verifikasi ganda dan mewajibkan alasan ketika menolak.
  Future<void> verifyPayment({
    required int adminUserId,
    required String requestingRole,
    required int paymentId,
    required bool approve,
    String? reason,
  }) async {
    _requireAdmin(requestingRole);
    if (!approve && (reason == null || reason.trim().isEmpty)) {
      throw const FormatException('Alasan penolakan wajib diisi.');
    }

    final db = await _database.database;
    final now = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      final payRows = await txn.query(
        'payments',
        where: 'id = ?',
        whereArgs: [paymentId],
        limit: 1,
      );
      if (payRows.isEmpty) {
        throw const FormatException('Data pembayaran tidak ditemukan.');
      }
      final payment = Payment.fromMap(payRows.first);

      if (payment.status != PaymentStatus.pending) {
        throw const FormatException('Pembayaran ini sudah diverifikasi sebelumnya.');
      }

      final invRows = await txn.query(
        'invoices',
        where: 'id = ?',
        whereArgs: [payment.invoiceId],
        limit: 1,
      );
      if (invRows.isEmpty) {
        throw const FormatException('Tagihan terkait tidak ditemukan.');
      }
      final invoice = Invoice.fromMap(invRows.first);

      if (invoice.status == InvoiceStatus.paid) {
        throw const FormatException('Tagihan ini sudah berstatus Lunas.');
      }

      final custRows = await txn.query(
        'customers',
        where: 'id = ?',
        whereArgs: [invoice.customerId],
        limit: 1,
      );
      final customer = Customer.fromMap(custRows.first);

      await txn.update(
        'payments',
        {
          'status': approve ? PaymentStatus.approved : PaymentStatus.rejected,
          'verified_at': now,
          'verified_by': adminUserId,
          'verification_reason': approve ? null : reason!.trim(),
        },
        where: 'id = ?',
        whereArgs: [paymentId],
      );

      await txn.update(
        'invoices',
        {
          'status': approve ? InvoiceStatus.paid : InvoiceStatus.rejected,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [invoice.id],
      );

      final periodLabel = AppFormatters.periodLabel(invoice.periode);
      await txn.insert('notifications', {
        'user_id': customer.userId,
        'type': approve
            ? NotificationType.paymentApproved
            : NotificationType.paymentRejected,
        'title': approve
            ? 'Pembayaran $periodLabel diverifikasi'
            : 'Bukti pembayaran $periodLabel ditolak',
        'message': approve
            ? 'Terima kasih. Pembayaran sebesar ${AppFormatters.rupiah(payment.amount)} telah dikonfirmasi lunas.'
            : 'Alasan: ${reason!.trim()}. Silakan unggah ulang bukti pembayaran yang sesuai.',
        'read': 0,
        'related_id': invoice.id,
        'created_at': now,
      });

      await _database.logActivity(
        executor: txn,
        userId: adminUserId,
        action: approve ? 'approve_payment' : 'reject_payment',
        targetType: 'payments',
        targetId: paymentId,
        detail: approve
            ? 'Menyetujui pembayaran tagihan $periodLabel (${customer.nama})'
            : 'Menolak pembayaran tagihan $periodLabel (${customer.nama}): ${reason!.trim()}',
      );
    });
  }

  Future<Customer> _authorizeCustomerAccess({
    required dynamic db,
    required int requestingUserId,
    required String requestingRole,
    required int customerId,
  }) async {
    final rows = await db.query(
      'customers',
      where: 'id = ?',
      whereArgs: [customerId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const FormatException('Pelanggan tidak ditemukan.');
    }
    final customer = Customer.fromMap(rows.first);
    if (requestingRole == UserRole.customer &&
        customer.userId != requestingUserId) {
      throw const AuthorizationException(
        'Anda tidak memiliki akses ke tagihan pelanggan lain.',
      );
    }
    return customer;
  }

  Future<List<InvoiceWithDetails>> _hydrateInvoices(
    dynamic db,
    List<Map<String, dynamic>> invoiceRows, {
    Customer? fixedCustomer,
  }) async {
    if (invoiceRows.isEmpty) return [];

    final pkgRows = await db.query('internet_packages');
    final pkgMap = {
      for (final r in pkgRows) (r['id'] as int): InternetPackage.fromMap(r),
    };

    Map<int, Customer> custMap;
    if (fixedCustomer != null) {
      custMap = {fixedCustomer.id: fixedCustomer};
    } else {
      final custRows = await db.query('customers');
      custMap = {
        for (final r in custRows) (r['id'] as int): Customer.fromMap(r),
      };
    }

    final result = <InvoiceWithDetails>[];
    for (final row in invoiceRows) {
      final inv = Invoice.fromMap(row);
      final cust = custMap[inv.customerId];
      if (cust == null) continue;

      final latestPayRows = await db.query(
        'payments',
        where: 'invoice_id = ?',
        whereArgs: [inv.id],
        orderBy: 'created_at DESC, id DESC',
        limit: 1,
      );
      final latestPayment = latestPayRows.isNotEmpty
          ? Payment.fromMap(latestPayRows.first)
          : null;

      result.add(
        InvoiceWithDetails(
          invoice: inv,
          customer: cust,
          package: pkgMap[inv.packageId],
          latestPayment: latestPayment,
        ),
      );
    }
    return result;
  }

  void _requireAdmin(String role) {
    if (role != UserRole.admin) {
      throw const AuthorizationException(
        'Aksi ini hanya dapat dilakukan oleh admin.',
      );
    }
  }
}
