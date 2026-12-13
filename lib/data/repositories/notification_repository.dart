import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/data/datasource/netbill_database.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/auth_repository.dart';

class NotificationRepository {
  NotificationRepository(this._database);

  final NetBillDatabase _database;

  Future<List<AppNotification>> getForUser(int userId) async {
    final db = await _database.database;
    final rows = await db.query(
      'notifications',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC, id DESC',
    );
    return rows.map(AppNotification.fromMap).toList();
  }

  Future<int> getUnreadCount(int userId) async {
    final db = await _database.database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM notifications WHERE user_id = ? AND read = 0',
      [userId],
    );
    return (rows.first['cnt'] as int?) ?? 0;
  }

  Future<void> markAsRead({
    required int userId,
    required int notificationId,
  }) async {
    final db = await _database.database;
    await db.update(
      'notifications',
      {'read': 1},
      where: 'id = ? AND user_id = ?',
      whereArgs: [notificationId, userId],
    );
  }

  Future<void> markAllAsRead(int userId) async {
    final db = await _database.database;
    await db.update(
      'notifications',
      {'read': 1},
      where: 'user_id = ? AND read = 0',
      whereArgs: [userId],
    );
  }

  /// Admin: kirim pengumuman lokal ke seluruh pelanggan terdaftar.
  Future<int> broadcastAnnouncement({
    required int adminUserId,
    required String requestingRole,
    required String title,
    required String message,
  }) async {
    if (requestingRole != UserRole.admin) {
      throw const AuthorizationException(
        'Hanya admin yang dapat mengirim pengumuman.',
      );
    }
    if (title.trim().isEmpty || message.trim().isEmpty) {
      throw const FormatException('Judul dan isi pengumuman wajib diisi.');
    }

    final db = await _database.database;
    final now = DateTime.now().toIso8601String();
    var sentCount = 0;

    await db.transaction((txn) async {
      final customers = await txn.query('customers');
      for (final row in customers) {
        final userId = row['user_id'] as int;
        await txn.insert('notifications', {
          'user_id': userId,
          'type': NotificationType.announcement,
          'title': title.trim(),
          'message': message.trim(),
          'read': 0,
          'created_at': now,
        });
        sentCount++;
      }

      await _database.logActivity(
        executor: txn,
        userId: adminUserId,
        action: 'broadcast_announcement',
        targetType: 'notifications',
        detail: 'Pengumuman "${title.trim()}" dikirim ke $sentCount pelanggan',
      );
    });

    return sentCount;
  }
}
