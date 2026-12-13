import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/utils/validators.dart';
import 'package:netbill/data/datasource/netbill_database.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/auth_repository.dart';

class PackageRepository {
  PackageRepository(this._database);

  final NetBillDatabase _database;

  Future<List<InternetPackage>> getPackages({bool onlyActive = true}) async {
    final db = await _database.database;
    final rows = await db.query(
      'internet_packages',
      where: onlyActive ? 'is_active = 1' : null,
      orderBy: 'urutan ASC, harga ASC',
    );
    return rows.map(InternetPackage.fromMap).toList();
  }

  Future<InternetPackage?> getPackageById(int? id) async {
    if (id == null) return null;
    final db = await _database.database;
    final rows = await db.query(
      'internet_packages',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isNotEmpty ? InternetPackage.fromMap(rows.first) : null;
  }

  /// Admin: tambah paket baru.
  Future<InternetPackage> createPackage({
    required int adminUserId,
    required String requestingRole,
    required String nama,
    required String kecepatan,
    required int harga,
    required int biayaPasang,
    int masaBerlakuHari = 30,
    int urutan = 0,
  }) async {
    _requireAdmin(requestingRole);
    final db = await _database.database;
    final id = await db.insert('internet_packages', {
      'nama': nama.trim(),
      'kecepatan': kecepatan.trim(),
      'harga': harga,
      'masa_berlaku_hari': masaBerlakuHari,
      'biaya_pasang': biayaPasang,
      'urutan': urutan,
      'is_active': 1,
    });
    await _database.logActivity(
      userId: adminUserId,
      action: 'create_package',
      targetType: 'internet_packages',
      targetId: id,
      detail: 'Admin menambah paket $nama',
    );
    return (await getPackageById(id))!;
  }

  /// Admin: ubah paket.
  Future<InternetPackage> updatePackage({
    required int adminUserId,
    required String requestingRole,
    required InternetPackage pkg,
  }) async {
    _requireAdmin(requestingRole);
    final db = await _database.database;
    await db.update(
      'internet_packages',
      pkg.toMap(includeId: false),
      where: 'id = ?',
      whereArgs: [pkg.id],
    );
    await _database.logActivity(
      userId: adminUserId,
      action: 'update_package',
      targetType: 'internet_packages',
      targetId: pkg.id,
      detail: 'Admin memperbarui paket ${pkg.nama}',
    );
    return (await getPackageById(pkg.id))!;
  }

  /// Admin: aktifkan / nonaktifkan paket.
  Future<void> togglePackageActive({
    required int adminUserId,
    required String requestingRole,
    required int packageId,
    required bool isActive,
  }) async {
    _requireAdmin(requestingRole);
    final db = await _database.database;
    await db.update(
      'internet_packages',
      {'is_active': isActive ? 1 : 0},
      where: 'id = ?',
      whereArgs: [packageId],
    );
    await _database.logActivity(
      userId: adminUserId,
      action: 'toggle_package',
      targetType: 'internet_packages',
      targetId: packageId,
      detail: isActive ? 'Paket diaktifkan' : 'Paket dinonaktifkan',
    );
  }

  /// Pelanggan: ajukan upgrade / downgrade paket.
  Future<PackageChangeRequest> submitPackageChangeRequest({
    required int requestingUserId,
    required int customerId,
    required int toPackageId,
  }) async {
    final db = await _database.database;
    return db.transaction((txn) async {
      final custRows = await txn.query(
        'customers',
        where: 'id = ? AND user_id = ?',
        whereArgs: [customerId, requestingUserId],
        limit: 1,
      );
      if (custRows.isEmpty) {
        throw const AuthorizationException(
          'Anda tidak berhak mengajukan perubahan paket untuk pelanggan ini.',
        );
      }
      final customer = Customer.fromMap(custRows.first);

      if (customer.paketId == toPackageId) {
        throw const FormatException('Anda sudah menggunakan paket ini.');
      }

      final pending = await txn.query(
        'package_change_requests',
        where: 'customer_id = ? AND status = ?',
        whereArgs: [customerId, RequestStatus.pending],
        limit: 1,
      );
      if (pending.isNotEmpty) {
        throw const FormatException(
          'Masih ada pengajuan perubahan paket yang menunggu konfirmasi admin.',
        );
      }

      final pkgRows = await txn.query(
        'internet_packages',
        where: 'id = ? AND is_active = 1',
        whereArgs: [toPackageId],
        limit: 1,
      );
      if (pkgRows.isEmpty) {
        throw const FormatException('Paket tujuan tidak tersedia.');
      }

      final now = DateTime.now().toIso8601String();
      final id = await txn.insert('package_change_requests', {
        'customer_id': customerId,
        'from_package_id': customer.paketId,
        'to_package_id': toPackageId,
        'status': RequestStatus.pending,
        'admin_fee': 0,
        'created_at': now,
      });

      await _database.logActivity(
        executor: txn,
        userId: requestingUserId,
        action: 'request_package_change',
        targetType: 'package_change_requests',
        targetId: id,
        detail: 'Pelanggan mengajukan pindah paket ke ID $toPackageId',
      );

      final created = await txn.query(
        'package_change_requests',
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      return PackageChangeRequest.fromMap(created.first);
    });
  }

  Future<List<PackageChangeWithDetails>> getCustomerPackageChangeRequests({
    required int requestingUserId,
    required int customerId,
  }) async {
    final db = await _database.database;
    final custRows = await db.query(
      'customers',
      where: 'id = ? AND user_id = ?',
      whereArgs: [customerId, requestingUserId],
      limit: 1,
    );
    if (custRows.isEmpty) {
      throw const AuthorizationException('Akses ditolak.');
    }
    final customer = Customer.fromMap(custRows.first);
    final reqRows = await db.query(
      'package_change_requests',
      where: 'customer_id = ?',
      whereArgs: [customerId],
      orderBy: 'created_at DESC',
    );
    final packages = await _packageMap();
    return reqRows.map((r) {
      final req = PackageChangeRequest.fromMap(r);
      return PackageChangeWithDetails(
        request: req,
        customer: customer,
        fromPackage: packages[req.fromPackageId],
        toPackage: packages[req.toPackageId],
      );
    }).toList();
  }

  /// Admin: daftar seluruh pengajuan perubahan paket.
  Future<List<PackageChangeWithDetails>> getAllPackageChangeRequests({
    required String requestingRole,
  }) async {
    _requireAdmin(requestingRole);
    final db = await _database.database;
    final reqRows = await db.query(
      'package_change_requests',
      orderBy: 'status ASC, created_at DESC',
    );
    final packages = await _packageMap();
    final custRows = await db.query('customers');
    final customers = {
      for (final r in custRows) (r['id'] as int): Customer.fromMap(r),
    };

    final result = <PackageChangeWithDetails>[];
    for (final row in reqRows) {
      final req = PackageChangeRequest.fromMap(row);
      final cust = customers[req.customerId];
      if (cust == null) continue;
      result.add(
        PackageChangeWithDetails(
          request: req,
          customer: cust,
          fromPackage: packages[req.fromPackageId],
          toPackage: packages[req.toPackageId],
        ),
      );
    }
    return result;
  }

  /// Admin: setujui atau tolak pengajuan perubahan paket.
  Future<void> processPackageChangeRequest({
    required int adminUserId,
    required String requestingRole,
    required int requestId,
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
      final reqRows = await txn.query(
        'package_change_requests',
        where: 'id = ?',
        whereArgs: [requestId],
        limit: 1,
      );
      if (reqRows.isEmpty) {
        throw const FormatException('Pengajuan tidak ditemukan.');
      }
      final req = PackageChangeRequest.fromMap(reqRows.first);
      if (req.status != RequestStatus.pending) {
        throw const FormatException('Pengajuan ini sudah diproses sebelumnya.');
      }

      final custRows = await txn.query(
        'customers',
        where: 'id = ?',
        whereArgs: [req.customerId],
        limit: 1,
      );
      final customer = Customer.fromMap(custRows.first);

      final toPkgRows = await txn.query(
        'internet_packages',
        where: 'id = ?',
        whereArgs: [req.toPackageId],
        limit: 1,
      );
      final toPkg = toPkgRows.isNotEmpty
          ? InternetPackage.fromMap(toPkgRows.first)
          : null;

      await txn.update(
        'package_change_requests',
        {
          'status': approve ? RequestStatus.approved : RequestStatus.rejected,
          'admin_reason': reason?.trim(),
          'processed_at': now,
        },
        where: 'id = ?',
        whereArgs: [requestId],
      );

      if (approve) {
        await txn.update(
          'customers',
          {'paket_id': req.toPackageId},
          where: 'id = ?',
          whereArgs: [req.customerId],
        );
      }

      await txn.insert('notifications', {
        'user_id': customer.userId,
        'type': NotificationType.packageRequest,
        'title': approve
            ? 'Perubahan paket disetujui'
            : 'Perubahan paket ditolak',
        'message': approve
            ? 'Paket internet Anda telah diperbarui ke ${toPkg?.nama ?? "paket baru"}.'
            : 'Pengajuan pindah paket ditolak. Alasan: ${reason!.trim()}',
        'read': 0,
        'related_id': requestId,
        'created_at': now,
      });

      await _database.logActivity(
        executor: txn,
        userId: adminUserId,
        action: approve ? 'approve_package_change' : 'reject_package_change',
        targetType: 'package_change_requests',
        targetId: requestId,
        detail: approve
            ? 'Menyetujui pindah paket pelanggan ${customer.nama}'
            : 'Menolak pindah paket pelanggan ${customer.nama}: ${reason!.trim()}',
      );
    });
  }

  /// Pelanggan atau calon pelanggan: ajukan pemasangan layanan baru.
  Future<InstallationRequest> submitInstallationRequest({
    int? customerId,
    required String namaPemohon,
    required String noHp,
    required String alamatPemasangan,
    required int paketId,
    String? catatan,
  }) async {
    final phoneError = AppValidators.phone(noHp);
    if (phoneError != null) throw FormatException(phoneError);

    final db = await _database.database;
    final pkg = await getPackageById(paketId);
    if (pkg == null || !pkg.isActive) {
      throw const FormatException('Paket yang dipilih tidak tersedia.');
    }

    final now = DateTime.now().toIso8601String();
    final id = await db.insert('installation_requests', {
      'customer_id': customerId,
      'nama_pemohon': namaPemohon.trim(),
      'no_hp': AppValidators.normalizePhone(noHp),
      'alamat_pemasangan': alamatPemasangan.trim(),
      'paket_id': paketId,
      'biaya_pasang': pkg.biayaPasang,
      'catatan': catatan?.trim().isEmpty == true ? null : catatan?.trim(),
      'status': RequestStatus.pending,
      'created_at': now,
    });

    final rows = await db.query(
      'installation_requests',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return InstallationRequest.fromMap(rows.first);
  }

  /// Pelanggan: melihat riwayat pengajuan pemasangan miliknya.
  Future<List<InstallationRequestWithDetails>> getCustomerInstallationRequests({
    required int requestingUserId,
    required int customerId,
  }) async {
    final db = await _database.database;
    final custRows = await db.query(
      'customers',
      where: 'id = ? AND user_id = ?',
      whereArgs: [customerId, requestingUserId],
      limit: 1,
    );
    if (custRows.isEmpty) {
      throw const AuthorizationException('Akses ditolak.');
    }
    final customer = Customer.fromMap(custRows.first);
    final rows = await db.query(
      'installation_requests',
      where: 'customer_id = ?',
      whereArgs: [customerId],
      orderBy: 'created_at DESC',
    );
    final packages = await _packageMap();
    return rows.map((r) {
      final req = InstallationRequest.fromMap(r);
      return InstallationRequestWithDetails(
        request: req,
        package: packages[req.paketId],
        customer: customer,
      );
    }).toList();
  }

  /// Admin: daftar seluruh pengajuan pemasangan baru.
  Future<List<InstallationRequestWithDetails>> getAllInstallationRequests({
    required String requestingRole,
  }) async {
    _requireAdmin(requestingRole);
    final db = await _database.database;
    final rows = await db.query(
      'installation_requests',
      orderBy: 'status ASC, created_at DESC',
    );
    final packages = await _packageMap();
    final custRows = await db.query('customers');
    final customers = {
      for (final r in custRows) (r['id'] as int): Customer.fromMap(r),
    };
    return rows.map((r) {
      final req = InstallationRequest.fromMap(r);
      return InstallationRequestWithDetails(
        request: req,
        package: packages[req.paketId],
        customer: req.customerId != null ? customers[req.customerId] : null,
      );
    }).toList();
  }

  /// Admin: perbarui status pengajuan pemasangan (jadwal & teknisi).
  Future<void> updateInstallationRequest({
    required int adminUserId,
    required String requestingRole,
    required int requestId,
    required int status,
    String? assignedTechnisi,
    String? jadwalKunjungan,
  }) async {
    _requireAdmin(requestingRole);
    final db = await _database.database;
    final now = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      final rows = await txn.query(
        'installation_requests',
        where: 'id = ?',
        whereArgs: [requestId],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw const FormatException('Pengajuan pemasangan tidak ditemukan.');
      }
      final req = InstallationRequest.fromMap(rows.first);

      await txn.update(
        'installation_requests',
        {
          'status': status,
          'assigned_technisi': assignedTechnisi?.trim().isEmpty == true
              ? null
              : assignedTechnisi?.trim(),
          'jadwal_kunjungan': jadwalKunjungan?.trim().isEmpty == true
              ? null
              : jadwalKunjungan?.trim(),
          'completed_at': status == RequestStatus.completed ? now : null,
        },
        where: 'id = ?',
        whereArgs: [requestId],
      );

      if (req.customerId != null) {
        final custRows = await txn.query(
          'customers',
          where: 'id = ?',
          whereArgs: [req.customerId],
          limit: 1,
        );
        if (custRows.isNotEmpty) {
          final customer = Customer.fromMap(custRows.first);
          await txn.insert('notifications', {
            'user_id': customer.userId,
            'type': NotificationType.installationRequest,
            'title':
                'Status pengajuan pemasangan: ${RequestStatus.label(status)}',
            'message': jadwalKunjungan != null && jadwalKunjungan.trim().isNotEmpty
                ? 'Jadwal kunjungan: ${jadwalKunjungan.trim()}'
                : 'Pengajuan pemasangan Anda telah diperbarui oleh admin.',
            'read': 0,
            'related_id': requestId,
            'created_at': now,
          });
        }
      }

      await _database.logActivity(
        executor: txn,
        userId: adminUserId,
        action: 'update_installation_request',
        targetType: 'installation_requests',
        targetId: requestId,
        detail: 'Status pemasangan diubah ke ${RequestStatus.label(status)}',
      );
    });
  }

  Future<Map<int, InternetPackage>> _packageMap() async {
    final list = await getPackages(onlyActive: false);
    return {for (final p in list) p.id: p};
  }

  void _requireAdmin(String role) {
    if (role != UserRole.admin) {
      throw const AuthorizationException(
        'Aksi ini hanya dapat dilakukan oleh admin.',
      );
    }
  }
}
