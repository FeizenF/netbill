import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/utils/password_hasher.dart';
import 'package:netbill/core/utils/validators.dart';
import 'package:netbill/data/datasource/netbill_database.dart';
import 'package:netbill/data/models.dart';

class AuthResult {
  final User user;
  final Customer? customer;

  const AuthResult({required this.user, this.customer});
}

class AuthorizationException implements Exception {
  final String message;
  const AuthorizationException(this.message);

  @override
  String toString() => message;
}

class AuthRepository {
  AuthRepository(this._database);

  final NetBillDatabase _database;

  /// Login menggunakan username (admin), nomor HP, atau nomor pelanggan + kata sandi.
  Future<AuthResult?> login({
    required String identifier,
    required String password,
  }) async {
    final trimmed = identifier.trim();
    if (trimmed.isEmpty || password.isEmpty) return null;

    final db = await _database.database;
    Map<String, dynamic>? userMap;

    // 1. Cek langsung pada kolom users.username (admin atau nomor HP)
    final direct = await db.query(
      'users',
      where: 'LOWER(username) = LOWER(?)',
      whereArgs: [trimmed],
      limit: 1,
    );
    if (direct.isNotEmpty) {
      userMap = direct.first;
    }

    // 2. Cek berdasarkan nomor_pelanggan atau no_hp (termasuk normalisasi +62/62 -> 0)
    if (userMap == null) {
      final normalizedPhone = AppValidators.normalizePhone(trimmed);
      final custRows = await db.query(
        'customers',
        where:
            'LOWER(nomor_pelanggan) = LOWER(?) OR no_hp = ? OR no_hp = ?',
        whereArgs: [trimmed, trimmed, normalizedPhone],
        limit: 1,
      );
      if (custRows.isNotEmpty) {
        final userId = custRows.first['user_id'] as int;
        final users = await db.query(
          'users',
          where: 'id = ?',
          whereArgs: [userId],
          limit: 1,
        );
        if (users.isNotEmpty) {
          userMap = users.first;
        }
      }
    }

    if (userMap == null) return null;

    final user = User.fromMap(userMap);
    final isValid = PasswordHasher.verify(password, user.passwordHash);
    if (!isValid) return null;

    Customer? customer;
    if (user.role == UserRole.customer) {
      final custRows = await db.query(
        'customers',
        where: 'user_id = ?',
        whereArgs: [user.id],
        limit: 1,
      );
      if (custRows.isNotEmpty) {
        customer = Customer.fromMap(custRows.first);
      }
    }

    await _database.logActivity(
      userId: user.id,
      action: 'login',
      targetType: 'users',
      targetId: user.id,
      detail: 'Login berhasil sebagai ${user.role}',
    );

    return AuthResult(user: user, customer: customer);
  }

  /// Memulihkan sesi tersimpan dari userId.
  Future<AuthResult?> getSessionUser(int userId) async {
    final db = await _database.database;
    final users = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (users.isEmpty) return null;

    final user = User.fromMap(users.first);
    Customer? customer;
    if (user.role == UserRole.customer) {
      final custRows = await db.query(
        'customers',
        where: 'user_id = ?',
        whereArgs: [user.id],
        limit: 1,
      );
      if (custRows.isNotEmpty) {
        customer = Customer.fromMap(custRows.first);
      }
    }
    return AuthResult(user: user, customer: customer);
  }

  /// Ubah kata sandi untuk pengguna yang sedang masuk.
  Future<void> changePassword({
    required int userId,
    required String currentPassword,
    required String newPassword,
  }) async {
    if (newPassword.length < 6) {
      throw const FormatException('Kata sandi baru minimal 6 karakter.');
    }

    final db = await _database.database;
    final rows = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const FormatException('Akun pengguna tidak ditemukan.');
    }

    final user = User.fromMap(rows.first);
    if (!PasswordHasher.verify(currentPassword, user.passwordHash)) {
      throw const FormatException('Kata sandi saat ini tidak sesuai.');
    }

    final newHash = PasswordHasher.hash(newPassword);
    await db.update(
      'users',
      {'password_hash': newHash},
      where: 'id = ?',
      whereArgs: [userId],
    );

    await _database.logActivity(
      userId: userId,
      action: 'change_password',
      targetType: 'users',
      targetId: userId,
      detail: 'Pengguna mengganti kata sandi',
    );
  }
}
