import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/utils/password_hasher.dart';
import 'package:netbill/core/utils/validators.dart';
import 'package:netbill/data/datasource/netbill_database.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/auth_repository.dart';

class CustomerRepository {
  CustomerRepository(this._database);

  final NetBillDatabase _database;

  /// Mengambil data pelanggan milik user yang sedang login (otorisasi ketat).
  Future<Customer?> getOwnProfile({
    required int requestingUserId,
    required String requestingRole,
    int? targetCustomerId,
  }) async {
    final db = await _database.database;

    if (requestingRole == UserRole.customer) {
      final rows = await db.query(
        'customers',
        where: 'user_id = ?',
        whereArgs: [requestingUserId],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      final own = Customer.fromMap(rows.first);
      if (targetCustomerId != null && targetCustomerId != own.id) {
        throw const AuthorizationException(
          'Anda tidak memiliki akses ke data pelanggan lain.',
        );
      }
      return own;
    }

    if (targetCustomerId == null) return null;
    final rows = await db.query(
      'customers',
      where: 'id = ?',
      whereArgs: [targetCustomerId],
      limit: 1,
    );
    return rows.isNotEmpty ? Customer.fromMap(rows.first) : null;
  }

  /// Mengubah nomor HP milik pelanggan sendiri.
  Future<Customer> updateOwnPhone({
    required int requestingUserId,
    required String newPhone,
  }) async {
    final error = AppValidators.phone(newPhone);
    if (error != null) throw FormatException(error);

    final normalized = AppValidators.normalizePhone(newPhone);
    final db = await _database.database;

    return db.transaction((txn) async {
      final custRows = await txn.query(
        'customers',
        where: 'user_id = ?',
        whereArgs: [requestingUserId],
        limit: 1,
      );
      if (custRows.isEmpty) {
        throw const FormatException('Data pelanggan tidak ditemukan.');
      }
      final customer = Customer.fromMap(custRows.first);

      // Pastikan nomor HP belum digunakan oleh akun lain
      final duplicateUser = await txn.query(
        'users',
        where: 'username = ? AND id != ?',
        whereArgs: [normalized, requestingUserId],
        limit: 1,
      );
      if (duplicateUser.isNotEmpty) {
        throw const FormatException('Nomor HP sudah digunakan oleh akun lain.');
      }

      await txn.update(
        'customers',
        {'no_hp': normalized},
        where: 'id = ?',
        whereArgs: [customer.id],
      );
      await txn.update(
        'users',
        {'username': normalized},
        where: 'id = ?',
        whereArgs: [requestingUserId],
      );

      await _database.logActivity(
        executor: txn,
        userId: requestingUserId,
        action: 'update_phone',
        targetType: 'customers',
        targetId: customer.id,
        detail: 'Pelanggan memperbarui nomor HP ke $normalized',
      );

      return customer.copyWith(noHp: normalized);
    });
  }

  /// Admin: ambil seluruh daftar pelanggan.
  Future<List<Customer>> getAllCustomers({required String requestingRole}) async {
    _requireAdmin(requestingRole);
    final db = await _database.database;
    final rows = await db.query('customers', orderBy: 'nama ASC');
    return rows.map(Customer.fromMap).toList();
  }

  /// Admin: tambah pelanggan baru beserta akun login-nya dalam satu transaksi.
  Future<Customer> createCustomer({
    required int adminUserId,
    required String requestingRole,
    required String nomorPelanggan,
    required String nama,
    required String noHp,
    required String alamatPemasangan,
    String? nomorRouter,
    required int? paketId,
    required String initialPassword,
    int statusLayanan = ServiceStatus.active,
  }) async {
    _requireAdmin(requestingRole);
    final normalizedPhone = AppValidators.normalizePhone(noHp);
    if (initialPassword.length < 6) {
      throw const FormatException('Kata sandi awal minimal 6 karakter.');
    }

    final db = await _database.database;
    final now = DateTime.now().toIso8601String();

    return db.transaction((txn) async {
      final dupNumber = await txn.query(
        'customers',
        where: 'LOWER(nomor_pelanggan) = LOWER(?)',
        whereArgs: [nomorPelanggan.trim()],
        limit: 1,
      );
      if (dupNumber.isNotEmpty) {
        throw const FormatException('Nomor pelanggan sudah terdaftar.');
      }

      final dupPhone = await txn.query(
        'users',
        where: 'username = ?',
        whereArgs: [normalizedPhone],
        limit: 1,
      );
      if (dupPhone.isNotEmpty) {
        throw const FormatException('Nomor HP sudah digunakan oleh akun lain.');
      }

      final userId = await txn.insert('users', {
        'username': normalizedPhone,
        'password_hash': PasswordHasher.hash(initialPassword),
        'role': UserRole.customer,
        'created_at': now,
      });

      final custId = await txn.insert('customers', {
        'user_id': userId,
        'nomor_pelanggan': nomorPelanggan.trim().toUpperCase(),
        'nama': nama.trim(),
        'no_hp': normalizedPhone,
        'alamat_pemasangan': alamatPemasangan.trim(),
        'nomor_router':
            (nomorRouter == null || nomorRouter.trim().isEmpty)
                ? null
                : nomorRouter.trim(),
        'status_layanan': statusLayanan,
        'paket_id': paketId,
        'created_at': now,
      });

      await _database.logActivity(
        executor: txn,
        userId: adminUserId,
        action: 'create_customer',
        targetType: 'customers',
        targetId: custId,
        detail: 'Admin menambahkan pelanggan ${nama.trim()} (${nomorPelanggan.trim()})',
      );

      final created = await txn.query(
        'customers',
        where: 'id = ?',
        whereArgs: [custId],
        limit: 1,
      );
      return Customer.fromMap(created.first);
    });
  }

  /// Admin: ubah data pelanggan (dan opsi reset kata sandi).
  Future<Customer> updateCustomer({
    required int adminUserId,
    required String requestingRole,
    required Customer customer,
    String? newPassword,
  }) async {
    _requireAdmin(requestingRole);
    final normalizedPhone = AppValidators.normalizePhone(customer.noHp);
    final db = await _database.database;

    return db.transaction((txn) async {
      final existingRows = await txn.query(
        'customers',
        where: 'id = ?',
        whereArgs: [customer.id],
        limit: 1,
      );
      if (existingRows.isEmpty) {
        throw const FormatException('Pelanggan tidak ditemukan.');
      }
      final previous = Customer.fromMap(existingRows.first);

      final dupPhone = await txn.query(
        'users',
        where: 'username = ? AND id != ?',
        whereArgs: [normalizedPhone, previous.userId],
        limit: 1,
      );
      if (dupPhone.isNotEmpty) {
        throw const FormatException('Nomor HP sudah digunakan oleh akun lain.');
      }

      await txn.update(
        'customers',
        {
          'nomor_pelanggan': customer.nomorPelanggan.trim().toUpperCase(),
          'nama': customer.nama.trim(),
          'no_hp': normalizedPhone,
          'alamat_pemasangan': customer.alamatPemasangan.trim(),
          'nomor_router': customer.nomorRouter?.trim().isEmpty == true
              ? null
              : customer.nomorRouter?.trim(),
          'status_layanan': customer.statusLayanan,
          'paket_id': customer.paketId,
        },
        where: 'id = ?',
        whereArgs: [customer.id],
      );

      final userUpdates = <String, dynamic>{'username': normalizedPhone};
      if (newPassword != null && newPassword.isNotEmpty) {
        if (newPassword.length < 6) {
          throw const FormatException('Kata sandi baru minimal 6 karakter.');
        }
        userUpdates['password_hash'] = PasswordHasher.hash(newPassword);
      }
      await txn.update(
        'users',
        userUpdates,
        where: 'id = ?',
        whereArgs: [previous.userId],
      );

      // Kirim notifikasi jika status layanan berubah
      if (previous.statusLayanan != customer.statusLayanan) {
        final statusLabel = ServiceStatus.label(customer.statusLayanan);
        await txn.insert('notifications', {
          'user_id': previous.userId,
          'type': NotificationType.serviceStatus,
          'title': 'Status layanan berubah menjadi $statusLabel',
          'message': ServiceStatus.description(customer.statusLayanan),
          'read': 0,
          'related_id': customer.id,
          'created_at': DateTime.now().toIso8601String(),
        });
      }

      await _database.logActivity(
        executor: txn,
        userId: adminUserId,
        action: 'update_customer',
        targetType: 'customers',
        targetId: customer.id,
        detail: 'Admin memperbarui data pelanggan ${customer.nama}',
      );

      final updated = await txn.query(
        'customers',
        where: 'id = ?',
        whereArgs: [customer.id],
        limit: 1,
      );
      return Customer.fromMap(updated.first);
    });
  }

  /// Admin: ubah status layanan pelanggan secara cepat (Aktif / Terisolir / Berhenti).
  Future<Customer> updateServiceStatus({
    required int adminUserId,
    required String requestingRole,
    required int customerId,
    required int newStatus,
  }) async {
    _requireAdmin(requestingRole);
    final db = await _database.database;

    return db.transaction((txn) async {
      final rows = await txn.query(
        'customers',
        where: 'id = ?',
        whereArgs: [customerId],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw const FormatException('Pelanggan tidak ditemukan.');
      }
      final existing = Customer.fromMap(rows.first);

      await txn.update(
        'customers',
        {'status_layanan': newStatus},
        where: 'id = ?',
        whereArgs: [customerId],
      );

      final statusLabel = ServiceStatus.label(newStatus);
      await txn.insert('notifications', {
        'user_id': existing.userId,
        'type': NotificationType.serviceStatus,
        'title': 'Status layanan berubah menjadi $statusLabel',
        'message': ServiceStatus.description(newStatus),
        'read': 0,
        'related_id': customerId,
        'created_at': DateTime.now().toIso8601String(),
      });

      await _database.logActivity(
        executor: txn,
        userId: adminUserId,
        action: 'change_service_status',
        targetType: 'customers',
        targetId: customerId,
        detail:
            'Status layanan ${existing.nama} diubah menjadi $statusLabel',
      );

      return existing.copyWith(statusLayanan: newStatus);
    });
  }

  /// Membuat nomor pelanggan otomatis berikutnya (contoh: NB-0004).
  Future<String> generateNextCustomerNumber() async {
    final db = await _database.database;
    final rows = await db.rawQuery('SELECT COUNT(*) AS cnt FROM customers');
    final count = (rows.first['cnt'] as int?) ?? 0;
    var seq = count + 1;
    while (true) {
      final candidate = 'NB-${seq.toString().padLeft(4, '0')}';
      final exists = await db.query(
        'customers',
        where: 'nomor_pelanggan = ?',
        whereArgs: [candidate],
        limit: 1,
      );
      if (exists.isEmpty) return candidate;
      seq++;
    }
  }

  void _requireAdmin(String role) {
    if (role != UserRole.admin) {
      throw const AuthorizationException(
        'Aksi ini hanya dapat dilakukan oleh admin.',
      );
    }
  }
}
