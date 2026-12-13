import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/utils/validators.dart';
import 'package:netbill/data/datasource/netbill_database.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/auth_repository.dart';

class SettingsRepository {
  SettingsRepository(this._database);

  final NetBillDatabase _database;

  Future<AppSettings> getSettings() async {
    final db = await _database.database;
    final rows = await db.query('settings', where: 'id = 1', limit: 1);
    if (rows.isNotEmpty) {
      return AppSettings.fromMap(rows.first);
    }
    final now = DateTime.now();
    final fallback = AppSettings(
      id: 1,
      namaIsp: 'NetBill RT/RW Net',
      whatsappNumber: '081234567890',
      alasanPenolakanDefault:
          'Bukti transfer kurang jelas atau nominal tidak sesuai.',
      tanggalJatuhTempo: 20,
      createdAt: now,
      updatedAt: now,
    );
    await db.insert('settings', fallback.toMap(includeId: true));
    return fallback;
  }

  Future<AppSettings> updateSettings({
    required int adminUserId,
    required String requestingRole,
    required String namaIsp,
    required String whatsappNumber,
    required String alasanPenolakanDefault,
    required int tanggalJatuhTempo,
  }) async {
    _requireAdmin(requestingRole);
    final phoneError = AppValidators.phone(whatsappNumber);
    if (phoneError != null) throw FormatException(phoneError);
    if (tanggalJatuhTempo < 1 || tanggalJatuhTempo > 28) {
      throw const FormatException('Tanggal jatuh tempo harus antara 1 sampai 28.');
    }

    final db = await _database.database;
    final now = DateTime.now().toIso8601String();
    await db.update(
      'settings',
      {
        'nama_isp': namaIsp.trim(),
        'whatsapp_number': AppValidators.normalizePhone(whatsappNumber),
        'alasan_penolakan_default': alasanPenolakanDefault.trim(),
        'tanggal_cicilan': tanggalJatuhTempo,
        'updated_at': now,
      },
      where: 'id = 1',
    );

    await _database.logActivity(
      userId: adminUserId,
      action: 'update_settings',
      targetType: 'settings',
      targetId: 1,
      detail: 'Admin memperbarui pengaturan aplikasi',
    );

    return getSettings();
  }

  Future<List<PaymentMethod>> getPaymentMethods({bool onlyActive = true}) async {
    final db = await _database.database;
    final rows = await db.query(
      'payment_methods',
      where: onlyActive ? 'is_active = 1' : null,
      orderBy: 'id ASC',
    );
    return rows.map(PaymentMethod.fromMap).toList();
  }

  Future<PaymentMethod> createPaymentMethod({
    required int adminUserId,
    required String requestingRole,
    required String nama,
    required String tipe,
    String? nomorRekening,
    String? atasNama,
    String? gambarQris,
  }) async {
    _requireAdmin(requestingRole);
    final db = await _database.database;
    final now = DateTime.now().toIso8601String();

    final id = await db.insert('payment_methods', {
      'nama': nama.trim(),
      'tipe': tipe,
      'nomor_rekening':
          nomorRekening?.trim().isEmpty == true ? null : nomorRekening?.trim(),
      'atas_nama': atasNama?.trim().isEmpty == true ? null : atasNama?.trim(),
      'gambar_qris': gambarQris,
      'is_active': 1,
      'created_at': now,
    });

    await _database.logActivity(
      userId: adminUserId,
      action: 'create_payment_method',
      targetType: 'payment_methods',
      targetId: id,
      detail: 'Admin menambah metode pembayaran ${nama.trim()}',
    );

    final rows = await db.query(
      'payment_methods',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return PaymentMethod.fromMap(rows.first);
  }

  Future<PaymentMethod> updatePaymentMethod({
    required int adminUserId,
    required String requestingRole,
    required PaymentMethod method,
  }) async {
    _requireAdmin(requestingRole);
    final db = await _database.database;
    await db.update(
      'payment_methods',
      method.toMap(includeId: false),
      where: 'id = ?',
      whereArgs: [method.id],
    );
    await _database.logActivity(
      userId: adminUserId,
      action: 'update_payment_method',
      targetType: 'payment_methods',
      targetId: method.id,
      detail: 'Admin memperbarui metode pembayaran ${method.nama}',
    );
    final rows = await db.query(
      'payment_methods',
      where: 'id = ?',
      whereArgs: [method.id],
      limit: 1,
    );
    return PaymentMethod.fromMap(rows.first);
  }

  Future<void> togglePaymentMethod({
    required int adminUserId,
    required String requestingRole,
    required int id,
    required bool isActive,
  }) async {
    _requireAdmin(requestingRole);
    final db = await _database.database;
    await db.update(
      'payment_methods',
      {'is_active': isActive ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    await _database.logActivity(
      userId: adminUserId,
      action: 'toggle_payment_method',
      targetType: 'payment_methods',
      targetId: id,
      detail: isActive
          ? 'Metode pembayaran diaktifkan'
          : 'Metode pembayaran dinonaktifkan',
    );
  }

  void _requireAdmin(String role) {
    if (role != UserRole.admin) {
      throw const AuthorizationException(
        'Aksi ini hanya dapat dilakukan oleh admin.',
      );
    }
  }
}
