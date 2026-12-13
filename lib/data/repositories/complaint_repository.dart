import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/data/datasource/netbill_database.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/auth_repository.dart';

class ComplaintRepository {
  ComplaintRepository(this._database);

  final NetBillDatabase _database;

  /// Pelanggan: melihat riwayat pengaduannya sendiri.
  Future<List<Complaint>> getCustomerComplaints({
    required int requestingUserId,
    required String requestingRole,
    required int customerId,
  }) async {
    final db = await _database.database;
    if (requestingRole == UserRole.customer) {
      final rows = await db.query(
        'customers',
        where: 'id = ? AND user_id = ?',
        whereArgs: [customerId, requestingUserId],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw const AuthorizationException(
          'Anda tidak berhak melihat pengaduan milik pelanggan lain.',
        );
      }
    }

    final complaintRows = await db.query(
      'complaints',
      where: 'customer_id = ?',
      whereArgs: [customerId],
      orderBy: 'created_at DESC, id DESC',
    );
    return complaintRows.map(Complaint.fromMap).toList();
  }

  /// Pelanggan: kirim laporan gangguan baru.
  Future<Complaint> createComplaint({
    required int requestingUserId,
    required int customerId,
    required String kategori,
    required String keterangan,
    String? fotoPath,
  }) async {
    if (kategori.trim().isEmpty || keterangan.trim().isEmpty) {
      throw const FormatException('Kategori dan keterangan gangguan wajib diisi.');
    }

    final db = await _database.database;
    final now = DateTime.now().toIso8601String();

    return db.transaction((txn) async {
      final custRows = await txn.query(
        'customers',
        where: 'id = ? AND user_id = ?',
        whereArgs: [customerId, requestingUserId],
        limit: 1,
      );
      if (custRows.isEmpty) {
        throw const AuthorizationException(
          'Anda tidak berhak membuat laporan untuk pelanggan lain.',
        );
      }

      final id = await txn.insert('complaints', {
        'customer_id': customerId,
        'kategori': kategori.trim(),
        'keterangan': keterangan.trim(),
        'foto_path': fotoPath,
        'status': ComplaintStatus.received,
        'created_at': now,
        'updated_at': now,
      });

      await _database.logActivity(
        executor: txn,
        userId: requestingUserId,
        action: 'create_complaint',
        targetType: 'complaints',
        targetId: id,
        detail: 'Laporan gangguan: ${kategori.trim()}',
      );

      final created = await txn.query(
        'complaints',
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      return Complaint.fromMap(created.first);
    });
  }

  /// Admin: daftar seluruh pengaduan pelanggan.
  Future<List<ComplaintWithCustomer>> getAllComplaints({
    required String requestingRole,
    int? statusFilter,
  }) async {
    _requireAdmin(requestingRole);
    final db = await _database.database;
    final rows = await db.query(
      'complaints',
      where: statusFilter != null ? 'status = ?' : null,
      whereArgs: statusFilter != null ? [statusFilter] : null,
      orderBy: 'status ASC, created_at DESC',
    );
    final custRows = await db.query('customers');
    final custMap = {
      for (final r in custRows) (r['id'] as int): Customer.fromMap(r),
    };

    final result = <ComplaintWithCustomer>[];
    for (final r in rows) {
      final complaint = Complaint.fromMap(r);
      final cust = custMap[complaint.customerId];
      if (cust == null) continue;
      result.add(ComplaintWithCustomer(complaint: complaint, customer: cust));
    }
    return result;
  }

  /// Admin: perbarui status pengaduan, teknisi, jadwal kunjungan, dan tanggapan.
  Future<Complaint> updateComplaint({
    required int adminUserId,
    required String requestingRole,
    required int complaintId,
    required int status,
    String? teknisi,
    String? jadwalDatang,
    String? adminResponse,
  }) async {
    _requireAdmin(requestingRole);
    final db = await _database.database;
    final now = DateTime.now().toIso8601String();

    return db.transaction((txn) async {
      final rows = await txn.query(
        'complaints',
        where: 'id = ?',
        whereArgs: [complaintId],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw const FormatException('Laporan gangguan tidak ditemukan.');
      }
      final existing = Complaint.fromMap(rows.first);
      final custRows = await txn.query(
        'customers',
        where: 'id = ?',
        whereArgs: [existing.customerId],
        limit: 1,
      );
      final customer = Customer.fromMap(custRows.first);

      await txn.update(
        'complaints',
        {
          'status': status,
          'teknisi': teknisi?.trim().isEmpty == true ? null : teknisi?.trim(),
          'jadwal_datang':
              jadwalDatang?.trim().isEmpty == true ? null : jadwalDatang?.trim(),
          'admin_response': adminResponse?.trim().isEmpty == true
              ? null
              : adminResponse?.trim(),
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [complaintId],
      );

      final statusLabel = ComplaintStatus.label(status);
      final details = <String>[
        'Status laporan "${existing.kategori}" diperbarui menjadi $statusLabel.',
        if (teknisi != null && teknisi.trim().isNotEmpty)
          'Teknisi: ${teknisi.trim()}.',
        if (jadwalDatang != null && jadwalDatang.trim().isNotEmpty)
          'Jadwal: ${jadwalDatang.trim()}.',
      ];

      await txn.insert('notifications', {
        'user_id': customer.userId,
        'type': NotificationType.complaintUpdate,
        'title': 'Pembaruan laporan gangguan ($statusLabel)',
        'message': details.join(' '),
        'read': 0,
        'related_id': complaintId,
        'created_at': now,
      });

      await _database.logActivity(
        executor: txn,
        userId: adminUserId,
        action: 'update_complaint',
        targetType: 'complaints',
        targetId: complaintId,
        detail: 'Admin memperbarui pengaduan #${existing.id} ke $statusLabel',
      );

      final updated = await txn.query(
        'complaints',
        where: 'id = ?',
        whereArgs: [complaintId],
        limit: 1,
      );
      return Complaint.fromMap(updated.first);
    });
  }

  void _requireAdmin(String role) {
    if (role != UserRole.admin) {
      throw const AuthorizationException(
        'Aksi ini hanya dapat dilakukan oleh admin.',
      );
    }
  }
}
